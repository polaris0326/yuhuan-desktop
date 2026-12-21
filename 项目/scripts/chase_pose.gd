extends "res://scripts/walk_rig.gd"

# 猫屋的物理位置仍以平台上的脚底为准。动画只读取跳跃轨迹，绝不回写碰撞与胜负判定。
const Muzzle=preload("res://scripts/muzzle.gd")
var front_pose:=preload("res://scripts/turn_pose.gd").new()
var last_time:=-1.
var heading:=1.
var travel:=.0
var aim:=.0
var neck_pitch:=.0
var jaw:=Vector2.ZERO
var mouth_size:=Vector2.ZERO
var mouth_angle:=0.

func dress(coat) -> void:
	bind(coat)
	front_pose.bind(coat.style)
	var m:Array=coat.profile(10)
	var sc:float=coat.zoom(10)*1.036
	jaw=(coat.body_point(10,Vector2(m[0],m[1]))-coat.pivot(10))*sc
	mouth_angle=m[9]
	mouth_size=Vector2(m[10],m[11])*sc
	last_time=-1.

# 跑步时前后脚分两组着地。肘部和膝关节有各自的屈伸区间，身体在换脚时短暂腾空。
func _gallop(stride:float,power:float) -> void:
	var step:=stride*TAU
	var load:=cos(step-.86)
	var scale:=minf(1.,unit/48.)
	chest+=Vector2(-3.-1.9*load,4.+3.2*load)*power
	hip+=Vector2(2.,2.-3.1*load)*power
	neck+=Vector2(-3.5,4.-2.2*sin(step))*power
	head_angle-=.19*power
	tail.y+=power*(3.4*sin(step+.51)-5.3)
	for i in 4:
		var t:=fposmod(stride+float([.0,.52,.135,.655][i]),1.)
		var swing:=clampf((t-.31)/.69,0.,1.)
		var x:=(t-.155-smoothstep(.0,1.,swing))*65.*scale
		var lift:=sin(swing*PI)**2
		var leg_lift:=(10. if i%2==0 else 8.5)*scale*lift
		pads[i]=pads[i].lerp(Vector2(x,-leg_lift),power)

func _voice(c:CanvasItem,p:Vector2,dir:float,open:float) -> void:
	if open<.035 or curl>.03:return
	var center:=jaw+hip.lerp(chest,1.-smoothstep(-31.,33.,jaw.x))+neck
	center+=(jaw-neck_joint).rotated(head_angle)-(jaw-neck_joint)
	center=(center+Vector2(0,46)).rotated(angle)-Vector2(0,46)
	center.x*=scale_x
	var flip:=Vector2(-dir,1.)
	c.draw_set_transform(p+center*flip,-dir*(head_angle+angle+mouth_angle),mouth_size*flip)
	Muzzle.paint(c,open,skin,true)
	c.draw_set_transform(Vector2.ZERO)

func render(c:CanvasItem,a,p:Vector2,expr:Vector4) -> void:
	var now:float=a.clock
	var dt:=clampf(now-last_time,0.,.095)
	var speed:=absf(a.speed)
	var requested:float=a.face
	var delta:Vector2=a.player-a.cat
	if not a.air() and a.windup<=0. and absf(delta.x)<18. and speed<80.:
		requested=signf(heading) if heading!=0. else a.face
	if last_time<0. or now<last_time:
		heading=a.face
		travel=smoothstep(12.,265.,speed)
		aim=0.
		neck_pitch=0.
		dt=0.
	last_time=now
	heading=move_toward(heading,requested,dt*(11. if a.windup>0. else 8.4))
	var dir:=signf(heading) if heading!=0. else requested
	var twist:=1.-smoothstep(.04,1.,absf(heading))
	var phase:=.5+.5*heading
	var toward:=clampf((delta.y+63.)/160.,-1.,1.) if a.started else sin(now*1.6)*.7
	aim=lerpf(aim,toward,1.-exp(-dt*8.))
	var reach:=1.-smoothstep(48.,135.,delta.length()) if a.started else 0.
	neck_pitch=lerpf(neck_pitch,reach,1.-exp(-dt*9.))
	travel=move_toward(travel,smoothstep(12.,270.,speed),dt*7.6)
	var run:=travel*(1.-twist)
	var crouch:=.0
	var air:=.0
	var tilt:=.0
	var takeoff:=.0
	if a.windup>0.:
		crouch=1.-smoothstep(.036,.124,a.windup)
	elif a.air():
		var t:=clampf(a.leap_time/a.duration,0.,1.)
		var apex:=clampf(sqrt(2.*a.height/a.jump_g)/a.duration,.14,.86)
		takeoff=1.-smoothstep(.0,apex,t)
		air=smoothstep(.0,.215,t)*(1.-smoothstep(.805,1.,t))
		crouch=1.-smoothstep(.0,.127,t)
		tilt=clampf((apex-t)*1.23,-.31,.33)*air
	elif a.landing>.0:
		var elapsed:float=.13-a.landing
		crouch=.84*smoothstep(.0,.048,elapsed)*(1.-smoothstep(.048,.13,elapsed))
	var stride:float=a.stride*1.42
	var interest:=neck_pitch*(1.-air)*(1.-twist)
	pose(now,stride,run,twist,crouch,air,tilt,aim,phase)
	_gallop(stride,run)
	var hold:=smoothstep(.0,.23,a.celebrate) if a.won else 0.
	neck+=Vector2(-3.8*interest-6.*air,3.1*crouch+4.*interest+6.*hold-3.*expr.x)
	head_angle-=.15*interest+.17*hold+.12*air+.135*maxf(.0,aim)
	blink=maxf(blink,expr.y*.67)
	ear_twist+=Vector2(-2.2,2.2)*expr.z
	tail.y+=-8.1*expr.w+5.*hold*sin(now*5.)
	chest.y+=hold*5.
	# 离地先蹬后腿，再收腿越过最高点，接近平台时前爪先探出。
	# 贴近天花板时先收尾尖，耳朵随颈部压低，脚底与落点不偏移。
	var overhead:=1.-smoothstep(126.,200.,p.y)
	var wall:=1.-smoothstep(115.,190.,p.x if dir>0. else a.W-p.x)
	tail+=Vector2(-14.*wall-6.*overhead,overhead*31.)
	tip_wave+=.096*overhead
	neck.y+=5.2*overhead
	var stretch:=minf(1.,unit/47.)*air
	chest.x-=stretch*6.
	hip.x+=stretch*4.6
	scale_x+=.032*air
	for i in 4:
		if i%2==0:
			pads[i]+=Vector2(-6.-takeoff*2.5,-1.1-takeoff*.5)*stretch
			pads[i]+=Vector2(-4.,-3.)*interest*(1.-hold) if i==0 else Vector2.ZERO
		else:
			pads[i]+=Vector2(6.*takeoff-8.*(1.-takeoff),-3.*(1.-takeoff))*stretch
	c.draw_set_transform(p,0.,Vector2(-dir,1.))
	if twist<.88:draw(c)
	c.draw_set_transform(Vector2.ZERO)
	if twist>.18:front_pose.draw(c,p,1.,twist,dir,phase)
	_voice(c,p,dir,expr.x)
