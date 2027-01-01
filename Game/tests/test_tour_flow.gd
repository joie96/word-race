extends SceneTree
## Exercise the same actions a driver uses to unlock a cup, return to its
## qualifying race, switch calendars, and keep the split-screen seating plan.
const Profile=preload("res://core/profile.gd")
const Course=preload("res://race/course.gd")
const Race=preload("res://race/race.gd")
const Menu=preload("res://menu/menu.gd")
const Seating=preload("res://race/seating.gd")
var menu: Menu
var checks:=0
var failures:=0
var photos:=false


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	photos=OS.get_cmdline_user_args().has("--photos")
	Profile.settings.quality=2 if photos else 0
	run.call_deferred()


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if failures<12: push_error(reason)
	failures+=1


func key(code: Key) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down
		e.keycode=code
		root.push_input(e,true)


func press(id: int,button: JoyButton) -> void:
	for down in [true,false]:
		var e:=InputEventJoypadButton.new()
		e.pressed=down
		e.button_index=button
		e.device=id
		root.push_input(e,true)


func mouse(point: Vector2) -> void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	move.relative=Vector2(12.,8.)
	root.push_input(move,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.pressed=down
		e.position=point
		e.button_index=MOUSE_BUTTON_LEFT
		root.push_input(e,true)


func capture(label: String) -> void:
	if not photos: return
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	var pic:=root.get_texture().get_image()
	var path:=ProjectSettings.globalize_path("user://return-%s.jpg"%label)
	expect(pic.save_jpg(path,.98)==OK,"save "+label)


func advance() -> Race:
	for n in 180:
		if current_scene is Race: break
		await process_frame
	var race:=current_scene as Race
	expect(race!=null,"race opened")
	if not race: return null
	race.input_enabled=false
	race.set_physics_process(false)
	race.start_intro()
	race.skip_intro()
	race.order=race.drivers.duplicate()
	for d in race.drivers:
		d.rank=d.slot+1
		d.finish=120.+d.slot
		d.best_lap=39.+d.slot
	race.elapsed=120.
	race._result()
	expect(race.overlay.visible and not race.overlay.reveal,"results first")
	for prize in race.overlay.prizes:
		expect(race.overlay.buttons.size()==1,"explicit next step")
		if Profile.players==1:key(KEY_ENTER)
		else:
			var first:int=race.overlay.next_prize
			press(3,JOY_BUTTON_A)
			expect(first==race.overlay.next_prize,"P1 advances the presentation")
			press(7,JOY_BUTTON_A)
		await process_frame
		expect(race.overlay.reveal and race.overlay.reveal.id==prize.id,"confirmed unlock")
	expect(race.overlay.buttons.size()==3,"race result has return action")
	return race


func return_to_track(race: Race,series: int,pos: int,host := -1) -> void:
	var id:=race.course.track_id
	race.overlay.buttons[1].grab_focus()
	if host<0: key(KEY_ENTER)
	else: press(host,JOY_BUTTON_A)
	for n in 180:
		if current_scene is Menu: break
		await process_frame
	menu=current_scene as Menu
	expect(menu and menu.page=="Track" and menu.series_id==series and menu.cursor==pos,"back to selected route")
	expect(menu and menu.course and menu.course.id==id and not Profile.resume_picker,"same physical course")
	await process_frame


func run() -> void:
	if photos:
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(1280,720)
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	menu=current_scene
	menu.choose("Start")
	menu.choose("Single Player")
	menu.choose("Quick Race")
	menu.choose("Easy")
	menu.choose(menu.items[0])
	await process_frame
	key(KEY_DOWN)
	key(KEY_DOWN)
	expect(menu.page=="Select Cup" and menu.cursor==6,"arrow navigation")
	key(KEY_ENTER)
	expect(menu.page=="Select Cup" and menu.cursor==6 and not menu.loading,"no confirmation through lock")
	mouse(menu.picker.shortcut_zone(menu.canvas.size).get_center())
	expect(menu.page=="Track" and menu.series_id==3 and menu.course.id==19,"mouse opens qualifying race")
	key(KEY_ESCAPE)
	expect(menu.page=="Select Cup" and menu.cursor==6,"escape to previous lock")
	press(7,JOY_BUTTON_Y)
	expect(menu.page=="Track" and menu.course.id==19,"controller qualifier")
	press(7,JOY_BUTTON_B)
	expect(menu.page=="Select Cup" and menu.cursor==6,"controller back")
	key(KEY_V)
	expect(menu.page=="Track" and menu.course.id==19,"keyboard qualifier")
	key(KEY_ENTER)
	var race:=await advance()
	if not race: await Profile.close_game(self,1); return
	expect(race.overlay.prizes==[{kind="cup",id=6}],"result announces new cup")
	await capture("cup")
	await return_to_track(race,3,5)
	if not menu: await Profile.close_game(self,1); return
	key(KEY_ESCAPE)
	# The returned route belongs to the qualifying calendar. The newly won
	# cup must now be selectable, including its previously unplayed finale.
	expect(menu.page=="Select Cup" and menu.cursor==3 and menu.picker.progress.can_enter(6),"new cup available")
	await process_frame
	mouse(menu.buttons[6].get_global_rect().get_center())
	expect(menu.page=="Track" and menu.series_id==6,"mouse selects cup")
	await process_frame
	mouse(menu.buttons[6].get_global_rect().get_center())
	race=await advance()
	if not race: await Profile.close_game(self,1); return
	expect(race.course.track_id==24 and race.overlay.prizes.is_empty(),"last event in unlocked cup")
	await return_to_track(race,6,6)
	if not menu: await Profile.close_game(self,1); return
	for target in ["Select Cup","Car","Difficulty","Single Player","Main Menu"]:
		key(KEY_ESCAPE)
		expect(menu.page==target,"restored history "+target)
	expect(Profile.tour_progress().finished.size()==2 and not Profile.tour_progress().can_enter(2),"one venue short")
	menu.choose("Multiplayer")
	Seating.begin(7,[7,3,2])
	for id in [-1,3,2]: expect(Seating.join(id),"join")
	menu.choose("Continue")
	menu.choose("Time Trial")
	for i in 4: menu.choose(Profile.Fleet.NAMES[Profile.CAPTAINS[i]])
	var cars:=Profile.cars.duplicate()
	expect(Profile.players==4 and menu.page=="Select Cup","shared selection")
	menu.focus_index(1)
	press(3,JOY_BUTTON_A)
	key(KEY_ENTER)
	expect(menu.page=="Select Cup","guest cannot start")
	press(7,JOY_BUTTON_A)
	expect(menu.page=="Track" and menu.series_id==1,"host confirms")
	press(7,JOY_BUTTON_RIGHT_SHOULDER)
	expect(menu.cursor==5,"host skips five")
	press(7,JOY_BUTTON_A)
	race=await advance()
	if not race: await Profile.close_game(self,1); return
	expect(race.drivers.size()==4 and race.overlay.prizes==[{kind="cup",id=2}],"third distinct venue across modes")
	await capture("split")
	await return_to_track(race,1,5,7)
	if not menu: await Profile.close_game(self,1); return
	expect(Seating.ready() and Seating.places==[7,-1,3,2] and Profile.cars==cars,"vehicles and pads unchanged")
	press(3,JOY_BUTTON_DPAD_DOWN)
	expect(menu.cursor==5 and menu.menu_seat()==0,"host retains route controls")
	press(7,JOY_BUTTON_B)
	expect(menu.cursor==1 and menu.page=="Select Cup","back to shared cups")
	key(KEY_ESCAPE)
	expect(menu.page=="Car" and menu.menu_seat()==3 and menu.team_cars[menu.cursor]==cars[3],"garage returns to last owner")
	for target in ["Car","Car","Car","Race Mode","Multiplayer","Main Menu"]:
		key(KEY_ESCAPE)
		expect(menu.page==target,"restored split history "+target)
	expect(not Seating.open and Profile.players==1,"clear seats on main menu")
	menu.choose("Multiplayer")
	Profile.records.set_value("series",Profile.cup(1).score_key(0)+"_rank",4)
	Seating.begin(7,[7,3])
	Seating.join(3)
	menu.choose("Continue")
	menu.choose("Quick Race")
	menu.choose("Medium")
	for i in 2: menu.choose(Profile.Fleet.NAMES[Profile.CAPTAINS[i]])
	menu.focus_index(4)
	press(3,JOY_BUTTON_Y)
	expect(menu.page=="Select Cup" and menu.cursor==4,"guest cannot launch qualifier")
	press(7,JOY_BUTTON_Y)
	expect(menu.page=="Track" and menu.series_id==7 and menu.course.id==63,"host shortcut to Thunder Falls")
	press(7,JOY_BUTTON_B)
	expect(menu.page=="Select Cup" and menu.cursor==4,"return to Magma Rising")
	for down in [true,false]:
		var button:=InputEventMouseButton.new()
		button.pressed=down
		button.button_index=MOUSE_BUTTON_RIGHT
		root.push_input(button,true)
	expect(menu.page=="Car" and menu.menu_seat()==1,"right click back to last player")
	print("TOUR FLOW ",checks," checks, ",failures," failures")
	await Profile.close_game(self,int(failures>0))
