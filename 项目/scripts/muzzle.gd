extends RefCounted

# 每项标注上唇接缝、颊线倾角、半宽和全开高度，单位为原图像素。
const LIPS:={
	0:[[285,299,.30,23,33],[346,411,.39,26,37],[349,476,.30,22,33],[320,302,.31,23,33],[339,333,.36,23,34]],
	1:[[807,174,.33,12,19],[841,198,.37,12,18],[829,216,.16,9,15],[847,179,.33,12,18],[852,168,.31,10,17]],
	3:[[75,418,.28,11,16],[96,469,.28,13,16],[150,483,.18,13,13],[84,426,.33,11,13],[93,428,.28,12,14]],
	4:[[769,347,.32,12,16],[770,399,.38,16,22],[762,419,.37,13,18],[776,347,.34,13,18],[766,366,.12,10,13]],
	5:[[219,785,.38,13,20],[196,838,.46,13,20],[220,864,.42,14,21],[238,788,.45,14,20],[214,767,.34,11,19]]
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
var skin:int
var side_view:bool
var line_only:bool

func prepare(style:int,pose:int,r:Rect2,sz:Vector2,xs:PackedFloat32Array,ys:PackedFloat32Array) -> void:
	skin=style
	side_view=pose==1
	line_only=(style==2 and pose==1) or (style==4 and pose==4)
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
		offset[i]=axis*w*.35
		# Q 版侧脸和插画低头时下唇紧贴轮廓，只弯动原画嘴线。
		if line_only:
			var line:=(1.-smoothstep(.04,1.32,absf(q.x)))*(1.-smoothstep(.02,.83,absf(q.y)))
			offset[i]+=axis*(.32*line)
		if pose==0:
			# 两侧胡须垫围绕上唇中线收起。下巴仍按录音单独开合。
			var x:=absf(q.x)
			var corner:=smoothstep(.18,1.63,x)*(1.-smoothstep(1.71,3.31,x))
			var blend:=smoothstep(-1.42,.38,q.y)*(1.-smoothstep(1.05,2.91,q.y))
			cheeks[i]=-axis*(height*corner*blend)

func draw(c:CanvasItem,verts:PackedVector2Array,rest:PackedVector2Array,scale:float,jaw:float) -> void:
	if not awake or line_only or jaw<.065:return
	var turn:=(rest[right]-rest[left]).angle_to(verts[right]-verts[left])
	c.draw_set_transform(verts[center],slope+turn,span*scale)
	paint(c,jaw,skin,side_view)
	c.draw_set_transform(Vector2.ZERO)

# 上缘沿原画的唇缝向两侧下弯。闭合时宽度和透明度同时归零，保留毛色与胡须纹理。
static func paint(c:CanvasItem,jaw:float,style:int=3,profile:bool=false) -> void:
	var amount:=clampf((jaw-.065)/.935,.0,1.)
	if amount<=.0:return
	var ink:=style==2
	if ink and profile:return
	var soft:=style==0 or style==3
	var width:=(.56 if profile else .66)*sqrt(amount)
	var depth:=(.54 if profile else .56)*amount
	var alpha:=smoothstep(.0,.46,amount)*(.77 if soft else .93)
	var throat:=Color("633633") if not ink else Color("80493c")
	var edge:=Color("98635a") if soft else Color("884e45")
	var tongue:=Color("d58981") if not ink else Color("e59a85")
	var show:=smoothstep(.48,1.,amount)
	var pts:=PackedVector2Array()
	var colors:=PackedColorArray()
	var faces:=PackedInt32Array()
	for i in 25:
		var u:=(i-12.)/12.
		var side:=absf(u)
		var curve:=sqrt(maxf(0.,1.-u*u))
		# 侧脸的远端唇角较短，避免越过下巴轮廓。上下边在唇角相交，不留横线。
		var x:=width*u*(.58 if profile and u<0. else 1.)
		var drop:=minf(depth*.76,width*(.32 if ink else .48))
		var top:=drop*side*(1.43-.43*side)-.012*curve
		var base:=lerpf(depth,drop,side*side*side)
		if ink:
			top+=.084
			base+=.084
		var feather:=(.145 if soft else .078)*curve*sqrt(amount)
		var a:=alpha*smoothstep(.0,.67,curve)
		var rose:=show*smoothstep(.66,.98,curve)
		var floor_color:=edge.lerp(tongue,rose)
		var mid:=lerpf(top,base,.79-.22*rose*curve)
		var ys:=[top-feather,top,lerpf(top,mid,.50),mid,lerpf(mid,base,.44),base,base+feather]
		var cc:=[Color(edge,.0),Color(throat,.68*a),Color(throat,a),Color(throat,.96*a),Color(floor_color,a),Color(edge,.46*a),Color(edge,.0)]
		for row in 7:
			pts.append(Vector2(x,ys[row]))
			colors.append(cc[row])
			if i>0 and row>0:
				var k:=i*7+row
				faces.append_array(PackedInt32Array([k-8,k-1,k,k-8,k,k-7]))
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),faces,pts,colors)
