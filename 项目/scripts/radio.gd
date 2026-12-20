extends RefCounted

# 播放由用户发起。配置只记住选择与偏好，启动绝不自动播放，也不打开采音设备。
const Energy=preload("res://scripts/radio_energy.gd")
const NAMES:=["窗边听雨","林间初醒","猫爪夜场","风穿山谷","月色琴房"]
const DESC:=["细雨与远雷","森林与晨鸟","动感 DJ","呼麦与弦乐","舒缓钢琴"]
const FILES:=["rain","dawn","club","valley","piano"]
const LENGTH:=[720,1200,670,480,1494]
const POLICY:=["单曲循环","列表循环","播完停止"]
const START:=230
const TOGGLE:=235
const STOP:=236
const CYCLE:=237
const LESS:=238
const MORE:=239
const MOVE:=240
const SEEK:=300
var deck:AudioStreamPlayer
var selected:=0
var level:=50
var order:=0
var dance:=true
var loaded:=-1
var energy:=PackedByteArray()
var trouble:=""
var latency:=0.
var clock:=0.
var gain:=.0
var pending_seek:=-1.

func mount(parent:Node) -> void:
	deck=AudioStreamPlayer.new()
	deck.name="Radio"
	deck.volume_db=-72.
	parent.add_child(deck)
	deck.finished.connect(_ended)
	latency=AudioServer.get_output_latency()

func restore(cfg:ConfigFile) -> void:
	level=clampi(int(cfg.get_value("radio","level",50)),0,100)
	order=clampi(int(cfg.get_value("radio","order",0)),0,2)
	dance=bool(cfg.get_value("radio","dance",true))
	if loaded<0:selected=clampi(int(cfg.get_value("radio","selected",0)),0,4)

func save(cfg:ConfigFile) -> void:
	for key in ["selected","level","order","dance"]:cfg.set_value("radio",key,get(key))

func playing() -> bool:
	return loaded>=0 and deck.playing and not deck.stream_paused

func _ended() -> void:
	if loaded<0:return
	if order==1:play_track((selected+1)%FILES.size())
	elif order==0:play_track(selected)
	else:stop()

func play_track(id:int) -> void:
	if id<0 or id>=FILES.size() or not is_instance_valid(deck):return
	if loaded!=id:
		var track:=load("res://assets/radio/"+FILES[id]+".mp3") as AudioStreamMP3
		if not track:
			trouble="音频未能载入"
			return
		deck.stream=track
		loaded=id
		energy=Marshalls.base64_to_raw(Energy.DATA[id])
	trouble=""
	pending_seek=-1.
	selected=id
	gain=0.
	deck.volume_db=-72.
	deck.stream_paused=false
	clock=0.
	deck.play()

func stop() -> void:
	if loaded<0:return
	deck.stop()
	deck.stream_paused=false
	deck.stream=null
	energy.clear()
	clock=0.
	pending_seek=-1.
	loaded=-1

func command(id:int) -> void:
	if id>=START and id<=TOGGLE:
		if id==TOGGLE or id-START==loaded:
			if loaded<0:play_track(selected)
			elif deck.stream_paused:
				deck.stream_paused=false
				if pending_seek>=0.:
					deck.seek(pending_seek)
					pending_seek=-1.
			else:deck.stream_paused=true
		else:play_track(id-START)
	elif id==STOP:stop()
	elif id==CYCLE:order=(order+1)%3
	elif id==LESS or id==MORE:level=clampi(level+(10 if id==MORE else -10),0,100)
	elif id==MOVE:dance=not dance
	elif id>=SEEK and id<=SEEK+1000 and loaded>=0:
		clock=(deck.stream.get_length()-.28)*(id-SEEK)/1000.
		# 暂停时 Godot 的解码器尚未消费新的 seek，等到用户继续时再定位。
		if deck.stream_paused:pending_seek=clock
		else:deck.seek(clock)

func update(dt:float) -> void:
	if not playing():return
	clock=maxf(.0,deck.get_playback_position()+AudioServer.get_time_since_last_mix()-latency)
	var wanted:=level*.01
	gain=move_toward(gain,wanted,dt*3.8)
	deck.volume_db=linear_to_db(maxf(.00001,gain))

func intensity(t:float) -> float:
	if energy.is_empty():return .0
	var n:=clampf(t*8.,0.,energy.size()-1)
	var i:=floori(n)
	return lerpf(energy[i],energy[mini(i+1,energy.size()-1)],n-i)/255.

static func stamp(t:float) -> String:
	return "%02d:%02d"%[floori(t/60.),floori(t)%60]
