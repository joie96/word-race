extends SceneTree
## Real GUI focus, model selection, team and paint controls for the garage.
const Profile = preload("res://core/profile.gd")
const Fleet = preload("res://race/fleet.gd")
const Seating = preload("res://race/seating.gd")
const Menu = preload("res://menu/menu.gd")
var failures := 0
var checks := 0
var menu: Menu


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.settings.quality = 0
	run.call_deferred()


func expect(condition: bool,reason: String) -> void:
	checks+=1
	if condition: return
	if failures<12: push_error(reason)
	failures+=1


func key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.keycode = code
		root.push_input(event,true)


func pad(code: JoyButton,slot := 0) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = down
		event.device = slot
		root.push_input(event,true)


func stick(amount: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = amount
	root.push_input(event,true)


func click(x: float,y: float) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = Vector2(x,y+(menu.size.y-720.)*.5)
		event.pressed = down
		event.button_index = MOUSE_BUTTON_LEFT
		root.push_input(event,true)


func teams() -> void:
	menu.show_page("Car",0)
	var seen := {}
	var ids := []
	for team in Fleet.CLUBS.size():
		expect(menu.group_index==team,"RB advances one team")
		var n := Fleet.DIVISION.count(team)
		expect(menu.buttons.size()==n and menu.items.size()==n and menu.team_cars.size()==n,"only active team creates controls")
		for i in n:
			var id := menu.team_cars[menu.cursor]
			expect(not seen.has(id) and Fleet.DIVISION[id]==team,"single membership of car %d"%id)
			expect(menu.items[menu.cursor]==Fleet.NAMES[id] and menu.showroom.selected==id,"displayed car and label agree")
			expect(root.gui_get_focus_owner()==menu.buttons[menu.cursor],"real focus on the active car")
			seen[id] = true
			pad(JOY_BUTTON_DPAD_DOWN)
		expect(menu.group_index==team and menu.cursor==0,"vertical wrap within team")
		key(KEY_UP)
		expect(menu.cursor==n-1,"up wraps to last car")
		ids.append(menu.showroom.selected)
		pad(JOY_BUTTON_RIGHT_SHOULDER)
	expect(seen.size()==Fleet.NAMES.size(),"all 37 cars")
	for i in range(Fleet.CLUBS.size()-1,-1,-1):
		pad(JOY_BUTTON_LEFT_SHOULDER)
		expect(menu.group_index==i and menu.showroom.selected==ids[i],"LB remembers each model")
	key(KEY_PAGEDOWN)
	expect(menu.group_index==1 and menu.showroom.selected==ids[1],"keyboard next team")
	key(KEY_PAGEUP)
	expect(menu.group_index==0 and menu.showroom.selected==ids[0],"keyboard previous team")
	click(467,187)
	expect(menu.group_index==1,"mouse next team")
	click(94,187)
	expect(menu.group_index==0,"mouse previous team")
	key(KEY_HOME)
	expect(menu.showroom.selected==0,"Home in current team")
	key(KEY_END)
	expect(menu.showroom.selected==ids[0],"End in current team")
	var pick := menu.showroom.selected
	menu.slot = 1
	menu.show_page("Car",1)
	menu.change_group(-1)
	expect(menu.showroom.selected!=pick,"team history belongs to one player")
	menu.slot = 0
	menu.show_page("Car",pick)


func compare() -> void:
	var selected := menu.showroom.selected
	key(KEY_TAB)
	expect(menu.reference_cars[0]==selected and menu.showroom.selected==selected,"Tab pins car and preserves focus")
	pad(JOY_BUTTON_RIGHT_SHOULDER)
	expect(menu.reference_cars[0]==selected and menu.showroom.selected!=selected,"compare across teams")
	var old := menu.ratings(selected)
	var stats: Dictionary = menu.Vehicle.RATINGS[selected]
	expect(old==[stats.speed,stats.braking,stats.acceleration,stats.handling,stats.boost],"physics ratings in garage order")
	pad(JOY_BUTTON_BACK)
	expect(menu.reference_cars[0]==-1 and menu.page=="Car","Xbox View clears comparison without going back")
	var at := menu.compare_zone().get_center()
	click(at.x,at.y-(menu.size.y-720.)*.5)
	expect(menu.reference_cars[0]==menu.showroom.selected and not menu.showroom.drag,"click compares current model")
	menu.show_page("Car",selected)


func colors() -> void:
	menu.show_page("Car",0)
	var model := menu.showroom.selected
	var vehicle := menu.showroom.current
	expect(Profile.paint_count(model)==0 and Profile.paints[0]==0,"only the original finish at the start")
	for amount in [1,2,3,4,0]:
		key(KEY_RIGHT)
		expect(Profile.paints[0]==0 and vehicle.design_id==amount,"preview through all five without equipping")
		expect(menu.paint_hint==("" if not amount else Profile.paint_note(model,amount)),"individual objective")
		expect(not menu.showroom.locked and menu.showroom.selected==model,"preview in colour")
	for amount in [4,3,2,1,0]:
		pad(JOY_BUTTON_DPAD_LEFT)
		expect(vehicle.design_id==amount and Profile.paints[0]==0,"D-pad reverse order")
	stick(.87)
	stick(.92)
	stick(.77)
	expect(vehicle.design_id==1,"stick held to the right changes once")
	stick(0.)
	stick(-.88)
	stick(0.)
	expect(vehicle.design_id==0,"stick to the left")
	for i in range(1,Profile.Designs.COUNT):
		click(132.+i*70.,513.)
		expect(Profile.paints[0]==0 and menu.inspect_paint==i and menu.paint_hint==Profile.paint_note(model,i),"locked design shows exact goal")
		menu.choose(Fleet.NAMES[model])
		expect(menu.page=="Car" and vehicle.design_id==i and not menu.loading,"preview cannot race")
	click(478.,513.)
	expect(vehicle.design_id==0 and menu.paint_hint.is_empty(),"right arrow wraps")
	click(88.,513.)
	expect(vehicle.design_id==4,"left arrow wraps")
	key(KEY_F)
	pad(JOY_BUTTON_X)
	expect(vehicle.design_id==4,"no second preview key")
	key(KEY_H)
	expect(menu.inspect_paint==4 and not menu.paint_hint.is_empty(),"changing assist keeps the design hint")
	Profile.steering[0]=1
	Profile.records.set_value("designs","car0",15)
	for i in Profile.Designs.COUNT:
		click(131.+i*70.,512.)
		expect(Profile.paints[0]==i and menu.paint_hint.is_empty(),"tile selects exact edition")
	for i in Profile.Designs.COUNT:
		pad(JOY_BUTTON_DPAD_RIGHT)
		expect(Profile.paints[0]==i,"full controller palette")
	expect(Profile.paints[1]==0 and menu.showroom.selected==model,"per-seat design control")
	menu.show_page("Car",1)
	expect(menu.showroom.current.design_id==0 and Profile.paint_count(1)==0,"car change starts on original")
	menu.select_paint(2)
	expect(menu.inspect_paint==2,"same slot on another car remains locked")
	menu.show_page("Car",0)
	expect(menu.showroom.current.design_id==4,"return to last owned choice")
	Profile.records.erase_section_key("designs","car0")
	menu.select_paint(0)


func licences() -> void:
	var before := Profile.cars.duplicate()
	for mode in Profile.MODES.size():
		Profile.mode = mode
		Profile.players = 4 if Profile.is_local() else 1
		menu.slot = Profile.players-1
		for model in [4,35,36]:
			menu.show_page("Car",model)
			var b := menu.buttons[menu.cursor] as Button
			var label := "%d model %d "%[mode,model]
			expect(not b.disabled and b.has_focus() and not b.text.contains("×"),label+"focusable grey preview")
			expect(b.get_theme_color("font_color").s<.2 and menu.showroom.locked,label+"muted name and model")
			expect(not menu.car_note.is_empty() and menu.car_note==Profile.license_note(model),label+"reward shown")
			var paint: int = Profile.paints[menu.slot]
			menu.select_paint(1)
			key(KEY_ENTER)
			menu.choose(Fleet.NAMES[model])
			expect(menu.page=="Car" and not menu.loading and Profile.cars==before,label+"no race or saved selection")
			expect(Profile.paints[menu.slot]==paint,label+"invisible swatches disabled")
		# A stale saved selection, including a resumed cup, must not bypass
		# the same restrictions. Player licences never restrict the rivals.
		Profile.cars = [4,35,36,3]
		if Profile.is_cup():
			var cup := Profile.cup()
			cup.begin(Profile.cars,Profile.paints,1)
			cup.opponents.resize(6-Profile.players)
			cup.opponents.fill(36)
		Profile.prepare()
		var roster := Profile.starting_grid()
		var solo := mode in [Profile.TRIAL,Profile.MULTI_TRIAL,Profile.SCHOOL]
		expect(roster.size()==(Profile.players if solo else 6),"grid size")
		for model in roster.slice(0,Profile.players): expect(Profile.licensed(model),"licence required for players")
		for model in roster.slice(Profile.players): expect(model in Profile.RIVAL_POOLS[Profile.difficulty],"AI tier")
		Profile.cars = before.duplicate()
	Profile.mode = Profile.QUICK
	Profile.players = 1
	menu.slot = 0
	var found := Profile.collected(7)
	for i in 99: found[i] = 1
	Profile.register_rings(7,found)
	menu.show_page("Car",4)
	expect(menu.showroom.locked and menu.car_note==Profile.license_note(4),"specific race goal")
	found[99] = 1
	expect(Profile.register_rings(7,found)==1 and not Profile.licensed(4),"last ring cannot bypass a race goal")
	Profile.records.set_value("unlocks","car4",true)
	menu.show_page("Car",4)
	expect(not menu.showroom.locked and menu.car_note.is_empty(),"show colour when the inspected car unlocks")
	menu.choose(Fleet.NAMES[4])
	expect(Profile.cars[0]==4 and menu.page=="Select Cup","new licence usable")
	Profile.cars = before


func resume() -> void:
	menu.show_page("Main Menu")
	menu.choose("Multiplayer")
	Seating.begin(4,[4,6,9])
	key(KEY_ENTER)
	pad(JOY_BUTTON_START,9)
	pad(JOY_BUTTON_START,6)
	pad(JOY_BUTTON_A,4)
	menu.choose("Cups")
	var grid := Profile.cup()
	grid.begin([36,16,8,2],[16,18,0,17],2)
	grid.stage = 9
	grid.points = [24,66,34,41,54,33]
	menu.show_page("Cups")
	expect(menu.items.size()==9 and not menu.buttons[4].disabled,"resume lives on the relevant tile")
	menu.choose(Profile.Cup.NAMES[3])
	expect(menu.page=="Difficulty" and Profile.cup().series==3 and grid.stage==9,"new local cup selected without replacing Classic")
	key(KEY_ESCAPE)
	expect(menu.page=="Cups","back to championship list")
	key(KEY_ESCAPE)
	expect(menu.page=="Race Mode","back preserves the roster")
	menu.choose("Cups")
	pad(JOY_BUTTON_A,4)
	expect(menu.page=="Replace Cup","open active season")
	pad(JOY_BUTTON_A,4)
	expect(menu.page=="Lineup" and menu.showroom.selected==22 and grid.cars==[22,16,0,16],"unlicensed legacy cup cars fall back within their own team")
	Profile.steering.fill(0)
	pad(JOY_BUTTON_Y,6)
	key(KEY_H)
	pad(JOY_BUTTON_Y,9)
	pad(JOY_BUTTON_Y,6)
	pad(JOY_BUTTON_Y,23)
	pad(JOY_BUTTON_A,6)
	expect(Profile.steering==[0,1,1,2] and not menu.loading,"individual assistance before resuming")
	click(466,230)
	expect(Profile.steering==[1,1,1,2],"mouse always available in lineup")
	pad(JOY_BUTTON_B,4)
	menu.back()
	menu.choose(Profile.Cup.NAMES[0])
	expect(menu.page=="Replace Cup","protect running cup")
	menu.choose("Start a New Cup")
	menu.choose("Medium")
	expect(menu.reference_cars==[-1,-1,-1,-1],"fresh party has no references")
	key(KEY_TAB)
	pad(JOY_BUTTON_BACK,9)
	expect(menu.reference_cars[0]==-1,"only the active seat can pin with a pad or keyboard")
	pad(JOY_BUTTON_BACK,4)
	var host := menu.showroom.selected
	pad(JOY_BUTTON_A,4)
	key(KEY_TAB)
	expect(menu.reference_cars[0]==host and menu.reference_cars[1]==menu.showroom.selected,"independent comparison by seat")
	key(KEY_ENTER)
	pad(JOY_BUTTON_A,9)
	pad(JOY_BUTTON_B,4)
	expect(menu.slot==2 and menu.page=="Car","host can go back on another seat")
	for i in 5: key(KEY_ESCAPE)
	expect(menu.page=="Cups" and grid.stage==9 and grid.points[1]==66,"backing out leaves running cup intact")
	menu.choose(Profile.Cup.NAMES[0])
	menu.choose("Resume")
	pad(JOY_BUTTON_A,4)
	expect(menu.loading and Profile.cars==grid.cars and Profile.paints==grid.paints,"start from saved lineup")


func run() -> void:
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	menu = current_scene
	await process_frame
	teams()
	compare()
	colors()
	licences()
	resume()
	await scene_changed
	expect(Profile.players==4 and Profile.track==Profile.Cup.CALENDAR[9] and Profile.difficulty==2,"resume correct race")
	for i in 4:
		var d = current_scene.drivers[i]
		expect(d.input.pad==[4,-1,9,6][i] and d.model==Profile.cup().cars[i] and d.steering_help==Profile.steering[i],"saved car and current input per player")
	# A four-seat launch can leave many voices queued on the audio thread.
	# Wait for their playbacks to retire, rather than quitting one frame
	# after the scene has gone. This also catches a persistent sound leak.
	var playbacks: Array[WeakRef] = []
	for voice in current_scene.sound.get_children():
		if voice is AudioStreamPlayer and voice.playing:
			playbacks.append(weakref(voice.get_stream_playback()))
	var started := Time.get_ticks_msec()
	unload_current_scene()
	await process_frame
	var total := playbacks.size()
	while not playbacks.is_empty() and Time.get_ticks_msec()-started<1200:
		playbacks = playbacks.filter(func(ref: WeakRef) -> bool: return ref.get_ref()!=null)
		if not playbacks.is_empty(): await process_frame
	expect(playbacks.is_empty(),"Garage retained %d playbacks"%playbacks.size())
	print("Retired ",total-playbacks.size(),"/",total," playbacks in ",Time.get_ticks_msec()-started," ms")
	print("Garage ",Fleet.NAMES.size()," models, ",checks," checks, ",failures," failures")
	await Profile.close_game(self,int(failures>0))
