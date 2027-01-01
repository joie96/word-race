extends GridContainer
## One mip chain per cup serves both views. The grid does not need to
## request a separate 4K location image or minimap for every focus change.
const Lang = preload("res://i18n/language.gd")
const Card = preload("res://menu/track_card.gd")
const COVER_SIZE := Vector2i(2048,1152)
const UI = preload("res://ui/style.gd")
const Cards = preload("res://menu/cards.gd")
const Profile = preload("res://core/profile.gd")
const Hints = preload("res://menu/unlock_hints.gd")
const Progress = Profile.TourProgress
const Course = preload("res://race/course.gd")
const Tour = Course.Tour
const Fleet = Profile.Fleet
const Seating = preload("res://race/seating.gd")
const HERO := Tour.FINALS
const GAP := 12
const MARGIN := 61.
const ROW_WIDTH := 414
const DONE := Color("71fbc8")
var progress: Progress
var covers: Array[Card] = []
var slot_size := Vector2(202,144)


func _init() -> void:
	columns=3
	add_theme_constant_override("h_separation",GAP)
	add_theme_constant_override("v_separation",GAP)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()


func place(w: float,y: float) -> void:
	position=Vector2(MARGIN,y+149)
	slot_size=Vector2(floorf(clampf((w*.535-34.)/3.,174.,254.)),149.)
	for tile in get_children(): tile.custom_minimum_size=slot_size
	size=Vector2.ZERO


func prepare(grid: bool) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	visible=grid
	progress=Profile.tour_progress()
	if not grid or covers: return
	for i in Tour.CUPS.size():
		var card:=Card.new()
		card.id=HERO[i]
		card.picture=load("res://assets/Tracks/Cups/cup%d.res"%i)
		covers.append(card)


func mosaic_button(b: Button,i: int,championship: bool) -> void:
	var running := Profile.cup(i) if championship else null
	var label: String = "Cup "+Tour.CUPS[i]
	var total:=Progress.length(i)
	var division:String=Tour.PROFILES[i]
	label+=Lang.text(". Cup class %s. %s. %d races.")%[division,Lang.text(Tour.CUP_PROFILES[division].hint),total]
	if not progress.can_enter(i):
		label+=Lang.text(" Locked. ")+Progress.qualifier_goal(i)
	elif running and running.stage:
		label+=Lang.text(" Resume at race %d.")%(running.stage+1)
	elif not championship:
		label+=Lang.text(" %d of %d tracks complete.")%[progress.counts[i],total]
	b.accessibility_name=label
	b.text=""
	b.custom_minimum_size=slot_size
	b.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state in ["normal","focus","pressed","hover","disabled","hover_pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.draw.connect(draw_tile.bind(b,i,running))
	add_child(b)


func wire_rows(buttons: Array) -> void:
	for i in buttons.size():
		var b: Button=buttons[i]
		var col := i%3
		b.focus_neighbor_top=b.get_path_to(buttons[wrapi(i-3,0,9)])
		b.focus_neighbor_bottom=b.get_path_to(buttons[(i+3)%9])
		b.focus_neighbor_left=b.get_path_to(buttons[i-col+(col+2)%3])
		b.focus_neighbor_right=b.get_path_to(buttons[i-col+(col+1)%3])


static func lock(c: Control,center: Vector2,ink: Color,k:=1.) -> void:
	c.draw_arc(center+Vector2.UP*k*3.,5.2*k,PI,TAU,18,ink,2.4*k,true)
	c.draw_rect(Rect2(center+Vector2(-8,-3)*k,Vector2(16,12)*k),ink)
	c.draw_circle(center+Vector2(0,2)*k,1.8*k,UI.NIGHT,true,-1.,true)
	c.draw_line(center+Vector2(0,2)*k,center+Vector2(0,6)*k,UI.NIGHT,1.7*k,true)


static func check(c: Control,at: Vector2,tint: Color) -> void:
	c.draw_polyline(PackedVector2Array([at+Vector2(-6,0),at+Vector2(-2,4),at+Vector2(7,-5)]),tint,2.65,true)


static func fade(c: Control,area: Rect2,top: Color,bottom: Color) -> void:
	var p:=area.position
	var q:=area.end
	c.draw_primitive(PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)]),
		PackedColorArray([top,top,bottom,bottom]),PackedVector2Array())


func draw_tile(b: Button,i: int,grid: Profile.Cup) -> void:
	var selected:=b.has_focus()
	var closed:=not progress.can_enter(i)
	var w:=b.size.x
	var h:=b.size.y
	var pic:=covers[i].picture
	var edge:=UI.GOLD if selected else (Color("324761") if closed else Color("456480"))
	var sheet:=Rect2(Vector2.ZERO,b.size)
	b.draw_rect(sheet.grow(3 if selected else 0),edge)
	b.draw_rect(sheet.grow(-1),UI.NIGHT)
	var frame:=sheet.grow(-2)
	var view:=pic.get_size()
	var factor:=maxf(frame.size.x/view.x,frame.size.y/view.y)
	var crop:=frame.size/factor
	var tone:=Color("a0acba") if closed else (Color.WHITE if selected else Color("e9f2ff"))
	b.draw_texture_rect_region(pic,frame,Rect2((view-crop)*Vector2(.5,.46),crop),tone)
	if closed: b.draw_rect(frame,Color("07162932"))
	fade(b,Rect2(2,h-86,w-4,84),Color("03112600"),Color("020919fb"))
	var tag:String=Tour.PROFILES[i].to_upper()
	var tag_width:=UI.face(true).get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+43.
	UI.slab(b,2,2,tag_width,27,Color("031025f3"),.24)
	b.draw_rect(Rect2(2,2,7,27),Color("031025"))
	Cards.insignia(b,Vector2(19,15),i,.94)
	UI.type(b,Vector2(37,20),tag,14,Cards.profile_ink(i),true)
	var name_text:String=Tour.CUPS[i].to_upper()
	var ink:=UI.NIGHT if selected else (Color("d9e3f1") if closed else UI.WHITE)
	var font:=Cards.fit(name_text,w-30,21)
	if selected:
		b.draw_rect(Rect2(1,h-39,w-2,38),UI.GOLD)
		b.draw_line(Vector2(1,h-39),Vector2(w-1,h-39),Color("fff2a1"),1.)
	else:
		b.draw_rect(Rect2(2,h-38,w-4,36),Color("05132991"))
		b.draw_rect(Rect2(2,h-37,4,35),Color("57708e") if closed else Color(Tour.ACCENTS[i]))
	UI.type(b,Vector2(14,h-20+font*.33),name_text,font,ink,true)
	if closed:
		UI.slab(b,w-43,6,30,30,Color("031025f5"),.21)
		lock(b,Vector2(w-25,21),UI.GOLD if selected else UI.WHITE,.87)
		return
	var rank:=Profile.cup(i).medal(Profile.records)
	if rank:
		UI.slab(b,w-51,5,37,35,Color("031025f5"),.21)
		Cards.trophy(b,Vector2(w-29,23),.31,i,rank)
	# Completion and saved-race labels have their own corner, even with a medal.
	var status:=""
	if grid:
		if grid.stage>0: status=Lang.text("RESUME   %d/%d")%[grid.stage+1,grid.length]
	elif progress.counts[i]>0:
		status="%d/%d"%[progress.counts[i],Progress.length(i)]
	if not status.is_empty():
		var length:=UI.face(true).get_string_size(status,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		var text_ink:=UI.GOLD if grid else (DONE if progress.counts[i]==Progress.length(i) else UI.WHITE)
		UI.slab(b,w-length-31,h-68,length+18,23,Color("031025ee"))
		UI.type(b,Vector2(w-19,h-51),status,14,text_ink,true,1.)


static func context() -> String:
	var mode:String="CHAMPIONSHIP" if Profile.is_cup() else Profile.MODES[Profile.mode].to_upper()
	return Lang.text(mode)+"     /     "+(Lang.text("P1 PICKS   •   %d PLAYERS")%Profile.players if Profile.players>1 else Lang.text("SINGLE PLAYER"))


static func masthead(c: Control,y: float,title: String,accent: Color) -> void:
	UI.stripes(c,Vector2(MARGIN,y+38),16,accent)
	UI.type(c,Vector2(MARGIN+27,y+52),context(),16,accent,true)
	UI.type(c,Vector2(MARGIN-1,y+104),title.to_upper(),Cards.fit(title.to_upper(),412,45),UI.WHITE,true)


func shortcut_zone(screen: Vector2) -> Rect2:
	var x:=MARGIN+slot_size.x*3.+GAP*2.+43.
	return Rect2(x,(screen.y-720.)*.5+536.,screen.x-x-56.,91.)


# Offer a shortcut only if it preserves the selected mode and lobby.
func shortcut(series: int,championship: bool) -> String:
	if not Progress.QUALIFIERS.has(series) or progress.can_enter(series): return ""
	var kind:String=Progress.QUALIFIERS[series].kind
	if not progress.can_enter(Progress.source_cup(series)): return "TO CUP"
	if championship: return "TO CUP" if kind=="cup" else ""
	var trial:=Profile.mode in [Profile.TRIAL,Profile.MULTI_TRIAL]
	if kind=="tracks" or (kind=="trial" and trial) or (kind=="race" and not trial):return "TO TRACK"
	return ""


# The grid describes one cup at a time. Individual events only appear in
# the calendar or track list after the player has entered the cup.
static func division(c: Control,x: float,y: float,span: float,series: int) -> void:
	var tier:String=Tour.PROFILES[series]
	var label:=tier.to_upper()
	var ink:=Cards.profile_ink(series)
	var hint:String=Tour.CUP_PROFILES[tier].hint
	Cards.insignia(c,Vector2(x+19.,y-9.),series,1.58)
	UI.type(c,Vector2(x+48.,y),label,25,ink,true)
	var split:=x+64.+UI.face(true).get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x
	c.draw_line(Vector2(split+4.,y-22),Vector2(split,y+3),Color("43637f"),1.8,true)
	UI.type(c,Vector2(split+20.,y-3.),hint,Cards.fit(hint,span-(split-x)-20.,18,false,false),UI.MUTED,false,0.,false)


static func flags(c: Control,x: float,y: float,span: float,grid: Profile.Cup) -> void:
	# Leave the individual track list on the next screen. These two names
	# describe the selected cup, even when the last race is not the hardest.
	var side:=(span-32.)*.5
	var ink:=Color(Tour.ACCENTS[grid.series])
	# Starting lights and a chequered finish banner.
	for i in 3:
		c.draw_circle(Vector2(x+3.+8.*i,y-5.),3.,ink,true,-1.,true)
	UI.type(c,Vector2(x+30.,y),"OPENER",16,ink,true)
	var end:=x+span-UI.face(true).get_string_size("FINALE",HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	for row in 3:
		for col in 5:
			if (col+row)%2==0:
				UI.slab(c,end-30.+4.*col+(2-row)*.8,y-11.+row*4.,4.,4.,ink)
	UI.type(c,Vector2(x+span,y),"FINALE",16,ink,true,1.)
	var start_name:String=Course.ALL_NAMES[grid.event(0)].to_upper()
	var end_name:String=Course.ALL_NAMES[grid.event(grid.full_length()-1)].to_upper()
	var px:=mini(Cards.fit(start_name,side,23),Cards.fit(end_name,side,23))
	UI.type(c,Vector2(x,y+34),start_name,px,UI.WHITE,true)
	UI.type(c,Vector2(x+span,y+34),end_name,px,UI.WHITE,true,1.)
	var at:=Vector2(x+span*.5,y+26.)
	c.draw_polyline(PackedVector2Array([at+Vector2(-3.5,-6),at+Vector2(3.5,0),at+Vector2(-3.5,6)]),UI.GOLD,2.4,true)


func overview(c: Control,y: float,series: int,championship: bool) -> void:
	var edge:=MARGIN+slot_size.x*3.+GAP*2.
	var x:=edge+43.
	var space:=c.size.x-x-56.
	var tint:=Color(Tour.ACCENTS[series])
	var available:=progress.can_enter(series)
	var grid:=Profile.cup(series)
	var current:=championship and grid.stage>0
	var stages:=Progress.length(series)
	masthead(c,y,"Select Cup",UI.AQUA)
	var cap:=Lang.text("%d / %d CUPS UNLOCKED")%[progress.open_cups,Tour.CUPS.size()]
	UI.type(c,Vector2(edge,y+101),cap,16,UI.GOLD,true,1.)
	var rank:=grid.medal(Profile.records) if available else 0
	var title_w:=space-86. if rank else space
	var name_text:String=Tour.CUPS[series].to_upper()
	var sub:=Lang.text("%d RACES   /   3 LAPS EACH")%stages if championship else Lang.text("%d TRACKS")%stages
	if available and not championship: sub+=Lang.text("   /   %d FINISHED")%progress.counts[series]
	UI.stripes(c,Vector2(x,y+330),17,tint)
	UI.type(c,Vector2(x+29,y+345),sub,Cards.fit(sub,title_w-29.,18),tint,true,0.,true,3)
	UI.type(c,Vector2(x-2,y+406),name_text,Cards.fit(name_text,title_w,50),UI.WHITE,true,0.,true,4)
	if rank:
		Cards.trophy(c,Vector2(x+space-37,y+366),.68,series,rank)
		UI.type(c,Vector2(x+space-37,y+416),Cards.MEDALS[rank],14,Cards.METALS[rank],true,.5,true,3)
	division(c,x,y+465.,space,series)
	c.draw_rect(Rect2(x,y+509,space,1.5),Color("37536f"))
	if not available:
		var action:=shortcut(series,championship)
		Hints.panel(c,shortcut_zone(c.size),Progress.qualifier_goal(series),UI.GOLD,not action.is_empty())
	elif current:
		var next:String=Course.ALL_NAMES[grid.track_id()].to_upper()
		var label:=Lang.text("RESUME   /   RACE %02d")%(grid.stage+1)
		UI.type(c,Vector2(x,y+544),label,17,UI.GOLD,true)
		UI.type(c,Vector2(x,y+582),next,Cards.fit(next,space,30),UI.WHITE,true)
		var status:=Lang.text("AI Difficulty   ")+str(Lang.text(Profile.DIFFICULTIES[grid.difficulty])).to_upper()+"   /   "+str(Fleet.NAMES[grid.cars[0]])
		UI.type(c,Vector2(x,y+615),status,Cards.fit(status,space,18,false),UI.MUTED)
	else:
		flags(c,x,y+551.,space,grid)
	if not championship:
		var total_text:=Lang.text("%d / %d TRACKS UNLOCKED")%[progress.open_tracks,Tour.ACTIVE.size()]
		UI.type(c,Vector2(MARGIN,y+641),total_text,15,UI.MUTED,true)
		UI.type(c,Vector2(edge,y+641),Lang.text("%d / %d COMPLETE")%[progress.finished.size(),Tour.ACTIVE.size()],15,UI.MUTED,true,1.)
	else:
		UI.type(c,Vector2(MARGIN,y+641),"CUPS ARE SAVED AFTER EACH RACE",15,UI.MUTED,true)


func draw_row(b: Button,series: int,i: int) -> void:
	var id:=Progress.course(series,i)
	var selected:=b.has_focus()
	var text:=UI.NIGHT if selected else UI.WHITE
	var mid:=b.size.y*.5
	var ink:=UI.NIGHT if selected else Color(Tour.ACCENTS[series])
	var name_text:String=Course.ALL_NAMES[id].to_upper()
	var label:=Cards.fit(name_text,b.size.x-169.,20 if series else 18)
	UI.type(b,Vector2(18,mid+5.),"%02d"%(i+1),15,ink,true)
	UI.type(b,Vector2(61,mid+label*.34),name_text,label,text,true)
	# Keep the chevrons and the finish check separate from the gold focus.
	if selected:
		var h:=b.size.y-4.
		UI.slab(b,b.size.x-103.+h*.084,2.,101.,h,UI.NIGHT,-.168)
	Cards.chevrons(b,Vector2(b.size.x-38.,mid),18. if series else 16.,Tour.DEMAND[series][i])
	if progress.finished.has(id): check(b,Vector2(b.size.x-23.,mid),DONE)


func route_details(c: Control,y: float,series: int,i: int,card: Resource) -> void:
	var id:int=card.id
	var tint:=Color(Tour.ACCENTS[series])
	var right:=c.size.x-61.
	var x:=535.
	var span:=right-x
	var label:String=Tour.CUPS[series]
	masthead(c,y,label,tint)
	UI.type(c,Vector2(MARGIN,y+133),"SELECT TRACK",16,UI.GOLD,true)
	var count:="%02d / %02d"%[i+1,Progress.length(series)]
	UI.type(c,Vector2(MARGIN+157,y+133),count,16,tint,true)
	Cards.demand_label(c,Vector2(MARGIN+ROW_WIDTH-7,y+133),Tour.DEMAND[series][i])
	var laps:int=3 if Profile.mode in [Profile.TRIAL,Profile.MULTI_TRIAL] else Profile.settings.laps
	var car:="%s    •    %d %s"%[Fleet.NAMES[Profile.cars[0]].to_upper(),laps,Lang.text("LAP" if laps==1 else "LAPS")]
	if Profile.players>1: car="P1   /   "+car
	UI.type(c,Vector2(MARGIN,y+642),car,Cards.fit(car,ROW_WIDTH,16),UI.MUTED,true)
	var track_title:String=Course.ALL_NAMES[id].to_upper()
	var trial:=Profile.mode in [Profile.TRIAL,Profile.MULTI_TRIAL]
	var med:int=Profile.medals[id]
	var badge:=["","BRONZE","SILVER","GOLD"][med] as String
	if med or progress.finished.has(id):
		var ink:Color=[DONE,Color("ffb57d"),Color("e0edff"),UI.GOLD][med]
		if not med: badge="FINISHED"
		UI.slab(c,right-112,y+285,108,32,UI.INK)
		check(c,Vector2(right-93,y+301),ink)
		UI.type(c,Vector2(right-13,y+307),badge,15,ink,true,1.)
	var facts:="%s   /   %.2f KM   /   %s"%[Lang.text(Course.THEMES[Tour.world(id)]),card.length_m/1000.,(Lang.text("WALL RIDE") if not card.jumps else (Lang.text("1 JUMP") if card.jumps==1 else Lang.text("%d JUMPS")%card.jumps))]
	UI.type(c,Vector2(right,y+454),track_title,Cards.fit(track_title,span,53),UI.WHITE,true,1.)
	UI.type(c,Vector2(right,y+492),facts,Cards.fit(facts,span,20),tint,true,1.)
	c.draw_rect(Rect2(x,y+515,span,2),Color(tint,.55))
	var rows:=Hints.route_rows(id,progress)
	var best:=Profile.best("trial" if trial else "race",id)
	var info:String=card.feature_text()
	if info.is_empty():info=Lang.text(Course.ALL_HINTS[id])
	var primary:=Lang.text("BEST LAP   ")+Profile.format_time(Profile.best("lap",id))
	var secondary:=Lang.text("RINGS   %d / 100")%Profile.collected(id).count(1)
	if trial:
		secondary=Lang.text("GHOST   ")+Profile.format_time(best) if best>0. else "NO GHOST"
		if Profile.mode==Profile.MULTI_TRIAL: secondary="NO AI OR CONTACT"
	elif best>0 and rows.is_empty() and info.length()<35:
		info+=("    /    " if not info.is_empty() else "")+Lang.text("3 LAPS   ")+Profile.format_time(best)
	UI.type(c,Vector2(x,y+542),primary,Cards.fit(primary,span*.53,18),UI.WHITE,true)
	UI.type(c,Vector2(right,y+542),secondary,Cards.fit(secondary,span*.44,18),UI.WHITE,true,1.)
	if not rows.is_empty():
		for j in rows.size():
			var baseline:=y+589. if rows.size()==1 else y+568.+j*49.
			Hints.event_goal(c,x,baseline,span,rows[j])
	else:
		if Cards.fit(info,span,18)<16:
			var split:=info.find(" ",int(info.length()*.42))
			UI.type(c,Vector2(x,y+587),info.left(split),Cards.fit(info.left(split),span,17,false),UI.MUTED)
			UI.type(c,Vector2(x,y+612),info.substr(split+1),Cards.fit(info.substr(split+1),span,17,false),UI.MUTED)
		else: UI.type(c,Vector2(x,y+604),info,18,UI.MUTED,true)
