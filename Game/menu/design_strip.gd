extends RefCounted
## Compact five-position selector. The hit test and draw pass share the
## same virtual coordinates. Full-resolution artwork belongs to Vehicle.
const Lang = preload("res://i18n/language.gd")
const Profile = preload("res://core/profile.gd")
const UI = preload("res://ui/style.gd")
const Cards = preload("res://menu/cards.gd")
const Hints = preload("res://menu/unlock_hints.gd")
const Designs = Profile.Designs
const TOP := 495.
const TILE := 70.
const FIRST := 106.
const LEFT := -2
const RIGHT := -3
const NONE := -1
var samples: Array[Texture2D] = []
var car := -1


static func hit(at:Vector2) -> int:
	if not Rect2(68.,TOP-3.,430.,39.).has_point(at):return NONE
	if at.x<FIRST:return LEFT
	if at.x>=FIRST+TILE*Designs.COUNT:return RIGHT
	return floori((at.x-FIRST)/TILE)


func select(model:int) -> void:
	if car==model:return
	car=model
	samples.clear()
	if model<0 or DisplayServer.get_name()=="headless":return
	for id in range(Designs.FIRST_KIT,Designs.COUNT):
		var path:=Designs.pattern(model,id)
		samples.append(load(path.get_base_dir()+"/chips/"+path.get_file()) as Texture2D)


func tile(c:Control,x:float,y:float,id:int,selected:bool) -> void:
	var locked:=not Profile.paint_open(car,id)
	var border:Color=(UI.GOLD if locked else UI.WHITE) if selected else Color("375477")
	UI.slab(c,x,y,64,34,border,.15)
	var edge:=3. if selected else 1.
	var left:=x+edge
	var top:=y+edge
	var w:=64.-2.*edge
	var h:=34.-2.*edge
	if not Designs.modified(id) or samples.is_empty():
		UI.slab(c,left,top,w,h,Designs.primary(car,id),.15)
		UI.slab(c,left+13.,top,13.,h,Designs.accent(car,id),.42)
		UI.slab(c,left+29.,top,3.,h,Color("fffff1"),.42)
	else:
		var b:=Vector2(left,top+h)
		var a:=Vector2(left+h*.15,top)
		var side:=Vector2(w,0)
		c.draw_primitive(PackedVector2Array([a,a+side,b+side,b]),PackedColorArray([Color.WHITE]),
			PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),samples[id-Designs.FIRST_KIT])
	if locked:
		var badge:=Vector2(x+51.,y+18.)
		c.draw_circle(badge,11.,Color("021026e9"),true,-1.,true)
		c.draw_arc(badge+Vector2.UP,3.8,PI,TAU,12,border if selected else UI.WHITE,1.95,true)
		c.draw_rect(Rect2(badge-Vector2(5.5,1.5),Vector2(11.,8.)),border if selected else UI.WHITE)
		c.draw_circle(badge+Vector2(0.,2.),1.3,UI.NIGHT)


func draw(c:Control,y:float,shown:int,goal:String) -> void:
	var previewing:=not goal.is_empty()
	var color:=UI.GOLD if previewing else UI.AQUA
	UI.type(c,Vector2(70.,y+486.),Designs.TYPES[shown].to_upper(),16,UI.AQUA,true)
	var name_text:=Designs.title(car,shown).to_upper()
	UI.type(c,Vector2(153.,y+486.),name_text,Cards.fit(name_text,219.,18),UI.WHITE,true)
	var state:="PREVIEW" if previewing else Lang.text("%d / %d UNLOCKED")%[1+Profile.paint_count(car),Designs.COUNT]
	UI.type(c,Vector2(493.,y+485.),state,14,color,true,1.)
	for i in Designs.COUNT:
		tile(c,FIRST+i*TILE,y+TOP,i,shown==i)
	for direction in [-1,1]:
		var x:=69. if direction<0 else 458.
		UI.slab(c,x,y+TOP,32.,34.,Color("163857"),.15)
		var tip:=Vector2(x+18.+direction*3.,y+TOP+17.)
		c.draw_polyline(PackedVector2Array([tip+Vector2(-direction*7.,-8.),tip,tip+Vector2(-direction*7.,8.)]),UI.WHITE,3.,true)
	if previewing:
		Hints.locked_paint(c,y,goal)
	elif Designs.modified(shown):
		var lines:=Designs.equipment(car,shown)
		for i in lines.size():
			var line:=lines[i]
			UI.type(c,Vector2(72.,y+558.+i*24.),line,Cards.fit(line,418.,17,false),UI.WHITE if i==0 else UI.MUTED)
