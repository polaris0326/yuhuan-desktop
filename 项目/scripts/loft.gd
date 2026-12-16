extends Node2D

signal leave
signal volume_changed(level:int)
const Chase=preload("res://scripts/chase.gd")
signal view_changed(id:int)
const Views=preload("res://scripts/views.gd")
var views:=Views.new()
signal look_changed(id:int)
const Faces=preload("res://scripts/faces.gd")
var coat:=preload("res://scripts/motion.gd").new()
const PROPS=preload("res://assets/loft/play.png")
const SMALL:=[
	Rect2(46,10,335,337),Rect2(413,106,416,237),Rect2(882,102,355,306),
	Rect2(20,490,389,262),Rect2(428,527,405,223),Rect2(858,441,381,306),Rect2(27,817,362,429)]
const NAMES:=["逗猫绳","小鸟","小鼠"]
const TIP:=["移动鼠标牵引羽毛     ·     快速变向甩动绳子","方向键控制飞行     ·     轻按空格扑翼，松开滑翔","← → 奔跑     ·     空格跳跃     ·     ↑ ↓ 攀杆或下落"]
const INTRO:=["点击场地，牵起逗猫绳","按方向键或空格，让小鸟起飞","按方向键或空格，让小鼠出发"]
var accent:=Color("abccff")
const CREAM:=Color("f3f7fc")
const INK:=Color("152437")
const DARK:=Color("102036eb")
const SHADE:=Color("09162b3b")
const BUTTONS:=[Rect2(523,24,210,66),Rect2(733,24,210,66),Rect2(943,24,210,66),
	Rect2(1206,24,98,66),Rect2(1308,24,97,66),Rect2(1409,24,96,66),Rect2(1509,24,139,66)]
const RETRY:=Rect2(724,456,224,59)
var a:=Chase.new()
var font:=SystemFont.new()
var bold:=SystemFont.new()
var sfx
var buttons:={}
var hover:=-1
var accumulator:=0.
var manual:=false
var records:={}

func record_key() -> int:return views.choice*3+a.mode
var saved_volume:=1
var show_start:=false

func _init() -> void:
	font.font_names=PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","SimHei","DengXian"])
	bold.font_names=font.font_names
	bold.font_weight=700

func wear(id:int) -> void:
	if id==coat.style:return
	coat.bind_skin(id)
	queue_redraw()

func _select_skin(index:int) -> void:
	var id:int=Faces.ORDER[index]
	if id==coat.style:return
	wear(id)
	look_changed.emit(id)
	sfx.play("select",-7.)

func setup(id:int,bank,offline:=false,place:=0,look:=3) -> void:
	wear(look)
	views.choice=clampi(place,0,Views.FILES.size()-1)
	accent=Views.COLORS[views.choice]
	a.set_place(views.choice)
	manual=offline
	sfx=bank
	a.sound=sfx
	saved_volume=maxi(1,sfx.volume)
	change(id)

func change(id:int) -> void:
	views.browsing=false
	sfx.quiet()
	buttons.clear()
	a.reset(id)
	accumulator=0.
	hover=-1
	show_start=false
	sfx.play("select",-4.)
	queue_redraw()

func pause() -> void:
	if a.won:return
	a.paused=not a.paused
	buttons.clear()
	a.held=Vector2.ZERO
	if a.paused:sfx.quiet()
	else:sfx.play("select",-4.)
	queue_redraw()

func blur() -> void:
	buttons.clear()
	if a.started and not a.won and not a.paused:pause()

func toggle_volume(toggle:=false) -> void:
	if sfx.volume>0:saved_volume=sfx.volume
	var next:int=(0 if sfx.volume>0 else saved_volume) if toggle else (sfx.volume+1)%4
	volume_changed.emit(next)
	queue_redraw()

func _browse() -> void:
	views.open()
	buttons.clear()
	a.held=Vector2.ZERO
	a.jump_buf=0.
	sfx.quiet()
	hover=-1
	queue_redraw()

func _choose_view(id:int) -> void:
	views.browsing=false
	if id>=0 and id<Views.FILES.size() and views.choice!=id:
		buttons.clear()
		a.held=Vector2.ZERO
		a.set_place(id)
		views.choice=id
		accent=Views.COLORS[id]
		sfx.play("select",-7.)
		view_changed.emit(id)
	hover=-1
	accumulator=0.
	queue_redraw()

func _hit(p:Vector2) -> int:
	if Views.OPEN.has_point(p):return 8
	for i in BUTTONS.size():
		if BUTTONS[i].has_point(p):return i
	if (a.won or a.paused) and RETRY.has_point(p):return 7
	return -1

func _input(event:InputEvent) -> void:
	if manual:return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode>=KEY_F1 and event.keycode<=KEY_F5:
		_select_skin(event.keycode-KEY_F1)
		get_viewport().set_input_as_handled()
		return
	if views.browsing:
		var answer:=-1
		if event is InputEventMouseMotion or event is InputEventMouseButton:
			answer=views.pointer(event)
		elif event is InputEventKey and event.pressed and not event.echo:
			answer=views.nav(event.keycode)
		if answer>=8:_select_skin(answer-8)
		elif answer>=0:_choose_view(answer)
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		var p:Vector2=event.position
		hover=_hit(p)
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			match hover:
				0,1,2:change(hover)
				3:pause()
				4:change(a.mode)
				5:toggle_volume()
				6:leave.emit()
				8:_browse()
				7:
					if a.paused:pause()
					else:change(a.mode)
				_:
					if p.y>95 and p.y<920:a.lure(p)
		elif a.started and event is InputEventMouseMotion and hover<0:a.lure(p)
		queue_redraw()
		return
	if not event is InputEventKey or event.echo:return
	var key:int=event.keycode
	if event.pressed:
		match key:
			KEY_E:a.action();return
			KEY_SPACE:
				if a.zip>=0:a.unhook();return
			KEY_ESCAPE:leave.emit();return
			KEY_TAB,KEY_T:_browse();return
			KEY_PAGEUP,KEY_PAGEDOWN:
				_choose_view(posmod(views.choice+(1 if key==KEY_PAGEDOWN else -1),Views.FILES.size()))
				return
			KEY_P:pause();return
			KEY_R:change(a.mode);return
			KEY_M:toggle_volume(true);return
			KEY_1,KEY_2,KEY_3:change(key-KEY_1);return
			KEY_ENTER,KEY_KP_ENTER:
				if a.won:change(a.mode)
				elif a.paused:pause()
				return
	if key in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_SPACE]:
		buttons[key]=event.pressed
		var dir:=Vector2(int(buttons.get(KEY_RIGHT,false))-int(buttons.get(KEY_LEFT,false)),int(buttons.get(KEY_DOWN,false))-int(buttons.get(KEY_UP,false)))
		a.steer(dir,key==KEY_SPACE and event.pressed)

func advance(dt:float) -> void:
	if views.browsing:return
	var prev:=a.won
	a.step(dt)
	if not prev and a.won:records[record_key()]=maxf(records.get(record_key(),0.),a.elapsed)

func _process(delta:float) -> void:
	if manual or a.paused or views.browsing:return
	accumulator+=minf(.09,delta)
	while accumulator>=1./120.:
		advance(1./120.)
		accumulator-=1./120.
	queue_redraw()

func _panel(r:Rect2,c:Color,radius:=21,shadow:=true) -> void:
	var p:=StyleBoxFlat.new()
	p.bg_color=c
	p.set_corner_radius_all(radius)
	p.anti_aliasing=true
	if shadow:
		p.shadow_color=SHADE
		p.shadow_size=6
		p.shadow_offset=Vector2(0,4)
	draw_style_box(p,r)

func _label(t:String,x:float,y:float,w:float,px:int,col:=CREAM,em:=false) -> void:
	draw_string(bold if em else font,Vector2(x,y+px*.36),t,HORIZONTAL_ALIGNMENT_CENTER,w,px,col)

func _sprite(tex:Texture2D,region:Rect2,offset:Vector2,p:Vector2,sc:float,dir:float,tilt:=0.,alpha:=1.) -> void:
	draw_set_transform(p,tilt,Vector2(-dir*sc,sc))
	draw_texture_rect_region(tex,Rect2(region.position-offset,region.size),region,Color(1,1,1,alpha))
	draw_set_transform(Vector2.ZERO)

func _ellipse(p:Vector2,r:Vector2,c:Color) -> void:
	draw_set_transform(p,0.,r/22.)
	draw_circle(Vector2.ZERO,22.,c,true,-1.,true)
	draw_set_transform(Vector2.ZERO)

func _spark(p:Vector2,r:float,c:Color) -> void:
	if r<.8:return
	draw_colored_polygon(PackedVector2Array([p+Vector2(0,-1.3*r),p+Vector2(.25*r,-.25*r),p+Vector2(r,0),p+Vector2(.23*r,.25*r),p+Vector2(0,r*1.3),p+Vector2(-.25*r,.25*r),p+Vector2(-r,0),p+Vector2(-.25*r,-.25*r)]),c)

const Muzzle=preload("res://scripts/muzzle.gd")
func _voiced(tex:Texture2D,p:Vector2,sc:float,dir:float,id:int,tilt:=0.) -> void:
	var v:Vector4=sfx.expression()
	if v==Vector4.ZERO:
		draw_set_transform(p,tilt,Vector2(-dir*sc,sc))
		coat.paint(self,id)
		draw_set_transform(Vector2.ZERO)
		return
	var mesh:=coat.mesh_for(id)
	var verts:PackedVector2Array=mesh.rest.duplicate()
	var face:PackedVector2Array=mesh.face
	var ear:PackedVector2Array=mesh.ear
	var tip:PackedVector2Array=mesh.tip
	var unit:float=mesh.unit
	var rise:=Vector2(1.55*v.z,-4.5*v.x+1.6*v.w)*unit
	for k in verts.size():
		verts[k]+=rise*face[k].x+tip[k]*v.w*13.*unit
		verts[k]+=Vector2(ear[k].x*v.z*9.,face[k].y*v.x*5.2-ear[k].y*v.y*.54)*unit
	var size:=Vector2(-dir*sc,sc)
	draw_set_transform(p,tilt,size)
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),mesh.tris,verts,PackedColorArray([Color.WHITE]),mesh.uv,PackedInt32Array(),PackedFloat32Array(),tex.get_rid())
	var mouth:Vector2=mesh.nose+rise
	var m:=coat.profile(id)
	var yaw:float=m[9]
	draw_set_transform(p+(mouth*size).rotated(tilt),tilt-dir*yaw,size*Vector2(m[10],m[11]))
	Muzzle.paint(self,v.x,coat.style,true)
	draw_set_transform(Vector2.ZERO)

func pose_id() -> int:
	if a.air():return coat.flight(a.leap_time,sqrt(2.*a.height/a.jump_g),a.duration)
	if a.windup>0:return 20 if a.windup>.10 else 9
	if a.landing>0:return 11 if a.landing>.046 else 14
	if a.won:return 12
	if absf(a.speed)>155:return coat.gait(a.stride)
	if absf(a.speed)>32:return 15 if absf(a.speed)>96 else 13
	if a.started and not a.paused and a.player.distance_to(a.paw())<80.:return 21
	if not a.started:
		var loop:=fmod(a.clock,7.6)
		if loop>2.1 and loop<2.85:return 19
		if loop>4.7 and loop<5.8:return 21 if loop>4.91 and loop<5.54 else 13
	return 10

func _pose(id:int,p:Vector2,dir:float,tilt:=0.) -> void:
	_voiced(coat.texture(id),p,coat.zoom(id),dir,id,tilt)

func _cat() -> void:
	var p:=a.cat
	var below:=a._under(p)
	var floor_y:float=a.boards[below].z
	var shadow:=1.-smoothstep(0.,359.,floor_y-p.y)
	_ellipse(Vector2(p.x,floor_y+3),Vector2(67,8),Color(.23,.112,.035,.29*shadow))
	_ellipse(Vector2(p.x,floor_y+2),Vector2(45,4),Color(.19,.11,.045,.22*shadow))
	var id:=pose_id()
	if a.air():p.y-=coat.foot_lift(id,a.leap_time,a.duration)
	if id==12:p.y+=1.25*sin(a.clock*4.4)
	var tilt:=.011*sin(a.clock*2.) if id in [10,19,21] else 0.
	if a.air():tilt=coat.pitch(id,a.leap_time/a.duration,a.face)
	elif absf(a.speed)>155:tilt=.018*sin(a.stride*TAU-.6)*a.face
	_pose(id,p,a.face,tilt)
	if not a.started:
		for j in 3:
			var x:=p.x+38+(j-1)*13
			var y:=p.y-116-5*cos(a.clock*4.)
			draw_line(Vector2(x,y),Vector2(x+6*(j-1),y-12),INK,6,true)
			draw_line(Vector2(x,y),Vector2(x+6*(j-1),y-12),accent,3,true)

func _target() -> void:
	var p:=a.player
	var dir:=a.direction
	var t:=a.clock
	if a.won and a.celebrate>.15:return
	match a.mode:
		0:
			if not a.started:p.x+=16*sin(2.6*t)
			var knot:=p+Vector2(0,-26)
			var q:=a.grip
			var stick:=Vector2(-62 if q.x>1600 else 62,-53)
			var points:=PackedVector2Array()
			for j in 18:
				var k:=j/17.
				points.append(q.lerp(knot,k)+Vector2(9*sin(t*3.)-a.velocity.x*.018,19.)*4.*k*(1.-k))
			draw_polyline(points,Color("613215"),5.,true)
			draw_polyline(points,Color("ffd899"),2.3,true)
			draw_line(q,q+stick,Color("502c24"),13,true)
			draw_line(q,q+stick,Color("efa34e"),8,true)
			draw_line(q+stick*.714,q+stick,INK,11,true)
			draw_circle(q,6.,CREAM,true,-1,true)
			_sprite(PROPS,SMALL[6],Vector2(204,1021),p,.193,-1.,clampf(a.velocity.x*.00059,-.6,.6)+.06*sin(t*6))
		1:
			var idx:int=[0,1,2,1][floori(a.flight*18)%4] if a.flight<.3 else (1 if a.started else [0,1,2,1][floori(t*9)%4])
			if not a.started:p.y+=sin(t*3.1)*6.
			var center:Vector2=[Vector2(181,233),Vector2(611,236),Vector2(1047,237)][idx]
			_sprite(PROPS,SMALL[idx],center,p,.238,dir,clampf(a.velocity.y*.00062*dir,-.28,.28))
		2:
			var idx:=5 if a.grounded<0 else (4 if absf(a.velocity.x)>47 and sin(t*29)>-.22 else 3)
			if a.grounded>=0:_ellipse(p+Vector2(0,21),Vector2(34,5),SHADE)
			_sprite(PROPS,SMALL[idx],SMALL[idx].get_center()-Vector2(29,0),p,.192,dir,-dir*1.09 if a.post>=0 else 0.)
	if not a.started:
		var q:=p+Vector2(0,60.+5.*sin(t*4))
		draw_circle(q,8.,DARK,true,-1,true)
		draw_circle(q,4.,accent,true,-1,true)

func _top() -> void:
	views.label(self)
	_panel(Rect2(517,19,642,76),DARK,37)
	for i in 3:
		var box:Rect2=BUTTONS[i]
		var x:=box.position.x
		var current:=a.mode==i
		if current or hover==i:_panel(box.grow(-3.),accent if current else Color("3e536a"),30,false)
		var r:Rect2=SMALL[[6,1,3][i]]
		_sprite(PROPS,r,r.get_center(),Vector2(x+44,56),.128 if i!=0 else .122,-1.)
		_label(str(i+1)+"   "+NAMES[i],x+67,56,126,24,INK if current else CREAM,true)
	_panel(Rect2(1206,24,442,66),DARK,30)
	for i in 4:
		var box:Rect2=BUTTONS[3+i]
		if hover==i+3:_panel(box.grow(-4.),Color("3f566e"),26,false)
		if i>0:draw_line(Vector2(box.position.x,43),Vector2(box.position.x,71),Color("ffffff44"),1.5)
		_label(["继续" if a.paused else "暂停","重来",sfx.LABELS[sfx.volume],"回到桌面"][i],box.position.x,56,box.size.x,22,CREAM,i==3)

func _finish() -> void:
	var paused:=a.paused
	if not paused:
		var u:=clampf(a.celebrate,0,1)
		for j in 24:
			var rad:=j*2.4
			var delta:=Vector2.from_angle(rad)*sqrt(u)*(106+10*(j%9))+Vector2(0,204*u*u-97*u)
			if delta.x<0.:delta.x*=minf(1.,(a.caught_at.x-14.)/190.)
			else:delta.x*=minf(1.,(1672.-a.caught_at.x-14.)/190.)
			if delta.y<0.:delta.y*=minf(1.,(a.caught_at.y-14.)/204.)
			else:delta.y*=minf(1.,(941.-a.caught_at.y-14.)/300.)
			var loc:=a.caught_at+delta
			_spark(loc,(1.-u)*10.+.05,Color(accent if j%2 else CREAM,1.-u))
		if a.celebrate<.64 or a.air() or a.landing>0:return
	draw_rect(Rect2(0,104,1672,837),Color(.051,.119,.1,.18))
	_panel(Rect2(560,277,552,274),Color("13283df7"),40)
	_spark(Vector2(646,344),15,accent)
	_spark(Vector2(1026,344),15,accent)
	_label("稍歇片刻" if paused else "玉环获胜",592,346,488,48,accent,true)
	var msg:="按 P 继续游戏" if paused else "追逐 %.1f 秒    ·    本次最长 %.1f 秒"%[a.elapsed,records.get(record_key(),0.)]
	_label(msg,585,406,502,25,CREAM)
	_panel(RETRY,accent.lightened(.24) if hover==7 else accent,29,false)
	_label("继续玩" if paused else "再来一局",RETRY.position.x,485,RETRY.size.x,26,INK,true)

func _draw() -> void:
	if not sfx:return
	views.paint(self,a.clock)
	views.props(self,a.clock)
	var high:=a.started and not a.paused and not a.won and not views.browsing and hover<0 and (a.cat.y<220. or a.player.y<156. or (a.mode==0 and a.grip.y<150))
	if high:_top()
	if not views.browsing and not a.won and not a.paused:_footnote()
	_cat()
	_target()
	if not high:_top()
	if views.browsing:
		views.gallery(self)
		return
	if a.won or a.paused:_finish()

func _footnote() -> void:
	var info:=views.hint(self)
	var text:String=info
	if not a.started:text=INTRO[a.mode]+"     /     "+info
	elif a.perk_time<=0 and a.elapsed<3.6:text=TIP[a.mode]+("     /     "+info if info!="" else "")
	if not text.is_empty():
		var alpha:=1.-.53*smoothstep(866.,901.,maxf(a.cat.y,a.player.y+21.))
		var w:=float(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x)+78
		_panel(Rect2(836-w*.5,891,w,44),Color(DARK,alpha*.94),20,false)
		_label(text,836-w*.5,912,w,23,Color(CREAM,alpha),true)

