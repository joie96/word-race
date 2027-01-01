extends SceneTree
## Record at 60 fps with Godot Movie Maker. Real menus, unmodified race
## physics and opponents. Each cut starts after driving up to a landmark.
## --audit simulates the whole edit without rendering intervening frames.
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Race = preload("res://race/race.gd")
const Pilot = preload("res://tests/pilot.gd")
const Fleet = preload("res://race/fleet.gd")
const FPS := 60
const BPM := 132 # Art/sound.py, score1
const DT := 1./120.
# Circuit, car from the corresponding chapter, distance, beats and controls.
const CUTS := [
	[0, 35, 460, 11, "single short"],
	[1, 2, 1234, 12, "clean"],
	[2, 3, 179, 14, ""],
	[3, 15, 548, 11, "clean"],
	[4, 17, 225, 12, ""],
	[5, 34, 272, 12, "clean"],
	[6, 21, 573, 12, ""],
	[7, 8, 303, 12, "clean"],
	[8, 23, 260, 18, "single short ramps"],
	[9, 11, 245, 12, "clean"],
	[10, 32, 271, 12, ""],
	[11, 24, 2810, 24, "single long ramps"],
	[12, 9, 2584, 12, "clean"],
	[13, 12, 3756, 16, "ramps"],
	[14, 20, 674, 14, "clean"],
]
var beats := 0
var recorded := 0
var audit := false
var failures := 0
var tick := 0


func _initialize() -> void:
	Profile.loaded = true
	# Capture a completed garage in this in-memory test profile only.
	var rings := PackedByteArray()
	rings.resize(100)
	rings.fill(1)
	for id in Course.NAMES.size(): Profile.register_rings(id,rings)
	for id in Profile.Fleet.NAMES.size():Profile.records.set_value("designs","car%d"%id,15)
	for model in Profile.Unlocks.TASKS: Profile.records.set_value("unlocks","car%d"%model,true)
	Profile.testing = true
	Profile.settings.music = 0
	Profile.settings.sound = 8
	Profile.players = 1
	Profile.difficulty = 1
	audit = OS.get_cmdline_user_args().has("--audit")
	run.call_deferred()


# Round cumulative time, so fractional beat periods introduce no drift.
func take(count: int,label: String) -> int:
	beats+=count
	var end := roundi(float(beats*60*FPS)/BPM)
	var frames := end-recorded
	print("CUT ",recorded," ",end," ",label)
	recorded=end
	return frames


func hold(count: int,label: String) -> void:
	for i in take(count,label):
		if not audit: await process_frame


func garage() -> void:
	var menu := preload("res://menu/menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	menu.set_process_input(false)
	menu.show_page("Start")
	await hold(4,"World Race")
	menu.choose("Start")
	await hold(2,"Main Menu")
	menu.choose("Single Player")
	menu.choose("Quick Race")
	menu.choose(Profile.DIFFICULTIES[1])
	for car in [0,20,22,35]:
		menu.show_page("Car",car)
		menu.showroom.direction = -.224
		await hold(3,Fleet.NAMES[car])
	menu.choose(Fleet.NAMES[35])
	await hold(1,"Select Cup")
	menu.choose(Profile.Cup.NAMES[0])
	if menu.page!="Track":
		failures+=1
		push_error("Could not select first track")
	await hold(2,"Track selection")
	current_scene = null
	menu.free()


func new_race(id: int,car: int,solo := false,local_players := 1,time_duel := false) -> Race:
	Profile.players = local_players
	Profile.mode = (Profile.MULTI_TRIAL if time_duel else Profile.MULTI) if local_players>1 else (Profile.TRIAL if solo else Profile.QUICK)
	Profile.cars[0] = car
	Profile.track = id
	var race := preload("res://race/race.tscn").instantiate() as Race
	root.add_child(race)
	current_scene = race
	race.set_physics_process(false)
	race.set_process_input(false)
	race.set_process_unhandled_input(false)
	race.input_enabled = false
	race.countdown = -.001
	race.sound.muted = true
	for effect in race.sound.effects: effect.stop()
	tick = 0
	return race


func drive(race: Race,flags: PackedStringArray) -> void:
	var car := race.drivers[0]
	if tick%4==0: Pilot.replay(car,race.props,flags)
	for j in 2: race._physics_process(DT)
	tick+=1


func start_grid(race: Race,flags: PackedStringArray) -> void:
	race.start_intro()
	for i in take(6,"Volt Vault"):
		for j in 2: race._physics_process(DT)
		if not audit: await process_frame
	race.sound.muted = audit
	race.skip_intro()
	race.countdown = 1.
	for i in take(10,"Start"):
		drive(race,flags)
		if not audit: await process_frame


func race_cut(data: Array,finish := false) -> void:
	var id: int = data[0]
	var race := new_race(id,data[1])
	var flags := str(data[4]).split(" ",false)
	if "clean" in flags: race.huds[0].hide()
	var car := race.drivers[0]
	if id==0 and not finish: await start_grid(race,flags)
	var start: float = data[2]
	if finish: start=race.course.length_m*Profile.laps-223.
	race.sound.muted = true
	while car.distance<start and not race.finished and tick<20000:
		drive(race,flags)
	if car.distance<start or car.distance>start+2.:
		failures+=1
		push_error("Could not reach %s / %.1fm"%[Course.NAMES[id],start])
	race.sound.muted = audit
	var first := recorded
	var name := str(Course.NAMES[id]," / ",Fleet.NAMES[car.model])
	var length := take(16 if finish else data[3],"Finish line" if finish else name)
	var prev_road := -1
	var before := car.flight
	var rails := car.rail_contacts
	var hits := car.knocked
	for i in length:
		if not race.finished: drive(race,flags)
		if prev_road!=car.road_id:
			print("Link ",car.road_id," at ",first+i," distance ",snappedf(car.distance,.01)," m / ",roundi(car.speed*3.6)," km/h")
			prev_road = car.road_id
		if before<0 and car.flight>=0.: print("Launch ",first+i," long ",car.launch_long)
		if before>=0 and car.flight<0.: print("Landing ",first+i," tricks ",car.tricks," pairs ",car.combos)
		before = car.flight
		if not audit: await process_frame
	print("Drive ",name," end ",roundi(car.distance)," m, clips ",car.rail_contacts-rails," props ",car.knocked-hits," rank ",car.rank," rings ",car.rings," finish ",car.finish)
	if finish and not race.finished:
		failures+=1
		push_error("Finish missing")
	current_scene = null
	race.free()


func run() -> void:
	root.mode = Window.MODE_WINDOWED
	root.gui_disable_input = true
	root.size = Vector2i(3840,2160) if "--4k" in OS.get_cmdline_user_args() else Vector2i(1920,1080)
	root.content_scale_size = Vector2i(1280,720)
	# Movie Maker writes the first image at the first process_frame signal.
	# Wait for that signal so that each shot includes its first simulation tick.
	if not audit: await process_frame
	# Separate the two lossless sequences at a chapter boundary.
	# The second reel starts on the same beat as the continuous audit.
	var first := OS.get_cmdline_user_args().has("--first")
	var second := OS.get_cmdline_user_args().has("--second")
	if second:
		beats=36
		for i in 8: beats+=CUTS[i][3]
		recorded=roundi(float(beats*60*FPS)/BPM)
	else:
		await garage()
	for cut in CUTS:
		if (first and cut[0]>=8) or (second and cut[0]<8): continue
		await race_cut(cut)
		if audit: await process_frame
	if not first: await race_cut(CUTS[0],true)
	print("Recorded ",recorded," frames, ",beats," beats, ",failures," failures.")
	await Profile.close_game(self,int(failures>0))
