extends "res://scripts/walk_rig.gd"

const Rhythm=preload("res://scripts/patrol_rhythm.gd")
var seated:=0.

func bind(coat) -> void:
	super.bind(coat)
	# 侧身趴低时，耳尖不能钉在站姿原位。头顶和两侧耳根随颅骨转动，颈后仍与肩线衔接。
	for i in weights.size():
		var p:=base[i] if i<base.size() else fixed[i-base.size()]
		var crown:=smoothstep(.0,17.,eyes[0].y-p.y)*(1.-smoothstep(17.,38.,p.x-eyes[0].x))
		weights[i].z=maxf(weights[i].z,crown)

func _envelope(t:float,a:float,b:float,c:float,d:float) -> float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

# 走路时四脚依次着地。小跑改为对角脚结伴，缩短支撑时间，步幅变大而脚掌不拉长。
func _step(p,kind:int) -> void:
	var trot:=kind in [Rhythm.TROT,Rhythm.CHASE]
	var contact:=.355 if trot else (.62 if kind==Rhythm.TRACE else .54)
	for i in 4:
		var offset:float=[.5,.039,0.,.539][i] if trot else [.5,.72,0.,.22][i]
		var t:=fposmod(p.stride+offset,1.)
		var swing:=clampf((t-contact)/(1.-contact),0.,1.)
		var x:float=p.walk_unit*(t-contact*.5-smoothstep(0.,1.,swing))
		var lift:=height*(1.15 if trot else (.74 if kind==Rhythm.TRACE else 1.))
		pads[i]=Vector2(x,-lift*sin(swing*PI)**2)*p.drive
	var pace:float=p.beat.pulse
	var wave:=sin(p.stride*TAU*2.-.52)
	if trot:
		var spring:=smoothstep(.31,1.,pace)
		chest+=Vector2(-2.,2.1+1.62*wave)*spring
		hip+=Vector2(.9,1.+2.07*wave)*spring
		neck+=Vector2(-2.9,2.1-.92*wave)*spring
		head_angle-=.102*spring
		tail+=Vector2(-2.6,-6.+2.2*sin(p.stride*TAU-.62))*spring
		tip_wave-=.084*spring

func _nose(k:float,t:float,short:float) -> void:
	var trail:=sin(2.*TAU*t-.35)
	neck+=Vector2(-3.6+2.7*trail,12.5+2.6*trail)*k*short
	head_angle=lerpf(head_angle,(-.439-.059*trail)*(.80 if skin==2 else 1.),k)
	chest+=Vector2(-2.6,5.1)*k*short
	hip.y-=1.1*k
	tail.y-=9.*k
	ear_twist+=Vector2(.9,-3.1)*k
	pupil=lerpf(pupil,-.39,k)

func _look(k:float,t:float,lead:int,short:float) -> void:
	var reach:=smoothstep(.18,.51,t)*(1.-smoothstep(.58,.83,t))*k
	var tilt:=sin(PI*t)
	ear_twist+=Vector2(-1.65,3.9)*k
	pupil=lerpf(pupil,.73,k)
	head_angle=lerpf(head_angle,.19+.082*tilt,k)
	neck+=Vector2(3.9,-6.-1.8*tilt)*k*short
	chest+=Vector2(2.1,-1.7)*k
	pads[lead]+=Vector2(-7.5,-height*1.22)*reach
	tail.y+=(-7.7+4.3*sin(4.*PI*t))*k

func _stretch(k:float,t:float,short:float) -> void:
	# 先探出两爪，后压低肩胛。前掌仍贴地，臀部与尾尖迟半拍抬起。
	var extension:=_envelope(t,.04,.28,.69,.94)
	var arch:=_envelope(t,.15,.43,.61,.86)
	var reach:=extension*short
	pads[0].x-=16.*reach
	pads[2].x-=12.*reach
	pads[1].x+=2.4*k
	chest+=Vector2(-6.5*reach,13.*arch*short)
	hip+=Vector2(1.85*k,-4.6*arch*short)
	neck+=Vector2(-4.7,10.6)*arch*short
	head_angle=lerpf(head_angle,-.34 if skin==2 else -.423,arch)
	blink=maxf(blink,.86*_envelope(t,.29,.42,.59,.75))
	tail+=Vector2(-5.,-12.)*arch
	tip_wave-=.12*arch
	squash+=.49*arch

func _crouch(k:float,t:float,short:float) -> void:
	var wiggle:=sin(t*TAU*2.3)*k
	neck+=Vector2(-4.2,7.8)*k*short
	head_angle=lerpf(head_angle,-.23,k)
	ear_twist+=Vector2(1.4,-2.9)*k
	chest+=Vector2(-1.5,7.1)*k*short
	hip+=Vector2(wiggle*2.55,4.6*k+1.06*wiggle)*short
	tail+=Vector2(-2.6*k,6.6*k-3.2*wiggle)
	tip_wave+=.108*wiggle
	pads[0].x-=3.2*k
	pads[2].x-=2.5*k
	squash+=.41*k

func follow(p) -> void:
	seated=0.
	pose(p.time,p.stride,p.drive,p.turn,p.coil,p.airborne,p.pitch,p.sway,p.turn_phase)
	var u:=clampf(p.age/maxf(.01,p.span),.0,1.)
	var short:float=[.94,.84,.67,1.,.87][skin]
	var k:=_envelope(u,.035,.29,.66,.95)
	var lead:int=p.beat.lead
	match p.phase:
		p.WAIT:
			match p.beat.rest:
				Rhythm.SEAT:
					var settle:=minf(1.23,p.span*.31)
					seated=_envelope(p.age,settle-.10,settle+.39,p.span-settle-.39,p.span-settle+.10)
				Rhythm.BOW:_stretch(k,u,short)
				Rhythm.LISTEN:_look(.8*k,u,lead,short)
				Rhythm.SMELL:_nose(k,u*1.34,short)
				Rhythm.WATCH:_crouch(k,u,short)
		p.RUN:
			_step(p,p.beat.gait)
			match p.beat.gait:
				Rhythm.TRACE:_nose(.82*k,u,short)
				Rhythm.CHASE:_crouch(_envelope(u,.01,.13,.26,.49),u,short)
				Rhythm.PAUSE:
					var look:=_envelope(u,.30,.45,.56,.72)
					_look(look,clampf((u-.30)/.42,.0,1.),lead,short)
				Rhythm.STROLL:
					neck.y-=2.4*k*sin(2.*PI*u)
					tip_wave+=.091*k
		p.PREP:
			neck.y+=3.1*p.coil
			if p.beat.jump==Rhythm.POUNCE:
				_crouch(_envelope(u,.0,.28,.47,.83)*.72,u,short)
				hip.x+=1.9*sin(u*TAU*2.)*p.coil
		p.FLY:
			var leap:float=p.airborne*short
			var forward:=smoothstep(.28,.76,u)
			if p.beat.jump==Rhythm.HOP:
				pads[0].x+=5.6*leap
				pads[2].x+=4.2*leap
				head_angle+=.11*leap
			elif p.beat.jump==Rhythm.POUNCE:
				chest.x-=4.9*leap
				neck+=Vector2(-2.6,3.2)*leap
				head_angle-=.145*leap
				pads[0].x-=6.2*leap
				pads[2].x-=4.3*leap
			pads[1].x-=7.2*leap*forward
			pads[3].x-=6.4*leap*forward
			tip_wave+=.13*leap*sin(PI*(u-.61))
		p.LAND:
			# 前脚先卸力，后腰与蓬尾跟随落下。
			var settle:=_envelope(u,.13,.39,.46,.94)
			chest.y+=1.7*p.coil
			hip.y+=3.2*settle
			neck.y+=2.4*p.coil-1.4*settle
			tail.y-=7.1*settle
			head_angle-=.084*settle
	if skin in [1,2]:
		# 蓬松尾巴本来就翘得高，收住竖直伸长，摆动留给尾梢。
		tail.y+=.54*maxf(0.,-tail.y-11.)
