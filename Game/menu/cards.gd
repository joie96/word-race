extends RefCounted
## Canvas elements for the local starting grid and the cup calendar.
const Lang = preload("res://i18n/language.gd")
const UI = preload("res://ui/style.gd")
const Glyphs = preload("res://ui/glyphs.gd")
const Profile = preload("res://core/profile.gd")
const Fleet = preload("res://race/fleet.gd")
const Seating = preload("res://race/seating.gd")
const Course = preload("res://race/course.gd")
const Tour = Course.Tour


static func can_add_keyboard() -> bool:
	return Seating.places.size()<4 and Seating.keyboard_slot()<0 and Seating.missing.is_empty()


static func players(c: Control,y: float,continuing: bool) -> void:
	var count := Seating.places.size()
	var grid := Profile.cup()
	var title := "RESUME CUP" if continuing else "LOCAL PLAY"
	UI.type(c,Vector2(70,y+154),title,28,UI.AQUA,true)
	UI.type(c,Vector2(490,y+153),"%d / 4"%count,23,UI.GOLD,true,1.)
	var help := "Each player sets their steering assist." if continuing else ("All players are ready." if count==4 else "Join with your own gamepad.")
	UI.type(c,Vector2(71,y+184),help,17,UI.WHITE)
	for i in 4:
		var top := y+204.+64.*i
		var col: Color = UI.PLAYERS[i]
		var joined := i<count
		UI.slab(c,70,top,417,56,Color("102a4aee") if joined else Color("0d2236bb"),.12)
		UI.slab(c,70,top,53,56,col if joined else Color("223c56"),.12)
		UI.type(c,Vector2(100,top+36),"P%d"%(i+1),22,UI.NIGHT if joined else UI.MUTED,true,.5)
		if not joined:
			if not continuing and i==count and Seating.missing.is_empty():
				Glyphs.strip(c,Vector2(143,top+28),[JOY_BUTTON_START],29)
				UI.type(c,Vector2(183,top+35),"PRESS START ON YOUR GAMEPAD",18,UI.WHITE,true)
			else: UI.type(c,Vector2(146,top+36),"OPEN",18,Color("849db7"),true)
			continue
		var device := Seating.seat_label(i)
		if Seating.gamepad(i)==Seating.MISSING:
			UI.type(c,Vector2(145,top+35),"RECONNECT",18,UI.GOLD,true)
		elif continuing:
			UI.type(c,Vector2(144,top+23),Fleet.NAMES[grid.cars[i]].to_upper(),17,UI.WHITE,true)
			UI.type(c,Vector2(145,top+44),device,14,col)
			Glyphs.strip(c,Vector2(349,top+28),[JOY_BUTTON_Y] if Seating.gamepad(i)>=0 else ["H"],24)
			UI.type(c,Vector2(474,top+34),Profile.STEERING_LEVELS[Profile.steering[i]].to_upper(),16,UI.GOLD,true,1.)
		else:
			UI.type(c,Vector2(145,top+35),device,20,UI.WHITE,true)
			UI.type(c,Vector2(405 if i else 469,top+34),"LEAVE" if i else "HOST",15,col,true,1.)
		if i and not continuing:
			var leave := [JOY_BUTTON_B] if Seating.gamepad(i)>=0 else ["Bksp"]
			if Seating.gamepad(i)==Seating.MISSING: leave = ["×"]
			Glyphs.strip(c,Vector2(452,top+28),leave,25,.5)
	if continuing:
		UI.type(c,Vector2(72,y+494),Lang.text("%s    /    RACE %d OF %d")%[grid.name_text().to_upper(),grid.stage+1,grid.length],18,UI.GOLD,true)
		UI.type(c,Vector2(73,y+518),Course.ALL_NAMES[grid.track_id()].to_upper(),16,UI.MUTED)
	else:
		if not Seating.missing.is_empty():
			UI.type(c,Vector2(73,y+495),"Reconnect your gamepad or leave your slot.",16,UI.GOLD)
		elif can_add_keyboard():
			UI.type(c,Vector2(178,y+496),"OR",15,UI.MUTED)
			UI.slab(c,269,y+470,217,40,Color("214462"))
			Glyphs.strip(c,Vector2(282,y+490),["Enter"],22)
			UI.type(c,Vector2(348,y+496),"+ KEYBOARD",16,UI.WHITE,true)
		elif count==4: UI.type(c,Vector2(72,y+495),"GRID FULL",16,UI.AQUA,true)
		elif Seating.missing.is_empty():
			UI.type(c,Vector2(72,y+495),"Up to four players can join.",16,UI.MUTED)
		UI.type(c,Vector2(71,y+628),"P1 selects the mode. Each player picks a car.",16,UI.MUTED)


static func fit(text: String,span: float,px: int,italic := true,bold := true) -> int:
	var width := UI.face(italic,bold).get_string_size(Lang.text(text),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	return mini(px,floori(px*span/maxf(width,1.)))


# A division describes the calendar. Medals are awarded separately after a cup.
const EMBLEMS := {
	"Rookie": preload("res://ui/cups/rookie.svg"),
	"Pro": preload("res://ui/cups/pro.svg"),
	"Elite": preload("res://ui/cups/elite.svg"),
	"Wildcard": preload("res://ui/cups/wildcard.svg"),
}


static func profile_ink(i: int) -> Color:
	return Color(Tour.CUP_PROFILES[Tour.PROFILES[i]].ink)


static func insignia(c: Control,at: Vector2,i: int,k:=1.) -> void:
	var size:=(Vector2(24,20)*k).round()
	c.draw_texture_rect(EMBLEMS[Tour.PROFILES[i]],Rect2((at-size*.5).round(),size),false,profile_ink(i))


# Draw only the marks for the course level, aligned on the right. The
# count remains legible independently of colour and race results.
const CHEVRON := preload("res://ui/cups/chevron.svg")


static func course_ink(level: int) -> Color:
	return Color(Tour.COURSE_INKS[level-1])


static func mark_width(height: float,level: int) -> float:
	return height*(12.+9.*(level-1))/16.


static func chevrons(c: Control,right: Vector2,height: float,level: int) -> void:
	var size:=Vector2(.75*height,height)
	var ink:=course_ink(level)
	for i in level:
		var origin:=right-Vector2(mark_width(height,i+1),height*.5)
		c.draw_texture_rect(CHEVRON,Rect2(origin,size),false,ink)


static func demand_label(c: Control,right: Vector2,level: int) -> void:
	UI.type(c,right-Vector2(45,0),"DIFFICULTY",15,UI.MUTED,true,1.)
	UI.type(c,right,"%d/5"%level,17,course_ink(level),true,1.)


# A small enamel insignia keeps each trophy recognisable even without text.
static func emblem(c: Control,series: int,light: Color) -> void:
	# The enamel shows the destination of the journey, independent of
	# where this cup happens to be displayed in the menu.
	var venue: int=Course.Tour.FINALS[series]
	landscape(c,1+Course.Tour.FAMILY[Course.Tour.world(venue)] if series else 0,light)


static func landscape(c: Control,kind: int,light: Color) -> void:
	var ink := UI.NIGHT
	var origin := Vector2(0,-16)
	match kind:
		1: # Cloud
			for b: Vector3 in [Vector3(-10,-14,6),Vector3(-2,-18,9),Vector3(9,-15,7)]:
				c.draw_circle(Vector2(b.x,b.y),b.z,ink,true,-1.,true)
			c.draw_rect(Rect2(-10,-17,19,9),ink)
		2: # Waves
			for j in 3:
				var p := PackedVector2Array()
				for x in range(-16,17):
					p.append(Vector2(x,-23.+j*7.+sin(.31*x)*2.1))
				c.draw_polyline(p,ink,3.8,true)
		3: # Snow crystal
			for i in 6:
				var axis := Vector2.UP.rotated(i*TAU/6.)
				c.draw_line(origin,origin+axis*14.,ink,3.,true)
				for s in [-1.,1.]:
					c.draw_line(origin+axis*6.,origin+axis*10.+axis.orthogonal()*s*4.,ink,2.4,true)
		4: # Pyramid and sun
			c.draw_circle(Vector2(9,-24),5.5,ink,true,-1.,true)
			c.draw_colored_polygon(PackedVector2Array([Vector2(-19,-6),Vector2(-3,-28),Vector2(14,-6)]),ink)
			c.draw_line(Vector2(-3,-22),Vector2(2,-7),light,2.,true)
		5: # Leaf
			c.draw_colored_polygon(PackedVector2Array([Vector2(-11,-9),Vector2(-9,-19),Vector2(-3,-25),Vector2(15,-29),Vector2(12,-16),Vector2(4,-8),Vector2(-8,-6)]),ink)
			c.draw_line(Vector2(-14,-4),Vector2(3,-18),ink,3.3,true)
			c.draw_line(Vector2(-9,-9),Vector2(7,-22),light,2.3,true)
		6: # Orbit
			c.draw_circle(origin,10.,ink,true,-1.,true)
			c.draw_arc(origin,14.,-1.3,-.4,12,ink,2.3,true)
			c.draw_line(origin+Vector2(-17,7),origin+Vector2(17,-7),ink,3.4,true)
			c.draw_line(origin+Vector2(-9,6),origin+Vector2(11,-2),light,2.,true)
		7: # Caldera
			c.draw_colored_polygon(PackedVector2Array([Vector2(-18,-5),Vector2(-6,-21),Vector2(5,-21),Vector2(18,-5)]),ink)
			c.draw_polyline(PackedVector2Array([Vector2(0,-21),Vector2(-3,-13),Vector2(2,-14),Vector2(0,-5)]),light,2.4,true)
			for i in [-1,0,1]: c.draw_line(Vector2(i*4,-24),Vector2(i*10,-30),ink,3.,true)
		8: # Pulse
			c.draw_colored_polygon(PackedVector2Array([Vector2(1,-31),Vector2(12,-31),Vector2(2,-19),Vector2(12,-19),Vector2(-9,-1),Vector2(-2,-14),Vector2(-12,-14)]),ink)
		_: UI.stripes(c,Vector2(-11,-28),20,ink)


const METALS := [UI.MUTED,Color("ffcc34"),Color("c9dded"),Color("e89355")]
const MEDALS := ["","GOLD","SILVER","BRONZE"]


static func trophy(c: Control,center: Vector2,k: float,series: int,rank: int) -> void:
	if rank<1 or rank>3: return
	var metal: Color = METALS[rank]
	var glint := metal.lerp(Color.WHITE,.58)
	var shadow: Color = [Color.BLACK,Color("e58c0e"),Color("829bb7"),Color("a95227")][rank]
	c.draw_set_transform(center,0.,Vector2(k,k))
	for side in [-1.,1.]:
		var p := PackedVector2Array([Vector2(27.*side,-31.),Vector2(46.*side,-31.),Vector2(43.*side,-12.),Vector2(35.*side,-4.),Vector2(15.*side,2.)])
		c.draw_polyline(p,metal,6.,true)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-32,-37),Vector2(32,-37),Vector2(27,-7),Vector2(14,8),Vector2(5,11),Vector2(5,27),Vector2(16,31),Vector2(16,34),Vector2(-16,34),Vector2(-16,31),Vector2(-5,27),Vector2(-5,11),Vector2(-14,8),Vector2(-27,-7)]),metal)
	c.draw_colored_polygon(PackedVector2Array([Vector2(8,-37),Vector2(31,-37),Vector2(26,-7),Vector2(14,7),Vector2(5,10),Vector2(-3,10)]),shadow)
	c.draw_rect(Rect2(-35,-42,70,6),glint)
	c.draw_rect(Rect2(-23,35,46,8),metal)
	emblem(c,series,glint)
	c.draw_set_transform(Vector2.ZERO)


static func calendar(c: Control,y: float,grid: Profile.Cup,continuing: bool,tasks_open := false) -> void:
	var stage := grid.stage if continuing else 0
	var count := grid.length if continuing else grid.full_length()
	var length := minf(652.,c.size.x-577.)
	var x := c.size.x-length-67.
	var title: String = grid.name_text() if continuing else Profile.Cup.NAMES[grid.series]
	var accent := Color(Course.Tour.ACCENTS[grid.series])
	var track := grid.track_id() if continuing else grid.event(0)
	UI.slab(c,x-4,y+59,length,110,Color("04132ae9"),.16)
	var rank := grid.medal(Profile.records)
	if rank:
		trophy(c,Vector2(x+65,y+105),.74,grid.series,rank)
		UI.type(c,Vector2(x+65,y+156),MEDALS[rank],14,METALS[rank],true,.5)
	var inset:=108. if rank else 36.
	var text_x:=x+inset
	var grade_color:=profile_ink(grid.series)
	var side:=x+length-202.
	var room:=side-text_x-16.
	var info:=Lang.text("%d RACES   /   3 LAPS EACH   /   %s")%[count,"SOLO" if Profile.players==1 else Lang.text("%d PLAYERS")%Profile.players]
	UI.type(c,Vector2(text_x,y+111),title.to_upper(),fit(title.to_upper(),room,37),UI.WHITE,true)
	UI.type(c,Vector2(text_x,y+145),info,fit(info,room,17),accent,true)
	c.draw_line(Vector2(side+6,y+82),Vector2(side-4,y+147),Color("37536f"),1.5,true)
	UI.type(c,Vector2(side+24,y+101),"CUP CLASS",15,UI.MUTED,true)
	insignia(c,Vector2(side+36,y+130),grid.series,1.16)
	UI.type(c,Vector2(side+61,y+138),Tour.PROFILES[grid.series].to_upper(),22,grade_color,true)
	if tasks_open: return
	UI.slab(c,x-14,y+373,length+12,252,Color("04132af5"),.078)
	UI.slab(c,x+5,y+373,length+12,4,accent)
	var heading := Lang.text("RACE %02d   /   %s")%[stage+1,Course.ALL_NAMES[track].to_upper()]
	var heading_px := 23
	var heading_room := length-210.
	while heading_px>14 and UI.face(true).get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,heading_px).x>heading_room: heading_px-=1
	UI.type(c,Vector2(x+27,y+414),heading,heading_px,UI.GOLD,true)
	demand_label(c,Vector2(x+length-32,y+414),Tour.DEMAND[grid.series][stage])
	# Balance seven events over two columns and fifteen over three. The
	# course name and its rating always stay on the same row.
	var columns:=ceili(count/5.)
	var rows:=ceili(float(count)/columns)
	var column:=(length-25.)/columns
	var spacing:=170./rows
	for i in count:
		var id:=grid.event(i)
		var pos:=Vector2(x+24+floorf(float(i)/rows)*column,y+436+(i%rows+.5)*spacing)
		var tint:=UI.GOLD if i==stage else (UI.AQUA if i<stage else UI.MUTED)
		if i==stage: UI.slab(c,pos.x-8,pos.y-22,column-7,29,Color("433822"))
		UI.type(c,pos,"✓" if i<stage else "%02d"%(i+1),16,tint,true)
		var text:String=Course.ALL_NAMES[id]
		var level:int=Tour.DEMAND[grid.series][i]
		var height:=14. if columns==3 else 16.
		var px:=fit(text,column-56.-mark_width(height,level),19 if columns<3 else 17,false)
		UI.type(c,pos+Vector2(28,0),text,px,tint if i<=stage else UI.WHITE)
		chevrons(c,pos+Vector2(column-20.,-6.),height,level)
	if continuing:
		var meta: String = Lang.text(Profile.DIFFICULTIES[grid.difficulty]).to_upper()+"     /     "
		meta+=Fleet.NAMES[grid.cars[0]].to_upper() if Profile.players==1 else Lang.text("%d PLAYERS")%Profile.players
		UI.type(c,Vector2(72,y+557),meta,16,UI.GOLD,true)
