extends RefCounted

# 只接受白名单数值、开关与短模式名，不从文件解析资源、路径或启动项。
const Modes=preload("res://scripts/modes.gd")
const KIND:="Yuhuan.Preferences"
const REV:=3
const MUSIC:={"selected":4,"level":100,"order":2,"dance":-1}
const MAX_BYTES:=32768
const LIMITS:={
	"pet":{"look":4,"size":6,"volume":3,"fps":2,"rate":2,"room_view":5,"plays":2147483647,
		"pin":-1,"sense":-1,"meals":-1,"idle":-1,"autoplay":-1,"moves":-1,"fullscreen":-1,"lock":-1},
	"appearance":{"eyes":2,"mouth":2,"travel":2,"mouse_span":2,"paws":2},
	"favorites":{"1":14,"2":14,"3":14,"4":14,"5":14,"6":14,"7":14},
	"screen":{"id":255,"x":100000,"y":100000}
}
var message:=""

static func _relative(anchor:Vector2i) -> Dictionary:
	var monitor:=DisplayServer.get_primary_screen()
	for i in DisplayServer.get_screen_count():
		if DisplayServer.screen_get_usable_rect(i).has_point(anchor-Vector2i(0,2)):
			monitor=i
			break
	var area:=DisplayServer.screen_get_usable_rect(monitor)
	var q:=(Vector2(anchor-area.position)/Vector2(area.size.max(Vector2i.ONE))).clamp(Vector2.ZERO,Vector2.ONE)
	return {"id":monitor,"x":roundi(q.x*100000),"y":roundi(q.y*100000)}

static func position_on(info:Dictionary,area:Rect2i) -> Vector2i:
	return area.position+Vector2i((Vector2(area.size)*Vector2(info.x,info.y)/100000.).round())

static func _anchor(info:Dictionary) -> Vector2i:
	var monitor:int=info.id
	if monitor>=DisplayServer.get_screen_count():monitor=DisplayServer.get_primary_screen()
	return position_on(info,DisplayServer.screen_get_usable_rect(monitor))

static func capture(cfg:ConfigFile,anchor:Vector2i) -> Dictionary:
	var data:={}
	for section in LIMITS:
		if section=="screen":continue
		data[section]={}
		for key in LIMITS[section]:
			data[section][key]=cfg.get_value(section,key)
	data.screen=_relative(anchor)
	if cfg.has_section_key("modes","library"):data.modes=cfg.get_value("modes","library").duplicate(true)
	if data.has("modes") and cfg.has_section_key("radio","selected"):
		data.radio={}
		for k in MUSIC:data.radio[k]=cfg.get_value("radio",k)
	return data

static func payload(data:Dictionary) -> String:
	return JSON.stringify({"format":KIND,"version":REV if data.has("radio") else (2 if data.has("modes") else 1),"preferences":data,
		"checksum":JSON.stringify(data,"",true).sha256_text()},"  ",true)+"\n"

static func _whole(v:Variant,top:int) -> bool:
	return (v is int or v is float) and is_finite(v) and v>=0 and v<=top and floor(v)==v

func validate(doc:Variant) -> Dictionary:
	message="文件格式不符，原设置已保留"
	if not doc is Dictionary or doc.get("format")!=KIND:return {}
	if not _whole(doc.get("version"),REV) or doc.version<1:
		message="设置版本不兼容，原设置已保留"
		return {}
	var data:Variant=doc.get("preferences")
	if not data is Dictionary or data.size()!=LIMITS.size()+int(doc.version>=2)+int(doc.version>=3):return {}
	for section in LIMITS:
		var part:Variant=data.get(section)
		if not part is Dictionary or part.size()!=LIMITS[section].size():return {}
		for key in LIMITS[section]:
			var hi:int=LIMITS[section][key]
			var val:Variant=part.get(key)
			if hi<0:
				if not val is bool:return {}
			elif _whole(val,hi):part[key]=int(val)
			else:return {}
	if doc.version>=2:
		if not Modes.valid(data.get("modes")):return {}
		# 活动模式与主配置必须一致，避免导入时套用另一个配置。
		var values:Dictionary=data.modes.slots[data.modes.active].values
		for section in Modes.LIMITS:
			for key in Modes.LIMITS[section]:
				if LIMITS[section].has(key) and values[section][key]!=data[section][key]:return {}
	if doc.version>=3:
		var music:Variant=data.get("radio")
		if not music is Dictionary or music.size()!=MUSIC.size():return {}
		for key in MUSIC:
			if MUSIC[key]<0:
				if not music.get(key) is bool:return {}
			elif _whole(music.get(key),MUSIC[key]):music[key]=int(music[key])
			else:return {}
	if doc.get("checksum")!=JSON.stringify(data,"",true).sha256_text():
		message="文件已损坏，原设置已保留"
		return {}
	message=""
	return data

func read(path:String) -> Dictionary:
	var file:=FileAccess.open(path,FileAccess.READ)
	if not file:
		message="未能读取设置文件"
		return {}
	if file.get_length()>MAX_BYTES or file.get_length()<=0:
		message="设置文件大小异常"
		return {}
	var parser:=JSON.new()
	if parser.parse(file.get_as_text())!=OK:
		message="文件格式不符，原设置已保留"
		return {}
	return validate(parser.data)

static func unpack(data:Dictionary) -> ConfigFile:
	var cfg:=ConfigFile.new()
	for section in LIMITS:
		if section=="screen":continue
		for key in LIMITS[section]:cfg.set_value(section,key,data[section][key])
	if data.has("radio"):
		for key in MUSIC:cfg.set_value("radio",key,data.radio[key])
	cfg.set_value("pet","place",_anchor(data.screen))
	if data.has("modes"):cfg.set_value("modes","library",data.modes.duplicate(true))
	return cfg

# 先写同目录临时文件并验证内容，失败时保留原文件。
static func write_file(path:String,content:String) -> bool:
	var final_path:=ProjectSettings.globalize_path(path)
	var temp:=final_path+".%d-%d.tmp"%[OS.get_process_id(),Time.get_ticks_usec()]
	var f:=FileAccess.open(temp,FileAccess.WRITE)
	if not f:return false
	f.store_string(content)
	f.flush()
	var okay:=f.get_error()==OK
	f.close()
	if okay and FileAccess.get_file_as_string(temp)==content:
		if DirAccess.rename_absolute(temp,final_path)==OK:return true
	DirAccess.remove_absolute(temp)
	return false

