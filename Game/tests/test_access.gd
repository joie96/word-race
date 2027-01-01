extends SceneTree
## Real option controls, licence menu, multiplayer garage and track selection.
const Menu=preload("res://menu/menu.gd")
const Profile=preload("res://core/profile.gd")
const Tour=Profile.Course.Tour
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
	if ok:return
	if failures<12:push_error(reason)
	failures+=1


func capture(tag: String) -> void:
	if not photos:return
	for i in 16:await process_frame
	await RenderingServer.frame_post_draw
	var pic:=root.get_texture().get_image()
	var path:=ProjectSettings.globalize_path("res://../Build/Review320/ui-test-"+tag+".jpg")
	expect(pic.save_jpg(path,.98)==OK,"save "+tag)


func option() -> int:
	Seating.clear()
	menu.show_page("Main Menu")
	menu.go("Options")
	var n:=menu.items.find("Test Mode")
	menu.focus_index(n)
	expect(n>=0 and menu.cursor==n,"Test row")
	await process_frame
	var last:=menu.buttons[-1] as Button
	expect(last.get_global_rect().end.y<menu.size.y-74.,"no overlap with navigation")
	return n


func press(button: JoyButton) -> void:
	for down in [true,false]:
		var pad:=InputEventJoypadButton.new()
		pad.device=0
		pad.button_index=button
		pad.pressed=down
		menu._input(pad)


func garage(on: bool) -> void:
	menu.show_page("Main Menu")
	Profile.mode=Profile.QUICK
	for i in Profile.Fleet.NAMES.size():
		menu.show_page("Car",i)
		var allowed:=on or i in Profile.CAPTAINS or i==2
		expect(menu.car_access[i]==allowed and menu.showroom.locked!=allowed,"garage "+str(i))
	menu.show_page("Main Menu")
	Seating.begin(Seating.KEYBOARD,[0,1,2])
	for i in 3:expect(Seating.join(i),"join "+str(i))
	Profile.players=4
	Profile.mode=Profile.MULTI
	for i in 4:
		menu.slot=i
		menu.show_page("Car",36)
		expect(menu.showroom.locked!=on,"last car by seat %d"%i)
	menu.slot=0
	Seating.clear()
	menu.show_page("Main Menu")
	for id in Profile.Unlocks.TASKS:
		var task: Dictionary=Profile.Unlocks.TASKS[id]
		if on:expect(Profile.can_attempt(id) and (not task.has("driver") or Profile.licensed(task.driver)),"licence vehicle")


func schedules(on: bool) -> void:
	for kind in [Profile.QUICK,Profile.TRIAL,Profile.MULTI,Profile.MULTI_TRIAL,Profile.CUP,Profile.MULTI_CUP]:
		menu.show_page("Main Menu")
		Profile.mode=kind
		Profile.players=4 if Profile.is_local() else 1
		var grid:="Cups" if Profile.is_cup() else "Select Cup"
		menu.show_page(grid,8)
		var p:=menu.picker.progress
		expect(p.open_cups==(9 if on else 3),grid+" count")
		expect(p.can_enter(8)==on and Profile.cup(8).medal(Profile.records)==0,grid+" lock and medal")
		if kind==Profile.CUP:await capture("cups" if on else "normal")
		menu.choose(menu.items[8],8)
		if not on:
			expect(menu.page==grid,"blocked cup stays closed")
		elif Profile.is_cup():
			expect(menu.page=="Difficulty" and Profile.cup().series==8,"championship selection")
		else:
			expect(menu.page=="Track" and menu.items.size()==7,"track picker")
			for series in 9:
				for i in Profile.TourProgress.length(series):
					expect(Profile.select_route(series,i),"free route")
					expect(Profile.track==Profile.TourProgress.course(series,i),"track selection")
	menu.show_page("Main Menu")


func run() -> void:
	root.gui_disable_input=true
	if photos:
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(1280,720)
	Profile.records.set_value("unlocks","car2",true)
	Profile.cars[0]=2
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	menu=current_scene
	menu.set_process_input(false)
	await process_frame
	var n:=await option()
	await capture("off")
	press(JOY_BUTTON_A)
	expect(Profile.test_mode and menu.row(n).contains("On"),"controller on")
	await capture("on")
	press(JOY_BUTTON_B)
	expect(menu.page=="Main Menu","controller back")
	await capture("main")
	garage(true)
	await schedules(true)
	Profile.cars[0]=36
	n=await option()
	var event:=InputEventMouseButton.new()
	event.position=menu.buttons[n].get_global_rect().get_center()
	event.pressed=true
	event.button_index=MOUSE_BUTTON_LEFT
	expect(menu.preference_click(event),"row click")
	expect(not Profile.test_mode and Profile.cars[0]==2 and menu.showroom.selected==2,"mouse back to real profile")
	garage(false)
	await schedules(false)
	n=await option()
	var right:=InputEventKey.new()
	right.keycode=KEY_RIGHT
	right.pressed=true
	menu._input(right)
	expect(Profile.test_mode and Profile.cars[0]==36,"keyboard on, separate garage")
	right.echo=true
	menu._input(right)
	expect(Profile.test_mode,"key repeat ignored")
	press(JOY_BUTTON_DPAD_LEFT)
	expect(not Profile.test_mode and Profile.cars[0]==2,"controller left")
	if photos:
		root.size=Vector2i(1024,768)
		await capture("narrow")
	unload_current_scene()
	await process_frame
	print("TEST menu ",checks," checks, ",failures," failures")
	quit(int(failures>0))
