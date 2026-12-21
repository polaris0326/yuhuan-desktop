extends RefCounted

# 五张站姿原画的落脚标定（以脚底中心为原点，面朝左）。
# 两前腿分界、胸腹分界、两后腿分界、尾根、腕部上沿、步长、抬爪高度。
const LIMBS:=[
	[-32.,-6.,31.,53.,-28.,53.,8.3],
	[-28.,0.,28.,52.,-23.,44.,6.5],
	[-36.,-12.,8.,30.,-17.,33.,4.5],
	[-38.,-6.,24.,43.,-31.,55.,9.],
	[-29.,0.,30.,52.,-20.,44.,6.5]
]
# 两眼和半径的标定沿用站姿的脚底坐标，眼睑、耳根和尾根分别绑定。
const GAZE:=[
	[Vector2(-42,-84),Vector2(-50,-88),3.9,3.2],
	[Vector2(-41,-78),Vector2(-50,-83),6.4,5.8],
	[Vector2(-41,-68),Vector2(-56,-76),8.6,7.6],
	[Vector2(-45,-85),Vector2(-55,-90),3.7,3.4],
	[Vector2(-44,-80),Vector2(-51,-84),4.,3.7]
]
var unit:=60.
var neck_joint:=Vector2.ZERO
var eyes:=PackedVector2Array()
var radius:=Vector2.ZERO
var offsets:=PackedVector4Array()
var head_angle:=.0
var pivot_tail:=Vector2.ZERO
var ear_twist:=Vector2.ZERO
var tip_wave:=0.
var blink:=0.
var turn_step:=0.
var turn_in:=0.
var pivot_back:=0.
var tucked:=0.
var draw_head:=0.
var draw_body:=0.
var sniff:=.0
var ink:=PackedColorArray()
var seam:=PackedFloat32Array()
var pupil:=.0
var skin:=0

var height:=9.
var tex:Texture2D
var base:=PackedVector2Array()
var uv:=PackedVector2Array()
var tris:=PackedInt32Array()
var fixed:=PackedVector2Array()
var weights:=PackedVector4Array()
var knee:=PackedFloat32Array()
var flex:=PackedFloat32Array()
var clearance:=0.
var leg:=PackedInt32Array()
var points:=PackedVector2Array()
var contour:=PackedVector2Array()
var paw_marks:=PackedVector2Array()
var pads:=PackedVector2Array()
var neck:=Vector2.ZERO
var chest:=Vector2.ZERO
var hip:=Vector2.ZERO
var tail:=Vector2.ZERO
var curl:=0.
var angle:=0.
var squash:=0.
var scale_x:=1.

func bind(coat) -> void:
	var rule:Array=LIMBS[coat.style]
	unit=rule[5]
	height=rule[6]
	base.clear()
	uv.clear()
	tris.clear()
	weights.clear()
	knee.clear()
	flex.clear()
	clearance=(absf(rule[4])+9.)*.406
	leg.clear()
	fixed.clear()
	contour.clear()
	paw_marks.clear()
	tex=coat.texture(10)
	var zoom:float=coat.zoom(10)*1.036
	var r:Rect2=coat.rect(10)
	var pivot:Vector2=coat.pivot(10)
	var lo:Vector2=(r.position-pivot)*zoom
	var hi:Vector2=(r.end-pivot)*zoom
	skin=coat.style
	var face:Array=GAZE[skin]
	eyes=PackedVector2Array([face[0],face[1]])
	radius=Vector2(face[2],face[3])
	neck_joint=eyes[0]+Vector2(7.,15.)
	pivot_tail=Vector2(rule[3]-4.,[-40.,-49.,-43.,-44.,-47.][skin])
	seam.clear()
	offsets.clear()
	var eye:=eyes[0]
	var divs:=[lo.x,rule[0],rule[1],rule[2],rule[3],hi.x]
	var feet:=[0,2,1,3,4]
	var faces:=[[],[],[],[],[]]
	var ys:=PackedFloat32Array()
	for row in 28:ys.append(lerpf(lo.y,hi.y,float(row)/27.))
	for e in eyes:
		for j in range(-3,4):ys.append(e.y+radius.y*j*.5)
	ys.sort()
	var ny:=ys.size()-1
	# 每条腿拥有自己的边界顶点。两条远腿先画，近腿遮住远腿，原图的腿不再单独显示。
	for k in 5:
		var front:float=divs[k]
		var end:float=divs[k+1]
		var nx:=ceili((end-front)/(2.6 if k==0 else 5.))
		var which:int=feet[k]
		for row in ny+1:
			for col in nx+1:
				var v:=Vector2(lerpf(front,end,float(col)/nx),ys[row])
				var pt:=pivot+v/zoom
				var p:Vector2=(coat.body_point(10,pt)-pivot)*zoom
				var i:=base.size()
				var a:=i-nx-1
				if row and col:faces[which].append_array([a-1,a,i,a-1,i,i-1])
				var foot:=smoothstep(rule[4],-3.,p.y) if which<4 else 0.
				if which==3:foot*=1.-smoothstep(end-4.,end+1.,p.x)
				var shoulder:=1.-smoothstep(-31.,33.,p.x)
				var head:float=(1.-smoothstep(22.,52.,p.distance_to(eye)))*(1.-foot)
				var tip:=smoothstep(rule[3]-11.,hi.x-8.,p.x)
				var hinge:=sin(PI*foot)
				weights.append(Vector4(foot,shoulder,head,tip))
				# 抬爪时保留脚掌内侧的圆弧，减弱两腿在原图交界处的直切边。
				var border:=0.
				if which in [0,1]:border=1.-smoothstep(.0,4.6,end-v.x)
				elif which in [2,3]:border=1.-smoothstep(.0,4.6,v.x-front)
				seam.append(border*smoothstep(rule[4],-2.,p.y))
				offsets.append(_face_weights(p))
				knee.append(hinge)
				var flex_w:=smoothstep(rule[4]-13.,-4.,p.y) if which<4 else .0
				if which==3:flex_w*=1.-smoothstep(end-4.,end+1.,p.x)
				flex.append(flex_w)
				base.append(p)
				uv.append(pt/Vector2(tex.get_size()))
				leg.append(which)
	# 点击区域也跟随变形后的轮廓，单独补足迈出的前后脚尖。
	for v in coat.edge(10):
		var p:Vector2=coat.outline_point(10,v)*zoom
		fixed.append(p)
		weights.append(Vector4(0.,1.-smoothstep(-31.,33.,p.x),1.-smoothstep(20.,54.,p.distance_to(eye)),smoothstep(rule[3]-11.,hi.x-8.,p.x)))
		offsets.append(_face_weights(p))
		knee.append(0.)
	if coat.style==2:paw_marks=PackedVector2Array([Vector2(-44,-4),Vector2(0,-4),Vector2(-26,-4),Vector2(17,-4)])
	else:paw_marks=PackedVector2Array([Vector2(-40,-5),Vector2(14,-5),Vector2(-24,-4),Vector2(35,-4)])
	for group in faces:tris.append_array(PackedInt32Array(group))
	points.resize(base.size())
	ink.resize(base.size())
	contour.resize(fixed.size())
	pads.resize(5)

# 着地时让脚沿与移动相反的方向移动，速度等于身体的平移速度。
# 离地后用三次曲线收回脚掌，起止速度与着地段一致。
func _pad(cycle:float) -> Vector2:
	var t:=fposmod(cycle,1.)
	var swing:=clampf((t-.54)/.46,0.,1.)
	return Vector2(unit*(t-.27-smoothstep(0.,1.,swing)),-height*sin(PI*swing)**2)

func _face_weights(p:Vector2) -> Vector4:
	var close:=0.
	var dart:=0.
	for j in eyes.size():
		var d:=p-eyes[j]
		var dist:=(d/radius).length()
		if j==1 and skin==4:continue
		if j==1 and absf(d.x)>radius.x*.77:continue
		var w:=1.-smoothstep(.83,1.82,dist)
		if w>dart:
			close=-d.y*w
			dart=w
	var ear:=smoothstep(6.,24.,eyes[0].y-p.y)*(1.-smoothstep(13.,29.,absf(p.x-eyes[0].x)))
	return Vector4(close,dart,ear,smoothstep(-8.,8.,p.x-eyes[0].x))

# 每种微动作有自己的周期，步态只驱动肩背和部分颈部，眨眼与耳朵不会跟着每一步重播。
func _pulse(t:float,period:float,offset:float,width:float) -> float:
	var v:=fposmod(t+offset,period)/width
	return smoothstep(0.,.39,v)*(1.-smoothstep(.42,1.,v))

func pose(time:float,stride:float,drive:float,turn:float,coil:float,air:float,pitch:float,look:float,where:=0.) -> void:
	var step:=stride*TAU
	var wave:=sin(step*2.-.55)*drive
	var breath:=sin(time*1.93)
	var focus:=sin(time*1.07+.6)*.56+sin(time*.41)*.44
	sniff=_pulse(time,9.72,6.4,2.34)*(1.-air)*(1.-turn)
	var listen:=_pulse(time,12.19,2.6,2.76)*(1.-sniff)
	var shift:=_pulse(time,5.23,3.95,1.6)
	blink=maxf(_pulse(time,5.97,4.22,.31),_pulse(time,8.51,4.09,.44))*(1.-air)
	blink=maxf(blink,smoothstep(.08,.29,turn)*(1.-smoothstep(.37,.67,turn)))
	pupil=(sin(time*.95)*.22+shift*.52-sniff*.57)*(1.-blink)
	var near:=_pulse(time,4.57,2.15,.51)+_pulse(time,9.14,3.37,.42)*.53
	var far:=_pulse(time,5.7,2.14,.56)+.56*_pulse(time,4.57,1.98,.51)
	ear_twist=Vector2(-3.9*far,5.4*near)+Vector2(-1.,1.)*(turn*4.1+air*1.9+listen)
	head_angle=-.058*focus-.24*sniff+.12*listen-.081*look-.04*drive+.035*wave-.13*turn
	neck=Vector2(-1.9*drive-2.3*sniff+focus*1.7+turn*4.,2.1*drive-.81*wave-1.1*breath-1.9*focus+look*2.4+sniff*7.4-listen*2.8-turn*2.)
	chest=Vector2(-.9*drive,1.13*wave+coil*10.+turn*2.2+sniff*2.4-.94*breath)
	hip=Vector2(.6*drive,-.72*wave+coil*11.5-.56*breath)
	var arc:=sin(time*1.49+.6*sin(time*.54))
	var high:=smoothstep(.1,1.,sin(time*.72-.68))
	var low:float=4. if skin in [0,3] else 12.
	tail=Vector2(-6.*high+3.2*cos(time*1.37),low*arc-16.*high-5.*drive+sin(step-.45)*drive*1.9-3.*look-12.*air)
	tip_wave=cos(time*1.68-.4)*.16-.24*high-.22*turn
	curl=turn
	turn_step=sin(PI*turn)
	turn_in=smoothstep(.05,.36,turn)*(1.-smoothstep(.40,.8,turn))
	pivot_back=smoothstep(.36,.89,turn)
	tucked=smoothstep(.4,.91,turn)
	draw_head=smoothstep(.04,.97,turn)
	draw_body=smoothstep(.08,1.,turn)
	angle=pitch
	squash=coil
	scale_x=1.+air*.05
	for i in 4:
		var front:=i%2==0
		var pad:=_pad(stride+float([.5,.72,0.,.22][i]))*drive
		pad+=Vector2((-11. if front else 9.)*air,-height*air*(1.2 if i<2 else .72))
		pad.x+=(1. if front else -1.)*coil*3.
		if turn>0.:
			var lead:=(i<2)==(where<.5)
			var ease:=smoothstep(.04,.53,turn) if lead else smoothstep(.38,.99,turn)
			pad+=Vector2(3.5 if front else -4.6,-8. if front else -5.)*sin(ease*PI)
		pads[i]=pad

func _point(p:Vector2,i:int,k:int) -> Vector2:
	var w:=weights[i]
	var bend:=knee[i]
	var leg_base:=hip.lerp(chest,w.y)
	var v:=p+leg_base*(1.-w.x)+neck*w.z+tail*w.w
	if w.z>.001:
		var f:=offsets[i]
		var delta:=p-neck_joint
		v+=w.z*(delta.rotated(head_angle)-delta)
		v.y+=f.x*blink*.97+absf(f.y)*pupil*.38
		v.x+=f.y*pupil*.96
		var twitch:=lerpf(ear_twist.x,ear_twist.y,f.w)*f.z
		v+=Vector2(twitch,.55*absf(twitch))
	if w.w>.001:
		var delta:=p-pivot_tail
		v+=w.w*(delta.rotated(tip_wave)-delta)*.68
		if skin==0 or skin==3:v.y-=smoothstep(-17.,-7.,p.y)*maxf(.0,v.y-p.y)*.49
	if k<4:
		# 肩背下沉与脚掌上抬同时发生时，屈伸从大腿分担，留出腕掌厚度。
		var dy:=pads[k].y-leg_base.y
		var lift:=maxf(-clearance,dy)
		v.y+=(leg_base.y-pads[k].y)*w.x+lift*flex[i]
	v+=pads[k]*w.x
	if k<4 and seam[i]>.0:
		var gap:=pads[k+2].x-pads[k].x if k<2 else pads[k].x-pads[k-2].x
		var roundness:=smoothstep(0.,9.,gap)*seam[i]
		v.y-=3.15*roundness*smoothstep(-9.,.0,p.y)
		v.x+=(1. if k<2 else -1.)*roundness*1.93
	if k!=4:v.x+=bend*((1. if k%2==0 else -1.)*(squash*2.6-pads[k].y*.32))
	# 贴地的腹毛、尾尖和脚趾不能被背部下沉带到平台下方。
	if v.y>p.y and p.y> -30.:
		var room:=maxf(.0,-p.y)
		v.y=lerpf(v.y,p.y+minf(v.y-p.y,.67*room),smoothstep(-30.,-13.,p.y))
	if angle!=0.:v=(v+Vector2(0,46)).rotated(angle)-Vector2(0,46)
	v.x*=scale_x
	if curl>0.:
		var bias:=lerpf(draw_body,draw_head,w.z)
		v.x=lerpf(v.x,v.x*.50,bias)
		# 回望时口鼻先朝里收，脚下先收步再转向。
		v.x+=turn_in*(w.z*maxf(.0,-p.x-38.)*.11+(.0 if k==4 else w.x*1.25))
		# 尾巴先转到背后，再从新方向出现。旧尾在腰线内收住。
		v.x-=w.w*8.*pivot_back
		# 侧腹沿椭圆弧收至肩后。保持背线和脚掌的厚度，尾尖最后转入身后。
		var bow:=smoothstep(.125,.34,curl)*w.z
		v.x=lerpf(v.x,-33.+(v.x+33.)*.73,bow)
		v.y=lerpf(v.y,-77.+(v.y+77.)*.78,bow)
		v.x=lerpf(v.x,-17.*(1.-curl)+.37*v.x,tucked)
		var fold:=smoothstep(.43,.84,curl)*w.w
		v.x=lerpf(v.x,2.+.12*v.x,fold)
		v.y=lerpf(v.y,-36.+.34*(v.y+36.),smoothstep(.34,.75,curl)*smoothstep(.04,.68,w.w))
		v.y=lerpf(v.y,-45.,tucked*.33)
		if p.x<18.:
			var ridge:=lerpf(-70. if skin!=2 else -64.,-85.,smoothstep(-25.,18.,p.x))
			v.y=lerpf(v.y,maxf(v.y,ridge),smoothstep(.32,.56,curl))
		v.y+=curl*(-w.w*13.-bend*2.-w.x*5.)+turn_step*(w.y*2.3-w.w*6.)
	return v

func draw(c:CanvasItem) -> void:
	for i in base.size():
		points[i]=_point(base[i],i,leg[i])
		if curl>0.:
			var p:=base[i]
			# 耳、脸先转过去，然后换支撑爪和后腰。每个部位在独立的角度区间交接。
			var face:=1.-smoothstep(-29.,-10.,p.x)
			var hand:=smoothstep(-40.,-18.,p.y) if leg[i] in [0,2] else 0.
			var hide:=lerpf(smoothstep(.675,.88,curl),smoothstep(.305,.354,curl),face)
			hide=lerpf(hide,smoothstep(.304,.35,curl),hand)
			if leg[i]==4:hide=maxf(hide,smoothstep(.53,.695,curl))
			ink[i]=Color(1.,1.,1.,1.-hide)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),tris,points,ink if curl>0. else PackedColorArray([Color.WHITE]),uv,PackedInt32Array(),PackedFloat32Array(),tex.get_rid())

func hull(feet:Vector2,factor:float,face:float) -> PackedVector2Array:
	# 在各动作完成骨骼调整后生成命中轮廓。
	for i in fixed.size():contour[i]=_point(fixed[i],base.size()+i,4)
	var mark:=contour.duplicate()
	if curl>0.:
		var side:=Vector2(-face,1.)
		var eye_x:=-46.*(1.-curl)
		for p in [Vector2(eye_x-33.,-111),Vector2(eye_x+33.,-111),Vector2(-32,0),Vector2(32,0)]:mark.append(p)
		# 正面尾梢保留坐姿原画的方向，不随侧身换边翻转。
		if curl>.67:
			mark.append(Vector2(53,-8)*side)
			mark.append(Vector2(52,-45)*side)
	for k in 4:
		var p:=paw_marks[k]+pads[k]
		if angle!=0.:p=(p+Vector2(0,46)).rotated(angle)-Vector2(0,46)
		mark.append(p)
		# 对角步抬脚时，脚跟与腕关节的位移小于趾尖。把内侧踝点也算入轮廓。
		var heel:Vector2=paw_marks[k]+pads[k]*.43+Vector2(0.,-3.5)
		if angle!=0.:heel=(heel+Vector2(0.,46.)).rotated(angle)-Vector2(0.,46.)
		mark.append(heel)
	var poly:=PackedVector2Array()
	var flip:=Vector2(-face,1.)
	for p in mark:
		for d in [Vector2(-15,-12),Vector2(15,-12),Vector2(-15,12),Vector2(15,12)]:
			poly.append(((feet+p*flip+d)*factor).round())
	return Geometry2D.convex_hull(poly)
