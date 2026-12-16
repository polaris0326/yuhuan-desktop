extends RefCounted

# 外观编号与旧配置一致，选择器统一按画册的顺序展示。
const ORDER:=[3,0,1,2,4]
const TAGS:=["A","B","C","AB","Ink"]
const LABELS:=["半写实","立体动画风","短腿 Q 版","自然立体","手绘插画"]
const CENTER:=[Vector2(308,211),Vector2(332,328),Vector2(344,355),Vector2(337,212),Vector2(348,237)]
const SPAN:=[540.,674.,737.,540.,544.]
const PAPER:=[Color("f7e5cc"),Color("f9dfd4"),Color("d4ebe8"),Color("f6deae"),Color("e4e6cf")]
var textures:={}

func draw(c:CanvasItem,id:int,p:Vector2,r:float) -> void:
	if not textures.has(id):textures[id]=load("res://assets/sprites/"+TAGS[id]+".png")
	var tex:Texture2D=textures[id]
	var pts:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for k in 64:
		var v:=Vector2.RIGHT.rotated(TAU*k/64.)
		pts.append(p+v*r)
		uv.append((CENTER[id]+v*SPAN[id]*.5)/tex.get_size())
	c.draw_circle(p,r,PAPER[id],true,-1,true)
	c.draw_polygon(pts,PackedColorArray([Color.WHITE]),uv,tex)

