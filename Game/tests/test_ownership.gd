extends SceneTree
## Send real input events through the scene tree. IDs deliberately arrive
## out of order. A correct session must survive all intermediate menus,
## not only compute the right list of pads once.
const Profile = preload("res://core/profile.gd")
const Controls = preload("res://race/controls.gd")
const Seating = preload("res://race/seating.gd")
const Devices = preload("res://race/devices.gd")
const Race = preload("res://race/race.gd")
var checks := 0
var failed := 0
var cases := 0
var pauses := 0
var tag := ""


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if failed<15: push_error(tag+" "+reason)
	failed+=1


func key(code: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new()
		e.pressed = down
		e.keycode = code
		root.push_input(e,true)


func press(id: int,button: JoyButton) -> void:
	for down in [true,false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.device = id
		e.pressed = down
		root.push_input(e,true)


func move_stick(id: int) -> void:
	for value in [1.,0.]:
		var e := InputEventJoypadMotion.new()
		e.axis = JOY_AXIS_LEFT_Y
		e.device = id
		e.axis_value = value
		root.push_input(e,true)


func mouse(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.relative = Vector2(18.,-7.)
	root.push_input(move,true)
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = point
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e,true)


func send(plan: Array,i: int,action: int) -> void:
	if plan[i]>=0:
		press(plan[i],[JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,
			JOY_BUTTON_Y,JOY_BUTTON_A,JOY_BUTTON_X][action])
	else: key([KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_H,KEY_ENTER,KEY_F][action])


func page_state(menu: Node) -> Array:
	return [menu.page,menu.slot,menu.cursor,menu.group_index,Profile.cars.duplicate(),
		Profile.steering.duplicate(),Profile.paints.duplicate(),menu.loading,Devices.source]


func block_others(menu: Node,plan: Array,active: int) -> void:
	var initial := page_state(menu)
	for j in plan.size():
		if j==active: continue
		for action in [0,1,2,3,4,6,5]:
			send(plan,j,action)
			expect(page_state(menu)==initial,"P%d changed P%d action %d"%[j+1,active+1,action])
		if plan[j]>=0: move_stick(plan[j])
		expect(page_state(menu)==initial,"foreign stick")
	if plan[active]>=0:
		for code in [KEY_DOWN,KEY_RIGHT,KEY_ENTER,KEY_H,KEY_F,KEY_SPACE,KEY_UP,KEY_LEFT,KEY_W,KEY_Q]:
			key(code)
			expect(page_state(menu)==initial,"keyboard cannot edit a pad slot")
	for action in [JOY_BUTTON_A,JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_B,JOY_BUTTON_START]:
		press(25,action)
	expect(page_state(menu)==initial,"unused pad is outside this race")


func garage(menu: Node,host: int,connected: Array,plan: Array) -> void:
	cases+=1
	tag = "Garage "+str(plan)
	menu.history.clear()
	menu.slot = 0
	Profile.players = 1
	Profile.steering.fill(1)
	Profile.paints.fill(0)
	Profile.cars.fill(0)
	menu.show_page("Main Menu",menu.MODES.find("Multiplayer"))
	if host>=0: press(host,JOY_BUTTON_A)
	else: key(KEY_ENTER)
	expect(menu.page=="Multiplayer" and Seating.host==host,"device that opened multiplayer is P1")
	# The synthetic joypad events do not enumerate live physical devices.
	Seating.begin(host,connected)
	menu.refresh_lobby()
	expect(Seating.places==[host] and menu.buttons[0].disabled,"no automatic joins")
	for j in range(1,plan.size()):
		if plan[j]>=0: press(plan[j],JOY_BUTTON_START)
		else: key(KEY_ENTER)
		expect(Seating.places==plan.slice(0,j+1),"the guest chooses the next seat")
		send(plan,j,5)
		expect(menu.page=="Multiplayer","guest cannot confirm")
	expect(Seating.places==plan and not menu.buttons[0].disabled,"ready to choose a mode")
	send(plan,0,5)
	expect(menu.page=="Race Mode","host chooses mode")
	block_others(menu,plan,0)
	send(plan,0,5)
	expect(Seating.places==plan and menu.page=="Difficulty","roster and difficulty")
	if menu.page!="Difficulty": return
	block_others(menu,plan,0)
	send(plan,0,5)
	for i in plan.size():
		tag = "Garage "+str(plan)+" P"+str(i+1)
		expect(menu.page=="Car" and menu.slot==i and menu.menu_seat()==i,"only correct seat advances")
		if menu.page!="Car": return
		expect(Controls.device(i,plan.size())==plan[i],"device locks across all menus")
		expect((Devices.source==Devices.PAD)==(plan[i]>=0),"prompts change on seat switch")
		block_others(menu,plan,i)
		if i==1:
			if host>=0: press(host,JOY_BUTTON_B)
			else: key(KEY_ESCAPE)
			expect(menu.page=="Car" and menu.slot==0,"host back")
			send(plan,0,5)
			key(KEY_ESCAPE)
			expect(menu.slot==0,"Escape always available")
			send(plan,0,5)
		# Pointer can always select the current driver's assist and paint.
		var y: float = (menu.size.y-720.)*.5
		mouse(Vector2(232.,y+625.))
		expect(Profile.steering[i]==0 and Devices.source==Devices.MOUSE,"shared pointer on assistance")
		expect(Seating.prompt(i,["H"],[JOY_BUTTON_Y])==([JOY_BUTTON_Y] if plan[i]>=0 else ["H"]),"shared mouse respects assigned controls when no mouse hint")
		expect(Seating.prompt(i,["Esc"],[JOY_BUTTON_B],["right"])==["right"],"show valid mouse gesture")
		mouse(Vector2(300.,y+625.))
		mouse(Vector2(276.,y+512.))
		expect(Profile.steering[i]==1 and Profile.paints[i]==2,"pointer restores or changes settings")
		mouse(Vector2(130.,y+512.))
		var prev := menu.cursor as int
		if plan[i]>=0: move_stick(plan[i])
		else: send(plan,i,1)
		expect(menu.cursor!=prev,"navigate independently")
		mouse(Vector2(130.,y+512.))
		send(plan,i,3)
		expect(menu.showroom.current.design_id==1,"right changes paint")
		send(plan,i,4)
		send(plan,i,6)
		expect(menu.showroom.current.design_id==1,"X or F is no longer a shortcut")
		send(plan,i,3)
		expect(Profile.steering[i]==2 and menu.showroom.current.design_id==2,"edit own settings")
		var car: int = menu.team_cars[menu.cursor]
		send(plan,i,5)
		expect(Profile.cars[i]==car,"confirm own selection")
	expect(menu.page=="Select Cup" and menu.menu_seat()==0,"season back to P1")
	block_others(menu,plan,0)
	menu.focus_index(1)
	send(plan,0,5)
	expect(menu.page=="Track" and menu.menu_seat()==0,"course back to P1")
	if menu.page=="Track":
		block_others(menu,plan,0)
		var old: int = menu.cursor
		send(plan,0,1)
		expect(menu.cursor!=old,"course choice")
		if host>=0: press(host,JOY_BUTTON_B)
		else: key(KEY_ESCAPE)
		expect(menu.page=="Select Cup" and menu.cursor==1,"back to selected cup")
		key(KEY_ESCAPE)
		expect(menu.page=="Car" and menu.slot==plan.size()-1,"return to final garage")
		send(plan,plan.size()-1,5)
	expect(not menu.loading and not menu.history.is_empty(),"no stray confirmations")


func pause_button(plan: Array,i: int) -> void:
	if plan[i]>=0: press(plan[i],JOY_BUTTON_START)
	else: key(KEY_ESCAPE)


func pause_checks(plan: Array) -> void:
	Profile.track = 0
	change_scene_to_file("res://race/race.tscn")
	await scene_changed
	var game := current_scene as Race
	game.set_physics_process(false)
	game.start_intro()
	for i in range(1,plan.size()): send(plan,i,5)
	expect(game.intro!=null,"intro belongs to P1")
	send(plan,0,5)
	expect(game.intro==null,"host skips intro")
	for i in plan.size():
		tag = "Pause "+str(plan)+" P"+str(i+1)
		expect(game.drivers[i].input.pad==plan[i],"same device on grid")
		for resume in 5:
			pause_button(plan,i)
			pauses+=1
			expect(game.overlay.visible and game.pause_owner==i,"pause by owner")
			if not game.overlay.visible: return
			expect(game.overlay.buttons.size()==(3 if i==0 else 1),"restart and menu belong to host")
			var actions := game.overlay.actions()
			var back := [JOY_BUTTON_B,&"/",JOY_BUTTON_START] if plan[i]>=0 else ["Esc"]
			expect(actions.size()==2 and actions[1][0]==back,"pause back glyphs for this seat")
			var frozen := game.countdown
			game._physics_process(1./120.)
			expect(game.countdown==frozen,"paused")
			for j in plan.size():
				if i==j: continue
				send(plan,j,1)
				send(plan,j,5)
				if j>0 and plan[j]>=0: pause_button(plan,j)
				expect(game.overlay.visible and not game.changing_scene and game.overlay.buttons[0].has_focus(),"other driver P%d blocked"%(j+1))
			if resume==0: pause_button(plan,i)
			elif resume==1: send(plan,i,5)
			elif resume==2:
				if plan[i]>=0: press(plan[i],JOY_BUTTON_B)
				else: key(KEY_ESCAPE)
			elif resume==3:
				# Let the container lay out the newly created buttons.
				await process_frame
				await process_frame
				mouse(game.overlay.buttons[0].get_global_rect().get_center())
			else:
				if plan[0]>=0: press(plan[0],JOY_BUTTON_B)
				else: key(KEY_ESCAPE)
			expect(not game.overlay.visible and not game.changing_scene,"resume %d"%resume)
	# If the player who paused loses the controller, P1 can recover
	# without renumbering the people who are still on the track.
	if plan==[11,7,3,5]:
		pause_button(plan,2)
		game.controller_changed(3,false)
		expect(Seating.places==[11,7,Seating.MISSING,5] and game.pause_owner==0,"disconnect fallback")
		expect(game.overlay.actions().size()==1,"no unavailable continue hint while the controller is missing")
		game.controller_changed(7,false)
		game.controller_changed(7,true)
		expect(Seating.places==[11,7,Seating.MISSING,5],"rejoin keeps original seat")
		game.controller_changed(15,true)
		expect(Seating.places==[11,7,15,5],"replacement pad restores open seat")
		expect(game.pause_owner==2 and game.overlay.buttons.size()==1,"restore P3's original pause")
		press(7,JOY_BUTTON_A)
		expect(game.overlay.visible,"rejoined guest cannot take another pause")
		press(15,JOY_BUTTON_START)
		expect(not game.overlay.visible,"P3 can resume after reconnect")
		press(15,JOY_BUTTON_START)
		game.controller_changed(5,false)
		expect(game.pause_owner==0 and game.overlay.visible,"P1 handles a lost P4")
		game.controller_changed(5,true)
		expect(game.pause_owner==2 and game.overlay.owner_slot==2,"return to a still connected P3")
		press(15,JOY_BUTTON_A)
		expect(not game.overlay.visible,"resume after unrelated disconnect")
		press(15,JOY_BUTTON_START)
		expect(game.overlay.visible and game.pause_owner==2,"reconnected P3")
		press(15,JOY_BUTTON_B)
		expect(not game.overlay.visible,"reconnected driver resumes")
		game.controller_changed(11,false)
		expect(game.overlay.visible and Seating.gamepad(0)<0,"host disconnected")
		key(KEY_ESCAPE)
		expect(game.overlay.visible and not game.changing_scene,"waiting for assigned pad")
		game.controller_changed(11,true)
		key(KEY_ESCAPE)
		expect(not game.overlay.visible,"keyboard recovery")


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.settings.quality = 0
	for id in Profile.Fleet.NAMES.size():
		Profile.records.set_value("designs","car%d"%id,15)
	Profile.records.set_value("unlocks","car4",true) # Cutback is the next selectable Tidebreak car.
	run.call_deferred()


func run() -> void:
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	var menu := current_scene
	menu.show_page("Main Menu",menu.MODES.find("Multiplayer"))
	menu.choose("Multiplayer")
	Seating.begin(-1,[])
	menu.refresh_lobby()
	key(KEY_ENTER)
	expect(menu.page=="Multiplayer" and Seating.places==[-1] and menu.buttons[0].disabled,"single keyboard cannot start a multiplayer race")
	for id in [5,2,7]: menu.pad_changed(id,true)
	expect(Seating.places==[-1],"plugging in a pad does not silently choose a player")
	press(7,JOY_BUTTON_START)
	press(7,JOY_BUTTON_START)
	press(2,JOY_BUTTON_START)
	expect(Seating.places==[-1,7,2] and Seating.ready(),"one seat per device, in join order")
	press(7,JOY_BUTTON_B)
	expect(Seating.places==[-1,2],"guest can leave")
	menu.pad_changed(2,false)
	expect(not Seating.ready() and menu.buttons[0].disabled,"lost pad reserves its seat")
	menu.pad_changed(2,true)
	expect(Seating.ready() and not menu.buttons[0].disabled,"rejoin")
	var y: float = (menu.size.y-720.)*.5
	mouse(Vector2(449.,y+287.))
	expect(Seating.places==[-1] and menu.buttons[0].disabled,"pointer removes a guest")
	Seating.begin(4,[4,6])
	menu.show_page("Multiplayer")
	mouse(Vector2(358.,y+494.))
	expect(Seating.places==[4,-1],"pointer adds the keyboard")
	key(KEY_BACKSPACE)
	expect(Seating.places==[4],"keyboard leaves with Backspace")
	key(KEY_ENTER)
	key(KEY_ENTER)
	expect(Seating.places==[4,-1] and menu.page=="Multiplayer","keyboard guest cannot confirm again")
	key(KEY_ESCAPE)
	expect(menu.page=="Main Menu" and not Seating.open,"shared Escape from lobby")
	for entry in [[-1,[1,5,8],[-1,1,5,8]],[-1,[5],[-1,5]],[9,[9],[9,-1]],[2,[2,6],[2,6]],
			[9,[7,9],[9,7,-1]],[3,[3,7,11],[3,7,11,-1]],[-1,[7,8],[-1,7]],
			[-1,[3,7],[-1,3,7]],[7,[5,7,11],[7,5,11]],[11,[7,3,11,5],[11,7,3,5]]]:
		change_scene_to_file("res://menu/menu.tscn")
		await scene_changed
		await process_frame
		garage(current_scene,entry[0],entry[1],entry[2])
		if failed: break
		await pause_checks(entry[2])
		if failed: break
	Seating.clear()
	unload_current_scene()
	await process_frame
	print("Local ownership ",cases," seating plans, ",pauses," pauses, ",checks," checks, ",failed," failures")
	quit(int(failed>0))
