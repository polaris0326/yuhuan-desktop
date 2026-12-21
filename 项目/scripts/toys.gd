extends RefCounted

# 统一使用坐高 160 的局部坐标。所有物理量与显示器的缩放独立。
const STRING := 1
const BALL := 2
const WHEEL := 3
const SPRING := 4
const BUBBLE := 5
const MOUSE := 6
const MOTH := 7
var rest_mouse:=0.0
var burst:=0.0
const AREA := Vector2(470, 250)
const FLOOR_Y := 226.0
const BALL_R := 15.0
const HUB := Vector2(157, 160)
const RADIUS := 62.0
const LENGTH := 69.0
const RAISED_PADS := [Vector2(.065,.065),Vector2(.07,.2),Vector2(.085,.35),Vector2(.062,.106),Vector2(.068,.10)]
const LOW_PADS := [Vector2(.046,.90),Vector2(.059,.89),Vector2(.062,.88),Vector2(.044,.9),Vector2(.048,.89)]

var zoom := 1.0
var mode := 0
var clock := 0.0
var prop := Vector2.ZERO
var handle := Vector2.ZERO
var velocity := Vector2.ZERO
var rotation := 0.0
var spin := 0.0
var held := false
var pull_offset := Vector2.ZERO
var last_cursor := Vector2.ZERO
var down := Vector2.ZERO
var cursor_v := Vector2.ZERO
var reach_height := 78.0
var home := Vector2(213,213)
var wait := .0
var strike := .0
var pad := Vector2.ZERO
var contact := Vector2.ZERO
var hits := 0
var particles: Array[Dictionary] = []

func start(kind: int) -> void:
	mode = kind
	clock = 0
	held = false
	rotation = 0
	spin = 0
	wait = .4
	strike = 0
	hits = 0
	particles.clear()
	contact = Vector2.ZERO
	rest_mouse=0
	burst=0
	velocity = Vector2.ZERO
	match mode:
		STRING:
			handle = Vector2(222, maxf(16,reach_height-68))
			prop = handle + Vector2(-54,42)
			velocity = Vector2(120,0)
		BALL:
			prop = Vector2(52,123)
			velocity = Vector2(175,-32)
		WHEEL:
			prop = HUB
			spin = 2.1
		SPRING:
			prop=Vector2(112,97)
			velocity=Vector2(16,5)
		BUBBLE:
			_new_bubble()
		MOUSE:
			prop=Vector2(48,FLOOR_Y-12)
			velocity=Vector2(90,0)
		MOTH:
			prop=Vector2(73,86)

func grab(p: Vector2) -> bool:
	if mode == 0:
		return false
	if mode == WHEEL and p.distance_to(HUB)>RADIUS+8:
		return false
	if mode == BALL and p.distance_to(prop)>BALL_R+11:
		return false
	if mode == STRING and Geometry2D.get_closest_point_to_segment(p,handle,prop).distance_to(p)>25:
		return false
	if mode in [SPRING,BUBBLE,MOUSE,MOTH] and (prop.distance_to(p)>29 or burst>0): return false
	held = true
	pull_offset = (handle if mode==STRING else prop)-p
	last_cursor = p
	down = p
	cursor_v = Vector2.ZERO
	wait = .12
	return true

func drag(p: Vector2, dt: float) -> void:
	if not held: return
	var v := (p-last_cursor)/maxf(.004,dt)
	cursor_v = cursor_v.lerp(v.limit_length(1150),.67)
	if mode == BALL:
		prop = (p+pull_offset).clamp(Vector2(20,22),Vector2(233,FLOOR_Y-BALL_R))
	elif mode == STRING:
		handle = (p+pull_offset).clamp(Vector2(84,17),Vector2(318,132))
	elif mode in [SPRING,BUBBLE,MOUSE,MOTH]:
		prop=(p+pull_offset).clamp(Vector2(38,29),Vector2(254,FLOOR_Y-17))
		velocity=Vector2.ZERO
		rest_mouse=0
	elif mode == WHEEL and last_cursor.distance_to(HUB)>7 and p.distance_to(HUB)>7:
		var a := (last_cursor-HUB).angle_to(p-HUB)
		rotation += a
		spin = clampf(a/maxf(dt,.004),-14,14)
	last_cursor = p

func release() -> void:
	if not held: return
	held = false
	var tap := down.distance_to(last_cursor)<5
	if mode==BALL:
		velocity = Vector2(235,-290) if tap else cursor_v.limit_length(840)
	elif mode==STRING:
		velocity += Vector2(275,-45) if tap else cursor_v*.23
	elif mode==SPRING:
		velocity=Vector2(-432,131) if tap else cursor_v.limit_length(560)
	elif mode==BUBBLE:
		if tap: burst=.43
		else: velocity=cursor_v.limit_length(340)
	elif mode==MOUSE:
		velocity=Vector2(307,-155) if tap else cursor_v.limit_length(360)
	elif mode==MOTH:
		velocity=Vector2(-380,-241) if tap else cursor_v.limit_length(420)
	elif mode==WHEEL and tap:
		spin = 8 if down.x>=HUB.x else -8
	wait = 0

func _touch(point: Vector2) -> void:
	contact = point
	strike = .34
	wait = 1.0 if mode!=WHEEL else 2.1+.84*(1+sin(clock*5.37))
	hits += 1
	for j in range(5):
		particles.append({"p":point, "v":Vector2(100+4*j,0).rotated(-2.72+j*.57), "t":.32})

func step(dt: float) -> void:
	clock += dt
	wait = maxf(0,wait-dt)
	strike = maxf(0,strike-dt)
	for i in range(particles.size()-1,-1,-1):
		var dot: Dictionary = particles[i]
		dot.t -= dt
		dot.v += Vector2.DOWN*dt*250
		dot.p += dot.v*dt
		if dot.t<0: particles.remove_at(i)
	match mode:
		BALL: _ball(dt)
		STRING: _string(dt)
		WHEEL: _wheel(dt)
		SPRING: _flower(dt)
		BUBBLE: _bubble(dt)
		MOUSE: _windup(dt)
		MOTH: _moth(dt)

func _ball(dt: float) -> void:
	if not held:
		velocity.y += 850*dt
		prop += velocity*dt
		if prop.y>FLOOR_Y-BALL_R:
			prop.y = FLOOR_Y-BALL_R
			velocity.y = -velocity.y*.61 if velocity.y>46 else 0.0
			velocity.x = move_toward(velocity.x,0,64*dt)
		if prop.y<18:
			prop.y=18
			velocity.y=absf(velocity.y)*.62
		if prop.x<18:
			prop.x=18
			velocity.x=absf(velocity.x)*.84
		if prop.x>256:
			prop.x=256
			velocity.x=-absf(velocity.x)*.72
		rotation += velocity.x*dt/BALL_R
	if not held and wait<=0 and prop.x>=198 and prop.x<231 and prop.y>187:
		_touch(prop+Vector2(11,1))
		velocity = Vector2(-276-25*sin(clock*3.1),-190-64*cos(clock*4))
	if not held and absf(velocity.x)<3 and prop.y>=FLOOR_Y-BALL_R-.1 and wait<=0:
		velocity.x = 190
		wait = .15

func _string(dt: float) -> void:
	velocity += Vector2(0,780)*dt
	velocity *= exp(-.57*dt)
	prop += velocity*dt
	var v := prop-handle
	if v.length()>LENGTH:
		var direction := v.normalized()
		prop = handle+direction*LENGTH
		velocity -= direction*maxf(direction.dot(velocity),0)
	if prop.y<15:
		prop.y=15
		velocity.y=absf(velocity.y)*.5
	if prop.x<14:
		prop.x=14
		velocity.x=absf(velocity.x)*.6
	if wait<=0 and absf(prop.x-home.x)<21 and absf(prop.y-reach_height)<21:
		_touch(prop)
		velocity=Vector2(-292,-104)
	elif not held and wait<=0 and velocity.length()<12 and absf(prop.x-handle.x)<7:
		velocity.x=198
		wait=.32

func _wheel(dt: float) -> void:
	if not held:
		rotation = fmod(rotation+spin*dt,TAU)
		spin = move_toward(spin*exp(-.85*dt),0,.38*dt)
	if wait<=0 and not held and absf(spin)<2.2:
		_touch(HUB+Vector2(48,38))
		spin = -7 if sin(clock*2.8)<0 else 7

func aim() -> Vector2:
	if strike>0: return contact
	if mode==WHEEL: return HUB+Vector2(48,38)
	if mode==BALL: return prop+Vector2(11,1)
	if mode==MOUSE: return prop+Vector2(12,-1)
	return prop

func preparation() -> float:
	if strike>0: return smoothstep(.018,.30,strike)
	if mode==WHEEL:
		return 1-smoothstep(.0,.52,wait) if not held else .16
	var dist:=home.distance_to(aim())
	var anticipation:=1.0-smoothstep(19.0,94.0,dist)
	return anticipation*(1.0-smoothstep(.0,.6,wait))

func origin(sz: Vector2, style: int) -> Vector2:
	pad=RAISED_PADS[style] if high_pose() else LOW_PADS[style]
	var base:=Vector2(229 if high_pose() else 211,FLOOR_Y-sz.y)
	if mode==WHEEL: base.x=201
	home=Vector2(base.x,base.y+sz.y*pad.y)
	if mode==STRING and not held:
		var dy:=maxf(16.0,home.y-68.0)-handle.y if clock==0 else home.y-reach_height
		if clock==0 or absf(dy)>.01:
			handle.y+=dy
			prop.y+=dy
	reach_height=home.y
	return base-Vector2(pad.x*sz.x,0)

func _ball_art(c: CanvasItem) -> void:
	c.draw_set_transform(prop*zoom,rotation,Vector2.ONE*zoom)
	c.draw_circle(Vector2.ZERO,BALL_R+1.4,Color("76343a"))
	c.draw_circle(Vector2.ZERO,BALL_R,Color("c7584e"))
	c.draw_circle(Vector2(-1,-2),BALL_R-2,Color("ef8862"))
	for i in [-1,1]:
		var pts:=PackedVector2Array()
		for j in range(15):
			var theta:=float(j)*PI/14.0
			pts.append(Vector2(sin(theta)*8*i,cos(theta)*14))
		c.draw_polyline(pts,Color("ffeab4"),2.3,true)
	c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*zoom)
	c.draw_circle(prop-Vector2(5,6),2.9,Color("fff6e9"))

func _rope_art(c: CanvasItem) -> void:
	var lateral := (prop-handle).orthogonal().normalized()*minf(15,maxf(0,LENGTH-prop.distance_to(handle))*.2)
	var arc:=PackedVector2Array()
	for i in range(17):
		var u:=float(i)/16
		arc.append(handle.lerp(prop,u)+lateral*sin(PI*u))
	c.draw_polyline(arc,Color("583b38"),3.5,true)
	c.draw_polyline(arc,Color("f8d494"),1.7,true)
	c.draw_circle(handle,10,Color("663e28"))
	c.draw_circle(handle,7,Color("b67045"))
	c.draw_circle(handle,3,Color("fce5ad"))
	c.draw_set_transform(prop*zoom,(prop-handle).angle()-PI*.5-clampf(velocity.x*.001,-.32,.32),Vector2.ONE*zoom)
	for i in range(3):
		var theta:float=(i-1)*.48
		var shape:=PackedVector2Array()
		for v in [Vector2(0,1),Vector2(5,8),Vector2(5,14),Vector2(1,23),Vector2(-4,15),Vector2(-5,9)]:
			shape.append(v.rotated(theta))
		c.draw_colored_polygon(shape,[Color("3d9b99"),Color("fcbe5a"),Color("e27153")][i])
		c.draw_line(Vector2.ZERO,Vector2(0,18).rotated(theta),Color("fff6dc"),1,true)
	c.draw_circle(Vector2.ZERO,8,Color("823634"))
	c.draw_circle(Vector2(0,-1),6.5,Color("f08262"))
	c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*zoom)

func _wheel_art(c: CanvasItem) -> void:
	c.draw_style_box(_base_style(),Rect2(HUB.x-78,FLOOR_Y-11,156,13))
	c.draw_set_transform(HUB*zoom,rotation,Vector2.ONE*zoom)
	for ring in [[64,"643c2b"],[61,"a16441"],[57,"d2985d"],[51,"885337"],[47,"e5b57b"],[37,"ce8959"],[32,"f3ce93"]]:
		c.draw_circle(Vector2.ZERO,ring[0],Color(ring[1]))
	for j in range(56):
		var v:=Vector2.RIGHT.rotated(TAU*j/56.0)
		c.draw_line(v*39,v.rotated(.065)*50,Color("905737"),1.4,true)
		if j%7==0:
			c.draw_circle(v*55,1.75,Color("ffe5ac"))
	for j in range(5):
		var v:=Vector2.RIGHT.rotated(TAU*j/5.0)
		c.draw_line(v*10,v*31,Color("b67043"),6,true)
	c.draw_circle(Vector2.ZERO,15,Color("633625"))
	c.draw_circle(Vector2.ZERO,12,Color("42988a"))
	c.draw_circle(Vector2.ZERO,4,Color("fff0be"))
	c.draw_circle(Vector2(0,-55),5,Color("b2382c"))
	c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*zoom)

var wood: StyleBoxFlat
func _base_style() -> StyleBoxFlat:
	if wood==null:
		wood=StyleBoxFlat.new()
		wood.bg_color=Color("9e6343")
		wood.border_color=Color("573429")
		wood.set_border_width_all(2)
		wood.set_corner_radius_all(6)
	return wood

func draw(c: CanvasItem,with_sparks:=true) -> void:
	match mode:
		BALL: _ball_art(c)
		STRING: _rope_art(c)
		WHEEL: _wheel_art(c)
		SPRING: _spring_art(c)
		BUBBLE: _bubble_art(c)
		MOUSE: _mouse_art(c)
		MOTH: _wings(c)
	if with_sparks:sparks(c)

func sparks(c:CanvasItem) -> void:
	for particle in particles:
		var alpha:=clampf(particle.t/.265,0.,1.)*smoothstep(.0,.042,.32-particle.t)
		var v:Vector2=particle.v.normalized()
		c.draw_line(particle.p+v*6.,particle.p+v*11.,Color(1,.75,.28,alpha),3*alpha,true)

# 新玩具使用同一坐标系和同一只爪的落点，物理、命中和绘制共用 prop。
func high_pose() -> bool:
	return mode in [STRING,SPRING,BUBBLE,MOTH]

func _flower(dt:float) -> void:
	if held: return
	var target:=home+Vector2(-11+7*sin(clock*2.6),6+4*cos(clock*3))
	velocity+=((target-prop)*19.4-velocity*3.42)*dt
	prop+=velocity.limit_length(333.)*dt
	if prop.y<22 or prop.y>FLOOR_Y-17:
		prop.y=clampf(prop.y,22,FLOOR_Y-17)
		velocity.y*=-.37
	if prop.x<24 or prop.x>267:
		prop.x=clampf(prop.x,24,267)
		velocity.x*=-.45
	if wait<=0 and prop.distance_to(home)<18.0:
		_touch(prop)
		velocity=Vector2(-315,-53+sin(clock*2.3)*71)
		wait=1.75

func _bubble(dt:float) -> void:
	if burst>0:
		burst-=dt
		if burst<=0:
			_new_bubble()
		return
	if not held:
		var t:=1-exp(-2.15*dt)
		var target:=home+Vector2(-4,0)
		prop=prop.lerp(target,t)+Vector2(sin(clock*5)*26,0)*dt+velocity*dt
		velocity*=exp(-dt*4.35)
		prop=prop.clamp(Vector2(22,24),Vector2(260,213))
	if wait<=0 and prop.distance_to(home)<19:
		_touch(prop)
		burst=.46
		held=false

func _new_bubble() -> void:
	prop=Vector2(50+22*cos(clock*2.14),202)
	velocity=Vector2(0,-14)
	wait=.49

func _windup(dt:float) -> void:
	if held: return
	var level:=FLOOR_Y-12
	velocity.y+=572*dt
	prop+=velocity*dt
	if prop.y>=level:
		prop.y=level
		velocity.y=0
	if prop.x<36:
		prop.x=36
		velocity.x=0
		rest_mouse=.42+.25*(1+sin(clock))
	if rest_mouse>0:
		rest_mouse-=dt
		if rest_mouse<=0: velocity.x=80
	elif velocity.x>=0:
		velocity.x=move_toward(velocity.x,174+64*cos(clock*9),334*dt)
	if prop.y<=20: velocity.y=absf(velocity.y)
	if prop.x>192 and prop.y>189 and wait<=0:
		prop.x=minf(prop.x,209)
		_touch(prop+Vector2(12,-1))
		velocity=Vector2(-214,-94)
		wait=1.0
	elif prop.x>225: velocity.x=-154
	rotation+=absf(velocity.x)*.042*dt

func _moth(dt:float) -> void:
	if held: return
	var t:=clock*2.3
	var target:=home+Vector2(-84*(1+cos(t)),sin(t)*46-11*sin(t*3))
	var accel:Vector2=(target-prop)*57-velocity*12.1
	velocity=(velocity+accel*dt).limit_length(349.)
	prop=(prop+velocity*dt).clamp(Vector2(22,22),Vector2(255,202))
	if prop.distance_to(home)<18 and wait<=0:
		_touch(prop)
		velocity=Vector2(-274,-184)
		wait=1.48

func _spring_art(c:CanvasItem) -> void:
	var mount:=Vector2(165,FLOOR_Y-6)
	c.draw_style_box(_base_style(),Rect2(mount.x-39,mount.y-4,78,11))
	c.draw_line(mount-Vector2(34,1),mount+Vector2(34,-1),Color("fac580"),3,true)
	var coil:=PackedVector2Array()
	var normal:=(prop-mount).orthogonal().normalized()
	for j in 111:
		var t:=float(j)/110
		coil.append(mount.lerp(prop,t)+normal*(5*sin(t*TAU*11)-16*sin(PI*t)))
	c.draw_polyline(coil,Color("364652"),4.5,true)
	c.draw_polyline(coil,Color("9fe1c9"),2.3,true)
	c.draw_set_transform(prop*zoom,(prop-mount).angle()+PI*.5,Vector2.ONE*zoom)
	for j in 8:
		var p:=Vector2(12,0).rotated(j*PI/4)
		c.draw_circle(p,7.2,Color("a65535"),true,-1,true)
		c.draw_circle(p,5.8,Color("fff1cd") if j%2 else Color("ffe3b3"),true,-1,true)
	c.draw_circle(Vector2.ZERO,10.3,Color("bb5a35"),true,-1,true)
	c.draw_circle(Vector2(0,-.7),8.3,Color("ffb73e"),true,-1,true)
	c.draw_circle(Vector2(-2.3,-3.4),2.4,Color("fff1a5"))
	c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*zoom)

func _soap(c:CanvasItem,p:Vector2,r:float,alpha:float) -> void:
	c.draw_circle(p,r,Color(.23,.8,.98,alpha*.21),true,-1,true)
	c.draw_circle(p,r,Color(.62,.97,.98,.9*alpha),false,1.65,true)
	c.draw_arc(p,r-1.0,.0,2.26,20,Color(1,.56,.76,alpha),2.3,true)
	c.draw_arc(p,r*.80,3.45,4.61,12,Color(.96,1,1,alpha),maxf(1,r*.136),true)
	c.draw_circle(p+Vector2(.51,-.32)*r,r*.132,Color(1,1,.92,alpha))
	c.draw_arc(p,r*.83,1.0,1.77,8,Color(1,.88,.46,alpha),1.7,true)

func _bubble_art(c:CanvasItem) -> void:
	c.draw_style_box(_base_style(),Rect2(18,FLOOR_Y-29,47,30))
	c.draw_rect(Rect2(20,FLOOR_Y-24,43,20),Color("4baba0"))
	c.draw_circle(Vector2(42,FLOOR_Y-15),6.4,Color("ffe6b2"),true,-1,true)
	c.draw_circle(Vector2(42,FLOOR_Y-15),3.6,Color("ff9787"))
	for i in 3:
		var f:=fmod(clock*.48+i*.33,1)
		_soap(c,Vector2(42+86*f+sin(6*f+i)*14,192-f*97),5+4.7*f,sin(PI*f))
	if burst>0:
		var q:=1-burst/.46
		for i in 10:
			var p:=Vector2.RIGHT.rotated(i*TAU/10)
			c.draw_line(prop+p*(15+q*25),prop+p*(22+q*25),Color(.77,.97,1,1-q),2,true)
	else:
		_soap(c,prop,19+sin(clock*6),1)

func _mouse_art(c:CanvasItem) -> void:
	var dir:=1.0 if velocity.x>=0 else -1.0
	c.draw_set_transform(prop*zoom,0,Vector2(dir,1)*zoom)
	var tail_pts:=PackedVector2Array()
	for i in 15:
		tail_pts.append(Vector2(-15-i*1.32,2+sin(i*.31+clock*7)*3))
	c.draw_polyline(tail_pts,Color("ed9777"),2.65,true)
	var bronze:=Color("88552f")
	var gold:=Color("ffd46c")
	var key:=Vector2(-7,-18)
	c.draw_line(Vector2(-7,-6),key,bronze,3.4,true)
	for j in [-1,1]:
		var r:=key+Vector2(j*4.1*cos(rotation),0)
		c.draw_circle(r,4.9,bronze,false,2.55,true)
		c.draw_circle(r,4.9,gold,false,1.44,true)
	for j in [-1,1]:
		var hub:=Vector2(8*j,8)
		c.draw_circle(hub,5.4,Color("363141"),true,-1,true)
		c.draw_circle(hub+Vector2(1,0).rotated(rotation),2.4,gold)
	var shape:=PackedVector2Array()
	for i in 33:
		var v:=TAU*i/32
		shape.append(Vector2(cos(v)*18,sin(v)*10+cos(v)*1.7))
	c.draw_colored_polygon(shape,Color("62bbb1"))
	c.draw_polyline(shape,Color("324350"),1.9,true)
	c.draw_circle(Vector2(3,-9),6.9,Color("324350"),true,-1,true)
	c.draw_circle(Vector2(3,-9),5.2,Color("f2a889"),true,-1,true)
	c.draw_circle(Vector2(10,-1),2.4,Color("2c2b37"),true,-1,true)
	c.draw_circle(Vector2(17.5,2),2.5,Color("e97059"),true,-1,true)
	c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*zoom)

func _wings(c:CanvasItem) -> void:
	var k:float=.43+.57*absf(sin(clock*13.4))
	c.draw_set_transform(prop*zoom,clampf(velocity.x*.002,-.53,.53),Vector2.ONE*zoom)
	for s in [-1,1]:
		var side:float=s*k
		for j in 2:
			var shape:=PackedVector2Array()
			for i in 31:
				var a:=TAU*i/30
				var d:=Vector2(cos(a)*(8.9 if j==0 else 7.6),sin(a)*(13 if j==0 else 8)).rotated(.74 if j==0 else -.8)
				shape.append((d+Vector2(10,-8 if j==0 else 7))*Vector2(side,1))
			c.draw_colored_polygon(shape,Color("7cd8e1") if j==0 else Color("a6a6e9"))
			c.draw_polyline(shape,Color("334560"),2,true)
		c.draw_circle(Vector2(13*side,-10),3.9*k,Color("fff3cb"))
		c.draw_circle(Vector2(11*side,8),2.8*k,Color("fcbd91"))
		c.draw_line(Vector2(0,-6),Vector2(5*s,-14),Color("353548"),1.4,true)
	c.draw_line(Vector2(0,-8),Vector2(0,8),Color("33384c"),4.5,true)
	c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*zoom)

