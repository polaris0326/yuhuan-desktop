extends RefCounted

# 世界以窗景原画的像素为单位。台面是单向落脚面，向上可以穿过。
const W:=1672.
const H:=941.
const G:=1780.
var ground_y:=884.
# 最长的奔跑帧由臀部到尾尖约 116，扑跃帧的耳尖距脚底约 120。
# 约束真实落脚点和腾空上限，追击、触碰与绘制共用位置。
const SIDE:=118.
const CEILING:=130.
const STRING:=0
const BIRD:=1
const MOUSE:=2
const Places=preload("res://scripts/places.gd")
var boards:Array=[]
var posts:Array=[]
var kinds:Array=[]
var place:=-1
var gravity:=G
var jump_g:=G
var train_x:=0.
var perk_time:=0.
var response:=""
var effect_at:=Vector2.ZERO
var cooldown:=0.
var lift:=false
var zip:=-1
var zip_t:=0.
var used:=0
var ride_time:=0.
var drift:=0.
var launch_arc:=0.
var stations:Array[Vector2]=[]
var exits:Array[Vector2]=[]
var rise_x:=742.
var burst:=0.
var links:Array=[]
var mode:=0
var started:=false
var paused:=false
var won:=false
var elapsed:=0.
var celebrate:=0.
var clock:=0.
var player:=Vector2.ZERO
var velocity:=Vector2.ZERO
var cursor:=Vector2.ZERO
var grip:=Vector2.ZERO
var held:=Vector2.ZERO
var direction:=-1.
var jump_buf:=0.
var grace:=0.
var cd:=0.
var through:=0.
var grounded:=-1
var post:=-1
var flight:=1.
var cat:=Vector2.ZERO
var face:=1.
var speed:=0.
var stride:=0.
var surface:=0
var dst:=0
var launch:=Vector2.ZERO
var finish:=Vector2.ZERO
var leap_time:=0.
var duration:=0.
var windup:=0.
var landing:=0.
var height:=0.
var jumps:=0
var steps:=0
var last_stride:=-1
var path:Array[int]=[]
var caught_at:=Vector2.ZERO
var sound

func _init() -> void:
	set_place(0)

func _build_network() -> void:
	links.clear()
	for i in boards.size():
		var b:Vector3=boards[i]
		var edges:Array[int]=[]
		for j in boards.size():
			var q:Vector3=boards[j]
			var gap:=maxf(0.,maxf(q.x-b.y,b.x-q.y))
			var up:=365. if place==0 else 269.
			if place==4 and kinds[i]=="pillow":up=436.
			if place==1 and i==3 and j in [9,11]:up=552.
			# 列车平移时只用持续能到达的边，不以当前车头位置当作固定跳台。
			if place==3 and (i==10 or j==10):
				if (j if i==10 else i) in [2,3,7,8]:edges.append(j)
			elif i!=j and q.z-b.z>=-up and q.z-b.z<=365 and gap<=(310 if place==0 else 230):edges.append(j)
		links.append(edges)

func _reset_feature() -> void:
	cooldown=0.
	perk_time=0.
	response=""
	lift=false
	zip=-1
	zip_t=0.
	burst=0.
	train_x=0.
	launch_arc=0.
	used=0
	ride_time=0.
	drift=0.

func set_place(id:int) -> void:
	if id==place:return
	var resume:=started
	var old_ground:=grounded>=0 or post>=0
	place=clampi(id,0,Places.ROOMS.size()-1)
	var world:Dictionary=Places.ROOMS[place]
	boards=world.walk.duplicate()
	posts=world.climb
	ground_y=boards[0].z
	kinds=world.kind
	gravity=980. if place==0 else G
	stations.clear()
	exits.clear()
	_reset_feature()
	match place:
		2:
			stations=[Vector2(149,boards[1].z-48),Vector2(1487,boards[6].z-48)]
			exits=[stations[1],stations[0]]
		5:
			stations=[Vector2(237,boards[3].z-43),Vector2(1385,boards[9].z-43)]
			exits=[Vector2(1332,boards[7].z-43),Vector2(317,boards[1].z-43)]
	_build_network()
	if not resume:
		reset(mode)
		return
	surface=_under(cat)
	cat.y=boards[surface].z
	cat.x=clampf(cat.x,maxf(SIDE,boards[surface].x+22),minf(W-SIDE,boards[surface].y-22))
	dst=surface
	path=[surface]
	windup=0.
	duration=0.
	speed=0.
	landing=.12
	post=-1
	through=0.
	grounded=-1
	if won:
		player=paw()
		caught_at=player
	elif mode==MOUSE and old_ground:
		grounded=_under(player+Vector2(0,20))
		player.y=boards[grounded].z-20.
		velocity.y=0.

func _effect(msg:String,at:Vector2) -> void:
	used+=1
	response=msg
	effect_at=at
	perk_time=1.05
	s("bell",-5.,1.06)

func near_station() -> int:
	for i in stations.size():
		if player.distance_to(stations[i])<112:return i
	return -1

func action() -> void:
	if paused or won or cooldown>0 or zip>=0:return
	var i:=near_station()
	if i<0:return
	start()
	grounded=-1
	post=-1
	jump_buf=0.
	velocity=Vector2.ZERO
	if place==2:
		player=exits[i]+Vector2(0,28 if mode==MOUSE else 0)
		if mode==MOUSE:grounded=6 if i==0 else 1
		if mode==STRING:_leash()
		_effect("穿过月门",player)
		cooldown=1.2
	elif place==5:
		zip=i
		zip_t=0.
		direction=signf(exits[i].x-stations[i].x)
		_effect("滑索出发",player)
		s("brush",-3.)

func _leash() -> void:
	grip=Vector2(player.x,maxf(88.,player.y-121))
	cursor=grip

func zip_point(k:int,t:float) -> Vector2:
	return stations[k].lerp(exits[k],t)+Vector2(0,104.*t*(1.-t))

func unhook() -> void:
	if zip<0:return
	zip=-1
	cooldown=.45
	velocity=Vector2(direction*291.,-172.)
	grace=.11
	if mode==STRING:_leash()
	s("leap",-4.)

func _train(dt:float) -> void:
	var pos:=206.*sin(elapsed*1.09)
	var move:=pos-train_x
	train_x=pos
	var train:Vector3=Places.ROOMS[place].walk[10]
	boards[10]=train+Vector3(pos,pos,0)
	if grounded==10:
		if ride_time==0.:_effect("搭上列车",player)
		ride_time+=dt
		player.x+=move
		drift+=absf(move)
	if surface==10 and not air():
		cat.x+=move
		if windup>0:launch.x+=move
	if dst==10 and duration>0:
		finish.x+=move

func _pad(x:float,y:float,from_y:float) -> bool:
	if place!=4 or cooldown>0 or held.y>0:return false
	for i in [1,3,7]:
		var b:Vector3=boards[i]
		if x>b.x and x<b.y and from_y<=b.z and y>=b.z:
			burst=.41
			cooldown=.95
			_effect("软垫弹跳",Vector2(x,b.z))
			s("leap",-1.,1.32)
			return true
	return false

func _bubble(dt:float) -> void:
	if place!=1:return
	var inside:=absf(player.x-rise_x)<85 and player.y>178 and player.y<802 and held.y<=0 and cooldown<=0
	if inside:
		if not lift:_effect("气泡上浮",player)
		post=-1
		grounded=-1
		velocity.y=move_toward(minf(velocity.y,-172.),-430.,dt*2600.)
		if mode==STRING:
			cursor.y=maxf(88.,cursor.y-dt*412.)
			grip.y=cursor.y
		if player.y<192:cooldown=1.1
	lift=inside

func s(id:String,gain:=0.,pitch:=1.) -> void:
	if sound!=null:sound.play(id,gain,pitch)

func reset(choice:int) -> void:
	mode=choice
	started=false
	won=false
	paused=false
	elapsed=0.
	celebrate=0.
	clock=0.
	through=0.
	held=Vector2.ZERO
	_reset_feature()
	boards=Places.ROOMS[place].walk.duplicate()
	var spawn:int=Places.ROOMS[place].spawn
	var perch:Vector3=boards[spawn]
	cursor=Vector2(1016,350)
	grip=cursor
	player=[grip+Vector2(0,129),Vector2(1246,350),Vector2((perch.x+perch.y)*.5,perch.z-20)][mode]
	grounded=spawn if mode==MOUSE else -1
	post=-1
	direction=-1
	velocity=Vector2.ZERO
	flight=1.
	jump_buf=0.
	grace=0.
	cd=0.
	cat=Vector2(338,ground_y)
	face=1
	speed=0
	stride=0
	steps=0
	jumps=0
	surface=0
	dst=0
	landing=0.
	windup=0.
	duration=0.
	leap_time=0.
	last_stride=-1
	path=[0]

func start() -> void:
	if not started:
		s(["bell","chirp","squeak"][mode],-3.)
		started=true

func steer(v:Vector2,jump:=false) -> void:
	if won or paused or mode==STRING:return
	held=v
	if v!=Vector2.ZERO or jump:start()
	if jump:jump_buf=.14

func lure(p:Vector2) -> void:
	if won or paused or mode!=STRING:return
	cursor=p.clamp(Vector2(54,88),Vector2(W-54,793))
	start()

func _under(at:Vector2) -> int:
	var y:=10000.
	var idx:=0
	for i in boards.size():
		var b:Vector3=boards[i]
		if b.x<=at.x and b.y>=at.x and b.z>=at.y-1. and b.z<y:
			idx=i
			y=b.z
	return idx

func _mouse(dt:float) -> void:
	var old:=player
	var attached:=post>=0
	if held.y!=0 and cd<=0:
		for i in posts.size():
			var p:Vector3=posts[i]
			var base:=player.y+20
			if absf(player.x-p.x)<27 and base>=p.y-5 and base<=p.z+4 and ((base>p.y+1 and held.y<0) or (base<p.z-1 and held.y>0)):
				post=i
				break
	if post>=0:
		var p:Vector3=posts[post]
		velocity=Vector2.ZERO
		grounded=-1
		grace=.11
		var end:=player.y+20+held.y*262.*dt
		player.x=move_toward(player.x,p.x,dt*271)
		player.y=clampf(end,p.y,p.z)-20
		if end<=p.y or end>=p.z or held.x!=0. or jump_buf>0.:
			post=-1
			cd=.13
			if end<=p.y or end>=p.z:
				grounded=_under(player+Vector2(0,20))
				if absf(boards[grounded].z-player.y-20)>2:grounded=-1
		else:
			if not attached:s("brush",-4.)
			return
	if grounded>=0:grace=.093
	if held.y>0 and grounded>0 and cd<=0 and through<=0:
		through=.144
		player.y+=5
		grounded=-1
		grace=0.
	if jump_buf>0 and grace>0:
		velocity.y=-881. if place==0 else -989.
		if place==0:_effect("月面跳跃",player)
		jump_buf=0.
		grace=0.
		cd=.15
		through=0.
		grounded=-1
		s("squeak",-6.)
		s("leap",-2.,1.32)
	if held.x!=0:direction=signf(held.x)
	velocity.x=move_toward(velocity.x,held.x*397.,dt*(2460. if grounded>=0 else 1610.))
	velocity.y=minf(1120,velocity.y+gravity*dt)
	player+=velocity*dt
	player.x=clampf(player.x,60.,W-60.)
	if player.y<95:player.y=95;velocity.y=maxf(0.,velocity.y)
	var floor_id:=-1
	var y:=10000.
	if velocity.y>=0:
		for i in boards.size():
			var b:Vector3=boards[i]
			if i!=0 and through>0:continue
			if b.z>=old.y+19.96 and player.y+20>=b.z and b.z<y and player.x>=b.x and player.x<=b.y:
				floor_id=i
				y=b.z
	if floor_id>=0 and grounded!=floor_id and velocity.y>190 and _pad(player.x,player.y+20.,old.y+20.):
		player.y=boards[floor_id].z-20.
		velocity.y=-1260.
		grounded=-1
		grace=0.
		return
	if floor_id>=0 or player.y>=ground_y-20:
		if grounded<0 and velocity.y>203:s("step",-1.,1.63)
		if floor_id<0:floor_id=0
		player.y=boards[floor_id].z-20.
		velocity.y=0
	grounded=floor_id

func _player(dt:float) -> void:
	cooldown=maxf(0.,cooldown-dt)
	perk_time=maxf(0.,perk_time-dt)
	burst=maxf(0.,burst-dt)
	if zip>=0:
		zip_t=minf(1.,zip_t+dt*.76)
		player=zip_point(zip,zip_t)
		if mode==STRING:_leash()
		if zip_t>=1.:unhook()
		return
	var old:=player
	_bubble(dt)
	grace-=dt
	cd-=dt
	through-=dt
	flight+=dt
	match mode:
		STRING:
			grip=grip.move_toward(cursor,dt*1870.)
			var pull:=grip+Vector2(0,87 if place==0 else 121)-player
			velocity+=(pull*(54. if place==0 else 91.)-velocity*(5.2 if place==0 else 9.3))*dt
			var delta:=(player+velocity*dt-grip).limit_length(155)
			if delta.length()>154:
				var axis:=delta.normalized()
				velocity-=axis*maxf(0.,velocity.dot(axis))
			player=(grip+delta).clamp(Vector2(54,114),Vector2(W-54,ground_y-32.))
			if velocity.length()>646 and cd<0:
				s("bell",-8.)
				cd=.52
		BIRD:
			if jump_buf>0 and cd<=0:
				flight=0.
				velocity.y=-355. if place==0 else -415.
				cd=.172
				s("wing",-2.)
				jump_buf=0.
			if held.x!=0:direction=signf(held.x)
			velocity.x=move_toward(velocity.x,held.x*448.,dt*1470.)
			velocity.y=clampf(velocity.y+dt*(1012.+held.y*833.)*(.51 if place==0 else 1.),-505.,505.)
			player+=velocity*dt
			player.x=clampf(player.x,62.,W-62.)
			if player.y<110 or player.y>ground_y-40.:
				velocity.y=0.
				player.y=clampf(player.y,110,ground_y-40.)
		MOUSE:_mouse(dt)
	if mode!=MOUSE and velocity.y>25. and _pad(player.x,player.y+24,old.y+24.):
		velocity.y=-740.
		if mode==STRING:
			cursor.y=maxf(88.,cursor.y-223.)
			grip.y=cursor.y

	jump_buf=maxf(0.,jump_buf-dt)

func _goal() -> int:
	if mode==MOUSE and grounded>=0:return grounded
	var best:=INF
	var id:=0
	var look:=player+velocity.limit_length(385)*.13
	for i in boards.size():
		var b:Vector3=boards[i]
		var dx:=absf(look.x-clampf(look.x,b.x+15,b.y-15))
		var h:=b.z-look.y
		if h < -12. and i!=0:continue
		# 正下方的落脚点通常比头顶更好，留出扑跃的高度。
		var cost:=dx*1.24+absf(h-67)*.62+maxf(0.,-h)*1.35
		if i==surface:cost-=24
		if cost<best:best=cost;id=i
	return id

func route(from:int,to:int) -> int:
	if from==to:return to
	var next:=[from]
	var hint:={from:from}
	while not next.is_empty():
		var a:int=next.pop_front()
		for q in links[a]:
			if hint.has(q):continue
			hint[q]=q if a==from else hint[a]
			if q==to:return hint[q]
			next.append(q)
	return from

func _set_jump(next:int,x:float,peak:float) -> void:
	launch_arc=0.
	launch=cat
	dst=next
	finish=Vector2(clampf(x,SIDE,W-SIDE),boards[dst].z)
	var delta:=finish-launch
	height=maxf(maxf(-delta.y,0)+39.,peak)
	jump_g=gravity
	if place==0:height+=52.
	if place==4 and kinds[surface]=="pillow" and next!=surface:
		height+=67.
		_effect("借力起跳",cat)
	elif place==1 and surface==3 and next in [9,11]:
		jump_g=1310.
		_effect("乘着气泡",cat)
	height=minf(height,cat.y-CEILING)
	var up:=sqrt(2.*height/jump_g)
	var down:=sqrt(2.*maxf(0.,height+delta.y)/jump_g)
	duration=up+down
	leap_time=0.
	windup=.124
	speed=0.
	if absf(delta.x)>8:face=signf(delta.x)
	jumps+=1

func air() -> bool:
	return duration>0 and windup<=0.

func vertical() -> float:
	return jump_g*leap_time-sqrt(2.*height*jump_g)

func _advance_cat(dt:float) -> void:
	if windup>0:
		windup=maxf(0.,windup-dt)
		if windup<=0:
			s("leap",-2.)
			if sound!=null and (jumps==1 or jumps%3==0):sound.react("pursue",.52,true)
		return
	if air():
		leap_time=minf(duration,leap_time+dt)
		cat.x=clampf(lerpf(launch.x,finish.x,leap_time/duration)+launch_arc*sin(PI*leap_time/duration),SIDE,W-SIDE)
		cat.y=launch.y+leap_time*(.5*jump_g*leap_time-sqrt(2.*height*jump_g))
		if leap_time>=duration:
			cat=finish
			surface=dst
			path.append(surface)
			if path.size()>64:path.pop_front()
			landing=.13
			speed=0.
			duration=0.
			s("land",-3.)
		return
	if landing>0:
		landing-=dt
		return
	if won or elapsed<.44:return
	var here:Vector3=boards[surface]
	var node:=route(surface,_goal())
	var lead:=clampf(player.x+velocity.x*.155,60.,1610.)
	var x:=clampf(lead,here.x+23.,here.y-23.)
	var jump_x:=0.
	if node!=surface:
		var b:Vector3=boards[node]
		var entry:=clampf(lead,b.x+33.,b.y-33.)
		jump_x=clampf(cat.x+clampf(entry-cat.x,-265.,265.),b.x+33.,b.y-33.)
		x=clampf(jump_x,here.x+25.,here.y-25.)
		if absf(cat.x-jump_x)<=(396 if place==0 or (place==3 and (node==10 or surface==10)) else 302):
			_set_jump(node,jump_x,69.)
			return
	elif absf(player.x-cat.x)<272. and (cat.y-player.y>83. or absf(player.x-cat.x)>65.):
		var dest:=clampf(lead-face*19.,here.x+21,here.y-21)
		var reach:=player.x-dest
		if absf(reach)>54. and absf(dest-cat.x)>6.:
			# 先走到平台边缘再向外探身。短距离扑空不能在原地连续起跳。
			x=dest
		else:
			_set_jump(surface,dest,clampf(cat.y-player.y-53,48,451))
			if absf(reach)>54.:
				face=signf(reach)
				launch_arc=face*clampf(absf(player.x-cat.x)-51,0.,230.)
			return
	elif absf(player.x-cat.x)<65. and velocity.length()<75.:
		# 目标停在脚边时，留出一只前臂的距离，再转身用爪尖接住。
		var side:=1. if player.x>=cat.x else -1.
		if lead-side*40.<here.x+20. or lead-side*40.>here.y-20.:side=-side
		x=clampf(lead-side*40.,here.x+20.,here.y-20.)
	x=clampf(x,SIDE,W-SIDE)
	var diff:=x-cat.x
	var max_speed:=minf(553.,345.+elapsed*10.)
	speed=move_toward(speed,clampf(diff*7.,-max_speed,max_speed),dt*1830.)
	if absf(diff)<2.5 and absf(speed)<60:speed=0
	if absf(player.x-cat.x)<65. and absf(speed)<235. and absf(player.x-cat.x)>1.:face=signf(player.x-cat.x)
	elif absf(speed)>24:face=signf(speed)
	elif absf(player.x-cat.x)>8:face=signf(player.x-cat.x)
	cat.x=clampf(cat.x+speed*dt,maxf(here.x+20,SIDE),minf(here.y-20,W-SIDE))
	stride+=absf(speed)*dt/187.
	if absf(speed)>53 and floori(stride*2)!=last_stride:
		last_stride=floori(stride*2)
		steps+=1
		s("step",-6.,1.05)

func snout() -> Vector2:
	if air():
		return cat+Vector2(face*57.,-54.+clampf(vertical()*.059,-28,23))
	return cat+Vector2(face*51.,-49.)

func paw() -> Vector2:
	if air():return cat+Vector2(face*73.,-49.+clampf(vertical()*.066,-35,34))
	return cat+Vector2(face*37.,-21.)

func step(dt:float) -> void:
	if paused:return
	clock+=dt
	if not started:return
	if won:
		celebrate+=dt
		if air() or landing>0:_advance_cat(dt)
		player=player.lerp(paw(),1.-exp(-19*dt))
		return
	elapsed+=dt
	if place==3:_train(dt)
	_player(dt)
	_advance_cat(dt)
	if elapsed>.62 and (player.distance_to(paw())<40. or player.distance_to(snout())<43. or (player-cat+Vector2(0,38)).length()<32.):
		won=true
		zip=-1
		caught_at=player
		velocity=Vector2.ZERO
		speed=0.
		if windup>0:windup=0;duration=0
		if sound!=null:sound.react("caught")
		s("win",-6.)

