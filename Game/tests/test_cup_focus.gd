extends SceneTree
## Exercise the same event path as a real controller, keyboard and pointer.
## No device state is injected outside this viewport.
const Menu=preload("res://menu/menu.gd")
const Profile=preload("res://core/profile.gd")
const Tour=preload("res://core/world_tour.gd")
const Devices=preload("res://race/devices.gd")
const Seating=preload("res://race/seating.gd")
var menu:Menu
var checks:=0
var failures:=0
var timing:=PackedInt64Array()


# Windows may still route pointer or controller events to an isolated
# test window. Keep only the test's own events, without moving the system
# cursor, disabling any devices or intercepting input in another window.
class TestEvents extends Node:
	var injecting:=false
	var external:=0
	var sent:=0
	var received:=0

	func send(event:InputEvent) -> void:
		injecting=true
		sent+=1
		get_viewport().push_input(event,true)
		injecting=false

	func _input(_event:InputEvent) -> void:
		if injecting:
			received+=1
			return
		external+=1
		get_viewport().set_input_as_handled()

var events:TestEvents


func _initialize() -> void:
	if not "--test" in OS.get_cmdline_user_args():
		quit(1)
		return
	Profile.loaded=true
	Profile.testing=true
	Profile.records=ConfigFile.new()
	run.call_deferred()


func expect(condition:bool,reason:String) -> void:
	checks+=1
	if condition:return
	if failures<12:push_error(reason+" / "+menu.page+" "+str(menu.cursor))
	failures+=1


func pad(key:JoyButton,device:=0) -> void:
	for down in [true,false]:
		var e:=InputEventJoypadButton.new()
		e.pressed=down
		e.device=device
		e.button_index=key
		events.send(e)


func tilt(axis:JoyAxis,amount:float) -> void:
	for pos in [amount,0.]:
		var e:=InputEventJoypadMotion.new()
		e.axis=axis
		e.axis_value=pos
		e.device=0
		events.send(e)


func keyboard(key:Key) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down
		e.keycode=key
		e.physical_keycode=key
		events.send(e)


func click(button:MouseButton,point:Vector2) -> void:
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.pressed=down
		e.button_index=button
		e.position=point
		e.global_position=point
		events.send(e)


func focus(expected:int) -> void:
	expect(menu.cursor==expected and menu.buttons[expected].has_focus(),"focus "+str(expected))
	expect(menu.course.id==Tour.FINALS[expected],"finale preview "+str(expected))
	expect(menu.background.texture==menu.picker.covers[expected].picture,"one shared image")
	expect(not menu.route_guide.active and menu.route_guide.wanted.is_empty(),"no route loads")


func run() -> void:
	var stress:="--stress" in OS.get_cmdline_user_args()
	if stress:
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(3840,2160)
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	menu=current_scene
	events=TestEvents.new()
	menu.add_child(events)
	await process_frame
	menu.show_page("Single Player")
	menu.choose("Quick Race")
	menu.choose("Medium")
	menu.choose(menu.items[0])
	for j in 3:await process_frame
	expect(menu.page=="Select Cup","cup selection")
	focus(0)
	pad(JOY_BUTTON_DPAD_RIGHT)
	focus(1)
	pad(JOY_BUTTON_DPAD_UP)
	focus(7)
	tilt(JOY_AXIS_LEFT_X,-1.)
	focus(6)
	tilt(JOY_AXIS_LEFT_Y,1.)
	focus(0)
	expect(Devices.source==Devices.PAD and not Devices.pointer_visible,"pad glyphs")
	keyboard(KEY_LEFT)
	focus(2)
	keyboard(KEY_DOWN)
	focus(5)
	expect(Devices.source==Devices.KEYBOARD and not Devices.pointer_visible,"keyboard glyphs")
	click(MOUSE_BUTTON_WHEEL_DOWN,Vector2(80,220))
	focus(6)
	click(MOUSE_BUTTON_WHEEL_UP,Vector2(80,220))
	focus(5)
	keyboard(KEY_UP)
	focus(2)
	var area:=menu.picker.shortcut_zone(menu.canvas.size)
	click(MOUSE_BUTTON_LEFT,area.get_center())
	expect(menu.page=="Track" and menu.series_id==1 and menu.course.id==menu.picker.progress.best_qualifier(2),"mouse shortcut to qualifier")
	expect(Devices.source==Devices.MOUSE and Devices.pointer_visible,"mouse pointer")
	keyboard(KEY_ESCAPE)
	await process_frame
	focus(2)
	pad(JOY_BUTTON_Y)
	expect(menu.page=="Track" and menu.series_id==1,"Y opens qualifier")
	pad(JOY_BUTTON_B)
	for j in 2:await process_frame
	focus(2)
	for slot in 9:
		var b:Button=menu.buttons[slot]
		var point:=b.get_global_rect().get_center()
		var motion:=InputEventMouseMotion.new()
		motion.position=point
		motion.global_position=point
		motion.relative=Vector2(12.,3.)
		events.send(motion)
		focus(slot)
		click(MOUSE_BUTTON_LEFT,point)
		if slot in [0,1,3]:
			expect(menu.page=="Track" and menu.series_id==slot,"mouse opens cup "+str(slot))
			if menu.page!="Track":break
			pad(JOY_BUTTON_B)
		else:
			expect(menu.page=="Select Cup","locked cup "+str(slot))
		for j in 2:await process_frame
		focus(slot)
	if stress:
		for j in 12:await process_frame
		expect(root.size==Vector2i(3840,2160),"4K window")
		var before:=Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
		var portraits:=menu.picker.covers.duplicate()
		for index in 360:
			var start:=Time.get_ticks_usec()
			click(MOUSE_BUTTON_WHEEL_DOWN,Vector2(90,222))
			timing.append(Time.get_ticks_usec()-start)
			focus(index%9)
			await process_frame
		expect(menu.picker.covers==portraits,"the same portrait objects stay loaded")
		timing.sort()
		print("360 selections, CPU dispatch in microseconds (median, p95, max) ",
			[timing[180],timing[341],timing[-1]],", texture bytes ",int(before),
			" to ",int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)))
	menu.show_page("Main Menu")
	Seating.begin(0,[0,1])
	expect(Seating.join(1),"second player")
	Profile.players=2
	menu.show_page("Race Mode")
	menu.choose("Cups")
	await process_frame
	menu.focus_index(0)
	pad(JOY_BUTTON_DPAD_RIGHT,1)
	focus(0)
	pad(JOY_BUTTON_DPAD_RIGHT)
	focus(1)
	pad(JOY_BUTTON_A)
	expect(menu.cup_setup() and Profile.cup().series==1,"host confirms")
	keyboard(KEY_ESCAPE)
	expect(menu.page=="Cups","escape is universal back")
	Seating.clear()
	print("Test inputs ",events.received," of ",events.sent,", filtered ",events.external)
	expect(events.received==events.sent and events.received>0,"all synthetic events routed")
	unload_current_scene()
	await process_frame
	print("Cup input ",checks," checks, ",failures," failures")
	await Profile.close_game(self,int(failures>0))
