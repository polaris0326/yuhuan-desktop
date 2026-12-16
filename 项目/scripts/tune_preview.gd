extends Node2D

# 键鼠演示只接收微调面板内的事件，也不改变玉环正在做的事。
var b:=preload("res://scripts/companion.gd").new()
var rig:=preload("res://scripts/rig.gd").new()
var details:=preload("res://scripts/details.gd").new()
var toys:=preload("res://scripts/toys.gd").new()
var tex:Texture2D
var sz:Vector2
var mode:=0
var local_time:=.0
var path_time:=.0
var demo_click:=.54
var timer:=.0
var step:=0
var art:=0

func configure(style:int,resource:Texture2D,rect:Rect2,outline:Array) -> void:
	tex=resource
	art=style
	sz=rect.size*(160./rect.size.y)
	rig.prepare(style,0,rect,sz,tex,Vector2.ZERO,outline)
	b.rng.seed=7345
	b.free_time=false
	b.next_fidget=1.e8
	b.next_blink=2.98

func inspect(value:Vector4i,span:int,action:int) -> void:
	b.tune(value,span)
	if mode!=action:
		b.clear_sensing()
		mode=action
		b.look=Vector2.ZERO
		b.eyes=Vector2.ZERO
		b.attention=Vector2.ZERO
		timer=.076
		step=0
		local_time=0.
		path_time=0.
		demo_click=.54
	b.mode=mode
	if mode==1:
		b.typing=1.
		b.key_gap=0.
	elif mode==2:
		b.mouse_use=1.
		b.mouse_gap=0.
	b.advance(1./120.,false)
	queue_redraw()

func point(uv:Vector2,clicked:bool) -> void:
	if mode!=2:return
	local_time=1.48
	b.mouse_target=Vector2(-10,-7)+uv.clamp(Vector2.ZERO,Vector2.ONE)*Vector2(22,12)
	if clicked:b.follow(0,1,Vector2.ZERO)
	queue_redraw()

# 只在用户没有操作预览框时演示。真点击会立刻替代演示节拍。
func _mouse(dt:float) -> void:
	b.mouse_gap=0.
	if local_time>0.:
		local_time-=dt
		demo_click=.66
		return
	path_time+=dt
	demo_click-=dt
	var u:=Vector2(1.+10.6*sin(path_time*2.31),-1.+5.75*sin(path_time*4.62-.34))
	b.mouse_target=b.mouse_target.lerp(u,1.-exp(-dt*12.))
	if demo_click<=0.:
		b.follow(0,1,Vector2.ZERO)
		demo_click+=1.36

func _process(delta:float) -> void:
	var dt:=minf(delta,.05)
	if mode==2:_mouse(dt)
	elif mode==1:
		timer-=dt
		if timer<=0.:
			b.follow(1,0,Vector2.ZERO)
			b.board.rows[b.tap_side]=[1,1,0,1,0,0][step]
			b.board.columns[b.tap_side]=[5,1,4,2,5,2][step]
			step=(step+1)%6
			timer+=.52 if step==0 else .268
	b.advance(dt,false)
	queue_redraw()

func _draw() -> void:
	if not tex:return
	var ext:=Vector2(get_viewport().size)
	# 根据每套造型的眼睛到耳尖的高度定一次取景，呼吸时不反复改变缩放。
	var portrait_height:=maxf(79.,(rig.eyes_center.y+10.)/.57)
	var sc:=ext.y/(76. if mode==2 else (79. if mode==1 else portrait_height))
	var center:=Vector2((rig.wrist[0].x+rig.wrist[1].x)*.5,sz.y-7)
	var origin:=ext*Vector2(.5,.57)/sc-rig.eyes_center
	if mode==2:origin=ext*Vector2(.5,.706)/sc-center-Vector2(9,0)
	elif mode==1:origin=ext*Vector2(.5,.695)/sc-center
	rig.draw(self,tex,origin,sc,b,toys,Vector2.ZERO)
	if mode==0:
		var border:=ext.y*.045
		var edge:=Rect2(ext*.5,Vector2.ZERO)
		for idx in rig.crown:edge=edge.expand(rig.points[idx])
		position=Vector2(maxf(0.,border-edge.position.x)-maxf(0.,edge.end.x+border-ext.x),maxf(0.,border-edge.position.y))
	else:
		position=Vector2.ZERO
		details.mouse_device(self,origin+center+Vector2(0,7),sc,b)
		details.keyboard(self,origin+center,sc,b)
		rig.draw_arms(self,tex,origin,sc)

