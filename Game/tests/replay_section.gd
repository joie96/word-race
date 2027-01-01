extends SceneTree
## Deterministic gameplay slice for continuous motion review with Movie Maker.
## -- course-index car-index start-metres frames. Steering uses stock controls.
const Profile = preload("res://core/profile.gd")
const Race = preload("res://race/race.gd")
const Pilot = preload("res://tests/pilot.gd")


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.settings.music = 4 if OS.get_cmdline_user_args().has("--score") else 0
	Profile.settings.sound = 8
	run.call_deferred()


func run() -> void:
	root.mode = Window.MODE_WINDOWED
	var args := OS.get_cmdline_user_args()
	var flags := PackedStringArray()
	for arg in args: flags.append("single" if arg=="--classic" else arg.trim_prefix("--"))
	var params := []
	for x in args:
		if x.is_valid_int(): params.append(int(x))
	if params.size()!=4:
		push_error("Expected course, driver, location, duration.")
		quit(1)
		return
	Profile.track = params[0]
	Profile.cars[0] = params[1]
	Profile.players = 1
	Profile.mode = Profile.TRIAL if args.has("--solo") else Profile.QUICK
	Profile.difficulty = 1
	var race := preload("res://race/race.tscn").instantiate() as Race
	root.add_child(race)
	current_scene = race
	race.set_physics_process(false)
	race.input_enabled = false
	race.set_process_input(false)
	race.set_process_unhandled_input(false)
	for effect in race.sound.effects: effect.stop()
	race.countdown = -.001
	race.sound.muted = true
	var player := race.drivers[0]
	if args.has("--clean"): race.huds[0].hide()
	if args.has("--hood"): race.cameras[0].mode = 2
	if args.has("--far"): race.cameras[0].mode = 1
	var shown := 0
	var last := -1.
	var rubbed := false
	var scrape := args.has("--rub")
	for index in range(26000):
		if shown>=params[3]: break
		if player.distance>=params[2]:
			race.sound.muted = false
			if not shown: print("Starting playback at ",race.elapsed," seconds ",player.distance," metres.")
			shown+=1
		for j in 2:
			if index%4==0 and j==0:
				Pilot.replay(player,race.props,flags)
				if scrape and not rubbed and player.distance>=205. and player.distance<321.:
					player.input.steer = 1.
					player.input.drift = true
			race._physics_process(1./120)
			if scrape and not rubbed and player.rail_contacts>0:
				print("Touched the rail ",shown," lane ",player.lane," spark ",player.rig.sparks.position," impact ",player.impact_strength)
				rubbed = true
		if last<0 and player.flight>=0: print("Launch ",shown," speed ",player.speed," long ",player.launch_long," NX ",player.nitro)
		elif last>=0 and player.flight<0: print("Landed ",shown," moves ",player.tricks," combos ",player.combos)
		last = player.flight
		if shown>0: await process_frame
		if shown==15:
			print("Viewport ",root.get_visible_rect()," HUD ",race.huds[0].get_global_rect()," layout ",root.size)
	print("Gameplay clip ",shown," frames. End distance ",player.distance,". Rings ",player.rings,". Rank ",player.rank)
	Profile.close_game(self,int(shown!=params[3]))
