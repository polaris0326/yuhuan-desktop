extends RefCounted

# 决策只产生意图。窗口在拖拽、过场或隐藏期间不接受新的意图。
const QUIET:=0
const WASH:=1
const KNEAD:=2
const STRETCH:=3
const SNIFF:=4
const LIGHT:=5
const FLUFF:=6
const LISTEN:=7
const NUZZLE:=8
const TOUCH:=9
const TAIL:=10
const NAP:=16
const WAKE:=17
const PLAY:=20
const DURATION:=[0.,3.85,4.15,3.12,2.52,5.13,2.28,3.55,3.32,3.76,4.38]
var handed:=1.
var dice:=RandomNumberGenerator.new()
var preference:=[0,0,0,0,0,0,0,0]
var rate:=1
var self_play:=true
var small_moves:=true
var thought:=0
var elapsed:=0.0
var motion_rng:=RandomNumberGenerator.new()
var speed:=1.
var accent:=.0
var play_speed:=1.
var energy:=.78
var trust:=.1
var finishing:=false
var influence:=1.
var recent:=[0,0]
var previous:=0
var next_action:=7.5
var next_game:=18.
var countdown:=0.
var nap_left:=0.
var napping:=false
var hand_nap:=false
var awake_for:=0.
var next_nap:=0.
var nap_age:=0.
var long_rest:=false
var light_nap:=false
var wake_lag:=0.
var idle_reset:=0.
var playing_alone:=false
var night:=false
var warm:=0.

func _init() -> void:
	dice.randomize()
	motion_rng.randomize()
	var hour:int=Time.get_time_dict_from_system().hour
	night=hour>=23 or hour<7
	next_game=dice.randf_range(16,27)
	next_nap=dice.randf_range(100.,150.)

func change_rate(v:int,first:=false) -> void:
	rate=clampi(v,0,2)
	next_action=interval()*.56
	next_game=dice.randf_range(14,25)*pace() if first else dice.randf_range(19,39)*pace()

func pace() -> float:
	return [2.75,1.0,.51][rate]

func interval() -> float:
	return dice.randf_range(8.4,17.2)*sqrt(pace())

func defer_play() -> void:
	next_game=dice.randf_range(62,127)*pace()*(1.34 if night else 1.0)
	if energy<.42: next_game*=1.36

func choose() -> int:
	var scores:=[0.,0.,0.,0.,0.,0.,0.,0.]
	var total:=.0
	for t in range(1,8):
		var active:bool=t in [1,2,6,7]
		var v:=.55+(energy if active else 1.-energy)
		v*=1.0+minf(2.15,float(preference[t])*.18)
		if t==recent[0]: v=0
		elif t==recent[1]: v*=.24
		if night and not active: v*=1.4
		scores[t]=v
		total+=v
	var pick:=dice.randf()*total
	for t in range(1,8):
		pick-=scores[t]
		if pick<0: return t
	return 1 if recent[0]!=1 else 2

func touch(toy:int) -> void:
	trust=minf(1.0,trust+.115)
	warm=15.
	if toy>0:
		preference[toy]=mini(14,preference[toy]+1)

func new_game(toy:int,alone:bool) -> void:
	if napping:rise()
	thought=QUIET
	playing_alone=alone and toy>0
	play_speed=motion_rng.randf_range(.89,1.115) if toy>0 else 1.
	if toy>0:
		if recent[0]!=toy: recent=[toy,recent[0]]
		countdown=dice.randf_range(14.,26.)*(.77+energy*.38)
	else:
		countdown=0
		defer_play()
	next_action=interval()

func begin(which:int) -> void:
	finishing=false
	influence=1.
	# 一轮只抽一次基速，局部缓慢起伏，动作冷却仍按真实秒数计算。
	speed=motion_rng.randf_range(.82,1.18)
	accent=motion_rng.randf_range(0.,TAU)
	handed=-1. if motion_rng.randf()<.5 else 1.
	thought=which
	previous=which
	elapsed=0
	next_action=interval()

func cancel() -> void:
	finishing=false
	influence=1.
	thought=QUIET
	elapsed=0
	next_action=maxf(4.0,next_action)

func release_action() -> void:
	if thought!=QUIET:finishing=true

func set_rest(longer:bool) -> void:
	if longer!=long_rest:
		awake_for=0.
		idle_reset=0.
		next_nap=dice.randf_range(16.,28.) if longer else dice.randf_range(100.,150.)
	long_rest=longer

func sleep_now(manual:bool,idle:bool) -> void:
	cancel()
	napping=true
	hand_nap=manual
	light_nap=not idle and not manual
	nap_left=150. if manual else (dice.randf_range(28.,49.) if light_nap else dice.randf_range(49.,87.)*(1.45 if night else 1.))
	if long_rest and not manual:nap_left=dice.randf_range(150.,260.)
	nap_age=0.
	wake_lag=0.

func rise() -> void:
	napping=false
	hand_nap=false
	nap_age=0.
	awake_for=0.
	idle_reset=70.
	next_nap=dice.randf_range(38.,65.) if long_rest else dice.randf_range(245.,395.)*(.82 if night else 1.)
	energy=minf(1.,energy+.27)
	next_action=3.
	next_game=maxf(next_game,10.)
	nap_left=0

func decide(dt:float, b, toy:int, locked:bool, control:bool, allow_sleep:bool, album:bool) -> int:
	warm=maxf(0.,warm-dt)
	trust=move_toward(trust,.12,dt*.00095)
	if napping:
		nap_age+=dt
		nap_left-=dt
		energy=minf(1.,energy+dt*.009)
		if nap_left<=0 or (not allow_sleep and not hand_nap): return WAKE
		return QUIET
	idle_reset=maxf(0.,idle_reset-dt)
	if allow_sleep and not locked and not control and not album:awake_for+=dt
	if toy!=0:
		energy=maxf(.07,energy-.010*dt)
		if playing_alone and not locked and not control:
			countdown-=dt
			if countdown<=0: return -1
		return QUIET
	if album: return QUIET
	if finishing:
		influence=move_toward(influence,0.,dt*3.65)
		if influence<.001:cancel()
	energy=minf(1.,energy+dt*(.007 if b.sleep>.31 else .00285))
	if locked: return QUIET
	next_action-=dt
	next_game-=dt
	if thought!=QUIET:
		elapsed+=dt*speed*(1.+.075*sin(accent+elapsed*2.41))
		if elapsed>DURATION[thought]: cancel()
	# 工作中的小憩由陪伴时长触发。普通键鼠活动不会打断，直接互动仍优先。
	var touch:bool=b.love>.02 or b.salute<1.05
	var busy:bool=b.typing>.07 or b.mouse_use>.07 or b.since_tap<1.2 or touch
	var sleepy:bool=b.idle>48. and idle_reset<=0
	if allow_sleep and not control and not touch and (sleepy or awake_for>=next_nap):
		if sleepy or not busy or awake_for>next_nap+12.:
			sleep_now(false,sleepy)
			return NAP
	if busy:
		if thought!=QUIET: release_action()
		return QUIET
	if thought!=QUIET or b.flit<4.65: return QUIET
	if self_play and not control and next_game<=0 and b.sleep<.33 and energy>.18:
		defer_play()
		return PLAY+choose()
	if small_moves and next_action<=0 and b.sleep<.31 and b.since_mouse>.6:
		var picks:=[WASH,KNEAD,STRETCH,SNIFF,LIGHT,FLUFF,LISTEN,NUZZLE,TOUCH,TAIL]
		if energy<.44 or night: picks.append_array([WASH,KNEAD])
		if warm>0 or trust>.48: picks.append_array([KNEAD,NUZZLE,TOUCH])
		if energy>.62: picks.append(LIGHT)
		var act:int=picks[dice.randi_range(0,picks.size()-1)]
		if act==previous:act=(act+dice.randi_range(0,TAIL-2))%TAIL+1
		begin(act)
		return act
	return QUIET

func animate(b) -> void:
	b.wash=0
	b.reaching=Vector2.ZERO
	b.reach_phase=Vector2.ZERO
	b.scrub_turn=0.
	b.knead_swing=0.
	b.light_turn=0.
	b.knead=0
	b.stretch=0
	b.light=0
	if thought==QUIET: return
	var t:=elapsed
	var k:=smoothstep(0,.49,t)*(1.-smoothstep(DURATION[thought]-.56,DURATION[thought],t))*smoothstep(.0,1.,influence)
	match thought:
		WASH:
			k=smoothstep(.0,.65,t)*(1.-smoothstep(DURATION[WASH]-.68,DURATION[WASH],t))*smoothstep(.0,1.,influence)
			var stroke:=t*6.16+.23*sin(t*3.36)
			var lap:=.5+.5*sin(stroke)
			b.scrub_turn=cos(stroke)*k
			b.wash=k
			b.scrub=lap
			b.eyelid=maxf(b.eyelid,k*(.76+.24*lap))
			b.face+=Vector2(-6-lap*2,9+lap*4)*k
			b.neck-=(.225+.085*lap)*k
			b.lean+=Vector2(-2,1.5)*k
		KNEAD:
			b.knead=k
			var phase:=t*8.28+.19*sin(t*4.2)
			var rhythm:=sin(phase)
			b.knead_swing=cos(phase)*k
			b.lift=Vector2(pow(maxf(0.,.48+.52*rhythm),1.25),pow(maxf(0.,.48-.52*rhythm),1.25))*.285*k
			b.face+=Vector2(1.6*rhythm,6+1.4*cos(t*16.74))*k
			b.neck-=.098*rhythm*k
			b.lean.x+=2.4*rhythm*k
			b.eyelid=maxf(b.eyelid,.60*k)
		STRETCH:
			var arch:=smoothstep(0,.98,t)*(1.-smoothstep(1.97,3.05,t))*smoothstep(.0,1.,influence)
			b.stretch=arch
			b.lean+=Vector2(2,-5.6)*arch
			b.face+=Vector2(-1.5,-7.4)*arch
			b.neck-=.26*arch
			b.tail+=.6*arch
			b.eyelid=maxf(b.eyelid,arch)
		SNIFF:
			var inhale:=.5-.5*cos(t*8.34)
			b.face+=Vector2(6.2+2*inhale,3.6*inhale)*k
			b.neck-=.26*k
			b.lean+=Vector2(4,2)*k
			b.flutter.y+=.57*k*sin(8*t)
		LIGHT:
			var x:=62*sin(t*3.12+1.6)
			b.light=k
			b.glint=Vector2(x,9-absf(x)*.29-5.2*sin(5*t))
			b.neck+=x*.00245*k
			b.face+=Vector2(x*.115,4.5)*k
			b.lean.x+=x*.067*k
			b.eyes=b.eyes.lerp(Vector2(x/62,.54),k)
			var pulse:=maxf(0.,-cos(t*6.24))
			var swat:=pulse*pulse*k
			b.light_turn=sin(t*6.24)*swat
			# 光点穿过身体中线时正好是抬爪最高处。按来向选爪，等落地后才换手。
			b.lift[0 if sin(t*3.12)<0 else 1]=swat*.33
		FLUFF:
			var shake:=sin(12.8*t)*k*(.77+.23*cos(t*2.2))
			b.face+=Vector2(3.4*shake,-2.4*k)
			b.neck+=.098*shake
			b.lean.x+=1.55*sin(12.8*t-.9)*k
			b.flutter+=Vector2(shake,-shake)*.56
			b.tail+=.47*k
			b.eyelid=maxf(b.eyelid,.92*k)

		LISTEN:
			# 耳尖先转，然后眼睛、头和肩膀依次跟上，短暂停顿后回看。
			var side:=handed*(1.-1.62*smoothstep(1.45,2.04,t))
			var glance:=side*k*smoothstep(.08,.36,t)
			b.eyes=b.eyes.lerp(Vector2(side*.91,-.63),k)
			b.neck+=glance*.235
			b.face+=Vector2(glance*8.3,-5.8*k)
			b.lean.x+=handed*k*(1.-1.62*smoothstep(1.72,2.28,t))*4.2
			var age:=fmod(t,1.45)
			var flick:=sin(age*14.5)*exp(-3.8*age)*(1.-smoothstep(.82,1.45,age))
			var right:=smoothstep(-.48,.48,side)
			b.flutter+=Vector2(1.-right,right)*k*(-.41+flick)
			b.tail+=k*(.53+.23*sin(t*6.))
		NUZZLE:
			var sway:=sin((t-.47)*2.24)
			b.eyelid=maxf(b.eyelid,k*(.86-.14*sway))
			b.neck+=handed*(.14+.16*sway)*k
			b.face+=Vector2(handed*(7.+4.6*sway),-4.-3.1*cos(t*4.48))*k
			b.lean+=Vector2(handed*(4.+2.*sin(t*2.24-.61)),1.-2.5*sway)*k
			b.flutter+=Vector2(.46,.30)*k
			b.tail+=.58*sin(t*3.2-.71)*k
		TOUCH:
			# 第一次轻探，第二次才伸远。手腕先抬再点下，撤回时微微卷爪。
			var first:=smoothstep(.235,.88,t)*(1.-smoothstep(1.10,1.56,t))
			var second:=smoothstep(1.67,2.16,t)*(1.-smoothstep(2.49,3.07,t))
			var amount:=(first*.69+second*.93)*k
			var paw:=0 if handed<0 else 1
			b.reaching[paw]=amount
			var curl:=1.-2.*smoothstep(.75,1.34,t)+2.*smoothstep(1.43,1.81,t)-2.*smoothstep(2.09,2.66,t)
			var press:=smoothstep(.82,1.04,t)*(1.-smoothstep(1.06,1.27,t))
			press+=smoothstep(2.16,2.36,t)*(1.-smoothstep(2.41,2.64,t))
			b.reach_phase=Vector2(curl,press)*amount
			b.eyes=b.eyes.lerp(Vector2(.58*handed,.78),k)
			b.face+=Vector2(handed*(6.-2.*amount),5.-2.6*amount)*k
			b.neck+=handed*k*(.12+.083*amount)
			b.lean+=Vector2(-3.3*handed*amount,1.4*k-1.5*amount)
			b.tail+=.62*amount
		TAIL:
			var chase:=smoothstep(.2,.95,t)*(1.-smoothstep(3.05,3.86,t))
			var chase_k:=k*chase
			var dart:=pow(maxf(0.,sin((t-.96)*4.45)),2.5)
			b.tail+=k*(.71+1.12*sin(t*4.45-.82))
			b.eyes=b.eyes.lerp(Vector2(.85,.56),chase_k)
			b.neck+=.203*chase_k
			b.face+=Vector2(8.+dart*1.8,6.2+dart*3.1)*chase_k
			b.lean+=Vector2(3.3*chase_k,1.6*dart*chase_k)
			b.reaching.y=.69*dart*chase_k
			b.reach_phase=Vector2(cos((t-.96)*4.45)*1.38,.42*dart)*b.reaching.y
			b.flutter.y-=.44*chase_k*sin(7.8*t)

func mood(b,toy:int,active:bool,album:bool) -> int:
	if napping: return 7
	if album: return 14
	if toy: return 11 if playing_alone and not active else 10
	if b.love>.04: return 13
	if b.typing>.08: return 9
	if b.sleep>.33: return 8
	if b.flit<4.6: return 12
	return thought if thought<=FLUFF else 0

