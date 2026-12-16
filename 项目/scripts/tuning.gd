extends "res://scripts/quick_menu.gd"

signal saved(value:Vector4i,span:int)
const Companion=preload("res://scripts/companion.gd")
const PANEL:=Vector2i(426,607)
const VIEW:=Rect2(32,79,230,172)
const GROUPS:=["嘴角","眼神","前爪","敲键幅度","移鼠幅度"]
const ITEMS:=[["原貌","轻扬","微笑"],["原貌","明亮","软眯"],["轻巧","圆润","蓬松"],["轻点","适中","欢快"],["小幅","适中","舒展"]]
const FOOT:=[Rect2(32,527,132,44),Rect2(176,527,218,44)]
const RESET:=Rect2(249,28,96,34)
const CROSS:=Rect2(354,27,38,36)
const MODES:=["看表情","试敲键","试鼠标"]
const COUNT:=22
var value:=Companion.DEFAULTS
var mouse_span:=1
var stage:=SubViewport.new()
var model:=preload("res://scripts/tune_preview.gd").new()
var focused:=0

func start(id:int,design:Dictionary,current:Vector4i,span:int) -> void:
	look=id
	value=current
	mouse_span=span
	state=design.label
	portrait=load("res://assets/sprites/"+design.code+".png")
	stage.transparent_bg=true
	stage.size=Vector2i(VIEW.size*2)
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	stage.disable_3d=true
	add_child(stage)
	var r:Array=design.poses[0].rect
	model.configure(look,portrait,Rect2(r[0],r[1],r[2],r[3]),design.poses[0].hit)
	stage.add_child(model)
	model.inspect(value,mouse_span,0)
	fx.resize(COUNT)
	focused=value.x
	queue_redraw()

func preview_mouse() -> void:
	focused=12+mouse_span
	model.inspect(value,mouse_span,2)
	queue_redraw()

func _rect(i:int) -> Rect2:
	if i==21:return CROSS
	if i==20:return RESET
	if i>=18:return FOOT[i-18]
	if i>=15:return Rect2(274,111+47*(i-15),120,40)
	return Rect2(121+(i%3)*90,273+49*floori(i/3.),88,36)

func _hit(q:Vector2) -> int:
	for i in COUNT:
		if _rect(i).has_point(q):return i
	return -1

func _fire(i:int) -> void:
	if i<0:return
	var action:=model.mode
	if i<15:
		var group:=floori(i/3.)
		if group<4:value[group]=i%3
		else:mouse_span=i%3
		if group<2:action=0
		elif group==4:action=2
		elif group==3 or action!=2:action=1
	elif i<18:action=i-15
	elif i in [18,21]:
		dismissed.emit()
		return
	elif i==19:
		saved.emit(value,mouse_span)
		return
	elif i==20:
		value=Companion.DEFAULTS
		mouse_span=1
	model.inspect(value,mouse_span,action)
	queue_redraw()

func _vertical(dir:int) -> void:
	if focused<15:
		var n:=focused+3*dir
		if n<0:focused=17
		elif n>=15:focused=18 if focused==12 else 19
		else:focused=n
	elif focused<18:
		if focused==15 and dir<0:focused=20
		elif focused==17 and dir>0:focused=value.x
		else:focused+=dir
	elif focused<20:
		focused=12+mouse_span if dir<0 else focused+2
	else:focused=15 if dir>0 else focused-2

func _input(ev:InputEvent) -> void:
	if ev is InputEventMouseMotion:
		hover=_hit(ev.position)
		keyboard=false
		if VIEW.has_point(ev.position):model.point((ev.position-VIEW.position)/VIEW.size,false)
	if ev is InputEventMouseButton:
		if ev.pressed and ev.button_index==MOUSE_BUTTON_RIGHT:dismissed.emit()
		if ev.button_index!=MOUSE_BUTTON_LEFT:return
		hover=_hit(ev.position)
		if ev.pressed:
			pressed=hover
			if VIEW.has_point(ev.position):model.point((ev.position-VIEW.position)/VIEW.size,true)
		else:
			if hover>=0 and pressed==hover:_fire(hover)
			pressed=-1
	elif (ev is InputEventKey or ev is InputEventJoypadButton) and ev.is_pressed() and not ev.is_echo():
		keyboard=true
		var key:int=ev.keycode if ev is InputEventKey else {JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_DPAD_LEFT:KEY_LEFT,JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT,JOY_BUTTON_DPAD_UP:KEY_UP,JOY_BUTTON_DPAD_DOWN:KEY_DOWN}.get(ev.button_index,-1)
		match key:
			KEY_ESCAPE:dismissed.emit()
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:_fire(focused)
			KEY_TAB:focused=posmod(focused+(-1 if ev.shift_pressed else 1),COUNT)
			KEY_LEFT,KEY_RIGHT:focused=posmod(focused+(-1 if key==KEY_LEFT else 1),COUNT)
			KEY_UP,KEY_DOWN:_vertical(1 if key==KEY_DOWN else -1)
		hover=focused
	queue_redraw()
	get_viewport().set_input_as_handled()

func _draw() -> void:
	_box(Rect2(12,10,402,581),SHELL,26,Color("fffdf8"),2,10)
	_txt("表情与动作",34,43,196,22,INK,true,false)
	_txt("恢复默认",RESET.position.x,44,RESET.size.x,14,GREEN.lerp(INK,fx[20]),false)
	_dot(CROSS.get_center(),15,Color("f3ede2").lerp(Color("f1d6c8"),fx[21]))
	for v in [Vector2(4,4),Vector2(-4,4)]:draw_line(CROSS.get_center()-v,CROSS.get_center()+v,Color("696e62"),1.8,true)
	_box(VIEW,Color("d9eae0"),19)
	_photo(stage.get_texture(),Rect2(Vector2.ZERO,Vector2(stage.size)),VIEW,19.)
	if model.mode==2:
		_box(Rect2(41,87,123,25),Color("264a44dc"),12)
		_txt("框内移动或点击",41,99,123,13,SHELL,false)
	_txt(state,274,91,120,15,INK)
	for i in [15,16,17]:
		var sel:bool=model.mode==i-15
		var q:=_rect(i)
		_box(q,(Color("2d7166") if sel else Color("e9efe4")).lerp(Color("a6cbb9"),fx[i]*.19),14)
		var color:=SHELL if sel else GREEN
		var center:=q.position+Vector2(26,20)
		if i==15:
			for j in [-1,1]:
				var arch:=PackedVector2Array()
				for k in 17:arch.append(center+Vector2(9*(k/8.-1),5*j*sin(PI*k/16.)))
				draw_polyline(arch,color,1.55,true)
			_dot(center,2.47,color)
		elif i==16:
			_box(Rect2(center-Vector2(10,6),Vector2(21,13)),Color.TRANSPARENT,3,color,1)
			for j in 4:_dot(center+Vector2(-6+j*4.3,-1.8),1.12,color)
			draw_line(center+Vector2(-5,2.4),center+Vector2(5,2.4),color,1.55,true)
		else:
			_box(Rect2(center-Vector2(7,10),Vector2(14,20)),Color.TRANSPARENT,7,color,2)
			draw_line(center-Vector2(0,6),center-Vector2(0,2),color,2,true)
		_txt(MODES[i-15],q.position.x+39,center.y-.3,68,15,color)
	for j in 5:
		var y:=291.+49.*j
		_txt(GROUPS[j],34,y,88,15,INK,true,false)
		_box(Rect2(118,y-21,276,42),Color("f1ede2"),14)
		for k in 3:
			var id:=3*j+k
			var tile:=_rect(id)
			var sel:=k==(value[j] if j<4 else mouse_span)
			if sel:_box(tile,Color("fffefd"),11,Color("c9dacf"),1,2)
			elif fx[id]>.01:_box(tile,Color(1,1,1,.44*fx[id]),11)
			_txt(ITEMS[j][k],tile.position.x,y,tile.size.x,15,GREEN if sel else Color("756f62"),sel)
	for i in 2:
		var tile:Rect2=FOOT[i]
		_box(tile,(GREEN if i else Color("efe9dd")).lerp(INK,fx[18+i]*.11),15)
		_txt("保存设置" if i else "取消",tile.position.x,tile.get_center().y,tile.size.x,16,SHELL if i else INK)
	if keyboard:_box(_rect(focused).grow(2.),Color.TRANSPARENT,12,Color("d78f35"),2)

