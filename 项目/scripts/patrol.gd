extends RefCounted

# 巡航只移动宠物自己的小窗口。位移、步相和落点都以工作区内的足底坐标为准。
const Walk=preload("res://scripts/patrol_body.gd")
const Rhythm=preload("res://scripts/patrol_rhythm.gd")
var beat:=Rhythm.new()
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
var stride_start:=.0
var turn_next:=false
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
	beat.reset()
	beat.lead=2*rng.randi_range(0,1)
	turn_next=false
	turn_from=face
	stride_start=0.
	span=1.39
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
	var landed:=phase==LAND
	drive=0.
	coil=0.
	pitch=0.
	airborne=0.
	sway=0.
	turn=0.
	turn_phase=0.
	beat.pulse=0.
	var duration:=beat.choose_rest(rng,rate,landed)
	glance=beat.watch
	turn_from=face
	to_jump=steps_left<=0
	var need:=minf(room.x*.44,(230. if to_jump else 125.)*factor)
	var room_behind:=room.x-_ahead()
	var reverse:=room_behind>need*1.42 and runs-beat.last_turn>=3 and rng.randf()<.31
	turn_next=_ahead()<need or reverse
	_enter(WAIT,duration)

func _ahead() -> float:
	return room.x-pos.x if face>0 else pos.x

func _depart() -> void:
	if turn_next:
		beat.last_turn=runs
		if beat.rest!=Rhythm.SEAT:
			turn_from=face
			_enter(TURN,[2.44,2.19,1.94][rate]*rng.randf_range(.93,1.1))
			return
		# 面向玩家小坐时已完成换边，不再紧接着转第二次。
		face=-turn_from
	_move()

func _move() -> void:
	turn=0.
	turn_phase=0.
	turn_next=false
	if to_jump:
		_jump()
		return
	beat.plan(rng,rate,runs==0)
	runs+=1
	steps_left-=1
	source=pos
	walk_unit=body.unit*beat.length
	var planned:=beat.distance()*walk_unit*factor
	var distance:=minf(_ahead(),planned)
	target=source+Vector2(face*distance,0.)
	stride_start=stride
	# 短屏上缩短行程和时间，不通过加快踏步填满屏幕。
	_enter(RUN,maxf(2.18 if beat.gait==Rhythm.PAUSE else 1.58,beat.seconds*distance/planned))

func _jump() -> void:
	jumps+=1
	steps_left=rng.randi_range(2,3)
	source=pos
	beat.choose_jump(rng,rate,source.y/sqrt(factor))
	var kind:=beat.jump
	var y:float=room.y*ROWS[row]
	if kind==Rhythm.CROSS:
		if absf(y-source.y)<room.y*.1:row=(row+1)%ROWS.size()
		y=room.y*ROWS[row]
		row=(row+1)%ROWS.size()
	elif kind==Rhythm.HOP:y=source.y+rng.randf_range(-27.,33.)*factor
	else:y=source.y+rng.randf_range(-62.,108.)*factor
	var range_x:=rng.randf_range([93.,254.,184.][kind],[157.,426.,269.][kind])
	target=source+Vector2(face*minf(_ahead(),range_x*sqrt(factor)),0.)
	target.y=clampf(y,maxf(0.,source.y-285.*sqrt(factor)),minf(room.y,source.y+335.*sqrt(factor)))
	var height:=rng.randf_range([60.,55.,32.][kind],[93.,96.,48.][kind])
	peak=maxf(0.,source.y-target.y)+minf(minf(source.y,target.y),height*sqrt(factor))
	_enter(PREP,[.54,.74,1.08][kind])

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
				_enter(FLY,maxf([.71,.82,.68][beat.jump],(up+down)*sqrt(2./(1450.*sqrt(factor)))))
				if bank:bank.play("leap",-16.)
			FLY:
				pos=target
				_enter(LAND,[.54,.71,.81][beat.jump])
				if bank:bank.play("land",-17.)
			LAND:_rest()

# 转向中间的短暂停顿也可延长为面向玩家的一次小坐。
func _yaw(u:float,swap:bool) -> void:
	turn_phase=u
	turn=smoothstep(.035,.455,minf(u,1.-u))
	face=-turn_from if swap and u>=.5 else turn_from

func _sample(u:float,bank) -> void:
	match phase:
		WAIT:
			sway=glance*sin(PI*u)**2
			if beat.rest==Rhythm.SEAT:
				var side:=minf(1.23,span*.31)
				var t:=clampf(age/side,0.,1.)*.5+.5*clampf((age-span+side)/side,0.,1.)
				_yaw(t,turn_next)
		RUN:
			var dt_frac:=beat.sample(u)
			var prev:=floori(stride)
			pos=source.lerp(target,dt_frac)
			stride=stride_start+source.distance_to(target)*dt_frac/(walk_unit*factor)
			drive=smoothstep(0.,.48,beat.pulse)
			if bank and rate==2 and drive>.8 and floori(stride)!=prev and floori(stride)%5==0:bank.play("step",-23.)
		TURN:_yaw(u,true)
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
	body.follow(self)
	previous_frame=time

func feet() -> Vector2:
	# 窗口只能按整数像素定位，剩下的小数位留在画布上，慢走也能连续落脚。
	return FEET*factor+(pos-pos.round())

func draw(c:CanvasItem) -> void:
	_pose()
	c.draw_set_transform(feet(),0.,Vector2(-face,1.)*factor)
	if turn<.88:body.draw(c)
	c.draw_set_transform(Vector2.ZERO)
	if turn>.18:front.draw(c,feet(),factor,turn,face,turn_phase,body.seated,time)

func outline_key() -> int:
	var code:=frame()*2+int(face<0)+128*roundi(pitch*15.)+4096*roundi(turn*48.)
	# 换侧时背线和尾巴移动很快，按转角细分刷新。平时只需每 125 毫秒补一次尾尖位移。
	return code+262144*(int(time*8.)%4)

func hit() -> PackedVector2Array:
	_pose()
	return body.hull(feet()/factor,factor,face)
