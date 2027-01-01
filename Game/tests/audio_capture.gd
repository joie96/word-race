extends SceneTree
## Opt-in offline test. Record only the game's own master bus via the dummy driver.
## --test --mix --track 7 --seats 1 --time 20   or   --test --mix --bench 2 --time 10
## --menu records real menu interactions. Add --with-music to hear the garage track.
## --cup-mix --tour --track 48 captures the actual cup grid. Use --highway
## for the other recording on one of the 15 classic roads.
## --engine-only isolates the powertrain. --bench 1 --body --time 7 auditions
## three central hits followed by left, right and left side contact.
const Menu = preload("res://menu/menu.gd")
const Profile = preload("res://core/profile.gd")
const Race = preload("res://race/race.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Sound = preload("res://core/sound.gd")
const Lab = preload("res://tests/lab.gd")
const Pilot = preload("res://tests/pilot.gd")
const DT := 1./120.
var args := OS.get_cmdline_user_args()
var recorder := AudioEffectRecord.new()
var begun := 0
var fixed := false
var frame := 0
var sources: Array[Driver] = []
var mixed := ""
var events := {}
var simulation: Race
var bench: Sound
var menu: Menu
var isolate := false
var last_depth := false
var heard := -1
var changes := 0
var cues := false
var wraps := 0
var last_position := 0.


func num(key: String,fallback: int) -> int:
	var pos := args.find(key)
	return args[pos+1].to_int() if pos>=0 and pos+1<args.size() else fallback


func _initialize() -> void:
	fixed = OS.has_feature("movie")
	if (DisplayServer.get_name()=="headless")==fixed or AudioServer.get_driver_name()!="Dummy" or not args.has("--mix") or not args.has("--test"):
		printerr("Use headless or isolated Movie Maker capture with --audio-driver Dummy -- --test --mix")
		quit(2)
		return
	if fixed and not args.has("--fixed-mix"):
		printerr("Fixed capture requires --fixed-fps 120 and -- --fixed-mix")
		quit(2)
		return
	Profile.loaded = true
	Profile.testing = true
	Engine.max_fps = 0 if fixed else 120
	Profile.settings.quality = 0
	Profile.track = num("--track",7)
	if Profile.track not in Course.Tour.ACTIVE:
		printerr("Select the physical id of an active course.")
		quit(2)
		return
	Profile.players = clampi(num("--seats",1),1,4)
	Profile.mode = Profile.QUICK if Profile.players==1 else Profile.MULTI
	Profile.difficulty = 2
	Profile.cars[0] = Profile.available_car(num("--car",0),0)
	if args.has("--cup-mix"):
		var classic:=args.has("--highway")
		var pos:int=Course.Tour.CLASSIC.find(Profile.track) if classic else Course.Tour.ACTIVE.find(Profile.track)
		if pos<0 or Profile.players!=1 or not args.has("--tour"):
			printerr("Select a single-driver tour event. Highway 35 only contains classic venues.")
			quit(2)
			return
		Profile.mode=Profile.CUP
		Profile.select_cup(0 if classic else 1+pos/Course.Tour.COUNT)
		var grid:=Profile.cup()
		grid.begin(Profile.cars,Profile.paints,Profile.difficulty)
		grid.stage=pos if classic else pos%Course.Tour.COUNT
		if grid.track_id()!=Profile.track:
			quit(2)
			return
	if args.has("--loud"):
		for key in ["sound","signals","menu_sound","music","vehicle_sound","ambience"]: Profile.settings[key] = 10
	if args.has("--no-music"): Profile.settings.music = 0
	if args.has("--no-car"): Profile.settings.vehicle_sound = 0
	if args.has("--ambience-only"):
		Profile.settings.vehicle_sound = 0
		Profile.settings.music = 0
		Profile.settings.signals = 0
	run.call_deferred()


func event(key: String) -> void:
	events[key] = int(events.get(key,0))+1


func build_bench(car: int) -> void:
	mixed = "bench%d"%car
	Profile.settings.music = 0
	Profile.settings.ambience = 0
	var d := Driver.new(Lab.straight(),0,car,true,true)
	d.rig = Vehicle.new()
	root.add_child(d.rig)
	d.rig.build(car,-1,false)
	bench = Sound.new()
	root.add_child(bench)
	sources.append(d)
	d.cue.connect(bench.play.bind(0))
	d.cue.connect(event)
	isolate = args.has("--engine-only")
	if isolate: mixed += "_motor"
	cues = args.has("--cues") or args.has("--body")
	if cues:
		mixed = ("body%d" if args.has("--body") else "cues%d")%car
		var other := Driver.new(d.course,1,3,false,true)
		other.rig = Vehicle.new()
		root.add_child(other.rig)
		other.rig.build(3,-1,false)
		other.rig.visible = false
		sources.append(other)
	bench.start(0,sources)
	if isolate:
		for voice in [bench.road,bench.tread,bench.voltage,bench.slides[0],bench.scrubs[0],bench.gears[0],bench.rails[0],bench.spools[0]]:
			voice.stop()
		bench.effects.clear()


func build_menu() -> void:
	mixed = "menu"
	if args.has("--with-music"): mixed += "_music"
	else: Profile.settings.music = 0
	Profile.resume_menu = false
	menu = preload("res://menu/menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu


func on_menu() -> void:
	# SFX demo, using normal menu input and the actual garage preview.
	var key := JOY_BUTTON_INVALID
	match frame:
		20,164,361,416,461,606: key = JOY_BUTTON_A
		70,108,205,564: key = JOY_BUTTON_DPAD_DOWN
		294,325,647: key = JOY_BUTTON_DPAD_UP
		256,1110: key = JOY_BUTTON_B
		513: key = JOY_BUTTON_DPAD_RIGHT
		680: key = JOY_BUTTON_RIGHT_SHOULDER
		728,1048:
			for value in [.92,0.]:
				var rev := InputEventJoypadMotion.new()
				rev.axis = JOY_AXIS_TRIGGER_RIGHT
				rev.axis_value = value
				root.push_input(rev,true)
			event("rev" if menu.sound.preview_model>=0 else "missing")
			return
		_: return
	for down in [true,false]:
		var button := InputEventJoypadButton.new()
		button.button_index = key
		button.pressed = down
		root.push_input(button,true)
	event(menu.sound.nav_key)
	print(frame," ",menu.page," ",menu.cursor," ",menu.sound.nav_key)


func on_cues() -> void:
	# Leave just the idle running. Feed the actual driver callbacks three
	# closing speeds, then a single pickup and a tightly spaced line.
	var d := sources[0]
	if args.has("--body"):
		var step := floori(float(frame)/120.)
		if frame%120==42 and step<6:
			var hit := Vector2(0.,-1.) if step<3 else Vector2(-1. if step%2 else 1.,.24)
			d.hit(0.,1.,1,hit,[3.7,10.,18.][step%3])
		d.collision = maxf(0.,d.collision-DT)
		bench.drive(sources,DT)
		return
	match frame:
		48: d.hit(0.,1.,1,Vector2(.7,.5),3.7)
		156: d.hit(0.,1.,1,Vector2(.2,1.),10.)
		264: d.hit(0.,1.,1,Vector2(.2,1.),18.)
		396: d.hit(0.,1.,-1,Vector2.ZERO,14.)
		540: d.collect(0)
		660,679,698,717,736: d.collect(1+(frame-660)/19)
		876,996,1116: bench.play("count")
		1236: bench.play("go")
	d.collision = maxf(0.,d.collision-DT)
	bench.drive(sources,DT)


func on_bench() -> void:
	var d := sources[0]
	var t := frame*DT
	d.input.gas = float((t>.52 and t<1.) or (t>=1.55 and t<5.7) or (t>6.36 and t<8.5))
	d.input.brake = float(t>=8.5)
	d.input.steer = .88 if t>6.36 and t<7.25 else 0.
	d.input.drift = t>6.42 and t<6.73
	d.input.boost = t>4.35 and t<5.35
	if t<1.6:
		d.grid_step(DT,2.4-t)
	else:
		if frame==192: d.release_grid()
		d.step(DT,t-1.6)
		d.draw_vehicle(DT)
	bench.drive(sources,DT)
	if d.drift: events["drift_ticks"] = int(events.get("drift_ticks",0))+1
	if d.slide>0.: events["peak_slide"] = maxf(float(events.get("peak_slide",0.)),d.slide)


func build_race() -> void:
	mixed = "race%d_%d"%[Profile.track,Profile.players]
	if args.has("--cup-mix"): mixed = ("highway" if args.has("--highway") else "world")+str(Profile.track)
	if args.has("--loud"): mixed += "_loud"
	if args.has("--intro"): mixed += "_intro"
	if args.has("--no-car") or args.has("--ambience-only"): mixed += "_area"
	if args.has("--no-music"): mixed += "_dry"
	simulation = preload("res://race/race.tscn").instantiate()
	root.add_child(simulation)
	current_scene = simulation
	simulation.input_enabled = false
	simulation.set_physics_process(false)
	sources = simulation.drivers
	for i in Profile.players:
		sources[i].cue.connect(event)


func on_road() -> void:
	if frame%8==0:
		for i in Profile.players:
			var d := sources[i]
			if simulation.countdown>0.:
				d.input.gas = float(simulation.countdown<.378+i*.105 or (simulation.countdown<2.1 and simulation.countdown>1.61))
			else:
				Pilot.command(d,simulation.props,6,true)
	simulation._physics_process(DT)
	if simulation.sound.music.current!=heard:
		if heard>0: changes += 1
		heard = simulation.sound.music.current
		print("Score ",heard," at ",frame*DT," s")
	if heard>0:
		var score := simulation.sound.music.decks[simulation.sound.music.index]
		var position := score.get_playback_position()
		if position+score.stream.get_length()*.5<last_position:
			wraps += 1
			print("Loop ",wraps," at ",frame*DT," s, title ",heard)
		last_position = position
	if simulation.sound.space.submerged!=last_depth:
		last_depth = not last_depth
		print("Water transition at ",frame*DT," s, submerged = ",last_depth)


func run() -> void:
	var car := num("--bench",-1)
	var duration := clampi(num("--time",12),2,160)
	var directory := ProjectSettings.globalize_path("res://../Build/Review320/Mixes" if "--tour" in args else "res://../Build/AudioQA28")
	DirAccess.make_dir_recursive_absolute(directory)
	var slot := AudioServer.get_bus_effect_count(0)
	recorder.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0,recorder)
	if args.has("--menu"): build_menu()
	elif car>=0: build_bench(mini(car,Vehicle.NAMES.size()-1))
	else: build_race()
	recorder.set_recording_active(true)
	begun = Time.get_ticks_usec()
	while frame < duration*120:
		# The real-time dummy driver groups updates into large buffers.
		# At --fixed-fps 120 feed one physics sample per movie frame.
		var until := frame+1 if fixed else ceili((Time.get_ticks_usec()-begun)*.00012)
		while frame<until and frame<duration*120:
			if menu: on_menu()
			elif cues: on_cues()
			elif car>=0: on_bench()
			else: on_road()
			frame += 1
		await process_frame
	recorder.set_recording_active(false)
	var result := recorder.get_recording()
	AudioServer.remove_bus_effect(0,slot)
	var problem := result.get_length()<.89*duration or result.get_length()>1.11*duration
	if fixed: mixed += "_fixed"
	var path := directory.path_join(mixed+".wav")
	if result.save_to_wav(path)!=OK: problem = true
	if simulation and Profile.settings.music:
		var score := simulation.sound.music
		var path_key: String=Course.ALL_KEYS[Profile.track]
		var music_path: String=score.decks[0].stream.resource_path
		print("RECORD ",music_path," driver ",simulation.course.track_id," selected ",Profile.track)
		if simulation.course.track_id!=Profile.track or not music_path.ends_with("/"+score.recording+".ogg") or not score.recording.ends_with(path_key):
			push_error("Recorded the wrong course or music")
			problem = true
		if changes>0 or heard<=0 or score.decks.size()!=1 or score.next>=0:
			push_error("Lost or changed race music")
			problem = true
		elif result.get_length()>score.decks[0].stream.get_length()+1. and wraps==0:
			push_error("Music did not loop")
			problem = true
	print(mixed," ",("Menu" if menu else Vehicle.NAMES[sources[0].model])," ",result.get_length(),"s, ",result.mix_rate," Hz ",events)
	if args.has("--body") and duration>=7 and events.get("bump",0)!=6: problem = true
	if menu:
		if duration>=10:
			for key in Sound.INTERFACE:
				if not events.has(key): problem = true
			if events.get("rev",0)!=2: problem = true
		menu.free()
	elif simulation:
		simulation.free()
	else:
		bench.free()
		for d in sources: d.rig.free()
	sources.clear()
	# Let the dummy driver retire its last playback buffers before teardown.
	await create_timer(.30).timeout
	Profile.close_game(self,int(problem))
