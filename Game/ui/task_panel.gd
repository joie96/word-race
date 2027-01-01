extends RefCounted
## Shared, non-modal task list. Opening it never steals the current
## difficulty, changes the event or interrupts the flyby.
const Lang = preload("res://i18n/language.gd")
const Tasks = preload("res://core/event_tasks.gd")
const UI = preload("res://ui/style.gd")
const Glyphs = preload("res://ui/glyphs.gd")
const Seating = preload("res://race/seating.gd")
const Devices = preload("res://race/devices.gd")
const Hints = preload("res://menu/unlock_hints.gd")
const LABELS := ["CAR","DESIGN","CUP"]
const COLORS := [UI.GOLD,Color("98f3b2"),UI.AQUA]
var opened := false
var rows: Array[Tasks.Task] = []
var cup_screen := false
var alternative := ""


func reset() -> void:
	opened = false
	rows.clear()
	alternative = ""


func show_cup(grid: Tasks.P.Cup,level: int) -> void:
	cup_screen = true
	rows = Tasks.cup_setup(grid,level)
	alternative = ""
	for higher in range(level+1,3):
		if Tasks.cup_setup(grid,higher).size()>rows.size():
			var difficulty := Lang.text("on Medium or higher" if higher==1 else "on Hard")
			alternative = Lang.text("A car can be unlocked %s.")%difficulty
			break


func show_race() -> void:
	cup_screen = false
	rows = Tasks.intro()


func available() -> bool:
	return not Tasks.P.test_mode and (cup_screen or not rows.is_empty())


func button(size: Vector2) -> Rect2:
	if cup_screen: return Rect2(70.,(size.y-720.)*.5+504.,287.,49.)
	return Rect2(size.x-579.,size.y-65.,261.,51.)


func handle(event: InputEvent,size: Vector2) -> bool:
	if not available(): return false
	var toggle := false
	if event is InputEventKey: toggle = event.pressed and not event.echo and event.keycode==KEY_V
	if event is InputEventJoypadButton: toggle = event.pressed and event.button_index==JOY_BUTTON_Y
	if event is InputEventMouseButton:
		toggle = event.pressed and event.button_index==MOUSE_BUTTON_LEFT and button(size).has_point(event.position)
	if toggle: opened = not opened
	return toggle


func draw_button(c: Control) -> void:
	if not available(): return
	var box := button(c.size)
	var x := box.position.x
	var y := box.position.y
	var h := box.size.y
	var hover := Devices.source==Devices.MOUSE and box.has_point(c.get_local_mouse_position())
	var bg := Color("123e5e") if opened else Color("082643")
	UI.slab(c,x,y,box.size.x,h,Color("155777") if hover else bg)
	UI.slab(c,x,y,5.,h,UI.AQUA)
	var keys := Seating.prompt(0,["V"],[JOY_BUTTON_Y],[Glyphs.MOUSE_LEFT])
	var label := "UNLOCKABLES" if cup_screen else "CHALLENGES"
	if opened: label = "TRACK LIST" if cup_screen else "HIDE"
	var mid := box.get_center().y
	var span := Glyphs.strip(c,Vector2(x+21.,mid),keys,27.)
	UI.type(c,Vector2(x+span+33.,mid+6.),label,17,UI.WHITE,true)
	if not opened and not rows.is_empty():
		UI.type(c,Vector2(box.end.x-16.,mid+7.),str(rows.size()),20,UI.AQUA,true,1.)


func panel(size: Vector2) -> Rect2:
	if cup_screen:
		var w := minf(652.,size.x-577.)
		var h := maxf(176.,62.+rows.size()*78.+(36. if alternative else 0.))
		return Rect2(size.x-w-76.,(size.y-720.)*.5+625.-h,w+6.,h)
	return Rect2(57.,34.,minf(690.,size.x-408.),58.+minf(76.,(size.y-358.)/maxi(rows.size(),1))*rows.size())


func draw(c: Control) -> void:
	draw_button(c)
	if not opened or not available(): return
	var box := panel(c.size)
	var x := box.position.x
	var y := box.position.y
	var w := box.size.x
	var h := box.size.y
	var lean := 12./h
	UI.slab(c,x,y,w,h,Color("04132af5"),lean)
	UI.slab(c,x+12.,y,w,4.,UI.AQUA)
	UI.stripes(c,Vector2(x+30.,y+18.),19.,UI.AQUA)
	UI.type(c,Vector2(x+66.,y+36.),"AVAILABLE TO UNLOCK",21,UI.WHITE,true)
	var sub: String = "IN THIS CUP" if cup_screen else Tasks.P.MODES[Tasks.P.mode].to_upper()
	if not cup_screen and Tasks.P.is_cup(): sub = "CUP"
	UI.type(c,Vector2(box.end.x-15.,y+35.),sub,15,UI.AQUA,true,1.)
	if rows.is_empty():
		var note := "No open challenges for this selection." if alternative.is_empty() else alternative
		UI.type(c,Vector2(x+30.,y+110.),note,19,UI.WHITE)
		return
	var extra := 36. if not alternative.is_empty() else 0.
	var step := (h-58.-extra)/rows.size()
	for i in rows.size():
		var row := rows[i]
		var ink: Color = COLORS[row.kind]
		var top := y+50.+step*i
		var left := x+19.+(h-(top-y))*lean
		var right := left+w-46.
		c.draw_line(Vector2(left,top),Vector2(right,top),Color("294761"),1.,true)
		UI.slab(c,left,top+11.,79.,22.,ink,.16)
		UI.type(c,Vector2(left+41.,top+28.),LABELS[row.kind],15,UI.NIGHT,true,.5)
		var who := row.owners()
		var room := right-left-103.-UI.face(true).get_string_size(who,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		var title := row.name.to_upper()
		if row.kind==Tasks.DESIGN:
			var model := Lang.text("for ")+str(Tasks.P.Fleet.NAMES[row.model])
			var extent := UI.face(true).get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
			Hints.fit(c,left+104.+extent,top+28.,room-extent-12.,model,16,UI.MUTED)
		Hints.fit(c,left+92.,top+29.,room,title,20,ink,true)
		if who: UI.type(c,Vector2(right,top+28.),who,16,UI.WHITE,true,1.)
		Hints.fit(c,left,top+step-13.,right-left,row.goal,19,UI.WHITE)
	if not alternative.is_empty():
		UI.type(c,Vector2(x+22.,box.end.y-17.),alternative,17,UI.MUTED)
