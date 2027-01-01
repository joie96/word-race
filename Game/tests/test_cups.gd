extends SceneTree
## Race results, on-disk resume and final scoring for each local grid size.
## Full driving coverage for all stages is in test_race.
const Race = preload("res://race/race.gd")
const Course = preload("res://race/course.gd")
const Seating = preload("res://race/seating.gd")
const Profile = preload("res://core/profile.gd")
const Cup = preload("res://core/cup.gd")
var failures := 0
var checks := 0
var races := 0


func _initialize() -> void:
	Profile.storage = "user://qa-cups-%d/"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(Profile.storage)
	Profile.loaded = true
	Profile.testing = true
	Profile.settings.quality = 0
	run.call_deferred()


func expect(condition: bool,reason: String) -> void:
	checks+=1
	if condition: return
	if failures<12: push_error(reason)
	failures+=1


func grid(count: int) -> void:
	Profile.mode = Profile.CUP if count==1 else Profile.MULTI_CUP
	Profile.players = count
	Seating.clear()
	if count>1:
		Seating.begin(-1,[1,5,7])
		for i in count-1: expect(Seating.join([5,1,7][i]),"explicit join")


func roundtrip() -> void:
	Profile.testing = false
	Profile.save()
	expect(not Profile.save_error,"write championship")
	Profile.records = ConfigFile.new()
	Profile.cups.clear()
	Profile.selected_series.fill(0)
	Profile.loaded = false
	Profile.read_profile()
	Profile.testing = true


func current_seasons() -> void:
	for level in 3:
		var cfg:=ConfigFile.new()
		cfg.set_value("cup","length",3)
		cfg.set_value("cup","difficulty",level)
		cfg.set_value("series","level2",123)
		var fresh:=Cup.new(1)
		fresh.read(cfg,Profile.valid_paint)
		expect(fresh.stage==0 and fresh.length==15 and fresh.track_id()==Cup.CALENDAR[0],"own calendar")
		expect(not fresh.best(cfg,2) and not fresh.best(cfg,1),"no imported standings")
		for next in 3:
			fresh.begin([28],[0],next)
			expect(fresh.length==15 and fresh.difficulty==next,"all levels cover all tracks")


func save_four() -> void:
	for count in range(1,5):
		grid(count)
		Profile.difficulty = count%3
		Profile.cars = [0,36,35,3]
		Profile.cars[0]=[0,16,28,1][count-1]
		Profile.records.set_value("designs","car%d"%Profile.cars[0],1<<(count-1))
		Profile.paints = [count,2,4,1]
		Profile.start_cup()
		Profile.cup().points = [count*10,count*7,count*5,count*3,count*2,count]
		Profile.cup().stage = count
	Profile.cars.fill(2)
	Profile.paints.fill(0)
	roundtrip()
	for count in range(1,5):
		grid(count)
		Profile.prepare()
		expect(Profile.track==Cup.CALENDAR[count] and Profile.cup().points[3]==count*3,"independent cup by grid size")
		expect(Profile.cars[0]==[0,16,28,1][count-1] and Profile.paints[0]==count,"restore saved model and paint")
		expect(Profile.difficulty==count%3 and Profile.laps==3,"restore saved difficulty")
		if count>1: expect(Profile.cars[1]==22 and Profile.paints[1]==0,"locked model falls back to original captain")


func stages(count: int,series: int) -> void:
	grid(count)
	Profile.select_cup(series)
	var schedule := Cup.CALENDAR if series==0 else Course.Tour.ACTIVE.slice(Course.Tour.COUNT*(series-1),Course.Tour.COUNT*series)
	var old_unlock := Profile.licensed(36)
	expect(Profile.cup().series==series and Profile.cup().full_length()==schedule.size(),"calendar by seats and series")
	Profile.cars = [16,36,35,3]
	Profile.paints = [18,0,17,16]
	Profile.difficulty = 2
	Profile.start_cup()
	var roster := []
	var visited := {}
	var winner := count-1
	var earned := [0,0,0,0,0,0]
	change_scene_to_file("res://race/race.tscn")
	for n in schedule.size():
		await scene_changed
		var race := current_scene as Race
		race.set_physics_process(false)
		race.input_enabled = false
		races+=1
		expect(Profile.race_number()==n+1,"number in race intro")
		expect(not visited.has(race.course.track_id) and race.course.track_id==schedule[n],"all tracks once")
		visited[race.course.track_id] = true
		expect(Profile.players==count and race.drivers.size()==6 and not race.rivals,"six entrants including local players")
		var models := race.drivers.map(func(d): return d.model)
		for model in models.slice(0,count): expect(Profile.licensed(model),"licensed human cup grid")
		for model in models.slice(count): expect(model in Profile.Unlocks.PATHS[3],"hard cup grid")
		if not n:
			roster = models
			var bits := Profile.collected(count)
			bits.fill(1)
			Profile.register_rings(count,bits)
			Profile.records.set_value("unlocks","car14",true) # Do not replace opponents mid-cup.
		expect(roster==models and models.slice(0,count)==Profile.cars.slice(0,count),"stable opponents")
		for i in 6:
			var place := wrapi(i-winner,0,6)
			race.drivers[i].finish = 138.+place
			race.drivers[i].best_lap = 41.+place
			earned[i] += Cup.AWARDS[place]
		race._rank()
		race._result()
		race._result()
		expect(race.finished and race.overlay.title=="RACE RESULTS" and not race.overlay.totals,"heat first")
		expect(race.overlay.board==race.order and race.overlay.buttons.size()==1,"only the heat result")
		race.overlay.buttons[0].pressed.emit()
		expect(race.overlay.cup_pages.overall and not race.overlay.reveal,"second page before new items")
		expect(race.finished and race.overlay.board[0].slot==winner and race.overlay.totals==earned,"award once and sort by championship points")
		if n==4 and count>1:
			race.controller_changed(5,false)
			race.action("Next Race")
			expect(not race.changing_scene and not Seating.ready(),"protect results until reconnected")
			race.controller_changed(5,true)
			expect(Seating.ready() and race.drivers[1].input.pad==5,"recover controller at results")
		if n==schedule.size()/2-1:
			roundtrip()
			Profile.cars.fill(7)
			expect(Profile.cup().stage==n+1 and Profile.cup().points==earned,"persistence mid-season")
		if n+1<schedule.size():
			expect(Profile.cup().stage==n+1 and race.overlay.summary.contains(Course.ALL_NAMES[schedule[n+1]]),"next track")
			race.action("Next Race")
		else:
			expect(race.overlay.ceremony.cup==series and race.overlay.ceremony.positions.size()==schedule.size()*6 and Profile.cup().medal(Profile.records)==1,"earned podium after last event")
			expect(race.overlay.title.contains("CUP WIN") and Profile.cup().stage==0,"final standings")
			expect(Profile.cup().best(Profile.records,2)==schedule.size()*10 and Profile.cup().points.max()==0,"record survives a season reset")
			expect(Profile.licensed(36)==old_unlock,"no licence without the specified driver")
			race.action("Replay Cup")
	await scene_changed
	expect(current_scene.course.track_id==schedule[0] and Profile.cup().stage==0,"repeat starts at race one")
	current_scene.action("Back to Menu")
	await scene_changed
	expect(not Seating.open and current_scene.page=="Main Menu","clean exit")
	print(Cup.NAMES[series]," ",count,"P: ",visited.size()," tracks")


func run() -> void:
	current_seasons()
	save_four()
	var tour := "--tour" in OS.get_cmdline_user_args()
	var series_list := range(1,9) if tour else [0]
	for series in series_list:
		for count in [2,3,4,1]: await stages(count,series)
	roundtrip()
	for cup in Profile.cups:
		var expected := cup.full_length()*10 if cup.series in series_list else 0
		expect(cup.best(Profile.records,2)==expected and cup.best(Profile.records,0)==0,"separate records by series and player count")
		if tour and cup.series==0: expect(cup.stage==cup.humans,"independent classic season remains intact")
	expect(not Profile.licensed(36),"no legacy reward shortcut")
	unload_current_scene()
	await process_frame
	print("Cups ",races," stages, ",checks," checks, ",failures," failures")
	quit(int(failures>0))
