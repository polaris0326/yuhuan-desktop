extends RefCounted

var styles:={}
func _round(c:CanvasItem,rect:Rect2, col:String,r:int) -> void:
	var k:=col+str(r)
	if not styles.has(k):
		var item:=StyleBoxFlat.new()
		item.bg_color=Color(col)
		item.set_corner_radius_all(r)
		item.anti_aliasing=true
		styles[k]=item
	c.draw_style_box(styles[k],rect)

func keyboard(c:CanvasItem, center:Vector2, sc:float, b) -> void:
	var k=b.board
	if k.using_mouse:return
	var t:float=smoothstep(.0,.82,k.blend)
	if t<=.027:return
	var at:Vector2=center+Vector2(0,8).lerp(k.ZERO+Vector2(0,k.shift),t)
	c.draw_set_transform(at*sc,0,Vector2(sc*(.85+.15*t),sc*t))
	_round(c,Rect2(-42,-5.6,84,25.2),"533c39",6)
	_round(c,Rect2(-41,-5.2,82,23.8),"af7655",5)
	_round(c,Rect2(-41,-5.2,82,20.7),"f7c890",5)
	_round(c,Rect2(-39,-3.55,78,16.55),"875c4b",4)
	for row in 2:
		for col in 7:
			var p:Vector2=Vector2(col-3,row)*k.PITCH-Vector2(4.85,2.77)
			var n:=0 if col<3 else 1
			var active:bool=col==k.columns[n] and row==k.rows[n]
			var depth:float=k.DEPTH*k.pressure[n] if active else .0
			var cap:=Color("fff0c9")
			if col in [0,6]:cap=Color("84d3bb" if row==0 else "ed936e")
			if active:cap=cap.lerp(Color("ffb941"),smoothstep(.0,.58,k.down[n]))
			_round(c,Rect2(p+Vector2(0,1),Vector2(9.7,5.63)),"bc7e53",2)
			_round(c,Rect2(p+Vector2(0,depth),Vector2(9.7,5.53-depth)),cap.to_html(false),2)
			c.draw_line(p+Vector2(2.1,1.+depth),p+Vector2(7.42,1.+depth),Color(1,1,1,.52),.69,true)
	for side in 2:
		var age:float=b.notes[side]
		if age>.016 and age<.142:
			var dir:float=-1. if side==0 else 1.
			var flash:=smoothstep(.014,.034,age)*(1.-smoothstep(.053,.142,age))
			for j in 2:
				var q:=Vector2(dir*(29+5*j),-8-(age*27))
				c.draw_line(q,q+Vector2(dir*(1+1.9*j),-3.9+j*.82),Color(1.,.737,.31,flash),1.73,true)
	c.draw_set_transform(Vector2.ZERO)

func _heart(c:CanvasItem,p:Vector2,sc:float,t:float) -> void:
	var alpha:float=smoothstep(.0,.12,t)*(1-smoothstep(.56,1.13,t))
	if alpha<=.01: return
	c.draw_set_transform((p+Vector2(5*sin(t*4.6),-27*t))*sc,-.14+.18*sin(t*4),Vector2.ONE*sc*(.58+.51*alpha))
	var heart:=PackedVector2Array()
	for i in 36:
		var a:=TAU*i/36
		heart.append(Vector2(8*pow(sin(a),3),-(13*cos(a)-5*cos(2*a)-2*cos(3*a)-cos(4*a))*.52))
	c.draw_colored_polygon(heart,Color(.97,.399,.36,alpha))
	heart.append(heart[0])
	c.draw_polyline(heart,Color(1,.89,.74,alpha),1.27,true)
	c.draw_circle(Vector2(-4,-3),1.38,Color(1,.93,.84,alpha))
	c.draw_set_transform(Vector2.ZERO)

func butterfly(c:CanvasItem,p:Vector2,sc:float,t:float) -> void:
	var f:=smoothstep(.0,.48,t)*(1-smoothstep(4.1,4.6,t))
	if f<.01: return
	c.draw_set_transform(p*sc,.4*sin(t*2.3),Vector2.ONE*sc*f)
	var width:=.19+.81*absf(cos(17*t))
	for side in [-1,1]:
		var w:float=width*side
		var big:=PackedVector2Array([Vector2(0,.5),Vector2(3*w,-5.7),Vector2(8.4*w,-7.6),Vector2(9.8*w,-5.5),Vector2(7*w,-.6),Vector2(3*w,2)])
		var small:=PackedVector2Array([Vector2.ZERO,Vector2(5*w,.1),Vector2(7*w,3.3),Vector2(5.3*w,5.6),Vector2(2*w,5.5)])
		c.draw_colored_polygon(big,Color("ffb247"))
		c.draw_polyline(big,Color("854c3a"),.9,true)
		c.draw_colored_polygon(small,Color("e87849"))
		c.draw_polyline(small,Color("7e4534"),.85,true)
		c.draw_circle(Vector2(5.9*w,-3.9),1.5*width,Color("fff0af"))
		c.draw_line(Vector2(0,-2),Vector2(side*2,-6),Color("633631"),.9,true)
	c.draw_line(Vector2(0,-2.2),Vector2(0,3.4),Color("56312d"),1.9,true)
	c.draw_set_transform(Vector2.ZERO)

func accents(c:CanvasItem,eye:Vector2,sc:float,b) -> void:
	_heart(c,eye+Vector2(37,-10),sc,b.heart)
	if b.flit<4.6: butterfly(c,eye+b.butterfly,sc,b.flit)
	if b.sleep>.4:
		c.draw_set_transform((eye+Vector2(39,2))*sc,0,Vector2.ONE*sc)
		for i in 2:
			var f:=fmod(.53*b.time+i*.5,1.0)
			var a:=sin(f*PI)*smoothstep(.45,.96,b.sleep)
			var p:=Vector2(f*12,-f*27)
			var z:=PackedVector2Array([p,p+Vector2(6,-1),p+Vector2(1,6),p+Vector2(7,5)])
			c.draw_polyline(z,Color(.23,.20,.25,.92*a),3.2,true)
			c.draw_polyline(z,Color(1,.94,.79,a),1.8,true)
		c.draw_set_transform(Vector2.ZERO)


func blanket(c:CanvasItem,p:Vector2,sc:float,b) -> void:
	if b.knead<=.01: return
	var k:float=b.knead
	c.draw_set_transform((p+Vector2(1,6*(1-k)))*sc,0,Vector2(sc*(.77+.23*k),sc*k))
	_round(c,Rect2(-43,-3,86,18),"38454d",8)
	_round(c,Rect2(-42,-4,84,17),"397771",8)
	_round(c,Rect2(-42,-5,84,13),"8ac9b4",6)
	for j in 10:
		var x:=float(j)*7.5-36
		c.draw_line(Vector2(x,5),Vector2(x+4,-3),Color("c4edcc"),1.25,true)
		c.draw_line(Vector2(x,5),Vector2(x+4,10),Color("69a79a"),1.7,true)
	for j in 2:
		var x:float=-10 if j==0 else 10
		c.draw_arc(Vector2(x,-1),6+b.lift[j]*7,.12,3,12,Color(.12,.36,.35,.62-b.lift[j]),2,true)
	c.draw_set_transform(Vector2.ZERO)

func light_spot(c:CanvasItem,p:Vector2,sc:float,b) -> void:
	if b.light<.01:return
	c.draw_set_transform((p+b.glint)*sc,0,Vector2.ONE*sc*b.light)
	for r in [10,7,5]:
		c.draw_circle(Vector2.ZERO,r,Color(1,.63,.24,.17),true,-1,true)
	c.draw_circle(Vector2.ZERO,3.65,Color("f69342"),true,-1,true)
	c.draw_circle(Vector2(.2,.25),2,Color("fff8cd"),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)

func badge(c:CanvasItem,p:Vector2,sc:float) -> void:
	c.draw_set_transform(p*sc,0,Vector2.ONE*clampf(sc,.84,1.43))
	c.draw_circle(Vector2.ZERO,9.1,Color("184943"),true,-1,true)
	c.draw_circle(Vector2.ZERO,7.65,Color("44bf9e"),true,-1,true)
	for q in [Vector2(-3.45,-1),Vector2(0,-3.4),Vector2(3.45,-1)]:
		c.draw_circle(q,1.35,Color("fff7dc"),true,-1,true)
	c.draw_circle(Vector2(0,2.1),2.7,Color("fff7dc"),true,-1,true)
	c.draw_set_transform(Vector2.ZERO)

func mouse_device(c:CanvasItem,mid:Vector2,sc:float,b) -> void:
	var k=b.board
	if not k.using_mouse or k.blend<.008:return
	var a:float=smoothstep(.0,.855,k.blend)
	var center:Vector2=k.mouse_home(mid)
	c.draw_set_transform((center+Vector2(0.,7.*(1.-a)))*sc,0,Vector2(.84+.16*a,a)*sc)
	_round(c,Rect2(-22,-16,48,34),"345153",9)
	_round(c,Rect2(-22,-17,48,33),"569d98",9)
	_round(c,Rect2(-20.5,-15.5,45,30),"83c7ba",8)
	c.draw_line(Vector2(13,12.6),Vector2(19,12.6),Color("bee9d6"),1.24,true)
	var touch:float=k.pressure.y
	var turn:float=-.132-k.glide.x*.009
	c.draw_set_transform((k.device(mid)+Vector2(0.,6.*(1.-a)))*sc,turn,Vector2.ONE*sc*a)
	_round(c,Rect2(-12,-11,25,28),"416766",12)
	_round(c,Rect2(-12.5,-14,25,29),"86513c",12)
	_round(c,Rect2(-11.5,-13,23,26.8),"cd7942",11)
	_round(c,Rect2(-11.5,-14+touch*1.18,23,25.4),"ffc471",11)
	_round(c,Rect2(-10,-13+touch*1.18,20,22.8),"ffe2a7",10)
	c.draw_line(Vector2(0,5),Vector2(0,11.5+touch),Color("b96b40"),1.03,true)
	_round(c,Rect2(-2.3,-1+touch,4.6,8.8),"85513e",2)
	_round(c,Rect2(-1.23,.21+touch,2.46,5.61),"fff5ce",1)
	if touch>.014:
		for j in 3:
			var d:=Vector2.RIGHT.rotated(.42+(j-1)*.62)
			c.draw_line(d*14.,d*(14.+4.7*touch),Color("fff1a5",touch),1.87,true)
	c.draw_set_transform(Vector2.ZERO)
