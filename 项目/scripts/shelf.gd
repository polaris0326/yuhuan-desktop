extends "res://scripts/quick_menu.gd"

# 命令号沿用托盘协议。负值仅在本窗口内导航，不改变宠物状态。
const PANEL:=Vector2i(352,444)
const Faces=preload("res://scripts/faces.gd")
const BACK:=-10
const EXIT:=-11
const LOOK:=-12
const HABITS:=-13
const SYSTEM:=-14
const BOX:=-15
const HOUSE:=-16
const CARE:=-17
const ASK:=-18
const MODES:=-19
const PRESETS:=-20
const MINE:=-21
const CREATE:=-22
const RENAME:=-23
const REMOVE:=-24
const PREV:=-25
const NEXT:=-26
const MUSIC:=-27
const UPDATES:=-28
const NOTES_LEFT:=-29
const NOTES_RIGHT:=-30
const Update=preload("res://scripts/updater.gd")
var note_page:=0
const Radio=preload("res://scripts/radio.gd")
var repaint:=.0
var mode_tab:=0
var notice:=""
var entry:LineEdit
const SOFT:=Color("61776f")
const LINE:=Color("e4e6db")
const MINT:=Color("e4f2e9")
const ROSE:=Color("a04d41")
const PAPER:=Color("fffcf5")
const TITLES:={UPDATES:"软件更新",MUSIC:"玉环电台",MODES:"陪伴模式",CREATE:"新建模式",RENAME:"修改名称",REMOVE:"删除模式",LOOK:"外观与大小",HABITS:"陪伴习惯",SYSTEM:"桌面设置",BOX:"桌面玩具",HOUSE:"猫屋追逐",CARE:"照料与互动",ASK:"重置偏好"}
const FOOT:=400.
var faces:=Faces.new()
var cfg:={}
var page:=0
var areas:={}
var order:Array[int]=[]
var last_item:=-1

func update_panel(data:Dictionary) -> void:
	cfg=data
	look=cfg.style
	state=cfg.status
	queue_redraw()

func _process(dt:float) -> void:
	if page!=MUSIC:return
	repaint-=dt
	if repaint<=0.:
		repaint=.1
		queue_redraw()

func _hit(q:Vector2) -> int:
	for id in order:
		if areas[id].has_point(q):return id
	return -1

func _go(target:int) -> void:
	if is_instance_valid(entry):
		entry.hide()
		entry.queue_free()
		entry=null
	if target==MODES and page==0:mode_tab=cfg.active/4
	notice=""
	page=target
	hover=-1
	pressed=-1
	order.clear()
	areas.clear()
	keyboard=false
	queue_redraw()

func _fire(i:int) -> void:
	if i==EXIT:dismissed.emit()
	elif i==BACK:
		if page==UPDATES:_go(SYSTEM)
		elif page==ASK:_go(HABITS)
		elif page in [CREATE,RENAME,REMOVE,HABITS]:_go(MODES)
		else:_go(0)
	elif i in [MINE,PRESETS,PREV,NEXT]:
		if i==PRESETS:mode_tab=0
		elif i==MINE:mode_tab=maxi(1,cfg.active/4)
		elif i==NEXT:mode_tab+=1
		else:mode_tab-=1
		_go(MODES)
	elif i in [CREATE,RENAME]:
		if i==CREATE and cfg.modes.size()>=16:
			notice="最多 12 个自定义模式"
			mode_tab=0
			queue_redraw()
		else:_name_input(i==RENAME)
	elif i==Radio.SEEK and keyboard and page==MUSIC:
		var v:int=roundi((cfg.music.clock+15.)*1000./Radio.LENGTH[cfg.music.selected])
		picked.emit(Radio.SEEK+mini(v,1000))
	elif i==UPDATES:
		note_page=0
		_go(UPDATES)
		if cfg.updates.phase=="idle":picked.emit(Update.CHECK)
	elif i==NOTES_LEFT or i==NOTES_RIGHT:
		note_page+=1 if i==NOTES_RIGHT else -1
		queue_redraw()
	elif TITLES.has(i):_go(i)
	elif i>=0:picked.emit(i)

func _input(ev:InputEvent) -> void:
	if is_instance_valid(entry):
		if ev is InputEventKey and ev.pressed and ev.keycode==KEY_ESCAPE:
			_fire(BACK)
			get_viewport().set_input_as_handled()
			return
		if ev is InputEventKey and entry.has_focus():return
		if ev is InputEventMouse and entry.get_rect().has_point(ev.position):return
	if ev is InputEventMouseMotion or ev is InputEventMouseButton:
		var id:=_hit(ev.position)
		if id!=hover or keyboard:
			hover=id
			keyboard=false
			queue_redraw()
		if ev is InputEventMouseButton:
			if ev.pressed and ev.button_index==MOUSE_BUTTON_RIGHT:
				_fire(BACK if page else EXIT)
			elif ev.button_index==MOUSE_BUTTON_LEFT:
				if ev.pressed:pressed=id
				else:
					if id==Radio.SEEK and pressed==id and page==MUSIC:
						_fire(Radio.SEEK+clampi(roundi((ev.position.x-89.)*1000./226.),0,1000))
					elif id!=-1 and id==pressed:_fire(id)
					pressed=-1
				queue_redraw()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_ESCAPE,KEY_BACKSPACE:_fire(BACK if page else EXIT)
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				if keyboard:_fire(hover)
			KEY_DOWN,KEY_UP,KEY_LEFT,KEY_RIGHT,KEY_TAB:
				if not order.is_empty():
					var step:=-1 if ev.keycode in [KEY_UP,KEY_LEFT] or ev.shift_pressed else 1
					hover=order[posmod(order.find(hover)+step,order.size())] if keyboard else order[0]
					keyboard=true
					queue_redraw()
	get_viewport().set_input_as_handled()

func _area(id:int,r:Rect2) -> bool:
	areas[id]=r
	order.append(id)
	return hover==id

func _line(y:float) -> void:
	draw_line(Vector2(31,y),Vector2(321,y),LINE,1.)

func _chevron(p:Vector2,d:=1.,col:=SOFT) -> void:
	draw_polyline(PackedVector2Array([p+Vector2(-3*d,-5),p+Vector2(2*d,0),p+Vector2(-3*d,5)]),col,1.9,true)

func _symbol(id:int,p:Vector2,c:Color) -> void:
	match id:
		CARE:_paw(p,.51,c)
		LOOK:
			draw_arc(p,8,0,TAU,36,c,1.7,true)
			for q in [Vector2(-4,0),Vector2(0,-4),Vector2(4,0)]:_dot(p+q,1.45,c)
			_dot(p+Vector2(2,6),3.1,c)
		HABITS,MODES:
			var v:=PackedVector2Array()
			for k in 45:
				var t:=k*TAU/44.
				v.append(p+Vector2(8*pow(sin(t),3),-(13*cos(t)-5*cos(2*t)-2*cos(3*t)-cos(4*t))*.49-1))
			draw_polyline(v,c,1.8,true)
		60:
			var pts:=PackedVector2Array()
			for d in [Vector2(-6,-8),Vector2(8,1),Vector2(2,2),Vector2(5,8),Vector2(2,9),Vector2(-1,3),Vector2(-5,7),Vector2(-6,-8)]:
				pts.append(p+d)
			draw_polyline(pts,c,1.65,true)
			for d in [Vector2(-1,.2),Vector2(-.9,-.7),Vector2(0,-1)]:
				draw_line(p+Vector2(-6,-8)+d*3,p+Vector2(-6,-8)+d*5.5,c,1.55,true)
		SYSTEM:
			for j in 2:
				var q:=p+Vector2(0,-4+8*j)
				draw_line(q-Vector2(8,0),q+Vector2(8,0),c,1.8,true)
				_dot(q+Vector2(-3+6*j,0),3,c)
		61:
			for j in [-1,1]:
				var v:=PackedVector2Array()
				for k in 19:v.append(p+Vector2(k-9,j*5.7*sin(PI*k/18.)))
				draw_polyline(v,c,1.65,true)
			_dot(p,2.6,c)
			if not cfg.hidden:draw_line(p+Vector2(-7,8),p+Vector2(7,-8),c,1.85,true)
		40:
			draw_arc(p,7.4,-.94,PI+.94,32,c,1.8,true)
			draw_line(p+Vector2(0,-10),p,c,2,true)
		_:
			_dot(p,2.65,c)

func _row(id:int,title:String,y:float,hint:="",tick:=-1,icon:=false,bad:=false) -> void:
	var r:=Rect2(23,y-15,306,31) if page in [SYSTEM,UPDATES] else Rect2(23,y-19,306,38)
	var over:=_area(id,r)
	var tone:=ROSE if bad else (GREEN if over else INK)
	if over:_box(r,Color("fae7dd") if bad else MINT,11)
	if icon:_symbol(id,Vector2(44,y),GREEN)
	var left:=65 if icon else 35
	_txt(title,left,y,233,15,tone,icon,false)
	var end:=268 if tick>=0 else (287 if id<0 else 315)
	if hint!="":
		var width:=font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
		_txt(hint,end-width-1,y,width+2,13,SOFT,false)
	if tick>=0:
		_box(Rect2(282,y-9,34,18),GREEN if tick else Color("cdd7d1"),9)
		_dot(Vector2(307 if tick else 291,y),6.5,Color.WHITE)
	elif id<0:_chevron(Vector2(309,y))

func _chip(id:int,t:String,r:Rect2,chosen:=false,warn:=false,px:=14) -> void:
	var over:=_area(id,r)
	var bg:=Color("f0f2e9")
	if warn:bg=Color("fae5da")
	if over:bg=Color("f2cfc1") if warn else Color("d5ecde")
	if chosen:bg=GREEN.lightened(.12) if over else GREEN
	_box(r,bg,mini(13,int(r.size.y*.39)))
	_txt(t,r.position.x,r.get_center().y,r.size.x,px,SHELL if chosen else (ROSE if warn else INK))

func _segments(y:int,start:int,titles:Array,current:int) -> void:
	var width:=292./titles.size()
	for i in titles.size():
		_chip(start+i,str(titles[i]),Rect2(30+i*width,y-16,width-4,33),i==current,false,13)

func _heading(t:String,y:int) -> void:
	_txt(t,33,y,285,13,SOFT,true,false)

func _header() -> void:
	if page==0:
		faces.draw(self,look,Vector2(57,54),26)
		_dot(Vector2(76,74),6.7,PAPER)
		_dot(Vector2(76,74),4.4,Color("e9a04e") if cfg.hidden else Color("44a879"))
		_txt("玉环",94,42,61,20,INK,true,false)
		_chip(MUSIC,"听歌",Rect2(149,26,54,31),cfg.has("music") and cfg.music.playing(),false,14)
		_txt(state,94,69,112,13,SOFT,false,false)
		if cfg.room:_chip(61,"返回猫屋",Rect2(208,36,76,33),true)
		elif cfg.hidden:_chip(61,"显示玉环",Rect2(208,36,76,33),true)
		else:_chip(125,"叫醒" if cfg.nap else "睡一会",Rect2(212,36,72,33),cfg.nap)
	else:
		var left:=Rect2(26,27,36,36)
		_dot(left.get_center(),16,MINT if _area(BACK,left) else Color("eff1e9"))
		_chevron(left.get_center(),-1.,GREEN)
		_txt(TITLES[page],75,45,211,19,INK,true,false)
		if page==SYSTEM:_chip(62,"移回主屏",Rect2(187,29,89,32),false,false,13)
		_line(77)
	var x:=Rect2(288,35 if page==0 else 27,36,36)
	_dot(x.get_center(),15,Color("f4dfd3") if _area(EXIT,x) else Color("f2efe7"))
	for v in [Vector2(4.6,4.6),Vector2(-4.6,4.6)]:draw_line(x.get_center()-v,x.get_center()+v,SOFT,1.8,true)

func _action(id:int,x:float,title:String,theme:int) -> void:
	var r:=Rect2(x,95,93,72)
	var over:=_area(id,r)
	var bg:Color=[Color("dcf0e6"),Color("ffead8"),Color("e5ecfc")][theme]
	var tone:Color=[GREEN,Color("9e482b"),Color("3b5387")][theme]
	var on:bool=theme==0 and cfg.roaming
	if on:bg=GREEN;tone=SHELL
	_box(r,bg.lerp(tone,.08 if over else 0.),15,tone,1 if over else 0)
	var p:=Vector2(x+46.5,119+(1 if pressed==id else (-1 if over else 0)))
	match theme:
		0:
			draw_arc(p,13,0,TAU,46,tone,2.,true)
			if on:_box(Rect2(p-Vector2(6,6),Vector2(12,12)),tone,3)
			else:
				for signum in [1,-1]:
					draw_colored_polygon(PackedVector2Array([p+Vector2(8,-9)*signum,p+Vector2(-4,-3),p+Vector2(4,3)]),tone if signum==1 else Color("69af99"))
				_dot(p,1.9,SHELL)
		1:
			draw_set_transform(p,0.,Vector2.ONE*.7)
			_icon(5,Vector2.ZERO)
			draw_set_transform(Vector2.ZERO)
		2:
			_box(Rect2(p+Vector2(-12,-3),Vector2(24,17)),Color("7991c6"),4)
			draw_polyline(PackedVector2Array([p+Vector2(-16,0),p+Vector2(0,-13),p+Vector2(16,0)]),tone,4.,true)
			_dot(p+Vector2(0,6),5,tone)
			_box(Rect2(p+Vector2(-5,6),Vector2(10,8)),tone,1)
			_dot(p+Vector2(0,-3),2.5,SHELL)
	_txt(title,x,147,93,14,tone)

func _station() -> void:
	var m=cfg.music
	var running:bool=m.playing()
	var now:int=m.selected
	var accents:=[Color("3f7299"),Color("337654"),Color("94533a"),Color("8e6234"),Color("725889")]
	_chip(Radio.CYCLE,Radio.POLICY[m.order],Rect2(189,29,91,32),false,false,13)
	for j in 5:
		var selected:bool=now==j
		var y:=102.+39.*j
		var tone:Color=accents[j]
		var row:=Rect2(24,y-18,304,37)
		var over:=_area(Radio.START+j,row)
		if over or selected:_box(row,tone.lerp(PAPER,.81 if over else .87),11)
		var p:=Vector2(48,y)
		_dot(p,12.4,tone if selected else tone.lerp(PAPER,.84))
		var ink:=PAPER if selected else tone
		if selected and running:
			for k in 4:
				var h:=2.+4.1*absf(sin(m.clock*4.+k*2.))
				draw_line(p+Vector2(k*3.-4.5,-h),p+Vector2(k*3.-4.5,h),ink,1.95,true)
		elif selected and m.loaded>=0:
			for dx in [-2.6,2.6]:draw_line(p+Vector2(dx,-4.),p+Vector2(dx,4.),ink,2.8,true)
		else:
			match j:
				0:
					for k in 3:
						var at:=p+Vector2(k*4.8-5.,absf(k-1.)*2.)
						draw_line(at+Vector2(1.,-5.),at+Vector2(-1.,3.),ink,1.7,true)
				1:
					draw_colored_polygon(PackedVector2Array([p+Vector2(0,-8),p+Vector2(-6,4),p+Vector2(6,4)]),ink)
					draw_line(p,p+Vector2(0,7),ink,2.)
				2:
					draw_arc(p,6.5,0,TAU,32,ink,1.5,true)
					_dot(p,2.4,ink)
				3:
					draw_polyline(PackedVector2Array([p+Vector2(-8,4),p+Vector2(-2,-6),p+Vector2(4,4),p+Vector2(8,4),p+Vector2(4,-2),p+Vector2(2,0)]),ink,1.55,true)
				4:
					_dot(p+Vector2(-3,3.9),3.,ink)
					draw_polyline(PackedVector2Array([p+Vector2(-.7,4),p+Vector2(-.7,-6),p+Vector2(5,-4)]),ink,1.9,true)
		_txt(Radio.NAMES[j],72,y,95,15,tone if selected else INK,true,false)
		_txt(Radio.DESC[j],161,y,91,13,SOFT,false,false)
		_txt(Radio.stamp(Radio.LENGTH[j]),262,y,56,13,SOFT,false)
	var elapsed:float=m.clock
	var progress:=clampf(elapsed/Radio.LENGTH[now],0.,1.)
	var rail:=Rect2(89,294,226,5)
	var bright:=_area(Radio.SEEK,Rect2(85,284,235,25))
	_txt(Radio.stamp(elapsed),28,296,53,13,GREEN)
	_box(rail,Color("e2e8df"),3)
	if progress>.01:_box(Rect2(rail.position,Vector2(226*progress,5)),GREEN,3)
	_dot(Vector2(89+226*progress,296.5),5.6 if bright else 4.,GREEN)
	var play:="暂停" if running else ("继续" if m.loaded>=0 else "播放")
	_chip(Radio.TOGGLE,play,Rect2(29,316,71,36),true)
	_chip(Radio.STOP,"停止",Rect2(106,316,60,36))
	_chip(Radio.LESS,"−",Rect2(181,316,36,36),false,false,19)
	_txt(str(m.level)+"%",217,334,66,14,INK)
	_chip(Radio.MORE,"+",Rect2(284,316,38,36),false,false,18)
	_line(364)
	if m.trouble!="":_row(Radio.MOVE,m.trouble,391,"",int(m.dance))
	else:_row(Radio.MOVE,"随音乐做动作",391,"空闲坐姿时",int(m.dance))

func _main() -> void:
	if cfg.room:
		if not backdrop:backdrop=Rooms.asset(cfg.place)
		_photo(backdrop,Rect2(0,140,1350,600),Rect2(30,97,292,90),15,true)
		_txt(Rooms.NAMES[cfg.place],43,124,224,19,Color.WHITE,true,false)
		_txt("猫屋追逐",43,158,224,14,Color.WHITE,false,false)
		_row(HOUSE,"切换玩法",216,"逗猫绳 · 小鸟 · 小鼠")
		_row(LOOK,"切换外观",258,Faces.LABELS[look])
		_heading("音量",303)
		_segments(342,110,["静音","轻柔","标准","响亮"],cfg.volume)
	else:
		_action(124,29,"结束巡航" if cfg.roaming else "桌面巡航",0)
		_action(BOX,129,"桌面玩具",1)
		_action(HOUSE,229,"猫屋追逐",2)
		_row(CARE,"照料与互动",195,"摸头 · 喂食",-1,true)
		_row(LOOK,"外观与大小",235,Faces.LABELS[look]+"  ·  "+str(cfg.px)+" px",-1,true)
		_row(MODES,"陪伴模式",275,cfg.modes[cfg.active].label,-1,true)
		var summary:="全屏隐藏 · 迁移"
		if cfg.has("updates") and (cfg.updates.available() or cfg.updates.applying):summary=cfg.updates.badge()
		_row(SYSTEM,"桌面设置",315,summary,-1,true)
		if cfg.tray:_row(60,"互动手势",355,cfg.play_key,int(cfg.joined),true)
		else:_row(123,"表情与动作",355,"微调",-1,true)
	_line(378)
	if cfg.room:_chip(60,"离开猫屋",Rect2(29,384,124,33))
	elif cfg.hidden or not cfg.tray:_chip(62,"移回主屏",Rect2(29,384,120,33))
	else:
		if _area(61,Rect2(24,381,171,38)):_box(areas[61],MINT,10)
		_symbol(61,Vector2(44,FOOT),SOFT)
		_txt("隐藏",62,FOOT,38,14,SOFT,true,false)
		_txt(cfg.hide_key,101,FOOT,95,12,SOFT,false)
	if _area(40,Rect2(228,381,97,38)):_box(areas[40],Color("fae7dd"),10)
	_symbol(40,Vector2(245,FOOT),ROSE)
	_txt("退出玉环",257,FOOT,64,14,ROSE)
func _looks() -> void:
	_heading("当前外观    ·    "+Faces.LABELS[look],101)
	for i in 5:
		var id:int=Faces.ORDER[i]
		var p:=Vector2(58+59*i,151)
		var over:=_area(10+id,Rect2(p-Vector2(28,28),Vector2(56,72)))
		var active:=id==look
		if active or over:_dot(p,27.,GREEN if active else Color("9ec5b5"))
		_dot(p,24.6,PAPER)
		faces.draw(self,id,p,23.)
		_txt(["自然","半写实","动画","短腿 Q","手绘"][i],p.x-29,190,58,12,GREEN if active else SOFT,active)
	_line(214)
	if cfg.room:
		_heading("在猫屋中也可以按 F1 至 F5 切换外观",242)
		_txt("换装会同步到桌面。",32,273,280,14,SOFT,false,false)
		_chip(61,"返回猫屋",Rect2(30,368,292,41),true)
		return
	_heading("桌面坐高    ·    %d 像素"%cfg.px,238)
	_segments(272,70,["96","128","160","192","224","288","352"],cfg.scale)
	if cfg.roaming:_txt("调整大小会让玉环回到出发处",35,310,283,13,SOFT,false,false)
	else:_txt("默认坐高 160 像素",35,310,272,13,SOFT,false,false)
	_chip(123,"微调表情与动作",Rect2(30,337,292,38),true)
	_chip(23,"下一张姿势",Rect2(30,384,142,32))
	_chip(20,"回到坐姿",Rect2(180,384,142,32))

func _habits() -> void:
	_heading(cfg.modes[cfg.active].label+"    ·    活动与巡航节奏",101)
	_segments(137,80,["安静些","日常","活泼些"],cfg.rate)
	_line(172)
	_row(64,"自己找玩具",198,"",int(cfg.play))
	_row(65,"洗脸、踩奶等小动作",238,"",int(cfg.moves))
	_txt("小憩",34,278,50,15,INK,false,false)
	var level:=0 if not cfg.naps else (2 if cfg.long_rest else 1)
	for k in 3:
		_chip(146+k,["关闭","偶尔睡","多睡会儿"][k],Rect2(96+k*76,262,71,32),level==k,false,13)
	_row(105,"自行吃饭和喝水",318,"",int(cfg.meals))
	_row(35,"感应光标与敲击节奏",358,"",int(cfg.sense))
	_line(380)
	_row(ASK,"重置玩具偏好",402)

func mode_name() -> String:
	return entry.text if is_instance_valid(entry) else ""

func mode_error(reason:String) -> void:
	notice=reason
	queue_redraw()

func mode_done(note:String) -> void:
	mode_tab=cfg.active/4
	_go(MODES)
	notice=note

func _name_input(rename:bool) -> void:
	_go(RENAME if rename else CREATE)
	entry=LineEdit.new()
	entry.position=Vector2(31,182)
	entry.size=Vector2(290,44)
	entry.max_length=8
	entry.placeholder_text="例如  周末午后"
	entry.add_theme_font_override("font",font)
	entry.add_theme_font_size_override("font_size",16)
	entry.add_theme_color_override("font_color",INK)
	entry.add_theme_color_override("font_placeholder_color",SOFT)
	entry.add_theme_color_override("caret_color",GREEN)
	entry.add_theme_color_override("selection_color",GREEN)
	for key in ["normal","focus"]:
		var box:=StyleBoxFlat.new()
		box.bg_color=Color("fffef9")
		box.set_corner_radius_all(11)
		box.set_border_width_all(2 if key=="focus" else 1)
		box.border_color=GREEN if key=="focus" else LINE
		box.content_margin_left=12
		box.content_margin_right=12
		entry.add_theme_stylebox_override(key,box)
	if rename:entry.text=cfg.modes[cfg.active].label
	entry.text_submitted.connect(func(_text:String):_fire(221 if rename else 220))
	add_child(entry)
	entry.grab_focus()
	if rename:entry.select_all()

func _mode_page() -> void:
	var custom:bool=cfg.active>=4
	var active_name:String=cfg.modes[cfg.active].label
	# 上方始终显示当前模式，浏览另一组不会切换模式。
	var detail:=Rect2(29,88,294,56)
	var over:=_area(HABITS,detail)
	_box(detail,Color("d7eee0") if over else MINT,15)
	_txt(active_name,42,106,159,16,GREEN,true,false)
	_txt("调整后自动保存",42,128,178,12,SOFT,false,false)
	_txt("调整习惯",225,115,65,14,GREEN)
	_chevron(Vector2(305,115),1.,GREEN)
	_chip(PRESETS,"预设",Rect2(30,155,70,32),mode_tab==0,false,13)
	_chip(MINE,"我的模式",Rect2(107,155,92,32),mode_tab>0,false,13)
	_chip(CREATE,"＋ 新建",Rect2(231,155,91,32),false,false,13)
	if mode_tab>0 and cfg.modes.size()==4:
		_paw(Vector2(176,233),.88,Color("dd9a68"))
		_txt("把现在的设置存成新模式吧",27,276,298,15,INK,true)
		_txt("之后的调整互不影响。",27,301,298,13,SOFT,false)
	else:
		for i in 4:
			var k:=mode_tab*4+i
			if k>=cfg.modes.size():break
			var r:=Rect2(30+(i%2)*150,198+(i/2)*64,142,57)
			var item:Dictionary=cfg.modes[k]
			var on:bool=k==cfg.active
			var is_over:=_area(200+k,r)
			_box(r,GREEN if on else (MINT if is_over else Color("f0f1e9")),13)
			var label:String=item.label
			_txt(label,r.position.x+9,r.position.y+17,124,14,SHELL if on else INK,true,false)
			var hint:String=("长睡" if item.lull else ["安静","日常","活泼"][item.rate])+"  ·  "+["静音","轻柔","标准","响亮"][item.volume]
			_txt(hint,r.position.x+9,r.position.y+40,124,12,Color("d3ede1") if on else SOFT,false,false)
	if mode_tab>0 and cfg.modes.size()>8:
		if mode_tab>1:_chip(PREV,"上一页",Rect2(31,326,75,27),false,false,12)
		_txt("%d / %d"%[mode_tab,(cfg.modes.size()-1)/4],111,339,130,13,SOFT)
		if (mode_tab+1)*4<cfg.modes.size():_chip(NEXT,"下一页",Rect2(246,326,75,27),false,false,12)
	else:
		_txt(notice if notice!="" else "点选即可切换，外观和音量也会跟着变。",28,340,296,13,SOFT,false)
	_line(362)
	if custom:
		_chip(RENAME,"改名",Rect2(30,374,64,34),false,false,13)
		_chip(REMOVE,"删除",Rect2(99,374,64,34),false,true,13)
	else:_txt("当前模式",31,391,94,14,SOFT,false,false)
	if cfg.revert:_chip(224,"撤销恢复",Rect2(183,374,139,34),false,false,13)
	else:_chip(222,"恢复创建时设置" if custom else "一键恢复预设",Rect2(170,374,152,34),false,false,13)

func _edit_page() -> void:
	var creating:=page==CREATE
	var label:String=cfg.modes[cfg.active].label
	_txt("从「"+label+"」复制" if creating else "给「"+label+"」改名",31,111,290,17,INK,true,false)
	_txt("请输入 1 至 8 个字的模式名称",31,149,290,14,SOFT,false,false)
	if notice!="":_txt(notice,31,250,290,14,ROSE,false,false)
	elif creating:
		_txt("保存后自动切换到新模式。",31,250,290,14,SOFT,false,false)
		_txt("可随时恢复到创建时的设置。",31,276,290,14,SOFT,false,false)
	_chip(MODES,"取消",Rect2(30,361,111,42))
	_chip(220 if creating else 221,"保存并使用" if creating else "保存名称",Rect2(149,361,173,42),true)

func _remove_mode() -> void:
	_paw(Vector2(176,142),1.36,Color("e19270"))
	_txt("删除「"+cfg.modes[cfg.active].label+"」？",29,207,294,17)
	_txt("将回到日常相伴，其他模式不受影响。",25,246,302,14,SOFT,false)
	_chip(223,"确认删除",Rect2(181,350,142,42),false,true)
	_chip(MODES,"取消",Rect2(29,350,142,42))

func _note_lines(text:String) -> PackedStringArray:
	var lines:=PackedStringArray()
	var line:=""
	for ch in text:
		if ch=="\n" or font.get_string_size(line+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x>258.:
			lines.append(line)
			line=""
			if ch=="\n":continue
		line+=ch
	if not line.is_empty():lines.append(line)
	return lines

func _updates() -> void:
	var u=cfg.updates
	var has_offer:bool=not u.offer.is_empty()
	var skipped:bool=has_offer and u.skipped==u.offer.version
	var version:String=str(u.offer.get("version",""))
	var size:="%.1f MB" % (float(u.offer.get("size",0))/1048576.)
	_txt("当前版本   v"+u.current,33,101,204,15,INK,true,false)
	_box(Rect2(241,87,79,27),MINT,12)
	_txt("安装版" if u.installed else "便携版",241,101,79,13,GREEN)
	var heading:String="新版本   v"+version if has_offer else "检查更新"
	var summary:String=str(u.offer.get("notes","从 GitHub 获取最新正式版信息。只有你选择更新后，才会下载文件并重启玉环。"))
	var tone:=GREEN
	if skipped:heading="已跳过   v"+version
	match u.phase:
		"current","success":
			heading="已是最新版本" if u.phase=="current" else "更新完成"
			summary="玉环会在这里告诉你下次更新的内容。你的陪伴模式和个人设置会继续保留。"
		"checking":
			heading="正在核对发行信息…" if u.applying else "正在检查更新…"
			summary="连接 GitHub 中，可以先关闭菜单。"
		"download","verify","probe","ready","restarting","cancel":
			heading={"download":"正在下载","verify":"校验并准备新版…","probe":"正在自检…","ready":"正在保存偏好…","restarting":"正在重启…","cancel":"正在取消…"}[u.phase]
			summary="准备完成后，玉环会自动重启。" if u.phase!="cancel" else "正在清理本次下载。"
		"error":
			heading="更新未完成" if has_offer else "暂时无法检查"
			summary=u.detail
			tone=ROSE
	var bg:=Color("f0f4eb") if tone==GREEN else Color("fae9e1")
	_box(Rect2(29,126,294,145),bg,15)
	_txt(heading,44,150,213,16,tone,true,false)
	if has_offer and not u.busy() and u.phase!="error":_txt(size,233,150,78,13,SOFT,false)
	var lines:=_note_lines(summary)
	var pages:=maxi(1,ceili(lines.size()/3.))
	note_page=clampi(note_page,0,pages-1)
	for j in 3:
		var n:=note_page*3+j
		if n<lines.size():_txt(lines[n],44,178+j*21,265,14,INK,false,false)
	if u.phase=="download":
		var fraction:=clampf(float(u.received)/maxf(1.,float(u.offer.size)),0.,1.)
		_txt("%.1f / %s    ·    %d%%" % [u.received/1048576.,size,floori(fraction*100.)],44,217,260,14,GREEN,false,false)
		_box(Rect2(44,241,264,6),Color("d3ded6"),3)
		if fraction>0.:_box(Rect2(44,241,maxf(6.,264*fraction),6),GREEN,3)
	elif pages>1:
		_txt("%d / %d" % [note_page+1,pages],44,247,61,12,SOFT,false,false)
		if note_page>0:_chip(NOTES_LEFT,"上一页",Rect2(174,234,64,27),false,false,12)
		if note_page+1<pages:_chip(NOTES_RIGHT,"下一页",Rect2(242,234,64,27),false,false,12)
	elif not u.busy() and has_offer and u.phase!="error":
		_txt("可随时恢复提醒" if skipped else ("请先离开猫屋再更新" if cfg.room else "更新前会校验文件并保存偏好"),44,246,260,12,SOFT,false,false)
	_row(Update.AUTO,"每天自动检查",296,"仅提醒",int(u.automatic))
	var stamp:String="尚未检查" if u.checked=="" else "上次检查  "+u.checked
	_txt(stamp,34,323,209,12,SOFT,false,false)
	if has_offer and not u.busy() and not skipped and not cfg.room and u.phase!="error":_chip(Update.CHECK,"重新检查",Rect2(243,311,77,26),false,false,12)
	_line(349)
	if u.busy():
		if u.phase not in ["cancel","ready","restarting"]:_chip(Update.CANCEL,"取消更新" if u.applying else "取消检查",Rect2(30,367,292,40))
		else:_txt("请稍候…",30,387,292,14,SOFT)
	elif has_offer and u.phase!="error":
		_chip(Update.SKIP,"恢复提醒" if skipped else "跳过此版本",Rect2(30,367,127,40))
		if skipped or cfg.room:_chip(Update.CHECK,"检查其他版本",Rect2(165,367,157,40),true)
		else:_chip(Update.APPLY,"更新并重启",Rect2(165,367,157,40),true)
	else:_chip(Update.CHECK,"重试" if u.phase=="error" else "检查更新",Rect2(30,367,292,40),true)

func _settings() -> void:
	_txt("音量",34,103,68,14,SOFT,true,false)
	_txt("动态帧率",34,147,72,14,SOFT,true,false)
	for i in 4:
		_chip(110+i,["静音","轻柔","标准","响亮"][i],Rect2(104+i*55,86,51,33),cfg.volume==i,false,13)
	for i in 3:
		_chip(135+i,["60","90","120"][i],Rect2(104+i*73,130,69,33),cfg.fps==i,false,14)
	_line(166)
	_row(33,"保持置顶",183,"",int(cfg.pin))
	if cfg.tray:
		_row(69,"全屏时自动隐藏",215,"",int(cfg.full))
		_row(66,"闲置 90 秒后关闭互动手势",247,"",int(cfg.lock))
		if cfg.startup==2:_row(90,"开机启动",279,"更新程序路径")
		elif cfg.startup<0:_heading("启动快捷方式不可用",279)
		else:_row(90,"开机启动",279,"",cfg.startup)
	if cfg.has("updates"):_row(UPDATES,"软件更新",311,cfg.updates.badge())
	_line(330)
	var note:String=cfg.msg if not cfg.msg.is_empty() else "个人设置  ·  换机迁移"
	_txt(note,33,350,222 if cfg.undo else 286,13,ROSE if cfg.bad else SOFT,false,false)
	if cfg.undo:_chip(132,"还原上次",Rect2(246,337,75,26),false,false,12)
	_chip(130,"导出设置",Rect2(30,373,142,37),true)
	_chip(131,"导入设置",Rect2(180,373,142,37))

func _care() -> void:
	for i in 4:
		var x:=30+(i%2)*150
		var y:=93+(i/2)*78
		var r:=Rect2(x,y,142,70)
		var over:=_area([121,122,103,104][i],r)
		_box(r,Color(PASTEL[i]),16,GREEN,1 if over else 0)
		_icon(i,r.position+Vector2(35,34-int(over)*2))
		_txt(LABELS[i],x+63,y+34,68,15)
	_heading("玉环的小动作",267)
	for j in 4:
		_chip(140+j,["侧耳听","眯眼蹭蹭","小爪试探","追尾巴"][j],Rect2(30+(j%2)*150,286+(j/2)*40,142,34))
	_chip(120,"打开陪玩面板",Rect2(30,373,292,38),true)

func _toys() -> void:
	var labels:=["逗猫绳","小球","猫抓轮","弹簧花","肥皂泡","发条鼠","追蝴蝶","让玉环选"]
	for i in 8:
		var x:=30+(i%2)*150
		var y:=98+(i/2)*62
		var r:=Rect2(x,y,142,53)
		var over:=_area(51+i if i<7 else 63,r)
		var active:bool=cfg.toy==i+1
		_box(r,MINT if active else Color("f1efe6"),13,GREEN,1 if over or active else 0)
		draw_set_transform(r.position+Vector2(27,26),0.,Vector2.ONE*.62)
		match i:
			0,1,2:_icon(4+i,Vector2.ZERO)
			3:Rooms.new()._glyph(self,2,Vector2.ZERO,Color("e28461"))
			4:_icon(7,Vector2.ZERO)
			5:_prop(GAMES[2],Vector2.ZERO,53,43)
			6:
				for v in [-1,1]:
					_dot(Vector2(v*10,-6),10,Color("ac82cc"))
					_dot(Vector2(v*7,8),7,Color("d8abd6"))
				draw_line(Vector2(0,-11),Vector2(0,10),INK,4.,true)
			7:_paw(Vector2.ZERO,1.,GREEN)
		draw_set_transform(Vector2.ZERO)
		_txt(labels[i],x+51,y+26,89,15,GREEN if over or active else INK,true,false)
	_chip(50,"回到日常陪伴",Rect2(30,353,292,39),true)

func _house() -> void:
	_box(Rect2(30,95,292,89),INK,14)
	if not backdrop:backdrop=Rooms.asset(cfg.place)
	_photo(backdrop,Rect2(0,70,1400,578),Rect2(30,95,292,89),14.,true)
	_txt(Rooms.NAMES[cfg.place],46,123,248,18,Color.WHITE,true,false)
	_txt("进入后按 Tab 换关或换装",46,157,255,13,Color.WHITE,false,false)
	for i in 3:
		var r:=Rect2(30,198+i*73,292,63)
		var over:=_area(100+i,r)
		_box(r,MINT if over else Color("f3f1e8"),14)
		_prop(GAMES[i],r.position+Vector2(32,31),43,45)
		_txt(LABELS[i+8],93,r.position.y+20,180,16,GREEN,true,false)
		_txt(["用鼠标牵引羽毛","方向键飞行，空格扑翼","方向键跑动，空格跳跃"][i],93,r.position.y+43,202,13,SOFT,false,false)
		_chevron(r.position+Vector2(273,31))

func _draw() -> void:
	areas.clear()
	order.clear()
	_box(Rect2(12,10,328,417),PAPER,22,Color("f5f1e8"),1,10)
	_header()
	match page:
		0:_main()
		MUSIC:_station()
		LOOK:_looks()
		MODES:_mode_page()
		CREATE,RENAME:_edit_page()
		REMOVE:_remove_mode()
		HABITS:_habits()
		SYSTEM:_settings()
		UPDATES:_updates()
		BOX:_toys()
		HOUSE:_house()
		CARE:_care()
		ASK:
			_paw(Vector2(176,147),1.6,Color("e19270"))
			_txt("要清除玉环记住的玩具偏好吗？",25,213,302,16)
			_txt("其他设置和互动次数都会保留。",25,246,302,14,SOFT,false)
			_chip(67,"清除偏好",Rect2(181,350,142,42),false,true)
			_chip(HABITS,"取消",Rect2(29,350,142,42))
	if order.has(EXIT):order.erase(EXIT);order.append(EXIT)
	if order.has(BACK):order.erase(BACK);order.append(BACK)
	if keyboard and areas.has(hover):_box(areas[hover].grow(1),Color.TRANSPARENT,12,GREEN,2)

