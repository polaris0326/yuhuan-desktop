extends Node

const SOUNDS:="key click step land paw ball wheel bowl select meow hello purr lap crunch bell spring bubble squeak wing leap brush chirp win nuzzle answer call purr_reply chat trill catch coo murmur"
const CONTACT:=["","bell","ball","wheel","spring","bubble","squeak","wing"]
const LABELS:=["静音","轻柔","标准","响亮"]
const GAINS:=[-80.,-13.,-7.,-1.]
const CAT:=["hello","nuzzle","answer","purr","purr_reply","call","meow","chat","trill","catch","coo","murmur"]
const FELICIA:=["purr","purr_reply","coo","murmur"]
const RESPONSES:={
	"greet":["coo","coo","coo","murmur","murmur","murmur","purr_reply","nuzzle","hello"],
	"pet":["purr_reply","purr_reply","purr","purr","murmur","coo","nuzzle"],
	"sleep":["purr"],
	"wake":["coo","coo","murmur","murmur","purr_reply","answer"],
	"snack":["murmur","murmur","coo","coo","call","answer"],
	"toy":["chat","trill","hello","catch","coo"],
	"pursue":["trill","chat"],
	"caught":["meow","hello","catch","nuzzle"]
}
const Curves=preload("res://scripts/voice_curves.gd")
var onset:=-10.
var ratio:=1.
var latency:=.0
var cursor:=.0
var voice:=""
var volume:=1
var bank:={}
var voices:Array[AudioStreamPlayer]=[]
var random:=RandomNumberGenerator.new()
var enabled:=true
var movie:=false
var cues:Array=[]
var movie_at:=0.
var played:=0
var last:={}
var available:=0.
var spontaneous:=0.
var sound_bus:=-1
var cat_bus:=-1
var attenuation:=0.
var reserved:=""
var pending_until:=0.
var heard:=""

func _bus(title:StringName) -> int:
	var id:=AudioServer.get_bus_index(title)
	if id>=0:return id
	AudioServer.add_bus()
	id=AudioServer.bus_count-1
	AudioServer.set_bus_name(id,title)
	AudioServer.set_bus_send(id,&"Master")
	return id

func _ready() -> void:
	sound_bus=_bus(&"YuhuanFX")
	cat_bus=_bus(&"YuhuanCat")
	for id in SOUNDS.split(" "):
		bank[id]=load("res://assets/sound/"+id+".wav")
	for i in 16:
		var v:=AudioStreamPlayer.new()
		add_child(v)
		v.bus=&"YuhuanCat" if i==0 else &"YuhuanFX"
		voices.append(v)
	random.randomize()
	set_process(false)

func _clock() -> float:
	return movie_at if movie else Time.get_ticks_usec()*.000001

func quiet() -> void:
	for v in voices:v.stop()
	reserved=""
	voice=""
	available=0.
	spontaneous=0.
	attenuation=0.
	AudioServer.set_bus_volume_db(sound_bus,0.)
	set_process(false)

func level(n:int) -> void:
	volume=clampi(n,0,3)
	quiet()

func _process(dt:float) -> void:
	var talking:=voices[0].playing
	if not talking and reserved!="":
		var reaction:=reserved
		reserved=""
		if _clock()<=pending_until:
			available=0.
			react(reaction)
			talking=voices[0].playing
	var target:=-5.5 if talking else 0.
	attenuation=move_toward(attenuation,target,dt*(154. if talking else 16.))
	AudioServer.set_bus_volume_db(sound_bus,attenuation)
	if not talking and attenuation==0.:set_process(false)

# 同一时间只发一声。主动摸头、招呼比随机反应优先，胜利回应最多等上一声结束。
func react(event:String,probability:=1.,autonomous:=false) -> bool:
	if not enabled or volume==0 or not RESPONSES.has(event):return false
	var t:=_clock()
	if autonomous and t<spontaneous:return false
	if t<available or (not movie and voices[0].playing):
		if event=="caught" and not movie:
			reserved=event
			pending_until=t+1.35
			set_process(true)
		return false
	if probability<1. and random.randf()>=probability:return false
	var pool:Array=RESPONSES[event].duplicate()
	if pool.size()>1:
		var previous:String=last.get(event,"")
		while pool.has(previous):pool.erase(previous)
	var id:String=pool[random.randi_range(0,pool.size()-1)]
	if event=="pet" and not last.has(event):id="purr_reply"
	if event=="greet" and not last.has(event):id="coo"
	if event=="caught" and not last.has(event):id="meow"
	if not _emit(id,-1. if autonomous else .0,1.):return false
	last[event]=id
	spontaneous=t+random.randf_range(9.,15.)
	return true

func play(id:String,db:=0.,rate:=1.) -> void:
	_emit(id,db,rate)

func _emit(id:String,db:float,rate:float) -> bool:
	if volume==0 or not enabled or id=="" or not bank.has(id):return false
	var vocal:bool=id in CAT
	var pitch:=rate*(random.randf_range(.981,1.005) if vocal else (1. if id=="win" else random.randf_range(.953,1.047)))
	if vocal:
		if not movie and voices[0].playing:return false
		available=_clock()+bank[id].get_length()/pitch+.18
		heard=id
		voice=id
		ratio=pitch
		cursor=0.
		onset=_clock()
		if not movie:latency=clampf(AudioServer.get_output_latency(),0.,.34)
	else:
		if id in ["squeak","bell","chirp","win","select"]:db-=3.
		elif id in ["key","click","wheel","bubble"]:db-=2.
		if movie and _clock()<available:db-=5.5
	if movie:
		cues.append([movie_at,id,db,pitch])
		return true
	var group:=0 if vocal else (1 if id in ["key","click","step","wing","paw","lap","crunch"] else 9)
	var limit:=1 if group==0 else (9 if group==1 else 16)
	for i in range(group,limit):
		var v:=voices[i]
		if v.playing:continue
		v.stream=bank[id]
		v.volume_db=db+GAINS[volume]
		v.pitch_scale=pitch
		v.play()
		played+=1
		if vocal:set_process(true)
		return true
	return false


# 真实播放跟随音频混音时钟，录制和离线验证使用同一段音频的采样时间。
# 四个分量分别控制下颌、眼睑、耳尖和尾尖。纯呼噜的下颌曲线始终为零。
func _amplitude(data:Array,t:float) -> float:
	var q:=t*100.
	var i:=floori(q)
	if i<0 or i+1>=data.size():return 0.
	return .01*lerpf(data[i],data[i+1],q-i)

func expression() -> Vector4:
	if voice=="" or volume==0 or not enabled:return Vector4.ZERO
	var elapsed:=_clock()-onset
	if not movie and voices[0].playing:
		var sample:=voices[0].get_playback_position()+(AudioServer.get_time_since_last_mix()-latency)*ratio
		cursor=maxf(cursor,minf(sample,elapsed*ratio))
	else:cursor=maxf(0.,elapsed-latency if not movie else elapsed)*ratio
	var duration:float=bank[voice].get_length()
	if cursor>duration+.22:
		voice=""
		return Vector4.ZERO
	var curve:Array=Curves.DATA[voice]
	var jaw:=_amplitude(curve,cursor+.018)
	var lead:=_amplitude(curve,cursor+.104)
	var follow:=_amplitude(curve,cursor-.142)
	var body:=smoothstep(.0,.175,cursor)*(1.-smoothstep(duration-.18,duration+.18,cursor))
	var soft:=voice in FELICIA
	var purring:=voice=="purr" or voice=="purr_reply"
	var curious:=voice in ["chat","trill","hello"]
	var relax:=body*(.748+.31*sin(4.3*cursor-.8)) if purring else (.48 if soft else .34)*follow+.058*body
	var flick:=(lead*.8-jaw*.34+sin(cursor*6.9)*body*.16)*(.73 if soft else 1.)
	var flick_tail:=.55*follow+.47*body*sin(cursor*(6. if curious else 3.76)-.57)
	return Vector4(jaw,clampf(relax-.42*jaw,0.,1.),flick,flick_tail*(1.28 if curious else .91))
