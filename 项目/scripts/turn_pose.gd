extends RefCounted

# 转到面向玩家时，用同一套原画的正脸和前胸。以两前爪为轴，两侧都从同一个正面姿态经过。
const Faces=preload("res://scripts/faces.gd")
const Rig=preload("res://scripts/rig.gd")
# 左右前爪中线、尾根外缘、成像宽度、总高
const MARK:=[
	[.262,.417,91.,111.],[.352,.55,81.,107.],[.365,.54,82.,110.],
	[.322,.48,88.,111.],[.342,.51,89.,106.]
]
var tex:Texture2D
var xy:=PackedVector2Array()
var uv:=PackedVector2Array()
var tris:=PackedInt32Array()
var mask:=PackedColorArray()
var visible_fur:=PackedColorArray()
var pts:=PackedVector2Array()
var width:=0.
var height:=0.
var h:=Vector2.ZERO
var left:=Vector2.ZERO
var right:=Vector2.ZERO
var eye_size:=Vector2.ZERO
var stripe:=0.
var shade:=0.
var style:=0

func bind(id:int) -> void:
	style=id
	var pose=JSON.parse_string(FileAccess.get_file_as_string("res://assets/poses.json"))[id].poses[0]
	var r:=Rect2(pose.rect[0],pose.rect[1],pose.rect[2],pose.rect[3])
	var attr:Array=MARK[id]
	width=attr[2]
	height=attr[3]
	var eyes:Array=Rig.EYES[id]
	tex=load("res://assets/sprites/"+Faces.TAGS[id]+".png")
	stripe=attr[0]
	shade=attr[1]
	var scale:=Vector2(width,height)
	left=(Vector2(eyes[0][0],eyes[0][1])-r.position)/r.size
	right=(Vector2(eyes[1][0],eyes[1][1])-r.position)/r.size
	eye_size=Vector2(eyes[0][2],eyes[0][3])/r.size*scale
	h=(left+right)*.5
	xy.clear()
	uv.clear()
	mask.clear()
	tris.clear()
	var nx:=40
	var ny:=48
	for y in ny+1:
		for x in nx+1:
			var p:=Vector2(float(x)/nx,float(y)/ny)
			var i:=xy.size()
			xy.append(p)
			# 半写实坐姿与右侧站姿共用图集，单独剔除落在坐姿外的相邻耳尖。
			var keep:=1.-smoothstep(.79,.87,p.x)*(1.-smoothstep(.41,.56,p.y)) if id==0 else 1.
			mask.append(Color(1.,1.,1.,keep))
			uv.append((r.position+p*r.size)/Vector2(tex.get_size()))
			if x*y>0:tris.append_array([i-nx-2,i-nx-1,i,i-nx-2,i,i-1])
	pts.resize(xy.size())
	visible_fur.resize(xy.size())

func draw(c:CanvasItem,feet:Vector2,sc:float,yaw:float,heading:float,phase:float,seated:=0.,clock:=0.) -> void:
	if yaw<.18:return
	var lean:=heading*maxf(0.,1.-yaw)
	var tilt:float=-Rig.EYES[style][2]+.19*sin(phase*PI*1.78-.73)+lean*.29
	var press:=sin(phase*PI)
	var lift:=sin((phase-.5)*TAU)
	var pivot:=Vector2(width,height)*h
	var forward:=1.-smoothstep(.24,.69,yaw)
	var step_a:=smoothstep(.20,.34,phase)*(1.-smoothstep(.34,.48,phase))
	var step_b:=smoothstep(.54,.66,phase)*(1.-smoothstep(.66,.81,phase))
	var blink:=maxf(smoothstep(.5,1.,forward),smoothstep(.35,.401,phase)*(1.-smoothstep(.401,.474,phase)))
	var breath:=seated*sin(clock*2.24)
	var look:=seated*sin(clock*1.56+.46)
	tilt+=look*.149
	if seated>0.:
		var blink_t:=fposmod(clock,3.14)
		blink=maxf(blink,seated*smoothstep(.0,.12,blink_t)*(1.-smoothstep(.17,.34,blink_t)))
	for i in xy.size():
		var p:=xy[i]
		var collar:=1.-smoothstep(h.y+.08,h.y+.37,p.y)
		var foot:=smoothstep(.69,.98,p.y)
		var tuck:=1.-smoothstep(.38,.975,yaw)
		var xy0:=p*Vector2(width,height)
		var e:=left if p.x<h.x else right
		var d:=((p-e)*Vector2(width,height)/eye_size).length()
		xy0.y+=blink*(e.y*height-xy0.y)*(1.-smoothstep(.77,1.88,d))*.93
		var top:=(xy0-pivot).rotated(tilt)
		top.x+=heading*forward*6.*(1.-smoothstep(.09,.27,absf(p.x-h.x)))
		top+=Vector2(0,pivot.y-height)
		top.x+=lean*48.+2.3*lift+2.3*look
		top.y+=2.3*lift-.7*press+forward*2.4+.96*breath+1.41*seated
		var bot:=Vector2(0.,(p.y-1.)*height)
		# 将坐姿后半部收至两肩后方，保留原画完整毛边。
		var center:=lerpf(h.x,stripe,smoothstep(.32,.76,p.y))
		bot.x=(p.x-center)*width*1.035
		var tail:=smoothstep(shade-.07,.99,p.x)*smoothstep(h.y+.14,h.y+.36,p.y)
		var hidden:=smoothstep(h.y+.12,h.y+.35,p.y)
		var boundary:=shade-.012
		# 尾尖从身后绕出，转动只改变投影，不把覆盖在脸上的毛色淡成透明。
		bot.x-=tail*(width*.139+lift*4.+lean*3.)*(1.-tuck)
		bot.x-=maxf(0.,p.x-boundary)*width*.72*hidden*tuck
		var side_fur:=smoothstep(center+.025,boundary,p.x)*tuck
		bot.x+=side_fur*(5.6*smoothstep(.40,.59,p.y)*(1.-smoothstep(.65,.87,p.y))+.94*sin(p.y*25.))
		bot.y-=tail*(6.+3.*lift+12.*tuck+seated*4.1+look*3.9)
		bot.x+=tail*look*4.3
		bot.y+=breath*(1.-foot)
		var waist:=tuck*smoothstep(.43,.75,p.y)
		bot.x*=1.-.095*waist
		if p.x<center:bot.x+=waist*4.*(1.-smoothstep(center-.19,center,p.x))
		var side:=smoothstep(stripe-.026,stripe+.026,p.x)
		var sway:=lerpf(step_a,step_b,side)
		bot.x+=lean*39.+lift*1.6+1.5*tuck-4.*sway*foot*(side*2.-1.)
		bot.y+=4.*press*(1.-foot)-sway*5.7*foot
		var cheek:=smoothstep(.273,.296,yaw)
		var bib:=smoothstep(.275,.309,yaw)
		var rear:=smoothstep(.355,.63,yaw)
		var opacity:=lerpf(lerpf(bib,rear,smoothstep(boundary-.026,boundary+.104,p.x)),cheek,collar)
		visible_fur[i]=Color(1.,1.,1.,mask[i].a*opacity)
		var point:=bot.lerp(top,collar)
		var cant:=1.-smoothstep(.235,.434,yaw)
		var origin:=Vector2(heading*28.,-74.)
		point=point.lerp(origin+(point-origin)*Vector2(.79,.82),cant*collar)
		pts[i]=feet+point*sc
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),tris,pts,visible_fur,uv,PackedInt32Array(),PackedFloat32Array(),tex.get_rid())
