extends RefCounted

const PLATE=preload("res://assets/loft/play.png")
const MOUTHS:=[Vector2(.065,.865),Vector2(.111,.854),Vector2(.192,.869),Vector2(.069,.894),Vector2(.102,.868)]
const BASINS:=[Rect2(411,909,415,253),Rect2(838,908,409,255)]
var kind:=0
var clock:=0.
var automatic:=true
var next_time:=52.
var cycle:=0.
var duration:=7.
var previous:=0
var rhythm:=RandomNumberGenerator.new()
# 每口的起止时刻，空隙就是吞咽与换气。所有声音与绘制共用这张时间表。
var beats:=PackedVector2Array()
var index:=0
var sounded:=-1
var taking:=false

func _init() -> void:
	rhythm.randomize()

func start(id:int,b,sfx) -> void:
	kind=id
	b.food=id
	clock=0.
	b.nod=0.
	b.sip=0.
	b.chew=0.
	cycle=0.
	index=0
	sounded=-1
	beats.clear()
	taking=false
	if id==0:return
	var water:=kind==1
	var base:=(.229 if water else .446)*rhythm.randf_range(.865,1.155)
	var t:=.5
	for group in 3:
		if group>0:t+=rhythm.randf_range(.42,.82)
		var count:=rhythm.randi_range(6,8) if water else rhythm.randi_range(3,5)
		var pace:=base*rhythm.randf_range(.89,1.11)
		for i in count:
			var period:=pace*rhythm.randf_range(.905,1.09)
			if i==count-1:period*=1.085
			period=clampf(period,.172 if water else .335,.316 if water else .604)
			beats.append(Vector2(t,t+period))
			t+=period
	duration=t+.56
	previous=id
	sfx.play("bowl",-3.)
	next_time=b.rng.randf_range(148,289)

func advance(dt:float,b,sfx) -> void:
	if kind==0:return
	clock+=dt
	var drinking:=kind==1
	while index<beats.size() and clock>=beats[index].y:index+=1
	taking=index<beats.size() and clock>=beats[index].x
	var lower:=smoothstep(.13,.55,clock)*(1.-smoothstep(duration-.56,duration-.08,clock))
	cycle=0.
	if taking:
		var beat:=beats[index]
		cycle=inverse_lerp(beat.x,beat.y,clock)
		var contact:=.235 if drinking else .315
		if index!=sounded and cycle>=contact:
			sounded=index
			sfx.play("lap" if drinking else "crunch",-6.)
	elif index>0 and index<beats.size():
		var phase:=inverse_lerp(beats[index-1].y,beats[index].x,clock)
		lower*=1.-.87*smoothstep(.0,.45,phase)*(1.-smoothstep(.58,1.,phase))
	var lap:=smoothstep(.04,.32,cycle)*(1.-smoothstep(.42,.82,cycle))
	b.sip=lap*lower if drinking else 0.
	b.chew=0. if drinking else lower*(.5-.5*cos(2.*TAU*cycle))
	b.nod=lower*(.87+.13*lap if drinking else .62+.52*lap)

# 同一碗的后缘、水面或食物在下巴下面，前半圈瓷沿盖住舌尖和伸入的爪。
# 后沿与前沿同一变换，不受点头、暂停或桌面缩放影响。
var lip_idx:=PackedInt32Array()
var lip_uv:=PackedVector2Array()
var lip_pos:=PackedVector2Array()
var lip_kind:=0

func _basin(at:Vector2,sz:Vector2,id:int) -> Vector2:
	var f:=_opening()
	var h:float=[3.55,2.9,.40,4.28,2.35][id]
	return at+Vector2(sz.x*MOUTHS[id].x-7.45,sz.y+h+5.*(1.-f))

func _opening() -> float:
	return smoothstep(0.,.26,clock)*(1.-smoothstep(duration-.28,duration,clock))

func _rim() -> void:
	if lip_kind==kind:return
	lip_kind=kind
	lip_idx.clear()
	lip_uv.clear()
	lip_pos.clear()
	var src:Rect2=BASINS[kind-1]
	for i in 57:
		var x:=i/56.
		var q:=(x-.5)/.357
		var height:=.281+sqrt(maxf(.0,1.-q*q))*.173
		for y in [height,1.]:
			lip_pos.append(Vector2(x*56.-28.,y*34.-17.))
			lip_uv.append((src.position+src.size*Vector2(x,y))/PLATE.get_size())
		if i>0:
			var j:=2*i
			lip_idx.append_array(PackedInt32Array([j-2,j-1,j+1,j-2,j+1,j]))

func behind(c:CanvasItem,at:Vector2,sz:Vector2,sc:float,id:int) -> void:
	var f:=_opening()
	if f<.01:return
	var center:=_basin(at,sz,id)
	c.draw_set_transform((center+Vector2(0,15.6*f))*sc,0.,Vector2(1.,.118)*sc*f)
	for j in 6:c.draw_circle(Vector2.ZERO,26.-j,Color(.16,.095,.05,.047),true,-1,true)
	c.draw_set_transform(center*sc,0.,Vector2.ONE*sc*f)
	
	c.draw_set_transform(Vector2.ZERO)

func _surface(c:CanvasItem,center:Vector2,sc:float,f:float) -> void:
	c.draw_set_transform(center*sc,0.,Vector2.ONE*sc*f)
	c.draw_texture_rect_region(PLATE,Rect2(-28,-17,56,34),BASINS[kind-1])
	# 涟漪和水面上方的投影始终在胡须后方。
	if taking and kind==1 and cycle>.24:
		c.draw_set_transform((center+Vector2(4.4,-6.25))*sc,0,Vector2(1,.293)*sc)
		c.draw_arc(Vector2.ZERO,2.3+11.6*cycle,.3,5.6,30,Color(1,1,.91,.77*(1.-cycle)),1.09,true)
	c.draw_set_transform(Vector2.ZERO)

func draw(c:CanvasItem,at:Vector2,sz:Vector2,sc:float,id:int,b,rig,texture:Texture2D) -> void:
	var mouth:Vector2=sz*MOUTHS[id]
	var point:Vector2=at+rig.skull*mouth
	var center:=_basin(at,sz,id)
	var f:=_opening()
	if f<.01:
		if b.voice_motion.x>.035 and rig.lips.awake:rig.lips.draw(c,rig.points,rig.rest,sc,b.voice_motion.x)
		return
	_surface(c,center,sc,f)
	# 碗在前爪之前。只把与碗口重叠的下巴和胡须还原到水面之前。
	_muzzle(c,rig,texture,sc,id,center)
	if b.voice_motion.x>.035 and rig.lips.awake:
		rig.lips.draw(c,rig.points,rig.rest,sc,b.voice_motion.x)
	c.draw_set_transform(center*sc,0.,Vector2.ONE*sc*f)
	if taking and kind==1 and b.nod>.41:
		var start:=point-center
		var end:=Vector2(4.4,-6.25)
		if b.sip>.065:
			var delta:=(end-start).limit_length(11.6)
			var tip:Vector2=start+delta*b.sip
			var bend:Vector2=start.lerp(tip,.61)+Vector2(-.82,.16)*b.sip
			var a:=smoothstep(.044,.30,b.sip)
			c.draw_polyline(PackedVector2Array([start,bend,tip]),Color(.76,.375,.393,a),2.77,true)
			c.draw_circle(tip,1.44,Color(.932,.57,.54,a),true,-1,true)
	elif taking and kind==2 and b.nod>.51:
		var bite:=smoothstep(.27,.53,cycle)*(1.-smoothstep(.55,.81,cycle))
		var morsel:=Vector2(3.1,-8.2).lerp(point-center+Vector2(-1.1,.82),bite)
		var show:=(1.-smoothstep(.43,.55,cycle))*smoothstep(.15,.34,cycle)
		if show>.01:
			c.draw_circle(morsel,1.74*show,Color("99502b"),true,-1,true)
			c.draw_circle(morsel+Vector2(-.48,-.43),.94*show,Color("d99953"),true,-1,true)
	_rim()
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),lip_idx,lip_pos,PackedColorArray([Color.WHITE]),lip_uv,PackedInt32Array(),PackedFloat32Array(),PLATE.get_rid())
	c.draw_set_transform(Vector2.ZERO)


var muzzle_colors:=PackedColorArray()
func _muzzle(c:CanvasItem,rig,texture:Texture2D,sc:float,id:int,center:Vector2) -> void:
	if muzzle_colors.size()!=rig.rest.size():muzzle_colors.resize(rig.rest.size())
	for i in rig.points.size():
		var rest:Vector2=rig.rest[i]/rig.size
		var p:Vector2=rig.points[i]/sc-center
		var a:=1.-smoothstep(31.,40.,absf(p.x))
		a*=smoothstep(-29.,-20.,p.y)
		if a>0.:
			var bound:float=[.946,.919,.888,.972,.909][id]
			if id==2:bound=.813+.113*smoothstep(.085,.298,rest.x)
			if id==4:bound=.858+.083*smoothstep(.056,.171,rest.x)
			a*=1.-smoothstep(bound-.014,bound+.011,rest.y)
			a*=1.-smoothstep(.126+MOUTHS[id].x,.159+MOUTHS[id].x,rest.x)
		muzzle_colors[i]=Color(1,1,1,a)
	RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(),rig.triangles,rig.points,muzzle_colors,rig.uv,PackedInt32Array(),PackedFloat32Array(),texture.get_rid())
