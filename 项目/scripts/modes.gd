extends RefCounted

# 预设、用户方案都独立保存。位置、互动次数、最近关卡和开机启动属于同一台桌面。
const PRESETS:=["日常相伴","专心工作","陪我玩吧","晚安时光"]
const MAX_CUSTOM:=12
const MAX_NAME:=8
const LIMITS:={
	"pet":{"look":4,"size":6,"volume":3,"fps":2,"rate":2,"pin":-1,"sense":-1,
		"meals":-1,"idle":-1,"long_rest":-1,"autoplay":-1,"moves":-1,"fullscreen":-1,"lock":-1},
	"appearance":{"eyes":2,"mouth":2,"travel":2,"mouse_span":2,"paws":2},
	"favorites":{"1":14,"2":14,"3":14,"4":14,"5":14,"6":14,"7":14}
}
var active:=0
var slots:Array=[]
var undo:={}

static func factory(i:int) -> Dictionary:
	var pet:={"look":3,"size":2,"volume":1,"fps":2,"rate":1,"pin":true,"sense":true,
		"meals":true,"idle":true,"long_rest":false,"autoplay":true,"moves":true,"fullscreen":true,"lock":true}
	match i:
		1:pet.merge({"size":1,"volume":0,"fps":0,"sense":false,"rate":0,"autoplay":false,"meals":false,"moves":false},true)
		2:pet.merge({"volume":2,"rate":2,"idle":false},true)
		3:pet.merge({"long_rest":true,"volume":0,"fps":0,"rate":0,"sense":false,"autoplay":false,"meals":false},true)
	return {"pet":pet,"appearance":{"mouth":0,"eyes":1,"travel":1,"mouse_span":1,"paws":1},
		"favorites":{"1":0,"2":0,"3":0,"4":0,"5":0,"6":0,"7":0}}

func _init() -> void:
	for i in PRESETS.size():slots.append({"name":PRESETS[i],"values":factory(i)})

static func capture(cfg:ConfigFile) -> Dictionary:
	var values:={}
	for section in LIMITS:
		values[section]={}
		for k in LIMITS[section]:values[section][k]=cfg.get_value(section,k)
	return values

static func apply(cfg:ConfigFile,values:Dictionary) -> void:
	for section in LIMITS:
		for k in LIMITS[section]:cfg.set_value(section,k,values[section][k])

static func valid_name(label:String) -> bool:
	if label.is_empty() or label.length()>MAX_NAME or label.strip_edges()!=label:return false
	for i in label.length():
		var c:=label.unicode_at(i)
		if c<32 or (c>=127 and c<=159) or (c>=0x200b and c<=0x200f) or (c>=0x2028 and c<=0x202e) or (c>=0x2060 and c<=0x206f):return false
	return true

static func _whole(v:Variant,top:int) -> bool:
	return (v is int or v is float) and is_finite(v) and v>=0 and v<=top and floor(v)==v

static func valid_values(v:Variant) -> bool:
	if not v is Dictionary or v.size()!=LIMITS.size():return false
	for section in LIMITS:
		var d:Variant=v.get(section)
		if not d is Dictionary or d.size()!=LIMITS[section].size():return false
		for key in LIMITS[section]:
			var top:int=LIMITS[section][key]
			if top<0:
				if not d.get(key) is bool:return false
			elif _whole(d.get(key),top):d[key]=int(d[key])
			else:return false
	return true

static func valid(data:Variant) -> bool:
	if not data is Dictionary or data.size()!=2 or not data.get("slots") is Array:return false
	var n:int=data.slots.size()
	if n<PRESETS.size() or n>PRESETS.size()+MAX_CUSTOM or not _whole(data.get("active"),n-1):return false
	data.active=int(data.active)
	var used:={}
	for i in n:
		var row:Variant=data.slots[i]
		if not row is Dictionary or not row.get("name") is String:return false
		if not valid_name(row.name) or used.has(row.name.to_lower()) or not valid_values(row.get("values")):return false
		used[row.name.to_lower()]=true
		if i<PRESETS.size():
			if row.size()!=2 or row.name!=PRESETS[i]:return false
		elif row.size()!=3 or not valid_values(row.get("initial")):return false
	return true

func restore(cfg:ConfigFile) -> void:
	var data:Variant=cfg.get_value("modes","library",{})
	if valid(data):
		active=data.active
		slots=data.slots.duplicate(true)
		apply(cfg,slots[active].values)
	undo={}

func remember(cfg:ConfigFile) -> void:
	var updated:=capture(cfg)
	if not undo.is_empty() and slots[active].values!=updated:undo={}
	slots[active].values=updated
	cfg.set_value("modes","library",{"active":active,"slots":slots.duplicate(true)})

func rename_or_copy(raw:String,rename:bool) -> String:
	var label:=raw.strip_edges()
	if not valid_name(label):return "请输入 1 至 8 个字"
	for i in slots.size():
		if rename and i==active:continue
		if slots[i].name.to_lower()==label.to_lower():return "这个名字已经用过了"
	if rename:
		if active<PRESETS.size():return "预设名称不能修改"
		slots[active].name=label
	else:
		if slots.size()>=PRESETS.size()+MAX_CUSTOM:return "最多可保存 12 个自定义模式"
		var saved:Dictionary=slots[active].values.duplicate(true)
		slots.append({"name":label,"values":saved,"initial":saved.duplicate(true)})
		active=slots.size()-1
		undo={}
	return ""

func choose(i:int) -> void:
	if i<0 or i>=slots.size():return
	if active!=i:undo={}
	active=i

func reset() -> void:
	undo=slots[active].values.duplicate(true)
	slots[active].values=factory(active) if active<PRESETS.size() else slots[active].initial.duplicate(true)

func revert() -> void:
	if not undo.is_empty():
		slots[active].values=undo
		undo={}

func erase_custom() -> void:
	if active<PRESETS.size():return
	slots.remove_at(active)
	choose(0)

func summaries() -> Array:
	var result:=[]
	for row in slots:
		var p:Dictionary=row.values.pet
		result.append({"label":row.name,"rate":p.rate,"volume":p.volume,"play":p.autoplay,"lull":p.long_rest and p.idle})
	return result
