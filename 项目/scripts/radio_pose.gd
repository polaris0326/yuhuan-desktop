extends RefCounted

# 只在空闲坐姿叠加小动作。沿用双爪骨架，唱盘与收音机始终在胸毛和前掌之间。
var beat:=0.
var bump:=0.
var disc:=Vector2.ZERO
var weight:=.0
var hands:=.0
var style:=-1
var energy:=.0
var gaze:=.0
var pivot:=.0
var clock:=.0
var c:CanvasItem
var boxes:={}
var keys:=Vector2.ZERO

func reset() -> void:
	weight=0.
	hands=0.
	style=-1
	energy=0.
	gaze=0.

func animate(dt:float,music,b,available:bool) -> void:
	# 互动优先。唱盘进入收势时仍用原节拍的最后一帧接住两只前掌。
	var wanted:int=music.selected if available and music.dance and music.playing() else -1
	if wanted!=style and weight==0.:
		style=wanted
		energy=0.
		gaze=0.
	if style<0:return
	var active:=wanted==style
	weight=move_toward(weight,1. if active else 0.,dt*(2.15 if active else (2.58 if available else 3.12)))
	if weight==0.:
		reset()
		return
	if active:clock=music.clock
	var v:=smoothstep(0.,1.,weight)
	var t:=clock
	var strength:float=music.intensity(t) if active else 0.
	energy=lerpf(energy,strength,1.-exp(-dt*(3.8 if strength>energy else 1.45)))
	var breathe:=sin(t*1.29)
	var wave:=sin(t*.8-.25)
	var tilt:=.0
	var look:=Vector2.ZERO
	var sway:=Vector2.ZERO
	var tail:=.0
	var ear:=Vector2.ZERO
	var lid:=.0
	match style:
		0:
			var rest:=smoothstep(-.42,.56,cos(t*.53-.95))
			tilt=-.074*rest+.03*wave
			sway=Vector2(wave*.91,breathe*.92+rest*2.)
			look=Vector2(-1.15,rest*3.9+energy*1.6)
			tail=.28*sin(t*.83-.5)
			lid=.86*rest
			ear=Vector2(-.29,.48)*energy
		1:
			gaze=lerpf(gaze,smoothstep(.5,.82,energy),1.-exp(-dt*3.))
			var side:=sin(t*.61)
			tilt=.118*side-.073*gaze
			look=Vector2(2.1*side-4.2*gaze,1.+4.9*gaze)
			sway=Vector2(1.7*side,breathe-gaze*1.5)
			tail=.96*sin(t*1.32-.85)
			ear=Vector2(-.51,.74)*(gaze+.27*breathe)
		2,3:
			var dj:=style==2
			# 第二首从 360 秒交叉淡入，换节拍时前后都是整数小节。
			var bars:float=t*128./60. if t<360. else 768.+(t-360.-.02)*125./60.
			if not dj:bars=t*72./60.
			beat=bars*TAU
			var pulse:=smoothstep(-.26,.98,cos(beat-.38))
			bump=pulse*(.3+.7*energy) if dj else .28*pulse+.67*energy
			var swing:=sin(beat*(.25 if dj else .125)-.46)
			pivot=swing
			tilt=(.105 if dj else .14)*swing-.039*bump
			sway=Vector2((2.9 if dj else 4.6)*swing,bump*(2.55 if dj else 2.1))
			look=Vector2(1.91*swing,(4.1 if dj else 3.2)*bump-1.4)
			tail=.92*sin(beat*(.25 if dj else .125)-1.16)
			ear=Vector2(-.52,.58)*bump
			lid=(.57*smoothstep(.3,1.,cos(beat*.125-.55)) if dj else .78*energy)
			hands=v
			b.board.blend=hands
			b.board.using_mouse=false
			for i in 2:
				var side:=i*2.-1.
				var stroke:=Vector3.ZERO
				if dj:
					var a:=smoothstep(-.46,.82,-side*sin(beat*.125+.48))
					var scratch:=sin(beat+.23)*a
					disc[i]=t*1.7+sin(beat)*.35+scratch*1.91
					stroke=Vector3(side*25.+a*(sin(beat)*4.2-2.*side),.3+a*cos(beat)*1.85-4.*(1.-a)*(1.-bump),1.)
				else:stroke=Vector3(side*25.+3.6*swing,-4.6+3.*cos(beat*.125)+side*1.8*swing+bump,1.)
				b.board.stroke[i]=stroke*hands
				b.board.pressure[i]=bump*hands*.69
				b.board.down[i]=(.52+bump*.34)*hands
				b.board.impact[i]=maxf(0.,-cos(beat))*.5*hands if dj else 0.
		4:
			hands=v
			b.board.blend=hands
			b.board.using_mouse=false
			for i in 2:
				var direction:=i*2.-1.
				var a:=smoothstep(-.64,.7,direction*sin(t*3.2))
				keys[i]=(direction*(22.+5.*sin(t*1.09))+sin(t*1.5+i)*4.)*v
				var hit:=a*energy
				b.board.stroke[i]=Vector3(keys[i],(-2.8+6.*hit)*v,v)
				b.board.pressure[i]=hit*v
				b.board.down[i]=hit*v
				b.board.impact[i]=0.
			var phrase:=sin(t*.86)
			look=Vector2(1.6*phrase,3.6*energy-1.)
			sway=Vector2(2.1*phrase,1.4*breathe)
			tilt=.097*phrase-.07*energy
			tail=.62*sin(t*.86-1.45)
			lid=.65*smoothstep(.21,.84,energy)
			ear=Vector2(.35,-.23)*energy
	b.lean=b.lean.lerp(sway,v)
	b.face=b.face.lerp(look,v)
	b.neck=lerpf(b.neck,tilt,v)
	b.tail=lerpf(b.tail,tail,v)
	b.flutter=b.flutter.lerp(ear,v)
	b.eyelid=maxf(b.eyelid,lid*v)

func draw(surface:CanvasItem,mid:Vector2,sc:float) -> void:
	c=surface
	# 从两爪之间抬起或收起设备，过渡期间不拉长胳膊。
	var zoom:=hands*(1.52-.52*hands)
	var origin:=mid+Vector2(0.,-4.-3.*(1.-zoom))
	if style==2:_decks(origin,sc,zoom)
	elif style==4:_piano(origin,sc,zoom)
	else:_receiver(origin,sc,zoom)
	c=null

func pad(r:Rect2,col:String,radius:int) -> void:
	var key:=col+str(radius)
	if not boxes.has(key):
		var box:=StyleBoxFlat.new()
		box.bg_color=Color(col)
		box.set_corner_radius_all(radius)
		boxes[key]=box
	c.draw_style_box(boxes[key],r)

func dot(p:Vector2,r:float,col:String) -> void:
	c.draw_circle(p,r,Color(col),true,-1,true)

func _decks(mid:Vector2,sc:float,zoom:float) -> void:
	c.draw_set_transform((mid)*sc,0.,Vector2.ONE*sc*zoom*.94)
	pad(Rect2(-76,-22,152,50),"0b2324",9)
	pad(Rect2(-76,-28,152,50),"855541",9)
	pad(Rect2(-76,-32,152,49),"e1a877",9)
	pad(Rect2(-74,-31,148,45),"f6c997",8)
	pad(Rect2(-70,-28,140,40),"2a494a",6)
	for i in 2:
		var side:=i*2.-1.
		var center:=Vector2(34.*side,-8)
		dot(center,19.6,"a2ac98")
		dot(center,18.4,"162632")
		for rim in [10.,12.,14.,16.]:c.draw_arc(center,rim,0.,TAU,64,Color("41545b"),.5,true)
		c.draw_arc(center,15.,disc[i],disc[i]+.82,22,Color("607474"),2.9,true)
		dot(center,7.5,"e27964" if i==0 else "82d8bd")
		dot(center+Vector2.from_angle(disc[i])*5.,1.2,"fff9d8")
		dot(center,1.5,"ede6c9")
		dot(Vector2(62*side,-21),3.4,"c0bca8")
		c.draw_polyline(PackedVector2Array([Vector2(62*side,-21),Vector2(61*side,-7),Vector2(50*side,-2)]),Color("f6e3c3"),1.35,true)
		dot(Vector2(50*side,-2),1.9,"ec7d60")
		dot(Vector2(63*side,6),2.1,"ff9273" if bump>.55 else "f0bc87")
		for j in 5:
			pad(Rect2(side*5.-1.5,4.-j*3.75,3,2.6),("f4ae6f" if j>=3 else "90e6bb") if j<=bump*4.2 else "406568",1)
		dot(Vector2(side*5.,-20.),2.9,"162632")
		dot(Vector2(side*5.,-20.),1.8,"f3c796")
	c.draw_set_transform(Vector2.ZERO)

func _receiver(mid:Vector2,sc:float,zoom:float) -> void:
	var sway:=pivot
	var offset=Vector2(3.6*sway,-16.6+3.*cos(beat*.125)+bump)
	c.draw_set_transform((mid+offset)*sc,.068*sway,Vector2.ONE*sc*zoom*.94)
	c.draw_line(Vector2(41,-8),Vector2(58,-46),Color("394a50"),2.,true)
	c.draw_line(Vector2(49,-25),Vector2(58,-46),Color("efcc9e"),1.3,true)
	dot(Vector2(58,-46),2.3,"d17d53")
	pad(Rect2(-23,-24,46,27),"67473c",6)
	pad(Rect2(-19,-20,38,21),"dbac76",4)
	pad(Rect2(-47,-17,94,53),"7f423a",9)
	pad(Rect2(-47,-19,94,51),"dd7555",9)
	pad(Rect2(-45,-17.5,90,47),"eb9671",8)
	pad(Rect2(-42,-12,84,39),"904337",7)
	pad(Rect2(-41,-11,82,37),"ffe1ab",6)
	dot(Vector2(-20,8),15.7,"9c674a")
	dot(Vector2(-20,8),14.2,"edb878")
	for i in range(-4,5):
		for j in range(-4,5):
			if i*i+j*j>17:continue
			dot(Vector2(-20+i*2.95,8+j*2.95),.78,"704431")
	pad(Rect2(0,-5,36,12),"3d5c57",3)
	for j in 14:
		var x=3+j*2.28
		c.draw_line(Vector2(x,-1),Vector2(x,3 if j%3==0 else 1),Color("eadba5"),.67)
	c.draw_line(Vector2(20,-4),Vector2(20,5),Color("fd8f73"),1.)
	for i in 2:
		var x=9+i*18
		dot(Vector2(x,17),6.6,"b57851")
		dot(Vector2(x,16),5.8,"294d4c")
		c.draw_line(Vector2(x,16),Vector2(x+2,12),Color("f7d99b"),.95,true)
	dot(Vector2(25,-14),1.7,"fbef91" if bump>.25 else "b75d4b")
	c.draw_set_transform(Vector2.ZERO)

# 雨滴落进浅水，树叶随鸟鸣转过来。只在猫身前留一小处动静。
func ambience(surface:CanvasItem,base:Vector2,sc:float) -> void:
	if weight<.02 or style not in [0,1]:return
	var strength:=smoothstep(.0,1.,weight)
	surface.draw_set_transform(base*sc,0.,Vector2.ONE*sc)
	if style==0:
		for i in 3:
			var p:=fposmod(clock*(.57+.06*i)+i*.41,1.)
			var t:=minf(1.,p/.68)
			var foot:=Vector2(-59.+i*12.,1.-5.*(i%2))
			var at:=foot+Vector2(3.,-59.)*(1.-t*t)
			if p<.68:
				var col:=Color("6999b0",strength*.88*smoothstep(0.,.22,t))
				surface.draw_line(at+Vector2(.6,-6),at,col,2.,true)
				surface.draw_circle(at,2.,col,true,-1,true)
				surface.draw_circle(at-Vector2(.4,.7),.76,Color("e1feff",col.a),true,-1,true)
			else:
				var k:=(p-.68)/.32
				var rim:=PackedVector2Array()
				for j in 25:rim.append(foot+Vector2.from_angle(TAU*j/24.)*Vector2(10.,3.)*k)
				surface.draw_polyline(rim,Color("77acbe",strength*(1.-k)),1.65,true)
	else:
		var at:=Vector2(-52.,-8.-5.*gaze)
		var hop:=smoothstep(.22,.79,energy)
		var wing:=sin(clock*4.)*.16-.32*hop
		surface.draw_set_transform((base+at)*sc,.09*sin(clock*2.)-.16*hop,Vector2.ONE*sc*strength)
		var shadow:=Color("325957")
		var blue:=Color("72b2aa")
		var cream:=Color("fee1a0")
		for x in [-2.,3.]:surface.draw_line(Vector2(x,4.),Vector2(x,9.),shadow,1.65,true)
		surface.draw_colored_polygon(PackedVector2Array([Vector2(-4,1),Vector2(-18,-5),Vector2(-14,2),Vector2(-4,4)]),shadow)
		surface.draw_circle(Vector2(0,-1),9.6,shadow,true,-1,true)
		surface.draw_circle(Vector2(0,-1),8.5,blue,true,-1,true)
		surface.draw_circle(Vector2(2,1),6.6,cream,true,-1,true)
		surface.draw_circle(Vector2(4,-8),7.,shadow,true,-1,true)
		surface.draw_circle(Vector2(4,-8),5.9,blue,true,-1,true)
		surface.draw_colored_polygon(PackedVector2Array([Vector2(9,-9),Vector2(16,-7.-2.*hop),Vector2(10,-5)]),Color("d48945"))
		surface.draw_circle(Vector2(6,-9),1.68,shadow,true,-1,true)
		surface.draw_circle(Vector2(6.35,-9.4),.59,Color.WHITE,true,-1,true)
		var end:=Vector2(-11.,-2.).rotated(-wing)
		surface.draw_line(Vector2(-2,-2),end,shadow,7.,true)
		surface.draw_line(Vector2(-2,-2),end,Color("55978f"),5.,true)
	surface.draw_set_transform(Vector2.ZERO)

func _piano(mid:Vector2,sc:float,zoom:float) -> void:
	c.draw_set_transform(mid*sc,0.,Vector2.ONE*sc*zoom)
	pad(Rect2(-69,-28,138,45),"372f45",8)
	pad(Rect2(-69,-33,138,44),"655375",8)
	pad(Rect2(-66,-31,132,39),"9682a5",7)
	pad(Rect2(-62,-25,124,28),"382d4c",3)
	for j in 14:
		var x:=-60.+j*8.62
		var lit:=1.-smoothstep(2.,6.,minf(absf(x+4.-keys.x),absf(x+4.-keys.y)))
		pad(Rect2(x,-23.+lit*1.8,7.9,24.),"ffdb9d" if lit>.62 else "fff7df",1)
	for j in 13:
		if j%7 in [2,6]:continue
		pad(Rect2(-54.+j*8.62,-24.,4.3,14.),"40364f",1)
	for j in 4:dot(Vector2(42.+j*5.,-28.),1.3,"fee0ab" if energy>.17*j else "675973")
	c.draw_set_transform(Vector2.ZERO)
