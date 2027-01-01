extends "res://tests/showcase.gd"
## Record a reproducible driving comparison in Movie Maker. The annotation
## reads the controller *before* corrections, and the actual contact events.
## The two coasting runs use the same car, grid, controls and simulation time.
const Driver = preload("res://race/driver.gd")
const Seating = preload("res://race/seating.gd")
const Devices = preload("res://race/devices.gd")
const UI = preload("res://ui/style.gd")
const Glyphs = preload("res://ui/glyphs.gd")
# Caption, track, model, steering assistance, solo, start m, frames, inputs.
const RUNS := [
	["Steering assist off", 1, 0, 0, true, 0, 492, "gas"],
	["Strong steering assist", 1, 0, 3, true, 0, 492, "gas"],
	["Snapfire", 1, 1, 0, true, 0, 304, "stop"],
	["Ton Breaker", 1, 3, 0, true, 0, 252, "stop"],
	["Drift", 1, 0, 0, true, 108, 431, "drift"],
	["Side by side", 4, 17, 0, false, -36, 360, "rub"],
	["Angled landing", 0, 1, 0, false, 430, 429, "bank"],
	["Over-rotation", 0, 1, 0, false, 430, 429, "crash"],
	["Flip and roll", 0, 1, 0, true, 430, 429, "pair"],
	["Diagonal spin", 4, 2, 0, true, 928, 382, "pair diagonal ramps"],
	["Wall and fork", 7, 8, 0, true, 3590, 498, "wall"],
	["Jumping in traffic", 0, 2, 1, false, 401, 456, "crowd"],
	["NitroX burst", 0, 1, 1, true, 431, 308, "dose"],
	["Sustained NitroX", 0, 1, 1, true, 431, 308, "dose high"],
	["Crest", 12, 1, 1, true, 42, 219, "crest"],
	["Four players", 3, 5, 1, false, 62, 321, "multi"]
]
var first_rail := -1.
var impact := -INF
var drift_start := -1.
var event_at := -5.
var event_name := ""
var slip_peak := 0.
var tracing := false
var selector := -1
var hop_peak := 0.
var hop_time := 0.
var duration := 0.
var braking_at := -1.
var stop_length := -1.


func cut(frames: int,label: String) -> void:
	print("CUT ",recorded," ",recorded+frames," ",label)
	recorded+=frames


func check(ok: bool,label: String) -> void:
	if not ok:
		failures+=1
		push_error("Replay: "+label)


func demo_button(menu: Node,key: int,device := 0) -> void:
	var event := InputEventJoypadButton.new()
	event.device=device
	event.button_index=key
	event.pressed=true
	menu._input(event)
	event.pressed=false
	menu._input(event)


func selection() -> void:
	var menu := preload("res://menu/menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	menu.set_process_input(false)
	menu.show_page("Start")
	menu.choose("Start")
	menu.choose("Single Player")
	menu.choose("Quick Race")
	menu.choose(Profile.DIFFICULTIES[1])
	menu.focus_index(0)
	menu.showroom.direction = -.18
	cut(432,"Garage")
	var gallery := {28:JOY_BUTTON_BACK,52:JOY_BUTTON_RIGHT_SHOULDER,108:JOY_BUTTON_RIGHT_SHOULDER,
		139:JOY_BUTTON_DPAD_RIGHT,192:JOY_BUTTON_DPAD_RIGHT,229:JOY_BUTTON_LEFT_SHOULDER,
		264:JOY_BUTTON_DPAD_DOWN,317:JOY_BUTTON_BACK}
	for i in 432:
		if gallery.has(i):
			demo_button(menu,gallery[i],12)
			menu.showroom.direction = -.18
		if i==200: check(menu.reference_cars[0]==0 and menu.showroom.selected!=0,"compare with starter across teams")
		if i==330:
			check(menu.reference_cars[0]==-1,"exit comparison")
			var button := InputEventJoypadButton.new()
			button.device = 12
			button.button_index = JOY_BUTTON_Y
			button.pressed = true
			Devices.observe(button)
			check(menu.steering_event(button),"Y in garage")
		elif i in [295,370]:
			var key := InputEventKey.new()
			key.pressed = true
			key.keycode = KEY_H
			Devices.observe(key)
			check(menu.steering_event(key),"H in garage")
		if not audit: await process_frame
	check(Profile.steering[0]==0,"garage wrap")
	check(menu.group_index==1 and Profile.paints[0]==0 and menu.showroom.current.design_id==0,"LB, RB, group navigation and paint")
	Profile.paints[0]=0
	await handoff(menu)
	current_scene = null
	menu.free()


# Use the menu's event filter for both people. The input events alone
# do not enumerate a physical pad, so supply the roster explicitly.
func handoff(menu: Node) -> void:
	menu.history.clear()
	menu.show_page("Main Menu",menu.MODES.find("Multiplayer"))
	menu.choose("Multiplayer")
	Seating.begin(Seating.KEYBOARD,[0])
	menu.show_page("Multiplayer",0)
	var saved := Profile.steering.duplicate()
	var paint := Profile.paints.duplicate()
	var cars := Profile.cars.duplicate()
	var level: int = Profile.steering[1]
	cut(167,"Press Start to join")
	var keyboard := {112:KEY_ENTER,130:KEY_DOWN,147:KEY_DOWN,167:KEY_ENTER,
		336:KEY_ESCAPE,356:KEY_UP,395:KEY_ENTER,426:KEY_PAGEDOWN,455:KEY_DOWN,480:KEY_RIGHT,
		511:KEY_H,555:KEY_ENTER,588:KEY_H,719:KEY_H,808:KEY_ENTER}
	var pad := {58:JOY_BUTTON_START,604:JOY_BUTTON_LEFT_SHOULDER,640:JOY_BUTTON_DPAD_DOWN,671:JOY_BUTTON_DPAD_LEFT,
		697:JOY_BUTTON_Y,757:JOY_BUTTON_A}
	for i in 844:
		if i==167: cut(169,Profile.Cup.NAMES[0])
		if i==336:
			check(menu.page=="Cups" and Profile.mode==Profile.MULTI_CUP,"local cup menu")
			cut(508,"Shared garage")
		if keyboard.has(i):
			var k:=InputEventKey.new()
			k.pressed=true
			k.keycode=keyboard[i]
			menu._input(k)
			k.pressed=false
			menu._input(k)
		if pad.has(i): demo_button(menu,pad[i])
		if i==589: check(menu.menu_seat()==1 and Profile.steering[1]==level,"P1 yields to P2")
		if i==720: check(Profile.steering[1]==(level+1)%4,"guest pad chooses assistance")
		if not audit: await process_frame
	check(menu.page=="Track" and menu.menu_seat()==0,"host chooses track")
	check(Profile.mode==Profile.MULTI_TRIAL and Profile.players==2,"local time trial")
	menu.hide()
	var race := new_race(0,Profile.cars[0],false,2,true)
	check(race.rivals!=null and race.drivers.size()==2,"only two starters")
	race.drivers[0].input.hint(Devices.KEYBOARD)
	race.drivers[1].input.hint(Devices.PAD)
	var flags := PackedStringArray(["duel"])
	while race.drivers[0].distance<414. and tick<1000: run_input(race,flags)
	check(tick<1000,"duel approaches first jump")
	cut(480,"Two-player Time Trial")
	race.sound.muted=audit
	for i in 480:
		run_input(race,flags)
		if not audit: await process_frame
	for d in race.drivers:
		check(not d.car_contacts and d.combos and not d.missed_jumps,"time trial P%d"%(d.slot+1))
	current_scene=null
	race.free()
	Seating.clear()
	Profile.cars=cars
	Profile.paints=paint
	Profile.players=1
	Profile.steering=saved
	Devices.source=Devices.KEYBOARD


func bar(canvas: Control,x: float,y: float,amount: float,w: float,ink: Color) -> void:
	canvas.draw_rect(Rect2(x,y,w,6.),Color("305172"))
	if amount>.001: canvas.draw_rect(Rect2(x,y,amount*w,6.),ink)


func label(canvas: Control,car: Driver,title: String,flags: PackedStringArray) -> void:
	var live_event := car.race_time-event_at<1.6
	var air := "bank" in flags or "crash" in flags or "pair" in flags
	var box := 270.
	var x := 22.
	var accent := UI.GOLD if live_event else UI.AQUA
	var desc := "THROTTLE ONLY   /   %d M"%roundi(car.distance)
	if "crowd" in flags: desc = "VOLT VAULT"
	if air:
		desc = Course.NAMES[Profile.track].to_upper()
		if car.flight>=0.: desc = "BANK ANGLE    %d°"%roundi(rad_to_deg(acos(clampf(Basis(car.air.rotation).y.y,-1.,1.))))
	if "drift" in flags: desc = "DRIFT   /   %.2f S"%car.drift_seconds
	if "wall" in flags: desc = "ABYSS RUN   /   %.2f S"%car.wall_time
	if "stop" in flags:
		desc = "WEIGHT   %d / 7"%Fleet.WEIGHT[car.model]
		if braking_at>=0.: desc = "STOPPING DISTANCE    %.1f M"%(car.distance-braking_at)
	if "rub" in flags: desc = "IN TRAFFIC   /   %d KM/H"%roundi(car.speed*3.6)
	if "dose" in flags: desc = "BOOST   /   %.2f S"%duration
	if "crest" in flags: desc = "GROUND CLEARANCE   /   %d CM"%roundi(car.crest.height*100.)
	if live_event: desc = event_name
	UI.slab(canvas,-24,104,box+15,108,Color("031026eb"),.162)
	UI.slab(canvas,-10,104,box+17,3,accent,.162)
	UI.type(canvas,Vector2(x,134),title.to_upper(),21,UI.WHITE,true)
	UI.type(canvas,Vector2(x,158),desc,16,accent,true)
	var controls := car.input
	var left := maxf(-controls.steer,0.)
	var right := maxf(controls.steer,0.)
	var amount := absf(controls.roll) if air else controls.gas
	var brake := absf(controls.flip) if air else controls.brake
	if "dose" in flags: brake = float(car.boosting)
	UI.type(canvas,Vector2(x,184),"STEER",12,UI.MUTED)
	UI.type(canvas,Vector2(x+94.,184),"ROLL" if air else "THROTTLE",12,UI.MUTED)
	UI.type(canvas,Vector2(x+166.,184),"NITROX" if "dose" in flags else ("FLIP" if air else "BRAKE"),12,UI.MUTED)
	bar(canvas,x,192.,0.,77.,UI.WHITE)
	if left>0.: canvas.draw_rect(Rect2(x+38.-38.*left,192.,38.*left,6.),UI.AQUA)
	if right>0.: canvas.draw_rect(Rect2(x+39.,192.,38.*right,6.),UI.AQUA)
	canvas.draw_rect(Rect2(x+37.,190.,3.,10.),UI.WHITE)
	bar(canvas,x+94.,192.,amount,56.,UI.GOLD)
	bar(canvas,x+166.,192.,brake,55.,UI.ORANGE)
	if air: input_label(canvas,car,"pair" in flags)


# Feed the recorded stunts back through Godot's actual input system.
# The annotation then shows the commands read by the race, including
# controller deadzones, trigger thresholds and button edges.
func flight_input(d: Driver,use_pad: bool,release := false) -> void:
	var p:=d.input
	var roll:=0. if release else p.roll
	var flip:=0. if release else p.flip
	var keys:=[KEY_A,KEY_D,KEY_W,KEY_S,KEY_SHIFT]
	var held:=[roll<-.5,roll>.5,flip>.5,flip<-.5,p.boost]
	if use_pad:
		# Recover the physical stick deflection before dead zone and
		# response curve. A diagonal must fit within a circular gate.
		var wanted := Vector2(roll,-flip).limit_length()
		var travel := (sqrt(.68*.68+1.28*wanted.length())-.68)/.64
		var raw := wanted.normalized()*(.122+.878*travel)
		for i in 2:
			var stick:=InputEventJoypadMotion.new()
			stick.axis=JOY_AXIS_LEFT_X if not i else JOY_AXIS_LEFT_Y
			stick.axis_value=raw[i]
			stick.device=12
			Input.parse_input_event(stick)
		var button:=InputEventJoypadButton.new()
		button.device=12
		button.button_index=JOY_BUTTON_A
		button.pressed=p.boost and not release
		Input.parse_input_event(button)
	else:
		for j in keys.size():
			var event:=InputEventKey.new()
			event.keycode=keys[j]
			event.pressed=held[j] and not release
			Input.parse_input_event(event)
	Input.flush_buffered_events()
	if release: return
	p.poll(0,1,12 if use_pad else -1,true)
	check(Vector2(p.roll,p.flip).distance_to(Vector2(roll,flip))<.00002 and p.steer==0. and p.using_pad==use_pad,"Flight input routing")


func input_label(canvas: Control,car: Driver,use_pad: bool) -> void:
	UI.slab(canvas,-24,213,268,36,Color("031026eb"),.162)
	var p:=car.input
	var active:=car.flight>=0.
	var code:=Glyphs.LEFT
	var keys:=["W","A","S","D"]
	if active and minf(absf(p.roll),absf(p.flip))>.1:
		code=Glyphs.TILT_UP_LEFT if p.roll<0. else Glyphs.TILT_UP_RIGHT
		if p.flip<0.: code=Glyphs.TILT_DOWN_LEFT if p.roll<0. else Glyphs.TILT_DOWN_RIGHT
		keys=["W" if p.flip>0. else "S","A" if p.roll<0. else "D"]
	elif active and absf(p.roll)>.1:
		code=Glyphs.TILT_LEFT if p.roll<0. else Glyphs.TILT_RIGHT
		keys=["A" if p.roll<0. else "D"]
	elif active and absf(p.flip)>.1:
		code=Glyphs.TILT_UP if p.flip>0. else Glyphs.TILT_DOWN
		keys=["W" if p.flip>0. else "S"]
	Glyphs.strip(canvas,Vector2(226,231),[code] if use_pad else keys,25. if use_pad else 21.,1.,109.)
	UI.type(canvas,Vector2(22,236),"LEFT STICK" if use_pad else "DRIVING KEYS",13,UI.AQUA)


func signal_event(d: Driver,text: String) -> void:
	event_name=text
	event_at=d.race_time
	print("EVENT ",tick," at ",snappedf(d.distance,.1)," m, ",snappedf(d.race_time,.01)," s, ",text)

# During pre-roll feed the same trigger press a player uses on the grid.
func accelerator(d: Driver,held: bool) -> void:
	var trigger := InputEventJoypadMotion.new()
	trigger.device = 12
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = float(held)
	Input.parse_input_event(trigger)
	Input.flush_buffered_events()
	if Devices.observe(trigger): d.input.hint(Devices.source)
	d.input.poll(0,1,12)
	if held: check(d.input.using_pad and d.input.gas>.9,"Trigger pre-roll")
	else: Devices.forget(12)


func run_input(race: Race,flags: PackedStringArray) -> void:
	var d := race.drivers[0]
	if "stop" in flags:
		d.input.gas=float(braking_at<0.)
		d.input.boost=braking_at<0.
		d.input.brake=1.-d.input.gas
	elif "gas" in flags:
		d.input.gas = 1.
	elif tick%4==0:
		for player in Profile.players:
			Pilot.replay(race.drivers[player],race.props,flags)
		# Release the roll key between pilot samples for the banked landing.
		if d.flight>=0. and "bank" in flags:
			var elapsed := d.flight*d.air_time
			d.input.roll = float(elapsed>.06 and elapsed<.805)
		if d.flight>=0. and ("bank" in flags or "crash" in flags or "pair" in flags):
			flight_input(d,"pair" in flags)
		# The player keeps the car level to leave the view of the
		# adjacent drivers clear. The opponents use normal race AI.
		if ("crowd" in flags or "dose" in flags) and d.flight>=0.:
			d.input.roll = 0.
			d.input.flip = 0.
			d.input.gas = 1.
			d.input.brake = 0.
			d.input.drift = false
			d.input.camera_tap = false
			d.input.recover_tap = false
			d.input.boost = false
		if "wall" in flags and d.road().wall:
			var road:=d.road()
			var station:=road.local_m(fposmod(d.distance,d.course.length_m))
			var target:=road.wall*(22.5 if station<road.length-114. else .4)
			d.input.steer=d.aim_at(road,station,target,.053)
			d.input.boost=false
			d.input.gas=1.
			d.input.brake=float(d.speed>67.)
		if "drift" in flags:
			# Tap the brake for 1/15 s as the driver turns into the bend.
			if drift_start<0. and d.distance>154. and absf(d.steer)>.24:
				drift_start = d.race_time
				d.input.brake = 1.
				signal_event(d,"TAP BRAKE")
			if drift_start>=0. and d.race_time-drift_start<1.04 and d.race_time>drift_start+.47:
				d.input.drift = true
	elif tick%4==2 and "bank" in flags and d.flight>=0. and d.input.roll>0. and d.flight*d.air_time>.772:
		flight_input(d,false,true)
		d.input.roll=0.
	var old_rail := d.rail_contacts
	var old_hop := d.crest.active
	var old_pair := d.car_contacts
	var old_air := d.flight
	for j in 2:
		if "stop" in flags:
			if braking_at<0. and d.speed>=200./3.6:
				braking_at=d.distance
				d.input.boost=false
				d.input.brake=1.
				d.input.gas=0.
				signal_event(d,"BRAKING   /   %d KM/H"%roundi(d.speed*3.6))
			if braking_at>=0. and stop_length<0. and d.speed<.25:
				stop_length=d.distance-braking_at
				signal_event(d,"STOPPING DISTANCE    %.1f M"%stop_length)
		if "dose" in flags: d.input.boost = d.flight>=0. and d.jump.elapsed<(.8 if "high" in flags else .18)
		race._physics_process(DT)
		if "dose" in flags and d.boost_used>0.: duration+=d.boost_used
		if "crest" in flags:
			if d.crest.active:
				hop_peak = maxf(hop_peak,d.crest.height)
				hop_time += DT
			elif old_hop: signal_event(d,"%d CM   /   %.2f S"%[roundi(hop_peak*100.),hop_time])
			old_hop = d.crest.active
		if d.rail_contacts>old_rail and first_rail<0.:
			first_rail = d.distance
			signal_event(d,"GUARDRAIL   /   %d M"%roundi(first_rail))
		if d.car_contacts>old_pair:
			impact = d.distance
			old_pair = d.car_contacts
			signal_event(d,"CONTACT   /   %d KM/H"%roundi(d.speed*3.6))
		if old_air>=0. and d.flight<0.:
			if "dose" in flags: signal_event(d,("UPPER" if d.jump.cleared else "LOWER")+"   /   %d M"%roundi(d.jump.travelled))
			else: signal_event(d,"LANDING   /   %d°"%roundi(rad_to_deg(d.air.impact_angle)))
			if "bank" in flags or "crash" in flags or "pair" in flags: flight_input(d,"pair" in flags,true)
			old_air = -1.
	slip_peak = maxf(slip_peak,absf(d.drift_angle))
	if tracing and tick%20==0:
		print("%d   %.2f m  L %.2f  S %.2f  A %.2f  D %.1f  R %d  Car %d"%[tick,d.distance,d.lane,d.steer,d.aim_at(d.road(),d.road().local_m(fposmod(d.distance,d.course.length_m)),0.),rad_to_deg(d.drift_angle),d.rail_contacts,d.car_contacts])
	tick+=1


func sample(spec: Array) -> void:
	Profile.steering[0]=spec[3]
	var flags := str(spec[7]).split(" ",false)
	if "multi" in flags:
		for i in 3: Profile.cars[i+1] = [8,17,2][i]
	if "multi" in flags:
		Seating.begin(Seating.KEYBOARD,[0,1,2])
		check(Seating.join(0) and Seating.join(1) and Seating.join(2),"one keyboard and three pads")
	var race := new_race(spec[1],spec[2],spec[4],4 if "multi" in flags else 1)
	var driver := race.drivers[0]
	if "pair" in flags: accelerator(driver,true)
	if "multi" in flags:
		for i in 4: race.drivers[i].input.hint(Devices.PAD if i>0 else Devices.KEYBOARD)
	if "crowd" in flags: race.cameras[0].mode = 1
	var canvas := Control.new()
	root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not "multi" in flags: canvas.draw.connect(label.bind(canvas,driver,spec[0],flags))
	hop_peak = 0.
	hop_time = 0.
	duration = 0.
	braking_at = -1.
	stop_length = -1.
	first_rail = -1.
	impact = -INF
	drift_start = -1.
	event_at = -5.
	slip_peak = 0.
	cut(spec[6],spec[0])
	while driver.distance<spec[5] and tick<6400:
		run_input(race,flags)
	check(tick<6400,"Reached section")
	var first := tick
	var before := driver.combos
	var turns := Vector2i.ZERO
	var rails := driver.rail_contacts
	var simultaneous := 0
	var styles := {}
	race.sound.muted = audit
	for i in spec[6]:
		run_input(race,flags)
		if driver.flight>=0. and turns==Vector2i.ZERO:
			turns=driver.sequence.pattern
			print("In flight ",turns," on ",driver.road_id)
		if "crowd" in flags and driver.flight>=0.:
			var airborne := 0
			for rival in race.drivers:
				if not rival.human and rival.flight>=0.:
					airborne+=1
					styles[rival.air.bot_first] = true
			simultaneous=maxi(simultaneous,airborne)
		if not audit:
			canvas.queue_redraw()
			await process_frame
	print("RESULT ",spec[0]," steps ",first,"-",tick," distance ",roundi(driver.distance),
		" m, rails ",driver.rail_contacts,", contact ",driver.car_contacts,", drift ",snappedf(driver.drift_seconds,.01),
		" s, yaw ",snappedf(rad_to_deg(slip_peak),.1),", angle ",snappedf(rad_to_deg(driver.air.impact_angle),.1),
		", tricks ",driver.tricks,", combos ",driver.combos,", failed ",driver.failed_landings)
	if "stop" in flags:
		print("Brake ",braking_at," m, distance ",stop_length," m")
		check(first_rail<0. and stop_length>22. and driver.speed<.25,"Full stop from 200 km/h")
	if "gas" in flags:
		check(driver.input.steer==0. and driver.input.brake==0. and driver.input.gas==1.,"Throttle only")
		if spec[3]==0: check(first_rail>200. and first_rail<204.,"Unguided coasting")
		else: check(first_rail<0. and driver.distance>270.,"Strong coasting")
	if "drift" in flags: check(driver.drift_seconds>.4 and first_rail<0.,"Drift")
	if "rub" in flags: check(impact>spec[5] and first_rail<0.,"Door contact")
	if "bank" in flags: check(driver.tricks>0 and driver.air.impact_angle>.2 and driver.failed_landings==0,"Banked landing")
	if "crash" in flags: check(driver.failed_landings>0 and driver.tricks==0,"Inverted landing")
	if "pair" in flags:
		check(driver.combos>before and driver.tricks>=(1 if "diagonal" in flags else 2),"Combo")
		check((absi(turns.x)>=3)==("diagonal" in flags),"Turn type")
	if "wall" in flags:
		print("Wall duration ",driver.wall_time," s, road ",driver.road_id)
		check(driver.wall_time>.42 and driver.distance>4050. and driver.rail_contacts==rails,"Cleared the bank and the following fork")
	if "crowd" in flags:
		print("Airborne opponents ",simultaneous,", distinct approaches ",styles.keys())
		check(simultaneous>=3 and styles.size()>=3 and driver.failed_landings==0,"Staggered jumps")
	if "pair" in flags: accelerator(driver,false)
	if "dose" in flags:
		print("Jet ",snappedf(duration,.001)," s, ",driver.jump.travelled," m, split ",driver.jump.split,", cleared ",driver.jump.cleared)
		check(driver.air_count==1 and driver.flight<0. and driver.failed_landings==0,"Grounded")
		check(driver.jump.split and driver.jump.cleared==("high" in flags),"Dynamic deck")
		check(absf(duration-(.8 if "high" in flags else .18))<.02,"Actual thrust")
	if "crest" in flags:
		check(hop_time>.2 and hop_peak>.17 and driver.crest.falls==0 and driver.air_count==0,"Crest")
	if "multi" in flags:
		check(race.huds.size()==4 and race.cameras.size()==4,"Four HUDs")
		for i in 4:
			var seat := race.drivers[i]
			check(seat.human and seat.distance>220. and seat.crest.falls==0,"Local driver %d"%i)
		var e := InputEventJoypadButton.new()
		e.device=1
		e.pressed=true
		e.button_index=JOY_BUTTON_START
		race._input(e)
		cut(194,"P3 paused")
		check(race.overlay.visible and race.pause_owner==2,"guest owns pause")
		if not audit:
			for i in 132: await process_frame
		e.button_index=JOY_BUTTON_B
		race._input(e)
		check(not race.overlay.visible,"guest returns")
		for i in 62:
			run_input(race,flags)
			if not audit: await process_frame
		Seating.clear()
	current_scene=null
	canvas.free()
	race.free()


func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.gui_disable_input = true
	root.size = Vector2i(1920,1080)
	root.content_scale_size = Vector2i(1280,720)
	# Movie Maker writes the first image at the first process_frame signal.
	# Wait for that signal so that each shot includes its first simulation tick.
	if not audit: await process_frame
	var args := OS.get_cmdline_user_args()
	tracing = args.has("--trace")
	for arg in args:
		if arg.is_valid_int(): selector = arg.to_int()
	var first := args.has("--demo-a")
	var second := args.has("--demo-b")
	# Split the 1080p capture at a chapter boundary.
	# The second starts with the airborne comparisons.
	if selector<0 and not second: await selection()
	elif second: recorded = 4087
	for i in RUNS.size():
		if first and i>=6: break
		if second and i<6: continue
		if selector>=0 and i!=selector: continue
		await sample(RUNS[i])
		if audit: await process_frame
	print("Recorded ",recorded," frames, ",failures," failures.")
	await Profile.close_game(self,int(failures>0))
