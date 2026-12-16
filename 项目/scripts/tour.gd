extends RefCounted
# 可在窗口测试和录像中重放的实际操作。没有移动角色、修改分数或跳过碰撞。
const MODES:=[2,1,0,2,2,1]
const TAKES:=[
	[[0,KEY_LEFT],[0,KEY_SPACE],[2,-KEY_SPACE],[146,-KEY_LEFT],[211,KEY_RIGHT],[220,KEY_SPACE],[224,-KEY_SPACE],[311,-KEY_RIGHT]],
	[[0,KEY_LEFT],[0,KEY_UP],[132,-KEY_LEFT],[204,-KEY_UP],[289,KEY_RIGHT],[340,KEY_SPACE],[343,-KEY_SPACE],[407,-KEY_RIGHT]],
	[[0,Vector2(1465,128)],[139,KEY_E],[142,-KEY_E],[215,Vector2(405,387)],[280,Vector2(738,471)],[390,Vector2(1029,618)]],
	[[0,KEY_LEFT],[0,KEY_SPACE],[3,-KEY_SPACE],[97,-KEY_LEFT],[119,KEY_DOWN],[125,-KEY_DOWN],[296,KEY_RIGHT],[313,KEY_SPACE],[315,-KEY_SPACE],[412,-KEY_RIGHT]],
	[[0,KEY_SPACE],[4,-KEY_SPACE],[194,KEY_LEFT],[294,-KEY_LEFT],[348,KEY_DOWN],[405,-KEY_DOWN]],
	[[0,KEY_RIGHT],[0,KEY_UP],[0,KEY_SPACE],[4,-KEY_SPACE],[37,-KEY_RIGHT],[60,KEY_E],[62,-KEY_E],[71,-KEY_UP],[262,KEY_RIGHT],[270,KEY_SPACE],[273,-KEY_SPACE],[369,-KEY_RIGHT]]
]

static func events(id:int,tick:int) -> Array:
	var result:=[]
	for p in TAKES[id]:
		if p[0]!=tick:continue
		if p[1] is Vector2:
			var click:=InputEventMouseButton.new()
			click.position=p[1]
			click.pressed=true
			click.button_index=MOUSE_BUTTON_LEFT
			result.append(click)
		else:
			var button:=InputEventKey.new()
			button.keycode=absi(p[1])
			button.pressed=p[1]>0
			result.append(button)
	return result

static func triggered(a) -> bool:
	match a.place:
		0:return a.player.y<211 and a.grounded<0
		1:return a.lift and a.player.y<270 and a.used>0
		2:return a.used>0 and a.player.x<250
		3:return a.drift>67. and a.ride_time>.55
		4:return a.burst>0 and a.velocity.y< -840 and a.grounded<0
		5:return a.zip>=0 and a.zip_t>.42
	return false

static func run() -> bool:
	var passed:=true
	for i in 6:
		var scene:=preload("res://scripts/loft.gd").new()
		var sound:=preload("res://scripts/sound.gd").new()
		sound._ready()
		sound.enabled=false
		scene.setup(MODES[i],sound,false,i)
		var a=scene.a
		var at:=-1
		var info:=""
		for k in 2400:
			for ev in events(i,k):scene._input(ev)
			scene.advance(1./120.)
			if at<0 and triggered(a):at=k
			if k%60==0 and k<380:info+=" %d=(%d,%d,%d)"%[k,a.player.x,a.player.y,a.grounded]
			if a.won:break
		print("LEVEL ",i," perk=",at," win=",a.won," elapsed=",snappedf(a.elapsed,.01)," travel=",int(a.drift)," path=",a.path)
		if at<0 or not a.won:
			print("DEMO_FAIL ",info)
			passed=false
		scene.free()
		sound.free()
	return passed

