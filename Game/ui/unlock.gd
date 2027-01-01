extends Control
## A reveal is created on confirmation, never while the driver can still
## be racing. The board keeps ownership, buttons and continuation state.
const Lang = preload("res://i18n/language.gd")
const UI=preload("res://ui/style.gd")
const Cards=preload("res://menu/cards.gd")
const Glyphs=preload("res://ui/glyphs.gd")
const Profile=preload("res://core/profile.gd")
const Prizes=preload("res://core/prizes.gd")
const Vehicle=preload("res://race/vehicle.gd")
const Showroom=preload("res://menu/showroom.gd")
const Course=preload("res://race/course.gd")
const Seating=preload("res://race/seating.gd")
const Tour=Course.Tour
const Unlocks=Profile.Unlocks
var reveal_angle:=2.36
var studio:Showroom
var view:SubViewport
var artwork:Texture2D
var kind:=""
var label:=""
var name_text:=""
var source:=""
var detail:=""
var equipment:=PackedStringArray()
var collection:=""
var total:=0
var have:=0
var position_in_set:=0
var quantity:=0
var id:=0
var age:=0.
var ink:=UI.AQUA
var paint_color:=UI.WHITE


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	get_viewport().size_changed.connect(resize_studio)
	resized.connect(resize_studio)


func resize_studio() -> void:
	if not view or size.y<1.:return
	var pixels:=Vector2i((size*get_viewport().get_stretch_transform().get_scale()).round()).maxi(2)
	if view.size!=pixels:view.size=pixels
	studio.frame_turntable(size.aspect())


func display_model(car: int,paint: int) -> void:
	if DisplayServer.get_name()=="headless":return
	if not view:
		view=SubViewport.new()
		view.world_3d=World3D.new()
		view.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE
		add_child(view)
		studio=Showroom.new()
		studio.initial_model=car
		view.add_child(studio)
		studio.set_process(false)
		view.scaling_3d_scale=Profile.Quality.render_scale(Profile.settings.quality)
		resize_studio()
	studio.show_car(car)
	studio.current.set_paint(paint)
	reveal_angle=Profile.Designs.view_angle(car,paint) if Profile.Designs.modified(paint) else 2.36
	studio.turntable.rotation.y=reveal_angle-.39
	artwork=view.get_texture()


func present(entry: Dictionary,index: int,count: int,pending: int) -> void:
	kind=entry.kind
	id=entry.id
	position_in_set=index+1
	quantity=count
	age=0.
	artwork=null
	match kind:
		Prizes.CAR:
			ink=Color(Unlocks.COLORS[Unlocks.tier(id)])
			label=Lang.text("CAR    /    ")+Vehicle.TEAMS[id].to_upper()
			name_text=Vehicle.NAMES[id]
			source=Unlocks.venue(id)
			detail="The car is ready in your garage."
			total=Vehicle.NAMES.size()
			have=Unlocks.count(Profile.records)+Unlocks.STARTERS.size()
			collection="GARAGE"
			display_model(id,0)
		Prizes.CUP:
			ink=Color(Tour.ACCENTS[id])
			label="CUP    /    "+Tour.PROFILES[id].to_upper()
			name_text=Tour.CUPS[id]
			var rule:Dictionary=Profile.TourProgress.QUALIFIERS[id]
			match rule.kind:
				"tracks":source=Lang.text("%d different tracks completed.")%rule.count
				"race":source=Course.ALL_NAMES[rule.track]+"   /   "+Unlocks.place(rule.place)
				"trial":source=Course.ALL_NAMES[rule.track]+Lang.text("   /   Time Trial")
				"cup":source=Tour.CUPS[rule.series]+"   /   "+(Lang.text("Completed") if rule.place==6 else Unlocks.place(rule.place))
			detail=Lang.text("All %d tracks are now available.")%Tour.COUNT
			total=Tour.CUPS.size()
			have=Profile.tour_progress().open_cups
			collection="CUPS"
			artwork=load("res://assets/Tracks/Cups/cup%d.res"%id)
		Prizes.PAINT:
			var model:int=entry.model
			equipment=Profile.Designs.equipment(model,id)
			paint_color=Profile.Designs.primary(model,id)
			ink=Profile.Designs.accent(model,id).lerp(UI.WHITE,.26)
			label=Lang.text(Profile.Designs.TYPES[id]).to_upper()+"    /    "+Vehicle.NAMES[model].to_upper()
			name_text=Profile.Designs.title(model,id)
			source=Course.ALL_NAMES[Unlocks.DESIGN_TASKS[model][id-1].track]
			detail=Profile.Designs.specification(model,id) if Profile.Designs.modified(id) else "You can now select this design in the garage."
			total=Profile.Designs.EXTRA
			have=Profile.paint_count(model)
			collection="DESIGNS EARNED"
			display_model(model,id)
	# All prizes have already been persisted. Let the counter catch up
	# with the reveals instead of showing the last one in advance.
	detail=Lang.text(detail)
	collection=Lang.text(collection)
	have=maxi(0,have-pending)
	set_process(true)
	queue_redraw()


func description() -> String:
	var info:=Lang.text("Unlocked. ")+label+". "+name_text+". "+source.trim_suffix(".")+". "+detail.trim_suffix(".")
	info+=Lang.text(". %s, %d of %d.")%[collection,have,total]
	return info


func _process(dt: float) -> void:
	age+=dt
	if studio and kind!=Prizes.CUP:
		var enter:=1.-pow(1.-clampf(age/.8,0.,1.),3.)
		studio.turntable.rotation.y=reveal_angle+.39*(enter-1.)+maxf(age-.8,0.)*.16
		studio.camera.v_offset=-.12*(1.-enter)
	if age<1.6 or kind==Prizes.CUP:
		queue_redraw()
		if kind==Prizes.CUP and age>1.55:set_process(false)


func shade(rect:Rect2,a:Color,b:Color,vertical:=false) -> void:
	var p:=rect.position
	var q:=rect.end
	draw_primitive(PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)]),
		PackedColorArray([a,a if vertical else b,b,b if vertical else a]),PackedVector2Array())


func unlocked(at: Vector2,k:float) -> void:
	draw_arc(at+Vector2(7,-7)*k,8*k,PI,TAU,22,UI.GOLD,4*k,true)
	draw_line(at+Vector2(-1,-7)*k,at+Vector2(-1,1)*k,UI.GOLD,4*k,true)
	draw_rect(Rect2(at+Vector2(-12,-3)*k,Vector2(24,18)*k),UI.GOLD)
	draw_polyline(PackedVector2Array([at+Vector2(-6,5)*k,at+Vector2(-2,9)*k,at+Vector2(6,1)*k]),UI.NIGHT,2.7*k,true)


func picture(w:float,h:float) -> void:
	draw_rect(Rect2(0,0,w,h),UI.NIGHT)
	if artwork:
		if kind==Prizes.CUP:
			var width:=maxf(w*.92,h*16./9.)*(1.+.045*(1.-smoothstep(0.,1.43,age)))
			var height:=width*9./16.
			draw_texture_rect(artwork,Rect2(w*.653-width*.5,(h-height)*.5,width,height),false)
		else:draw_texture_rect(artwork,Rect2(0,0,w,h),false)
	shade(Rect2(0,0,w*.71,h),Color("010b1ffd"),Color("010b1f00"))
	shade(Rect2(0,0,w,165),Color("010919cb"),Color("01091900"),true)
	shade(Rect2(0,h-205,w,205),Color("01091900"),Color("010919ee"),true)
	var edge:=w*.365
	UI.slab(self,-210,0,edge+155,h,Color("03122ade"),.147)
	UI.slab(self,edge-55,0,3,h,Color(ink,.52),.147)
	UI.slab(self,edge-46,0,10,h,Color(ink,.14),.147)
	var sweep:=smoothstep(.015,.66,age)
	if sweep<1.:
		var x:=lerpf(edge-98.,w+10.,sweep)
		UI.slab(self,x,0,32,h,Color(ink,.15*(1.-sweep)),.19)
		UI.slab(self,x+39,0,4,h,Color(UI.WHITE,.46*(1.-sweep)),.19)


func _draw() -> void:
	if kind.is_empty():return
	var w:=size.x
	var h:=size.y
	var y:=(h-720.)*.5
	var x:=72.
	var right:=w-67.
	var width:=minf(w*.365-78.,554.)
	picture(w,h)
	unlocked(Vector2(x+16,y+78),1.08)
	UI.type(self,Vector2(x+47,y+87),"UNLOCKED",25,UI.GOLD,true)
	if quantity>1:
		UI.slab(self,right-128,y+54,125,43,Color("021632ef"))
		UI.type(self,Vector2(right-62.,y+83),"%02d   /   %02d"%[position_in_set,quantity],21,UI.WHITE,true,.5)
	if kind==Prizes.CUP:Cards.insignia(self,Vector2(x+17,y+181),id,1.3)
	elif kind==Prizes.PAINT:
		UI.slab(self,x+1,y+170,30,22,UI.WHITE)
		UI.slab(self,x+3,y+172,26,18,paint_color)
	else:UI.stripes(self,Vector2(x,y+171),19,ink)
	UI.type(self,Vector2(x+47,y+189),label,Cards.fit(label,width-44.,22),ink,true)
	var text:=name_text.to_upper()
	var px:=Cards.fit(text,width,59)
	var shift:=21.*(1.-smoothstep(0.,.34,age))
	UI.type(self,Vector2(x-3.-shift,y+256),text,px,UI.WHITE,true)
	draw_rect(Rect2(x,y+281,width,2),Color(ink,.41))
	UI.type(self,Vector2(x,y+321),source,Cards.fit(source,width,21,false),UI.WHITE)
	if kind==Prizes.PAINT and Profile.Designs.modified(id):
		var lines:=equipment
		for i in lines.size():
			UI.type(self,Vector2(x,y+348+i*23),lines[i],Cards.fit(lines[i],width,18,false),UI.MUTED)
	else:
		UI.type(self,Vector2(x,y+352),detail,Cards.fit(detail,width,18,false),UI.MUTED)
	if have==total:
		UI.type(self,Vector2(x,y+395),"COLLECTION COMPLETE",19,UI.GOLD,true)
	var extent:=minf(337.,width)
	UI.type(self,Vector2(x,y+648),collection,16,UI.MUTED,true)
	UI.type(self,Vector2(x+extent,y+648),"%02d / %02d"%[have,total],19,UI.WHITE,true,1.)
	var step:=extent/total
	for i in total:
		var slot_x:=x+i*step
		if i!=have-1:
			UI.slab(self,slot_x,y+662,step-2.,6.,ink if i<have else Color("31516b"))
			continue
		var glow:=smoothstep(.20,.41,age)*(1.-smoothstep(.42,.92,age))
		UI.slab(self,slot_x,y+662,step-2.,6.,Color("31516b"))
		if age>.20:
			UI.slab(self,slot_x,y+662-2.*glow,(step-2.)*smoothstep(.20,.48,age),6.+4.*glow,ink.lerp(UI.GOLD,glow))
	if kind==Prizes.CUP:
		var finish:String=Course.ALL_NAMES[Tour.FINALS[id]]
		var start:String=Course.ALL_NAMES[Profile.TourProgress.course(id,0)]
		var route:=start.to_upper()+"    ›    "+finish.to_upper()
		var span:=minf(643.,w*.51)
		UI.type(self,Vector2(right,y+526),"OPENER     /     FINALE",17,ink,true,1.,true,3)
		UI.type(self,Vector2(right,y+568),route,Cards.fit(route,span,31),UI.WHITE,true,1.,true,3)
	if Profile.save_error:
		UI.type(self,Vector2(right,y+655),"Save failed",18,UI.ORANGE,true,1.)
	else:
		if Seating.open and not Seating.missing.is_empty():
			UI.type(self,Vector2(right,y+609),Lang.text("Connect the gamepad for P%d.")%(Seating.places.find(Seating.MISSING)+1),17,UI.GOLD,true,1.)
		Glyphs.legend(self,Vector2(right,y+649),get_parent().actions(),w*.53,25.)
