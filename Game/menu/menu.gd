extends Control
const Lang = preload("res://i18n/language.gd")
const Profile = preload("res://core/profile.gd")
const Seating = preload("res://race/seating.gd")
const Devices = preload("res://race/devices.gd")
const UI = preload("res://ui/style.gd")
const Glyphs = preload("res://ui/glyphs.gd")
const Course = preload("res://race/course.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Dynamics = preload("res://race/dynamics.gd")
const Controls = preload("res://race/controls.gd")
const Garage = preload("res://menu/showroom.gd")
const Sound = preload("res://core/sound.gd")
const Hints = preload("res://menu/unlock_hints.gd")
const League = Profile.Unlocks
const WorldPicker = preload("res://menu/world_picker.gd")
const Progress = Profile.TourProgress
const PICKERS := ["Select Cup","Cups"]
const CATALOG := ["Select Cup","Cups","Track","Car"]
const MODES := ["Single Player","Multiplayer","Options","Quit"]
const Quality = preload("res://core/quality.gd")
const Rumble = preload("res://race/rumble.gd")
const Playlist = preload("res://core/playlist.gd")
const PREFERENCES := ["Options",Quality.MAIN,Quality.EXTRA,"Vibration","Audio"]
const AUDIO := ["Music","Race Music","All Effects","Vehicles","Ambience","Race Cues","Menu Sounds"]
const AUDIO_LEFT := 207.
const AUDIO_KEYS := ["music","track_song","sound","vehicle_sound","ambience","signals","menu_sound"]
const AUDIO_DEMOS := {"vehicle_sound":"REV ENGINE","ambience":"PLAY AMBIENCE","signals":"PLAY RINGS","menu_sound":"PLAY MENU SOUNDS"}
const AUDIO_HELP := [
	["Music in menus and races.","Set to 0% to mute the music."],
	[],
	["All in-game and menu sounds.","Music has its own volume control."],
	["Engines, tires, and gear changes.","Also affects NitroX, impacts, and landings."],
	["Wind, water, and track ambience.","Also plays during track flyovers."],
	["Rings, stunts, and the starting lights.","Hear one ring, then several in a row."],
	["Navigation, confirmation, and back sounds.","Also applies to the pause menu."]
]
const MOTORS := ["Player 1","Player 2","Player 3","Player 4","Engine & Shifting","Tires","Road","NitroX","Impacts"]
const MOTOR_HELP := [
	["Throttle, launch, and gear shifts.","Engine vibration fades at a steady speed."],
	["Wheelspin, drifting, and braking.","Feel pulses as the tires start to slip."],
	["Road surfaces, crests, and suspension.","Road feedback stops while airborne."],
	["Boost from NitroX and speed pads.","You can feel it in the air, too."],
	["Guardrails, rivals, obstacles, and landings.","Harder hits give stronger feedback."]
]
const SETTINGS := ["Camera Shake","Speed Units","Laps","Speed Effects","2-Player Split","Test Mode","Language"]
const KEYS := ["shake","unit","laps","blur","vertical","test","language"]
const VALUES := [["Off","On"],["km/h","mph"],[],["Off","On"],["Horizontal","Vertical"],["Off","On"],Lang.NAMES]
const STEER_X := [204.,258.,334.,412.,492.]
const HINTS := {
	"Language":"Switch between English and German.",
	"Single Player":"Quick Race, Time Trial, Cups, and Driving School",
	"Multiplayer":"Local play for 2–4 players",
	"Options":"Graphics, audio, and controls",
	"Audio":"Adjust volume and race music",
	"Quit":"Quit to desktop",
	"Quick Race":"Six cars on a track of your choice",
	"Time Trial":"Race your best ghost over three laps",
	"Cups":"Nine cups with 7 or 15 races",
	"Driving School":"Five short lessons and two cars to unlock",
	"Easy":"Starter cars and cautious rivals",
	"Medium":"Mid-tier cars and well-timed NitroX",
	"Hard":"Top cars and late braking",
	"Laps":"Quick Race in single player and split-screen",
	"Controls":"Keyboard and gamepad controls for each player",
	"Speed Effects":"Light trails and blur at the screen edges",
	Quality.MAIN:"Adjust display, quality, and frame rate",
	"Vibration":"Adjust by player and effect"
}
var showroom := Garage.new()
var sound := Sound.new()
var background := TextureRect.new()
var canvas := Control.new()
var choices := VBoxContainer.new()
var picker := WorldPicker.new()
var series_id := 0
var back_button := Button.new()
var page := "Start"
var tasks := preload("res://ui/task_panel.gd").new()
var group_index := 0
var car_note := ""
var reference_cars: Array[int] = [-1,-1,-1,-1]
var car_access := {}
var team_cars: Array[int] = []
var favorites := [{},{},{},{}]
const DesignStrip = preload("res://menu/design_strip.gd")
var design_strip := DesignStrip.new()
const CUP_PAGES := ["Cups","Replace Cup"]
const MenuCards = preload("res://menu/cards.gd")
var selected := {}
var history: Array = []
var slot := 0
var cursor := 0
var items: Array = []
var buttons: Array = []
var loading := false
static var shader_hint_shown := false
var loading_note := ""
var switching := false
const Guide = preload("res://menu/guide.gd")
var course: Guide.Card
# Subject of each location photo on the horizontal axis, measured in the
# uncropped 16:9 image. Keep the centre of interest out from under the UI.
const FOCUS := [.478,.363,.527,.47,.473,.57,.53,.473,.476,.488,.472,.464,.346,.503,.474]
var route_guide := Guide.new()
var last_axis := 0
var last_option_axis := 0
var held_direction := 0
var held_device := -1
var volume_direction := 0
var volume_drag := false
var held_stick := false
var next_step := 0.
var rapid_steps := 0
var focus_silent := false
var paint_hint := ""
var inspect_paint := -1
var assist_tip := ""
var hint_tween: Tween
var bind_slot := 0
var bind_pad := false
var listening := false
var bind_note := ""
var rev_held := false


func _ready() -> void:
	Devices.sync_pointer()
	if OS.get_cmdline_user_args().has("--benchmark"):
		loading = true
		showroom.free()
		sound.free()
		route_guide.free()
		canvas.free()
		choices.free()
		picker.free()
		background.free()
		back_button.free()
		add_child(preload("res://core/benchmark.gd").new())
		return
	if not Profile.resume_picker: Seating.clear()
	Profile.read_profile()
	Profile.apply_display(get_viewport())
	add_child(showroom)
	add_child(sound)
	sound.start()
	add_child(background)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	background.mouse_filter = MOUSE_FILTER_IGNORE
	background.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	canvas.mouse_filter = MOUSE_FILTER_IGNORE
	canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	canvas.draw.connect(paint)
	canvas.add_child(route_guide)
	route_guide.hide()
	add_child(picker)
	add_child(choices)
	choices.add_theme_constant_override("separation",8)
	back_button.flat = true
	back_button.focus_mode = FOCUS_NONE
	back_button.text = Lang.text("‹   BACK")
	back_button.add_theme_font_override("font",UI.face())
	back_button.add_theme_font_size_override("font_size",19)
	back_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	back_button.pressed.connect(back)
	add_child(back_button)
	resized.connect(layout)
	Input.joy_connection_changed.connect(pad_changed)
	if Profile.resume_menu:
		history.append(["Start",0,0])
		Profile.resume_menu = false
		if Profile.resume_picker:
			Profile.resume_picker=false
			resume_tracks()
		else: show_page("Main Menu")
		sound.play("back")
	else: show_page("Start")


func resume_tracks() -> void:
	# Return from race results with the same group of people and cars.
	# Restore the normal back stack including the last guest's garage.
	var trial:=Profile.mode in [Profile.TRIAL,Profile.MULTI_TRIAL]
	var multi:=Profile.is_local()
	history.append(["Main Menu",MODES.find("Multiplayer" if multi else "Single Player"),0])
	if multi: history.append(["Multiplayer",0,0])
	history.append(["Race Mode" if multi else "Single Player",int(trial),0])
	if not trial: history.append(["Difficulty",Profile.difficulty,0])
	slot=Profile.players-1
	history.append(["Car",Profile.cars[slot],slot])
	series_id=Profile.last_world()
	history.append(["Select Cup",series_id,slot])
	show_page("Track")


func menu_seat() -> int:
	return slot if page=="Car" else 0


func apply_owner() -> void:
	# Mouse controls are shared even when the keyboard belongs to a guest.
	Seating.select(menu_seat())
	release_scroll()
	last_axis = 0
	last_option_axis = 0
	showroom.direction = 0.
	showroom.drag = false


func pad_changed(id: int,present: bool) -> void:
	if not present and held_device==id: release_scroll()
	Seating.changed(id,present)
	if Seating.open:
		apply_owner()
		if page=="Multiplayer": refresh_lobby()
	canvas.queue_redraw()


func layout() -> void:
	if not is_inside_tree(): return
	var y := 196. if page in PREFERENCES or page=="Bindings" else 282.
	if page=="Remap Controls": y = 180.
	if page=="Start": y = 425
	if page in CATALOG: y = 215 if page=="Car" else 230
	if page=="Driving School": y = 255
	if page in ["Multiplayer","Lineup"]: y = 539
	if page=="Replace Cup": y = 211
	if page=="Track": y = 151
	if page in PICKERS: picker.place(size.x,(size.y-720.)*.5)
	choices.position = Vector2(WorldPicker.MARGIN if page=="Track" else 70,(size.y-720)*.5+y)
	back_button.position = Vector2(53,size.y-52)
	compose_photo()
	canvas.queue_redraw()


func entries() -> Array:
	match page:
		"Start": return ["Start"]
		"Main Menu": return MODES
		"Single Player": return ["Quick Race","Time Trial","Cups","Driving School"]
		"Driving School": return Profile.LESSONS
		"Multiplayer": return ["Continue"]
		"Race Mode": return ["Quick Race","Time Trial","Cups"]
		"Lineup": return ["Resume Cup"]
		"Difficulty": return Profile.DIFFICULTIES
		"Car": return team_cars.map(func(id: int): return Vehicle.NAMES[id])
		"Track":
			var names: Array = []
			for i in Progress.length(series_id):
				names.append(Course.ALL_NAMES[Progress.course(series_id,i)])
			return names
		"Select Cup","Cups": return Profile.Cup.NAMES
		"Replace Cup": return ["Resume","Start a New Cup","Cancel"]
		"Audio": return AUDIO+["Back"]
		"Options": return [Quality.MAIN,"Audio"]+SETTINGS+["Controls","Back"]
		Quality.MAIN,Quality.EXTRA: return Quality.entries(page)
		"Vibration": return MOTORS+["Back"]
		"Controls": return ["Keyboard","Gamepad","Split-Screen","Change Bindings","Vibration","Back"]
		"Bindings": return ["Keyboard","Gamepad P1","Gamepad P2","Gamepad P3","Gamepad P4","Back"]
		"Remap Controls": return Controls.ACTIONS+["Reset to Defaults","Back"]
		"Quit": return ["Back","Quit Game"]
	return []


func row(i: int) -> String:
	var name_text: String = items[i]
	var label := Lang.text(name_text)
	if page=="Multiplayer":
		return Lang.text("Continue    /    %d Players")%Seating.places.size() if Seating.ready() else Lang.text("At least 2 players needed")
	if page=="Car":
		var id := team_cars[i]
		var badge := "★" if id>=35 else "%02d"%Vehicle.NUMBER[id]
		return "%s     %s"%[badge,name_text]
	if page=="Driving School":
		return "%02d     %s%s"%[i+1,label,"    ✓" if Profile.certificates & (1<<i) else ""]
	if page=="Track": return "%02d      %s"%[i+1,name_text]
	if page in Quality.PAGES and Quality.adjustable(name_text):
		return label+"    ‹  "+Lang.text(Quality.value(name_text,Profile.settings))+"  ›"
	if name_text==Quality.MAIN or name_text==Quality.EXTRA:
		return label+"     ›"
	if page=="Audio" and i<AUDIO.size():
		return label+"     ‹  "+Lang.text(audio_value(i))+"  ›"
	if page=="Vibration" and i<MOTORS.size():
		var amount: int = Profile.feedback[Rumble.LEVELS[i]]
		return label+("     ‹  %d %%  ›"%(10*amount) if amount else Lang.text("     ‹  Off  ›"))
	if page=="Options" and name_text in SETTINGS:
		var j := SETTINGS.find(name_text)
		if KEYS[j]=="language":
			return label+"     ‹  "+Lang.NAMES[Lang.CODES.find(Lang.code)]+"  ›"
		var value: int = int(Profile.test_mode) if KEYS[j]=="test" else Profile.settings[KEYS[j]]
		var show := str(value) if VALUES[j].is_empty() else str(VALUES[j][value])
		return label+"     ‹  "+Lang.text(show)+"  ›"
	if page=="Start": return "START    ›"
	return label


func cup_setup() -> bool:
	return page=="Difficulty" and Profile.is_cup()


func show_page(target: String, preferred := -1) -> void:
	if page=="Audio" and target!="Audio":
		sound.audio_preview("")
		volume_drag = false
		rev_held = false
	if page=="Car":
		sound.cancel_preview()
		rev_held = false
	switching = true
	tasks.reset()
	page = target
	picker.prepare(page in PICKERS)
	if page=="Track" and not picker.progress.can_enter(series_id):
		page="Select Cup"
		picker.prepare(true)
		preferred=series_id
	choices.visible=page not in PICKERS
	assist_tip = ""
	if page in ["Start","Main Menu"]:
		Seating.clear()
		reference_cars.fill(-1)
		Profile.players = 1
	elif page=="Multiplayer":
		slot = 0
		if not Seating.open:
			Seating.begin(Devices.controller if Devices.source==Devices.PAD else -1,Input.get_connected_joypads())
	paint_hint = ""
	inspect_paint = -1
	listening = false
	bind_note = ""
	choices.add_theme_constant_override("separation",2 if page=="Car" else (4 if page in ["Remap Controls","Track"] else (4 if page in PREFERENCES else 8)))
	if page=="Track": choices.add_theme_constant_override("separation",3 if series_id else 2)
	showroom.direction = 0.
	showroom.drag = false
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	buttons.clear()
	choices.size=Vector2.ZERO
	var model := 0
	if page in CUP_PAGES or page=="Lineup": Profile.validate_cup(Profile.cup())
	if page=="Car":
		model = preferred if preferred>=0 else Profile.cars[slot]
		if preferred<0: model = Profile.available_car(model,slot)
		group_index = Vehicle.DIVISION[model]
		team_cars.clear()
		car_access.clear()
		for id: int in Vehicle.ORDER:
			if Vehicle.DIVISION[id]==group_index:
				team_cars.append(id)
				car_access[id] = Profile.licensed(id)
	items = entries()
	var active := page in ["Track","Select Cup"] or page in CUP_PAGES or cup_setup()
	background.visible = active
	if not active and course:
		route_guide.release_cards()
		background.texture = null
		course = null
	route_guide.visible = page=="Track"
	showroom.visible = not active
	showroom.preview_mode = page=="Car"
	showroom.focus_zoom = 1.
	back_button.visible = page!="Start"
	var index := 0
	match page:
		"Controls": index = 1 if Devices.source==Devices.PAD else 0
		"Car": index = team_cars.find(model)
		"Driving School": index = Profile.lesson
		"Cups": index = Profile.last_cup().series
		"Select Cup": index = Profile.last_world()
		"Track": index = Profile.last_route(series_id)
		"Difficulty": index = Profile.difficulty
	if preferred>=0 and page!="Car": index = clampi(preferred,0,items.size()-1)
	if page!="Car": group_index = catalog_section(index)
	for i in items.size():
		var small := page in PREFERENCES or page in ["Bindings","Remap Controls"]
		var w := 422 if page!="Start" else 253
		var height := 27 if page=="Remap Controls" else (36 if small else 52)
		if page in PREFERENCES: height = 35 if page in Quality.PAGES else 32
		if page in CATALOG: height = 29 if page=="Car" else 43
		if page=="Track":
			w=WorldPicker.ROW_WIDTH
			height=44 if series_id else 29
		var locked: bool = page=="Car" and not car_access[team_cars[i]]
		var b := UI.button(row(i),w,height,18 if small else (18 if page=="Car" else (19 if page in CUP_PAGES else 22)),locked)
		if locked:
			var model_id:int=team_cars[i]
			b.accessibility_name=Lang.text("Car ")+Vehicle.NAMES[model_id]+Lang.text(". Locked. ")+Profile.license_note(model_id)
			var need:=League.reason(Profile.records,model_id)
			if not need.is_empty():b.accessibility_name+=" "+need
		if page=="Audio" and i<AUDIO.size():
			b.text = Lang.text(items[i]).to_upper()
			b.accessibility_name = row(i)
			b.draw.connect(draw_audio_value.bind(b,i))
		if page in PICKERS:
			picker.mosaic_button(b,i,page=="Cups")
		else: choices.add_child(b)
		if page=="Track":
			b.accessibility_name=row(i)+Lang.text(". Track difficulty %d out of 5.")%Course.Tour.DEMAND[series_id][i]
			b.text=""
			b.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			b.draw.connect(picker.draw_row.bind(b,series_id,i))
		buttons.append(b)
		if page=="Remap Controls" and i<Controls.ACTIONS.size():
			b.draw.connect(binding_glyph.bind(b,i))
			if bind_pad and i in Controls.AXES: b.disabled = true
		if b.disabled: continue
		b.focus_entered.connect(highlight.bind(i))
		b.pressed.connect(choose.bind(items[i],i))
	if page in PICKERS: picker.wire_rows(buttons)
	else: set_section(group_index)
	if page=="Multiplayer": refresh_lobby()
	apply_owner()
	if page=="Lineup":
		showroom.show_car(Profile.cup().cars[0])
		showroom.current.set_paint(Profile.cup().paints[0])
	elif page!="Car":
		showroom.show_car(Profile.cars[0])
		showroom.current.set_paint(Profile.paints[0])
	if not buttons[index].disabled: buttons[index].grab_focus()
	# grab_focus() already updates the model through focus_entered.
	if not buttons[index].has_focus() or cursor!=index: highlight(index)
	layout()
	var list:Control=picker if page in PICKERS else choices
	list.modulate.a = .35
	create_tween().tween_property(list,"modulate:a",1.,.14)
	switching = false


func highlight(index: int) -> void:
	if cursor!=index and not switching:
		if page in ["Car","Audio"]: sound.cancel_preview()
		if volume_direction: release_scroll()
		volume_drag = false
		if not focus_silent: sound.feedback("move",index-cursor)
	cursor = index
	if cup_setup(): tasks.show_cup(Profile.cup(),index)
	if page=="Car":
		paint_hint = ""
		inspect_paint = -1
		assist_tip = ""
		var model := team_cars[index]
		favorites[slot][group_index] = model
		var locked: bool = not car_access[model]
		showroom.show_car(model,locked)
		design_strip.select(-1 if locked else model)
		showroom.preview_design(0 if locked else Profile.garage_paint(slot,model))
		if not locked:
			buttons[index].accessibility_name=Vehicle.NAMES[model]+". Design "+Profile.Designs.title(model,showroom.current.design_id)+"."
		car_note = Profile.license_note(model) if locked else ""
	if background.visible:
		var id := index
		var occurrence := -1
		var available := 0
		var portrait: Guide.Card
		if page=="Track":
			occurrence=Course.Tour.offset(series_id)+index
			id=Progress.course(series_id,index)
			available=Progress.length(series_id)
		elif page in PICKERS:
			var grid:=Profile.cup(index)
			if page=="Cups" and grid.stage and grid.track_id()!=WorldPicker.HERO[index]:
				id=grid.track_id()
			else:
				portrait=picker.covers[index]
		elif cup_setup(): id=Profile.cup().event(0)
		elif page=="Replace Cup":
			var grid:=Profile.cup()
			id=grid.track_id() if items[index]=="Resume" else grid.event(0)
		if portrait:
			if route_guide.active: route_guide.release_cards()
			course=portrait
			background.texture=portrait.picture
		elif not course or course!=route_guide.active or id!=course.id or route_guide.selection!=occurrence:
			course = route_guide.rebuild(id,available,occurrence)
			background.texture = course.picture
		compose_photo()
	canvas.queue_redraw()


func compose_photo() -> void:
	if not course or not background.visible: return
	route_guide.position = Vector2(size.x-50.-route_guide.panel_width*.5,(size.y-720.)*.5+153.)
	if page in PICKERS:
		# The photograph has its own aperture above the profile, even on a
		# wide display. Keep the centre of the race pack inside this area.
		var left:=picker.position.x+picker.slot_size.x*3.+WorldPicker.GAP*2.
		var centre:=(size.y-720.)*.5+207.
		var height:=maxf(maxf(2.*centre,471.),(size.x-left+152.)*9./16.)
		var photo_w:=height*16./9.
		background.size=Vector2(photo_w,height)
		background.position=Vector2((left+size.x-photo_w)*.5,centre-height*.5)
		return
	# Fill the artwork window, preserving the proportions of the photograph.
	# The photograph can slide under the opaque left panel on narrow screens.
	var w:=maxf(size.x-420.,size.y*16./9.)
	var h:=w*9./16.
	var subject: float = FOCUS[course.id] if course.id<Course.Tour.FIRST else .49
	var offset:=clampf(.5*(size.x+291.)-w*subject,size.x-w,420.)
	background.size = Vector2(w,h)
	background.position = Vector2(offset,(size.y-h)*.27)


func go(next: String) -> void:
	history.append([page,team_cars[cursor] if page=="Car" else cursor,slot])
	show_page(next)


func back() -> void:
	if listening:
		end_capture()
		sound.play("back")
		return
	if loading or history.is_empty(): return
	sound.play("back")
	if page in PREFERENCES: Profile.save()
	if page=="Car" and slot>0:
		slot-=1
		show_page("Car")
		return
	var before: Array = history.pop_back()
	slot = before[2]
	show_page(before[0],before[1])


func choose(item: String,pressed_row := -1) -> void:
	if loading or switching: return
	if page in PICKERS or page=="Track":
		var index:=pressed_row if pressed_row>=0 else items.find(item)
		if index<0 or index>=items.size() or items[index]!=item: return
		if cursor!=index: focus_index(index)
		var ok:=picker.progress.can_pick(series_id,index) if page=="Track" else picker.progress.can_enter(index)
		if not ok:
			sound.play("locked")
			return
	if item=="Back" or item=="Cancel":
		back()
		return
	if page==Quality.MAIN and item==Quality.EXTRA:
		sound.play("ok")
		go(item)
		return
	if page==Quality.MAIN and item==Quality.RESET:
		sound.play("ok")
		Quality.restore()
		Profile.settings.quality = 2
		Profile.apply_display(get_viewport())
		showroom.quality()
		Profile.save()
		show_page(page,cursor)
		return
	if page=="Options" and item in SETTINGS and cursor!=items.find(item): focus_index(items.find(item))
	if (page=="Audio" and item in AUDIO) or (page=="Options" and item in SETTINGS) or (page in Quality.PAGES and Quality.adjustable(item)) or (page=="Vibration" and item in MOTORS):
		adjust(1)
		return
	if page=="Multiplayer" and not Seating.ready():
		sound.play("locked")
		refresh_lobby()
		return
	if page=="Car":
		var model := Vehicle.NAMES.find(item)
		if model<0: return
		if model!=showroom.selected:focus_index(model)
		if not Profile.licensed(model) or model!=showroom.selected or not Profile.paint_open(model,showroom.current.design_id):
			sound.play("locked")
			canvas.queue_redraw()
			return
	if Seating.open and not Seating.missing.is_empty():
		sound.play("locked")
		return
	release_scroll()
	# These pages may leave the menu directly. The last choice plays
	# its confirmation on the loading screen in start_race().
	if page not in ["Car","Track","Cups","Lineup"] and not (page=="Replace Cup" and item=="Resume" and not Seating.open): sound.play("ok")
	selected[page] = item
	match page:
		"Start": go("Main Menu")
		"Main Menu":
			slot = 0
			Profile.players = 1
			go(item)
		"Multiplayer":
			Profile.players = Seating.places.size()
			go("Race Mode")
		"Single Player","Race Mode":
			var modes := [Profile.MULTI,Profile.MULTI_TRIAL,Profile.MULTI_CUP] if Seating.open else [Profile.QUICK,Profile.TRIAL,Profile.CUP,Profile.SCHOOL]
			Profile.mode = modes[items.find(item)]
			if item=="Time Trial": go("Car")
			elif item in ["Cups","Driving School"]: go(item)
			else: go("Difficulty")
		"Driving School":
			Profile.lesson = items.find(item)
			go("Car")
		"Difficulty":
			Profile.difficulty = items.find(item)
			go("Car")
		"Select Cup":
			series_id=items.find(item)
			go("Track")
		"Cups":
			var id:=items.find(item)
			if not Profile.tour_progress().can_enter(id): return
			Profile.select_cup(id)
			var grid:=Profile.cup()
			Profile.validate_cup(grid)
			sound.play("ok")
			go("Replace Cup" if grid.stage else "Difficulty")
		"Replace Cup":
			if item=="Resume":
				if not Seating.open: start_race()
				else: go("Lineup")
			elif item=="Start a New Cup": go("Difficulty")
		"Lineup": start_race()
		"Car":
			var car := Vehicle.NAMES.find(item)
			if car<0: return
			Profile.cars[slot] = car
			Profile.paints[slot] = showroom.current.design_id
			Profile.choose_paint(slot,car,Profile.paints[slot])
			if slot+1<Profile.players:
				sound.play("ok")
				slot+=1
				show_page("Car")
			elif Profile.is_cup() or Profile.mode==Profile.SCHOOL:
				if Profile.is_cup():
					if not Profile.tour_progress().can_enter(Profile.cup().series): return
					Profile.start_cup()
				start_race()
			else:
				sound.play("ok")
				go("Select Cup")
		"Track":
			if Profile.select_route(series_id,cursor): start_race()
		"Options": go(item)
		"Controls":
			if item=="Change Bindings": go("Bindings")
			elif item=="Vibration": go(item)
			else: highlight(items.find(item))
		"Bindings":
			bind_pad = items.find(item)>0
			bind_slot = maxi(0,items.find(item)-1)
			go("Remap Controls")
		"Remap Controls":
			if item=="Reset to Defaults":
				Controls.reset_slot(bind_slot,bind_pad)
				bind_note = Lang.text("Defaults restored for P%d.")%(bind_slot+1) if bind_pad else "Keyboard controls reset."
				refresh_bindings()
			else:
				listening = true
				bind_note = ""
				choices.mouse_filter = MOUSE_FILTER_IGNORE
				for b in buttons: b.mouse_filter = MOUSE_FILTER_IGNORE
				canvas.queue_redraw()
		"Quit":
			loading = true
			Profile.close_game(get_tree())


func select_paint(choice := -1,delta := 1) -> void:
	if page!="Car" or showroom.locked:
		sound.play("locked")
		return
	var model:=showroom.selected
	var current:=showroom.current.design_id
	if choice==-1: choice=wrapi(current+delta,0,Profile.Designs.COUNT)
	if choice<0 or choice>=Profile.Designs.COUNT:return
	assist_tip=""
	# The preview cursor is local to this displayed casting. A locked
	# preview can never update the seat, a running cup or the save file.
	showroom.preview_design(choice)
	var unlocked:=Profile.paint_open(model,choice)
	inspect_paint=-1 if unlocked else choice
	paint_hint="" if unlocked else Profile.paint_note(model,choice)
	buttons[cursor].accessibility_name=Vehicle.NAMES[model]+". Design "+Profile.Designs.title(model,choice)+". "+paint_hint
	if unlocked and Profile.garage_paint(slot,model)!=choice:
		Profile.choose_paint(slot,model,choice)
		Profile.save()
	if current!=choice:sound.feedback("adjust",delta)
	canvas.queue_redraw()


func refresh_bindings() -> void:
	for i in Controls.ACTIONS.size(): buttons[i].queue_redraw()
	Profile.save()
	canvas.queue_redraw()


func end_capture() -> void:
	listening = false
	choices.mouse_filter = MOUSE_FILTER_STOP
	for b in buttons: b.mouse_filter = MOUSE_FILTER_STOP
	buttons[cursor].grab_focus()
	canvas.queue_redraw()


func capture_binding(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index==MOUSE_BUTTON_RIGHT: back()
		return
	get_viewport().set_input_as_handled()
	var code := -1
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			back()
			return
		if not bind_pad: code = event.keycode
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index==JOY_BUTTON_START:
			back()
			return
		if bind_pad: code = event.button_index
	elif bind_pad and event is InputEventJoypadMotion and event.axis_value>.62:
		if event.axis==JOY_AXIS_TRIGGER_RIGHT: code = Controls.RT
		if event.axis==JOY_AXIS_TRIGGER_LEFT: code = Controls.LT
	if code<0: return
	bind_note = Controls.rebind(bind_slot,cursor,code,bind_pad)
	if Controls.valid_binding(code,bind_pad):
		end_capture()
		refresh_bindings()
		sound.play("ok")
	else:
		sound.play("locked")
		canvas.queue_redraw()


func adjust(delta: int) -> void:
	if page=="Audio":
		if cursor>=AUDIO.size(): return
		var key: String = AUDIO_KEYS[cursor]
		var value: int = Profile.settings[key]+delta
		value = wrapi(value,0,Playlist.TITLES.size()) if key=="track_song" else clampi(value,0,10)
		if Profile.settings[key]==value:
			sound.play("locked")
			return
		Profile.settings[key] = value
		buttons[cursor].accessibility_name = row(cursor)
		buttons[cursor].queue_redraw()
		sound.adjust()
		sound.audio_preview(key)
		if key in ["music","track_song"]: sound.feedback("adjust",delta)
		Profile.save()
		canvas.queue_redraw()
		return
	if page in Quality.PAGES or page=="Vibration":
		if page in Quality.PAGES:
			if not Quality.adjustable(items[cursor]): return
			Quality.change(items[cursor],delta,Profile.settings)
			Profile.apply_display(get_viewport())
			showroom.quality()
			# Changing a preset affects several rows. Editing any one row
			# can also return the profile from Custom to a named preset.
			for i in buttons.size(): buttons[i].text = row(i).to_upper()
		else:
			if cursor>=MOTORS.size(): return
			var key: String = Rumble.LEVELS[cursor]
			Profile.feedback[key] = wrapi(Profile.feedback[key]+delta,0,11)
			preview_rumble(cursor)
		buttons[cursor].text = row(cursor).to_upper()
		sound.feedback("adjust",delta)
		Profile.save()
		canvas.queue_redraw()
		return
	if page!="Options" or items[cursor] not in SETTINGS: return
	var index := SETTINGS.find(items[cursor])
	var k: String = KEYS[index]
	if k=="language":
		var next := wrapi(Lang.CODES.find(Lang.code)+delta,0,Lang.CODES.size())
		if Profile.set_language(Lang.CODES[next]):
			# Keep the current row focused and any held device attached.
			for i in buttons.size():
				buttons[i].accessibility_name = row(i)
				buttons[i].text = row(i).to_upper()
			back_button.text = Lang.text("‹   BACK")
			sound.feedback("adjust",delta)
		else:
			sound.play("locked")
		canvas.queue_redraw()
		return
	if k=="test":
		if Profile.set_test_mode(not Profile.test_mode):
			favorites=[{},{},{},{}]
			car_access.clear()
			team_cars.clear()
			series_id=0
			slot=0
			showroom.show_car(Profile.cars[0])
			showroom.current.set_paint(Profile.paints[0])
			buttons[cursor].text=row(cursor).to_upper()
			buttons[cursor].accessibility_name=row(cursor)
			sound.feedback("adjust",delta)
		canvas.queue_redraw()
		return
	var v: int = Profile.settings[k]+delta
	if k=="laps": v = wrapi(v,1,6)
	else: v = wrapi(v,0,VALUES[index].size())
	Profile.settings[k] = v
	buttons[cursor].text = row(cursor).to_upper()
	sound.adjust()
	sound.feedback("adjust",delta)
	Profile.save()
	canvas.queue_redraw()


func preview_rumble(index: int) -> void:
	var id := Devices.controller
	if Devices.source!=Devices.PAD or Profile.testing or not Input.get_connected_joypads().has(id): return
	if not Input.has_joy_vibration(id): return
	# Preview only on the controller that just changed the setting.
	var level := Rumble.strength(index)
	if index>=4:
		var seat := maxi(0,Input.get_connected_joypads().find(id))
		level *= Rumble.strength(mini(seat,3))
	if level>0.: Input.start_joy_vibration(id,.275*level,.54*level,.134)
	else: Input.stop_joy_vibration(id)


# Show a single note per session, before the first track allocates its graphics.
static func first_track_note(system: String, driver: String) -> String:
	if shader_hint_shown or system!="Linux" or driver!="vulkan": return ""
	shader_hint_shown = true
	return "On your first visit to a track, the game may pause briefly while the graphics driver prepares shaders."


func start_race() -> void:
	if loading or (Seating.open and not Seating.ready()): return
	loading = true
	loading_note = first_track_note(OS.get_name(), RenderingServer.get_current_rendering_driver_name())
	sound.confirm_race()
	Profile.prepare()
	Profile.save()
	choices.hide()
	picker.hide()
	back_button.hide()
	canvas.queue_redraw()
	# Show the loading card before the renderer allocates track geometry.
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://race/race.tscn")

func catalog_section(i: int) -> int:
	if page=="Car": return group_index
	return 0


func set_section(section: int) -> void:
	group_index = section
	var focusable := []
	for i in buttons.size():
		var b: Button = buttons[i]
		b.visible = catalog_section(i)==section
		if b.visible and not b.disabled: focusable.append(b)
	UI.loop_focus(focusable)
	canvas.queue_redraw()


func focus_index(i: int) -> void:
	# Direct selection takes a model ID. Keyboard and stick navigation
	# below only address buttons that actually exist in the current team.
	if page=="Car":
		if not team_cars.has(i):
			show_page(page,i)
			return
		i = team_cars.find(i)
	if catalog_section(i)!=group_index: set_section(catalog_section(i))
	buttons[i].grab_focus()


func change_group(direction: int) -> void:
	if page in PICKERS:
		focus_index(cursor-cursor%3+wrapi(cursor%3+direction,0,3))
		return
	if page=="Track":
		focus_index(wrapi(cursor+5*direction,0,items.size()))
		return
	if page=="Car":
		var team := wrapi(group_index+direction,0,Vehicle.CLUBS.size())
		var model: int = favorites[slot].get(team,Profile.CAPTAINS[team])
		show_page(page,model)
		sound.feedback("section",direction)
		return


func has_qualifier() -> bool:
	return page in PICKERS and not picker.shortcut(cursor,page=="Cups").is_empty()


func qualification() -> void:
	if not has_qualifier() or (Seating.open and not Seating.ready()): return
	var source:=Progress.source_cup(cursor)
	sound.feedback("section",1)
	if picker.shortcut(cursor,page=="Cups")=="TO CUP":
		focus_index(source)
		return
	var target:=picker.progress.best_qualifier(cursor)
	history.append([page,cursor,slot])
	series_id=source
	show_page("Track",Course.Tour.CATALOG.find(target,Course.Tour.offset(source))-Course.Tour.offset(source))


func browse(event: InputEvent) -> bool:
	if has_qualifier() and ((event is InputEventKey and event.keycode==KEY_V and event.pressed and not event.echo)
			or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_Y)
			or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and picker.shortcut_zone(canvas.size).has_point(event.position))):
		qualification()
		return true
	if event is InputEventKey and event.pressed:
		if page=="Car" and event.keycode in [KEY_LEFT,KEY_RIGHT]:
			select_paint(-1,-1 if event.keycode==KEY_LEFT else 1)
			return true
		if event.keycode in [KEY_LEFT,KEY_PAGEUP,KEY_RIGHT,KEY_PAGEDOWN]:
			change_group(-1 if event.keycode in [KEY_LEFT,KEY_PAGEUP] else 1)
			return true
		if event.keycode in [KEY_DOWN,KEY_UP]:
			navigate(-1 if event.keycode==KEY_UP else 1)
			return true
		if event.keycode in [KEY_HOME,KEY_END]:
			var end := buttons.size()-1
			var index := 0 if event.keycode==KEY_HOME else end
			if page=="Car": buttons[index].grab_focus()
			else: focus_index(index)
			return true
	if event is InputEventJoypadButton and event.pressed:
		if page=="Car" and event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
			select_paint(-1,-1 if event.button_index==JOY_BUTTON_DPAD_LEFT else 1)
			return true
		if event.button_index in [JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_LEFT_SHOULDER]:
			change_group(-1 if event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_LEFT_SHOULDER] else 1)
			return true
	if event is InputEventMouseButton and event.pressed:
		var local: Vector2 = event.position-Vector2(70,(size.y-720.)*.5)
		if page in PICKERS and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			focus_index(wrapi(cursor+(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1),0,items.size()))
			return true
		if page not in PICKERS and page!="Track" and event.button_index==MOUSE_BUTTON_LEFT and Rect2(0,169,425,42).has_point(local):
			change_group(-1 if local.x<212 else 1)
			return true
		if (page!="Car" or local.x<430) and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			navigate(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
			return true
	return false


func steering_card(y: float) -> void:
	var selected_level := Profile.steering[slot]
	UI.slab(canvas,70,y,423,38,Color("0a1a31"),.14)
	write(79,y+16,"STEERING ASSIST",15,UI.AQUA,true)
	write(79,y+32,"P%d"%(slot+1),14,UI.MUTED)
	Glyphs.strip(canvas,Vector2(112,y+27.),Seating.prompt(menu_seat(),[Controls.menu_label(4)],[JOY_BUTTON_Y]),17.)
	for j in Profile.STEERING_LEVELS.size():
		var x: float = STEER_X[j]
		var span: float = STEER_X[j+1]-x
		var active := selected_level==j
		UI.slab(canvas,x,y+3,span-3.,32,UI.GOLD if active else Color("203957"),.14)
		write(x+(span-3.)*.5,y+24,Profile.STEERING_LEVELS[j].to_upper(),15,UI.INK if active else UI.WHITE,true,.5)


func steering_event(event: InputEvent) -> bool:
	var level := -1
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_H:
		level = wrapi(Profile.steering[slot]+(-1 if event.shift_pressed else 1),0,Profile.STEERING_LEVELS.size())
	elif event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_Y:
		level = (Profile.steering[slot]+1)%Profile.STEERING_LEVELS.size()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var y := (size.y-720.)*.5+609.
		if not Rect2(70,y,423,38).has_point(event.position): return false
		level = (Profile.steering[slot]+1)%Profile.STEERING_LEVELS.size()
		for j in Profile.STEERING_LEVELS.size():
			if event.position.x>=STEER_X[j]: level = j
	if level<0: return false
	Profile.steering[slot] = level
	if hint_tween: hint_tween.kill()
	var help := ["You steer and rotate the car yourself.","Gently helps you steer and line up.","Helps with corners and nearly complete spins.","Helps you turn and finish your spins."]
	assist_tip = help[level]
	hint_tween = create_tween()
	hint_tween.tween_interval(3.2)
	hint_tween.tween_callback(func():
		assist_tip = ""
		canvas.queue_redraw())
	Profile.save()
	sound.play("adjust")
	canvas.queue_redraw()
	return true


func preference_click(event: InputEventMouseButton) -> bool:
	if not event.pressed or page not in PREFERENCES: return false
	var wheel := event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]
	if not wheel and event.button_index!=MOUSE_BUTTON_LEFT: return false
	for i in buttons.size():
		if page=="Options" and items[i] not in SETTINGS: continue
		if page=="Audio" and i>=AUDIO.size(): continue
		if page=="Vibration" and i>=MOTORS.size(): continue
		if page in Quality.PAGES and not Quality.adjustable(items[i]): continue
		var b := buttons[i] as Button
		var area := b.get_global_rect()
		if not area.has_point(event.position): continue
		var prior := event.button_index==MOUSE_BUTTON_WHEEL_DOWN
		if not wheel and page=="Audio":
			# The name just selects the row. The same two columns change
			# every setting regardless of title length or current value.
			var x := event.position.x-area.position.x
			if x<AUDIO_LEFT-24.:
				b.grab_focus()
				return true
			prior = x<(AUDIO_LEFT+area.size.x-25.)*.5
		elif not wheel:
			var arrow := b.text.find("‹")
			if arrow<0: return false
			var width := UI.face(true).get_string_size(b.text.left(arrow),HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
			var x := event.position.x-area.position.x-24.-width
			prior = x>=-11. and x<16.
		focus_silent = true
		b.grab_focus()
		focus_silent = false
		adjust(-1 if prior else 1)
		return true
	if wheel:
		navigate(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		return true
	return false


func refresh_lobby() -> void:
	if page!="Multiplayer" or buttons.is_empty(): return
	var next := buttons[0] as Button
	next.text = row(0).to_upper()
	next.disabled = not Seating.ready()
	next.add_theme_color_override("font_disabled_color",Color("96acca"))
	if not next.disabled: next.grab_focus()
	canvas.queue_redraw()


func join_event(event: InputEvent) -> bool:
	# Only the lobby listens for unassigned devices. Joining never also
	# confirms the next screen. P1 remains the owner of all race settings.
	var id := Seating.MISSING
	var remove := -1
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index==JOY_BUTTON_START and event.device!=Seating.host:
			id = event.device
		elif event.button_index==JOY_BUTTON_B:
			remove = Seating.places.find(event.device)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER,KEY_KP_ENTER] and Seating.host>=0:
			id = Seating.KEYBOARD
		elif event.keycode==KEY_BACKSPACE:
			remove = Seating.keyboard_slot()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var local: Vector2 = event.position-Vector2(70,(size.y-720.)*.5)
		for i in range(1,Seating.places.size()):
			if Rect2(349,202+i*64,74,57).has_point(local): remove = i
		if MenuCards.can_add_keyboard() and Rect2(195,460,230,62).has_point(local):
			id = Seating.KEYBOARD
		if remove>=0 or id!=Seating.MISSING:
			Devices.observe(event)
			Seating.remember(0)
	if id==Seating.MISSING and remove<1: return false
	if remove>0:
		if Seating.leave(remove): sound.play("back")
	elif Seating.join(id):
		sound.play("ok")
	else:
		sound.play("locked")
	refresh_lobby()
	return true


func lineup_event(event: InputEvent) -> bool:
	var owner := -1
	if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_Y and event.pressed:
		owner = Seating.places.find(event.device)
	elif event is InputEventKey and event.keycode==KEY_H and event.pressed and not event.echo:
		owner = Seating.keyboard_slot()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var local: Vector2 = event.position-Vector2(70,(size.y-720.)*.5)
		for i in Profile.players:
			if Rect2(250,202+64*i,175,57).has_point(local):
				owner = i
				Devices.observe(event)
				Seating.remember(0)
	if owner<0: return false
	Profile.steering[owner] = (Profile.steering[owner]+1)%Profile.STEERING_LEVELS.size()
	Profile.save()
	sound.play("adjust")
	canvas.queue_redraw()
	return true


func audio_value(i: int) -> String:
	var value: int = Profile.settings[AUDIO_KEYS[i]]
	if AUDIO_KEYS[i]=="track_song": return Playlist.TITLES[value]
	return "%d %%"%(value*10) if value else "Off"


func draw_audio_value(button: Button,i: int) -> void:
	var selected := button.has_focus()
	var right := button.size.x-25.
	var y := button.size.y*.5+6.
	var tint := UI.NIGHT if selected else UI.AQUA
	var label := Lang.text(audio_value(i)).to_upper()
	UI.type(button,Vector2(AUDIO_LEFT,y),"‹",22,tint,true,.5)
	UI.type(button,Vector2(right,y),"›",22,tint,true,.5)
	UI.type(button,Vector2((AUDIO_LEFT+right)*.5,y),label,18,UI.NIGHT if selected else UI.WHITE,true,.5)


func audio_key() -> String:
	if page!="Audio" or cursor>=AUDIO.size(): return ""
	return AUDIO_KEYS[cursor]


func audio_meter() -> Rect2:
	var x := maxf(524.,size.x-677.)
	var span := minf(608.,size.x-x-48.)
	return Rect2(x+40.,(size.y-720.)*.5+405.,span-80.,12.)


func audition_zone() -> Rect2:
	var area := audio_meter()
	return Rect2(area.position+Vector2(0.,40.),Vector2(minf(area.size.x,247.),36.))


func can_audition() -> bool:
	var key := audio_key()
	return key in AUDIO_DEMOS and Sound.level(key)>Sound.QUIET


func meter_event(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		if not volume_drag: return false
		volume_drag = false
		return true
	var key := audio_key()
	if key in ["","track_song"]: return false
	var area := audio_meter()
	if event is InputEventMouseButton:
		if not event.pressed: return false
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and area.grow(10.).has_point(event.position):
			adjust(1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1)
			return true
		if event.button_index!=MOUSE_BUTTON_LEFT: return false
		if not area.grow(10.).has_point(event.position): return false
		volume_drag = true
		release_scroll()
	elif event is InputEventMouseMotion:
		if not volume_drag: return false
		if not event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			volume_drag = false
			return false
	else: return false
	var value := clampi(roundi(10.*(event.position.x-area.position.x)/area.size.x),0,10)
	var change := value-int(Profile.settings[key])
	if change: adjust(change)
	return true


func hold_volume(direction: int,id: int,stick: bool) -> void:
	if not direction:
		if volume_direction and id==held_device and held_stick==stick: release_scroll()
		return
	var key := audio_key()
	if key=="": return
	release_scroll()
	adjust(direction)
	# Deliberate single steps for the soundtrack selector. Sliders repeat
	# while held and stop silently at the end of their range.
	if key=="track_song" or int(Profile.settings[key])+direction not in range(11): return
	volume_direction = direction
	held_device = id
	held_stick = stick
	next_step = .345


func draw_volume(amount: int) -> void:
	var area := audio_meter()
	var x := area.position.x+area.size.x*amount*.1
	var center := area.get_center()
	canvas.draw_rect(Rect2(x-2.,center.y-11.,4.,22.),UI.WHITE)
	var words := "OFF" if amount==0 else "%d %%"%(amount*10)
	write(area.end.x,area.position.y-14.,words,16,UI.GOLD,true,1.)
	if audio_key() not in AUDIO_DEMOS: return
	var zone := audition_zone()
	if not can_audition():
		write(zone.position.x,zone.position.y+23.,"Turn up the volume to preview",16,UI.MUTED)
		return
	var pos := Vector2(zone.position.x+14.,zone.get_center().y)
	UI.slab(canvas,zone.position.x,zone.position.y,zone.size.x,zone.size.y,Color("153956"),.12)
	UI.stripes(canvas,Vector2(zone.end.x-39.,zone.position.y+10.),9,UI.AQUA)
	var keys := Seating.prompt(0,["V"],[Controls.RT],[Glyphs.MOUSE_LEFT])
	Glyphs.strip(canvas,pos,keys,21.)
	write(pos.x+35.,pos.y+6.,AUDIO_DEMOS[audio_key()],16,UI.WHITE,true)


func release_scroll() -> void:
	volume_direction = 0
	held_device = -1
	held_direction = 0
	rapid_steps = 0
	next_step = 0.


func scroll_press(delta: int,device: int,stick: bool) -> void:
	if not delta:
		if held_device==device and held_stick==stick: release_scroll()
		return
	volume_direction = 0
	held_device = device
	held_direction = delta
	held_stick = stick
	rapid_steps = 0
	next_step = .385
	navigate(delta)


func _process(dt: float) -> void:
	if not held_direction and not volume_direction: return
	if loading or switching or listening or (Seating.open and Seating.gamepad(menu_seat())!=held_device):
		release_scroll()
		return
	next_step -= dt
	if next_step<=0. and volume_direction:
		var key := audio_key()
		if key in ["","track_song"] or int(Profile.settings[key])+volume_direction not in range(11):
			release_scroll()
			return
		adjust(volume_direction)
		next_step = .101
	elif next_step<=0.:
		navigate(held_direction)
		rapid_steps += 1
		# Never catch up by skipping rows after a slow model load.
		next_step = .105 if rapid_steps>=5 else .157


func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		volume_drag = false
		rev_held = false
		release_scroll()
		last_axis = 0
		last_option_axis = 0


func _input(event: InputEvent) -> void:
	if loading or not is_node_ready(): return
	var seat := menu_seat()
	if Seating.open:
		if Controls.host_back(event):
			get_viewport().set_input_as_handled()
			Devices.observe(event)
			Seating.remember(0)
			back()
			return
		if (page=="Multiplayer" and join_event(event)) or (page=="Lineup" and lineup_event(event)):
			get_viewport().set_input_as_handled()
			return
		if not Seating.accepts(seat,event):
			get_viewport().set_input_as_handled()
			return
	var old_source := Devices.source
	if Devices.observe(event):
		if Devices.source!=Devices.PAD or Devices.controller!=held_device: release_scroll()
		Seating.remember(seat)
		if old_source!=Devices.source: canvas.queue_redraw()
	if Seating.open and event is InputEventKey:
		# Activate on the down edge only. The matching key-up must not
		# activate the next player's newly focused control.
		if event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_ESCAPE]:
			get_viewport().set_input_as_handled()
			if event.pressed and not event.echo:
				if event.keycode==KEY_ESCAPE: back()
				else: choose(items[cursor])
			return
		if event.keycode in [KEY_UP,KEY_DOWN]:
			get_viewport().set_input_as_handled()
			if event.pressed: navigate(-1 if event.keycode==KEY_UP else 1)
			return
	if page=="Audio" and (meter_event(event) or engine_event(event)):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and preference_click(event):
		get_viewport().set_input_as_handled()
		return
	if listening:
		capture_binding(event)
		return
	if (page=="Car" or (page in CUP_PAGES and items[cursor]=="Resume" and not Seating.open)) and steering_event(event):
		get_viewport().set_input_as_handled()
		return
	if cup_setup() and tasks.handle(event,size):
		sound.play("section")
		canvas.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if page in CATALOG and browse(event):
		get_viewport().set_input_as_handled()
		return
	if page=="Car":
		if engine_event(event) or compare_event(event):
			get_viewport().set_input_as_handled()
			return
		if not showroom.locked and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			var at:Vector2=event.position-Vector2(0.,(size.y-720.)*.5)
			var target:=DesignStrip.hit(at)
			if target!=DesignStrip.NONE:
				if target==DesignStrip.LEFT:select_paint(-1,-1)
				elif target==DesignStrip.RIGHT:select_paint(-1,1)
				else:select_paint(target,signi(target-showroom.current.design_id))
				get_viewport().set_input_as_handled()
				return
	if event is InputEventMouseButton and event.pressed and page not in CATALOG and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		navigate(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
		var delta := 1 if event.button_index==JOY_BUTTON_DPAD_DOWN else -1
		if event.pressed: scroll_press(delta,event.device,false)
		elif delta==held_direction: scroll_press(0,event.device,false)
		get_viewport().set_input_as_handled()
		return
	if page=="Audio" and event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
		var delta := 1 if event.button_index==JOY_BUTTON_DPAD_RIGHT else -1
		if event.pressed: hold_volume(delta,event.device,false)
		elif delta==volume_direction: hold_volume(0,event.device,false)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_A,JOY_BUTTON_START:
				choose(items[cursor])
			JOY_BUTTON_B:
				if history.is_empty():
					sound.play("back")
					go("Quit")
				else: back()
			JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT:
				adjust(1 if event.button_index==JOY_BUTTON_DPAD_RIGHT else -1)
			_: return
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
		back()
		return
	if event.is_action_pressed("ui_cancel"):
		if history.is_empty():
			sound.play("back")
			go("Quit")
		else: back()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and page in PREFERENCES and (event.is_action_pressed("ui_left",true) or event.is_action_pressed("ui_right",true)):
		var step := -1 if event.is_action_pressed("ui_left",true) else 1
		get_viewport().set_input_as_handled()
		if event.echo and page=="Options" and items[cursor] in ["Test Mode","Language"]: return
		if event.echo and page=="Audio":
			var key := audio_key()
			if key in ["","track_song"] or int(Profile.settings[key])+step not in range(11): return
		adjust(step)
	if event is InputEventJoypadMotion:
		# Latch a deliberate direction. Returning through the threshold or
		# wobbling diagonally cannot advance another row or change the paint.
		if event.axis==JOY_AXIS_LEFT_Y:
			var sign_y := UI.axis_step(event.axis_value,last_axis)
			if sign_y!=last_axis:
				if not sign_y or not last_option_axis: scroll_press(sign_y,event.device,true)
				last_axis = sign_y
			get_viewport().set_input_as_handled()
		if event.axis==JOY_AXIS_LEFT_X:
			var sign_x := UI.axis_step(event.axis_value,last_option_axis)
			if not sign_x and volume_direction: hold_volume(0,event.device,true)
			if sign_x and sign_x!=last_option_axis and not last_axis:
				if page=="Audio": hold_volume(sign_x,event.device,true)
				elif page=="Car": select_paint(-1,sign_x)
				elif page in CATALOG: change_group(sign_x)
				elif page in PREFERENCES: adjust(sign_x)
			last_option_axis = sign_x if page in PREFERENCES or page in CATALOG else 0
			get_viewport().set_input_as_handled()
		if event.axis==JOY_AXIS_RIGHT_X:
			showroom.direction = event.axis_value
	if not showroom.visible: return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			showroom.drag = event.pressed and event.position.x>size.x*.4
		if event.pressed and page=="Car" and event.position.x>size.x*.4:
			if event.button_index==MOUSE_BUTTON_WHEEL_UP: showroom.focus_zoom = minf(1.38,showroom.focus_zoom+.065)
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: showroom.focus_zoom = maxf(.84,showroom.focus_zoom-.065)
	if event is InputEventMouseMotion and showroom.drag:
		showroom.turntable.rotation.y+=event.relative.x*.011
		showroom.hold = 2.
	if event is InputEventKey and event.keycode in [KEY_Q,KEY_E] and page=="Car":
		showroom.direction = (1. if event.keycode==KEY_E else -1.) if event.pressed else 0.


func navigate(delta: int) -> void:
	if page in PICKERS:
		focus_index(wrapi(cursor+delta*3,0,items.size()))
		return
	var next := cursor
	for i in buttons.size():
		next = wrapi(next+delta,0,buttons.size())
		if buttons[next].disabled: continue
		if page=="Car": buttons[next].grab_focus()
		elif catalog_section(next)!=group_index:
			focus_silent = true
			focus_index(next)
			focus_silent = false
			sound.feedback("section",delta)
		else: focus_index(next)
		break


func gradient_rect(rect: Rect2, a: Color, b: Color, vertical := false) -> void:
	var p := rect.position
	var q := rect.end
	canvas.draw_polygon(PackedVector2Array([p,Vector2(q.x,p.y),q,Vector2(p.x,q.y)]),
		PackedColorArray([a,a if vertical else b,b,b if vertical else a]))


func write(x: float, y: float, text: String, px: int, color := UI.WHITE, italic := false, align := 0.0, bold := true) -> void:
	UI.type(canvas,Vector2(x,y),text,px,color,italic,align,bold)


func wordmark(x: float, y: float, k: float) -> void:
	canvas.draw_set_transform(Vector2(x,y),0,Vector2.ONE*k)
	UI.slab(canvas,6,13,111,10,UI.GOLD,.46)
	UI.stripes(canvas,Vector2(123,13),10,UI.ORANGE)
	write(-2,99,"WORLD",76,UI.WHITE,true)
	write(263,99,"RACE",76,UI.GOLD,true)
	UI.slab(canvas,4,114,434,3,Color("5bbbea"),.46)
	canvas.draw_set_transform(Vector2.ZERO)


func split_preview(w: float, y: float) -> void:
	var left := w-626.
	UI.slab(canvas,left,y+225.,551,213,UI.INK,.089)
	write(left+41.,y+269.,"2-PLAYER SPLIT",27,UI.AQUA,true)
	var vertical: bool = bool(Profile.settings.vertical)
	write(left+38.,y+327.,"Side by side" if vertical else "Top and bottom",26,UI.WHITE,true)
	write(left+35.,y+364.,"Player 1 left" if vertical else "Player 1 on top",18,UI.PLAYERS[0])
	write(left+33.,y+391.,"Player 2 right" if vertical else "Player 2 below",18,UI.PLAYERS[1])
	var origin := Vector2(left+262.,y+276.)
	var monitor := Vector2(231.,130.)
	canvas.draw_rect(Rect2(origin,monitor).grow(4.),UI.MUTED,false,1.5)
	for slot in 2:
		var region := Profile.screen_rect(2,slot)
		var frame := Rect2(origin+region.position*monitor,region.size*monitor).grow(-2.)
		canvas.draw_rect(frame,Color(UI.PLAYERS[slot],.88))
		var center := frame.get_center()
		write(center.x,center.y+12.,str(slot+1),33,UI.NIGHT,true,.5)


func test_panel(w: float,y: float) -> void:
	var x:=maxf(522.,w-650.)
	var span:=w-x-57.
	var top:=y+204.
	var accent:=UI.GOLD if Profile.test_mode else UI.AQUA
	UI.slab(canvas,x,top,span,256.,UI.INK,.064)
	UI.stripes(canvas,Vector2(x+35.,top+35.),18,accent)
	write(x+76.,top+51.,"TEST MODE",17,accent,true)
	write(x+35.,top+102.,"ALL UNLOCKED" if Profile.test_mode else "REGULAR SAVE",25,UI.WHITE,true)
	var text: Array=[
		"All cars, designs, tracks, and cups are unlocked.",
		"Test results are saved separately.",
		"Turn this off to return to your regular save."
	] if Profile.test_mode else [
		"Test mode unlocks all cars, designs, tracks, and cups.",
		"Test results have their own save file.",
		"Switching modes preserves your progress."
	]
	for i in text.size():Hints.fit(canvas,x+35.,top+145.+i*29.,span-67.,text[i],18,UI.WHITE)


func paint() -> void:
	if items.is_empty(): return
	var y := (size.y-720.)*.5
	var w := size.x
	var h := size.y
	var item: String = items[cursor]
	gradient_rect(Rect2(0,0,w*.61,h),Color("020919fc"),Color("03142900"))
	gradient_rect(Rect2(0,h-178,w,178),Color("01061500"),Color("030d1ce8"),true)
	gradient_rect(Rect2(0,0,w,198),Color("030c1e70") if page in PICKERS else Color("030c1ecc"),Color("030c1e00"),true)
	if page=="Start":
		wordmark(73,y+193,1.075)
		write(77,y+381,"HIGHWAY 35",22,UI.AQUA,true)
	elif not background.visible:
		var compact_logo := page in ["Car","Multiplayer","Lineup"]
		var dense := page in PREFERENCES or page in ["Bindings","Remap Controls"] or compact_logo
		wordmark(70,y+(37 if compact_logo else 53),.62 if dense else .87)
		var heading := "AI Difficulty" if page=="Difficulty" else page
		if page=="Car": heading = (Lang.text("PLAYER %d   /   CAR")%(slot+1)) if Profile.players>1 else "SELECT CAR"
		if page=="Race Mode": heading = Lang.text("RACE MODE   /   %d PLAYERS")%Profile.players
		if page=="Remap Controls": heading = "GAMEPAD   /   P%d"%(bind_slot+1) if bind_pad else "KEYBOARD"
		if page=="Car":
			write(70,y+148,heading.to_upper(),25,UI.PLAYERS[slot] if Seating.open else UI.AQUA,true)
			if Seating.open: write(491,y+148,Seating.seat_label(slot),16,UI.GOLD,true,1.)
			section_bar(y)
		elif page in ["Multiplayer","Lineup"]:
			MenuCards.players(canvas,y,page=="Lineup")
		else:
			write(70,y+((158 if page=="Remap Controls" else 170) if dense else (229 if page=="Driving School" else 252)),heading.to_upper(),29,UI.AQUA,true)
	if not cup_setup() and page in ["Start","Main Menu","Single Player","Difficulty","Multiplayer","Race Mode","Lineup","Car"]:
		var car_id := showroom.selected
		write(w-66,y+84,Vehicle.TEAMS[car_id].to_upper(),18,UI.AQUA,true,1.)
		write(w-68,y+130,Vehicle.NAMES[car_id].to_upper(),36 if Vehicle.NAMES[car_id].length()>15 else 41,UI.WHITE,true,1.)
		if page=="Car":
			write(w-68,y+162,Vehicle.PILOTS[car_id].to_upper(),19,UI.MUTED,true,1.)
			if can_listen(): engine_button()
			var narrow := w<1160
			car_stats(w,y+576,car_id,narrow)
			if showroom.locked: unlock_card(y)
			else: paint_choices(y)
			steering_card(y+609)
		elif page not in ["Multiplayer","Lineup","Race Mode"]:
			var owned:=Vehicle.NAMES.size() if Profile.test_mode else League.STARTERS.size()+League.count(Profile.records)
			write(w-68,y+612,Lang.text("CARS    %02d / %d        CUPS    %d / %d")%[owned,Vehicle.NAMES.size(),Profile.tour_progress().open_cups,Profile.Cup.NAMES.size()],18,UI.MUTED,true,1.)
	if page=="Driving School":
		gradient_rect(Rect2(0,h-210,w,157),Color("04132b00"),Color("04132bfa"),true)
		Hints.school_rewards(canvas,w,y)
		write(70,y+578,Profile.LESSON_GOALS[cursor],19,UI.WHITE)
		write(70,y+614,"VOLT VAULT     •     1 LAP     /     2 MIN",16,UI.AQUA,true)
	if page in PICKERS:
		var edge:=picker.position.x+picker.slot_size.x*3.+WorldPicker.GAP*2.
		canvas.draw_rect(Rect2(0,0,edge-63.,h),Color("04132b"))
		gradient_rect(Rect2(edge-63.,0,192,h),Color("04132b"),Color("04132b00"))
		gradient_rect(Rect2(edge-63.,y+215,w-edge+63.,223.),Color("04132b00"),Color("04132b"),true)
		gradient_rect(Rect2(0.,y+438,w,h-y-438.),Color("04132b"),Color("020919"),true)
		picker.overview(canvas,y,cursor,page=="Cups")
	elif page=="Replace Cup" or cup_setup():
		canvas.draw_rect(Rect2(0,0,410,h),Color("04132b"))
		gradient_rect(Rect2(410,0,200,h),Color("04132b"),Color("04132b00"))
		wordmark(70,y+37,.62)
		write(70,y+153,"AI DIFFICULTY" if cup_setup() else "CUP IN PROGRESS",26,UI.AQUA,true)
		write(70,y+182,"SINGLE PLAYER" if not Seating.open else Lang.text("%d PLAYERS     /     P1 PICKS")%Profile.players,17,UI.WHITE,true)
		MenuCards.calendar(canvas,y,Profile.cup(),item=="Resume",cup_setup() and tasks.opened)
		if cup_setup(): tasks.draw(canvas)
		if not cup_setup() and item!="Resume":
			var grid := Profile.cup()
			write(70,y+402,Lang.text("%s   /   %d of %d races complete")%[grid.name_text(),grid.stage,grid.length],18)
			write(70,y+433,"Your current standings are replaced",18,UI.ORANGE)
			write(70,y+459,"only when you start the new cup.",18,UI.ORANGE)
	elif page=="Track":
		canvas.draw_rect(Rect2(0,0,422,h),Color("04132b"))
		gradient_rect(Rect2(422,0,181,h),Color("04132b"),Color("04132b00"))
		gradient_rect(Rect2(420.,y+263.,w-420.,h-y-263.),Color("04132b00"),Color("04132bfd"),true)
		gradient_rect(Rect2(428.,y+326.,w-428.,h-y-326.),Color("04132b00"),Color("010716fb"),true)
		UI.slab(canvas,w-72.-route_guide.panel_width,y+46,route_guide.panel_width,219,Color("020c22ce"))
		route_guide.visible=not loading
		picker.route_details(canvas,y,series_id,cursor,course)
	if page in PREFERENCES or page in ["Quit","Controls","Bindings","Remap Controls"]:
		gradient_rect(Rect2(510,0,w-510,h),Color("030d1c75"),Color("030d1cb0"))
		if page in Quality.PAGES or page in ["Audio","Vibration"] or (page=="Controls" and item=="Vibration"):
			preference_panel(w,y,item)
		elif page=="Controls": guide(item,w,y)
		elif page=="Bindings": guide("Gamepad" if cursor in [1,2,3,4] else "Keyboard",w,y,clampi(cursor-1,0,3))
		elif page=="Remap Controls": binding_panel(w,y)
		elif page=="Options" and item=="Test Mode":
			test_panel(w,y)
		elif page=="Options" and item=="2-Player Split":
			split_preview(w,y)
		elif page=="Options":
			UI.slab(canvas,w-626,y+246,551,168,UI.INK)
			write(w-581,y+303,item.to_upper(),31,UI.AQUA,true)
			write(w-581,y+349,HINTS.get(item,"Back to the main menu" if item=="Back" else "Use left and right to adjust."),20)
	if page not in PREFERENCES and page not in CUP_PAGES and page not in ["Car","Multiplayer","Lineup","Controls","Track","Select Cup","Start","Bindings","Remap Controls","Driving School"]:
		var hint := str(HINTS.get(item,""))
		if page=="Race Mode":
			hint = ["Free-for-all • Up to six cars including AI",Lang.text("Three laps for %s • No AI or contact")%Lang.player_count(Profile.players),"Nine championships for your group"][cursor]
		if page=="Quit": hint = "Quit the game?"
		write(69,y+602,hint,19,UI.MUTED,false,0,false)
	if page in CUP_PAGES and item=="Resume" and not Seating.open:
		if assist_tip!="": write(70,y+600,assist_tip,15,UI.AQUA)
		steering_card(y+609)
	if Profile.test_mode:
		UI.slab(canvas,w*.5-64.,y+11.,128.,28.,UI.GOLD)
		write(w*.5,y+31.,"TEST MODE",16,UI.NIGHT,true,.5)
	if Profile.save_error: write(w-70,y+530,"Save failed",16,UI.ORANGE,false,1.)
	canvas.draw_rect(Rect2(0,h-62,w,62),Color("030d1cef"))
	canvas.draw_line(Vector2(0,h-62),Vector2(w,h-62),Color("365878"),1.4)
	if Seating.open and not Seating.missing.is_empty():
		var seat := Seating.places.find(Seating.MISSING)
		var message := Lang.text("Reconnect the gamepad for P%d.")%(seat+1)
		UI.slab(canvas,w-483.,27.,420.,47.,UI.INK)
		write(w-270.,58.,message,18,UI.GOLD,true,.5)
	var parts: Array = []
	if listening:
		parts.append([Seating.prompt(menu_seat(),["Esc"],[JOY_BUTTON_START],[Glyphs.MOUSE_RIGHT]),"CANCEL"])
	else:
		if page in PICKERS:
			if has_qualifier() and Devices.source!=Devices.MOUSE:
				parts.append([Seating.prompt(0,["V"],[JOY_BUTTON_Y]),picker.shortcut(cursor,page=="Cups")])
			parts.append([Seating.prompt(0,["←","↑","↓","→"],[Glyphs.CROSS],[Glyphs.MOUSE_WHEEL]),"CUP"])
		elif page=="Track":
			if Devices.source!=Devices.MOUSE:
				parts.append([Seating.prompt(0,["PgUp","PgDn"],[JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]),"SKIP 5"])
		if page not in PICKERS and page not in ["Start","Multiplayer","Lineup"] and not (page=="Audio" and Devices.source==Devices.MOUSE):
			parts.append([Seating.prompt(menu_seat(),[Controls.menu_label(0),Controls.menu_label(1)],[Glyphs.DIRECTION_Y],[Glyphs.MOUSE_WHEEL] if page in CATALOG or page in PREFERENCES else []),"CARS" if page=="Car" else "SELECT"])
		if page=="Car" and not showroom.locked:
			parts.append([Seating.prompt(menu_seat(),[Controls.menu_label(2),Controls.menu_label(3)],[Glyphs.DIRECTION_X]),"DESIGN"])
		if page=="Audio" and cursor<AUDIO.size():
			parts.append([Seating.prompt(0,["←","→"],[Glyphs.DIRECTION_X],[Glyphs.MOUSE_WHEEL]),"CHANGE"])
		elif (page!="Multiplayer" or Seating.ready()) and not (page=="Car" and (showroom.locked or inspect_paint>0)) and not (page in PICKERS and not picker.progress.can_enter(cursor)):
			var action := "START" if page=="Start" else ("P1 CONTINUE" if page in ["Multiplayer","Lineup"] else "CONFIRM")
			if page=="Select Cup": action="TO TRACKS"
			if page=="Cups": action="RESUME" if Profile.cup(cursor).stage else "CONTINUE"
			if page=="Track": action="TO RACE"
			parts.append([Seating.prompt(menu_seat(),[Controls.menu_label(5)],[JOY_BUTTON_A]),action])
		parts.append([Seating.prompt(menu_seat(),["Esc"],[JOY_BUTTON_B],[Glyphs.MOUSE_RIGHT] if page!="Start" else []),"QUIT" if page=="Start" else "BACK"])
	Glyphs.legend(canvas,Vector2(w-60.,h-31.),parts,w-257.,25.)
	if loading:
		canvas.draw_rect(Rect2(Vector2.ZERO,size),Color("030817ed"))
		UI.stripes(canvas,Vector2(73,h*.5-98),34,UI.GOLD)
		write(72,h*.5+22,Course.ALL_NAMES[Profile.track].to_upper(),61,UI.WHITE,true)
		write(72,h*.5+72,"LOADING RACE",21,UI.AQUA,true)
		if not loading_note.is_empty():
			var note_size := MenuCards.fit(loading_note,w-144.,18,false,false)
			write(72,h*.5+110,loading_note,note_size,UI.MUTED,false,0.,false)
		var tip: String = Course.ALL_HINTS[Profile.track]
		if Profile.mode==Profile.SCHOOL: tip = Profile.LESSON_GOALS[Profile.lesson]
		write(72,h-67,tip,MenuCards.fit(tip,w-144.,18 if w<1170 else 21,false),UI.MUTED)


func section_bar(y: float) -> void:
	var title := "%02d   –   %02d"%[group_index*Guide.GROUP_SIZE+1,mini(Course.NAMES.size(),(group_index+1)*Guide.GROUP_SIZE)]
	if page=="Car": title = Vehicle.CLUBS[group_index].to_upper()
	UI.slab(canvas,70,y+169,417,39,Color("193c5af2"))
	write(278,y+196,title,20,UI.WHITE,true,.5)
	if page=="Car" and Devices.source!=Devices.MOUSE:
		Glyphs.strip(canvas,Vector2(90.,y+189.),Seating.prompt(slot,["PgUp"],[JOY_BUTTON_LEFT_SHOULDER]),23.)
		Glyphs.strip(canvas,Vector2(472.,y+189.),Seating.prompt(slot,["PgDn"],[JOY_BUTTON_RIGHT_SHOULDER]),23.,1.)
	else:
		write(94,y+197,"‹",27,UI.GOLD,true,.5)
		write(471,y+197,"›",27,UI.GOLD,true,.5)
	if page=="Car":
		for i in Vehicle.CLUBS.size():
			UI.slab(canvas,70.+i*83.,y+206,79,3,UI.GOLD if i==group_index else Color("346180"),.35)


const STYLES := {
	Vehicle.Chassis.TOURING: ["ALL-ROUNDER","Balanced steering and forgiving drifts."],
	Vehicle.Chassis.LIGHT: ["LIGHTWEIGHT","Quick to turn, lifts off more easily over crests."],
	Vehicle.Chassis.AERO: ["RACE CAR","Stays planted and regains grip quickly."],
	Vehicle.Chassis.DRIFT: ["DRIFT","Wider drifts earn more NitroX."],
	Vehicle.Chassis.MUSCLE: ["MUSCLE CAR","Throttle swings the tail out farther in a drift."],
	Vehicle.Chassis.TRUCK: ["HEAVYWEIGHT","Holds its line in a collision. Brake early."],
	Vehicle.Chassis.SPEED: ["SPRINT","Keeps its speed longer after boosting."]
}


func can_listen() -> bool:
	return not showroom.locked and Profile.settings.sound>0 and Profile.settings.vehicle_sound>0


func engine_zone() -> Rect2:
	return Rect2(size.x-253.,(size.y-720.)*.5+178.,187.,34.)


func engine_button() -> void:
	var area := engine_zone()
	var center := area.get_center()
	UI.slab(canvas,area.position.x,area.position.y,area.size.x,area.size.y,Color("132f4d"),.12)
	var tokens := Seating.prompt(slot,["V"],[Controls.RT],[Glyphs.MOUSE_LEFT])
	var pos := Vector2(area.position.x+14.,center.y)
	Glyphs.strip(canvas,pos,tokens,19.)
	write(area.position.x+44.,center.y+5.,"REV ENGINE",15,UI.WHITE,true)
	for j in 5:
		var h: float = [6.,12.,18.,9.,5.][j]
		var at := area.end.x-31.+4.*j
		canvas.draw_line(Vector2(at,center.y-h*.5),Vector2(at,center.y+h*.5),UI.AQUA,2.)


func engine_event(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion and event.axis==JOY_AXIS_TRIGGER_RIGHT and event.axis_value<.25:
		rev_held = false
	if page=="Audio":
		if not can_audition(): return false
	elif not can_listen(): return false
	if event is InputEventKey:
		if event.keycode!=KEY_V: return false
		if not event.pressed or event.echo: return true
	elif event is InputEventJoypadMotion:
		if event.axis!=JOY_AXIS_TRIGGER_RIGHT: return false
		if rev_held or event.axis_value<.57: return true
		rev_held = true
	elif event is InputEventMouseButton:
		var area := audition_zone() if page=="Audio" else engine_zone()
		if event.button_index!=MOUSE_BUTTON_LEFT or not area.has_point(event.position): return false
		if not event.pressed: return true
	else: return false
	release_scroll()
	if page=="Audio": sound.audio_preview(audio_key(),true)
	else: sound.rev_engine(team_cars[cursor])
	return true


func compare_zone() -> Rect2:
	var x := maxf(542.,size.x-660.)
	var span := (size.x-x-42.)*.2
	return Rect2(x+2.16*span,(size.y-720.)*.5+609.,1.54*span,26.)


func compare_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		if event.keycode!=KEY_TAB: return false
		if event.echo: return true
	elif event is InputEventJoypadButton:
		if event.button_index!=JOY_BUTTON_BACK: return false
	elif event is InputEventMouseButton:
		if event.button_index!=MOUSE_BUTTON_LEFT or not compare_zone().has_point(event.position): return false
	else: return false
	if event.is_pressed():
		reference_cars[slot] = team_cars[cursor] if reference_cars[slot]<0 else -1
		sound.play("adjust")
		canvas.queue_redraw()
	return true


func ratings(car: int) -> Array[int]:
	var stats: Dictionary = Vehicle.RATINGS[car]
	return [stats.speed,stats.braking,stats.acceleration,stats.handling,stats.boost]


func car_stats(width: float,y: float,car: int,narrow: bool) -> void:
	var x := maxf(542.,width-660.)
	var span := (width-x-42.)*.2
	UI.slab(canvas,x-19.,y-46.,span*5.+10.,108.,UI.INK)
	var info: Array = STYLES[Vehicle.CHASSIS[car]]
	var split := x+173.
	write(x+3.,y-20.,info[0],17,UI.GOLD,true)
	canvas.draw_line(Vector2(split-9.,y-34.),Vector2(split-13.,y-18.),Color("477697"),2.)
	var ref := reference_cars[slot]
	var hint: String = info[1]
	if ref==car: hint = "Choose another car to compare."
	elif ref>=0: hint = Lang.text("Against %s   /   Weight %d of %d")%[Vehicle.NAMES[ref],Vehicle.WEIGHT[ref],Dynamics.MASS.size()]
	write(split+2.,y-20.,hint,16,UI.WHITE,false,0.,false)
	var names := ["SPEED","BRAKING POWER","ACCELERATION","HANDLING","NITROX"]
	var values := ratings(car)
	var baseline := ratings(ref) if ref>=0 else values
	var unit := (span-(37. if ref>=0 else 14.))/Vehicle.MAX_STAT
	var label_px := 14 if narrow else 16
	# Keep a full gap between columns in both languages and fallback fonts.
	for stat in names:
		while label_px>11 and UI.face().get_string_size(Lang.text(stat),HORIZONTAL_ALIGNMENT_LEFT,-1,label_px).x>span-12.:
			label_px-=1
	for i in names.size():
		var at := x+i*span
		var tint := UI.AQUA if i==4 else UI.GOLD
		write(at,y+4,names[i],label_px,UI.AQUA if i==4 else UI.MUTED)
		for j in Vehicle.MAX_STAT:
			UI.slab(canvas,at+j*unit,y+14,unit-2.6,14,tint if j<values[i] else Color("294565"),.26)
		if ref>=0:
			var diff := values[i]-baseline[i]
			var mark := "%+d"%diff if diff else "="
			var ink := UI.MUTED if not diff else (UI.AQUA if diff>0 else Color("ff936e"))
			write(at+span-24.,y+27.,mark,17,ink,false,.5)
	var weight: int = Vehicle.WEIGHT[car]
	var text_size := 13 if narrow else 15
	write(x-4.,y+52.,Lang.text("WEIGHT    %d/%d")%[weight,Dynamics.MASS.size()],text_size,UI.WHITE,true)
	if weight>=5: write(x+span*1.25,y+52.,"BRAKE +NX",text_size,UI.AQUA,true)
	write(x+5.*span-14.,y+52.,Lang.text("CAPACITY    %d NX")%Dynamics.capacity(values[4]),text_size,UI.AQUA,true,1.)
	var zone := compare_zone()
	var caption := "STOP COMPARING" if ref>=0 else "COMPARE"
	var tokens := Seating.prompt(slot,["Tab"],[JOY_BUTTON_BACK])
	var width_hint := Glyphs.width(tokens,18.)
	var block := width_hint+7.+UI.face(true).get_string_size(Lang.text(caption),HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x
	while text_size>11 and block>zone.size.x-12.:
		text_size-=1
		block=width_hint+7.+UI.face(true).get_string_size(Lang.text(caption),HORIZONTAL_ALIGNMENT_LEFT,-1,text_size).x
	var left := zone.get_center().x-block*.5
	UI.slab(canvas,zone.position.x,zone.position.y,zone.size.x,zone.size.y,Color("176281") if ref>=0 else Color("1f3954"),.15)
	Glyphs.strip(canvas,Vector2(left,zone.get_center().y),tokens,18.)
	write(left+width_hint+7.,y+52.,caption,text_size,UI.WHITE,true)


func unlock_card(y:float) -> void:
	Hints.locked_car(canvas,y,car_note)


func paint_choices(y: float) -> void:
	design_strip.draw(canvas,y,showroom.current.design_id,paint_hint)
	if inspect_paint>0:return
	if assist_tip!="": write(70,y+600,assist_tip,15,UI.AQUA)
	else:
		if Devices.source==Devices.MOUSE:
			write(72.,y+601,"DRAG TO ROTATE",15,UI.MUTED)
		else:
			Glyphs.strip(canvas,Vector2(71.,y+596.),Seating.prompt(menu_seat(),[Controls.menu_label(11),Controls.menu_label(12)],[Glyphs.RIGHT_X]),18.)
			write(128.,y+601,"ROTATE",15,UI.MUTED)
		if Devices.source!=Devices.PAD:
			Glyphs.strip(canvas,Vector2(247.,y+596.),[Glyphs.MOUSE_WHEEL],17.)
			write(275.,y+601,"ZOOM",15,UI.MUTED)


func binding_glyph(b: Button,index: int) -> void:
	var icons:=Glyphs.binding(bind_slot,index,bind_pad)
	Glyphs.strip(b,Vector2(b.size.x-20.,b.size.y*.5),icons,21.,1.,166.)


func binding_panel(w: float, y: float) -> void:
	var x := maxf(530.,w-664.)
	var span := minf(w-x-54.,530.)
	UI.slab(canvas,x-32,y+213,span+20.,261,UI.INK,.09)
	var action: String = items[cursor]
	write(x,y+272,action.to_upper(),24 if span<460. else 29,UI.AQUA,true)
	if cursor<Controls.ACTIONS.size():
		var tokens:=Glyphs.binding(bind_slot,cursor,bind_pad)
		Glyphs.strip(canvas,Vector2(x+span-20.,y+262.),tokens,48.,1.,span*.35)
	if listening:
		write(x,y+322,"Press a gamepad button" if bind_pad else "Press a key",20,UI.GOLD)
	elif cursor>=Controls.ACTIONS.size():
		var extra:="Default bindings for this player" if cursor==Controls.ACTIONS.size() else "Changes saved."
		write(x,y+322,extra,18,UI.WHITE)
	else:
		var prompt:=Glyphs.strip(canvas,Vector2(x,y+316.),Seating.prompt(menu_seat(),["Enter"],[JOY_BUTTON_A]),24.)
		write(x+prompt+13.,y+322,"Rebind",19)
	if bind_pad:
		write(x,y+367,"Swap buttons and triggers.",17,UI.MUTED)
		write(x,y+394,"Both sticks rotate the car in the air.",16,UI.MUTED)
	else:
		write(x,y+367,"Assigned controls swap places.",17,UI.MUTED)
		write(x,y+394,"Driving keys also work in midair.",16,UI.MUTED)
	write(x,y+437,bind_note,17,UI.GOLD)


func preference_panel(w: float,y: float,item: String) -> void:
	var x := maxf(524.,w-677.)
	var span := minf(608.,w-x-48.)
	var left := x+40.
	var graphics := page in Quality.PAGES
	var color := UI.AQUA if graphics else UI.GOLD
	var top := y+183.
	UI.slab(canvas,x,top,span,326. if page=="Audio" else 290.,UI.INK,.064)
	UI.stripes(canvas,Vector2(left,top+36.),18,color)
	var section := "GAMEPAD  /  VIBRATION"
	if page=="Audio": section = "AUDIO  /  "+("SOUNDTRACK" if cursor==1 else Lang.text("VOLUME"))
	if graphics:
		section = Lang.text("GRAPHICS  /  ")+Lang.text(Quality.value(Quality.PRESET,Profile.settings)).to_upper()
	write(left+41.,top+52.,section,17,color,true)
	write(left,top+108.,item.to_upper(),24 if span<550. else 29,UI.WHITE,true)
	var lines := ["Your settings are saved automatically."]
	var amount := -1
	if item=="Back": pass
	elif graphics:
		lines = Quality.hint(item,Profile.settings.quality)
	elif page=="Audio":
		if cursor==1: lines = Playlist.NOTES[Profile.settings.track_song]
		else:
			amount = Profile.settings[AUDIO_KEYS[cursor]]
			lines = AUDIO_HELP[cursor]
	elif page=="Vibration":
		amount = Profile.feedback[Rumble.LEVELS[cursor]]
		if cursor<4: lines = ["Overall strength for this player.","Set to 0% to turn vibration off."]
		else: lines = MOTOR_HELP[cursor-4]
	else:
		lines = ["Set the strength for each player.","Adjust engine, tires, road, boost, and impact."]
	for i in lines.size():
		var length := UI.face().get_string_size(Lang.text(lines[i]),HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
		var px := mini(19,floori(19.*(span-75.)/maxf(1.,length)))
		write(left,top+151.+i*28.,lines[i],px,UI.WHITE)
	if amount>=0:
		var size_x := (span-80.)*.1
		for i in 10: UI.slab(canvas,left+i*size_x,top+222.,size_x-4.,12.,color if i<amount else Color("284467"))
		if page=="Audio": draw_volume(amount)
	elif item!="Back":
		var keys := Seating.prompt(menu_seat(),["←","→"],[Glyphs.DIRECTION_X]) if page=="Audio" or (graphics and Quality.adjustable(item)) else Seating.prompt(menu_seat(),["Enter"],[JOY_BUTTON_A])
		var length := Glyphs.strip(canvas,Vector2(left,top+230.),keys,23.)
		write(left+length+14.,top+236.,"ADJUST" if page=="Audio" or (graphics and Quality.adjustable(item)) else "CONFIRM",16,color,true)


func guide(item: String,w: float,y: float,index := 0) -> void:
	var x := maxf(520.,w-698.)
	var span := minf(w-x-56.,604.)
	var narrow := span<521.
	var left := x+(34. if narrow else 54.)
	var at := left+(168. if narrow else 213.)
	var px := 16 if narrow else 19
	UI.slab(canvas,x,y+112,span,494,UI.INK,.075)
	if item=="Split-Screen":
		var names := ["Player 1","Start on gamepad","Enter","B / Backspace","Garage","Mouse / Esc","Pause","Time Trial"]
		var keys := ["Select mode and track","Join with your own gamepad","Add the keyboard once","Leave a guest slot","Each player picks a car","Available to all players","The player who paused can resume","Local players only, no contact"]
		for i in names.size():
			var base := y+166+45*i
			write(left,base,names[i],px,UI.AQUA)
			var letters := UI.face(false,false).get_string_size(Lang.text(keys[i]),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			var sz:=mini(px,floori(px*(x+span-12.-at)/maxf(1.,letters)))
			write(at,base,keys[i],sz,UI.WHITE,false,0,false)
		write(left,y+555,"Choose steering assist for each player in the garage.",px-1,UI.GOLD)
		write(left,y+581,"Change the two-player layout in Options.",px-1,UI.WHITE)
		return
	var gamepad := item=="Gamepad"
	for i in Glyphs.NAMES.size():
		var base := y+151.+39.5*i
		var tint := UI.GOLD if i in [2,3,4] else UI.AQUA
		write(left,base+6.,Glyphs.NAMES[i],px,tint)
		var tokens:=Glyphs.guide(index,i,gamepad)
		Glyphs.strip(canvas,Vector2(at,base),tokens,29. if gamepad else 25.,0.,x+span-at-18.)
	canvas.draw_line(Vector2(left,y+532.),Vector2(x+span-24.,y+532.),Color("366084"),1.25)
	var hint:="Use the left stick for rolls and flips." if gamepad else "Release the throttle and press again to flip."
	write(left,y+560,hint,15 if narrow else 18,UI.GOLD)
	write(left,y+584,"Tap the handbrake to drift.",15 if narrow else 17,UI.MUTED)
