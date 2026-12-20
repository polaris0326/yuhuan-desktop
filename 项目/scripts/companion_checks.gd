extends RefCounted

# 无界面回归。每项在发布包上重跑，不读写用户配置，也不操作全局鼠标和键盘。
const Modes=preload("res://scripts/modes.gd")
const Transfer=preload("res://scripts/transfer.gd")
const Patrol=preload("res://scripts/patrol.gd")

static func profiles() -> bool:
	var lib:=Modes.new()
	var cfg:=ConfigFile.new()
	Modes.apply(cfg,Modes.factory(0))
	cfg.set_value("pet","room_view",2)
	cfg.set_value("pet","plays",87)
	var v1:=Transfer.capture(cfg,Vector2i.ZERO)
	var reader:=Transfer.new()
	if reader.validate(JSON.parse_string(Transfer.payload(v1)))!=v1:return false
	lib.remember(cfg)
	for row in lib.slots:
		if not row.values.pet.fullscreen:return false
	if not lib.slots[3].values.pet.long_rest or lib.slots[0].values.pet.long_rest:return false
	if lib.rename_or_copy("日常相伴",false)=="" or lib.rename_or_copy("",false)=="":return false
	if lib.rename_or_copy("轻松写字",false)!="":return false
	cfg.set_value("pet","fullscreen",false)
	cfg.set_value("pet","look",4)
	cfg.set_value("favorites","3",9)
	lib.remember(cfg)
	lib.reset()
	if lib.slots[4].values.pet.look!=3 or not lib.slots[4].values.pet.fullscreen:return false
	lib.revert()
	if lib.slots[4].values.pet.fullscreen or lib.slots[0].values.pet.look!=3:return false
	if lib.rename_or_copy("加班",true)!="":return false
	lib.remember(cfg)
	var before:=Transfer.capture(cfg,Vector2i.ZERO)
	var data:=reader.validate(JSON.parse_string(Transfer.payload(before)))
	if data!=before:return false
	var restored:=Modes.new()
	var disk:=ConfigFile.new()
	if disk.parse(Transfer.unpack(data).encode_to_text())!=OK:return false
	restored.restore(disk)
	if restored.active!=4 or restored.slots!=lib.slots:return false
	restored.erase_custom()
	if restored.active!=0 or restored.slots.size()!=4:return false
	var damaged:=data.duplicate(true)
	damaged.modes.slots[4].values.pet.startup=true
	if not reader.validate(JSON.parse_string(Transfer.payload(damaged))).is_empty():return false
	damaged=data.duplicate(true)
	damaged.modes.active=19
	if not reader.validate(JSON.parse_string(Transfer.payload(damaged))).is_empty():return false
	for i in range(1,Modes.MAX_CUSTOM):
		if lib.rename_or_copy("我的小猫%d"%i,false)!="":return false
	if lib.rename_or_copy("超出限制",false)=="":return false
	lib.remember(cfg)
	var packet:=Transfer.payload(Transfer.capture(cfg,Vector2i.ZERO))
	if packet.to_utf8_buffer().size()>Transfer.MAX_BYTES or reader.validate(JSON.parse_string(packet)).is_empty():return false
	print("YUHUAN_PROFILES_OK installed=4 custom=",Modes.MAX_CUSTOM," isolated=true reset=true undo=true legacy=true transfer=true")
	return true

static func patrol() -> bool:
	var frames:=0
	for size in [.6,.8,1.,1.2,1.4,1.8,2.2]:
		for area in [Rect2i(-1920,0,1920,1040),Rect2i(0,0,1366,723),Rect2i(0,-12,3440,1400),Rect2i(35,10,760,490)]:
			var reference:=Vector2.ZERO
			for fps in [30,60,120]:
				var p:=Patrol.new()
				p.rng.seed=168
				p.start(area,area.get_center(),size,3)
				var seconds:=0.
				for k in 120*fps:
					var prev:=p.stride
					var old:=p.phase
					p.tick(1./fps)
					if old==Patrol.WAIT:seconds+=1./fps
					if (p.stride-prev)*fps>1.56:return false
					if not area.encloses(Rect2i(p.corner(),p.scaled)):return false
					frames+=1
				if seconds<44. or p.jumps<1 or p.jumps>5 or p.runs<=p.jumps:return false
				if fps==30:reference=p.pos
				elif reference.distance_to(p.pos)>1.:return false
	print("YUHUAN_WALK_OK frames=",frames," fps=30,60,120 monitors=4 sizes=7")
	return true


static func music() -> bool:
	var player=preload("res://scripts/radio.gd").new()
	if player.playing():return false
	for i in player.FILES.size():
		var path:String="res://assets/radio/"+player.FILES[i]+".mp3"
		if not ResourceLoader.exists(path):return false
		var song:=load(path) as AudioStreamMP3
		if not song or absf(song.get_length()-player.LENGTH[i])>.6 or song.loop:return false
		var energy:=Marshalls.base64_to_raw(player.Energy.DATA[i])
		if absi(energy.size()-roundi(song.get_length()*8.))>2:return false
	var cfg:=ConfigFile.new()
	Modes.apply(cfg,Modes.factory(0))
	cfg.set_value("pet","room_view",2)
	cfg.set_value("pet","plays",18)
	var lib:=Modes.new()
	lib.remember(cfg)
	player.level=70
	player.selected=4
	player.order=1
	player.dance=false
	player.save(cfg)
	var sample:=Transfer.capture(cfg,Vector2i.ZERO)
	var reader:=Transfer.new()
	var checked:=reader.validate(JSON.parse_string(Transfer.payload(sample)))
	if checked!=sample or not checked.has("radio"):return false
	var again=preload("res://scripts/radio.gd").new()
	again.restore(Transfer.unpack(checked))
	if again.level!=70 or again.order!=1 or again.dance or again.selected!=4 or again.playing():return false
	for corrupt in [{"level":101},{"selected":-1},{"order":5},{"dance":0},{"path":"file"}]:
		var bad:=checked.duplicate(true)
		bad.radio.merge(corrupt,true)
		if not reader.validate(JSON.parse_string(Transfer.payload(bad))).is_empty():return false
	print("YUHUAN_RADIO_OK tracks=5 samples=8Hz preferences=true autoplay=false")
	return true
