extends RefCounted

# 每项标注上唇接缝、颊线倾角、半宽和全开高度，单位为原图像素。
const LIPS:={
	0:[[285,299,.30,23,33],[346,411,.39,26,37],[350,476,.30,22,33],[322,302,.31,23,33],[340,333,.36,23,34]],
	1:[[811,171,.29,12,19],[848,198,.23,13,20],[828,215,.14,9,15],[851,176,.24,14,20],[857,166,.04,10,18]],
	3:[[75,417,.28,11,16],[96,469,.28,13,16],[150,482,.27,13,13],[84,423,.33,11,13],[94,427,.28,13,15]],
	4:[[769,348,.32,12,16],[770,399,.38,16,22],[763,421,.37,14,20],[776,349,.34,13,18],[760,365,.22,13,17]],
	5:[[220,784,.38,13,20],[199,838,.46,13,20],[220,864,.42,14,21],[240,786,.45,14,20],[215,765,.34,11,19]]
}
var pos:=Vector2.ZERO
var slope:=.0
var span:=Vector2.ZERO
var offset:=PackedVector2Array()
var cheeks:=PackedVector2Array()
var axis:=Vector2.ZERO
var center:=-1
var right:=-1
var left:=-1
var awake:=false

func prepare(style:int,pose:int,r:Rect2,sz:Vector2,xs:PackedFloat32Array,ys:PackedFloat32Array) -> void:
	awake=LIPS.has(pose)
	if not awake:return
	var ref:Array=LIPS[pose][style]
	pos=(Vector2(ref[0],ref[1])-r.position)*sz/r.size
	slope=ref[2]
	span=Vector2(ref[3],ref[4])*sz/r.size
	axis=Vector2.DOWN.rotated(slope)*span.y
	for x in [-1.85,-1.,-.56,0.,.56,1.,1.85]:
		var u:float=(pos.x+span.x*x)/sz.x
		if pose==0 and style==0:u/=.947
		if u>.0 and u<1.:xs.append(u)
	for y in [-.57,-.22,.0,.31,.7,1.13,1.83,2.68]:
		var v:float=(pos.y+span.y*y)/sz.y
		if v>.0 and v<1.:ys.append(v)

func bind(rest:PackedVector2Array,style:int,pose:int) -> void:
	if not awake:return
	offset.resize(rest.size())
	cheeks.resize(rest.size())
	var height:float=[.81,.049,.020,.812,.786][style]
	var d:=Vector3(1e8,1e8,1e8)
	for i in rest.size():
		var q:=(rest[i]-pos).rotated(-slope)/span
		var dist:=Vector3(q.length_squared(),(q-Vector2.RIGHT).length_squared(),(q-Vector2.LEFT).length_squared())
		if dist.x<d.x:center=i
		if dist.y<d.y:right=i
		if dist.z<d.z:left=i
		d=d.min(dist)
		var w:=(1.-smoothstep(.72,1.88,absf(q.x)))*smoothstep(.01,.79,q.y)*(1.-smoothstep(1.22,2.85,q.y))
		offset[i]=axis*w*.63
		if pose==0:
			# 两侧胡须垫围绕上唇中线收起。下巴仍按录音单独开合。
			var x:=absf(q.x)
			var corner:=smoothstep(.18,1.63,x)*(1.-smoothstep(1.71,3.31,x))
			var blend:=smoothstep(-1.42,.38,q.y)*(1.-smoothstep(1.05,2.91,q.y))
			cheeks[i]=-axis*(height*corner*blend)

func draw(c:CanvasItem,verts:PackedVector2Array,rest:PackedVector2Array,scale:float,jaw:float) -> void:
	if not awake or jaw<.044:return
	var turn:=(rest[right]-rest[left]).angle_to(verts[right]-verts[left])
	c.draw_set_transform(verts[center],slope+turn,span*scale)
	paint(c,jaw)
	c.draw_set_transform(Vector2.ZERO)

# 顺着上唇的两瓣弧线张合，舌尖只在较大开口时露出。
static func paint(c:CanvasItem,jaw:float) -> void:
	if jaw<.044:return
	var width:=.55+.339*sqrt(jaw)
	var pts:=PackedVector2Array()
	var colors:=PackedColorArray()
	var faces:=PackedInt32Array()
	var throat:=Color("381c20")
	var edge:=Color("683b39")
	var tongue:=Color("db8d8a")
	var show:=smoothstep(.27,.87,jaw)
	var alpha:=smoothstep(.04,.212,jaw)
	for i in 25:
		var u:=(i-12.)/12.
		var v:=sqrt(maxf(0,1.-u*u))
		var h:=pow(v,1.56)
		var x:=width*u
		var top:=.119*sin(absf(u)*2.1)-.032*v
		var base:=.111+jaw*.827*h
		var floor_y:=lerpf(top,base,.877)
		var height:=(base-top)*.384*show*sqrt(maxf(0.,1.-u*u*2.04))
		var peak:=floor_y-height
		var shade:=smoothstep(.0,.15,height)
		var pink:=Color("884b4d").lerp(tongue,.21+.79*shade)
		var color:=throat.lerp(pink,shade)
		var bottom:=edge.lerp(tongue,shade*.91)
		var a:=alpha*smoothstep(0.,.31,v)
		var y:=[top-.085*v,top,lerpf(top,peak,.57),peak,peak+height*.32,floor_y,base,base+.117*v]
		var cc:=[Color(edge,.0),Color(edge,a*.94),Color(throat,a),Color(throat,a),Color(color,a),Color(bottom,a),Color(edge,a*.86),Color(edge,.0)]
		for row in 8:
			pts.append(Vector2(x,y[row]))
			colors.append(cc[row])
			if i>0 and row>0:
				var k:=i*8+row
				faces.append_array(PackedInt32Array([k-9,k-1,k,k-9,k,k-8]))
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),faces,pts,colors)
