extends RefCounted

# 巡航只移动宠物自己的小窗口。位移、步相和落点都以工作区内的足底坐标为准。
const Walk=preload("res://scripts/walk_rig.gd")
var coat:=preload("res://scripts/motion.gd").new()
var body:=Walk.new()
var front:=preload("res://scripts/turn_pose.gd").new()
var turn_phase:=0.
const WAIT:=0
const RUN:=1
const PREP:=2
const FLY:=3
const LAND:=4
const TURN:=5
const ROWS:=[.66,.38,.12,.04,.32,.65,.92,.53,.22,.82]
const CANVAS:=Vector2(318,228)
const FEET:=Vector2(159,163)
var active:=false
var rng:=RandomNumberGenerator.new()
var home:=Vector2i.ZERO
var work:=Rect2i()
var room:=Vector2.ZERO
var pos:=Vector2.ZERO
var source:=Vector2.ZERO
var target:=Vector2.ZERO
var face:=1.
var phase:=WAIT
var row:=0
var time:=0.
var age:=0.
var span:=1.
var peak:=0.
var stride:=0.
var factor:=1.
var runs:=0
var jumps:=0
var last_hit:=-1
var scaled:=Vector2i.ZERO
var rate:=1
var steps_left:=0
var turn_from:=1.
var to_jump:=false
var edge:=.0
var drive:=.0
var pitch:=.0
var coil:=.0
var airborne:=.0
var turn:=.0
var glance:=.0
var sway:=.0
var apex:=.5
var walk_unit:=60.
var previous_frame:=-1.

func start(bounds:Rect2i,origin:Vector2i,zoom:float,look:=3,tempo:=1) -> void:
	wear(look)
	rate=clampi(tempo,0,2)
	active=true
	factor=minf(zoom,minf((bounds.size.x*.78)/CANVAS.x,(bounds.size.y*.78)/CANVAS.y))
	scaled=Vector2i((CANVAS*factor).ceil())
	home=origin
	work=bounds
	room=Vector2(bounds.size-scaled)
	pos=Vector2(origin-bounds.position-anchor()).clamp(Vector2.ZERO,room)
	face=-1. if pos.x>room.x*.5 else 1.
	jumps=0
	runs=0
	stride=0.
	row=rng.randi_range(0,ROWS.size()-1)
	phase=WAIT
	age=0.
	time=0.
	steps_left=2
	span=1.12
	drive=0.
	coil=0.
	turn=0.
	turn_phase=0.
	airborne=0.
	pitch=0.
	glance=0.
	sway=0.
	to_jump=false
	last_hit=-1
	previous_frame=-1.

func anchor() -> Vector2i:
	return Vector2i((FEET*factor).round())

func corner() -> Vector2i:
	return work.position+Vector2i(pos.round()).clamp(Vector2i.ZERO,work.size-scaled)

func _enter(next:int,seconds:float) -> void:
	phase=next
	age=0.
	span=seconds

func _rest() -> void:
	drive=0.
	coil=0.
	pitch=0.
	airborne=0.
	sway=0.
	glance=rng.randf_range(-1.,1.)
	_enter(WAIT,rng.randf_range(4.2,8.8)*[1.65,1.,.72][rate])

func _ahead() -> float:
	return room.x-pos.x if face>0 else pos.x

func _depart() -> void:
	to_jump=steps_left<=0
	# 先看向下一处落脚点。只在当前方向放不下一个小行程时折返。
	var need:=minf(room.x*.44,(280. if to_jump else 175.)*factor)
	if _ahead()<need:
		turn_from=face
		_enter(TURN,[2.42,2.18,1.92][rate])
	else:_move()

func _move() -> void:
	turn=0.
	turn_phase=0.
	if to_jump:
		_jump()
		return
	runs+=1
	steps_left-=1
	source=pos
	# 每个身体尺寸都有独立的步长。缩小窗口或切换到宽屏不再加快迈腿频率。
	walk_unit=body.unit
	var hz:float=rng.randf_range(1.28,1.53)*[.80,1.,1.14][rate]
	var v:=walk_unit*factor*hz
	var distance:=minf(_ahead(),v*rng.randf_range(3.3,6.2))
	if _ahead()-distance<82.*factor:distance=_ahead()
	target=source+Vector2(face*distance,0.)
	var duration:=distance/maxf(1.,v)
	edge=minf(.64,duration*.48)
	_enter(RUN,maxf(.8,duration+edge))
	edge/=span

func _jump() -> void:
	jumps+=1
	steps_left=rng.randi_range(2,3)
	source=pos
	var y:float=room.y*ROWS[row]
	if absf(y-source.y)<room.y*.1:
		row=(row+1)%ROWS.size()
		y=room.y*ROWS[row]
	row=(row+1)%ROWS.size()
	target=source+Vector2(face*minf(_ahead(),rng.randf_range(255.,425.)*sqrt(factor)),0.)
	target.y=clampf(y,maxf(0.,source.y-285.*sqrt(factor)),minf(room.y,source.y+335.*sqrt(factor)))
	peak=maxf(0.,source.y-target.y)+minf(minf(source.y,target.y),rng.randf_range(45.,91.)*sqrt(factor))
	_enter(PREP,.62)

func tick(dt:float,bank=null) -> void:
	# 保留跨越落地和转身边界的帧余量，避免低帧率直接漏掉收步。
	var left:=dt
	while left>.000001:
		var part:=minf(left,maxf(0.,span-age))
		left-=part
		time+=part
		age+=part
		var u:=clampf(age/span,0.,1.)
		_sample(u,bank)
		if age<span-.000001:break
		match phase:
			WAIT:_depart()
			TURN:
				face=-turn_from
				_move()
			RUN:
				pos=target
				_rest()
			PREP:
				var up:=sqrt(peak)
				var down:=sqrt(maxf(0.,peak+target.y-source.y))
				apex=up/maxf(.001,up+down)
				_enter(FLY,maxf(.76,(up+down)*sqrt(2./(1450.*sqrt(factor)))))
				if bank:bank.play("leap",-16.)
			FLY:
				pos=target
				_enter(LAND,.64)
				if bank:bank.play("land",-17.)
			LAND:_rest()

# 对缓入缓出的速度曲线积分。慢速起步、均速落爪、最后半步逐渐收回。
func _sample(u:float,bank) -> void:
	match phase:
		WAIT:sway=glance*sin(PI*u)*sin(PI*u)
		RUN:
			var a:=minf(u,1.-u)
			var t:=u-edge*.5
			if a<edge:
				var k:=a/edge
				var ramp:=edge*k*k*k*(1.-k*.5)
				t=ramp if u<.5 else 1.-edge-ramp
			var last:=pos.x
			pos=source.lerp(target,clampf(t/(1.-edge),0.,1.))
			var prev:=floori(stride)
			stride+=absf(pos.x-last)/(walk_unit*factor)
			drive=smoothstep(0.,edge,a)
			if bank and rate==2 and drive>.8 and floori(stride)!=prev and floori(stride)%5==0:bank.play("step",-23.)
		TURN:
			turn_phase=u
			turn=smoothstep(.035,.455,minf(u,1.-u))
			face=turn_from if u<.5 else -turn_from
		PREP:coil=smoothstep(.0,.68,u)*(1.-smoothstep(.68,1.,u))
		FLY:
			var dy:=lerpf(-sqrt(peak),sqrt(maxf(.0,peak+target.y-source.y)),u)
			pos.x=lerpf(source.x,target.x,u)
			pos.y=clampf(source.y+dy*dy-peak,0.,room.y)
			airborne=sin(PI*u)
			pitch=airborne*clampf(1.16*(apex-u),-.34,.34)
		LAND:coil=.77*smoothstep(0.,.22,u)*(1.-smoothstep(.22,1.,u))

# 用于轮廓刷新与采样验收，永远不以离散帧替换画稿。
func frame() -> int:
	if phase==RUN:return floori(fposmod(stride,1.)*8.)
	if phase==FLY:return 8+mini(4,floori(age/span*5.))
	if phase==PREP:return 13
	if phase==LAND:return 14
	if phase==TURN:return 15
	return 16

func wear(id:int) -> void:
	if coat.style==id:return
	coat.bind_skin(id)
	body.bind(coat)
	front.bind(id)
	last_hit=-1
	previous_frame=-1.

func _pose() -> void:
	if previous_frame==time:return
	body.pose(time,stride,drive,turn,coil,airborne,pitch,sway,turn_phase)
	previous_frame=time

func draw(c:CanvasItem) -> void:
	_pose()
	c.draw_set_transform(FEET*factor,0.,Vector2(-face,1.)*factor)
	if turn<.822:body.draw(c)
	c.draw_set_transform(Vector2.ZERO)
	if turn>.18:front.draw(c,FEET*factor,factor,turn,face,turn_phase)

func outline_key() -> int:
	var code:=frame()*2+int(face<0)+128*roundi(pitch*15.)+4096*roundi(turn*10.)
	# 休息时尾巴也会摆动。每 125 毫秒更新轮廓即可覆盖旧点到新点的位移。
	return code+65536*(int(time*8.)%4)

func hit() -> PackedVector2Array:
	_pose()
	return body.hull(FEET,factor,face)
