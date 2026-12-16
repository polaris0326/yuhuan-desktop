extends RefCounted
const Chase=preload("res://scripts/chase.gd")

# 这里只喂入预先编写的游戏操作。和桌面感应、实际键鼠完全隔离。
static func demo(a,index:int) -> void:
	if index<42:return
	var t:=(index-42)/120.
	match a.mode:
		0:
			var pos:=Vector2(736,599)
			if t<=1.6:pos=pos.lerp(Vector2(1454,306),smoothstep(0.,1.6,t))
			elif t<3.67:pos=Vector2(1454,306).lerp(Vector2(961,102),smoothstep(1.6,3.67,t))
			else:pos=Vector2(961,102).lerp(Vector2(723,225),smoothstep(3.67,5.2,t))
			a.lure(pos+Vector2(sin(t*8)*54,sin(t*7)*22))
		1:
			var dir:=1. if t<.68 else (-1. if t<3.35 else (1. if t<4.15 else 0.))
			a.steer(Vector2(dir,0),index in [105,190,277,369,456,539])
		2:
			var dir:=1. if t<.20 else (-1. if t<2.92 else (1. if t<3.42 else 0.))
			a.steer(Vector2(dir,0),index in [68,176,279,391,506])

static func run() -> bool:
	var dt:=1./120
	var passed:=true
	var total:=0
	var pairs:=0
	var poles:=0
	var surfaces:=0
	var trials:=0
	for place in 6:
		var a:=Chase.new()
		a.set_place(place)
		var n:int=a.boards.size()
		for i in n:
			var plank:Vector3=a.boards[i]
			for j in n:
				var k:int=i
				for it in n:
					k=a.route(k,j)
					if k==j:break
				if k==j:pairs+=1
				else:
					print("NO_ROUTE ",place," ",i," -> ",j)
					passed=false
			a.reset(2)
			a.player=Vector2((plank.x+plank.y)*.5,plank.z-20)
			a.grounded=i
			a.start()
			for j in 2100:
				a.step(dt)
				if not a.cat.is_finite() or a.cat.y>a.ground_y+1. or a.cat.y<110:return false
				if a.won:break
			if a.won:surfaces+=1
			else:
				print("MISSED_SURFACE ",place," ",i," ",a.cat," ",a.player," ",a.path)
				passed=false
		for i in a.posts.size():
			a.reset(2)
			var pole:Vector3=a.posts[i]
			a.player=Vector2(pole.x,pole.z-20)
			a.grounded=a._under(a.player+Vector2(0,20))
			a.steer(Vector2.UP)
			for j in 12:a.step(dt)
			if a.post!=i or a.player.y>=pole.z-41.:
				print("MISS_POLE ",place," ",i)
				passed=false
			else:poles+=1
		var stuck:=0
		for ix in 25:
			for iy in 13:
				a.reset(0)
				a.lure(Vector2(48.+65.65*ix,88+58.75*iy))
				for j in 2100:
					a.step(dt)
					if a.won:break
				total+=1
				if not a.won:
					if stuck<5:print("STUCK ",place," ",a.player," cat=",a.cat," on=",a.surface," to=",a._goal()," path=",a.path.slice(-5))
					stuck+=1
		print("YUHUAN_LURE place=",place," fixed=325 misses=",stuck)
		if stuck>0:passed=false
		for i in 3:
			a.reset(i)
			for j in 30:a.step(dt)
			if a.elapsed!=0 or a.won:return false
			for j in 2500:
				demo(a,j)
				a.step(dt)
				if a.won:break
			if not a.won:
				print("NO_WIN ",place," ",i," ",a.cat," ",a.player)
				passed=false
			else:trials+=1
			print("PLAY ",place," ",i," ",snappedf(a.elapsed,.01)," ",a.path)
			var saved:=a.elapsed
			a.paused=true
			a.step(dt)
			if saved!=a.elapsed:return false
	if passed:print("YUHUAN_ROUTE_OK pairs=",pairs," surfaces=",surfaces," poles=",poles," targets=",total," games=",trials)
	return passed
