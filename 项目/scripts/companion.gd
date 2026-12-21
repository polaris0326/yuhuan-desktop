extends RefCounted

# 系统活动标记只负责唤醒。每段操作抽一次签，选中后仅按下沿驱动爪子。
var rng := RandomNumberGenerator.new()
var time := 0.0
var idle := 0.0
var since_mouse := 5.0
var since_tap := 9.0
var since_hit := 9.0
var since_stroke := 9.0
var next_blink := 2.4
var next_fidget := 4.5
var next_roam := 16.0
var mouse := Vector2(400,400)
var have_mouse := false
var stamp := -1
var prev_sign := 0
var wiggle := 0.0
var speed := 0.0
var stroke := .0
var on_fur := .0
var blink_phase := 1.0
var double_blink := false
var sleep := 0.0
var wink := 0.0
var love := 0.0
var excited := 0.0
var ear := 0.0
var ear_side := 0
var heart := 5.0
var notes := [5.0,5.0]
var tap_side := 0
var mode:=0
var key_gap:=9.
var mouse_gap:=9.
var key_load:=0
var mouse_load:=0.
var key_decided:=false
var mouse_decided:=false
var mouse_use:=0.
var mouse_target:=Vector2.ZERO
var mouse_pad:=Vector2.ZERO
var clicked:=5.
var click_count:=0
var food:=0
var nod:=0.
var sip:=0.
var chew:=0.
var paw_art:Texture2D

var typing := 0.0
var board:=preload("res://scripts/little_keys.gd").new()
var tap_count := 0
var pets := 0
var boops := 0
var waves := 0
var salute := 5.0
var wave_side := 0
var wave_style:=0
var wave_speed:=1.
var reach_phase:=Vector2.ZERO
var scrub_turn:=0.
var knead_swing:=0.
var light_turn:=0.

# 连续招呼只记最近的一次，先把当前前爪收回，避免直接切换到另一条腿。
const RETURN_TIME:=.277
var next_side:=-1
var returning:=0.
var return_greeting := 4.0
var flit := 10.0
var butterfly := Vector2.ZERO
var look := Vector2.ZERO
var eyes := Vector2.ZERO
var attention := Vector2.ZERO
var rest_look := Vector2.ZERO
var hold_look := 0.0
var snuggle := 0.0
var eyelid := 0.0
var face := Vector2.ZERO
var neck := .0
var lean := Vector2.ZERO
var breath := .0
var rest_clock:=.0
var rest_rng:=RandomNumberGenerator.new()
var rest_rate:=1.
var rest_goal:=1.
var rest_left:=.0
var tail := .0
var shake := .0
var lift := Vector2.ZERO
var reaching:=Vector2.ZERO
# 嘴角、眼神、爪形、敲键幅度。默认保留原图的嘴型。
const DEFAULTS:=Vector4i(0,1,1,1)
var traits:=DEFAULTS
var warmth:=.0
var ease:=.95
func tune(value:Vector4i,span:int=1) -> void:
	board.mouse_range=clampi(span,0,2)
	traits=value.clamp(Vector4i.ZERO,Vector4i.ONE*2)
	board.plump=traits.z
	board.travel=traits.w

var flutter := Vector2.ZERO
var peek := 0.0
var armed := true
var tracking:=Vector2.ZERO
var gestures:=true
var free_time:=true
var wash:=0.
var scrub:=0.
var knead:=0.
var stretch:=0.
var light:=0.
var glint:=Vector2.ZERO

func _init() -> void:
	rng.randomize()
	rest_rng.randomize()

func clear_sensing() -> void:
	have_mouse=false
	stamp=-1
	since_tap=9
	since_mouse=9
	end_copy()
	typing=0
	mouse_use=0
	mouse_pad=Vector2.ZERO
	mouse_target=Vector2.ZERO
	notes=[5.,5.]
	board.reset()
	clicked=5
	wiggle=0
	stroke=0
	on_fur=0
	speed=0
	prev_sign=0
	armed=true

func wake() -> void:
	if idle>33 or sleep>.5:
		return_greeting=0
		ear=1
		ear_side=1
		next_blink=1.08
		next_roam=time+rng.randf_range(16,26)
	idle=0
	flit=10

# 每次招呼只选一次节奏。动作中途更换目标时，旧腕沿回程弧线落地再接下一次。
func _start_wave(side:int) -> void:
	wave_side=side
	wave_style=maxi(0,waves+boops-1)%3
	wave_speed=[.749,.802,.698][wave_style]
	salute=0.
	next_side=-1
	returning=0.

func _request_wave(side:int) -> void:
	end_copy()
	if salute>.036 and salute<.88:
		next_side=side
		return
	_start_wave(side)

func greet(side: int) -> void:
	wake()
	waves+=1
	_request_wave(side)
	heart=0
	ear=1
	ear_side=side
	next_blink=.43
	double_blink=true

func end_copy() -> void:
	mode=0
	key_gap=9
	mouse_gap=9
	key_load=0
	mouse_load=0
	key_decided=false
	mouse_decided=false

func follow(keys:int,clicks:int,motion:Vector2,allowed:=true) -> void:
	if keys>0:
		key_gap=0
		key_load+=keys
		wake()
	if clicks>0 or motion.length_squared()>.04:
		mouse_gap=0
		mouse_load+=minf(110.,motion.length())+clicks*70.
		wake()
	if not allowed and mode==0: return
	if mode==0 and typing<=.001 and mouse_use<=.001:
		if not key_decided and key_load>=3 and keys>0:
			key_decided=true
			if rng.randf()<.62: mode=1
		elif not mouse_decided and mouse_load>=136 and mouse_gap==0:
			mouse_decided=true
			if rng.randf()<.49: mode=2
	if mode==1:
		for i in keys:
			since_tap=0
			tap_side=1-tap_side
			notes[tap_side]=0
			board.hit(tap_side,rng.randi_range(1,2)+tap_side*3,rng.randi_range(0,1))
			tap_count+=1
	elif mode==2:
		if motion.length_squared()>.04:
			mouse_target=(mouse_target+motion.limit_length(130)*.099).clamp(Vector2(-10,-7),Vector2(12,5))
		if clicks>0:
			clicked=0
			click_count+=clicks

# p 为相对眼睛的坐标，以坐高 160 为单位。inside 表示确实划过额头。
func observe(p:Vector2, tick:int, inside:bool, dt:float, local_event:=false) -> void:
	var moved:=p-mouse if have_mouse else Vector2.ZERO
	var d:=moved.length()
	var pulse:=tick>=0 and stamp>=0 and stamp!=tick
	if tick>=0: stamp=tick
	mouse=p
	have_mouse=true
	if d>.01 or pulse or local_event: wake()
	if gestures and inside and d<32 and not local_event:
		on_fur+=dt
	else:
		on_fur=0
		stroke=0
	if d>.01:
		since_mouse=0
		speed=lerpf(speed,minf(2200,d/maxf(dt,.004)),.42)
		if p.length()<168 and absf(moved.x)>1.0:
			var new_sign:=1 if moved.x>0 else -1
			if prev_sign!=new_sign and prev_sign!=0 and speed>208:
				wiggle+=1
			prev_sign=new_sign
		if gestures and inside and d<34 and speed<345 and not local_event:
			stroke+=minf(d,12)
			if stroke>42 and on_fur>.33 and since_stroke>1.03:
				love=1
				heart=0
				since_stroke=0
				stroke=0
				pets+=1
		if p.length()>200: armed=true
		if gestures and d<75 and (wiggle>1.25 or (d>9 and speed>660 and armed)) and p.length()<126 and since_hit>1.55 and love<.3:
			boops+=1
			armed=false
			since_hit=0
			var side:=0 if p.x<0 else 1
			_request_wave(side)
			ear=1
			ear_side=side
			excited=1
			wiggle=0

func _random_act() -> void:
	next_fidget=time+rng.randf_range(3.5,7.8)
	if sleep>.45 or typing>.12 or love>.15 or flit<4.6: return
	ear=1
	ear_side=rng.randi_range(0,1)
	if since_mouse>1.6:
		rest_look=Vector2(rng.randf_range(-.94,.94),rng.randf_range(-.8,.32))
		hold_look=rng.randf_range(.65,2.2)
	if idle>10 and rng.randf()<.45:
		peek=1.0

func advance(dt:float, auto_rest:bool, toy_target:Variant=null, carried:=false) -> void:
	var play:=toy_target!=null
	time+=dt
	# 呼吸和尾巴连续变速，输入、抚摸、眨眼与猫叫使用各自的时钟。
	rest_left-=dt
	if rest_left<=0.:
		rest_goal=rest_rng.randf_range(.835,1.155)
		rest_left=rest_rng.randf_range(3.4,7.5)
	rest_rate=move_toward(rest_rate,rest_goal,dt*.15)
	rest_clock+=dt*rest_rate
	idle=0.0 if play or carried else idle+dt
	since_mouse+=dt
	since_tap+=dt
	since_hit+=dt
	since_stroke+=dt
	heart+=dt
	# 有道具时先收腕。眼神和耳朵立即回应，招手的时间从爪子空出来时起算。
	var occupied:=board.blend>.002 or maxf(wash,maxf(knead,stretch))>.023 or reaching.length()>.025 or light>.025
	if salute>.062 or not occupied:salute+=dt*(wave_speed if salute<.88 else 1.)
	if next_side>=0:
		returning+=dt
		if returning>=RETURN_TIME or salute>=.88:
			_start_wave(next_side)
	var wave_weight:=1.-smoothstep(0.,RETURN_TIME,returning)
	return_greeting+=dt
	flit+=dt
	hold_look-=dt
	blink_phase+=dt
	speed*=exp(-dt*5)
	stroke=maxf(0,stroke-16*dt)
	wiggle=maxf(0,wiggle-dt*1.4)
	ear=maxf(ear-2.8*dt,0)
	excited=maxf(excited-.60*dt,0)
	love=maxf(love-dt*.55,0)
	peek=maxf(0,peek-dt*.62)
	notes[0]+=dt
	notes[1]+=dt
	if time>next_fidget:
		_random_act()
	if free_time and time>next_roam and idle>8 and not play and sleep<.1 and (idle<38 or not auto_rest):
		flit=0
		next_roam=time+rng.randf_range(28,49)
	if play: flit=10
	if flit<4.6:
		butterfly=Vector2(-51+102*flit/4.6+sin(flit*4)*14,-20-15*sin(flit*PI/4.6)+9*sin(flit*5.2))
	next_blink-=dt
	if next_blink<=0:
		blink_phase=0
		next_blink=.31 if double_blink else rng.randf_range(2.9,6.7)
		double_blink=false
	var sleepy_goal:=smoothstep(38,64,idle) if auto_rest and not play else .0
	sleep=lerpf(sleep,sleepy_goal,1-exp(-dt*(2.3 if idle>30 else 5.3)))
	var warm:=smoothstep(.05,.48,love)
	snuggle=lerpf(snuggle,warm,1-exp(-dt*8))
	var short_blink:=smoothstep(0,.085,blink_phase)*(1-smoothstep(.11,.235,blink_phase))
	var slow_blink:=snuggle*(1.07+.055*sin(time*6))
	eyelid=clampf(maxf(short_blink,maxf(slow_blink,sleep*1.1)),0,1)
	key_gap+=dt
	mouse_gap+=dt
	clicked+=dt
	if key_gap>1.32:
		key_load=0
		key_decided=false
		if mode==1:mode=0
	if mouse_gap>1.22:
		mouse_load=0
		mouse_decided=false
		if mode==2:mode=0
	if play or carried: end_copy()
	typing=move_toward(typing,1 if mode==1 else 0,dt*(4.25 if mode==1 else 3.6))
	mouse_use=move_toward(mouse_use,1 if mode==2 else 0,dt*(4.1 if mode==2 else 3.6))
	if mode!=2:mouse_target=Vector2.ZERO
	mouse_pad=mouse_pad.lerp(mouse_target,1.-exp(-dt*20.))
	# 不直接把指针位置套在头上。先动眼，再转颈，最后由脊柱移重心。
	var pointer:=Vector2.ZERO
	if play:
		pointer=toy_target
	elif carried:
		pointer=Vector2(0,.65)
	elif snuggle>.1:
		pointer=Vector2(mouse.x*.6,-72)
	elif flit<4.6:
		pointer=butterfly*2.5
	elif mouse_use>.1:
		pointer=Vector2(31+mouse_pad.x*3,73+mouse_pad.y*3)
	elif typing>.1:
		pointer=Vector2(19*(tap_side*2-1),104)
	elif since_mouse<2.4:
		pointer=mouse
	elif hold_look>0:
		pointer=rest_look*145
	if return_greeting<1.2 and not play and typing<.1:
		pointer.y-=92*sin(return_greeting*PI/1.2)
	var desired:=Vector2(pointer.x/95,pointer.y/86).limit_length(1)
	desired*=1-sleep
	tracking=tracking.lerp(desired,1-exp(-dt*16.))
	eyes=tracking
	look=look.lerp(tracking,1-exp(-dt*8.6))
	attention=attention.lerp(look,1-exp(-dt*5.4))
	var greeting:=sin(PI*clampf(salute/.86,0,1))*wave_weight
	var bob:=sin(PI*clampf(return_greeting/.74,0,1))
	var twitch:=sin(ear*TAU)*sin(ear*PI)
	flutter=Vector2(twitch,0) if ear_side==0 else Vector2(0,twitch)
	# 肩膀先向支撑爪移重心，手腕落下后胸口才回正。
	var load:=smoothstep(.0,.19,salute)*(1.-smoothstep(.56,.92,salute))*wave_weight
	var step:=wave_weight*smoothstep(.062,.389,salute)*(1.-smoothstep(.487,.864,salute))
	var prepare:=sin(PI*clampf(salute/.188,0.,1.))*wave_weight
	if mouse_use>0. and mouse_use>=typing:
		board.track(mouse_use,mouse_pad,clicked)
	else:
		board.advance(notes,typing)
	var press_bob:=0.0
	for i in 2:
		var play_beat:float=board.down[i]
		var hand:=step*(1.0 if i==wave_side and not play and typing+mouse_use<.04 else 0.0)
		lift[i]=hand
		press_bob+=play_beat*typing
	shake=sin(PI*peek)*sin(peek*TAU*2)
	breath=sin(rest_clock*2.23+.4*sin(rest_clock*.58))*(1.0+sleep*.56)
	tail=sin(rest_clock*1.58+.82*sin(rest_clock*.77))*(1.0+.65*typing+.84*excited)+.31*sin(3.4*rest_clock)
	tail*=1-.77*sleep
	face=Vector2(look.x*8.2+shake*2.7,look.y*6.2+sleep*10.2-4.7*snuggle-4.8*bob+(.97+.31*traits.w)*press_bob+2.1*greeting)
	neck=look.x*.205+shake*.071+.115*snuggle+.071*sleep-.10*bob-.061*greeting
	lean=Vector2(attention.x*4.2,attention.y*1.9+sleep*4.1-1.55*breath+excited*3.0)
	var counter:=load*(1.0 if wave_side==0 else -1.)*(1.-typing-mouse_use)
	var turn:=sin((salute-.28)*TAU*1.81)
	lean.x+=counter*(3.18+.79*turn)
	lean.y+=1.56*prepare-1.74*step
	face.y+=.69*prepare-step*(1.8-.84*turn)
	face.x-=counter*(1.64*turn+.83)
	neck+=counter*(.093-.027*turn)
	tail+=load*.18*sin(7.8*salute-.7)
	if typing>.001:
		var sway:float=(board.down.y-board.down.x)*board.blend
		face.x+=sway*.7
		lean+=Vector2(1.26*sway,2.12*board.blend+.85*press_bob)
		neck+=.017*sway
	elif board.using_mouse:
		var reach:float=board.blend*(.87+board.glide.x*.064)
		lean+=Vector2(1.68*reach,1.23*reach+.82*board.pressure.y*board.blend)
		face.y+=.81*board.pressure.y*board.blend
		neck+=.019*reach
	# 安静坐着时眉眼放松，抬头和耳尖的节奏略微错开。
	var calm:=clampf(1.-maxf(maxf(typing,mouse_use),maxf(sleep,excited)),0.,1.)
	var rest:=(.93+.052*sin(1.83*time-.43)) if not play else 0.
	ease=lerpf(ease,lerpf(.68,rest,calm)+.078*snuggle,1.-exp(-dt*4.8))
	warmth=calm if not play and not carried and traits.y!=0 else .0
	if not play and not carried:
		var attention_rest:=calm*(1.-snuggle)*(1.-greeting)*float(traits.y!=0)
		face.y-=attention_rest*(1.6+.48*sin(time*1.9))
		neck-=(.045+.019*sin(time*1.32+.13))*attention_rest
		flutter+=Vector2(-.102,-.082)*attention_rest
		if traits.y==2:
			var cozy:=.31+.23*smoothstep(.08,.89,sin(time*2.86-.79))
			eyelid=maxf(eyelid,attention_rest*cozy)
			neck+=.041*attention_rest*sin(1.84*time)
			face.y-=.94*attention_rest

var voice_motion:=Vector4.ZERO
func respond(v:Vector4) -> void:
	voice_motion=v
	if v==Vector4.ZERO:return
	# 与眨眼、抚摸、注视各自的缓动叠加，不会截断已有动作。
	eyelid=clampf(maxf(eyelid,v.y),0.,1.)
	flutter=(flutter+Vector2(-.87*v.z,.42*v.z+v.w*.33)).clamp(Vector2(-1,-1),Vector2.ONE)
	tail+=v.w
