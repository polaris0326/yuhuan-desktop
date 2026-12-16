extends RefCounted

# 宠物的运动与碰撞在统一的世界坐标中计算。每套画稿按自身落脚点、口鼻和体量配准。
const Frames=preload("res://scripts/motion_frames.gd")
const Steps=preload("res://scripts/steps.gd")
const Faces=preload("res://scripts/faces.gd")
const Shape=preload("res://scripts/silhouette.gd")
const STAND:=10
const Fit=preload("res://scripts/fit_frames.gd")
var style:=-1
var run:Texture2D
var hold:Texture2D
var steps:Texture2D
var frames:Array

func bind_skin(id:int) -> void:
	if id==style:return
	style=id
	meshes.clear()
	var tag:String=Faces.TAGS[id]
	run=load("res://assets/loft/run"+("" if tag=="AB" else "-"+tag)+".png")
	steps=load("res://assets/loft/step-"+tag+".png")
	if Fit.DATA.has(id):
		hold=load("res://assets/sprites/"+tag+".png")
		frames=Fit.DATA[id]
		return
	hold=load("res://assets/loft/hold-"+tag+".png")
	frames=Frames.DATA[id]+Steps.DATA[id]

func texture(id:int) -> Texture2D:
	if Fit.DATA.has(style):
		if id==STAND:return hold
		return run if Fit.SHEET[id]==0 else steps
	return run if id<9 else (hold if id<13 else steps)

func rect(id:int) -> Rect2:return frames[id][0]
func pivot(id:int) -> Vector2:return frames[id][1]
func zoom(id:int) -> float:return frames[id][2]
func profile(id:int) -> Array:return frames[id][3]


func edge(id:int) -> Array:
	if Fit.EDGES.has(style):return Fit.EDGES[style][id]
	return Frames.EDGES[style][id] if id<13 else Steps.EDGES[style][id-13]

# 前后爪在起落两端分别对齐地面，中段改用身体重心。
static func foot_lift(id:int,t:float,span:float) -> float:
	var blend:=minf(.148,span*.28)
	if id==6:return 31.*(1.-smoothstep(0.,blend,t))
	if id==8 or id==18:return 15.*(1.-smoothstep(0.,blend,span-t))
	return 0.

# 步态由跑过的距离定相位，起落由顶点前后的时间定相位。变帧率不改变运动时间。
const CYCLE:=[0,1,2,18,3,4,5,17]
static func gait(stride:float) -> int:
	return CYCLE[floori(stride*CYCLE.size())%CYCLE.size()]

static func flight(t:float,apex:float,span:float) -> int:
	var u:=clampf(t/maxf(span,.01),0.,1.)
	var crest:=clampf(apex/maxf(span,.01),.24,.76)
	if u<.08:return 16
	if u<crest*.72:return 6
	if u<crest:return 17
	if u<crest+.31*(1.-crest):return 7
	if u<crest+.71*(1.-crest):return 18
	return 8

static func pitch(id:int,u:float,dir:float) -> float:
	# 换姿势的前后继续沿抛物线调整身体角度。
	var arc:=lerpf(-.49,.49,smoothstep(0.,1.,u))
	var drawn:=0.
	match id:
		6:drawn=-.45
		7:drawn=-.12
		8:drawn=.47
		18:drawn=.28
		16:drawn=-.33
	return clampf(arc-drawn,-.115,.115)*dir

# 只在更换外观后第一次使用姿态时计算。静帧、猫叫网格及点击轮廓使用相同的形状。
# 毛发厚度沿肩胛至髋关节的垂线调整。口鼻、耳尖、尾尖和脚底固定。
func body_point(id:int,p:Vector2) -> Vector2:
	if not Fit.DATA.has(style):return p
	var r:=rect(id)
	if id==STAND:
		return p+Shape.seated(style,1,(p-r.position)/r.size)*r.size
	var a:Array=Fit.BODY[style][id]
	var axis:=Vector2.from_angle(a[2])
	var normal:=Vector2(-axis.y,axis.x)
	var sc:=zoom(id)
	var local:=(p-Vector2(a[0],a[1]))*sc
	var along:=local.dot(axis)
	var depth:=local.dot(normal)
	var falloff:=1.-smoothstep(12.,50. if along<0 else 54.,absf(along))
	if falloff<=0.:return p
	var m:=profile(id)
	var face:=minf(p.distance_to(Vector2(m[2],m[3])),p.distance_to(Vector2(m[0],m[1])))
	face=minf(face,p.distance_to(Vector2(m[4],m[5])))
	falloff*=smoothstep(19.,37.,face*sc)
	falloff*=smoothstep(16.,42.,p.distance_to(Vector2(m[6],m[7]))*sc)
	falloff*=1.-smoothstep(25.,46.,absf(depth))
	if id not in [2,6,7,8,17,18]:
		falloff*=smoothstep(2.5,18.,(pivot(id).y-p.y)*sc)
	var amount:float=a[3] if depth<0. else a[4]
	var change:=clampf(depth/20.,-1.,1.)*amount*falloff
	return p+normal*(change/sc)

func outline_point(id:int,v:Vector2) -> Vector2:
	if not Fit.DATA.has(style):return v
	return body_point(id,v+pivot(id))-pivot(id)

var meshes:={}

func mesh_for(id:int) -> Dictionary:
	if meshes.has(id):return meshes[id]
	var m:Array=profile(id)
	var tex:=texture(id)
	var r:=rect(id)
	var anchor:=pivot(id)
	var nose:=Vector2(m[0],m[1])
	var eye:=Vector2(m[2],m[3])
	var ear:=Vector2(m[4],m[5])
	var tail:=Vector2(m[6],m[7])
	var scale_head:float=m[8]
	var xs:=PackedFloat32Array()
	var ys:=PackedFloat32Array()
	var nx:=31 if Fit.DATA.has(style) else 22
	var ny:=39 if id==STAND and Fit.DATA.has(style) else (25 if Fit.DATA.has(style) else 17)
	for i in nx+1:xs.append(r.position.x+r.size.x*i/float(nx))
	for i in ny+1:ys.append(r.position.y+r.size.y*i/float(ny))
	for i in [-2.,-1.,0.,1.,2.]:
		xs.append(eye.x+scale_head*8.1*i)
		ys.append(eye.y+scale_head*8.*i)
		xs.append(nose.x+scale_head*7.*i)
		ys.append(nose.y+scale_head*6.*i)
	xs.sort()
	ys.sort()
	var face:=PackedVector2Array()
	var ears:=PackedVector2Array()
	var tip:=PackedVector2Array()
	var pts:=PackedVector2Array()
	var uv:=PackedVector2Array()
	var idx:=PackedInt32Array()
	for y in ys:
		for x in xs:
			var p:=Vector2(x,y).clamp(r.position,r.end)
			var w:=xs.size()
			var n:=pts.size()
			if n>=w and n%w>0:idx.append_array(PackedInt32Array([n-w-1,n-w,n,n-w-1,n,n-1]))
			pts.append(body_point(id,p)-anchor)
			uv.append(p/tex.get_size())
			var relative:=(p-eye)/scale_head
			var lid:=1.-smoothstep(9.,18.,relative.length())
			var lower:=(p-nose)/scale_head
			var chin:=smoothstep(0.,9.,lower.y)*(1.-smoothstep(9.,22.,lower.length()))
			face.append(Vector2(1.-smoothstep(46.,100.,relative.length()),chin))
			ears.append(Vector2(1.-smoothstep(8.,53.,p.distance_to(ear)/scale_head),lid*relative.y))
			tip.append(Vector2.UP*(1.-smoothstep(16.,160.,p.distance_to(tail)/scale_head))*(1. if id!=6 else .57))
	var mesh:={"rest":pts,"uv":uv,"tris":idx,"face":face,"ear":ears,"tip":tip,"nose":nose-anchor,"unit":scale_head}
	meshes[id]=mesh
	return mesh

func paint(c:CanvasItem,id:int) -> void:
	if Fit.DATA.has(style):
		var geom:=mesh_for(id)
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),geom.tris,geom.rest,PackedColorArray([Color.WHITE]),geom.uv,PackedInt32Array(),PackedFloat32Array(),texture(id).get_rid())
		return
	var r:=rect(id)
	c.draw_texture_rect_region(texture(id),Rect2(r.position-pivot(id),r.size),r)
