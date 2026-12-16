extends RefCounted

const Places=preload("res://scripts/places.gd")
const FILES:=["orbit","reef","garden","city","home","forest"]
const NAMES:=["星环观测站","鲸游水馆","听雨小筑","蓝调街区","午后客厅","松湖营地"]
const COLORS:=[Color("abccff"),Color("8ce5e5"),Color("a9dfc9"),Color("d0bcfb"),Color("efc8ae"),Color("b6dfc2")]
const OPEN:=Rect2(26,23,298,68)
const CLOSE:=Rect2(1414,51,57,57)
const Faces=preload("res://scripts/faces.gd")
var faces:=Faces.new()
var images:={}
var choice:=0
var browsing:=false
var cursor:=0
var hot:=-1
var down:=-1

static func asset(id:int) -> Texture2D:
	return load("res://assets/loft/"+FILES[id]+".png")

func texture(id:int) -> Texture2D:
	if not images.has(id):images[id]=asset(id)
	return images[id]

func tile(id:int) -> Rect2:
	return Rect2(208.+(id%3)*426.,128.+int(id/3)*295.,404.,282.)

func outfit(i:int) -> Rect2:
	return Rect2(208.+i*254.,744.,239.,75.)

func locate(p:Vector2) -> int:
	for i in 5:
		if outfit(i).has_point(p):return 8+i
	for i in FILES.size():
		if tile(i).has_point(p):return i
	if CLOSE.has_point(p):return 6
	if not Rect2(166,31,1340,879).has_point(p):return 7
	return -1

func open() -> void:
	browsing=true
	hot=-1
	down=-1
	cursor=choice

func nav(key:int) -> int:
	match key:
		KEY_ESCAPE,KEY_TAB:return 6
		KEY_LEFT:cursor=posmod(cursor-1,6)
		KEY_RIGHT:cursor=(cursor+1)%6
		KEY_UP,KEY_DOWN:cursor=(cursor+3)%6
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:return cursor
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:return key-KEY_1
	hot=-1
	return -1

func pointer(event:InputEvent) -> int:
	hot=locate(event.position)
	if hot>=0 and hot<6:cursor=hot
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_RIGHT and event.pressed:return 6
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:down=hot
			else:
				var pressed:=down
				down=-1
				if hot==pressed and hot>=0:return hot if hot>=8 else mini(hot,6)
	return -1

func _photo(c:CanvasItem,id:int,r:Rect2) -> void:
	var pts:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for i in 4:
		var corner:Vector2=[Vector2(1,0),Vector2.ONE,Vector2(0,1),Vector2.ZERO][i]
		var middle:=r.position+Vector2.ONE*16.+(r.size-Vector2.ONE*32.)*corner
		for j in 11:
			var pt:=middle+Vector2.UP.rotated((i+j*.1)*PI*.5)*16.
			pts.append(pt)
			uv.append((pt-r.position)/r.size)
	c.draw_polygon(pts,PackedColorArray([Color.WHITE]),uv,texture(id))

func _glyph(c:CanvasItem,id:int,p:Vector2,col:Color) -> void:
	match id:
		0:
			c.draw_circle(p,10.4,col,true,-1,true)
			var ring:=PackedVector2Array()
			for i in 45:
				var a:=i*TAU/44.
				ring.append(p+Vector2(19*cos(a),4.7*sin(a)).rotated(-.48))
			c.draw_polyline(ring,Color("192b42"),4.7,true)
			c.draw_polyline(ring,col,2.1,true)
			c.draw_circle(p+Vector2(-11,-12),2.,col,true,-1,true)
		1:
			for j in 2:
				var wave:=PackedVector2Array()
				for i in 25:wave.append(p+Vector2(i*1.3-16.,sin(i*PI/12.+.3)*3.+j*9.-2.))
				c.draw_polyline(wave,col,2.5,true)
			c.draw_circle(p+Vector2(8,-10),3.3,col,false,2.,true)
		2:
			for j in 5:c.draw_circle(p+Vector2.UP.rotated(j*TAU/5.)*8.5,6.2,col,true,-1,true)
			c.draw_circle(p,3.6,Color("192b42"),true,-1,true)
		3:
			for i in 3:
				var h:float=[17,27,12][i]
				c.draw_rect(Rect2(p+Vector2(-14+i*10,12-h),Vector2(7,h)),col,true)
		4:
			c.draw_polyline(PackedVector2Array([p+Vector2(-15,0),p+Vector2(0,-13),p+Vector2(15,0)]),col,3.,true)
			c.draw_polyline(PackedVector2Array([p+Vector2(-10,-2),p+Vector2(-10,11),p+Vector2(10,11),p+Vector2(10,-2)]),col,3.,true)
			c.draw_line(p+Vector2(0,11),p+Vector2(0,2),col,4.,true)
		5:
			c.draw_polyline(PackedVector2Array([p+Vector2(-16,10),p+Vector2(-4,-12),p+Vector2(3,1),p+Vector2(8,-6),p+Vector2(16,10),p+Vector2(-16,10)]),col,2.4,true)

func label(c) -> void:
	var hue:Color=COLORS[choice]
	c._panel(Rect2(24,23,466,68),c.DARK,25)
	if c.hover==8:c._panel(OPEN.grow(-5),Color("ffffff17"),19,false)
	_glyph(c,choice,Vector2(61,57),hue)
	c._label(NAMES[choice],82,56,148,25,c.CREAM,true)
	c._label("切换",236,56,53,21,hue,true)
	c.draw_polyline(PackedVector2Array([Vector2(293,54),Vector2(300,61),Vector2(307,54)]),hue,2.2,true)
	c.draw_line(Vector2(324,42),Vector2(324,72),Color("ffffff48"),1.5,true)
	c._label("%.1f 秒"%c.a.elapsed,327,56,153,26,hue,true)

func gallery(c) -> void:
	c.draw_rect(Rect2(0,0,1672,941),Color("070f1ca6"))
	c._panel(Rect2(166,31,1340,879),Color("112032fa"),36)
	c.draw_string(c.bold,Vector2(210,92),"关卡与外观",HORIZONTAL_ALIGNMENT_LEFT,650,38,Color("eff5fe"))
	c.draw_string(c.font,Vector2(438,89),"换装会同步到桌面，切换时保留计时",HORIZONTAL_ALIGNMENT_LEFT,520,22,Color("b6cadd"))
	var x:=CLOSE.get_center()
	c.draw_circle(x,24.,Color("50647e") if hot==6 else Color("2b4057"),true,-1,true)
	for k in [-1.,1.]:c.draw_line(x+Vector2(-8,-8*k),x+Vector2(8,8*k),Color("f6f8fa"),2.7,true)
	for j in FILES.size():
		var r:=tile(j)
		var hue:Color=COLORS[j]
		if cursor==j:c._panel(r.grow(3.),hue,23,false)
		c._panel(r,Color("304a64") if j==cursor else Color("20334a"),21,false)
		var picture:=Rect2(r.position+Vector2(6,6),Vector2(392,220))
		_photo(c,j,picture)
		_glyph(c,j,r.position+Vector2(34,253),hue)
		c.draw_string(c.bold,r.position+Vector2(63,262),NAMES[j],HORIZONTAL_ALIGNMENT_LEFT,240,25,Color("eff6fe"))
		c._panel(Rect2(r.position+Vector2(205,235),Vector2(128,36)),Color(hue,.12),16,false)
		c._label(Places.TITLES[j],r.position.x+205,r.position.y+252,128,20,hue,true)
		if choice==j:
			var point:=r.position+Vector2(363,253)
			c.draw_circle(point,15.5,hue,true,-1,true)
			c.draw_polyline(PackedVector2Array([point+Vector2(-7,0),point+Vector2(-2,5),point+Vector2(8,-5)]),Color("13283e"),3.,true)
		else:c._label(str(j+1),r.position.x+338,r.position.y+252,51,22,Color("b6cadd"))
	for i in 5:
		var id:int=Faces.ORDER[i]
		var r:=outfit(i)
		var selected:bool=c.coat.style==id
		var label:Color=Color("203e45") if selected else c.CREAM
		if hot==i:c._panel(r.grow(2),Color("6bdcbd"),21,false)
		c._panel(r,Color("adead6") if selected else Color("243951"),19,false)
		faces.draw(c,id,r.position+Vector2(41,37.5),28.)
		c._label(Faces.LABELS[id],r.position.x+70,781,117,20,label,true)
		c._label("F%d"%(i+1),r.position.x+182,781,46,18,label,false)
	c._label("1 – 6  换关          /          F1 – F5  换装          /          Esc 或 Tab  返回猫屋",200,860,1272,21,Color("c2d6e7"))

# 远景的光和颗粒只用场景时钟。粒子有各自轨迹，不会盖住玉环或充当诱饵。
func paint(c,t:float) -> void:
	c.draw_texture_rect(texture(choice),Rect2(0,0,1672,941),false)
	match choice:
		0:
			for i in 39:
				var p:=Vector2(310+fmod(541.*i,1060.),106+fmod(i*239.,423.))
				if (p-Vector2(882,254)).length()<210. or p.y>220 and p.y<329:continue
				var a:=.5+.5*sin(i+t*(.65+.07*(i%6)))
				c.draw_circle(p,1.+.76*a,Color(.82,.91,1.,.25+.55*a),true,-1,true)
				if i%4==0:c._spark(p,1.+2.3*a,Color(.76,.85,1.,.58*a))
			var u:=fmod(t+2.,13.4)/1.68
			if u<1.:
				var p:=Vector2(1235,110).lerp(Vector2(1074,191),u)
				var col:=Color(.75,.89,1.,.73*sin(u*PI))
				c.draw_polyline_colors(PackedVector2Array([p,p+Vector2(78,-39)]),PackedColorArray([col,Color(col,0.)]),1.65,true)
				c.draw_circle(p,2.25,col,true,-1,true)
		1:
			for i in 24:
				var u:=fmod(i*.343+t*(.066+.003*(i%8)),1.)
				var r:=1.8+(i%5)*.82
				var p:=Vector2(563.+fmod(i*199.,473.)+11*sin(11.*u+i),758.-u*647.)
				var alpha:=sin(PI*u)*.42*(.15 if (p.y>539 and p.y<580) or (p.y>223 and p.y<325) else 1.)
				c.draw_circle(p,r,Color(.69,.97,1.,alpha),false,1.2,true)
				c.draw_arc(p,r*.68,3.88,5.,8,Color(.81,.99,1.,alpha),1.4,true)
		2,5:
			for i in 14:
				var u:=fmod(.174*i+t*(.047+.004*(i%5)),1.)
				var p:=Vector2(87.+fmod(i*359.,1310.)+135.*u+48.*sin(8*u+i),104.+727.*u)
				var v:=Vector2.from_angle(i+t*(1.+.25*(i%3)))*5.4
				var color:=Color("f7c9d0") if choice==2 else Color("abbd78")
				c.draw_line(p-v,p+v,Color(color,.8*sin(PI*u)),2.+2.6*absf(sin(11.*u+i)),true)
			if choice==5:
				for i in 12:
					var x:=610.+fmod(i*101.+t*5.,386.)
					var y:=678.+fmod(i*53.,79.)
					var shine:=maxf(0.,cos(i+t*1.4))
					c.draw_line(Vector2(x,y),Vector2(x+18*shine,y),Color(.84,.98,1.,shine*.56),1.6,true)
		3:
			for i in 93:
				var u:=fmod(.174*i+t*(.55+.072*(i%6)),1.)
				var p:=Vector2(114.+fmod(i*317.,1554.)-102.*u,100.+774.*u)
				c.draw_line(p,p+Vector2(-2,12+i%11),Color(.69,.82,1.,.23*sin(PI*u)),1.15,true)
			for i in 16:
				var v:=fmod(i*.619+t*.71,1.)
				var p:=Vector2(40.+fmod(i*193.,1601.),867.+fmod(i*17.,33.))
				c._ellipse(p,Vector2(14.,2.6)*v,Color(.74,.84,1.,.32*(1.-v)))
		4:
			for j in 13:
				var p:=Vector2(570.+fmod(70.*j+8.*t,498.),181.+fmod(j*189.,368.)+6.*sin(t*.8+j))
				c.draw_circle(p,1.+j%3,Color(1.,1.,.97,.24+.21*sin(t+j)),true,-1,true)


# 与物理共用锚点和时钟，开选景或暂停时所有机关一起停下。
func _station(c,p:Vector2,hot:bool,t:float) -> void:
	var col:=Color("c5ffdf") if hot else Color("9beacd")
	c.draw_circle(p,50.,Color("134b4947"),true,-1,true)
	c.draw_arc(p,50,0,TAU,72,Color("164a42be"),8,true)
	c.draw_arc(p,50,0,TAU,72,col,3.6,true)
	for j in 4:
		var a:=j*PI*.5+t*.6
		c.draw_arc(p,43,a,a+.84,21,Color(col,.8),1.6,true)
		c._spark(p+Vector2.from_angle(a)*50.,4.,Color("fff4d2"))
	_glyph(c,2,p,col)

func _button(c,p:Vector2) -> void:
	p.y=maxf(114.,p.y)
	c._panel(Rect2(p-Vector2(19,18),Vector2(38,36)),Color("102435fa"),10,false)
	c._label("E",p.x-18,p.y,36,24,Color("e7ffee"),true)

func _train(c,rail:Vector3) -> void:
	var x:=rail.x
	var y:=rail.z
	for z in [y+58,y+68]:
		c.draw_line(Vector2(276,z),Vector2(1316,z),Color("1d2745"),7,true)
		c.draw_line(Vector2(276,z-3),Vector2(1316,z-3),Color("7494b9"),2,true)
	for j in 32:
		var a:=Vector2(291.+j*32.6,y+60.)
		c.draw_line(a,a+Vector2(8,6),Color("6e7c9d"),2.5,true)
	for j in range(1,4):
		c._panel(Rect2(x+j*79.-20,y+44,45,19),Color("0c142b"),8,false)
	c._panel(Rect2(x,y,318,55),Color("162440"),25)
	c._panel(Rect2(x+3,y+1,312,50),Color("9cafd3"),23,false)
	c._panel(Rect2(x+10,y+8,298,36),Color("22325a"),16,false)
	for j in 8:
		var a:=Vector2(x+26.+j*34.5,y+13.)
		var tint:Color=Color("c3e6ef") if j in [0,7] else Color("779bc4")
		c._panel(Rect2(a,Vector2(24,20)),tint,5,false)
		c.draw_line(a+Vector2(2,2),a+Vector2(21,2),Color("f3f6ff"),2,true)
		c.draw_line(a+Vector2(5,18),a+Vector2(17,3),Color("ffffff3c"),4,true)
	c.draw_line(Vector2(x+22.,y+4.),Vector2(x+296.,y+4.),Color("a6f7ff"),4,true)
	c.draw_line(Vector2(x+9.,y+39.),Vector2(x+309.,y+39.),Color("c094df"),3,true)
	for k in [11.,307.]:
		c.draw_circle(Vector2(x+k,y+31.),5.,Color("fff0c9"),true,-1,true)

func props(c,t:float) -> void:
	var a=c.a
	match choice:
		0:
			if a.air():
				for j in 6:
					var u:=fmod(t*1.86+j*.176,1.)
					var p:Vector2=a.cat+Vector2(-a.face*(u*60.+29),5+u*27)
					c.draw_circle(p,2.7*(1.-u),Color("afe6ff"),true,-1,true)
		1:
			for j in 42:
				var u:=fmod(t*(.23+.021*(j%4))+j*.236,1.)
				var p:=Vector2(a.rise_x-72.+fmod(j*97.,142.)+sin(j+u*10)*6.,a.boards[3].z-u*(a.boards[3].z-143.))
				var r:=2.+(j%6)*1.6
				c.draw_circle(p,r,Color(.71,.95,1.,.17*sin(PI*u)),true,-1,true)
				c.draw_arc(p,r,0,TAU,23,Color(.89,.99,1.,.76*sin(PI*u)),1.4,true)
				c.draw_arc(p,r*.69,3.78,4.93,10,Color(.95,1.,1.,.8*sin(PI*u)),1.5,true)
			for j in 4:
				var u:=fmod(t*.37+j*.25,1.)
				var p:=Vector2(a.rise_x,707-u*524)
				c.draw_polyline(PackedVector2Array([p+Vector2(-11,7),p+Vector2.UP*3,p+Vector2(11,7)]),Color(.71,1.,1.,.8*sin(PI*u)),3,true)
		2:
			for i in 2:
				var p:Vector2=a.stations[i]
				_station(c,p,i==a.near_station(),t)
				if not a.won and a.cooldown<=0:_button(c,p+Vector2(0,-72))
		3:_train(c,a.boards[10])
		4:
			for i in [1,3,7]:
				var b:Vector3=a.boards[i]
				var p:=Vector2((b.x+b.y)*.5,b.z+21.)
				c._panel(Rect2(p.x-26,p.y-13,52,26),Color("844334d1"),12,false)
				for k in [-9.,0.,9.]:
					var m:=p+Vector2(k,2.5*sin(t*4.))
					c.draw_polyline(PackedVector2Array([m+Vector2(-4,3),m-Vector2(0,2),m+Vector2(4,3)]),Color("fff5cd"),2.5,true)
			if a.burst>0:
				var u:float=1.-a.burst/.41
				c._ellipse(a.effect_at,Vector2(53.+u*91.,8.+9.*u),Color(1.,.95,.73,.52*(1.-u)))
		5:
			for i in 2:
				var cable:=PackedVector2Array()
				for j in 49:cable.append(a.zip_point(i,j/48.)+Vector2(0,-23.))
				c.draw_polyline(cable,Color("372b21cf"),5.3,true)
				c.draw_polyline(cable,Color("e6cc9cae"),2.,true)
				for end in [cable[0],cable[48]]:
					c.draw_line(end,end+Vector2.DOWN*65,Color("5e4229"),9,true)
					c.draw_circle(end,10.,Color("553924"),true,-1,true)
					c.draw_circle(end,6.,Color("c8a070"),true,-1,true)
				var pulley:Vector2=a.zip_point(i,a.zip_t if a.zip==i else .028)+Vector2(0,-23)
				c.draw_arc(pulley+Vector2.DOWN*7,13.,0,PI,18,Color("7c3923"),5,true)
				c.draw_circle(pulley,9.,Color("ec9f56"),true,-1,true)
				c.draw_circle(pulley,4.,Color("493426"),true,-1,true)
				if not a.won and a.zip<0:_button(c,cable[0]+Vector2(38,17))

func hint(c) -> String:
	var a=c.a
	if a.zip>=0:return "乘滑索下山     ·     空格提前松开"
	if a.perk_time>0:return a.response
	if choice in [2,5] and a.near_station()>=0 and a.cooldown<=0:
		return "按 E 穿过月门" if choice==2 else "按 E 抓住滑轮"
	if a.started and a.elapsed>4.:return ""
	var detail:String=Places.INFO[choice]
	if choice==3 and a.mode!=2:detail="列车来回穿梭，留意玉环从车顶扑过来"
	if choice==4 and a.mode==0:detail="把羽毛甩到条纹软垫上，试试借力弹起"
	if choice==1 and a.mode==0:detail="把羽毛引进气泡柱，松开鼠标让它上浮"
	return Places.TITLES[choice]+"    ·    "+detail
