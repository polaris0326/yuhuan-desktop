extends RefCounted

# 每个行程只抽一次动作和时间。速度曲线的积分给出位移和步相，共用同一段路程。
const STROLL:=0
const TRACE:=1
const TROT:=2
const PAUSE:=3
const CHASE:=4
const LISTEN:=0
const SMELL:=1
const BOW:=2
const SEAT:=3
const WATCH:=4
const HOP:=0
const CROSS:=1
const POUNCE:=2

const MOVES:=[
	[STROLL,TRACE,PAUSE,STROLL,TRACE,TROT],
	[STROLL,TROT,PAUSE,TRACE,CHASE],
	[STROLL,TROT,TRACE,CHASE,PAUSE,TROT,CHASE]
]
const BREAKS:=[
	[LISTEN,SEAT,BOW,SMELL,WATCH,SEAT],
	[LISTEN,SEAT,BOW,SMELL,WATCH],
	[LISTEN,SMELL,SEAT,WATCH,BOW,WATCH]
]
const JUMPS:=[[HOP,CROSS,CROSS],[CROSS,POUNCE,HOP],[CROSS,POUNCE,HOP,POUNCE]]
var gait:=STROLL
var rest:=LISTEN
var jump:=CROSS
var moves:Array=[]
var rests:Array=[]
var jumps:Array=[]
var tempo:=-1
var length:=1.
var hz:=1.3
var seconds:=4.
var path:=PackedVector2Array()
var integrals:=PackedFloat64Array()
var pulse:=.0
var ramp:=.5
var lead:=0
var watch:=.0
var last_turn:=-5
var since_cross:=-1

func reset() -> void:
	tempo=-1
	gait=STROLL
	rest=LISTEN
	jump=CROSS
	length=1.
	pulse=0.
	last_turn=-5
	since_cross=-1
	watch=0.
	lead=0

func _draw(deck:Array,options:Array,last:int,rng:RandomNumberGenerator) -> int:
	if deck.is_empty():deck.assign(options)
	var pool:=PackedInt32Array()
	for i in deck.size():
		if deck[i]!=last:pool.append(i)
	if pool.is_empty():
		# 手里只剩上次的动作时补一轮，不会在两轮交界处连续重复。
		deck.assign(options)
		for i in deck.size():
			if deck[i]!=last:pool.append(i)
	var pick:=pool[rng.randi_range(0,pool.size()-1)]
	return deck.pop_at(pick)

func sync_rate(rate:int) -> void:
	if tempo==rate:return
	tempo=rate
	moves.clear()
	rests.clear()
	jumps.clear()

func choose_rest(rng:RandomNumberGenerator,rate:int,after_jump:bool) -> float:
	sync_rate(rate)
	rest=_draw(rests,BREAKS[rate],rest,rng)
	lead=rng.randi_range(0,1)*2
	watch=rng.randf_range(-.89,1.)
	var duration:float=[4.65,4.95,5.45,6.95,4.42][rest]
	var hold:float=[1.52,1.,.76][rate]
	if after_jump:duration+=.64
	return maxf(3.9 if rest==SEAT else 2.7,duration*hold*rng.randf_range(.84,1.31))

func choose_jump(rng:RandomNumberGenerator,rate:int,headroom:float) -> void:
	sync_rate(rate)
	# 短跳过后优先换到屏幕另一层。上方空间不够就改为向下跳。
	if headroom<54. or since_cross>=1:
		jump=CROSS
		jumps.erase(CROSS)
	else:jump=_draw(jumps,JUMPS[rate],-1 if since_cross<0 else jump,rng)
	since_cross=0 if jump==CROSS else 1

func plan(rng:RandomNumberGenerator,rate:int,first:bool) -> void:
	sync_rate(rate)
	# 第一次先走出有明显起伏的一段，让短时间开启也能看到变速。
	if first:
		var opening:Array=[[STROLL,TRACE,PAUSE],[TROT,PAUSE,STROLL,TROT],[TROT,CHASE,CHASE]][rate]
		gait=opening[rng.randi_range(0,opening.size()-1)]
		moves.assign(MOVES[rate])
		moves.erase(gait)
	else:gait=_draw(moves,MOVES[rate],gait,rng)
	lead=rng.randi_range(0,1)*2
	var speed:float=[.845,1.,1.115][rate]
	ramp=rng.randf_range(.42,.57)
	var hz_min:float=[1.21,.87,1.46,1.23,1.47][gait]
	var hz_max:float=[1.42,1.09,1.54,1.47,1.55][gait]
	hz=rng.randf_range(hz_min,hz_max)*speed
	seconds=rng.randf_range(4.65,6.43)/sqrt(speed)
	if gait==PAUSE:seconds+=.86
	if gait==TRACE:seconds-=.53
	length=[1.,.86,1.49,1.06,1.54][gait]
	_curve()

func _curve() -> void:
	var knots:Array
	match gait:
		TRACE:knots=[Vector2(.21,.94),Vector2(ramp,.56),Vector2(.77,1.)]
		TROT:knots=[Vector2(.14,.49),Vector2(ramp-.073,1.),Vector2(.69,.91),Vector2(.86,.55)]
		PAUSE:knots=[Vector2(.14,.95),Vector2(.31,.86),Vector2(.45,0.),Vector2(.56,0.),Vector2(.74,1.),Vector2(.87,.87)]
		CHASE:knots=[Vector2(.15,.35),Vector2(.30,.24),Vector2(.51,1.),Vector2(.71,.97),Vector2(.89,.58)]
		_:knots=[Vector2(.15,.81),Vector2(.33,1.),Vector2(ramp+.07,.69),Vector2(.82,.96)]
	path=PackedVector2Array([Vector2.ZERO])
	path.append_array(PackedVector2Array(knots))
	path.append(Vector2(1.,0.))
	integrals=PackedFloat64Array([0.])
	for i in range(1,path.size()):
		var a:=path[i-1]
		var b:=path[i]
		integrals.append(integrals[i-1]+(a.y+b.y)*.5*(b.x-a.x))

func distance() -> float:
	return seconds*hz*integrals[-1]

func sample(u:float) -> float:
	var i:=1
	while i<path.size()-1 and path[i].x<u:i+=1
	var a:=path[i-1]
	var b:=path[i]
	var k:=clampf((u-a.x)/(b.x-a.x),0.,1.)
	pulse=lerpf(a.y,b.y,smoothstep(0.,1.,k))
	var integral:=a.y*k+(b.y-a.y)*k*k*k*(1.-.5*k)
	return clampf((integrals[i-1]+integral*(b.x-a.x))/integrals[-1],0.,1.)
