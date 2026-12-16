extends RefCounted

# 键帽与两只前爪共用局部坐标。只有真实的按下沿会开启一次拍击。
var plump:=1
var travel:=1
var mouse_range:=1
var using_mouse:=false
var glide:=Vector2.ZERO
var shift:=.0
const ZERO:=Vector2(0,-9.8)
const PITCH:=Vector2(11.,7.)
const DEPTH:=1.15
const HOME_Y:=-21.3
const EDGE:=2.7
const HALF_WIDTH:=[11.42,11.65,10.9,11.37,11.46]
const SPREAD:=[12.7,14.05,10.4,12.5,12.55]
const SHAPE:=[1.035,1.012,.947,.905,.828,.797,.912,1.,.965,.82,.48,.115]
const DEPTHS:=[.0,.102,.235,.372,.50,.61,.72,.826,.902,.956,.99,1.]
const SECTION:=[-1.,-.87,-.53,0.,.53,.87,1.]
var columns:=[2,4]
var rows:=[0,0]
var pressure:=Vector2.ZERO
var down:=Vector2.ZERO
var impact:=Vector2.ZERO
var origin:=[Vector3.ZERO,Vector3.ZERO]
var stroke:=[Vector3.ZERO,Vector3.ZERO]
var blend:=.0

func reset() -> void:
	using_mouse=false
	glide=Vector2.ZERO
	pressure=Vector2.ZERO
	down=Vector2.ZERO
	impact=Vector2.ZERO
	origin=[Vector3.ZERO,Vector3.ZERO]
	stroke=[Vector3.ZERO,Vector3.ZERO]
	blend=0.

func hit(side:int,col:int,row:int) -> void:
	origin[side]=stroke[side]
	columns[side]=col
	rows[side]=row

func key_center(i:int) -> Vector2:
	return Vector2(columns[i]-3,rows[i])*PITCH

# 前爪和鼠标共用同一个接触点。幅度只改变滑行距离，不会增加或延后点击。
func mouse_home(mid:Vector2) -> Vector2:
	return mid+Vector2(21.,-9.6+shift*.78)

func device(mid:Vector2) -> Vector2:
	return mouse_home(mid)+glide

func track(amount:float,pad:Vector2,click:float) -> void:
	using_mouse=true
	blend=smoothstep(.0,1.,amount)
	glide=pad*Vector2(.62,.52)*[.60,1.,1.26][mouse_range]
	pressure=Vector2(0,smoothstep(.0,.024,click)*(1.-smoothstep(.048,.119,click)))
	impact=Vector2(0,smoothstep(.069,.113,click)*(1.-smoothstep(.113,.176,click)))
	down=Vector2(0,1)

func advance(notes:Array,amount:float) -> void:
	if using_mouse:reset()
	blend=smoothstep(.0,1.,amount)
	if amount<=0.:return
	for i in 2:
		var t:float=notes[i]
		var cap:=key_center(i)
		var reach:=smoothstep(0.,.027,t)
		var back:=1.-smoothstep(.048,.142,t)
		var contact:=smoothstep(.012,.027,t)*(1.-smoothstep(.048,.076,t))
		var bounce:=smoothstep(.087,.14,t)*(1.-smoothstep(.14,.205,t))
		var pose:Vector3=origin[i].lerp(Vector3(cap.x,cap.y,1.),reach)*back
		stroke[i]=pose
		pressure[i]=contact
		down[i]=pose.z
		impact[i]=bounce

func toe(i:int,style:int,mid:Vector2) -> Vector2:
	if using_mouse and i==1:
		return device(mid)+Vector2(-1.65,-4.34+pressure.y*2.18-impact.y*.52)
	var sign_x:float=-1. if i==0 else 1.
	var v:Vector3=stroke[i]
	var y:float=lerpf(HOME_Y+shift*.62+[2.5,0.,-4.2][travel],ZERO.y+shift-7.+EDGE,v.z)+v.y+pressure[i]*DEPTH-impact[i]*[.35,1.48,2.36][travel]
	return mid+Vector2(sign_x*(SPREAD[style]+(plump-1)*1.12)*(1.-v.z)+v.x,y)

# 上臂收进胸毛，下段在腕部折回。掌宽保持独立，落键时掌垫轻微压扁。
func place(verts:PackedVector2Array,colors:PackedColorArray,side:int,style:int,base:Vector2,mid:Vector2,layer:Dictionary,pos:Vector2,sc:float) -> void:
	var sign_x:float=-1. if side==0 else 1.
	var target:=toe(side,style,mid)
	var root:=base+Vector2((target.x-base.x)*.315,-2.)
	var pad_h:float=[17.8,17.6,14.8,17.7,18.3][style]-pressure[side]*1.48
	var w:float=HALF_WIDTH[style]*(1.+pressure[side]*.064)*[.867,1.,1.126][plump]
	var joint:=target-Vector2(0,pad_h)
	root.y=minf(root.y,joint.y-9.7)
	var offset:=pos*sc
	for r in DEPTHS.size():
		var v:float=DEPTHS[r]
		var h:=smoothstep(.0,.802,v)
		var y:=lerpf(root.y,joint.y,v/.61) if v<=.61 else lerpf(joint.y,target.y,(v-.61)/.39)
		var x:=lerpf(root.x,target.x,h)+sign_x*1.07*sin(PI*clampf(v/.822,0.,1.))
		var radius:float=w*SHAPE[r]
		for j in 7:
			var idx:=r*7+j
			var u:float=SECTION[j]
			var pt:=Vector2(x+radius*u,y-sign_x*.53*u*sin(PI*v))
			verts[idx]=offset+layer.pos[idx].lerp(pt,blend)*sc
			var rim:=smoothstep(.68,1.,absf(u))
			var occlusion:=.192*rim+.032*smoothstep(.89,1.,v)
			var a:=smoothstep(.04,.511,v)*(1.-rim*.28)
			colors[idx]=Color(1.-occlusion*.83,1.-occlusion*.91,1.-occlusion,a)


func _path(points:PackedVector2Array,a:Vector2,b:Vector2,d:Vector2,n:=7) -> void:
	var p:=points[-1]
	for j in n:points.append(p.bezier_interpolate(a,b,d,(j+1.)/n))

func _stroke(c:CanvasItem,pts:PackedVector2Array,color:Color,w:float) -> void:
	c.draw_polyline(pts,color,w,true)

# 短腿版原来的厚描边跟着原画留在身上。这里沿胸毛下缘只画一层连续腕掌。
func _short(c:CanvasItem,j:int,mid:Vector2,pos:Vector2,sc:float) -> void:
	var dir:=1.0 if j==1 else -1.0
	var tip:Vector2=(mid+Vector2(dir*8.28,-6.42)).lerp(toe(j,2,mid),blend)
	var lit:=1.
	var w:float=(10.69+.44*pressure[j])*(.90+plump*.10)
	var h:=13.53-.77*pressure[j]+.6*(plump-1)
	var dx:float=(mid.x-tip.x)*dir+11.28+.17*(absf(mid.x-tip.x)-11.)
	# 伸向垫子外侧时，短腿版的肩膀也略向右移，保持同样的腕宽。
	if using_mouse:dx+=clampf((-dx-3.)*.31,0.,3.7)
	var y:=minf(-h*.87,mid.y-40.-tip.y)
	c.draw_set_transform((pos+tip)*sc,0,Vector2(dir,1.)*sc)
	var fill:=Color("fff5ec",lit)
	var edge:=Color("643f30",lit)
	var sep:=Color("bd907c",lit)
	var pts:=PackedVector2Array([Vector2(dx-8.3,y)])
	_path(pts,Vector2(dx-8.55,lerpf(y,-h*.78,.33)),Vector2(-9.01,lerpf(y,-h*.78,.72)),Vector2(-8.23,-h*.78))
	_path(pts,Vector2(-w-1.32,-h*.56),Vector2(-w-.44,-1.01),Vector2(-w*.54,-.29))
	_path(pts,Vector2(-w*.27,.43),Vector2(w*.27,.43),Vector2(w*.54,-.29))
	_path(pts,Vector2(w+.44,-1.01),Vector2(w+1.32,-h*.56),Vector2(8.23,-h*.78))
	_path(pts,Vector2(9.81,lerpf(y,-h*.78,.72)),Vector2(dx+10.73,lerpf(y,-h*.78,.33)),Vector2(dx+10.53,y))
	# 左右成对的截面固定连接，快速敲击时也不会在掌心重新剖分。
	var faces:=PackedInt32Array()
	for row in 17:
		var end:=35-row
		faces.append_array(PackedInt32Array([row,end,row+1,row+1,end,end-1]))
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),faces,pts,PackedColorArray([fill]))
	_stroke(c,pts,edge,1.55)
	for sign_x in [-1.,1.]:
		var q:=PackedVector2Array([Vector2(sign_x*3.48,-.6)])
		_path(q,Vector2(sign_x*4.1,-1.38),Vector2(sign_x*4.,-3.05),Vector2(sign_x*3.65,-4.03))
		_stroke(c,q,sep,.9)
	c.draw_set_transform(Vector2.ZERO)

func shade(c:CanvasItem,side:int,style:int,mid:Vector2,verts:PackedVector2Array,pos:Vector2,sc:float) -> void:
	var tip:=toe(side,style,mid)
	if blend<.999:
		var base:=Vector2((1. if side==1 else -1.)*10.,-5.)
		tip=(mid+base).lerp(tip,blend)
	# 下方浅阴影让抬起与压下的距离有参照。
	var bottom:=lerpf(mid.y-16.45+shift,tip.y-.68,down[side])
	c.draw_set_transform((pos+Vector2(tip.x,bottom))*sc,0,Vector2(1.,.24)*sc)
	c.draw_circle(Vector2.ZERO,10.8,Color(.26,.118,.094,(.13+.14*pressure[side])*blend),true,-1.,true)
	c.draw_set_transform(Vector2.ZERO)
	if style==2:
		_short(c,side,mid,pos,sc)
		return
	var edge:=PackedVector2Array()
	for r in range(5,12):edge.append(verts[r*7])
	for r in range(11,4,-1):edge.append(verts[r*7+6])
	var w:=1.33 if style==4 else .82
	_stroke(c,edge,Color(.33,.177,.133,(.46 if style==4 else .31)*blend),sc*w)

func toes(c:CanvasItem,style:int,side:int,mid:Vector2,pos:Vector2,sc:float) -> void:
	if style!=4 or blend<.80:return
	var at:=toe(side,style,mid)
	c.draw_set_transform((pos+at)*sc,0,Vector2.ONE*sc)
	for s in [-1.,1.]:
		var line:=PackedVector2Array([Vector2(3.68*s,-.45)])
		_path(line,Vector2(4.01*s,-1.5),Vector2(4.19*s,-2.92),Vector2(4.94*s,-3.81))
		_stroke(c,line,Color(.56,.37,.23,.365*smoothstep(.80,1.,blend)),.62)
	c.draw_set_transform(Vector2.ZERO)
