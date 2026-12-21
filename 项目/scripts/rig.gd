extends RefCounted

# 以原图坐标标记颈、耳根、眼眶和脚掌。同一套骨骼动作适配五套不同头身比。
const EYES := [
	[[259,215,22,18],[365,246,24,18],.31, "48312c"],
	[[301,313,62,52],[449,376,64,53],.40, "643e31"],
	[[271,392,62,65],[456,456,62,65],.30, "55372c"],
	[[292,213,24,21],[396,246,24,20],.32, "462e28"],
	[[314,250,24,24],[417,291,26,24],.36, "452d25"]
]
# 颈部、耳尖、足心、尾根。短腿版的脸和眼眶占比明显更大。
const REST := [
	[.34,.357,.26,.58,.209,.355,.56],
	[.46,.492,.38,.80,.306,.463,.59],
	[.465,.552,.303,.843,.337,.462,.615],
	[.416,.353,.315,.69,.302,.435,.55],
	[.421,.395,.357,.717,.31,.445,.56]
]
const Shape=preload("res://scripts/silhouette.gd")
var contour_offset:=PackedVector2Array()
var lips:=preload("res://scripts/muzzle.gd").new()
var uv:=PackedVector2Array()
var points:=PackedVector2Array()
var rest:=PackedVector2Array()
# 轮廓采样只保留顶点序号。耳朵、颈部、身体和表情叠加后，直接取最终绘制位置。
var crown:=PackedInt32Array()
var contour:=PackedInt32Array()
var weights:=PackedFloat32Array()
var spine:=PackedFloat32Array()
var ears:=PackedVector2Array()
var iris:=PackedFloat32Array()
var arms:=PackedVector2Array()
var tips:=PackedFloat32Array()
var triangles:=PackedInt32Array()
var size:=Vector2.ZERO
var eye_centers:=[Vector2.ZERO,Vector2.ZERO]
var radii:=[Vector2.ZERO,Vector2.ZERO]
var head_joint:=Vector2.ZERO
var ear_joint:=[Vector2.ZERO,Vector2.ZERO]
var wrist:=[Vector2.ZERO,Vector2.ZERO]
var elbows:=[Vector2.ZERO,Vector2.ZERO]
var tail_joint:=Vector2.ZERO
var tint:=PackedColorArray([Color.WHITE])
var style:=0
var pose:=0
var pad:=Vector2.ZERO
var eyes_center:=Vector2.ZERO
var skull:=Transform2D.IDENTITY
var reach:=false
var low:=false
var key:=""
var paw_error:=0.0

func prepare(id:int, frame:int, region:Rect2, sz:Vector2, texture:Texture2D, claw:Vector2, outline:Array=[]) -> void:
	var k:="%d-%d-%.2f,%.2f"%[id,frame,sz.x,sz.y]
	pad=claw*sz
	if key==k: return
	key=k
	style=id
	pose=frame
	size=sz
	low=frame==4
	reach=frame==5
	var spec:Array=REST[id]
	var metrics:Array=EYES[id]
	head_joint=Vector2(spec[0],spec[1])*size
	tail_joint=Vector2(spec[6],.947)*size
	for i in 2:
		var e:Array=metrics[i]
		eye_centers[i]=(Vector2(e[0],e[1])-region.position)*size/region.size
		radii[i]=Vector2(e[2],e[3])*size/region.size
		ear_joint[i]=Vector2(spec[2+i],.18 if i==0 else .252)*size
		wrist[i]=Vector2(spec[4+i],.956)*size
		elbows[i]=Vector2(spec[4+i]+(-.04 if i==0 else .04),.73)*size
	eyes_center=(eye_centers[0]+eye_centers[1])*.5
	if low:
		head_joint=size*Vector2(.383,.5)
		tail_joint=size*Vector2(.721,.364)
		eyes_center=size*Vector2(.265,.442)
	elif reach:
		head_joint=size*Vector2(.444,.355)
		tail_joint=size*Vector2(.615,.921)
		eyes_center=size*Vector2(.36,.20)
	elif frame==3:
		head_joint=size*Vector2(.314,.595)
		tail_joint=size*Vector2(.72,.50)
		eyes_center=size*Vector2(.14,.706)
	elif frame!=0:
		head_joint=size*Vector2(.297,.533)
		tail_joint=size*Vector2(.647,.71)
	var xt:=PackedFloat32Array()
	var yt:=PackedFloat32Array()
	for i in 32: xt.append(float(i)/31)
	for i in 40: yt.append(float(i)/39)
	if frame==0:
		for i in 2:
			for r in [-1.3,-.94,-.62,0,.62,.94,1.3]:
				xt.append((eye_centers[i].x+r*radii[i].x)/size.x)
				yt.append((eye_centers[i].y+r*radii[i].y)/size.y)
	lips.prepare(id,frame,region,size,xt,yt)
	if frame in [1,3,4,5]:
		var axis:Vector2=Vector2(.153,.31) if frame==1 else (Vector2(.13,.44) if frame==3 else (Vector2(.202,.23) if frame==4 else Vector2(.40,.122)))
		ear_joint[0]=(axis+Vector2(-.065,.062))*size
		ear_joint[1]=(axis+Vector2(.079,.052))*size
	xt.sort()
	yt.sort()
	var cols:=xt.size()
	var n:=cols*yt.size()
	for bag in [uv,points,rest,weights,spine,ears,iris,arms,tips,triangles]:
		bag.clear()
	uv.resize(n)
	points.resize(n)
	rest.resize(n)
	weights.resize(n)
	contour_offset.resize(n)
	spine.resize(n)
	ears.resize(n)
	iris.resize(n)
	arms.resize(n)
	tips.resize(n)
	triangles.resize((cols-1)*(yt.size()-1)*6)
	var idx:=0
	for row in yt.size():
		for col in cols:
			var i:=row*cols+col
			var y:=yt[row]
			var x:=xt[col]
			# 半写实图的右上边沿紧邻另一幅图的胡须。
			if frame==0 and id==0:
				x*=lerpf(.947,1,smoothstep(.524,.613,y))
			var p:=Vector2(x,y)
			rest[i]=p*size
			contour_offset[i]=Shape.seated(id,frame,p)*size
			uv[i]=(region.position+p*region.size)/texture.get_size()
			if col>0 and row>0:
				triangles[idx]=i-cols-1
				triangles[idx+1]=i-cols
				triangles[idx+2]=i
				triangles[idx+3]=i-cols-1
				triangles[idx+4]=i
				triangles[idx+5]=i-1
				idx+=6
			if frame==0:
				var head_end:float=spec[1]+.213
				weights[i]=1-smoothstep(head_end-.254,head_end,y)
				spine[i]=1-smoothstep(.49,.89,y)
				tips[i]=smoothstep(spec[6],.953,x)*smoothstep(.58,.81,y)
				var aa:=Vector2.ZERO
				var ee:=Vector2.ZERO
				for j in 2:
					var ex:float=absf(x-spec[2+j])
					var hor:float=absf(x-spec[4+j])
					ee[j]=(1-smoothstep(.046,.18,ex))*(1-smoothstep(.032+j*.085,.193+j*.073,y))
					aa[j]=(1-smoothstep(.034,.109,hor))*smoothstep(.643,.95,y)
					var eye_dist:float=((rest[i]-eye_centers[j])/radii[j]).length()
					iris[i]=maxf(iris[i],(1-smoothstep(.53,1.31,eye_dist))*radii[j].x*.177)
				arms[i]=aa
				ears[i]=ee
			elif frame==3:
				weights[i]=(1.-smoothstep(.25,.49,x))*(1.-smoothstep(.84,.99,y)*smoothstep(.095,.199,x))
				spine[i]=(1.-smoothstep(.52,.95,y))
				tips[i]=smoothstep(.71,.98,x)*(1.-smoothstep(.57,.93,y))
			elif low:
				spine[i]=(1-smoothstep(.61,.965,y))
				weights[i]=(1-smoothstep(.373,.577,x))*(1-smoothstep(.591,.803,y))
				tips[i]=smoothstep(.731,.955,x)*(1-smoothstep(.52,.743,y))
				arms[i]=Vector2((1-smoothstep(.126,.396,x))*smoothstep(.452,.812,y),0)
			elif reach:
				spine[i]=1-smoothstep(.36,.91,y)
				weights[i]=smoothstep(.147,.315,x)*(1-smoothstep(.22,.49,y))
				tips[i]=smoothstep(.603,.923,x)*smoothstep(.59,.793,y)
				arms[i]=Vector2((1-smoothstep(.114,.347,x))*(1-smoothstep(.351,.678,y)),0)
			else:
				spine[i]=1-smoothstep(.43,.925,y)
				tips[i]=smoothstep(.723,.964,x)*(1-smoothstep(.52,.919,y)) if frame in [1,3] else 0

			if frame==1:weights[i]=(1.-smoothstep(.235,.495,x))*(1.-smoothstep(.48,.781,y))
			if frame in [1,3,4,5]:
				for j in 2:
					var q:Vector2=(rest[i]-ear_joint[j])/size
					ears[i][j]=(1.-smoothstep(.028,.103,absf(q.x)))*(1.-smoothstep(-.143,.019,q.y))

	crown.clear()
	contour.clear()
	if not outline.is_empty():
		_bind_outline(outline,region.size,xt,yt)
	lips.bind(rest,style,pose)
	_arm_setup(region,texture)

func _nearest(axis:PackedFloat32Array,v:float) -> int:
	var i:=mini(axis.bsearch(v),axis.size()-1)
	return i-1 if i>0 and v-axis[i-1]<axis[i]-v else i

func _bind_outline(outline:Array,source:Vector2,xs:PackedFloat32Array,ys:PackedFloat32Array) -> void:
	# 原画的外轮廓中，有的边会从耳尖直接连到肩。沿边补点以覆盖脸颊和耳根。
	var last:=Vector2(outline[-1][0],outline[-1][1])/source
	for pair in outline:
		var point:=Vector2(pair[0],pair[1])/source
		var steps:=maxi(1,ceili(((point-last)*size).length()/8.))
		for j in steps:
			var q:=last.lerp(point,float(j)/steps)
			if pose==0 and style==0:q.x/=lerpf(.947,1.,smoothstep(.524,.613,q.y))
			var index:=_nearest(ys,q.y)*xs.size()+_nearest(xs,q.x)
			if contour.is_empty() or contour[-1]!=index:contour.append(index)
			if pose==0 and q.y<=.60 and (crown.is_empty() or crown[-1]!=index):crown.append(index)
		last=point

# 两条前臂分开绘制。每套图分别标出第一只爪的外缘、两爪间隙、
# 第二只爪的外缘、肘高、最下方的趾尖。手掌不会把脚底的透明像素带起来。
const LIMBS:=[
	[.136,.277,.421,.717,.994],
	[.197,.379,.546,.731,.994],
	[.268,.401,.532,.788,.958],
	[.233,.366,.498,.706,.998],
	[.214,.352,.487,.735,.986]
]
var arm_layer:=[{},{}]
var body_uv:=PackedVector2Array()
var limb_base:=[Vector2.ZERO,Vector2.ZERO]
var limb_end:=[Vector2.ZERO,Vector2.ZERO]
var limb_bend:=[Vector2.ZERO,Vector2.ZERO]
var pad_show:=Vector2.ZERO
var wrist_curl:=Vector2.ZERO
# 招手时肩臂向镜头方向屈起，腕部转出掌心，肘的内收晚于肩。
var greeting:=Vector2.ZERO
var palm_dir:=Vector2.ZERO
var bloom:=Vector2.ZERO
var lift_body:=Vector2.ZERO
var paw_art:Texture2D
# 取同一套立姿的掌心与腕部。每项是掌心、肘向量、掌宽的一半。
const MITT:=[
	[Vector2(92,703),Vector2(78,150),32.],
	[Vector2(80,768),Vector2(64,137),39.],
	[Vector2(89,848),Vector2(74,101),41.],
	[Vector2(104,718),Vector2(78,145),32.],
	[Vector2(116,714),Vector2(85,150),35.]
]
var bib:=PackedColorArray()
var keys
var limb_blend:=Vector2.ZERO
# 抬爪时先从底图移除对应的整条前肢，再露出胸下的绒毛。只在坐姿下建立。
# 下面标记肩外缘、双爪分界、肩外缘、腹毛起点、下沿，均为原画的相对坐标。
const BIB_BOUNDS:=[
	[.094,.278,.478,.658,.959],
	[.132,.378,.592,.740,.950],
	[.219,.401,.584,.796,.940],
	[.141,.366,.567,.667,.961],
	[.121,.352,.557,.662,.957]
]
var chest_points:=PackedVector2Array()
var chest_uv:=PackedVector2Array()
var chest_color:=PackedColorArray()
var chest_idx:=PackedInt32Array()
var cut:=[PackedColorArray(),PackedColorArray(),PackedColorArray(),PackedColorArray()]
var detached:=0

# 起落爪的最初两三个像素，用每只腕的独立权重交接底图。离地后原前腿必须整条剔除。
func _fur_mask() -> PackedColorArray:
	if detached==0 or (limb_blend.x in [.0,1.] and limb_blend.y in [.0,1.]):return cut[detached]
	var fur:PackedColorArray=cut[0].duplicate()
	for i in fur.size():
		var a:=lerpf(1.,cut[1][i].a,limb_blend.x)
		var b:=lerpf(cut[2][i].a,cut[3][i].a,limb_blend.x)
		fur[i].a=lerpf(a,b,limb_blend.y)
	return fur


func _split_chest(region:Rect2,texture:Texture2D) -> void:
	var limits:Array=BIB_BOUNDS[style]
	var limb:Array=LIMBS[style]
	var mid:float=limits[1]
	var top:float=limits[3]
	for key in 4:
		var mask:=PackedColorArray()
		mask.resize(rest.size())
		for i in rest.size():
			var q:=rest[i]/size
			var gap:=smoothstep(.765,.956,q.y)
			var l:=lerpf(limits[0]+.006,limb[0]-.010,gap)
			if style in [3,4]:l-=.074*smoothstep(.862,.951,q.y)
			var r:=lerpf(limits[2]+.012,limb[2]+.022,gap)
			var lift:=smoothstep(top,top+(.026 if style==2 else .088),q.y)
			var x0:=l if key&1 else mid-.005
			var x1:=r if key&2 else mid+.005
			var feather:=.021*(1.-gap) if style!=2 else .0
			var core:=smoothstep(x0-.025-feather,x0+.008,q.x)*(1.-smoothstep(x1-.008,x1+.025+feather,q.x))
			var amount:=0. if key==0 else lift*core
			mask[i]=Color(1.,1.,1.,1.-amount)
		cut[key]=mask
	# 只取同一只猫的胸毛，按后腿之间真实可见的范围铺在身体后层。下沿略向上收。
	chest_points.clear()
	chest_uv.clear()
	chest_color.clear()
	chest_idx=_cells(17,29)
	for k in 17:
		var v:=k/16.
		for j in 29:
			var u:=j/28.
			var left:float=[.008,.056,.144,.038,.029][style]
			var right:float=[.61,.701,.67,.684,.673][style]
			var x:=lerpf(left,right,u)
			x+=(.095*(1.-smoothstep(.0,.38,v))+.027*v*v)*(1.-smoothstep(.0,.26,u))
			var flank:=absf(2.*u-1.)
			var border:=float(limits[4])+.014-.032*flank*flank
			var left_slope:=smoothstep(.0,.21,u)
			border-= (.066 if style==0 else .053)*(1.-left_slope)
			if style==2:border+=.007-.022*smoothstep(.75,1.,u)
			if style!=2:border+=.0034*sin(u*46.)+.002*sin(u*73.)
			if style==0:border-=.012*(1.-smoothstep(.11,.28,u))
			var y:=lerpf(top-.036,border,v)
			var q:=Vector2(x,y)
			chest_points.append((q+Shape.seated(style,0,q))*size)
			var fur:=Vector2(mid+(u-.5)*.346+(v-.5)*.037,lerpf(.411,.641,v))
			if style==2:fur=Vector2(.428+.114*(u-.5),.665+.07*v)
			var dark:=smoothstep(.10,1.,v)
			var shade:=1.-dark*.201-.024*sin(PI*u)
			var a:float=(1.-smoothstep(.941,1.,v))*smoothstep(.0,.117,v)*smoothstep(.0,.046,u)
			var c:=Color(shade+.031*dark,shade-.034*dark,shade-.067*dark,a)
			if style==2:
				c=Color("f2ddcb").lerp(Color("c49e88"),v)
				if k==15:c=Color("784636")
				if k==16:c=Color("492c25")
			chest_color.append(c)
			chest_uv.append((region.position+fur*region.size)/texture.get_size())

func _undercoat(c:CanvasItem,texture:Texture2D,pos:Vector2,sc:float) -> void:
	if detached==0:return
	c.draw_set_transform(pos*sc,0.,Vector2.ONE*sc)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),chest_idx,chest_points,chest_color,chest_uv,PackedInt32Array(),PackedFloat32Array(),texture.get_rid())
	c.draw_set_transform(Vector2.ZERO)

func _arm_setup(region:Rect2, texture:Texture2D) -> void:
	body_uv=uv.duplicate()
	limb_blend=Vector2.ZERO
	detached=0
	if style==2 and pose==0:
		bib.resize(rest.size())
		for i in rest.size():
			var p:=rest[i]/size
			var x:=absf(p.x-.40)
			var edge:=.801-.039*smoothstep(.024,.155,x)
			bib[i]=Color(1.,1.,1.,(1.-smoothstep(edge-.016,edge+.011,p.y))*smoothstep(.678,.71,p.y))
	if pose!=0: return
	_split_chest(region,texture)
	var l:Array=LIMBS[style]
	for side in 2:
		var xc:float=(l[side]+l[side+1])*.5
		var width:float=(l[side+1]-l[side])*.5
		var s:=1.0 if side==0 else -1.0
		var y0:float=l[3]
		var y1:float=l[4]
		elbows[side]=Vector2(xc-s*.02,y0+.03)*size
		wrist[side]=Vector2(xc,y1-.042)*size
		var a:=PackedVector2Array()
		var tex:=PackedVector2Array()
		var alpha:=PackedColorArray()
		var faces:=PackedInt32Array()
		var radius:=[1.01,1.02,.94,.85,.76,.73,.87,.968,.91,.70,.36,.041]
		var depth:=[.0,.102,.235,.372,.50,.61,.72,.826,.902,.956,.99,1.]
		if style==2:
			radius=[1.02,1.01,1,.951,.898,.847,.90,.972,.93,.72,.48,.08]
		for r in radius.size():
			var v:float=depth[r]
			var x:float=xc-s*.021*(1.0-v)*(1 if style!=2 else .24)
			var y:=lerpf(y0,y1,v)
			for col in 7:
				var u:float=[-1,-.87,-.53,.0,.53,.87,1][col]
				var q:=Vector2(x+width*radius[r]*u,y)
				a.append(q*size)
				tex.append((region.position+q*region.size)/texture.get_size())
				var rim:=smoothstep(.53,1,absf(u))
				var shade:=1-.16*rim-.062*smoothstep(.907,.99,v)
				var opacity:=smoothstep(.0,.30,v)*(1-.84*smoothstep(.86,1,absf(u)))
				alpha.append(Color(shade,shade,shade,opacity))
				if col>0 and r>0:
					var k:=a.size()-1
					faces.append_array(PackedInt32Array([k-8,k-7,k,k-8,k,k-1]))
		arm_layer[side]={"pos":a,"uv":tex,"color":alpha,"faces":faces}

		# 掌心纹理在腕部和躯干相接处自然淡入，外轮廓直接采用原图透明边。
		var uv2:=PackedVector2Array()
		var colors:=PackedColorArray()
		var record:Array=MITT[style]
		var along:Vector2=record[1]
		var normal:=Vector2(along.y,-along.x).normalized()
		for row in 21:
			var v:=1.16-1.53*row/20.
			for col in 11:
				var u:float=(col-5)/5.
				var sample:Vector2=record[0]+along*v+normal*u*float(record[2])*1.34
				uv2.append(sample/1254.)
				var opacity:float=(1.-smoothstep(.66,1.145,v))*smoothstep(-.349,-.205,v)*(1.-smoothstep(.73,1.,absf(u)))
				colors.append(Color(1,1,1,opacity))
		arm_layer[side].merge({"in_uv":uv2,"in_colors":colors,"in_idx":_cells(21,11)})

func _cells(rows:int,cols:int) -> PackedInt32Array:
	var idx:=PackedInt32Array()
	for i in range(1,rows):
		for j in range(1,cols):
			var k:=i*cols+j
			idx.append_array(PackedInt32Array([k-cols-1,k-cols,k,k-cols-1,k,k-1]))
	return idx

# 肘至腕的二次曲线跟着上臂，腕部略微滞后。爪尖和掌纹共用末端切线。
func _tangent(side:int,t:float) -> Vector2:
	var a:Vector2=limb_base[side]
	var b:Vector2=limb_end[side]
	var u:=clampf(t,.0,1.)
	var d:Vector2=(b-a)+limb_bend[side]*(2.-4.*u)
	var tangent:=d.normalized().rotated(wrist_curl[side]*smoothstep(.37,1.,u))
	return tangent

func _curve(side:int,t:float,w:float,facing:float) -> Vector2:
	var s:Vector2=limb_base[side]
	var e:Vector2=limb_end[side]
	var u:=clampf(t,0.,1.)
	var p:Vector2=s.lerp(e,u)+limb_bend[side]*(2.*u*(1.-u))
	var d:=_tangent(side,u)
	if t!=u:
		p+=d*(t-u)*minf(s.distance_to(e)+greeting[side]*12.,wrist[side].distance_to(elbows[side]))
	var n:=Vector2(d.y,-d.x)
	return p+n*w*facing

# 短腿版的手臂位于胸毛边缘。掌背随腕部转向，不将胸毛描边再次贴在前臂中段。
func _plush_arm(c:CanvasItem,side:int,pos:Vector2,sc:float) -> void:
	var e:Vector2=limb_end[side]
	var direction:=_tangent(side,1.)
	var n:=Vector2(direction.y,-direction.x)
	var tip:=e+direction*.4
	var shape:=PackedVector2Array()
	var rim:=PackedVector2Array()
	for k in 11:
		var t:=k*.1
		var width:=lerpf(7.6,7.05,t)+1.3*smoothstep(.67,.94,t)+1.18*greeting[side]*sin(PI*t)
		var l:=_curve(side,t,width,-1.)
		var r:=_curve(side,t,width,1.)
		shape.append_array(PackedVector2Array([l,r]))
		rim.append(l)
	for k in range(1,15):
		var t:=k*PI/15.
		var d:=direction*6.1*sin(t)
		var l:=tip-n*8.35*cos(t)+d
		if k<8:shape.append_array(PackedVector2Array([l,tip+n*8.35*cos(t)+d]))
		rim.append(l)
	for k in range(10,-1,-1):rim.append(shape[2*k+1])
	c.draw_set_transform(pos*sc,0.,Vector2.ONE*sc)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),_cells(18,2),shape,PackedColorArray([Color("fff3e7")]))
	c.draw_polyline(rim,Color("563428"),1.32,true)
	var turn:=pad_show[side]
	var pad_color:=Color("ed9b8b")
	pad_color.a=smoothstep(.06,.69,turn)
	var spread:=.34+.66*turn
	var roll:=(-1. if side==0 else 1.)*2.8*(1.-turn)
	for j in [-1.,1.]:
		var toe:Vector2=tip+n*(j*2.94)
		c.draw_line(toe+direction*2.8,toe+direction*5.36,Color(.71,.52,.44,.82*(1.-pad_color.a)),.77,true)
	if turn>.002:
		var toe_base:Vector2=tip+n*roll-direction*(1.-turn)
		c.draw_circle(toe_base-direction*2.1,pad_color.a*.44+2.28*spread,pad_color,true,-1.,true)
		for j in [-1.5,-.5,.5,1.5]:
			c.draw_circle(toe_base+direction*(3.34-1.21*j*j)+n*(spread*3.35*j),1.46*spread,pad_color,true,-1.,true)
	c.draw_set_transform(Vector2.ZERO)

func draw_arms(c:CanvasItem,texture:Texture2D,pos:Vector2,sc:float) -> void:
	if pose!=0:return
	for side in 2:
		if not (detached & (1<<side)):continue
		var layer:Dictionary=arm_layer[side]
		var col:PackedColorArray=layer.color.duplicate()
		var verts:PackedVector2Array=layer.pos.duplicate()
		var mix:=pad_show[side] if paw_art!=null else 0.
		var sign_x:=1. if side==0 else -1.
		if keys.blend>.0001 and (not keys.using_mouse or side==1):
			var mid:=Vector2((wrist[0].x+wrist[1].x)*.5,size.y)
			keys.place(verts,col,side,style,limb_base[side],mid,layer,pos,sc)
			if limb_blend[side]<1.:
				for v in col.size():col[v].a*=limb_blend[side]
			keys.shade(c,side,style,mid,verts,pos,sc)
			if style==2:continue
			RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),layer.faces,verts,col,layer.uv,PackedInt32Array(),PackedFloat32Array(),texture.get_rid())
			keys.toes(c,style,side,mid,pos,sc)
			continue
		# 两种纹理沿同一条腕线交接。掌心向外时，原来爪背的末端同步卷到背面。
		if style==2:
			_plush_arm(c,side,pos,sc)
		else:
			var scale_width:=1.+lift_body[side]*.212+.21*greeting[side]+.10*bloom[side]
			for i in verts.size():
				var t:float=(verts[i].y-elbows[side].y)/(wrist[side].y-elbows[side].y)
				var x:float=verts[i].x-lerpf(elbows[side].x,wrist[side].x,t)
				var edge:=smoothstep(.42,.84,t)
				if greeting[side]>.001:
					# 上臂向前时，掌背保持原来宽度。末端按圆弧收口，避免掌背被挤成尖角。
					var dist:=maxf(12.,(limb_end[side]-limb_base[side]).length())
					var u:float=[-1,-.87,-.53,0.,.53,.87,1][i%7]
					var shape:float=[.96,.98,1.,.97,.945,.928,.97,1.,.92,.73,.40,.04][i/7]
					var wide:float=[10.18,12.6,8.7,10.05,10.5][style]*(1.+.106*greeting[side]+.068*bloom[side])
					var weight:=smoothstep(.007,.242,greeting[side])
					x=lerpf(x,u*shape*wide/scale_width,weight)
					col[i].a=lerpf(col[i].a,smoothstep(-.19,.27,t)*(1.-.79*smoothstep(.824,1.,absf(u))),weight)
					if i/7>=6:
						var p:float=[.0,.0,.0,.0,.0,.0,-.29,-.04,.31,.56,.73,.84][i/7]
						t=lerpf(t,1.+p*wide/dist,weight)
					if i/7>=6:edge=maxf(.84,edge)
				col[i].a*=limb_blend[side]*(1.-smoothstep(.17,.76,mix)*edge)
				verts[i]=(pos+_curve(side,t,x*scale_width,1.))*sc
			RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),layer.faces,verts,col,layer.uv,PackedInt32Array(),PackedFloat32Array(),texture.get_rid())
		if mix>.001 and style!=2:
			var axis:Vector2=limb_end[side]-limb_base[side]
			var reach:float=[41.,40.,24.6,42.,41.][style]
			var span:float=[10.5,12.45,8.2,10.7,10.35][style]
			var mesh:=PackedVector2Array()
			var colors:PackedColorArray=layer.in_colors.duplicate()
			var ratio:=reach/maxf(axis.length(),15.)
			var salute:=greeting[side]
			var projection:=smoothstep(.25,.575,salute)
			var fingers:=Vector2.DOWN.rotated(palm_dir[side])
			var normal:=Vector2(fingers.y,-fingers.x)
			var palm:Vector2=limb_end[side]
			var diameter:float=[11.75,14.32,9.,12.73,12.2][style]
			var sleeve:=reach*.965
			for i in colors.size():
				var y:=1.16-1.53*floorf(i/11.)/20.
				var x:float=(i%11-5)/5.
				var w:float=span*x*1.34*(1.-.185*(1.-mix)*(1.-smoothstep(.08,.51,y)))
				var t:=1.-y*ratio/(1.+(ratio-1.)*maxf(0.,y))
				var p:=_curve(side,t,w,-sign_x)
				if y<0.:
					p=_curve(side,1.,w,-sign_x)-_tangent(side,1.)*y*reach*(.75+.25*mix)
				if salute>.0:
					var axis_offset:=diameter*1.34*x*(-sign_x)
					var center:Vector2=palm-fingers*y*(reach*.96 if y<0. else sleeve)
					var curved:=center+normal*axis_offset
					if y>0.:
						var base:=_curve(side,clampf(1.-y,.0,1.),axis_offset,1.)
						curved=curved.lerp(base,smoothstep(.18,.83,y))
					p=p.lerp(curved,projection)
				var fade:float=1.-smoothstep(.27,.719,y)
				colors[i].a*=smoothstep(.0,.54,mix)*fade
				mesh.append((pos+p)*sc)
			RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),layer.in_idx,mesh,colors,layer.in_uv,PackedInt32Array(),PackedFloat32Array(),paw_art.get_rid())

	# 绘回短腿版胸前原有的毛簇，让肩膀从胸毛下面抬起。
	if style==2 and detached!=0:
		var ruff:=bib
		# 胸毛只挡住肩根。前爪经过胸前时，腕部在胸毛前方。
		if lift_body.x>.05 or lift_body.y>.05:
			ruff=bib.duplicate()
			for k in bib.size():
				if bib[k].a<=.001:continue
				for side in 2:
					if not (detached & (1<<side)) or lift_body[side]<.05:continue
					var distance:float=points[k].distance_to((pos+limb_end[side])*sc)/sc
					ruff[k].a*=1.-(1.-smoothstep(10.,18.,distance))*smoothstep(.02,.24,lift_body[side])
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),triangles,points,ruff,body_uv,PackedInt32Array(),PackedFloat32Array(),texture.get_rid())

func _turn(pivot:Vector2, angle:float, offset:Vector2) -> Transform2D:
	return Transform2D(angle,pivot+offset-pivot.rotated(angle))

# 所有旋转围绕解剖关节。躯干移重心，腕部在接触时反解到道具坐标。
func draw(c:CanvasItem, texture:Texture2D, pos:Vector2, scale:float, b, toy, hand:Vector2) -> void:
	keys=b.board
	keys.shift=-4.1 if style==2 else 0.
	var moving:bool=toy.mode!=0
	var breathe:Vector2=b.lean
	var shift:Vector2=b.face
	var neck_angle:float=b.neck
	var recoil:=0.0
	var carry:=Vector2.ZERO
	var paw_turn:=Transform2D.IDENTITY
	var elbow:=Vector2.ZERO
	if moving:
		var a:float=toy.preparation()
		var follow:float=clampf(toy.strike/.34,0,1)
		recoil=sin(PI*follow)
		breathe=Vector2(-6*a+3.2*recoil, -b.breath*1.26+3.5*a-2.7*recoil)
		shift=Vector2(b.look.x*3.2,b.look.y*5.3)
		neck_angle=b.look.y*(-.141)+b.look.x*.08
		if reach:
			neck_angle=-.319*b.look.y-.032*b.look.x
			shift+=Vector2(1.25*b.look.x,2.7*b.look.y)
		elbow=size*(Vector2(.209,.358) if reach else Vector2(.263,.768))
		var angle:float=(.046 if low else -.38)*(1-a)
		var endpoint:Vector2=elbow+(pad-elbow).rotated(angle)+breathe+(Vector2(5,1.8) if low else Vector2(9,-3))*(1-a)
		if reach:
			endpoint+=Vector2(b.look.x*4.3,b.look.y*5.2)
		var target:Vector2=hand-pos
		var influence:float=a*(1.-smoothstep(19.,65.,target.distance_to(pad)))
		if toy.strike>0:
			influence=smoothstep(.05,.85,follow)
		endpoint=endpoint.lerp(target,influence)
		# 前臂逆解。爪垫锁在目标上，其余偏差由肘肩分担，避免整身平移。
		var final_angle:float=clampf((pad-elbow).angle_to(endpoint-elbow),-.83,.76)
		paw_turn=_turn(elbow,final_angle,endpoint-elbow-(pad-elbow).rotated(final_angle))
		paw_error=(paw_turn*pad-target).length()
		# 手腕向面部收得太近时，肩和颈部一起让开，避免下巴与腕部的网格折叠。
		var delta:=endpoint-pad-breathe
		if low:
			carry=Vector2(.50*maxf(0.,delta.x-3.),.62*minf(0.,delta.y+4.))
		elif reach:
			carry=Vector2(.47*maxf(0.,delta.x-4.),.47*maxf(0.,delta.y-3.))
	elif pose!=0:
		breathe=Vector2(.4*b.lean.x,-b.breath*1.72)
		shift=Vector2.ZERO
		neck_angle=0
	if pose==3 and b.food>0:
		neck_angle=.09-b.nod*.183+b.chew*.021
		shift=Vector2(-2.9,-5.2)*b.nod+Vector2(1.5,4.8)*b.nod*b.nod
		shift.y+=b.nod*4.1-b.chew*1.25
		breathe.y*=.48
	var response:Vector4=b.voice_motion
	var jaw:=response.x if lips.awake else .0
	if style==2 and pose==0:
		# 短腿版头身接缝很窄，顺着肩线缩小歪头角度，给绒尾留出空间。
		neck_angle=clampf(neck_angle,-.23,.157)
		shift.y-=maxf(0.,neck_angle)*16.
	var effort:=1. if pose==0 else (.28 if pose==3 else .53)
	shift+=Vector2(1.6*response.z,-4.15*jaw-1.64*response.y+.92*response.w)*effort
	neck_angle+=(.043*jaw-.058*response.z+.031*response.w)*effort
	skull=_turn(head_joint,neck_angle,shift)
	# 趴伏时尾巴悬空可以向两边甩，坐着、抬爪时尾尖只能抬离地面。
	var flick:float=b.tail if low or pose==3 else maxf(0,.47+.64*b.tail)
	if style==2 and pose==0:flick=minf(flick,1.2)
	var tip:=_turn(tail_joint,(.157 if low else -.157)*flick,Vector2(0,-absf(flick)*1.6))
	var left_ear:=_turn(ear_joint[0],-.27*b.flutter.x,Vector2.ZERO)
	var right_ear:=_turn(ear_joint[1],.29*b.flutter.y,Vector2.ZERO)
	detached=0
	if pose==0:
		for j in 2:
			var reach:float=b.reaching[j]
			var rise:float=b.lift[j]
			var side:float=1. if j==0 else -1.
			var wash:float=b.wash if j==0 else 0.
			greeting[j]=0.
			bloom[j]=0.

			var wave:float=rise if b.salute<.91 and b.typing<.01 and b.light<.01 and b.knead<.01 else 0.
			wave=clampf(wave,0.,1.)
			var root:Vector2=elbows[j]+breathe*.58
			var target:Vector2=wrist[j]
			var bend:=0.
			var curl:=0.
			var turn:=0.
			var tiny:=style==2
			var width:float=[1.,1.02,.81,.99,.956][style]
			if reach>.0001:
				var arc:=sin(reach*PI)
				var push:float=b.reach_phase.x
				var press:float=b.reach_phase.y
				var outward:=32.*reach+5.3*arc-2.5*push+4.*press
				root+=Vector2(-side*(6.8*reach+2.6*push),-8.4*reach-1.55*push)
				target+=Vector2(-side*width*outward,-(20. if tiny else 26.)*reach-6.2*arc-6.4*push+4.9*press)
				bend=5.15*reach+2.7*arc+2.68*push-1.1*press
				curl=.265*reach+.17*push-.136*press
				turn=smoothstep(.18,.60,reach)*(.94+.06*push-.13*press)
			elif wash>.001:
				# 擦脸时向上经过耳下，回程贴向腮边，肘部随胸毛小幅上下移动。
				var scrub:float=b.scrub
				var rolling:float=b.scrub_turn
				var rim:float=[-10.,-11.,-8.,-10.,-10.][style]
				var contact:Vector2=skull*eye_centers[0]+breathe+Vector2(rim-4.2*scrub+2.8*rolling,12.3+12.*scrub)
				root+=Vector2(-1.65-2.3*rolling,-16.4+3.2*scrub-1.81*rolling)*wash
				target=target.lerp(contact,wash)+Vector2(-side*(20.+3.*rolling),-1.)*sin(wash*PI)
				bend=(6.3+2.*rolling-1.5*scrub)*wash
				curl=(.22-.23*rolling)*wash
			elif wave>.0001:
				var phase:float=b.salute
				var up:=1.-smoothstep(.435,.667,phase)
				var fold:=sin(PI*wave)
				var squeeze:=smoothstep(.265,.43,phase)*(1.-smoothstep(.454,.611,phase))
				var accent:=sin((phase-.342)*TAU*2.47)
				var lead:=smoothstep(.025,.928,wave)
				# 肩、腕、掌宽分别用五份原画的体态标定。Q 版手腕不能越过下巴。
				var height:float=[57.,50.,34.,59.,53.][style]
				var out:float=[25.5,26.,18.2,26.,24.5][style]
				var press:float=[1.,.934,.978][b.wave_style]
				var roll:=smoothstep(.174,.784,wave)
				greeting[j]=wave
				bloom[j]=fold
				var drift:float=(.83+up*.17)*fold
				var beckon:float=(4.35*accent-1.46*squeeze)*wave*wave
				var outward:float=(out+(2.4 if j==0 else -1.2)-beckon)*wave+(11.8 if not tiny else 8.6)*drift
				target+=Vector2(-side*outward,-height*press*wave-(1.9*accent+1.35*squeeze)*wave+fold*(up*4.5-2.9))
				root+=Vector2(-side*(1.4*lead+2.4*drift),-(5. if tiny else 6.8)*lead-1.5*fold)
				bend=(3.3 if tiny else 5.6)*lead+4.2*fold
				curl=.22*lead+.16*drift
				turn=smoothstep(.31,.82,wave)*(.957+.043*accent)
				palm_dir[j]=side*(1.34+.90*roll+.18*squeeze+.13*accent)
			else:
				var lift:float=minf(1.,rise*3.3)
				var paw_swing:float=b.knead_swing*side
				var path:float=lift*(1.-lift)
				var sweep:float=3.*rise+(5.9*path+2.7*paw_swing)*b.knead
				# 光点经过中线时，惯性只作用在抬起的那一爪上。
				if lift>.0:sweep+=10.7*lift*b.light+7.1*b.light_turn
				target+=Vector2(-side*sweep,-(24. if tiny else 32.)*rise)
				target+=Vector2(-side*6,1)*b.stretch
				root+=Vector2(-side*1.64*lift,-rise*6.4+b.knead_swing*side*1.2)
				bend=2.39*lift+1.6*b.stretch
				curl=.19*lift
			if tiny:
				var lift_k:=smoothstep(.05,8.,target.distance_to(wrist[j]))
				root.y-=4.1*lift_k
				root.x+=side*4.2*lift_k
			limb_base[j]=root
			# 手腕从下向上翻转时留出关节弧度，避免擦脸动作把整个掌背挤到一个点。
			if wash>.0:
				var gap:=target.distance_to(root)
				target.x-=(1.-smoothstep(9.,26.,gap))*10.5*wash
			limb_end[j]=target
			var axis:=target-root
			var length:=axis.length()
			var normal:=Vector2(axis.y,-axis.x).normalized()
			# 正面看到的前臂在屈起时会缩短。根据腕宽限制横截面转角，避免内侧翻折。
			var span:=maxf(length,1.)
			var radius:float=[14.5,16.9,8.7,14.6,14.2][style]
			var pressure:float=(4.*absf(bend)/span+2.39*absf(curl))*radius/span
			var gain:=1./sqrt(1.+pressure*pressure*1.11)
			limb_bend[j]=normal*side*bend*gain
			wrist_curl[j]=side*curl*gain
			var device:bool=keys.blend>.0001 and (not keys.using_mouse or j==1)
			var travel:=maxf(target.distance_to(wrist[j]),root.distance_to(elbows[j]+breathe*.58))
			var reveal:=smoothstep(.26,2.74,travel)
			if device:reveal=maxf(reveal,smoothstep(.0001,.112,keys.blend))
			limb_blend[j]=reveal
			if reveal>.0:detached|=1<<j
			pad_show[j]=turn
			lift_body[j]=clampf(maxf(wash,wave)+b.knead*.46+b.stretch*.28+rise*.33+reach*1.52,0,1)
	for i in rest.size():
		var v:=rest[i]
		var p:=v+breathe*spine[i]
		if weights[i]>0:
			var face:=v
			if ears[i].x>0:face=face.lerp(left_ear*v,ears[i].x)
			if ears[i].y>0:face=face.lerp(right_ear*v,ears[i].y)
			if pose==0:
				if b.traits.x!=0:face+=lips.cheeks[i]*(.30 if b.traits.x==1 else .75)*b.ease*(1.-.77*jaw)
				if iris[i]>0:face+=b.eyes*iris[i]*(1.-smoothstep(.0,.79,b.eyelid))
			p=p.lerp(skull*face+breathe*spine[i],weights[i])
		if tips[i]>0: p=p.lerp(tip*v,tips[i])
		if moving and carry!=Vector2.ZERO:
			var q:=v/size
			var weight:=1.-smoothstep(.158,.62,q.x)
			if reach:weight*=1.-smoothstep(.41,.88,q.y)
			p+=carry*weight
		if moving and arms[i].x>0:
			p=p.lerp(paw_turn*v,arms[i].x)
		if pose==0:
			if keys.blend>.0:
				var y:=v.y/size.y
				var front:float=smoothstep(.513,.642,y)*(1.-smoothstep(.665,.889,y))
				p.y+=front*(4.24 if style!=2 else 2.7)*keys.blend*(.58 if keys.using_mouse else 1.)
		if jaw>.035:p+=lips.offset[i]*jaw
		points[i]=(pos+p+contour_offset[i])*scale
	if pose==0:_undercoat(c,texture,pos,scale)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),triangles,points,_fur_mask() if pose==0 else tint,uv,PackedInt32Array(),PackedFloat32Array(),texture.get_rid())
	if jaw>.035 and not moving and not (pose==3 and b.food>0):lips.draw(c,points,rest,scale,jaw)
	if pose==0 and b.warmth>.05 and b.traits.y==1 and b.eyelid<.26 and style in [0,3,4]:
		# 在原有高光上提一点亮度，不改变眼睛、鼻尖和嘴线的轮廓。
		var intensity:float=b.warmth*(1.-smoothstep(.045,.26,b.eyelid))
		for j in 2:
			var glint:Vector2=eye_centers[j]+radii[j]*Vector2(.015,-.34)+b.eyes*radii[j].x*.164
			var center:Vector2=(pos+skull*glint+breathe)*scale
			c.draw_circle(center,scale*radii[j].x*.161,Color(1.,.981,.93,intensity*.51),true,-1.,true)
	if pose==0 and b.eyelid>.013: _lids(c,pos,scale,b,breathe)
	c.draw_set_transform(Vector2.ZERO)

func _lids(c:CanvasItem,pos:Vector2,sc:float,b,movement:Vector2) -> void:
	var metrics:Array=EYES[style]
	var closed:float=smoothstep(.075,1.,b.eyelid)
	if closed<.007:return
	var fade:=smoothstep(.01,.24,closed)
	for i in 2:
		var center:Vector2=pos+skull*eye_centers[i]+movement
		var r:Vector2=radii[i]*(1.025 if style in [1,2] else 1.073)
		c.draw_set_transform(center*sc,metrics[2]+skull.get_rotation(),Vector2.ONE*sc)
		var fill:=Color(metrics[3])
		var arch:float=clampf(b.snuggle+.74*b.voice_motion.y,0.,1.)
		var lash:=PackedVector2Array()
		# 眼缘由毛色过渡进暗部。轻眯时不给整圈眼眶画线。
		for side in [-1.,1.]:
			var pt:=PackedVector2Array()
			var col:=PackedColorArray()
			for j in 29:
				var u:=float(j)/14.-1.
				var v:=sqrt(maxf(0,1-u*u))
				var line:=lerpf(.10,-.304,arch)*(1-u*u)
				var inner:=lerpf(v*side,line,closed)
				var edge:=Vector2(u*r.x,v*side*r.y)
				var at:=Vector2(u*r.x,inner*r.y)
				if side<0:lash.append(at)
				var alpha:=fade*(1.-.16*smoothstep(.895,1.,absf(u)))
				var outer:=fill.lerp(Color("885e4d"),.32 if side>0 else .11)
				pt.append_array(PackedVector2Array([edge+Vector2(u*1.28,side*v)*r*.193,edge,edge.lerp(at,.58),at]))
				col.append_array(PackedColorArray([Color(outer,0.),Color(outer,alpha),Color(fill,alpha),Color(fill.darkened(.3),alpha)]))
			RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),_cells(29,4),pt,col)
		if closed>.1:
			var ink:=Color("231411")
			ink.a=smoothstep(.1,.57,closed)
			c.draw_polyline(lash,ink,maxf(1.,r.x*.119),true)

# 接触区复用已变形网格及原画的逐像素透明度，只恢复相交处的前爪和头部。
# 抓轮本体在更远的一层，火花最后绘制。肥皂泡保留透光。
var z_mask:=PackedColorArray()
var z_topology:=PackedFloat32Array()
var z_mode:=-1
var z_size:=Vector2.ZERO
var z_style:=-1
func in_front(c:CanvasItem,texture:Texture2D,toys,sc:float) -> void:
	if not (reach or low):return
	if z_mode!=pose or z_style!=style or z_size!=size or z_mask.size()!=points.size():
		z_size=size
		z_mode=pose
		z_style=style
		z_mask.resize(points.size())
		z_topology.resize(points.size())
		for i in rest.size():
			var p:Vector2=rest[i]/size
			var paw:=smoothstep(.53,.872,arms[i].x)
			var face:=smoothstep(.53,.916,weights[i])
			if low:face*=1.-smoothstep(.654,.785,p.y)
			if reach:face*=smoothstep(.156,.265,p.x)
			z_topology[i]=maxf(paw,face)
	var radius:float=[0.,25.,16.,0.,20.,19.,36.,24.][toys.mode]
	var fade:=.68 if toys.mode==toys.BUBBLE else 1.
	for i in points.size():
		var dist:=points[i].distance_to(toys.prop*sc)/sc
		var near_prop:=1.-smoothstep(radius+2.,radius+10.,dist)
		if toys.mode==toys.STRING or toys.mode==toys.SPRING:near_prop=1.
		z_mask[i]=Color(1,1,1,near_prop*z_topology[i]*fade)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),triangles,points,z_mask,uv,PackedInt32Array(),PackedFloat32Array(),texture.get_rid())
