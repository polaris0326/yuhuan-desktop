extends Node2D

signal picked(command:int)
signal dismissed
const SIZE:=Vector2i(412,506)
const ACTIONS:=[121,122,103,104,51,52,53,55,100,101,102,50]
const LABELS:=["摸摸头","打招呼","添点水","开饭啦","逗猫绳","拍小球","猫抓轮","吹泡泡","逗猫绳","小鸟","小鼠","回到日常"]
const PROPS=preload("res://assets/loft/play.png")
const Rooms=preload("res://scripts/views.gd")
var backdrop:Texture2D
var place:=0
const BOWLS:=[Rect2(411,909,415,253),Rect2(838,908,409,255)]
const GAMES:=[Rect2(27,817,362,429),Rect2(413,106,416,237),Rect2(20,490,389,262)]
const PORTRAIT:=[Vector2(308,211),Vector2(362,302),Vector2(349,332),Vector2(337,212),Vector2(348,237)]
const INK:=Color("203f3c")
const GREEN:=Color("247264")
const SHELL:=Color("fffaf0")
const CLOSE:=Rect2(349,32,36,36)
const HOME:=Rect2(197,24,64,30)
const TUNE:=Rect2(266,30,76,36)
const PASTEL:=["ffebe1","fcefcf","e1f2ef","ffebdb","f9efd9","fce5df","e4f0e4","e5eff7"]
var font:=SystemFont.new()
var bold:=SystemFont.new()
var portrait:Texture2D
var look:=3
var state:="日常陪伴"
var can_return:=false
var roaming:=false
var sleeping:=false
var hover:=-1
var pressed:=-1
var keyboard:=false
var age:=.0
var fx:=PackedFloat32Array()
var behind:=false

func _init() -> void:
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","SimHei","DengXian"])
	bold.font_names=font.font_names
	bold.font_weight=700
	fx.resize(16)

func setup(id:int,style:String,status:String,back:bool,scene_index:=0,on_trip:=false,asleep:=false) -> void:
	roaming=on_trip
	sleeping=asleep
	place=scene_index
	backdrop=Rooms.asset(place)
	look=id
	portrait=load("res://assets/sprites/"+style+".png")
	state=status
	can_return=back
	queue_redraw()

func _rect(i:int) -> Rect2:
	if i>=14:return Rect2(31+(i-14)*179,291,171,49)
	if i==13:return TUNE
	if i==12:return CLOSE
	if i==11:return HOME
	if i>=8:return Rect2(42+(i-8)*112,425,104,40)
	return Rect2(31+i%4*90,99+floori(i/4.)*96,80,86)

func _hit(q:Vector2) -> int:
	for i in [14,15]:
		if _rect(i).has_point(q):return i
	if TUNE.has_point(q):return 13
	if CLOSE.has_point(q):return 12
	for i in (12 if can_return else 11):
		if _rect(i).has_point(q):return i
	return -1

func _fire(i:int) -> void:
	if i==14:picked.emit(124)
	elif i==15:picked.emit(125)
	elif i==13:picked.emit(123)
	elif i==12:dismissed.emit()
	elif i>=0 and i<ACTIONS.size():picked.emit(ACTIONS[i])

func _input(ev:InputEvent) -> void:
	if behind:return
	if ev is InputEventMouseMotion:
		hover=_hit(ev.position)
		keyboard=false
	if ev is InputEventMouseButton:
		queue_redraw()
		if ev.pressed and ev.button_index==MOUSE_BUTTON_RIGHT:dismissed.emit()
		if ev.button_index!=MOUSE_BUTTON_LEFT:return
		hover=_hit(ev.position)
		if ev.pressed:pressed=hover
		else:
			# 打开面板时左键仍被按住，第一次松开没有对应的按下事件。
			if hover>=0 and pressed==hover:_fire(hover)
			pressed=-1
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var order:=[0,1,2,3,4,5,6,7,14,15,8,9,10,13]
		if can_return:order.append(11)
		match ev.keycode:
			KEY_ESCAPE:dismissed.emit()
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				if keyboard:_fire(hover)
			KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_TAB:
				var direction:=-1 if ev.keycode in [KEY_LEFT,KEY_UP] or ev.shift_pressed else 1
				var jump:=4 if ev.keycode in [KEY_UP,KEY_DOWN] else 1
				var current:=order.find(hover)
				hover=order[posmod(current+jump*direction,order.size())] if current>=0 else 0
				keyboard=true
	get_viewport().set_input_as_handled()

func _process(dt:float) -> void:
	var draw_again:=age<.2
	age+=dt
	for i in fx.size():
		var next:=move_toward(fx[i],1. if hover==i else .0,dt*9.)
		if fx[i]!=next:draw_again=true
		fx[i]=next
	if draw_again:queue_redraw()

func _box(rect:Rect2,color:Color,r:int,stroke:=Color.TRANSPARENT,thick:=0,shadow:=0) -> void:
	var sb:=StyleBoxFlat.new()
	sb.bg_color=color
	sb.set_corner_radius_all(r)
	sb.corner_detail=14
	if thick>0:
		sb.set_border_width_all(thick)
		sb.border_color=stroke
	if shadow>0:
		sb.shadow_offset=Vector2(0,shadow*.38)
		sb.shadow_color=Color("3c291931")
		sb.shadow_size=shadow
	draw_style_box(sb,rect)

func _txt(s:String,x:float,y:float,w:float,px:int,c:Color=INK,strong:=true,center:=true) -> void:
	draw_string(bold if strong else font,Vector2(x,y+px*.36),s,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,w,px,c)

func _dot(p:Vector2,r:float,color:Color) -> void:
	draw_circle(p,r,color,true,-1.,true)

func _prop(src:Rect2,p:Vector2,w:float,h:float) -> void:
	var size:=src.size*minf(w/src.size.x,h/src.size.y)
	draw_texture_rect_region(PROPS,Rect2(p-size*.5,size),src)

# 只取猫脸及窗边绿植的局部，圆角裁切直接使用纹理坐标。
func _photo(texture:Texture2D,src:Rect2,dst:Rect2,r:float,dusk:=false) -> void:
	var pts:=PackedVector2Array()
	var uv:=PackedVector2Array()
	var colors:=PackedColorArray()
	for i in 4:
		var corner:Vector2=[Vector2(1,0),Vector2.ONE,Vector2(0,1),Vector2.ZERO][i]
		var center:=dst.position+Vector2.ONE*r+(dst.size-Vector2.ONE*r*2.)*corner
		for k in 13:
			var pt:=center+Vector2.UP.rotated((i+k/12.)*PI*.5)*r
			var rel:=(pt-dst.position)/dst.size
			pts.append(pt)
			uv.append((src.position+rel*src.size)/texture.get_size())
			colors.append(Color("244c47").lerp(Color("eee8d8"),.1+.9*rel.x*rel.x) if dusk else Color.WHITE)
	draw_polygon(pts,colors,uv,texture)

func _paw(p:Vector2,s:float,ink:Color) -> void:
	for i in 4:
		var q:Vector2=[Vector2(-13,-4),Vector2(-5,-12),Vector2(5,-12),Vector2(13,-4)][i]
		_dot(p+s*q,s*4.45,ink)
	for q in [Vector2(-5.7,8),Vector2(5.7,8),Vector2(0,3.9)]:
		_dot(p+q*s,7.4*s,ink)

func _icon(id:int,p:Vector2) -> void:
	match id:
		0:
			_paw(p+Vector2(-1,1),1.04,Color("be654e"))
			_paw(p+Vector2(-1,-1),1.04,Color("eb9375"))
			_dot(p+Vector2(-4,1),2,Color("ffceb3"))
			_dot(p+Vector2(18,-15),2,Color("d87561"))
		1:
			_box(Rect2(p-Vector2(20,15),Vector2(39,29)),Color("bf762c"),14)
			draw_colored_polygon(PackedVector2Array([p+Vector2(-10,8),p+Vector2(-13,19),p+Vector2(2,10)]),Color("bf762c"))
			_box(Rect2(p-Vector2(20,17),Vector2(39,29)),Color("f4b653"),14)
			for i in 3:_dot(p+Vector2(-9+9*i,-2),2.55,Color("fff8db"))
			for i in 2:draw_line(p+Vector2(15+i*6,-17+i*6),p+Vector2(18+i*7,-23+i*9),Color("e38c42"),2.25,true)
		2,3:
			_prop(BOWLS[id-2],p+Vector2(0,3),51,36)
			if id==2:_dot(p+Vector2(4,-17),3.2,Color("78bdb9"))
		4:_prop(GAMES[0],p,43,48)
		5:
			_dot(p,19,Color("ac5143"))
			_dot(p+Vector2(-.5,-1.5),18,Color("eb795a"))
			for i in 5:
				draw_arc(p+Vector2(-11+i*2.0,14-i*1.7),22.8,.0-.11*i-1.57,-.57,22,Color("ffb288"),1.7,true)
			for i in 4:
				draw_arc(p+Vector2(-12-i*2.,-14+i*2.),24.6,.12,1.715-.10*i,22,Color("ffc69b"),1.6,true)
			draw_arc(p+Vector2(22,11),8.,.18,3.18,18,Color("be5f51"),2.,true)
		6:
			_box(Rect2(p+Vector2(-22,14),Vector2(44,6)),Color("9c6742"),3)
			_dot(p+Vector2(0,-2),20,Color("995b32"))
			_dot(p+Vector2(0,-3),18.5,Color("eab56c"))
			_dot(p+Vector2(0,-3),13.7,Color("56877a"))
			_dot(p+Vector2(0,-2),11.7,Color("c7decb"))
			_paw(p+Vector2(0,-2),.49,Color("50847a"))
			draw_arc(p+Vector2(0,-3),16,-2.69,-1.02,18,Color("ffe4ab"),2.4,true)
		7:
			for i in 3:
				var q:Vector2=p+[Vector2(-6,4),Vector2(12,-12),Vector2(15,10)][i]
				var radius:float=[15.,8.,5.][i]
				_dot(q,radius,Color("71a3b8"))
				_dot(q,radius-1.48,Color("a8dbde"))
				_dot(q+Vector2(0,-1),radius*.77,Color("d6eef2"))
				draw_arc(q,radius*.7,-2.87,-1.63,10,Color("fffffb"),2,true)
				draw_arc(q,radius*.81,.62,1.69,9,Color("f8c6ca"),2.35,true)

func _draw() -> void:
	var enter:=smoothstep(0.,.145,age)
	draw_set_transform(Vector2(0,3*(1.-enter)))
	_box(Rect2(12,10,388,480),SHELL,26,Color("fffdf8"),2,10)
	var face:=Rect2(31,26,56,56)
	_dot(face.get_center(),29,Color("f6dba8"))
	var span:float=[540.,632.,679.,540.,544.][look]
	_photo(portrait,Rect2(PORTRAIT[look]-Vector2.ONE*span*.5,Vector2.ONE*span),face,27.99)
	_dot(Vector2(79,76),7,SHELL)
	_dot(Vector2(79,76),4.5,Color("58aa84"))
	_txt("陪玉环玩",100,40,140,21,INK,true,false)
	_txt(state,101,68,224,13,Color("687c70"),false,false)
	if can_return:
		_box(HOME,Color("e5f1e9").lerp(Color("c6e5d9"),fx[11]),16)
		_txt("回日常",197,39,64,13,GREEN)
	_box(TUNE,Color("e2f0e7").lerp(Color("c1e5d3"),fx[13]),14)
	for j in 2:
		var p:=TUNE.position+Vector2(11,14+8*j)
		draw_line(p,p+Vector2(15,0),GREEN,1.7,true)
		_dot(p+Vector2(4+7*j,0),2.63,GREEN)
	_txt("微调",296,48,42,14,GREEN)
	_dot(CLOSE.get_center(),15,Color("f3ede2").lerp(Color("f1d6c8"),fx[12]))
	for v in [Vector2(4,4),Vector2(-4,4)]:draw_line(CLOSE.get_center()-v,CLOSE.get_center()+v,Color("696e62"),1.8,true)
	for i in 8:
		var q:=_rect(i)
		q.position.y+=1.8 if pressed==i else -2.1*fx[i]
		_box(q,Color(PASTEL[i]).lerp(Color.WHITE,.21*fx[i]),17,Color(.23,.54,.46,fx[i]),2 if fx[i]>.015 else 0,roundi(fx[i]*4))
		_icon(i,q.position+Vector2(40,29))
		_txt(LABELS[i],q.position.x,q.position.y+65,80,15,GREEN if fx[i]>.5 else INK)
	for i in [14,15]:
		var rect:=_rect(i)
		var active:=roaming if i==14 else sleeping
		var hue:=GREEN if i==14 else Color("555685")
		var fill:=Color("e0efe6") if i==14 else Color("e8e7f5")
		var ink:=SHELL if active else hue
		rect.position.y+=1.4 if pressed==i else -1.5*fx[i]
		_box(rect,(hue if active else fill).lerp(Color.WHITE,.11*fx[i]),16,Color(hue,fx[i]),2)
		var m:=rect.position+Vector2(29,24)
		if i==14:
			if active:_box(Rect2(m-Vector2(8,8),Vector2(16,16)),ink,4)
			else:
				draw_arc(m,12,0,TAU,36,ink,1.7,true)
				draw_colored_polygon(PackedVector2Array([m+Vector2(8,-8),m+Vector2(3,3),m+Vector2(-8,8),m+Vector2(-3,-3)]),ink)
				_dot(m,1.68,fill)
		else:
			_dot(m,10.,ink)
			_dot(m+Vector2(5,-5),9.,(hue if active else fill).lerp(Color.WHITE,.11*fx[i]))
			_dot(m+Vector2(8,-6),2.3,ink)
			_dot(m+Vector2(2,-2),1.4,ink)
		var title:=("结束巡航" if roaming else "桌面巡航") if i==14 else ("叫醒玉环" if sleeping else "睡一会")
		var desc:=("回到出发处" if roaming else "在屏幕上跑跳") if i==14 else ("起来伸伸懒腰" if sleeping else "蜷起来打个盹")
		_txt(title,rect.position.x+52,m.y-8,118,15,ink,true,false)
		_txt(desc,rect.position.x+52,m.y+10,118,11,Color(ink,.84),false,false)
	var band:=Rect2(31,352,350,126)
	_box(band,INK,19)
	_photo(backdrop,Rect2(0,41,backdrop.get_width(),602),band,19.,true)
	_box(band,Color("12343135"),19)
	var center:=Vector2(58,382)
	_dot(center,7.6,Rooms.COLORS[place])
	var orbit:=PackedVector2Array()
	for i in 29:orbit.append(center+Vector2(14.*cos(i*TAU/28.),3.6*sin(i*TAU/28.)).rotated(-.46))
	draw_polyline(orbit,Color("173745"),3.4,true)
	draw_polyline(orbit,Color("e1f1ff"),1.4,true)
	_txt(Rooms.NAMES[place]+"  ·  "+Rooms.Places.TITLES[place],78,381,286,18,Color("f3f7ff"),true,false)
	_txt("进入猫屋后，可在左上角换关",48,405,311,13,Color("eef7ff"),false,false)
	for i in range(8,11):
		var q:=_rect(i)
		q.position.y+=1.4 if pressed==i else -1.9*fx[i]
		_box(q,Color("fff8e9").lerp(Color("ffdd90"),fx[i]),14)
		_prop(GAMES[i-8],q.position+Vector2(23 if i==8 else 27,20),33,31)
		_txt(LABELS[i],q.position.x+36,q.position.y+19,60,14)
	draw_set_transform(Vector2.ZERO)

