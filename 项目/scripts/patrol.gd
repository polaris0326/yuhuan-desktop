extends RefCounted

# 只移动玉环自己的小窗口。坐标为可用工作区中的窗口左上角，包含负坐标副屏。
var coat:=preload("res://scripts/motion.gd").new()
const WAIT:=0
const RUN:=1
const PREP:=2
const FLY:=3
const LAND:=4
const TURN:=5
const ROWS:=[.62,.21,.02,.37,.76,.96,.46,.1,.83]
const CANVAS:=Vector2(304,210)
const FEET:=Vector2(152,145)
var active:=false
var rng:=RandomNumberGenerator.new()
var home:=Vector2i.ZERO
var work:=Rect2i()
var room:=Vector2.ZERO
var pos:=Vector2.ZERO
var source:=Vector2.ZERO
var target:=Vector2.ZERO
var face:=1.
var phase:=WAIT
var row:=0
var time:=0.
var age:=0.
var span:=0.
var peak:=0.
var pace:=0.
var stride:=0.
var factor:=1.
var runs:=0
var jumps:=0
var outlines:Dictionary={}
var last_hit:=-1
var startle:=false
var last_show:=[0,0]
var trick:=0
var scaled:=Vector2i.ZERO

func start(bounds:Rect2i,origin:Vector2i,zoom:float,look:=3) -> void:
	wear(look)
	active=true
	factor=minf(zoom,minf((bounds.size.x*.78)/CANVAS.x,(bounds.size.y*.78)/CANVAS.y))
	scaled=Vector2i((CANVAS*factor).ceil())
	home=origin
	work=bounds
	room=Vector2(bounds.size-scaled)
	pos=Vector2(origin-bounds.position-anchor()).clamp(Vector2.ZERO,room)
	face=-1. if pos.x>room.x*.5 else 1.
	jumps=0
	runs=0
	row=rng.randi_range(0,ROWS.size()-1)
	phase=WAIT
	age=0.
	time=0.
	startle=false
	last_show=[0,0]
	span=.57
	last_hit=-1

func anchor() -> Vector2i:
	return Vector2i((FEET*factor).round())

func corner() -> Vector2i:
	return work.position+Vector2i(pos.round()).clamp(Vector2i.ZERO,work.size-scaled)

func _run() -> void:
	phase=RUN
	age=0.
	runs+=1
	source=pos
	if pos.x<room.x*.36:face=1.
	elif pos.x>room.x*.64:face=-1.
	elif rng.randf()<.43:face=-face
	var edge:=room.x if face>0 else 0.
	target=Vector2(lerpf(pos.x,edge,rng.randf_range(.64,.985)),pos.y)
	if runs%4==1:target.x=edge
	pace=clampf(rng.randf_range(509.,689.)*sqrt(factor),room.x*.24,room.x*1.16)
	span=maxf(.83,absf(source.x-target.x)/maxf(1.,pace)+.43)
	stride=0.

func _jump() -> void:
	phase=PREP
	jumps+=1
	age=0.
	span=.235
	source=pos
	face=1. if pos.x<room.x*.5 else -1.
	var y:float=room.y*ROWS[row]
	if absf(y-source.y)<room.y*.16:
		row=(row+1)%ROWS.size()
		y=room.y*ROWS[row]
	row=(row+1)%ROWS.size()
	# 每次只登一段高度，落下可以跨过多层。
	target=Vector2(clampf(source.x+face*minf(room.x*.74,rng.randf_range(325.,580.)*sqrt(factor)),0.,room.x),maxf(y,source.y-408.*sqrt(factor)))
	peak=minf(minf(source.y,target.y),rng.randf_range(48.,108.)*sqrt(factor))
	peak=maxf(0.,source.y-target.y)+peak

func tick(dt:float,bank=null) -> void:
	time+=dt
	age+=dt
	var u:=minf(1.,age/span)
	match phase:
		WAIT:
			if u>=1.:_run()
		RUN:
			var last:=pos.x
			# 缓起、匀速、收步。前后各自只占一小段，长距离保留连贯的跑动。
			var edge:=minf(.32,.32/span)
			var t:=u-edge*.5
			if u<edge:t=u*u/(2.*edge)
			elif u>1.-edge:t=1.-edge-(1.-u)*(1.-u)/(2.*edge)
			t/=1.-edge
			pos=source.lerp(target,t)
			var prev:=floori(stride)
			stride+=absf(pos.x-last)/(211.*factor)
			if bank and floori(stride)!=prev and floori(stride)%3==0:bank.play("step",-15.)
			if u>=1.:
				phase=TURN
				startle=(pos.x<room.x*.5)!=(face>0)
				age=0.
				span=.41 if startle else .25
		TURN:
			if u>=1.:_jump()
		PREP:
			if u>=1.:
				phase=FLY
				age=0.
				var g:=2040.*sqrt(factor)
				span=maxf(.43,sqrt(2.*peak/g)+sqrt(2.*maxf(0.,peak+target.y-source.y)/g))
				if bank:bank.play("leap",-12.)
		FLY:
			# 顶点两侧由同一重力决定。贴近顶部时降低腾空幅度。
			var up:=sqrt(peak)
			var down:=sqrt(maxf(0.,peak+target.y-source.y))
			var dy:=lerpf(-up,down,u)
			pos.x=lerpf(source.x,target.x,u)
			pos.y=clampf(source.y+dy*dy-peak,0.,room.y)
			if u>=1.:
				pos=target
				age=0.
				phase=LAND
				span=.206
				if bank:bank.play("land",-14.)
		LAND:
			if u>=1.:
				phase=WAIT
				age=0.
				var side:=int(face<0)
				last_show[side]=(last_show[side]+1)%4
				trick=last_show[side]
				span=rng.randf_range(.86,2.02)

func frame() -> int:
	var u:=age/maxf(span,.01)
	match phase:
		RUN:
			if age<.115:return 13
			if age<.226:return 15
			if span-age<.09:return 14
			if span-age<.185:return 13
			return coat.gait(stride)
		TURN:
			if startle and u>.21:return 19
			return 10
		FLY:
			var up:=sqrt(peak)
			return coat.flight(age,span*up/maxf(.01,up+sqrt(maxf(0.,peak+target.y-source.y))),span)
		PREP:return 20 if u<.49 else 9
		LAND:return 11 if u<.58 else 14
		WAIT:
			if jumps>0 and u>.18 and u<.74:
				match trick:
					0:return 20
					1:return 21 if u>.30 and u<.58 else 13
					2:return 19
					3:return 14
	return 10

func wear(id:int) -> void:
	if coat.style==id:return
	coat.bind_skin(id)
	outlines.clear()
	last_hit=-1

func texture(id:int) -> Texture2D:return coat.texture(id)
func rect(id:int) -> Rect2:return coat.rect(id)
func pivot(id:int) -> Vector2:return coat.pivot(id)
func magnify(id:int) -> float:return coat.zoom(id)*1.036

func lift() -> float:
	return coat.foot_lift(frame(),age,span)*1.036 if phase==FLY else 0.

func draw(c:CanvasItem) -> void:
	var id:=frame()
	var size:=magnify(id)*factor
	var tilt:=.012*sin(3.*time) if id in [10,13,19,21] else 0.
	if phase==FLY:tilt=coat.pitch(id,age/span,face)
	elif phase==RUN:tilt=.019*sin(stride*TAU-.6)*face
	var settle:=.037*sin(PI*clampf(age/span,0.,1.)) if phase in [PREP,LAND] else 0.
	if phase==RUN:settle=.022*sin(stride*TAU*2.-.4)
	if phase==WAIT and id==21:settle=.015*sin(time*14.)
	c.draw_set_transform((FEET-Vector2(0,lift()))*factor,tilt,Vector2(-face*size,size*(1.-settle+(.011*sin(4.*time) if id==10 else 0.))))
	coat.paint(c,id)
	c.draw_set_transform(Vector2.ZERO)

# 布局、点击与绘制共用同一姿势的足底坐标。
func hit() -> PackedVector2Array:
	var id:=frame()
	if not outlines.has(id):
		var hull:=PackedVector2Array()
		for v in coat.edge(id):hull.append(coat.outline_point(id,v)*magnify(id))
		outlines[id]=hull
	var pts:=PackedVector2Array()
	var floor_pt:=FEET-Vector2(0,lift())
	for corner_pt in outlines[id]:
		for v in [Vector2(-17,-14),Vector2(-17,15),Vector2(17,15),Vector2(17,-14)]:
			pts.append((floor_pt+Vector2(-face*corner_pt.x,corner_pt.y)+v)*factor)
	return Geometry2D.convex_hull(pts)

