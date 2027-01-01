extends RefCounted
const Lang = preload("res://i18n/language.gd")
const Quality = preload("res://core/quality.gd")
const Controls = preload("res://race/controls.gd")
const Course = preload("res://race/course.gd")
const Fleet = preload("res://race/fleet.gd")
## Session and small versioned local profile. No game data is loaded from Original.
const Cup = preload("res://core/cup.gd")
const Unlocks = preload("res://core/unlocks.gd")
const TourProgress = preload("res://core/tour_progress.gd")
const MODES := ["Quick Race","Time Trial","Cups","Quick Race","Driving School","Time Trial","Cups"]
const DIFFICULTIES := ["Easy", "Medium", "Hard"]
const CAPTAINS := Unlocks.STARTERS
const LESSONS := ["Gold Rings","NitroX Jump","Stunt","Stunt Combo","Handbrake"]
const LESSON_GOALS := [
	"Collect 10 gold rings. Line up early for the next row.",
	"Use NitroX on a ramp to land a long jump.",
	"Use the driving keys or left stick to spin. Release just before a full turn.",
	"Spin diagonally forward and left, then land on your wheels.",
	"Steer at speed and tap the handbrake. Drift for 0.45 s without hitting anything."
]
const QUICK := 0
const TRIAL := 1
const CUP := 2
const MULTI := 3
const SCHOOL := 4
const MULTI_TRIAL := 5
const MULTI_CUP := 6
# Keep device preferences common and use distinct progress per game build.
# The path is derived from project.godot so a patch needs no manual reset.
static var storage:=profile_folder(OS.get_user_data_dir())
static var VERSION:=str(ProjectSettings.get_setting("application/config/version")).validate_filename()
static var FILE:="world-race-%s.cfg"%VERSION
const OPTIONS:="world-race-options.cfg"
static var test_mode:=false
static var unreadable:=false
static var memory: Dictionary={}

static var mode := QUICK
static var track := 0
# A classic can also be selected under its theme. The menu remembers the
# row. Races, unlocks, results and ghosts always use the physical track.
static var track_row := -1
static var players := 1
static var cars := [0,1,16,22]
static var paints := [0,0,0,0]
static var difficulty := 0
static var laps := 3
const Designs = Unlocks.Designs
const STEERING_LEVELS := ["Off","Light","Medium","Strong"]
static var steering: Array[int] = [1,1,1,1]
# Per-seat master volumes and common effect trims, all in ten steps.
static var feedback := {"p1":8,"p2":8,"p3":8,"p4":8,"engine":9,"tyres":9,"road":7,"jet":9,"impact":10}
static var settings := {"quality":2, "music":4, "sound":8, "vehicle_sound":8, "ambience":8, "signals":8, "menu_sound":8, "track_song":0, "window":0, "shake":1, "laps":3, "unit":0, "blur":1, "vertical":0}
static var records := ConfigFile.new()
static var loaded := false
static var cups: Array[Cup] = [Cup.new(1),Cup.new(2),Cup.new(3),Cup.new(4)]
static var selected_series := [0,0,0,0]
static var medals := empty_medals()
static var lesson := 0
static var certificates := 0
static var save_error := false
static var resume_menu := false
static var resume_picker := false
static var testing := false
static var closing := false


# Normalized display areas shared by the options diagram and the race.
# Player order follows the garage, including the third player's wide view.
static func screen_rect(count: int, slot: int) -> Rect2:
	if count==1: return Rect2(0.,0.,1.,1.)
	if count==2:
		if settings.vertical: return Rect2(slot*.5,0.,.5,1.)
		return Rect2(0.,slot*.5,1.,.5)
	if count==3 and slot==2: return Rect2(0.,.5,1.,.5)
	return Rect2((slot%2)*.5,(slot/2)*.5,.5,.5)


static func profile_folder(directory: String) -> String:
	var path := directory.replace("\\","/").trim_suffix("/")
	if path.ends_with("/Godot/app_userdata/World Race/Graphics26"):
		return path.get_base_dir()+"/"
	return "user://"


static func close_game(tree: SceneTree,code := 0) -> void:
	if closing: return
	closing = true
	print_verbose("Close requested at ",Time.get_ticks_msec())
	# Defer scene removal until the current input or physics dispatch
	# finishes. The audio players stop as the scene leaves the tree.
	tree.paused = true
	await tree.process_frame
	tree.unload_current_scene()
	print_verbose("Scene released at ",Time.get_ticks_msec())
	# Finish the viewport retirements while the device is still rendering,
	# then close the mixer and the renderer without scheduling new frames.
	# In particular, a fast device can queue hundreds of empty Vulkan frames
	# while the last set of asynchronous pipelines is entering the cache.
	for i in 6:
		await tree.process_frame
	if DisplayServer.get_name()!="headless":
		RenderingServer.force_sync()
		RenderingServer.render_loop_enabled = false
		Engine.max_fps = 60
		var retire_frame := Engine.get_process_frames()
		var until := Time.get_ticks_msec()+220
		while Time.get_ticks_msec()<until:
			# Use a real delay even with the render loop disabled. The movie
			# writer and fixed stepping can both bypass frame pacing.
			OS.delay_msec(4)
			await tree.process_frame
		RenderingServer.force_sync()
		print_verbose("Drained renderer for ", Engine.get_process_frames()-retire_frame, " frames")
	print_verbose("Retired views at ",Time.get_ticks_msec())
	tree.quit(code)


static func paint_mask(model:int) -> int:
	if not licensed(model):return 0
	var all_designs:=(1<<Designs.EXTRA)-1
	if test_mode:return all_designs
	var saved:Variant=records.get_value("designs","car%d"%model,0)
	return int(saved) if saved is int and saved>=0 and saved<=all_designs else 0


static func paint_open(model:int,id:int) -> bool:
	if model<0 or model>=Fleet.NAMES.size() or id<0 or id>=Designs.COUNT:return false
	return id==0 or (paint_mask(model) & (1<<(id-1)))!=0


static func paint_count(model:int) -> int:
	var n:=0
	var mask:=paint_mask(model)
	for i in Designs.EXTRA:
		if mask & (1<<i):n+=1
	return n


static func award_paint(driver:RefCounted) -> bool:
	# Local drivers share the collection, never performance counters.
	# Each finished run checks the exact car, edition, event and driver.
	if test_mode or mode not in [QUICK,MULTI,TRIAL,MULTI_TRIAL]:return false
	var seat:int=driver.get("slot")
	if seat<0 or seat>=players or (seat!=0 and not is_local()):return false
	var model:int=driver.get("model")
	if not licensed(model) or cars[seat]!=model:return false
	var kind:=Unlocks.CLOCK if mode in [TRIAL,MULTI_TRIAL] else Unlocks.RUN
	var id:=Unlocks.design_at(model,track,kind)
	if id==0 or paint_open(model,id):return false
	if not Unlocks.paint_earned(model,id,track,kind,driver,difficulty,laps):return false
	if not tour_progress().can_visit(track):return false
	records.set_value("designs","car%d"%model,paint_mask(model)|(1<<(id-1)))
	return true


static func valid_paint(model:int,id:int) -> int:
	return id if paint_open(model,id) else 0


static func garage_paint(seat:int,model:int) -> int:
	if cars[seat]==model:return valid_paint(model,paints[seat])
	return valid_paint(model,int(records.get_value("garage","seat%d_car%d"%[seat,model],0)))


static func choose_paint(seat:int,model:int,id:int) -> void:
	if not licensed(model) or not paint_open(model,id):return
	records.set_value("garage","seat%d_car%d"%[seat,model],id)
	if cars[seat]==model:paints[seat]=id


static func read_profile() -> void:
	if loaded:return
	loaded=true
	testing=storage=="user://" and OS.has_feature("editor") and (OS.get_cmdline_args().has("--script") or OS.get_cmdline_user_args().has("--test"))
	Lang.set_language("en")
	if testing:return
	var controls:=ConfigFile.new()
	var path:=storage.path_join(OPTIONS)
	var first:=not FileAccess.file_exists(path)
	# Whitelist device and display choices only. Never assign this ConfigFile
	# to records, even on the first launch after the old combined v2 profile.
	if controls.load(storage.path_join("world-race-v2.cfg") if first else path)==OK:
		read_preferences(controls)
	test_mode=not first and str(controls.get_value("session","test_build",""))==VERSION
	var data:=read_progress(test_mode)
	unreadable=data==null
	save_error=unreadable
	restore_progress(data if data else ConfigFile.new())


static func read_preferences(cfg: ConfigFile) -> void:
	# Older preferences came from the German-only edition.
	Lang.set_language(str(cfg.get_value("options","language","de")))
	Controls.load_controls(cfg)
	Quality.read(cfg)
	for slot in 4:
		steering[slot]=clampi(int(cfg.get_value("garage","assist%d"%slot,1)),0,STEERING_LEVELS.size()-1)
	for key in feedback:
		feedback[key]=clampi(int(cfg.get_value("vibration",key,feedback[key])),0,10)
	for key in settings:
		var high: int={"quality":2,"music":10,"sound":10,"vehicle_sound":10,"ambience":10,"signals":10,"menu_sound":10,"track_song":9,"window":1,"shake":1,"laps":5,"unit":1,"blur":1,"vertical":1}[key]
		settings[key]=clampi(int(cfg.get_value("options",key,settings[key])),1 if key=="laps" else 0,high)


static func progress_name(sandbox: bool) -> String:
	return "world-race-test-%s.cfg"%VERSION if sandbox else FILE


static func ghost_name(id: int) -> String:
	return storage.path_join("ghost-%s%s-%d.bin"%["test-" if test_mode else "",VERSION,id])


static func read_progress(sandbox: bool) -> ConfigFile:
	if testing:return memory.get(sandbox,ConfigFile.new())
	var data:=ConfigFile.new()
	var file:=storage.path_join(progress_name(sandbox))
	if not FileAccess.file_exists(file):return data
	if data.load(file)!=OK:return null
	if data.get_value("profile","build","")!=VERSION or data.get_value("profile","test",-1)!=int(sandbox):
		return null
	return data


static func restore_progress(data: ConfigFile) -> void:
	records=data
	cups.clear()
	ensure_cups()
	medals=empty_medals()
	certificates=clampi(int(records.get_value("academy","finished",0)),0,31)
	for slot in 4:
		cars[slot]=available_car(int(records.get_value("garage","car%d"%slot,CAPTAINS[slot])),slot)
		paints[slot]=valid_paint(cars[slot],int(records.get_value("garage","paint%d"%slot,0)))
		selected_series[slot]=clampi(int(records.get_value("series","selected%d"%slot,0)),0,Cup.NAMES.size()-1)
	for grid in cups:
		grid.read(records,valid_paint)
		validate_cup(grid)
	for i in medals.size():
		medals[i]=clampi(int(records.get_value("cup","medal%d"%i,0)),0,3)


static func save_preferences() -> bool:
	var cfg:=ConfigFile.new()
	cfg.set_value("options","language",Lang.code)
	Controls.save_controls(cfg)
	Quality.save(cfg)
	for key in feedback:cfg.set_value("vibration",key,feedback[key])
	for key in settings:cfg.set_value("options",key,settings[key])
	for slot in 4:cfg.set_value("garage","assist%d"%slot,steering[slot])
	# A fresh build always starts in the regular profile.
	cfg.set_value("session","test_build",VERSION if test_mode else "")
	return store(cfg,OPTIONS)


static func store(data: ConfigFile,filename: String) -> bool:
	var dest:=storage.path_join(filename)
	var tmp:=dest+".new"
	return data.save(tmp)==OK and DirAccess.rename_absolute(tmp,dest)==OK


static func save_progress() -> bool:
	if unreadable:return false
	records.set_value("profile","build",VERSION)
	records.set_value("profile","test",int(test_mode))
	for grid in cups:grid.write(records)
	for i in 4:records.set_value("series","selected%d"%i,selected_series[i])
	records.set_value("academy","finished",certificates)
	for slot in 4:
		records.set_value("garage","car%d"%slot,cars[slot])
		records.set_value("garage","paint%d"%slot,valid_paint(cars[slot],paints[slot]))
	for i in medals.size():
		if i<Course.Tour.FIRST or medals[i] or records.has_section_key("cup","medal%d"%i):records.set_value("cup","medal%d"%i,medals[i])
	if testing:
		memory[test_mode]=records
		return true
	return store(records,progress_name(test_mode))


static func save() -> void:
	if testing:return
	var ok:=save_progress()
	save_error=not save_preferences() or not ok
	if save_error:push_warning("Could not save your progress.")


static func set_language(value: String) -> bool:
	if value not in Lang.CODES: return false
	var previous := Lang.code
	Lang.set_language(value)
	if not testing and not save_preferences():
		Lang.set_language(previous)
		save_error = true
		return false
	return true


static func set_test_mode(enabled: bool) -> bool:
	# Player-facing free access is independent of headless QA's 'testing'.
	# Save the active grid before switching. Never mix driver IDs, paint
	# or podium data between files, even if a disk operation fails.
	if enabled==test_mode:return true
	var next:=read_progress(enabled)
	if next==null or (not unreadable and not save_progress()):
		save_error=true
		return false
	test_mode=enabled
	if not testing and not save_preferences():
		test_mode=not enabled
		save_error=true
		return false
	unreadable=false
	save_error=false
	restore_progress(next)
	mode=QUICK
	players=1
	track=0
	track_row=-1
	difficulty=0
	lesson=0
	resume_picker=false
	resume_menu=false
	return true


static func apply_display(view: Viewport, count := 1) -> void:
	# Resolve fine penumbrae cast by elevated decks on the close camera.
	# Shadow filtering is renderer-wide. Set it just once per window.
	if view is Window and DisplayServer.get_name()!="headless":
		RenderingServer.directional_shadow_atlas_set_size(Quality.shadow_pixels(settings.quality,count),true)
		RenderingServer.directional_soft_shadow_filter_set_quality(Quality.shadow_filter(settings.quality))
		if not testing:
			Engine.max_fps = Quality.FRAME_LIMIT[Quality.custom.limit]
			var sync: DisplayServer.VSyncMode = Quality.SYNC[Quality.custom.sync]
			if DisplayServer.window_get_vsync_mode()!=sync: DisplayServer.window_set_vsync_mode(sync)
	if not testing and view is Window:
		var win := view as Window
		var tree := win.get_tree()
		var shutdown := close_game.bind(tree)
		if not win.close_requested.is_connected(shutdown):
			tree.auto_accept_quit = false
			win.close_requested.connect(shutdown)
		var target := Window.MODE_FULLSCREEN if settings.window else Window.MODE_WINDOWED
		if win.mode != target and (settings.window or win.mode == Window.MODE_FULLSCREEN):
			win.mode = target
	# Multisampling resolves body panels and cables. The second pass
	# also sees the light strips and painted edges inside a triangle.
	view.msaa_3d = Quality.antialias(settings.quality,count)
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if Quality.option("edges",settings.quality)>1 else Viewport.SCREEN_SPACE_AA_FXAA
	Quality.apply_surface_quality(view,settings.quality)
	view.scaling_3d_scale = Quality.render_scale(settings.quality)


static func format_time(secs: float) -> String:
	if secs <= 0.0001: return "--:--.---"
	var ms := roundi(secs*1000)
	return "%02d:%02d.%03d" % [ms/60000,ms/1000%60,ms%1000]


# Keep route-specific times and ghost samples on the same road revision.
static func record_group(id: int,_key := "") -> String:
	return "track_%d"%id


static func best(key: String, id: int) -> float:
	return float(records.get_value(record_group(id,key),key,0.0))


static func record(key: String, value: float, higher := false) -> bool:
	var before := best(key,track)
	if value <= 0 or (before>0 and (value<=before if higher else value>=before)): return false
	records.set_value(record_group(track,key),key,value)
	return true


static func is_cup() -> bool:
	return mode in [CUP,MULTI_CUP]


static func is_local() -> bool:
	return mode in [MULTI,MULTI_TRIAL,MULTI_CUP]


static func empty_medals() -> Array:
	var result := []
	result.resize(Course.Tour.TOTAL)
	result.fill(0)
	return result


static func ensure_cups() -> void:
	while cups.size()<Cup.NAMES.size()*4:
		cups.append(Cup.new(cups.size()%4+1,cups.size()/4))


static func cup(series := -1) -> Cup:
	ensure_cups()
	var seat := players-1 if mode==MULTI_CUP else 0
	var selected: int = selected_series[seat] if series<0 else series
	return cups[selected*4+seat]


static func select_cup(series: int) -> void:
	selected_series[players-1 if mode==MULTI_CUP else 0] = series


static func last_cup() -> Cup:
	var current := cup()
	if current.stage: return current
	for i in Cup.NAMES.size():
		var other := cup(i)
		if other.stage: return other
	return current


static func start_cup() -> void:
	for i in players:
		var old:int=cars[i]
		cars[i]=available_car(old,i)
		paints[i]=valid_paint(old,paints[i]) if old==cars[i] else 0
	cup().begin(cars,paints,difficulty)
	starting_grid()
	save()


static func tour_progress() -> TourProgress:
	return TourProgress.new(records,test_mode)


static func last_world() -> int:
	var series := int(records.get_value(TourProgress.SECTION,"series",0))
	return series if tour_progress().can_enter(series) else 0


static func last_route(series: int) -> int:
	var progress := tour_progress()
	if not progress.can_enter(series): return -1
	var index := int(records.get_value(TourProgress.SECTION,"route%d"%series,0))
	return index if progress.can_pick(series,index) else 0


static func select_route(series: int,index: int) -> bool:
	if not tour_progress().can_pick(series,index): return false
	track_row=Course.Tour.offset(series)+index
	track=Course.Tour.CATALOG[track_row]
	records.set_value(TourProgress.SECTION,"series",series)
	records.set_value(TourProgress.SECTION,"route%d"%series,index)
	return true


static func tour_result(id: int,drivers: Array) -> PackedStringArray:
	# A human must reach the finish. AI, DNFs, partial laps and lessons
	# cannot grant cups. Time trials count, but have no podium rank.
	var messages := PackedStringArray()
	if mode==SCHOOL or id not in Course.Tour.ACTIVE: return messages
	var trial:=mode in [TRIAL,MULTI_TRIAL]
	var best_time:=INF
	var place := 0
	for d in drivers:
		if not d.human or not is_finite(d.finish) or d.finish<=0.: continue
		if trial:
			if laps!=3: continue
			place=TourProgress.FINISH
			best_time=minf(best_time,d.finish)
		elif int(d.rank) in [1,2,3,4,5,6]: place=mini(place,d.rank) if place else d.rank
	if not place: return messages
	var before := tour_progress()
	if not before.can_visit(id): return messages
	TourProgress.stamp(records,id,place,best_time if trial else 0.)
	return tour_progress().rewards(before)


static func race_number() -> int:
	if is_cup(): return cup().stage+1
	if mode==SCHOOL: return lesson+1
	var row := Course.Tour.row_for(track,track_row)
	return row+1-Course.Tour.offset(Course.Tour.series(row))


static func prepare() -> void:
	laps = settings.laps if mode in [QUICK,MULTI] else 3
	if not is_local(): players = 1
	if mode == SCHOOL:
		track = 0
		laps = 1
		difficulty = 0
	if is_cup():
		var grid := cup()
		validate_cup(grid)
		track = grid.track_id()
		for i in grid.humans:
			cars[i] = grid.cars[i]
			paints[i] = grid.paints[i]
		difficulty = grid.difficulty
	for i in players:
		var old:int=cars[i]
		cars[i]=available_car(old,i)
		paints[i]=valid_paint(old,paints[i]) if old==cars[i] else 0


# Validate a saved selection at load time and again when entering a race.
static func available_car(model: int,seat: int) -> int:
	if licensed(model): return model
	if model>=0 and model<Fleet.NAMES.size(): return CAPTAINS[Fleet.DIVISION[model]]
	return CAPTAINS[seat]


static func validate_cup(grid: Cup) -> void:
	for i in grid.humans:
		var old:int=grid.cars[i]
		grid.cars[i]=available_car(old,i)
		grid.paints[i]=valid_paint(old,grid.paints[i]) if old==grid.cars[i] else 0
	if grid.stage>0 or not grid.opponents.is_empty():
		grid.opponents = rivals(grid.cars.slice(0,grid.humans),grid.difficulty,grid.series,grid.opponents)


# These are groups of stock cars, never modifiers to the driver's physics.
# Five captains alone cannot fill six places without duplicating a car.
const RIVAL_POOLS := [
	CAPTAINS + Unlocks.PATHS[0],
	Unlocks.PATHS[1] + Unlocks.PATHS[2],
	Unlocks.PATHS[3],
]


static func rivals(humans: Array,level: int,event: int,saved := PackedInt32Array()) -> PackedInt32Array:
	var pool: Array = RIVAL_POOLS[level]
	var used := {}
	for car in humans: used[Fleet.FILES[car]] = true
	var result := PackedInt32Array()
	result.resize(Cup.AWARDS.size()-humans.size())
	result.fill(-1)
	# Keep all valid seats (and their standings) before filling any gaps.
	# Special editions can have different IDs but share a body mesh.
	for seat in mini(result.size(),saved.size()):
		var car := saved[seat]
		if car in pool and not used.has(Fleet.FILES[car]):
			result[seat] = car
			used[Fleet.FILES[car]] = true
	if not result.has(-1): return result
	var rng := RandomNumberGenerator.new()
	if testing: rng.seed = hash([event,level,humans])
	else: rng.randomize()
	var choices := pool.filter(func(car): return not used.has(Fleet.FILES[car]))
	for seat in result.size():
		if result[seat]>=0: continue
		var car: int = choices.pop_at(rng.randi_range(0,choices.size()-1))
		result[seat] = car
		choices = choices.filter(func(other): return Fleet.FILES[other]!=Fleet.FILES[car])
	return result


static func starting_grid() -> Array:
	var roster := []
	for i in players: roster.append(available_car(cars[i],i))
	if mode in [TRIAL,SCHOOL,MULTI_TRIAL]: return roster
	if is_cup():
		var grid := cup()
		validate_cup(grid)
		roster = grid.cars.slice(0,grid.humans)
		if grid.opponents.is_empty():
			grid.opponents = rivals(roster,grid.difficulty,grid.series)
		roster.append_array(Array(grid.opponents))
	else:
		roster.append_array(Array(rivals(roster,difficulty,track)))
	return roster


static func collected(id: int) -> PackedByteArray:
	var bits: Variant = records.get_value("licences","rings%d"%id,PackedByteArray())
	if bits is PackedByteArray and bits.size()==100: return bits.duplicate()
	var empty := PackedByteArray()
	empty.resize(100)
	return empty


static func licensed(car: int) -> bool:
	return (test_mode and car>=0 and car<Fleet.NAMES.size()) or earned(car)


static func earned(car: int) -> bool:
	return Unlocks.obtained(records,car)


static func garage_view() -> Unlocks.View:
	if mode in [QUICK,MULTI]:return Unlocks.View.QUICK_GARAGE
	return Unlocks.View.FULL


static func paint_note(model:int,id:int) -> String:
	return Unlocks.paint_hint(model,id,Unlocks.View.DESIGN_GARAGE,settings.laps!=3)


static func license_note(car: int) -> String:
	if licensed(car): return "UNLOCKED"
	if not Unlocks.TASKS.has(car): return ""
	return Unlocks.goal(car,garage_view(),settings.laps!=3)


static func register_rings(id: int, found: PackedByteArray) -> int:
	var bits := collected(id)
	var before := bits.count(1)
	for i in mini(100,found.size()):
		if found[i]: bits[i] = 1
	records.set_value("licences","rings%d"%id,bits)
	return bits.count(1)-before


static func can_attempt(prize: int) -> bool:
	return Unlocks.TASKS.has(prize) and (test_mode or Unlocks.reason(records,prize).is_empty())


static func task_for(location:int,kind:int) -> int:
	return Unlocks.event_for(location,kind)


static func reward_at(id:int,series:=-1) -> int:
	match mode:
		TRIAL,MULTI_TRIAL:return task_for(id,Unlocks.CLOCK)
		QUICK,MULTI:return task_for(id,Unlocks.RUN)
		CUP,MULTI_CUP:
			if series>=0:return task_for(series,Unlocks.SERIES)
	return -1


static func active_prize() -> int:
	var prize:=reward_at(track,cup().series if is_cup() else -1)
	if prize<0 or licensed(prize) or not can_attempt(prize):return -1
	return prize if Unlocks.matches(prize,cars[0],difficulty,laps) else -1


# The five certificates are independent bits. Completing them out of order
# can finish both milestones on the very same drive. Never use a count in
# place of the two introductory lessons. Replays produce no new reward.
static func complete_lesson(driver: RefCounted,seconds: float) -> bool:
	if mode!=SCHOOL or lesson<0 or lesson>=LESSONS.size() or not is_finite(seconds) or seconds<0. or seconds>120.0001:return false
	if not driver.get("human") or driver.get("slot")!=0 or not licensed(driver.get("model")) or not lesson_done(driver):return false
	certificates|=1<<lesson
	for prize in Unlocks.TASKS:
		if not Unlocks.school(prize) or earned(prize):continue
		var required:=(1<<int(Unlocks.TASKS[prize].lessons))-1
		if certificates & required == required:
			records.set_value("unlocks","car%d"%prize,true)
	return true


static func next_lesson() -> int:
	for offset in range(1,LESSONS.size()):
		var index:=(lesson+offset)%LESSONS.size()
		if not (certificates & (1<<index)):return index
	return -1


static func result_task(driver: RefCounted,standing: int,series := -1) -> int:
	# A cup has no standing until its last stage. A vehicle is never
	# selected or substituted on behalf of the player to meet a goal.
	var prize:=reward_at(track,series)
	if prize<0 or licensed(prize) or not can_attempt(prize):return -1
	if not licensed(driver.get("model")):return -1
	if not Unlocks.eligible(prize,driver,difficulty,laps,standing):return -1
	records.set_value("unlocks","car%d"%prize,true)
	return prize


static func lesson_done(driver: RefCounted) -> bool:
	match lesson:
		0: return driver.get("rings")>=10
		1: return driver.get("boost_jump")
		2: return driver.get("tricks")>=1
		3: return driver.get("combos")>=1
		4: return driver.get("clean_drift")>=.45
	return false
