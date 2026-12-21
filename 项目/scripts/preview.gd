extends Node2D

# 日常陪伴、姿势相册和玩具共用透明图集。坐姿定标，其他姿势按体型缩放。
const Toys = preload("res://scripts/toys.gd")
const POSES := ["歪头坐", "侧身站", "垂爪睡", "伏低", "拍球", "举爪", "蜷睡"]
const SCALE_BY_POSE := [1.0, 0.82, 0.64, 1.28, 1.43, 1.04, 1.1]
const ART_ORDER := [3,0,1,2,4]
const NAMES := ["日常陪伴", "逗猫绳", "小球", "猫抓轮", "弹簧花", "肥皂泡", "发条鼠", "追蝴蝶"]
const SAVE_PATH := "user://companion-v5.cfg"
const Radio=preload("res://scripts/radio.gd")
var radio:=Radio.new()
var updater:=preload("res://scripts/updater.gd").new()
var recital:=preload("res://scripts/radio_pose.gd").new()
const Modes=preload("res://scripts/modes.gd")
var modes:=Modes.new()
const Habits = preload("res://scripts/habits.gd")
const Rig = preload("res://scripts/rig.gd")
const Companion = preload("res://scripts/companion.gd")
const Details = preload("res://scripts/details.gd")
const HEIGHTS := [96, 128, 160, 192, 224, 288, 352]

const COMMANDS := {
	"art_a": [KEY_2, 10], "art_b": [KEY_3, 11], "art_c": [KEY_4, 12],
	"art_ab": [KEY_1, 13], "art_ink": [KEY_5, 14],
	"pose_sit": [KEY_Z, 20], "pose_stand": [KEY_X, 21], "pose_sleep": [KEY_C, 22],
	"play_rope": [KEY_F1, 51], "play_ball": [KEY_F2, 52], "play_wheel": [KEY_F3, 53],
	"play_end": [KEY_BACKSPACE, 50],
	"flower": [KEY_F4,54], "soap": [KEY_F5,55], "mouse": [KEY_F6,56], "butterfly": [KEY_F7,57],
	"pose_next": [KEY_SPACE, 23], "smaller": [KEY_MINUS, 30], "larger": [KEY_EQUAL, 31],
	"original_size": [KEY_0, 32], "pin_pet": [KEY_P, 33],
	"stop_playing": [KEY_ESCAPE, 60]
}

const Sound=preload("res://scripts/sound.gd")
const Dinner=preload("res://scripts/dinner.gd")
var dinner:=Dinner.new()
var sfx:=Sound.new()
var listening:=-1
var raw_flags:=0
var last_buttons:=0
var loft:Window
var playroom
var room_view:=0
var was_hidden:=false
var was_joined:=false
var last_tick:=-1
var designs: Array = []
var art: Texture2D
var style_id := 3
var pose_id := 0
var scale_id := 2
var source_rect := Rect2()
var render_size := Vector2.ZERO
var is_pinned := true

var checking := false
var smoke := false

var toys := Toys.new()
var cached_art := {}
var draw_origin := Vector2.ZERO
var height_factor := 1.0
var pointer_down := false
var moving := false
var press_pos := Vector2i.ZERO
var start_pos := Vector2i.ZERO
var last_motion_ms := 0
var rig:=Rig.new()
var details:=Details.new()
var b:=Companion.new()
var eye:=Vector2.ZERO
var sz:=Vector2.ZERO
var sense:=true
var inside_window:=false
var has_native:=false
var pending:=-1
var mix_out:=.0
var hit_tag:=-1
var edge_trace:=PackedVector2Array()
var paw_trace:=PackedVector2Array()
var prior_mode:=0
var anchor_px:=Vector2i.ZERO
var home_anchor:=Vector2i.ZERO
var film:=false
var film_cursor:=Vector2(-10,-10)
var interactions := 0
var dirty := false
var flush_countdown := 0.0
var sim_accum := 0.0
var auto_rest := true
var patrol:=preload("res://scripts/patrol.gd").new()
const Shelf=preload("res://scripts/shelf.gd")

func _ready() -> void:
	checking = OS.get_cmdline_user_args().has("--check-preview")
	smoke = OS.get_cmdline_user_args().has("--window-test")
	film = OS.get_cmdline_user_args().has("--film")
	sfx.enabled=not checking and not film and not smoke
	add_child(sfx)
	radio.mount(self)
	has_native = ClassDB.class_exists(&"YuhuanPulse")
	get_window().mouse_entered.connect(func(): inside_window=true)
	get_window().mouse_exited.connect(func(): inside_window=false)
	get_viewport().transparent_bg = true
	OS.low_processor_usage_mode = true
	var loaded = JSON.parse_string(FileAccess.get_file_as_string("res://assets/poses.json"))
	if not loaded is Array or loaded.size() != 5:
		push_error("无法读取玉环的形象列表。")
		get_tree().quit(2)
		return
	designs = loaded
	_set_actions()
	if checking:
		_verify()
		return
	if not smoke and not film:
		_restore()
	else:
		get_window().unfocusable=true
		OS.low_processor_usage_mode=false
		b.rng.seed=10093
		if film: scale_id=6
	b.gestures=false
	_present(true)
	started=true
	_cadence()
	if not film and not _start_desktop(smoke):return
	if not smoke and not film:updater.init()
	if smoke:
		_window_test.call_deferred()
	if film:
		_make_film.call_deferred()
	elif not smoke and OS.get_cmdline_user_args().has("--try-mouse"):
		_preview_mouse.call_deferred()

func _preview_mouse() -> void:
	_show_quick(true)
	if card is Tuning:card.preview_mouse()

func _read_traits(cfg:ConfigFile) -> void:
	var v:=Companion.DEFAULTS
	for j in 4:
		v[j]=clampi(int(cfg.get_value("appearance",["mouth","eyes","paws","travel"][j],v[j])),0,2)
	b.tune(v,int(cfg.get_value("appearance","mouse_span",1)))

func _write_traits(cfg:ConfigFile) -> void:
	cfg.set_value("appearance","mouse_span",b.board.mouse_range)
	for j in 4:
		cfg.set_value("appearance",["mouth","eyes","paws","travel"][j],b.traits[j])

func _restore() -> void:
	var cfg:=ConfigFile.new()
	var upgrade:=cfg.load(SAVE_PATH)!=OK
	if upgrade:
		if cfg.load("user://companion-v4.cfg")!=OK and cfg.load("user://companion-v3.cfg")!=OK and cfg.load("user://companion-v2.cfg")!=OK and cfg.load("user://yuhuan.cfg")!=OK:return
		# 旧版会写入默认的 false，无法据此区分主动关闭。只在首次升级时迁移到新默认值。
		cfg.set_value("pet","fullscreen",true)
	_configure(cfg)
	if upgrade:
		dirty=true
		_save()

func _configure(cfg:ConfigFile) -> void:
	modes=Modes.new()
	modes.restore(cfg)
	radio.restore(cfg)
	_apply_settings(cfg)
	_preferences()

func _apply_settings(cfg:ConfigFile) -> void:
	_read_traits(cfg)
	fps_index=clampi(int(cfg.get_value("pet","fps",2)),0,2)
	room_view=clampi(int(cfg.get_value("pet","room_view",0)),0,5)
	sfx.level(int(cfg.get_value("pet","volume",1)))
	dinner.automatic=bool(cfg.get_value("pet","meals",true))
	var point:Variant=cfg.get_value("pet","place",Vector2i.ZERO)
	if point is Vector2i:saved_place=point
	life.self_play=bool(cfg.get_value("pet","autoplay",true))
	life.small_moves=bool(cfg.get_value("pet","moves",true))
	avoid_fullscreen=bool(cfg.get_value("pet","fullscreen",true))
	idle_lock=bool(cfg.get_value("pet","lock",true))
	life.change_rate(int(cfg.get_value("pet","rate",1)),true)
	patrol.rate=life.rate
	for i in range(1,8):
		life.preference[i]=clampi(int(cfg.get_value("favorites",str(i),0)),0,14)
	sense=bool(cfg.get_value("pet","sense",true))
	style_id=clampi(int(cfg.get_value("pet","look",3)),0,4)
	scale_id=clampi(int(cfg.get_value("pet","size",2)),0,HEIGHTS.size()-1)
	is_pinned=bool(cfg.get_value("pet","pin",true))
	auto_rest=bool(cfg.get_value("pet","idle",true))
	life.set_rest(auto_rest and bool(cfg.get_value("pet","long_rest",false)))
	interactions=maxi(0,int(cfg.get_value("pet","plays",0)))

func _preferences() -> ConfigFile:
	var cfg:=ConfigFile.new()
	_write_traits(cfg)
	radio.save(cfg)
	cfg.set_value("pet","fps",fps_index)
	cfg.set_value("pet","room_view",room_view)
	cfg.set_value("pet","volume",sfx.volume)
	cfg.set_value("pet","meals",dinner.automatic)
	cfg.set_value("pet","look",style_id)
	cfg.set_value("pet","size",scale_id)
	cfg.set_value("pet","pin",is_pinned)
	cfg.set_value("pet","sense",sense)
	cfg.set_value("pet","idle",auto_rest)
	cfg.set_value("pet","long_rest",life.long_rest)
	cfg.set_value("pet","plays",interactions)
	cfg.set_value("pet","autoplay",life.self_play)
	cfg.set_value("pet","moves",life.small_moves)
	cfg.set_value("pet","fullscreen",avoid_fullscreen)
	cfg.set_value("pet","lock",idle_lock)
	cfg.set_value("pet","place",saved_place)
	cfg.set_value("pet","rate",life.rate)
	for i in range(1,8):cfg.set_value("favorites",str(i),life.preference[i])
	modes.remember(cfg)
	return cfg

func _save() -> void:
	if checking or smoke or film or skip_save or not dirty:return
	if Transfer.write_file(SAVE_PATH,_preferences().encode_to_text()):
		dirty=false
	flush_countdown=5.0

func _exit_tree() -> void:
	updater.shutdown()
	_save()
	if tray:
		_native(9)
		tray=false

func _set_actions() -> void:
	for action in COMMANDS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var binding := InputEventKey.new()
			binding.keycode = COMMANDS[action][0]
			InputMap.action_add_event(action, binding)

func _refresh_geometry() -> bool:
	var entry:Dictionary=designs[style_id]
	var path:="res://assets/sprites/%s%s.png"%[entry.code,"-play" if pose_id>=3 else ""]
	if not cached_art.has(path): cached_art[path]=load(path)
	if pose_id==0:
		var pose_path:="res://assets/sprites/%s-play.png"%entry.code
		if not cached_art.has(pose_path):cached_art[pose_path]=load(pose_path)
		rig.paw_art=cached_art[pose_path]
	art=cached_art[path] as Texture2D
	var expected:=Vector2(1254,1254) if pose_id>=3 else Vector2(1536,1024)
	if art==null or art.get_size()!=expected: return false
	var r:Array=entry.poses[pose_id].rect
	source_rect=Rect2(r[0],r[1],r[2],r[3])
	height_factor=float(HEIGHTS[scale_id])/160
	var base:float=160.0*SCALE_BY_POSE[pose_id]
	if pose_id in [3,4,6]:
		sz=Vector2(base,source_rect.size.y*base/source_rect.size.x)
	else:
		sz=Vector2(source_rect.size.x*base/source_rect.size.y,base)
	render_size=sz*height_factor
	return true

func _clamp_to_screen(pos:Vector2i, window_size:Vector2i, usable:Rect2i) -> Vector2i:
	return pos.clamp(usable.position,(usable.end-window_size).max(usable.position))

func _present(first:=false) -> void:
	if not _refresh_geometry():
		_fail("图集加载失败")
		return
	var size_units:=Vector2(maxf(204,sz.x+45),maxf(226,sz.y+66))
	if dinner.kind>0:size_units.x+=70
	var anchor:=Vector2(size_units.x*.5,size_units.y-24)
	draw_origin=anchor-Vector2(sz.x*.5,sz.y)
	var claw:=Vector2.ZERO
	toys.zoom=height_factor
	if toys.mode!=0:
		size_units=Toys.AREA
		anchor=Vector2(330,Toys.FLOOR_Y)
		draw_origin=toys.origin(sz,style_id)
		claw=toys.pad
	if film:
		var pad:=Vector2(238,225)-anchor if toys.mode==0 else Vector2.ZERO
		anchor+=pad
		draw_origin+=pad
		size_units=Toys.AREA
	rig.prepare(style_id,pose_id,source_rect,sz,art,claw,designs[style_id].poses[pose_id].hit)
	edge_trace.clear()
	paw_trace.clear()
	eye=draw_origin+rig.eyes_center
	if checking: return
	var win:=get_window()
	var usable:=DisplayServer.screen_get_usable_rect(win.current_screen)
	var old_anchor:=win.position+anchor_px
	# 游戏物理仍在原坐标中计算。为甩出的羽毛、蝴蝶翅膀、气泡和火花预留窗外缓冲。
	# 画布、输入、穿透区和桌面定位使用同一整数偏移，七档大小下都保持爪尖落点。
	var guard:=Vector2.ZERO
	var extra:=Vector2.ZERO
	if not film:
		if toys.mode!=0:
			guard=Vector2(32.,36.)
			extra=guard+Vector2(8.,28.)
		elif dinner.kind>0:extra.y=10.
		elif pose_id==0:
			guard.x=6.
			extra.x=12.
			extra.y=9.
	position=(guard*height_factor).ceil()
	var target:=Vector2i(((size_units+extra)*height_factor).ceil())
	anchor_px=Vector2i((anchor*height_factor).round()+position)
	var pos:=old_anchor-anchor_px
	if first or film: pos=usable.end-target-Vector2i(42,16)
	if first and not film and saved_place!=Vector2i.ZERO:
		for i in DisplayServer.get_screen_count():
			var bounds:=DisplayServer.screen_get_usable_rect(i)
			if bounds.has_point(saved_place-Vector2i(0,4)):
				usable=bounds
				pos=saved_place-anchor_px
				break
	if toys.mode!=0 and prior_mode==0 and not first: home_anchor=old_anchor
	if toys.mode==0 and prior_mode!=0 and home_anchor!=Vector2i.ZERO:
		pos=home_anchor-anchor_px
		home_anchor=Vector2i.ZERO
	prior_mode=toys.mode
	if win.size!=target or first:
		win.mouse_passthrough_polygon=PackedVector2Array()
		win.size=target
	win.position=_clamp_to_screen(pos,target,usable)
	var title:String=NAMES[toys.mode] if toys.mode!=0 or pose_id==0 else "姿势相册"
	if life.napping:title="蜷着睡"
	elif dinner.kind>0:title="喝水" if dinner.kind==1 else "吃饭"
	win.title="玉环 · %s · %s"%[designs[style_id].label,title]
	win.always_on_top=is_pinned and not (smoke or film)
	_refresh_hit(true)
	_sync(true)
	queue_redraw()

# Windows 用同一个区域显示画面和接收点击。采样最终网格的轮廓，包含尾梢和歪头。
# 单独绘制的手臂不在躯干网格中，另外跟踪腕部与肉垫。轻微呼吸时复用原区域。
func _track_edges() -> void:
	if film or checking or rig.contour.is_empty():return
	var hands:=PackedVector2Array()
	if pose_id==0 and not b.board.using_mouse and b.typing<.01:
		for j in 2:
			if rig.limb_blend[j]>.005:
				hands.append((draw_origin+rig.limb_end[j])*height_factor)
				hands.append((draw_origin+rig._curve(j,.62,0.,1.))*height_factor)
	var changed:=edge_trace.size()!=rig.contour.size() or hands.size()!=paw_trace.size()
	var threshold:=pow(3.8*height_factor,2.)
	if not changed:
		for j in hands.size():
			if hands[j].distance_squared_to(paw_trace[j])>threshold:
				changed=true
				break
	if not changed:
		for j in rig.contour.size():
			if edge_trace[j].distance_squared_to(rig.points[rig.contour[j]])>threshold:
				changed=true
				break
	if not changed:return
	paw_trace=hands
	edge_trace.resize(rig.contour.size())
	for j in rig.contour.size():edge_trace[j]=rig.points[rig.contour[j]]
	_refresh_hit(true)

func _refresh_hit(force:=false) -> void:
	if checking: return
	if patrol.active:
		var key:=patrol.outline_key()+64*int(pointer_down)
		if force or key!=patrol.last_hit:
			patrol.last_hit=key
			var poly:=patrol.hit()
			if pointer_down and not moving:
				_bounds(poly,down_local,Vector2(37,37))
				poly=Geometry2D.convex_hull(poly)
			get_window().mouse_passthrough_polygon=poly
		return
	var tag:=(1 if b.typing>0 or b.mouse_use>0 or b.salute<.94 or b.wash>0 or b.knead>0 or b.light>0 else 0)+(2 if b.heart<1.23 or b.sleep>.3 else 0)+(4 if b.flit<4.62 else 0)
	if recital.weight>.001:tag|=16
	if pointer_down and not moving:tag|=8
	if toys.mode!=0:
		# 在道具移动出缓冲范围时才重建边界，避免透明玩具区占满一个大矩形。
		tag=hash([tag,(toys.prop/16.).round(),(toys.handle/16.).round(),not toys.particles.is_empty()])
	if not force and tag==hit_tag: return
	hit_tag=tag
	var win:=get_window()
	var pts:=PackedVector2Array()
	if film:
		win.mouse_passthrough_polygon=pts
		return
	var at:=draw_origin
	for pair in designs[style_id].poses[pose_id].hit:
		var local:=Vector2(pair[0],pair[1])/source_rect.size*sz
		var head:bool=pose_id==0 and local.y<sz.y*.62
		var marg:=Vector2(18,17) if head else Vector2(7,9)
		for offset in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
			pts.append((at+local+marg*offset)*height_factor)
	# 网格、手掌与道具分别留边，透明缓冲本身仍可穿透。
	for v in edge_trace:_bounds(pts,v/height_factor,Vector2.ONE*10.5)
	for v in paw_trace:_bounds(pts,v/height_factor,Vector2.ONE*21.)
	if pose_id==0:
		if tag&1:
			for x in [-45,38]:
				pts.append((draw_origin+Vector2(x,sz.y*.55))*height_factor)
			for x in [-82,82]:
				pts.append((keyboard_position()+Vector2(x,22))*height_factor)
		if tag&2:
			pts.append((eye+Vector2(61,-54))*height_factor)
			pts.append((eye+Vector2(64,10))*height_factor)
		if tag&16:
			_bounds(pts,keyboard_position()+Vector2(0,-12),Vector2(80,60))
		if tag&4:
			pts.append((eye+Vector2(-77,-63))*height_factor)
			pts.append((eye+Vector2(77,-63))*height_factor)
	if toys.mode!=0:
		_bounds(pts,toys.home,Vector2(36,31))
		_bounds(pts,toys.prop,Vector2.ONE*(60. if toys.mode in [5,6] else 44.))
		match toys.mode:
			1:_bounds(pts,toys.handle,Vector2.ONE*42.)
			3:_bounds(pts,Toys.HUB,Vector2(84,75))
			4:_bounds(pts,Vector2(165,220),Vector2(48,34))
			5:_bounds(pts,Vector2(86,159),Vector2(76,75))
		if not toys.particles.is_empty():_bounds(pts,toys.contact,Vector2.ONE*51.)
	if dinner.kind!=0:_bounds(pts,at+sz*Dinner.MOUTHS[style_id]+Vector2(-8,17),Vector2(36,38))
	if life.napping:_bounds(pts,_sleep_mark()+Vector2(20,-28),Vector2(31,31))
	if joined:_bounds(pts,_badge_at(),Vector2(17,16))
	if pointer_down and not moving:_bounds(pts,down_local,Vector2(31,30))
	var hull:=Geometry2D.convex_hull(pts)
	for i in hull.size():hull[i]+=position
	if win.mouse_passthrough_polygon!=hull:win.mouse_passthrough_polygon=hull

func _bounds(pts:PackedVector2Array,center:Vector2,margin:Vector2) -> void:
	for sign_xy in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		pts.append((center+margin*sign_xy)*height_factor)

func _badge_at() -> Vector2:
	if toys.mode!=0:return Vector2(409,220)
	return draw_origin+Vector2(sz.x+1,sz.y-3)

func keyboard_position() -> Vector2:
	return draw_origin+Vector2((rig.wrist[0].x+rig.wrist[1].x)*.5,sz.y-7)

func _draw() -> void:
	if checking or art==null: return
	if patrol.active:
		patrol.draw(self)
		_hold_hint()
		return
	if life.napping and pose_id==6:_dream()
	if toys.mode==Toys.WHEEL:
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE*height_factor)
		toys.draw(self,false)
		draw_set_transform(Vector2.ZERO)
	var offset:=Vector2(0,5.0*(1.0-modulate.a))
	if dinner.kind>0:dinner.behind(self,draw_origin+offset,sz,height_factor,style_id)
	rig.draw(self,art,draw_origin+offset,height_factor,b,toys,toys.aim())
	_track_edges()
	if toys.mode!=0 and toys.mode!=Toys.WHEEL:
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE*height_factor)
		toys.draw(self,false)
		draw_set_transform(Vector2.ZERO)
		rig.in_front(self,art,toys,height_factor)
	if toys.mode!=0:
		# 玩具会重绘脸和爪子的前景，嘴型跟随最后一层脸部网格。
		if b.voice_motion.x>.035 and rig.lips.awake:
			rig.lips.draw(self,rig.points,rig.rest,height_factor,b.voice_motion.x)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE*height_factor)
		toys.sparks(self)
		draw_set_transform(Vector2.ZERO)
	if toys.mode==0 and pose_id==0:
		if recital.hands>.001:
			recital.draw(self,keyboard_position()+Vector2(0,7)+offset,height_factor)
		else:
			details.mouse_device(self,keyboard_position()+Vector2(0,7)+offset,height_factor,b)
			details.keyboard(self,keyboard_position(),height_factor,b)
			details.blanket(self,keyboard_position(),height_factor,b)
		rig.draw_arms(self,art,draw_origin+offset,height_factor)
		recital.ambience(self,keyboard_position()+Vector2(0,7)+offset,height_factor)
		details.light_spot(self,keyboard_position(),height_factor,b)
		details.accents(self,eye,height_factor,b)
	if dinner.kind>0:dinner.draw(self,draw_origin+offset,sz,height_factor,style_id,b,rig,art)
	_hold_hint()
	if joined:details.badge(self,_badge_at(),height_factor)
	if film and film_cursor.x>=0:
		draw_set_transform(film_cursor*height_factor,0,Vector2.ONE*height_factor)
		var pointer:=PackedVector2Array([Vector2.ZERO,Vector2(0,18),Vector2(4,14),Vector2(7,20),Vector2(10,18.5),Vector2(7,12),Vector2(13,12),Vector2.ZERO])
		draw_colored_polygon(pointer,Color("fffaf3"))
		draw_polyline(pointer,Color("352932"),1.45,true)
		draw_set_transform(Vector2.ZERO)

func _in_fur(rel:Vector2) -> bool:
	var r:=Vector2(48,41) if style_id in [1,2] else Vector2(34,30)
	return ((rel-b.face-Vector2(0,-6))/r).length()<1.0

func _pulse() -> int:
	if not has_native: return -1
	return int(ClassDB.class_call_static(&"YuhuanPulse",&"last_activity"))

func _listen() -> void:
	if not tray:return
	var want:=int(not patrol.active and sense and not hidden_pet and pose_id==0 and toys.mode==0 and loft==null and quick==null and not film and not checking)
	if want==listening:return
	raw_flags=_native(13,want)
	last_buttons=DisplayServer.mouse_get_button_state() if want else 0
	listening=want

func _copy(keys:int,clicks:int,move:Vector2) -> void:
	var prior:=b.tap_count
	var pushes:=b.click_count
	b.follow(keys,clicks,move,waiting_gesture<0 and recital.hands==0. and b.love<.03 and b.salute>.89 and not pointer_down and not moving and life.thought==0)
	for j in b.tap_count-prior:sfx.play("key",-5.)
	for j in b.click_count-pushes:sfx.play("click",-3.)

func _sense(dt:float) -> void:
	var pulse:=_native(14) if listening==1 else 0
	if pose_id!=0 or toys.mode!=0 or moving or pointer_down: return
	var rel:Vector2
	var tick:=-1
	if sense:
		rel=(Vector2(DisplayServer.mouse_get_position()-get_window().position)-position)/height_factor-eye
		tick=_pulse()
	else:
		# 关掉桌面感应后，不再查询系统指针或系统活动时间。
		if not inside_window:
			b.have_mouse=false
			return
		rel=get_local_mouse_position()/height_factor-eye
	var before:int=b.pets
	var motion:=rel-b.mouse if b.have_mouse else Vector2.ZERO
	b.observe(rel,tick,joined and _in_fur(rel),dt)
	if sense:
		var clicks:=(pulse>>8)&127
		if not (raw_flags&2):
			var mask:=int(DisplayServer.mouse_get_button_state())
			if mask&7&(~last_buttons):clicks=1
			last_buttons=mask
		_copy(pulse&127,clicks,motion*height_factor)
	if b.pets>before:
		sfx.react("pet")
		active_idle=0
		life.touch(0)
		interactions+=1
		dirty=true

func _concert() -> bool:
	return radio.dance and radio.playing() and radio.selected in [2,3,4] and fposmod(radio.clock,76.)<56. and toys.mode==0 and pose_id==0

func _advance(dt:float) -> void:
	var aim:Variant=null
	if toys.mode!=0:
		var alone:bool=life.playing_alone and not joined and not toys.held
		sim_accum+=dt*(life.play_speed if alone else 1.)
		var before:int=toys.hits
		while sim_accum>=1.0/120.0:
			toys.step(1.0/120.0)
			sim_accum-=1.0/120.0
		if toys.hits>before:
			sfx.play(Sound.CONTACT[toys.mode],-3.)
			sfx.react("toy",.36 if joined else .14,true)
			interactions+=toys.hits-before
			dirty=true
		aim=toys.prop-eye
	b.free_time=not _concert() and life.small_moves and life.thought==0 and dinner.kind==0
	if not b.free_time:b.flit=10
	b.advance(dt,auto_rest and pose_id==0 and not _concert(),aim,moving)
	if life.napping:
		b.breath=sin(life.nap_age*1.94)*1.45
		b.tail*=.09
		b.lean*=.15
	# 连续点选摸头、伸爪、摇尾时，只保留最后一次请求。前一个动作先把腕和肩放稳。
	if waiting_gesture>=0 and life.thought==0 and b.salute>.92 and b.board.blend<.001 and recital.hands<.001:
		life.begin(Habits.LISTEN+waiting_gesture-140)
		if waiting_gesture==141:sfx.react("pet",1.,false)
		else:sfx.play("brush",-11.)
		waiting_gesture=-1
	life.animate(b)
	b.respond(sfx.expression())
	var idle:bool=waiting_gesture<0 and toys.mode==0 and pose_id==0 and not life.napping and dinner.kind==0 and life.thought==0
	idle=idle and b.typing+b.mouse_use<.001 and b.salute>.96 and b.love<.04 and b.flit>=4.6
	if pose_id!=0 or toys.mode!=0 or life.napping or dinner.kind!=0:recital.reset()
	recital.animate(dt,radio,b,idle and not moving and not pointer_down and b.sleep<.48)
	dinner.advance(dt,b,sfx)
	if life.thought==Habits.TOUCH and not life.finishing:
		var tap:=2 if life.elapsed>=2.94 else (1 if life.elapsed>=1.51 else 0)
		if tap>0 and last_tick!=tap:sfx.play("paw",-9.)
		last_tick=tap
	elif life.thought in [1,2,6] and not life.finishing:
		var phase:=floori(life.elapsed*(2.58 if life.thought==2 else 1.12))
		if last_tick!=phase:
			sfx.play("paw" if life.thought==2 else "brush",-7.)
			last_tick=phase
	else:last_tick=-1
	_refresh_hit()
	queue_redraw()

var life:=Habits.new()
var joined:=false
var hidden_pet:=false
var tray:=false
var saved_place:=Vector2i.ZERO
var idle_lock:=true
var active_idle:=0.
var tray_bits:=-1
var pending_solo:=false
var waiting_gesture:=-1
var skip_save:=false
var probe_tick:=-1
var probe_point:=Vector2i.ZERO
var trial:=false
var started:=false
var avoid_fullscreen:=true
var screen_hidden:=false
var force_visible:=false
var poll_full:=0.

func _native(op:int,value:int=0) -> int:
	if not has_native: return 0
	return int(ClassDB.class_call_static(&"YuhuanPulse",&"desktop",op,value))

func _start_desktop(test:bool) -> bool:
	var h:=DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,0)
	var status:=_native(2 if test else 1,h)
	if status==-1:
		skip_save=true
		get_tree().quit()
		return false
	tray=status==1
	if tray: get_tree().auto_accept_quit=false
	_set_join(not tray)
	return true

func _sync(force:=false) -> void:
	if not tray:return
	var state:int=life.mood(b,toys.mode,joined,pose_id!=0 and not life.napping and toys.mode==0)
	var code:=int(joined)|(int(hidden_pet)<<1)|(int(life.self_play)<<2)|(int(life.small_moves)<<3)
	code|=(int(auto_rest)<<4)|(int(sense)<<5)|(int(idle_lock)<<6)|(int(is_pinned)<<7)
	code|=style_id<<8|scale_id<<11|life.rate<<14|toys.mode<<16|state<<20
	code|=int(avoid_fullscreen)<<24|int(dinner.automatic)<<25|sfx.volume<<26
	code|=int(patrol.active)<<32|int(life.napping)<<33|life.thought<<34
	code|=int(loft!=null)<<28|int(dinner.kind==1)<<29|int(dinner.kind==2)<<30|int(b.mouse_use>.07)<<31
	_listen()
	if force or code!=tray_bits:
		_native(3,code)
		tray_bits=code

func _set_join(active:bool) -> void:
	if not active and not tray and not (smoke or checking or film):return
	if hidden_pet and active:_visibility(false)
	_release_pointer()
	active_idle=0
	joined=active
	b.gestures=joined
	b.clear_sensing()
	if active:
		b.wake()
		if life.napping: _rise()
	if not joined:
		b.love=0
		b.heart=5
		b.salute=5
		if toys.mode!=0 and not life.playing_alone:
			life.playing_alone=true
			life.countdown=8.
		if toys.mode!=0 and life.playing_alone:life.countdown=maxf(4.0,life.countdown)
	get_window().mouse_passthrough=false
	get_window().unfocusable=not active or smoke or film
	_refresh_hit(true)
	_sync(true)
	queue_redraw()

func _screen_change(full:bool) -> void:
	if not full:
		force_visible=false
		if screen_hidden:_visibility(false,true)
	elif not force_visible and not hidden_pet and not moving and not pointer_down and not toys.held:
		_visibility(true,true)

func _visibility(hide:bool,from_screen:=false) -> void:
	if not tray or hide==hidden_pet:return
	if not from_screen and not hide and screen_hidden:force_visible=true
	screen_hidden=from_screen and hide
	if hide:
		if patrol.active and not from_screen:_stop_patrol()
		_close_quick()
		sfx.quiet()
		_set_join(false)
		_save()
	hidden_pet=hide
	_native(5,1 if hide else 0)
	b.clear_sensing()
	if not hide:
		OS.low_processor_usage_mode_sleep_usec=16000
		if patrol.active:_refresh_hit(true)
		else:_present()
	_sync(true)
	queue_redraw()

func _return_home() -> void:
	if hidden_pet:_visibility(false)
	var win:=get_window()
	var target:=DisplayServer.screen_get_usable_rect(DisplayServer.get_primary_screen())
	home_anchor=Vector2i.ZERO
	win.position=_clamp_to_screen(target.end-win.size-Vector2i(36,18),win.size,target)
	saved_place=win.position+anchor_px
	dirty=true
	_sync(true)

func _awake_game(kind:int,alone:bool) -> void:
	if pending>=0:return
	pending_solo=alone
	_choose(50+kind)

func _start_patrol() -> void:
	if patrol.active or checking or film:return
	if hidden_pet:_visibility(false)
	pending=-1
	pending_solo=false
	mix_out=0.
	modulate.a=1.
	_set_join(false)
	_switch_mode(0)
	_present()
	var win:=get_window()
	var bounds:=DisplayServer.screen_get_usable_rect(win.current_screen)
	patrol.start(bounds,win.position+anchor_px,height_factor,style_id,life.rate)
	win.title="玉环 · 桌面巡航 · "+designs[style_id].label
	# 不扩大为全屏透明层，始终是围着猫身的小窗口。
	position=Vector2.ZERO
	height_factor=patrol.factor
	anchor_px=patrol.anchor()
	draw_origin=Vector2(16,18)
	sz=Vector2(260,146)
	win.mouse_passthrough_polygon=PackedVector2Array()
	win.size=patrol.scaled
	win.position=patrol.corner()
	_refresh_hit(true)
	_sync(true)
	queue_redraw()

func _stop_patrol(keep_here:=false) -> void:
	if not patrol.active:return
	var win:=get_window()
	var destination:=win.position+anchor_px if keep_here else patrol.home
	patrol.active=false
	var area:=DisplayServer.screen_get_usable_rect(win.current_screen)
	win.position=_clamp_to_screen(destination-anchor_px,win.size,area)
	b.clear_sensing()
	b.wake()
	_present()
	win.position=_clamp_to_screen(destination-anchor_px,win.size,area)
	saved_place=win.position+anchor_px
	dirty=true
	_sync(true)
	queue_redraw()

func _patrol_tick(dt:float) -> void:
	if not pointer_down and not moving and quick==null:
		var win:=get_window()
		if patrol.work!=DisplayServer.screen_get_usable_rect(win.current_screen):
			_stop_patrol(true)
			return
		patrol.tick(dt,sfx)
		var corner:=patrol.corner()
		if win.position!=corner:win.position=corner
	_refresh_hit()
	queue_redraw()
	_cadence(30 if patrol.phase==patrol.WAIT and patrol.turn==0. and patrol.age>1.4 else 0)

func _sleep_mark() -> Vector2:
	return draw_origin+Vector2(sz.x*.19,0.)

func _dream() -> void:
	var origin:=_sleep_mark()
	var tint:=Color("627199")
	for i in 3:
		var t:=fmod(life.nap_age*.32+i/3.,1.)
		var p:=origin+Vector2(39.*t+sin(4.*t)*3.,-8.-t*42.)
		var ink:=Color(tint,.92*sin(PI*t))
		var v:=PackedVector2Array()
		for k in [Vector2(-5,-4),Vector2(4,-4),Vector2(-4,4),Vector2(5,4)]:
			v.append((p+k*(.74+.46*t))*height_factor)
		draw_polyline(v,Color(1.,.99,.95,ink.a),4.6*height_factor,true)
		draw_polyline(v,ink,2.25*height_factor,true)

func _sleep_now() -> void:
	if hidden_pet:_visibility(false)
	if life.napping:
		_rise()
		return
	pending=-1
	pending_solo=false
	mix_out=0.
	_set_join(false)
	_switch_mode(0)
	life.sleep_now(true,false)
	_nap()

func _nap() -> void:
	sfx.react("sleep",.65,true)
	life.napping=true
	probe_point=DisplayServer.mouse_get_position() if sense and not life.hand_nap and not life.light_nap else Vector2i.ZERO
	probe_tick=_pulse() if sense and not life.hand_nap and not life.light_nap else -1
	_choose(84)

func _rise() -> void:
	life.rise()
	sfx.react("wake",.52,true)
	b.wake()
	b.sleep=0
	b.return_greeting=.0
	_choose(85)

func _do_life(dt:float) -> void:
	if pending>=0 or hidden_pet or quick!=null or pointer_down or moving:return
	if waiting_gesture>=0 and life.thought==0:return
	# 小憩或主动哄睡时不探测全局输入。久坐离开后再回来，持续活动才叫醒它。
	if life.napping and not life.hand_nap and not life.light_nap and sense and not trial and not film and life.nap_age>16.:
		var tick:=_pulse()
		var here:=DisplayServer.mouse_get_position()
		if probe_tick!=tick or probe_point.distance_to(here)>10.:
			life.wake_lag+=minf(dt,.08)
			probe_tick=tick
			probe_point=here
		else:life.wake_lag=maxf(0.,life.wake_lag-dt*.4)
		if life.wake_lag>.38:
			_rise()
			return
	var lock:bool=moving or pointer_down or toys.held
	if dinner.kind>0:
		if dinner.clock>=dinner.duration and not lock:
			sfx.react("snack",.5 if dinner.kind==2 else .21,true)
			_choose(50)
		return
	if _concert() and life.thought==0:return
	if dinner.automatic and not lock and not life.napping and pose_id==0 and toys.mode==0:
		dinner.next_time-=dt
		if dinner.next_time<=0 and life.thought==0 and b.typing+b.mouse_use<.01 and b.salute>1. and b.love==0. and b.sleep<.41:
			_choose(104 if dinner.previous==1 else 103)
			return
	var which:int=life.decide(dt,b,toys.mode,lock,joined,auto_rest,pose_id!=0 and toys.mode==0 and not life.napping)
	if which==Habits.NUZZLE:sfx.react("pet",.47,true)
	if which>=Habits.PLAY: _awake_game(which-Habits.PLAY,true)
	elif which==-1: _awake_game(0,false)
	elif which==Habits.NAP: _nap()
	elif which==Habits.WAKE: _rise()

func _idle_guard(dt:float) -> void:
	if not joined or not tray or not idle_lock:return
	if pointer_down or moving or toys.held or quick!=null:
		active_idle=0
		return
	active_idle+=dt
	if active_idle>=90:_set_join(false)

var fps_index:=2
const CAPS:=[60,90,120]

func _cadence(rest:=0) -> void:
	if film or checking or smoke:return
	var fps:int=CAPS[fps_index] if rest==0 else rest
	if Engine.max_fps!=fps:Engine.max_fps=fps
	OS.low_processor_usage_mode=rest>0
	OS.low_processor_usage_mode_sleep_usec=800

func _update_tick(delta:float) -> bool:
	if not updater.enabled:return false
	var serial:int=updater.serial
	var quiet:=not hidden_pet and loft==null and quick==null and not pointer_down
	updater.tick(delta,quiet)
	if updater.serial!=serial and card is Shelf:card.queue_redraw()
	if updater.notify and tray and quiet and _native(12)==0:
		updater.notify=false
		_native(20)
	if updater.phase=="ready":
		if loft!=null:
			updater.cancel()
			return false
		dirty=true
		_save()
		if dirty:
			updater.cancel()
			return false
		if updater.commit():
			_close_quick()
			get_tree().quit()
			return true
	return false

func _process(delta:float) -> void:
	radio.update(delta)
	if file_busy:return
	if quick!=null and not (smoke and not trial):
		popup_age+=delta
		if quick.has_focus():had_focus=true
		elif had_focus and popup_age>.18:_close_quick()
	if checking or (smoke and not trial) or film:return
	if not smoke and _update_tick(delta):return
	if loft!=null:_cadence(45 if playroom.a.paused or playroom.views.browsing else 0)
	if tray:
		var cmd:=_native(4)
		if cmd>0:
			_choose(cmd)
			if cmd==40:return
		if loft!=null:return
		if avoid_fullscreen and not trial and quick==null:
			poll_full-=delta
			if poll_full<=0:
				poll_full=.32
				_screen_change(_native(12)!=0)
	if loft!=null:return
	if hidden_pet:
		_cadence(12 if quick==null else 60)
		return
	if pointer_down and not trial:
		_move_pet(DisplayServer.mouse_get_position())
		_held_for(.001*(Time.get_ticks_msec()-hold_since))
	var dt:=minf(.08,delta)
	_idle_guard(minf(.5,delta))
	if pending>=0 and not pointer_down and not moving and quick==null:
		mix_out+=dt
		modulate.a=1.0-smoothstep(0,.138,mix_out)
		if mix_out>=.138:
			var choice:=pending
			pending=-1
			_apply_choice(choice)
			mix_out=0
	else:
		modulate.a=move_toward(modulate.a,1,dt*4.55)
	if dirty:
		flush_countdown-=dt
		if flush_countdown<=0:_save()
	if patrol.active:
		_patrol_tick(dt)
		return
	if not trial and quick==null:_sense(dt)
	_do_life(dt)
	_advance(dt)
	_sync()
	var quiet:bool=sfx.voice=="" and not pointer_down and quick==null and dinner.kind==0 and toys.mode==0 and b.idle>5.5 and b.flit>4.6 and modulate.a==1 and life.thought==0
	quiet=quiet and recital.hands==0. and b.blink_phase>.45 and b.hold_look<=0. and b.ear<=.01 and b.since_mouse>1.3 and b.typing+b.mouse_use<.01
	_cadence((24 if life.napping else 45) if quiet else 0)


func _greet() -> void:
	waiting_gesture=-1
	life.touch(0)
	life.release_action()
	interactions+=1
	dirty=true
	if pose_id!=0:
		_choose(50)
		return
	sfx.react("greet")
	b.greet(0 if b.mouse.x<0 else 1)

func _feed(kind:int) -> void:
	_switch_mode(0)
	pose_id=3
	dinner.start(kind,b,sfx)

func _switch_mode(kind:int) -> void:
	waiting_gesture=-1
	dinner.start(0,b,sfx)
	if kind!=0:sfx.play("select",-6.)
	toys.start(kind)
	pose_id=5 if toys.high_pose() else (4 if kind>1 else 0)
	life.new_game(kind,pending_solo or (not joined and kind>0))
	pending_solo=false
	b.wake()
	b.clear_sensing()
	b.heart=4
	b.salute=4
	b.typing=0
	b.love=0
	b.sleep=0
	b.snuggle=0
	b.eyelid=0
	sim_accum=0

func _set_look(id:int) -> void:
	if id<0 or id>=designs.size():return
	style_id=id
	dirty=true
	if patrol.active:
		patrol.wear(id)
		get_window().title="玉环 · 桌面巡航 · "+designs[id].label
		_refresh_hit(true)
		queue_redraw()
	elif loft!=null:playroom.wear(id)
	else:_present()
	_sync(true)
	_save()

func _choose(id:int) -> void:
	if id in [126,127]:
		_open_menu()
		if id==127 and card is Shelf:card._go(Shelf.UPDATES)
		return
	active_idle=0
	if id in [120,123]:
		if loft!=null:return
		_close_quick()
		_show_quick(id==123)
		return
	if quick!=null:_close_quick()
	if id>=10 and id<=14 and (patrol.active or loft!=null):
		_set_look(id-10)
		return
	if id==124:
		if loft!=null:_leave_loft()
		if patrol.active:_stop_patrol()
		else:_start_patrol()
		return
	if patrol.active and id not in [33,34,35,40,64,65,66,67,69,80,81,82,105,110,111,112,113]:
		_stop_patrol()
	if id>=140 and id<=143:
		if loft!=null:_leave_loft()
		if hidden_pet:_visibility(false)
		pending=-1
		modulate.a=1.
		if pose_id!=0 or toys.mode!=0 or life.napping:
			_switch_mode(0)
			_present()
		b.wake()
		b.end_copy()
		b.since_tap=9.
		life.release_action()
		waiting_gesture=id
		return
	if id==125:
		if loft!=null:_leave_loft()
		_sleep_now()
		return
	if id==50 and pose_id==0 and toys.mode==0 and not life.napping and loft==null:
		waiting_gesture=-1
		life.release_action()
		b.end_copy()
		return
	if id in [121,122] and pose_id==0 and toys.mode==0:
		_affection(id)
		return
	if id>=100 and id<=102:
		_open_loft(id-100)
		return
	if id in [110,111,112,113]:
		_volume(id-110)
		return
	if loft!=null and id!=40:
		if id in [68,61]:
			if loft.mode==Window.MODE_MINIMIZED:loft.mode=Window.MODE_WINDOWED
			loft.grab_focus()
			return
		_leave_loft()
		if id==60:return
	if hidden_pet and id in [103,104]:_visibility(false)
	if hidden_pet and (id in [20,21,22,23,63] or (id>=50 and id<=57)):_visibility(false)
	if id in [60,61,62,63,68]:
		match id:
			60:_set_join(not joined)
			61:_visibility(not hidden_pet)
			62:_return_home()
			63:_awake_game(life.choose(),true)
			68:
				if hidden_pet:_visibility(false)
				else:_return_home()
		return
	if not (checking or (smoke and not trial) or film) and (id in [10,11,12,13,14,20,21,22,23,50,51,52,53,54,55,56,57,84,85,103,104,121,122]):
		pending=id
		mix_out=0
		return
	_apply_choice(id)


const Transfer=preload("res://scripts/transfer.gd")
const BACKUP:="user://before-transfer.yuhuan"
var file_busy:=false
var transfer_note:=""
var transfer_bad:=false

func _backup_path() -> String:
	return OS.get_executable_path().get_base_dir().path_join("test-before.yuhuan") if smoke else BACKUP

func _capture_preferences() -> Dictionary:
	var anchor:=get_window().position+anchor_px
	if patrol.active:anchor=patrol.home
	elif toys.mode!=0 and home_anchor!=Vector2i.ZERO:anchor=home_anchor
	return Transfer.capture(_preferences(),anchor)

func _send_file(path:String) -> bool:
	var ok:=Transfer.write_file(path,Transfer.payload(_capture_preferences()))
	transfer_note="个人设置已导出" if ok else "保存失败，请换一个可写目录"
	transfer_bad=not ok
	return ok

func _import_file(path:String,undo:=false) -> bool:
	var reader:=Transfer.new()
	var data:=reader.read(path)
	transfer_bad=true
	if data.is_empty():
		transfer_note=reader.message
		return false
	var cfg:=Transfer.unpack(data)
	if not undo and not Transfer.write_file(_backup_path(),Transfer.payload(_capture_preferences())):
		transfer_note="无法备份，原设置已保留"
		return false
	var destination:=SAVE_PATH if not smoke else OS.get_executable_path().get_base_dir().path_join("test-import.cfg")
	if not Transfer.write_file(destination,cfg.encode_to_text()):
		transfer_note="无法写入，原设置已保留"
		return false
	if patrol.active:_stop_patrol()
	pending=-1
	pending_solo=false
	home_anchor=Vector2i.ZERO
	_switch_mode(0)
	if tray and joined:_set_join(false)
	_configure(cfg)
	if not avoid_fullscreen:_screen_change(false)
	poll_full=0.
	_present(true)
	saved_place=get_window().position+anchor_px
	dirty=true
	_save()
	_cadence()
	_sync(true)
	transfer_note="已恢复导入前的设置" if undo else "已导入，设置已生效"
	transfer_bad=false
	return true

func _transfer_dialog(saving:bool) -> void:
	if file_busy or quick==null:return
	file_busy=true
	transfer_note=""
	transfer_bad=false
	var title:="导出玉环设置" if saving else "导入玉环设置"
	var initial:="玉环设置-"+Time.get_date_string_from_system()+".yuhuan" if saving else ""
	var mode:=DisplayServer.FILE_DIALOG_MODE_SAVE_FILE if saving else DisplayServer.FILE_DIALOG_MODE_OPEN_FILE
	var folder:=OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	var filters:=PackedStringArray(["*.yuhuan;玉环个人设置"])
	var err:=DisplayServer.file_dialog_show(title,folder,initial,false,mode,filters,_on_file.bind(saving),quick.get_window_id())
	if err!=OK:
		file_busy=false
		transfer_note="未能打开文件窗口，请重试"
		transfer_bad=true
		card.update_panel(_menu_data())

func _on_file(accepted:bool,paths:PackedStringArray,_filter:int,saving:bool) -> void:
	file_busy=false
	if accepted and not paths.is_empty():
		var path:=paths[0]
		if saving:
			if path.get_extension().to_lower()=="yuhuan":_send_file(path)
			elif path.get_extension().is_empty() and not FileAccess.file_exists(path+".yuhuan"):_send_file(path+".yuhuan")
			else:
				transfer_bad=true
				transfer_note="请保留 .yuhuan 文件后缀"
		else:_import_file(path)
	if quick!=null and card is Shelf:
		popup_age=0.
		had_focus=false
		card.update_panel(_menu_data())
		quick.grab_focus()

func _open_menu() -> void:
	if file_busy:return
	transfer_note=""
	transfer_bad=false
	if quick!=null:_close_quick()
	_show_quick(false,true)

func _menu_data() -> Dictionary:
	var keys:=_native(7)
	var status:String=NAMES[toys.mode]
	if loft!=null:status="猫屋追逐"
	elif hidden_pet:status="已隐藏"
	elif patrol.active:status="桌面巡航"
	elif life.napping:status="睡梦中"
	elif dinner.kind:status="喝水中" if dinner.kind==1 else "吃饭中"
	elif toys.mode==0 and pose_id:status=POSES[pose_id]
	elif radio.playing():status=Radio.NAMES[radio.selected]
	_preferences()
	return {"updates":updater,"music":radio,"modes":modes.summaries(),"active":modes.active,"revert":not modes.undo.is_empty(),"fps":fps_index,"msg":transfer_note,"bad":transfer_bad,"undo":FileAccess.file_exists(_backup_path()),
		"style":style_id,"status":status,"roaming":patrol.active,"nap":life.napping,"px":HEIGHTS[scale_id],
		"play_key":"Ctrl+Alt+Y" if keys&2 else "快捷键占用","hide_key":"Ctrl+Alt+H" if keys&4 else "",
		"hidden":hidden_pet,"tray":tray,"volume":sfx.volume,"scale":scale_id,"rate":life.rate,
		"play":life.self_play,"moves":life.small_moves,"naps":auto_rest,"long_rest":life.long_rest,"meals":dinner.automatic,
		"sense":sense,"pin":is_pinned,"lock":idle_lock,"full":avoid_fullscreen,"startup":_native(18),
		"joined":joined,"room":loft!=null,"place":room_view,"toy":toys.mode}

# 保存过的设置属于当前方案。只切换陪伴参数，不移动用户摆好的位置。
func _profile_action(id:int,source:Window) -> void:
	var cfg:=_preferences()
	var refresh:=true
	var note:=""
	if id>=200 and id<200+modes.slots.size():
		if modes.active==id-200:return
		modes.choose(id-200)
	elif id in [220,221]:
		var problem:=modes.rename_or_copy(card.mode_name(),id==221)
		if problem!="":
			card.mode_error(problem)
			return
		note="已改名" if id==221 else "已保存为新模式"
		refresh=false
	elif id==222:
		modes.reset()
		note="已恢复"
	elif id==223:
		modes.erase_custom()
		note="已删除，回到日常相伴"
	elif id==224:
		modes.revert()
		note="已撤销恢复"
	else:return
	if refresh:
		if patrol.active:
			_stop_patrol(true)
			cfg.set_value("pet","place",saved_place)
		pending=-1
		pending_solo=false
		modulate.a=1.
		_switch_mode(0)
		Modes.apply(cfg,modes.slots[modes.active].values)
		_apply_settings(cfg)
		if not avoid_fullscreen:_screen_change(false)
		poll_full=0.
		_present()
		_cadence()
		_sync(true)
	dirty=true
	_save()
	if dirty and not smoke and not checking:note="本次保存失败，请检查磁盘"
	if quick==source:
		card.update_panel(_menu_data())
		card.mode_done(note)

# 保持设置页打开，可连续调整多个开关。涉及改变动作的命令回到桌面再执行。
func _menu_pick(id:int,source:Window) -> void:
	if source!=quick or not card is Shelf:return
	if file_busy:return
	if card.page==Shelf.UPDATES and id>=updater.CHECK and id<=updater.CANCEL:
		if id!=updater.APPLY or loft==null:updater.action(id)
		card.queue_redraw()
		return
	if id>=Radio.START and card.page==Shelf.MUSIC:
		radio.command(id)
		if id<=Radio.MOVE:dirty=true
		card.update_panel(_menu_data())
		return
	if id>=200 and id<=224:
		_profile_action(id,source)
		return
	if id in [130,131]:
		_transfer_dialog(id==130)
		return
	elif id==132:_import_file(_backup_path(),true)
	elif id in [135,136,137]:
		fps_index=id-135
		_cadence()
		dirty=true
		_save()
	elif id==90:_native(19)
	elif id in [110,111,112,113]:_volume(id-110)
	elif id>=10 and id<=14:_set_look(id-10)
	elif id in [33,34,35,64,65,66,67,69,80,81,82,105,146,147,148] or (id>=70 and id<=76 and not patrol.active):
		_apply_choice(id)
		_sync(true)
		_save()
	else:
		_close_quick()
		if hidden_pet and id in [121,122,125]:_visibility(false)
		_choose(id)
		return
	if quick==source:
		card.update_panel(_menu_data())
		if id==67:card._go(Shelf.HABITS)

func _apply_choice(id: int) -> void:
	match id:
		121,122:
			_affection(id)
			return
		103,104:_feed(id-102)
		105:dinner.automatic=not dinner.automatic
		10,11,12,13,14: style_id = id - 10
		20,21,22,23:
			var choice:=((pose_id+1)%POSES.size()) if id==23 else id-20
			_switch_mode(0)
			pose_id=choice

		50,51,52,53,54,55,56,57: _switch_mode(id-50)
		70,71,72,73,74,75,76: scale_id=id-70
		80,81,82:
			life.change_rate(id-80)
			patrol.rate=life.rate
		84:
			life.napping=true
			pose_id=6
			b.clear_sensing()
		85:
			pose_id=0
			b.clear_sensing()
			life.next_action=2.8
		30,31: scale_id = clampi(scale_id + (1 if id == 31 else -1), 0, HEIGHTS.size()-1)
		32: scale_id = 2
		33: is_pinned = not is_pinned
		34,146,147,148:
			auto_rest=(not auto_rest) if id==34 else id!=146
			life.set_rest(id==148)
			b.wake()
		35:
			sense=not sense
			b.clear_sensing()
			b.wake()
		64:
			life.self_play=not life.self_play
			if life.self_play: life.next_game=12*life.pace()
			elif life.playing_alone and not joined: _awake_game(0,false)
		65:
			life.small_moves=not life.small_moves
			if not life.small_moves:life.release_action()
		66:idle_lock=not idle_lock
		67:life.preference.fill(0)
		69:
			avoid_fullscreen=not avoid_fullscreen
			poll_full=0.
			if not avoid_fullscreen:_screen_change(false)
		40:
			get_tree().quit()
			return
		_: return
	dirty=true
	if patrol.active:
		get_window().always_on_top=is_pinned and not smoke
		_sync(true)
	else:_present()

const Tuning=preload("res://scripts/tuning.gd")
const Quick=preload("res://scripts/quick_menu.gd")
const HOLD_TIME:=.52
var quick:Window
var card:Node2D
var hold_time:=0.
var down_local:=Vector2.ZERO
var hold_since:=0
var popup_age:=0.
var had_focus:=false

func _begin_hold(local:Vector2) -> void:
	press_pos=DisplayServer.mouse_get_position()
	start_pos=get_window().position
	down_local=local
	pointer_down=true
	moving=false
	hold_time=0.
	hold_since=Time.get_ticks_msec()

func _move_pet(now:Vector2i) -> void:
	var diff:=now-press_pos
	if not moving and diff.length()<maxf(6.,4.*height_factor):return
	if not moving:
		moving=true
		life.release_action()
		home_anchor=Vector2i.ZERO
		hold_time=0.
	get_window().position=start_pos+diff

func _held_for(t:float) -> void:
	if not pointer_down or moving:return
	hold_time=t
	if t>=HOLD_TIME:_show_quick()

func _hold_hint() -> void:
	if not pointer_down or moving or hold_time<.14:return
	var p:=down_local+Vector2(19,-18)
	p=p.clamp(Vector2(13,13)-position/height_factor,(Vector2(get_window().size)-position)/height_factor-Vector2(13,13))
	draw_set_transform(p*height_factor,0.,Vector2.ONE*height_factor)
	draw_circle(Vector2.ZERO,10.5,Color("fff8e9f0"),true,-1.,true)
	draw_arc(Vector2.ZERO,7.,-PI*.5,-PI*.5+TAU*smoothstep(.14,HOLD_TIME,hold_time),32,Color("267967"),2.6,true)
	draw_set_transform(Vector2.ZERO)

func _show_quick(adjust:=false,menu:=false) -> void:
	if quick!=null or (loft!=null and not menu):return
	if hidden_pet and not menu:_visibility(false)
	_release_pointer()
	active_idle=0.
	if pending in [84,85]:_apply_choice(pending)
	pending=-1
	mix_out=0.
	modulate.a=1.
	pending_solo=false
	popup_age=0.
	had_focus=false
	var win:=get_window()
	var screen:=win.current_screen
	var mouse:=DisplayServer.mouse_get_position()
	if menu:
		for j in DisplayServer.get_screen_count():
			if Rect2i(DisplayServer.screen_get_position(j),DisplayServer.screen_get_size(j)).has_point(mouse):
				screen=j
				break
	var usable:=DisplayServer.screen_get_usable_rect(screen)
	var dpi:=clampf(DisplayServer.screen_get_dpi(screen)/96.,1.,1.75)
	var base_size:=Shelf.PANEL if menu else (Tuning.PANEL if adjust else Quick.SIZE)
	dpi=minf(dpi,minf((usable.size.x-6.)/base_size.x,(usable.size.y-6.)/base_size.y))
	var dims:=Vector2i((Vector2(base_size)*dpi).round())
	var cat:=Rect2i(win.position+Vector2i(position+draw_origin*height_factor),Vector2i(sz*height_factor))
	var corner:=Vector2i(cat.end.x+2,cat.get_center().y-roundi(dims.y*.58))
	if usable.end.x-corner.x<dims.x and cat.position.x-usable.position.x>usable.end.x-cat.end.x:
		corner.x=cat.position.x-dims.x-2
	if menu:corner=_menu_corner(mouse,dims,usable)
	quick=Window.new()
	# 面板中试鼠标、点档位时暂停桌面计数，关闭后不会补做一串点击。
	_listen()
	quick.visible=false
	quick.force_native=true
	quick.borderless=true
	quick.transparent=true
	quick.transparent_bg=true
	quick.unresizable=true
	quick.unfocusable=false
	quick.always_on_top=not smoke
	quick.title="玉环 · 菜单" if menu else ("玉环 · 表情与动作" if adjust else "陪玉环玩")
	quick.content_scale_size=base_size
	quick.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	quick.size=dims
	quick.initial_position=Window.WINDOW_INITIAL_POSITION_ABSOLUTE
	quick.position=_clamp_to_screen(corner,dims,usable)
	add_child(quick)
	card=Shelf.new() if menu else (Tuning.new() if adjust else Quick.new())
	var status:String="桌面巡航" if patrol.active else NAMES[toys.mode]
	if dinner.kind>0:status="喝水中" if dinner.kind==1 else "吃饭中"
	elif toys.mode==0 and pose_id!=0:status="午睡中" if pose_id in [2,6] else POSES[pose_id]
	if menu:card.update_panel(_menu_data())
	elif adjust:
		card.start(style_id,designs[style_id],b.traits,b.board.mouse_range)
		card.saved.connect(_save_tuning,CONNECT_DEFERRED)
	else:
		var portrait_id:=style_id
		card.setup(portrait_id,designs[portrait_id].code,designs[portrait_id].label+"   ·   "+status,pose_id!=0 or toys.mode!=0 or patrol.active,room_view,patrol.active,life.napping)
	quick.add_child(card)
	if menu:card.picked.connect(_menu_pick.bind(quick),CONNECT_DEFERRED)
	else:card.picked.connect(_quick_pick,CONNECT_DEFERRED)
	card.dismissed.connect(_close_quick,CONNECT_DEFERRED)
	quick.close_requested.connect(_close_quick,CONNECT_DEFERRED)
	quick.focus_exited.connect(_blur_quick.bind(quick),CONNECT_DEFERRED)
	quick.show()
	if tray:_native(17,DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,quick.get_window_id()))
	quick.grab_focus()

func _menu_corner(mouse:Vector2i,dims:Vector2i,usable:Rect2i) -> Vector2i:
	var point:=mouse-Vector2i(14,20)
	if point.x+dims.x>usable.end.x:point.x=mouse.x-dims.x+14
	if point.y+dims.y>usable.end.y:point.y=mouse.y-dims.y+20
	return _clamp_to_screen(point,dims,usable)

func _blur_quick(which:Window) -> void:
	if not file_busy and which==quick and quick!=null and not (smoke and not trial) and not quick.has_focus() and popup_age>.1:_close_quick()

func _close_quick() -> void:
	if quick==null or file_busy:return
	var target:=quick
	quick=null
	card=null
	target.hide()
	target.queue_free()
	_listen()
	b.have_mouse=false
	b.stamp=-1
	active_idle=0.

func _save_tuning(v:Vector4i,span:int) -> void:
	b.tune(v,span)
	dirty=true
	_save()
	_close_quick()
	queue_redraw()

func _quick_pick(id:int) -> void:
	if quick==null:return
	_close_quick()
	if id in [51,52,53,55] and not joined:_set_join(true)
	_choose(id)

func _affection(id:int) -> void:
	waiting_gesture=-1
	life.release_action()
	if pose_id!=0 or toys.mode!=0 or life.napping:
		_switch_mode(0)
		_present()
	else:
		b.wake()
		b.end_copy()
	if id==122:
		_greet()
		return
	life.touch(0)
	interactions+=1
	dirty=true
	b.love=1.
	b.heart=0.
	b.pets+=1
	b.ear=1.
	b.ear_side=1
	sfx.react("pet")

func _unhandled_input(event: InputEvent) -> void:
	if file_busy or checking or film or hidden_pet or loft!=null:return
	if event is InputEventMouseMotion:
		if toys.held:
			var now:=Time.get_ticks_msec()
			toys.drag((event.position-position)/height_factor,(now-last_motion_ms)/1000.0)
			last_motion_ms=now
		elif pointer_down:_move_pet(DisplayServer.mouse_get_position())
	if event is InputEventMouseButton and event.pressed:
		active_idle=0
		if quick!=null:
			_close_quick()
			if event.button_index!=MOUSE_BUTTON_RIGHT:return
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				var local:Vector2=(event.position-position)/height_factor
				if joined and local.distance_to(_badge_at())<10.0:
					_set_join(false)
					return
				if joined and toys.grab(local):
					sfx.play("paw",-2.)
					life.touch(toys.mode)
					dirty=true
					last_motion_ms=Time.get_ticks_msec()
				elif Rect2(draw_origin,sz).grow(8).has_point(local) or (toys.mode==0 and dinner.kind==0):
					_begin_hold(local)
			MOUSE_BUTTON_RIGHT:
				_release_pointer()
				_open_menu()
			MOUSE_BUTTON_MIDDLE:
				if joined:_choose(23)
			MOUSE_BUTTON_WHEEL_DOWN:
				if joined:_choose(30)
			MOUSE_BUTTON_WHEEL_UP:
				if joined:_choose(31)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if pointer_down and not moving and not smoke:
			_move_pet(DisplayServer.mouse_get_position())
			_held_for(.001*(Time.get_ticks_msec()-hold_since))
		var tap:=pointer_down and not moving and Rect2(draw_origin,sz).grow(3).has_point(down_local)
		_release_pointer()
		if tap and patrol.active:
			_stop_patrol(true)
			return
		if tap and pending<0 and dinner.kind==0 and toys.mode==0:
			if life.napping:_rise()
			elif pose_id==0:_greet()
	elif joined and event is InputEventKey and event.pressed and not event.echo:
		for action in COMMANDS:
			if event.is_action_pressed(action):
				_choose(COMMANDS[action][1])
				get_viewport().set_input_as_handled()
				return
		if sense and not (raw_flags&1) and pose_id==0:
			_copy(1,0,Vector2.ZERO)

func _release_pointer() -> void:
	if toys.held:
		if Time.get_ticks_msec()-last_motion_ms>140: toys.cursor_v=Vector2.ZERO
		toys.release()
	if moving:
		var w:=get_window()
		w.position=_clamp_to_screen(w.position,w.size,DisplayServer.screen_get_usable_rect(w.current_screen))
		saved_place=w.position+anchor_px
		if patrol.active:_stop_patrol(true)
		dirty=true
	hold_time=0.
	pointer_down=false
	moving=false
	b.have_mouse=false
	b.stamp=-1

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and tray and started:
		_visibility(true)
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		_release_pointer()
		_save()

func _verify() -> void:
	if not updater.verify():
		_fail("更新组件、版本比较或提醒检查失败")
		return
	if not preload("res://scripts/companion_checks.gd").music():
		_fail("电台音轨或配置检查失败")
		return
	if not preload("res://scripts/companion_checks.gd").profiles():
		_fail("配置隔离、模式恢复或迁移失败")
		return
	if not preload("res://scripts/companion_checks.gd").motion():
		_fail("设备收爪或切换玩具时的爪垫坐标异常")
		return
	if not preload("res://scripts/companion_checks.gd").patrol():
		_fail("巡航边界、帧率或节奏异常")
		return
	if not preload("res://scripts/room_checks.gd").run():
		_fail("追逐验证失败")
		return
	var count := 0
	for i in designs.size():
		style_id = i
		for j in POSES.size():
			pose_id = j
			for k in HEIGHTS.size():
				scale_id = k
				if not _refresh_geometry() or not Rect2(Vector2.ZERO, art.get_size()).encloses(source_rect):
					_fail("图集区域越界")
					return
				if designs[i].poses[j].hit.size() < 6 or render_size.y <= 0 or render_size.x < 50:
					_fail("尺寸或命中区域异常")
					return
				if pose_id == 0 and not is_equal_approx(render_size.y,HEIGHTS[k]):
					_fail("坐高换算错误")
					return
				count += 1
	var screen := Rect2i(-1920, 40, 1920, 1024)
	if _clamp_to_screen(Vector2i(500,9999),Vector2i(160,160),screen) != Vector2i(-160,904):
		_fail("多屏边界算法错误")
		return
	for action in COMMANDS:
		if not InputMap.has_action(action) or InputMap.action_get_events(action).is_empty():
			_fail("缺少快捷键")
			return
	_choose(31)
	_choose(23)
	if scale_id != HEIGHTS.size()-1 or pose_id != 0:
		_fail("切换或缩放错误")
		return
	for i in range(10):
		_choose(30)
	if scale_id != 0:
		_fail("最小尺寸约束失效")
		return
	_choose(32)
	_choose(13)
	_choose(22)
	_choose(33)
	if is_pinned or pose_id != 2 or style_id != 3 or scale_id != 2:
		_fail("菜单指令错误")
		return
	var hit_counts: Array=[]
	for kind in range(1,8):
		_choose(50+kind)
		for step in 1200:
			toys.step(1.0/120)
			if not toys.prop.is_finite() or not is_finite(toys.spin):
				_fail("玩具坐标异常")
				return
		hit_counts.append(toys.hits)
		if toys.hits==0:
			_fail("玉环未碰到玩具 %d" % kind)
			return
		if kind==Toys.BUBBLE and toys.burst>0:
			if toys.grab(toys.prop):
				_fail("已经破裂的泡泡仍能抓取")
				return
			for frame in 62:
				toys.step(1.0/120)
				if toys.burst<=0: break
		var from: Vector2 = toys.prop if kind!=1 else toys.handle
		if not toys.grab(from):
			_fail("抓取失效 %s"%kind)
			return
		toys.drag(from+Vector2(11,13),.023)
		toys.drag(from+Vector2(30,12),.024)
		toys.release()
		for idx in ART_ORDER:
			_choose(10+idx)
			if style_id!=idx or toys.mode!=kind or toys.hits!=hit_counts.back():
				_fail("换装中断互动")
				return
	if not _test_behavior() or not _test_habits() or not _test_key_contact(): return
	if not _test_mouse_paws():
		_fail("移鼠幅度、接触或松爪异常")
		return
	if not _test_rhythm():
		_fail("饮食节奏、声音接触或自发动作时长异常")
		return
	print("YUHUAN_PREVIEW_OK combinations=",count," input_actions=",COMMANDS.size()," toy_contacts=",hit_counts)
	get_tree().quit(0)

func _test_behavior() -> bool:
	if not has_native or _pulse()<0:
		_fail("系统活动接口不可用")
		return false
	var sim:=Companion.new()
	sim.rng.seed=95
	var dt:=1.0/60
	var dtick:=20
	for j in 360:
		sim.observe(Vector2(-180+float(j),40),j,false,dt)
		sim.advance(dt,true)
		if j==42 and sim.look.x>-.6:
			_fail("左侧没有跟随")
			return false
	if sim.tap_count!=0 or sim.look.x<.65:
		_fail("鼠标滑动误触发打字或没有向右看")
		return false
	var chosen:=0
	var mice:=0
	var total_keys:=0
	for burst in 80:
		sim.clear_sensing()
		sim.gestures=false
		for j in 3:sim.follow(1,0,Vector2.ZERO)
		var yes:=sim.mode==1
		if yes:chosen+=1
		var before:=sim.tap_count
		for j in 74:
			sim.follow(2 if j%3==0 else 0,0,Vector2(3,5))
			sim.advance(dt,true)
		if sim.tap_count-before!=(50 if yes else 0) or (yes and sim.typing<.95):
			_fail("按下次数不匹配或拒绝后重复抽签")
			return false
		total_keys+=sim.tap_count-before
		sim.clear_sensing()
		for j in 6:sim.follow(0,0,Vector2(-31,0))
		if sim.mode==2:
			mice+=1
			var clicks:=sim.click_count
			for j in 10:
				sim.follow(0,1,Vector2(0,5))
				sim.advance(dt,false)
			if sim.mouse_pad.y<=0 or sim.click_count-clicks!=10:
				_fail("小鼠标点击或移动不同步")
				return false
		for j in 119:sim.advance(dt,true)
		if sim.typing+sim.mouse_use>.01:
			_fail("停止输入后道具未收起")
			return false
	if chosen>=80 or chosen==0 or mice>=80 or mice==0 or chosen*50!=total_keys:
		_fail("键鼠行为抽样不正确")
		return false
	print("YUHUAN_RHYTHM_OK key_bursts=",chosen,"/80 mouse_bursts=",mice,"/80 matched=",total_keys)
	sim.clear_sensing()
	sim.gestures=true
	for j in 14:
		sim.observe(Vector2(-32+j*4.7,-4),dtick,true,dt)
		sim.advance(dt,true)
	if sim.pets!=0:
		_fail("一次快速路过被误判为摸猫")
		return false
	for j in 155:
		sim.observe(Vector2(22*sin(j*.105),-5),dtick,true,dt)
		sim.advance(dt,true)
	if sim.pets<2:
		_fail("慢慢摸头没有反馈")
		return false
	for j in 117:
		sim.observe(Vector2(91*sin(j*.28),17),dtick,false,dt)
		sim.advance(dt,true)
	if sim.boops<1:
		_fail("快速晃动未引起注意")
		return false
	var saw_butterfly:=false
	for j in 4200:
		sim.advance(dt,true)
		if sim.flit<2: saw_butterfly=true
	if sim.sleep<.96 or not saw_butterfly:
		_fail("自由活动或打盹失败")
		return false
	sim.observe(Vector2(-277,-85),23,false,dt)
	for j in 34: sim.advance(dt,true)
	if sim.sleep>.07:
		_fail("输入没有唤醒")
		return false
	sim.clear_sensing()
	for j in 4000: sim.advance(dt,false)
	if sim.sleep>.001 or sim.have_mouse or sim.stamp!=-1:
		_fail("关闭开关后状态异常")
		return false
	print("YUHUAN_INPUT_OK movement_only_beats=0 rhythmic_taps=",sim.tap_count," strokes=",sim.pets," bursts=",sim.boops," sleep_wake=ok")
	return true

func _test_habits() -> bool:
	var sim:=Habits.new()
	var fake:=Companion.new()
	var history:=[]
	var picked:=[]
	fake.gestures=false
	sim.dice.seed=199
	sim.night=false
	for j in 200:
		fake.observe(Vector2(48*sin(j*.33),-6),j,true,.02)
		fake.advance(.02,true)
	if fake.pets!=0 or fake.boops!=0:
		_fail("旁观模式仍触发抚摸或扑爪")
		return false
	for j in 120:
		var kind:int=sim.choose()
		if sim.recent[0]==kind or kind<1 or kind>7:
			_fail("玩具选择不正确")
			return false
		if kind not in picked:picked.append(kind)
		sim.new_game(kind,true)
		sim.countdown=.001
		if sim.decide(.05,fake,kind,true,false,true,false)!=0 or sim.decide(.05,fake,kind,false,true,true,false)!=0:
			_fail("拖动或互动时抢收玩具")
			return false
		if sim.decide(.05,fake,kind,false,false,true,false)!=-1:
			_fail("旁观结束未收起玩具")
			return false
		sim.new_game(0,false)
	sim.next_game=.01
	fake=Companion.new()
	if sim.decide(.07,fake,0,false,false,true,false)<=Habits.PLAY:
		_fail("未自动找玩具")
		return false
	sim.self_play=false
	for j in 6600:
		sim.next_game=0.
		var act:=sim.decide(.1,fake,0,false,false,false,false)
		if act>=Habits.PLAY:
			_fail("关掉自玩仍拿玩具")
			return false
		if act>0 and act not in history:history.append(act)
	sim.touch(4)
	if sim.preference[4]!=1 or picked.size()!=7 or history.size()!=Habits.TAIL:
		_fail("喜爱度或轮换异常")
		return false
	print("YUHUAN_LIFE_OK sampled=",history," toys=",picked.size()," nonrepeat=120")
	return true

func _window_test() -> void:
	if not has_native or not tray or _pulse()<0:
		_fail("未能接入通知区域")
		return
	var win:=get_window()
	await get_tree().process_frame
	if not win.transparent or not win.borderless or not get_viewport().transparent_bg:
		_fail("透明窗口设置丢失")
		return
	var states:=_native(7)
	var items:=_native(10)
	if _native(4)!=126:
		_fail("托盘右键分发失败")
		return
	print("YUHUAN_TRAY status=",states," menu=",items," interactive_key=",bool(states&2)," visibility_key=",bool(states&4))
	if items!=1 or (states&25)!=25 or (states&32)!=0 or joined or win.mouse_passthrough:
		_fail("托盘或启动时拖动状态不正确")
		return
	if _native(8)!=1:
		_fail("临时目录的快捷方式往返失败")
		return
	if states&2:
		if _native(4)!=60:
			_fail("切换快捷键分发失败")
			return
	_choose(60)
	if not joined or _native(7)&32 or win.mouse_passthrough:
		_fail("互动未打开")
		return
	var down_event:=InputEventMouseButton.new()
	down_event.button_index=MOUSE_BUTTON_LEFT
	down_event.pressed=true
	down_event.position=position+(draw_origin+sz*.5)*height_factor
	_unhandled_input(down_event)
	var old:=win.position
	press_pos=DisplayServer.mouse_get_position()+Vector2i(16,11)
	_unhandled_input(InputEventMouseMotion.new())
	down_event.pressed=false
	_unhandled_input(down_event)
	if (win.position-old).length()<5 or saved_place!=win.position+anchor_px or b.waves>0:
		_fail("拖动和单击未分离")
		return
	_idle_guard(91)
	if joined or win.mouse_passthrough:
		_fail("闲置没有自动退出互动")
		return
	_native(11)
	_choose(_native(4))
	await get_tree().process_frame
	await get_tree().process_frame
	if not hidden_pet or _native(7)&16 or joined:
		_fail("隐藏后仍显示或仍可交互")
		return
	_native(11)
	_choose(_native(4))
	if hidden_pet or not (_native(7)&16) or not (_native(7)&8):
		_fail("显示后没有恢复工具窗口")
		return
	_screen_change(true)
	if not screen_hidden or not hidden_pet:
		_fail("全屏时未避让")
		return
	_screen_change(false)
	_visibility(true)
	_screen_change(true)
	_screen_change(false)
	if not hidden_pet or screen_hidden:
		_fail("手动隐藏被全屏退出覆盖")
		return
	_visibility(false)
	print("YUHUAN_RAW flags=",raw_flags," visible=",listening," status=",_native(15))
	if raw_flags!=3 or _native(16)!=1 or _native(14)!=524 or _native(14)!=0:
		_fail("按下计数或排空失败")
		return
	_choose(35)
	if raw_flags!=0 or _native(16)!=1 or _native(14)!=0:
		_fail("关闭感应后仍在计数")
		return
	_choose(35)
	if raw_flags!=3:
		_fail("重新打开感应后计数异常")
		return
	print("YUHUAN_RAW_OK down=12 up=0 clicks=2 disabled=0 resumed=true")
	print("YUHUAN_DESKTOP_OK startup_link=sandbox_only drag=ok hide_show=ok timeout=ok")
	_choose(62)
	b=Companion.new()
	b.gestures=false
	life.next_game=.02
	trial=true
	var anchor0:=win.position+anchor_px
	for j in 18:_process(.03)
	if not life.playing_alone or toys.mode==0 or joined or win.mouse_passthrough:
		_fail("自己玩时意外进入互动或未开始")
		return
	var held_mode:=toys.mode
	var held_prop:=toys.prop
	var touch:=InputEventMouseButton.new()
	touch.button_index=MOUSE_BUTTON_LEFT
	touch.pressed=true
	touch.position=position+(toys.handle if toys.mode==1 else toys.prop)*height_factor
	_unhandled_input(touch)
	if toys.held:
		_fail("未启用手势时误抓玩具")
		return
	_choose(60)
	if held_prop!=toys.prop or held_mode!=toys.mode:
		_fail("加入时重置了道具")
		return
	_unhandled_input(touch)
	if not toys.held:
		_fail("加入后不能抓玩具")
		return
	touch.pressed=false
	_unhandled_input(touch)
	life.countdown=.01
	for j in 20:_process(.03)
	if toys.mode!=held_mode or not joined:
		_fail("玩家加入后道具被提前收回")
		return
	_choose(60)
	for j in 190:_process(.03)
	if toys.mode!=0 or win.mouse_passthrough or (win.position+anchor_px-anchor0).length()>1.1:
		_fail("退出后没有收回玩具并复位")
		return
	life.self_play=false
	b.idle=75
	b.sleep=1
	for j in 14:_process(.034)
	if not life.napping or pose_id!=6:
		_fail("没有蜷起来休息")
		return
	_choose(60)
	for j in 15:_process(.034)
	if life.napping or pose_id!=0:
		_fail("唤醒没有回到日常")
		return
	_choose(60)
	trial=false
	print("YUHUAN_HANDOFF_OK passive_join_resume=true nap=true favorite=",life.preference[held_mode])
	trial=true
	dinner.next_time=.01
	_advance(.014)
	for k in 12:_process(.032)
	if dinner.kind!=1 or pose_id!=3 or raw_flags!=0:
		_fail("自动添水没有生效")
		return
	for k in ceili((dinner.duration+.48)/.032):_process(.032)
	if dinner.kind!=0 or pose_id!=0 or raw_flags!=3:
		_fail("喝水没有自动结束")
		return
	_choose(105)
	dinner.next_time=0.
	for k in 20:_process(.03)
	if dinner.kind!=0:
		_fail("关闭自动饮食后仍然拿碗")
		return
	_choose(104)
	for k in 28:_process(.03)
	if dinner.kind!=2 or b.nod<.28:
		_fail("开饭动作未播放")
		return
	_choose(50)
	for k in 18:_process(.03)
	_choose(105)
	trial=false
	print("YUHUAN_DINNER_OK auto=true off=true manual=true return=true")
	if not await _test_window_room():
		_fail("大窗口切换或输入失败")
		return
	sfx.enabled=true
	sfx.level(2)
	for id in Sound.SOUNDS.split(" "):
		var count:=sfx.played
		sfx.play(id)
		if sfx.played!=count+1 or sfx.bank[id]==null or sfx.bank[id].get_length()<=0:
			_fail("音效未载入 "+id)
			return
		sfx.quiet()
	sfx.level(0)
	sfx.play("bell")
	if sfx.played!=Sound.SOUNDS.split(" ").size():
		_fail("静音状态失效")
		return
	print("YUHUAN_AUDIO_OK voices=",sfx.played," mute=ok")
	if sfx.react("pet") or sfx.voices[0].playing:
		_fail("静音时仍然叫")
		return
	sfx.level(2)
	if not sfx.react("greet") or sfx.heard!="coo" or sfx.react("pet") or sfx.voices[0].bus!=&"YuhuanCat":
		_fail("重复猫叫或声道不正确")
		return
	for i in 5:await get_tree().process_frame
	if sfx.attenuation>=0.:
		_fail("猫声未触发音效压低")
		return
	var maximum:=.0
	var begin:=Time.get_ticks_msec()
	while sfx.voices[0].playing and Time.get_ticks_msec()-begin<1550:
		var v:=sfx.expression()
		maximum=maxf(maximum,v.x)
		if v.x>.72 and not (sfx.cursor>.16 and sfx.cursor<.84):
			_fail("实际混音时钟与短应声不一致")
			return
		await get_tree().create_timer(.016).timeout
	if maximum<.75:
		_fail("实时播放没有驱动下颌")
		return
	print("YUHUAN_LIVE_OK coo_peak=",maximum)
	sfx.quiet()
	sfx.movie=true
	sfx.movie_at=0.
	sfx.last.clear()
	for category in Sound.RESPONSES:
		var previous:=""
		for i in 4:
			sfx.movie_at+=4.
			if not sfx.react(category) or sfx.react(category):
				_fail("猫声间隔不正确")
				return
			if sfx.heard==previous and Sound.RESPONSES[category].size()>1:
				_fail("连续播放相同猫叫")
				return
			previous=sfx.heard
			if sfx.cues.back()[3]>1.006 or sfx.heard not in Sound.CAT:
				_fail("猫声音高或选取异常")
				return
	sfx.movie_at+=4.
	if sfx.react("toy",1.,true):
		_fail("随机叫声过密")
		return
	print("YUHUAN_VOCAL_OK events=",sfx.cues.size()," groups=",Sound.RESPONSES.size()," ducking=ok cooldown=ok")
	if not await _test_expressions():
		_fail("猫叫选取、表情时序或渲染异常")
		return
	sfx.movie=false
	sfx.quiet()
	sfx.enabled=false
	if not await _test_gestures():
		_fail("长按、拖动、点选或面板显示异常")
		return
	var shots:=0
	var contacts:=0
	var max_error:=0.
	for number in 5:
		_choose(10+ART_ORDER[number])
		for kind in 19:
			b=Companion.new()
			b.rng.seed=195
			_switch_mode(kind if kind<=7 else 0)
			_present()
			if kind>0 and kind<=7:
				for j in 950:
					_advance(1./120)
					if toys.hits>0:break
				if toys.hits==0:
					_fail("五套造型中未命中玩具 %d/%d"%[number,kind])
					return
				contacts+=1
			elif kind in [8,9,10,11,12,13]:
				life.begin(kind-7)
				life.elapsed=1.32
				_advance(.05)
			elif kind==14:
				pose_id=6
				_present()
			elif kind in [16,17]:
				_feed(kind-15)
				_present()
				for j in 81:_advance(1./60)
			elif kind in [15,18]:
				b.mode=1 if kind==15 else 2
				for j in 98:
					if kind==15:_copy(int(j%7==0),0,Vector2.ZERO)
					else:_copy(0,int(j%17==0),Vector2(2,cos(j*.1)))
					b.observe(Vector2(181,28),int(j/9),false,1./60)
					_advance(1./60)
			queue_redraw()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var snap:=get_viewport().get_texture().get_image()
			if snap==null or snap.get_used_rect().size.x<50 or snap.get_pixel(0,0).a>.05:
				_fail("画面为空或背景不透明")
				return
			if kind>0 and kind<=7:max_error=maxf(max_error,rig.paw_error)
			snap.save_png(OS.get_executable_path().get_base_dir().path_join("frame-%d-%d.png"%[number+1,kind]))
			shots+=1
	if max_error>1.6:
		_fail("落点超出了爪垫范围")
		return
	_choose(50)
	_choose(60)
	_choose(75)
	if scale_id!=5 or (_native(7)&8)==0:
		_fail("更改尺寸失败或任务栏样式失效")
		return
	_choose(60)
	_choose(72)
	if not await _check_tilt():
		_fail("歪头时耳朵超出可见区域")
		return
	print("YUHUAN_NATIVE_OK captures=",shots," toy_contacts=",contacts," error=",max_error," final_style=",_native(7))
	get_tree().quit(0)


# 对照透明视口与 Windows 使用的凸多边形。每行最外侧的两个不透明像素都应在其中。
func _check_tilt() -> bool:
	for look in ART_ORDER:
		_choose(10+look)
		_switch_mode(0)
		_present()
		for phase in 3:
			b=Companion.new()
			b.rest_rng.seed=151
			b.mouse=Vector2(160 if phase==0 else -160,0)
			b.since_mouse=0.
			for j in 90:b.advance(1./120.,false)
			life.cancel()
			if phase>0:
				life.begin(Habits.STRETCH if phase==1 else Habits.LIGHT)
				life.elapsed=1.63 if phase==1 else 1.
				life.animate(b)
			queue_redraw()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var pic:=get_viewport().get_texture().get_image()
			var hull:=get_window().mouse_passthrough_polygon
			if pic==null or hull.size()<3 or edge_trace.is_empty():return false
			var lines:=0
			for y in floori(pic.get_height()*.54):
				var x:=0
				while x<pic.get_width() and pic.get_pixel(x,y).a<.2:x+=1
				if x>=pic.get_width():continue
				var end:=pic.get_width()-1
				while end>x and pic.get_pixel(end,y).a<.2:end-=1
				if x<1 or end>=pic.get_width()-1 or y<1:return false
				if not Geometry2D.is_point_in_polygon(Vector2(x,y),hull) or not Geometry2D.is_point_in_polygon(Vector2(end+1,y),hull):return false
				lines+=1
			if lines<20:return false
	print("YUHUAN_TILT_OK looks=5 angles=15")
	return true

func _make_film() -> void:
	# 演示只使用可重复的合成输入，写出本程序自身的视口，不读取用户桌面。
	var folder:=OS.get_executable_path().get_base_dir().path_join("motion")
	if not DirAccess.dir_exists_absolute(folder):get_tree().quit(1);return
	var off:=SubViewport.new()
	off.size=get_window().size
	off.transparent_bg=true
	off.world_2d=get_viewport().world_2d
	off.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(off)
	get_window().mode=Window.MODE_MINIMIZED
	sfx.movie=true
	sfx.enabled=true
	sfx.random.seed=47
	var dt:=1./120
	await get_tree().process_frame
	for frame in 492:
		sfx.movie_at=frame/24.
		if frame in [0,72,144,216,288,396]:
			style_id=3
			b=Companion.new()
			b.rng.seed=71
			b.gestures=false
			life=Habits.new()
			life.dice.seed=119
			joined=false
			_switch_mode(0)
			film_cursor=Vector2(-15,-15)
			if frame==72:life.begin(1)
			if frame==144:_feed(1)
			if frame==216:_feed(2)
			if frame==288:b.mode=1
			if frame==396:b.mode=2
			_present()
		for j in 5:
			var tick:=frame*5+j
			sfx.movie_at=tick*dt
			if tick in [56,212]:
				b.greet(0 if tick==56 else 1)
				sfx.react("greet")
			if frame>=72 and frame<144:life.elapsed+=dt
			if frame>=288 and frame<396:
				var n:=tick-1440
				var down:=n in [1,34,62,97,119,143,191,205,216,227,244,258,271,285,315,351,388,427,455]
				_copy(int(down),0,Vector2.ZERO)
			if frame>=396:
				var n:=tick-1980
				var old:=film_cursor
				film_cursor=Vector2(312+60*sin(n*.039),139+59*cos(n*.036))
				_copy(0,int(n in [97,132,234,378,409]),(film_cursor-old)*2.42 if n>0 else Vector2.ZERO)
			_advance(dt)
		await get_tree().process_frame
		RenderingServer.force_draw(false)
		var snap:=off.get_texture().get_image()
		if snap.get_used_rect().size.y<110 or snap.save_png(folder.path_join("%04d.png"%frame))!=OK:
			_fail("桌面回放空帧或写入失败")
			return
		if frame==395:print("YUHUAN_DEMO_KEYS ",b.tap_count)
	print("YUHUAN_DEMO_CLICKS ",b.click_count)
	off.render_target_update_mode=SubViewport.UPDATE_DISABLED
	var stage:=SubViewport.new()
	stage.size=Vector2i(1280,720)
	stage.transparent_bg=false
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(stage)
	var room:=preload("res://scripts/loft.gd").new()
	room.scale=Vector2(1280./1672.,720./941.)
	sfx.movie_at=20.5
	room.setup(0,sfx,true)
	stage.add_child(room)
	for frame in 468:
		sfx.movie_at=20.5+frame/24.
		if frame in [156,312]:room.change(frame/156)
		for j in 5:
			sfx.movie_at=20.5+(frame*5+j)*dt
			preload("res://scripts/room_checks.gd").demo(room.a,(frame%156)*5+j)
			room.advance(dt)
		room.queue_redraw()
		await get_tree().process_frame
		RenderingServer.force_draw(false)
		var shot:=stage.get_texture().get_image()
		if shot.save_jpg(folder.path_join("loft-%04d.jpg"%frame),.975)!=OK:
			_fail("猫屋回放写入失败")
			return
		if frame%156==155:
			print("YUHUAN_DEMO_LOFT ",room.a.mode," ",room.a.won," ",room.a.elapsed)
			if not room.a.won:_fail("追逐回放没有成功抓获");return
	var track:=FileAccess.open(folder.path_join("track.json"),FileAccess.WRITE)
	track.store_string(JSON.stringify(sfx.cues))
	track.close()
	print("YUHUAN_FILM_OK frames=960")
	get_tree().quit(0)

func _fail(reason: String) -> void:
	push_error(reason)
	get_tree().quit(4)

func _volume(level:int) -> void:
	sfx.level(level)
	sfx.play("select")
	dirty=true
	_sync(true)
	_save()

func _save_view(id:int) -> void:
	room_view=id
	dirty=true
	_save()

func _open_loft(id:int) -> void:
	if loft!=null:
		if loft.mode==Window.MODE_MINIMIZED:loft.mode=Window.MODE_WINDOWED
		playroom.change(id)
		loft.grab_focus()
		return
	was_hidden=hidden_pet
	was_joined=joined
	pending=-1
	mix_out=0.
	modulate.a=1.
	var usable:=DisplayServer.screen_get_usable_rect(get_window().current_screen)
	if tray:_visibility(true)
	else:get_window().mouse_passthrough=true;visible=false
	OS.low_processor_usage_mode=false
	_cadence()
	loft=Window.new()
	loft.visible=false
	loft.force_native=true
	loft.title="玉环 · 玉环猫屋"
	loft.unresizable=false
	loft.borderless=false
	loft.transient=false
	loft.unfocusable=false
	loft.transparent_bg=false
	loft.transparent=false
	loft.always_on_top=false
	loft.content_scale_size=Vector2i(1672,941)
	loft.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	loft.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	var w:=mini(1672,roundi(minf(usable.size.x*.88,usable.size.y*1.48)))
	loft.size=Vector2i(w,roundi(w*941./1672))
	loft.min_size=Vector2i(760,428)
	loft.initial_position=Window.WINDOW_INITIAL_POSITION_ABSOLUTE
	loft.position=usable.position+(usable.size-loft.size)/2
	add_child(loft)
	playroom=preload("res://scripts/loft.gd").new()
	playroom.setup(id,sfx,false,room_view,style_id)
	playroom.look_changed.connect(_set_look)
	playroom.view_changed.connect(_save_view)
	loft.add_child(playroom)
	playroom.leave.connect(_leave_loft,CONNECT_DEFERRED)
	playroom.volume_changed.connect(_volume)
	loft.close_requested.connect(_leave_loft,CONNECT_DEFERRED)
	loft.focus_exited.connect(playroom.blur)
	# 子窗口单独接收本地输入。
	loft.show()
	if tray:_native(17,DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,loft.get_window_id()))
	_sync(true)
	loft.grab_focus()

func _leave_loft() -> void:
	if loft==null:return
	_close_quick()
	loft.hide()
	loft.queue_free()
	playroom=null
	loft=null
	sfx.quiet()
	OS.low_processor_usage_mode=not (smoke or film)
	if not tray:
		visible=true
		_present()
		get_window().mouse_passthrough=false
	elif not was_hidden:
		_visibility(false)
		_set_join(was_joined)
	_sync(true)
	_save()

func _test_window_room() -> bool:
	for i in 3:
		_choose(100+i)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if loft==null or not loft.visible or not hidden_pet or listening!=0 or loft.get_window_id()==get_window().get_window_id():return false
		var room_id:=loft.get_window_id()
		if _native(17,DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,room_id))!=1:return false
		if i==0:
			var key:=InputEventKey.new()
			key.pressed=true
			for code in [KEY_3,KEY_P,KEY_P,KEY_M,KEY_M,KEY_R]:
				key.keycode=code
				loft.push_input(key,true)
				if code==KEY_3 and playroom.a.mode!=2:return false
			if playroom.a.paused or sfx.volume!=1:return false
			var click:=InputEventMouseButton.new()
			click.button_index=MOUSE_BUTTON_LEFT
			click.pressed=true
			click.position=Vector2(623,44)
			loft.push_input(click,true)
			if playroom.a.mode!=0 or playroom.a.started:return false
			click.position=Vector2(1402,252)
			loft.push_input(click,true)
		else:
			var kick:=InputEventKey.new()
			kick.keycode=KEY_SPACE
			kick.pressed=true
			loft.push_input(kick,true)
		await get_tree().process_frame
		if not playroom.a.started:
			print("NO_WINDOW_INPUT ",i)
			return false
		for j in 130:playroom.advance(1./120.)
		playroom.queue_redraw()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var shot:=loft.get_texture().get_image()
		if shot==null or shot.get_width()<735:return false
		shot.save_png(OS.get_executable_path().get_base_dir().path_join("room-%d.png"%i))
		if i==0 and not await _test_gallery():return false
		if i==2:
			playroom.blur()
			if not playroom.a.paused:return false
			playroom.pause()
			for k in 1600:
				if playroom.a.won and playroom.a.celebrate>1.:break
				playroom.advance(1./120.)
			if not playroom.a.won:return false
			playroom.queue_redraw()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			loft.get_texture().get_image().save_png(OS.get_executable_path().get_base_dir().path_join("winner.png"))
		print("YUHUAN_WINDOW id=",room_id," game=",i," size=",shot.get_size())
	if not await _play_six():return false
	_choose(126)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if not card is Shelf or not card.cfg.room:return false
	quick.get_texture().get_image().save_png(OS.get_executable_path().get_base_dir().path_join("menu-room.png"))
	if not await _panel_press(Shelf.LOOK) or not await _panel_press(12) or playroom.coat.style!=2:return false
	if not await _panel_press(61) or loft==null or quick!=null:return false
	if not await _test_outfits():return false
	_leave_loft()
	await get_tree().process_frame
	if hidden_pet or joined or loft!=null:return false
	return true


func _test_gestures() -> bool:
	trial=false
	_set_join(false)
	_choose(72)
	_choose(13)
	var win:=get_window()
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	for k in [50,22,103,104,51,52,53,54,55,56,57]:
		_choose(k)
		var start:=win.position
		e.position=position+(draw_origin+sz*.57)*height_factor
		e.pressed=true
		_unhandled_input(e)
		if not pointer_down or joined or win.mouse_passthrough:return false
		_move_pet(press_pos+Vector2i(-12,-12))
		_held_for(.77)
		if not moving or quick!=null or win.position==start:return false
		e.pressed=false
		_unhandled_input(e)
		if pointer_down or moving:return false
	_choose(50)
	_choose(62)
	e.position=position+(draw_origin+sz*.5)*height_factor
	e.pressed=true
	_unhandled_input(e)
	_held_for(.42)
	if quick!=null:return false
	_held_for(.536)
	if quick==null or pointer_down or not quick.visible:return false
	if tray and _native(17,DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE,quick.get_window_id()))!=1:return false
	if not DisplayServer.screen_get_usable_rect(win.current_screen).encloses(Rect2i(quick.position,quick.size)):return false
	var count:=interactions
	e.pressed=false
	e.position=card._rect(0).get_center()
	card._input(e)
	card.age=1.
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if quick==null or interactions!=count or not quick.visible:return false
	for i in 11:
		if card._hit(card._rect(i).get_center())!=i:return false
	var snap:=quick.get_texture().get_image()
	if snap==null or snap.get_used_rect().size.x<240:return false
	snap.save_png(OS.get_executable_path().get_base_dir().path_join("quick.png"))
	e.pressed=true
	card._input(e)
	e.pressed=false
	card._input(e)
	await get_tree().process_frame
	await get_tree().process_frame
	if quick!=null or b.love<.96 or interactions!=count+1:return false
	_choose(120)
	_quick_pick(52)
	if not joined or toys.mode!=2:return false
	_choose(120)
	var esc:=InputEventKey.new()
	esc.pressed=true
	esc.keycode=KEY_ESCAPE
	card._input(esc)
	await get_tree().process_frame
	await get_tree().process_frame
	if quick!=null or toys.mode!=2:return false
	_choose(50)
	_set_join(false)
	print("YUHUAN_QUICK_OK drag_states=11 hold=ok release=ignored buttons=11 pet=ok toy=ok escape=ok")
	if not await _test_tuning():return false
	if not await _test_walk_and_rest():return false
	return true

func _test_expressions() -> bool:
	trial=false
	sfx.quiet()
	sfx.last.clear()
	sfx.random.seed=705
	var normal:=0
	for kind in ["greet","pet","wake","snack"]:
		for i in 150:
			sfx.movie_at+=4.
			if not sfx.react(kind):return false
			if sfx.heard in Sound.FELICIA:normal+=1
	if normal<390:return false
	for key in Sound.CAT:
		sfx.movie_at+=5.
		sfx.play(key)
		var at:float=sfx.movie_at
		var peak:=Vector4.ZERO
		for t in 355:
			sfx.movie_at=at+t*.01
			var score:=sfx.expression()
			if key=="purr_reply" and t<162 and score.x>.01:return false
			if key=="purr" and score.x>0:return false
			peak=peak.max(score.abs())
		if (key!="purr" and peak.x<.7) or peak.y<.07 or peak.z<.1 or peak.w<.1 or sfx.expression()!=Vector4.ZERO:return false
	_choose(76)
	for number in 5:
		_choose(10+ART_ORDER[number])
		b=Companion.new()
		b.rng.seed=515
		_switch_mode(0)
		_present()
		sfx.movie_at+=5.
		sfx.play("coo")
		var at:float=sfx.movie_at
		for j in 5:
			sfx.movie_at=at+[.03,.246,.39,.594,.925][j]
			_advance(.015)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(OS.get_executable_path().get_base_dir().path_join("voice-%d-%d.png"%[number,j]))
	_choose(13)
	_choose(72)
	print("YUHUAN_FACE_OK primary=",normal,"/600 12 clips curves and 25 frames")
	return true

func _test_tuning() -> bool:
	_choose(14)
	_choose(120)
	if card._hit(card._rect(13).get_center())!=13:return false
	card._fire(13)
	for k in 4:await get_tree().process_frame
	if quick==null or not card is Tuning or listening!=0 or raw_flags!=0:return false
	if b.traits!=Companion.DEFAULTS or card.value!=b.traits or card.model.mode!=0 or card.mouse_span!=1:return false
	for id in Tuning.COUNT:
		if card._hit(card._rect(id).get_center())!=id:return false
	var original:=b.traits
	var root:=OS.get_executable_path().get_base_dir()
	for which in 15:
		card._fire(which)
		var group:=floori(which/3.)
		var setting:int=card.value[group] if group<4 else card.mouse_span
		if setting!=which%3 or card.model.mode!=[0,0,1,1,2][group]:return false
		if original!=b.traits or b.board.mouse_range!=1:return false
		await get_tree().process_frame
	for j in 3:
		card.model.set_process(true)
		card._fire(20)
		if card.mouse_span!=1 or card.value!=original:return false
		card._fire(15+j)
		for k in 5:await get_tree().process_frame
		if j==1:
			card.model.timer=2.
			card.model.b.notes[1]=.034
			card.model.b.board.hit(1,5,1)
			card.model.b.advance(.001,false)
			card.model.set_process(false)
			card.model.queue_redraw()
			await get_tree().process_frame
		if j==2:
			var initial:int=card.model.b.click_count
			var move:=InputEventMouseMotion.new()
			move.position=card.VIEW.position+card.VIEW.size*Vector2(.78,.3)
			card._input(move)
			var click:=InputEventMouseButton.new()
			click.position=move.position
			click.pressed=true
			click.button_index=MOUSE_BUTTON_LEFT
			card._input(click)
			click.pressed=false
			card._input(click)
			card.model.set_process(false)
			card.model._process(.034)
			if card.model.b.click_count!=initial+1 or card.model.b.mouse_target.x<6. or card.model.b.board.pressure.y<.95:return false
			if b.board.using_mouse:return false
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var snap:=quick.get_texture().get_image()
		if snap==null or snap.get_used_rect().size.y<220:return false
		snap.save_png(root.path_join("tune-%d.png"%j))
	for index in 3:
		card._fire(index)
		card.model.set_process(false)
		card.model.b.time=.83
		card.model.b.blink_phase=1.
		card.model.b.advance(.013,false)
		card.model.queue_redraw()
		for j in 2:await get_tree().process_frame
		await RenderingServer.frame_post_draw
		quick.get_texture().get_image().save_png(root.path_join("mouth-%d.png"%index))
	card._fire(12)
	card._fire(8)
	if card.model.mode!=2 or card.mouse_span!=0:return false
	card._fire(18)
	for k in 2:await get_tree().process_frame
	if quick!=null or b.traits!=original or b.board.mouse_range!=1:return false
	if sense and (listening!=1 or raw_flags!=3):return false
	_preview_mouse()
	if not card is Tuning or card.model.mode!=2:return false
	card._fire(1)
	card._fire(5)
	card._fire(6)
	card._fire(11)
	card._fire(14)
	card._fire(19)
	for k in 2:await get_tree().process_frame
	if quick!=null or b.traits!=Vector4i(1,2,0,2) or b.board.mouse_range!=2:return false
	var cfg:=ConfigFile.new()
	_write_traits(cfg)
	b.tune(original)
	var copy:=ConfigFile.new()
	if copy.parse(cfg.encode_to_text())!=OK:return false
	_read_traits(copy)
	if b.traits!=Vector4i(1,2,0,2) or b.board.mouse_range!=2:return false
	b.tune(original)
	_choose(13)
	print("YUHUAN_TUNE_OK quick=ok controls=22 modes=3 mouse_input=ok defaults=ok cancel=ok save=ok reload=ok")
	return true

func _test_key_contact() -> bool:
	var sim:=Companion.new()
	var checked:=0
	var mid:=Vector2(51.,160.)
	var k=sim.board
	for art_id in 5:
		k.shift=-4.1 if art_id==2 else 0.
		for width in 3:
			for height in 3:
				sim.tune(Vector4i(0,1,width,height))
				for side in 2:
					for key in [1,2]:
						for row in 2:
							k.reset()
							k.hit(side,key+side*3,row)
							var ages:=[10.,10.]
							ages[side]=.034
							k.advance(ages,1.)
							var toe:Vector2=k.toe(side,art_id,mid)
							var at:Vector2=mid+Vector2(0,k.shift-7.)+k.ZERO+k.key_center(side)+Vector2(0,k.EDGE+k.DEPTH)
							if toe.distance_to(at)>.05 or k.pressure[1-side]>.001:
								_fail("前爪与键帽位置不符")
								return false
							ages[side]=.24
							k.advance(ages,1.)
							var rest:Vector2=k.toe(side,art_id,mid)
							if rest.y>=toe.y or k.pressure.length_squared()>.0001 or absf(toe.x-rest.x)>13.:
								_fail("收爪幅度异常")
								return false
							checked+=1
	print("YUHUAN_PAWS_OK contacts=",checked," styles=5 shapes=3 strokes=3")
	return true


func _test_mouse_paws() -> bool:
	var sim:=Companion.new()
	var k=sim.board
	var mid:=Vector2(59.,160.)
	var checks:=0
	for look in 5:
		k.shift=-4.1 if look==2 else 0.
		for width in 3:
			for p in [Vector2(-10,-7),Vector2(-10,5),Vector2(12,-7),Vector2(12,5),Vector2.ZERO]:
				var last:=0.
				for span in 3:
					sim.tune(Vector4i(0,1,width,1),span)
					k.track(1.,p,1.)
					var before:Vector2=k.toe(1,look,mid)
					var pad:Vector2=k.device(mid)
					if not p.is_zero_approx() and k.glide.length()<=last:return false
					last=k.glide.length()
					if before.x>mid.x+29. or before.y>mid.y-10. or before.x<mid.x+11.:return false
					k.track(1.,p,.033)
					var after:Vector2=k.toe(1,look,mid)
					if absf(after.x-pad.x)>2. or absf(after.y-pad.y)>2.3 or after.y-before.y<2. or k.pressure.x>.001:return false
					k.track(1.,p,.24)
					if k.toe(1,look,mid).distance_to(before)>.01:return false
					checks+=1
	sim.clear_sensing()
	if k.using_mouse or k.blend>.0 or k.mouse_range!=2:return false
	sim.mode=2
	sim.follow(0,0,Vector2(110,25))
	for n in 32:sim.advance(.01,false)
	if k.pressure.y>0. or k.glide.x<6.:return false
	for n in 12:
		sim.follow(0,1,Vector2.ZERO)
		sim.advance(.035,false)
		if k.pressure.y<.95 or sim.click_count!=n+1:return false
		sim.advance(.08,false)
	for n in 75:sim.advance(.025,false)
	if k.using_mouse or k.blend>.0:return false
	print("YUHUAN_MOUSE_OK contacts=",checks," styles=5 widths=3 spans=3 clicks=12")
	return true

func _test_rhythm() -> bool:
	var d:=Dinner.new()
	var sim:=Companion.new()
	var habits:=Habits.new()
	d.rhythm.seed=1712
	habits.motion_rng.seed=1983
	var fx:=Sound.new()
	fx.enabled=true
	fx.movie=true
	fx.bank=sfx.bank
	var valid:=true
	var played:=0
	var durations:=[]
	for food in [1,2]:
		var short:=100.
		var long:=0.
		for test in 36:
			fx.cues.clear()
			d.start(food,sim,fx)
			var dt:float=[1./120.,1./60.,.032,.08][test%4]
			short=minf(short,d.duration)
			long=maxf(long,d.duration)
			var pauses:=0
			var periods:=[]
			for i in d.beats.size():
				var beat:=d.beats[i]
				if i>0 and beat.x-d.beats[i-1].y>.3:pauses+=1
				periods.append(beat.y-beat.x)
			if pauses!=2 or periods.max()-periods.min()<.016:valid=false
			while d.clock<d.duration+.2:
				fx.movie_at=d.clock+dt
				d.advance(dt,sim,fx)
				if not d.taking and (sim.sip!=0. or sim.chew!=0.):valid=false
			if fx.cues.size()!=d.beats.size()+1 or sim.nod!=0.:valid=false
			for j in range(1,fx.cues.size()):
				var beat:=d.beats[j-1]
				var sound:Array=fx.cues[j]
				if sound[1]!=("lap" if food==1 else "crunch") or sound[0]<beat.x or sound[0]>beat.y:valid=false
				played+=1
		if long-short<1. or short<4.6 or long>12.:valid=false
		durations.append(Vector2(short,long))
	fx.free()
	for move_id in range(1,7):
		var timings:=[]
		for i in 12:
			habits.begin(move_id)
			var elapsed:=.0
			while habits.thought==move_id and elapsed<9.:
				habits.decide(.02,sim,0,false,false,false,false)
				elapsed+=.02
			if elapsed>Habits.DURATION[move_id]*1.36 or elapsed<Habits.DURATION[move_id]*.76:return false
			timings.append(elapsed)
		if timings.max()-timings.min()<.27:return false
	if valid:print("YUHUAN_TEMPO_OK meals=72 contacts=",played," durations=",durations," habits=72")
	return valid


func _gallery_key(code:int) -> void:
	var ev:=InputEventKey.new()
	ev.keycode=code
	ev.pressed=true
	loft.push_input(ev,true)

func _gallery_click(where:Vector2) -> void:
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.position=where
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.pressed=down
		loft.push_input(ev,true)

func _test_gallery() -> bool:
	var pos:Vector2=playroom.a.cat
	var player_pos:Vector2=playroom.a.player
	var elapsed:float=playroom.a.elapsed
	_gallery_click(Vector2(262,50))
	if not playroom.views.browsing:return false
	playroom.advance(.05)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	loft.get_texture().get_image().save_png(OS.get_executable_path().get_base_dir().path_join("gallery.png"))
	if playroom.a.elapsed!=elapsed or playroom.a.cat!=pos or playroom.a.player!=player_pos:return false
	_gallery_click(playroom.views.tile(1).get_center())
	if room_view!=1 or playroom.views.browsing:return false
	_gallery_key(KEY_TAB)
	_gallery_key(KEY_4)
	if room_view!=3 or playroom.views.browsing:return false
	_gallery_key(KEY_T)
	_gallery_key(KEY_ESCAPE)
	if room_view!=3 or playroom.views.browsing:return false
	_gallery_key(KEY_PAGEUP)
	if room_view!=2:return false
	_gallery_key(KEY_PAGEDOWN)
	_gallery_key(KEY_T)
	_gallery_key(KEY_RIGHT)
	_gallery_key(KEY_ENTER)
	if room_view!=4:return false
	_gallery_key(KEY_PAGEDOWN)
	if room_view!=5:return false
	_gallery_key(KEY_PAGEDOWN)
	if room_view!=0 or playroom.views.choice!=0 or not playroom.a.started:return false
	if playroom.a.elapsed!=elapsed or playroom.a.player!=player_pos or playroom.a.place!=0:return false
	print("YUHUAN_GALLERY_OK views=6 playtime_frozen=true input=mouse,keyboard")
	return true

func _play_six() -> bool:
	var demo:=preload("res://scripts/tour.gd")
	playroom.set_process(false)
	for j in 6:
		_gallery_key(KEY_F1+j%5)
		_gallery_key(KEY_TAB)
		_gallery_key(KEY_1+j)
		_gallery_key(KEY_1+demo.MODES[j])
		if playroom.a.place!=j or playroom.a.mode!=demo.MODES[j]:return false
		var found:=false
		for k in 2200:
			for ev in demo.events(j,k):loft.push_input(ev,true)
			playroom.advance(1./120.)
			if not found and demo.triggered(playroom.a):
				found=true
				playroom.queue_redraw()
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				loft.get_texture().get_image().save_png(OS.get_executable_path().get_base_dir().path_join("level-%d.png"%j))
			if playroom.a.won:break
		if not found or not playroom.a.won:
			print("WINDOW_LEVEL_FAIL ",j," ",found," ",playroom.a.player," ",playroom.a.path)
			return false
		print("YUHUAN_LEVEL_OK id=",j," play=",demo.MODES[j]," path=",playroom.a.path," ride=",playroom.a.drift)
	_gallery_key(KEY_TAB)
	_gallery_key(KEY_1)
	return true

func _test_walk_and_rest() -> bool:
	var win:=get_window()
	var area:=DisplayServer.screen_get_usable_rect(win.current_screen)
	var root:=OS.get_executable_path().get_base_dir()
	_choose(50)
	_choose(72)
	if not await _test_panel():return false
	_choose(14)
	if patrol.active:return false
	_set_join(false)
	_return_home()
	var home:=win.position+anchor_px
	patrol.rng.seed=131
	_choose(120)
	if card._hit(card._rect(14).get_center())!=14 or card._hit(card._rect(15).get_center())!=15:return false
	_quick_pick(124)
	if not patrol.active or listening==1:return false
	var seen:={}
	for frame in 6000:
		_patrol_tick(.04)
		if not area.encloses(Rect2i(win.position,win.size)):return false
		var id:=patrol.frame()
		if seen.has(id):continue
		seen[id]=1
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var snap:=win.get_texture().get_image()
		var bounds:=snap.get_used_rect()
		if bounds.size.x<70 or not Rect2i(Vector2i(1,1),win.size-Vector2i(2,2)).encloses(bounds):return false
		var shape:=win.mouse_passthrough_polygon
		for y in range(0,win.size.y,3):
			var l:=0
			while l<win.size.x and snap.get_pixel(l,y).a<.08:l+=1
			if l==win.size.x:continue
			var r:=win.size.x-1
			while r>l and snap.get_pixel(r,y).a<.08:r-=1
			if not Geometry2D.is_point_in_polygon(Vector2(l,y),shape) or not Geometry2D.is_point_in_polygon(Vector2(r,y),shape):
				print("HULL_MISS ",id," ",l," ",r," ",y)
				return false
		snap.save_png(root.path_join("patrol-%d.png"%id))
		if seen.size()==17:break
	if seen.size()!=17:return false
	if not await _check_patrol_looks():return false
	_choose(120)
	var halt:=win.position
	if not card.roaming:return false
	card.age=1.
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	quick.get_texture().get_image().save_png(root.path_join("roaming.png"))
	_patrol_tick(.1)
	if win.position!=halt:return false
	_quick_pick(124)
	if patrol.active or (win.position+anchor_px-home).length()>2:return false
	_choose(124)
	_begin_hold(Vector2(141,94))
	_move_pet(press_pos-Vector2i(113,83))
	var dropped:=win.position+anchor_px
	_release_pointer()
	if patrol.active or (win.position+anchor_px-dropped).length()>2:return false
	_choose(124)
	_choose(61)
	if not hidden_pet or patrol.active:return false
	_choose(61)
	if patrol.active:return false
	var probe:=preload("res://scripts/patrol.gd").new()
	probe.rng.seed=668
	var frames:=0
	for bounds in [Rect2i(-1920,0,1920,1040),Rect2i(0,0,1366,723),Rect2i(0,-12,3440,1400),Rect2i(35,10,760,490)]:
		for px in HEIGHTS:
			probe.start(bounds,bounds.get_center(),px/160.)
			for k in 2400:
				probe.tick(.025)
				if not bounds.encloses(Rect2i(probe.corner(),probe.scaled)):return false
				frames+=1
			if probe.jumps<1 or probe.jumps>3:return false
	print("YUHUAN_PATROL_OK poses=",seen.size()," frames=",frames," return=true drag=true hide=true")
	auto_rest=false
	_choose(120)
	_quick_pick(125)
	if not life.napping or not life.hand_nap or pose_id!=6:return false
	for tick in 50:
		_do_life(.03)
		_advance(.03)
	queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	win.get_texture().get_image().save_png(root.path_join("asleep.png"))
	if not life.napping or listening!=0 or not life.hand_nap or not win.title.ends_with("蜷着睡"):return false
	_choose(125)
	if life.napping or pose_id!=0:return false
	auto_rest=true
	var habits:=Habits.new()
	habits.self_play=false
	var fake:=Companion.new()
	for tick in 1800:
		fake.idle=.01
		fake.since_tap=.12
		if habits.decide(.1,fake,0,false,false,true,false)==Habits.NAP:break
	if not habits.light_nap or habits.nap_left<20:return false
	for tick in 700:
		if habits.decide(.1,fake,0,false,false,true,false)==Habits.WAKE:
			habits.rise()
			break
	if habits.napping:return false
	fake.idle=88.
	for tick in 850:
		if habits.decide(.1,fake,0,false,false,true,false)==Habits.NAP:break
	if not habits.napping or habits.light_nap:return false
	print("YUHUAN_REST_OK working=true idle=true manual=true wake=true")
	return true

func _test_outfits() -> bool:
	var root:=OS.get_executable_path().get_base_dir()
	var driver=preload("res://scripts/room_checks.gd")
	var saved:=style_id
	var wins:=0
	var times:={}
	var held:=false
	for i in ART_ORDER.size():
		var look:int=ART_ORDER[i]
		var point:Vector2=playroom.a.cat
		var clock:float=playroom.a.elapsed
		_gallery_key(KEY_TAB)
		_gallery_click(playroom.views.outfit(i).get_center())
		if not playroom.views.browsing or style_id!=look or playroom.coat.style!=look:return false
		_gallery_key(KEY_TAB)
		if point!=playroom.a.cat or clock!=playroom.a.elapsed:return false
		for place in 6:
			playroom._choose_view(place)
			for mode in 3:
				_gallery_key(KEY_1+mode)
				if playroom.a.place!=place or playroom.a.mode!=mode:return false
				for tick in 2500:
					driver.demo(playroom.a,tick)
					playroom.advance(1./120.)
					if tick==115 and mode==1 and place==4:
						clock=playroom.a.elapsed
						point=playroom.a.cat
						_gallery_key(KEY_F1+(i+1)%5)
						if playroom.coat.style!=ART_ORDER[(i+1)%5]:return false
						_gallery_key(KEY_F1+i)
						if playroom.a.elapsed!=clock or playroom.a.cat!=point or playroom.coat.style!=look:return false
						held=true
					if tick==167 and place==i:
						playroom.queue_redraw()
						await get_tree().process_frame
						await RenderingServer.frame_post_draw
						loft.get_texture().get_image().save_png(root.path_join("inplay-%d-%d.png"%[i,mode]))
					if playroom.a.won:break
				if not playroom.a.won or playroom.coat.style!=look:return false
				for k in 320:
					if playroom.pose_id()==12:break
					if playroom.a.air() and playroom.pose_id() not in [6,7,8,16,17,18]:return false
					playroom.advance(1./120.)
				if playroom.pose_id()!=12 or playroom.a.air():return false
				if times.has(place*3+mode) and times[place*3+mode]!=playroom.a.elapsed:return false
				times[place*3+mode]=playroom.a.elapsed
				wins+=1
				if place==i and mode==i%3:
					playroom.queue_redraw()
					await get_tree().process_frame
					await RenderingServer.frame_post_draw
					loft.get_texture().get_image().save_png(root.path_join("win-%d.png"%i))
		print("YUHUAN_COAT_OK look=",i+1," games=",wins," same_time=true")
	playroom._choose_view(0)
	_set_look(saved)
	return held and wins==90

func _check_patrol_looks() -> bool:
	var root:=OS.get_executable_path().get_base_dir()
	var win:=get_window()
	var area:=DisplayServer.screen_get_usable_rect(win.current_screen)
	var origin:=patrol.home
	var seen:={}
	for i in ART_ORDER.size():
		var look:int=ART_ORDER[i]
		var before:=win.position
		var clock:float=patrol.time
		_choose(10+look)
		if not patrol.active or patrol.coat.style!=look or patrol.time!=clock or patrol.home!=origin or before!=win.position:return false
		var found:={}
		for n in 6500:
			_patrol_tick(.04)
			if not area.encloses(Rect2i(win.position,win.size)):return false
			var id:=patrol.frame()
			var side:="L" if patrol.face<0 else "R"
			var key:="%d-%s-%d"%[i,side,id]
			if seen.has(key):continue
			seen[key]=true
			found[id]=true
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var snap:=win.get_texture().get_image()
			var bounds:=snap.get_used_rect()
			if bounds.size.x<75 or not Rect2i(Vector2i(1,1),win.size-Vector2i(2,2)).encloses(bounds):
				print("CUT_OFF ",key," ",bounds)
				return false
			var hull:=win.mouse_passthrough_polygon
			for y in range(0,win.size.y,3):
				var l:=0
				var r:=win.size.x-1
				while l<win.size.x and snap.get_pixel(l,y).a<.08:l+=1
				if l==win.size.x:continue
				while r>l and snap.get_pixel(r,y).a<.08:r-=1
				if not Geometry2D.is_point_in_polygon(Vector2(l,y),hull) or not Geometry2D.is_point_in_polygon(Vector2(r,y),hull):
					print("COAT_HULL_MISS ",key," ",l," ",r," ",y)
					return false
			snap.save_png(root.path_join("walk-"+key+".png"))
			if seen.size()==34*(i+1):break
		if found.size()!=17 or seen.size()!=34*(i+1):
			print("MISS_POSE ",i," ",seen.size()," ",found)
			return false
	print("YUHUAN_PATROL_COATS_OK frames=",seen.size()," sides=2 outfits=5 live=true")
	return true

func _panel_press(id:int) -> bool:
	if quick==null or not card.areas.has(id):return false
	for on in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.position=card.areas[id].get_center()
		ev.pressed=on
		quick.push_input(ev,true)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return true

func _test_transfer() -> bool:
	if not smoke or quick==null or not card.areas.has(130) or not card.areas.has(131):return false
	var root:=OS.get_executable_path().get_base_dir()
	var good:=root.path_join("搬家 测试.yuhuan")
	var bad:=root.path_join("invalid.yuhuan")
	var prefs:=_capture_preferences()
	_on_file(true,PackedStringArray([good]),0,true)
	if transfer_bad or Transfer.new().read(good)!=prefs:
		print("EXPORT_FAIL ",transfer_note)
		return false
	for i in [1,2,0]:
		if not await _panel_press(135+i) or fps_index!=i:return false
	_set_look((style_id+1)%5)
	b.tune(Vector4i(2,0,2,0),0)
	life.preference[2]=13
	sfx.level((sfx.volume+1)%4)
	auto_rest=not auto_rest
	var changed:=_capture_preferences()
	_on_file(true,PackedStringArray([good]),0,false)
	if transfer_bad:
		print("IMPORT_FAIL ",transfer_note)
		return false
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	quick.get_texture().get_image().save_png(root.path_join("menu-import.png"))
	var disk:=ConfigFile.new()
	if disk.load(root.path_join("test-import.cfg"))!=OK:return false
	for section in ["pet","appearance","favorites"]:
		if _capture_preferences()[section]!=prefs[section] or Transfer.capture(disk,Vector2i.ZERO)[section]!=prefs[section]:
			print("SETTINGS_DIFF ",section," ",_capture_preferences()[section]," ",prefs[section])
			return false
	var info:=Transfer.new().read(_backup_path())
	if info.is_empty() or info.pet!=changed.pet:return false
	var broken:=prefs.duplicate(true)
	broken.pet.look=7
	var digest:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(good))
	digest.checksum="invalid"
	var future:=digest.duplicate(true)
	future.version=999
	var extra:=prefs.duplicate(true)
	extra.pet.startup=true
	var prior:=FileAccess.get_file_as_string(_backup_path())
	for text in ["{","",JSON.stringify(digest),JSON.stringify(future),Transfer.payload(broken),Transfer.payload(extra),"a".repeat(33000)]:
		if not Transfer.write_file(bad,text) or _import_file(bad) or not transfer_bad:return false
		if _capture_preferences().pet!=prefs.pet or FileAccess.get_file_as_string(_backup_path())!=prior:return false
	if not await _panel_press(132) or transfer_bad:return false
	for section in ["pet","appearance","favorites"]:
		if _capture_preferences()[section]!=changed[section]:return false
	if Transfer.position_on({"x":50000,"y":75000},Rect2i(-1920,0,1920,1040))!=Vector2i(-960,780):return false
	if not _import_file(good,true):return false
	print("YUHUAN_TRANSFER_OK export=true import=true disk=true restore=true rejected=7 monitor=true fps=60,90,120")
	return true

func _test_panel() -> bool:
	var root:=OS.get_executable_path().get_base_dir()
	var old:=style_id
	_set_look(3)
	var ev:=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_RIGHT
	ev.pressed=true
	_unhandled_input(ev)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if quick==null or not card is Shelf or not quick.visible:return false
	for area in [Rect2i(-1920,0,1920,1040),Rect2i(0,-200,760,490),Rect2i(0,0,1440,910)]:
		var dims:=quick.size.min(area.size)
		for ix in [0,1]:
			for iy in [0,1]:
				var edge:Vector2i=area.position+Vector2i(ix,iy)*area.size
				if not area.encloses(Rect2i(_menu_corner(edge,dims,area),dims)):return false
	quick.get_texture().get_image().save_png(root.path_join("menu.png"))
	for id in [Shelf.LOOK,Shelf.MODES,Shelf.SYSTEM,Shelf.BOX,Shelf.HOUSE,Shelf.CARE]:
		if not await _panel_press(id) or card.page!=id:
			print("MENU_HIT_FAIL ",id)
			return false
		quick.get_texture().get_image().save_png(root.path_join("menu-%d.png"%-id))
		if id==Shelf.SYSTEM and not await _test_transfer():return false
		if id==Shelf.LOOK:
			for look in ART_ORDER:
				if not await _panel_press(10+look) or style_id!=look:return false
			if not await _panel_press(73) or scale_id!=3:return false
			if not await _panel_press(72):return false
		if id==Shelf.MODES:
			if not await _panel_press(Shelf.HABITS):return false
			quick.get_texture().get_image().save_png(root.path_join("menu-13.png"))
			var before:bool=auto_rest
			var old_rest:=life.long_rest
			if not await _panel_press(146 if before else 147) or auto_rest==before:return false
			if not await _panel_press((148 if old_rest else 147) if before else 146) or auto_rest!=before:return false
			if not await _panel_press(Shelf.ASK) or not await _panel_press(Shelf.BACK):return false
			if not await _panel_press(Shelf.BACK) or card.page!=Shelf.MODES:return false
		if not await _panel_press(Shelf.BACK) or card.page!=0:return false
	if not await _panel_press(124) or not patrol.active or quick!=null:return false
	_choose(126)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var loc:=get_window().position
	if not await _panel_press(Shelf.LOOK) or not await _panel_press(11):return false
	if not patrol.active or patrol.coat.style!=1 or get_window().position!=loc:return false
	if not await _panel_press(Shelf.BACK) or not await _panel_press(124) or patrol.active:return false
	_choose(61)
	_choose(126)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if not hidden_pet or not await _panel_press(61) or hidden_pet:return false
	_open_menu()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if quick==null:return false
	var k:=InputEventKey.new()
	k.pressed=true
	k.keycode=KEY_ESCAPE
	quick.push_input(k,true)
	await get_tree().process_frame
	if quick!=null:return false
	_set_look(old)
	print("YUHUAN_MENU_OK pages=9 corners=12 live_size=true switch_on_trip=true hidden_restore=true")
	return true
