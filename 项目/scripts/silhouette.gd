extends RefCounted

# 画册顺序是自然立体、半写实、动画、短腿、手绘。配置仍沿用早期图集编号。
const NATURAL:=3
const REALISTIC:=0

static func matched(style:int) -> bool:
	return style==NATURAL or style==REALISTIC

# 侧身图里需要留出腿和腹线之间的空间。按每张姿态原画的腰线、肩和骨盆分别标定。
# 肩线和后腿之间的体深变化用平滑过渡，腕部、趾尖和尾尖保持定位。
static func belt(q:float,a:float,b:float,c:float,d:float) -> float:
	return smoothstep(a,b,q)*(1.-smoothstep(c,d,q))

static func seated(style:int,id:int,q:Vector2) -> Vector2:
	if not matched(style):return Vector2.ZERO
	var natural:=style==NATURAL
	if id==0:
		# 坐姿锁定为 0.9.1 的形状，包含键鼠模仿和长按互动。
		var factor:=1. if natural else .91
		var x:=q.x-(.386 if natural else .304)
		var level:=smoothstep(.40,.66,q.y)*(1.-smoothstep(.804,.972,q.y))
		var edge:=smoothstep(.095,.284,absf(x))*(1.-smoothstep(.346,.508,x))
		return Vector2(-signf(x)*level*edge*factor*.0275,0.)
	var x:=q.x
	var y:=q.y
	var dx:=0.
	var dy:=0.
	match id:
		1:
			# 桌面、巡航停下和猫屋停步复用 0.9.1 站姿的腰腹曲线。
			var factor:=1. if natural else .91
			var zone:=smoothstep(.233,.411,q.x)*(1.-smoothstep(.554,.751,q.x))
			return Vector2(0.,(.499-y)*.075*factor*zone*(1.-smoothstep(.75,.92,y)))
		2:
			# 垂爪睡时背部放松，头枕在前爪上，另一只前爪自然垂下。
			dy=.046*belt(x,.24,.455,.737,.994)*(1.-smoothstep(.0,.53,y))
			dy-=.009*belt(x,.43,.582,.76,.984)*smoothstep(.315,.563,y)
		3:
			# 贴地观察和吃喝共用腹线。避免改变下巴、舌头和前爪与碗的位置。
			dy=.089*belt(x,.21,.47,.59,.777)*(1.-smoothstep(.0,.812,y))
			dy-=.043*belt(x,.314,.483,.526,.627)*smoothstep(.43,.907,y)
			dx=-.011*belt(x,.543,.682,.744,.89)*belt(y,.03,.24,.641,.92)
		4:
			# 拍球时收腰，保持伸出的前腿以及两只支撑脚接触面。
			dy=.057*belt(x,.317,.527,.615,.776)*(1.-smoothstep(.027,.494,y))
			dy-=.051*belt(x,.447,.589,.654,.774)*belt(y,.246,.677,.767,.96)
			dx=-.011*belt(x,.519,.671,.744,.879)*belt(y,.081,.35,.512,.787)
		5:
			# 站起挥爪时以胸骨为中心单独调整两侧，抬起的前臂不参与。
			var center:=.428 if natural else .404
			var h:=x-center
			var flank:=smoothstep(.038,.222,absf(h))*(1.-smoothstep(.25,.41,h))
			dx=-signf(h)*flank*belt(y,.316,.594,.788,.961)*.037
		6:
			# 蜷起时将背线压低到肩和尾根之间，保留落在地面上的围脖和尾巴。
			dy=.103*belt(x,.14,.432,.727,1.042)*(1.-smoothstep(.018,.815,y))
			dx=-.025*smoothstep(.731,.982,x)*belt(y,.081,.321,.62,.936)
	return Vector2(dx,dy)
