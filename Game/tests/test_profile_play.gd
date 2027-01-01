extends SceneTree
## Two real on-disk campaigns with the same championship, different podiums
## and a four-seat grid. Synthetic standings go through the race result code.
const P=preload("res://core/profile.gd")
const FIRST_REWARD:=2
var checks:=0
var failures:=0
var regular:= ""
var stamp:= ""
var roster:=[]
var local_roster:=[]
var local_scores:=[]
var finish_track:=-1


func check(condition: bool,reason: String) -> void:
	checks+=1
	if condition:return
	if failures<10:push_error(reason)
	failures+=1


func _initialize() -> void:
	P.storage="user://qa-dual-%d-%d/"%[OS.get_process_id(),Time.get_ticks_msec()]
	if DirAccess.make_dir_absolute(P.storage)!=OK:
		quit(1)
		return
	P.read_profile()
	P.settings.quality=0
	check(not P.testing and not P.test_mode and not P.save_error,"private disk profile")
	run.call_deferred()


func load_again(enabled: bool) -> void:
	P.loaded=false
	P.read_profile()
	check(not P.save_error and not P.testing and P.test_mode==enabled,"mode after reload")


func begin(models: Array,level: int) -> void:
	P.players=models.size()
	P.mode=P.CUP if P.players==1 else P.MULTI_CUP
	P.select_cup(FIRST_REWARD)
	for i in models.size():P.cars[i]=models[i]
	P.difficulty=level
	P.start_cup()
	P.prepare()
	check(P.cup().stage==0 and P.cup().medal(P.records)==0,"start without trophy")
	check(P.starting_grid().slice(0,models.size())==models,"starting cars")


func points(n: int,order: Array) -> void:
	for i in n:P.cup().award(order.map(func(seat):return {"slot":seat}))


func normal_start() -> void:
	P.players=1
	P.mode=P.QUICK
	check(not P.select_route(FIRST_REWARD,2),"locked at first")
	for id in [1,3,7]:
		P.tour_result(id,[{"human":true,"rank":5,"finish":122.}])
	P.records.set_value("unlocks","car2",true)
	check(P.tour_progress().open_cups==4 and P.select_route(FIRST_REWARD,2),"unlock by three finishes")
	begin([2,16,1,22],0)
	points(2,[1,0,3,2,4,5])
	local_roster=P.starting_grid()
	local_scores=P.cup().points.duplicate()
	begin([2],1)
	points(3,[0,2,1,3,4,5])
	roster=P.starting_grid()
	P.save()
	regular=P.storage.path_join(P.FILE)
	stamp=FileAccess.get_sha256(regular)
	check(stamp.length()==64 and not P.save_error,"normal file on disk")


func finish_in_test() -> void:
	check(P.set_test_mode(true) and P.test_mode,"enter test")
	check(P.mode==P.QUICK and P.players==1 and P.track_row==-1,"clear pending selection")
	check(P.tour_progress().open_tracks==56 and P.tour_progress().finished.is_empty(),"clean unrestricted profile")
	check(P.select_route(8,6),"choose last route")
	begin([36,35,34,33],2)
	points(6,[3,0,2,5,4,1])
	begin([36],2)
	points(6,[0,2,1,3,4,5])
	P.prepare()
	finish_track=P.track
	var scene:=preload("res://race/race.tscn").instantiate()
	root.add_child(scene)
	scene.input_enabled=false
	scene.set_physics_process(false)
	scene.skip_intro()
	scene.countdown=-2.
	for i in 4:
		scene._physics_process(1./120.)
		await process_frame
	for i in 6:
		scene.drivers[i].finish=311.55+float(i)*.83
		scene.drivers[i].best_lap=99.38+float(i)*.41
	scene._rank()
	scene._result()
	check(scene.overlay.title=="RACE RESULTS" and not scene.overlay.ceremony,"final race first")
	scene.action("Continue")
	check(scene.overlay.ceremony.rank==1 and P.cup().medal(P.records)==1,"actual cup podium in test")
	check(FileAccess.get_sha256(regular)==stamp,"result persisted only to test file")
	scene.queue_free()
	await process_frame


func inspect_test() -> void:
	check(P.tour_progress().open_cups==9 and P.last_world()==8 and P.last_route(8)==6,"test route retained")
	check(P.cup(FIRST_REWARD).stage==0 and P.cup(FIRST_REWARD).medal(P.records)==1 and P.cup(FIRST_REWARD).best(P.records,2)==70,"test championship retained")
	check(is_equal_approx(P.best("race",finish_track),311.55),"test time retained")
	P.mode=P.MULTI_CUP
	P.players=4
	P.prepare()
	check(P.cup().stage==6 and P.cup().points[3]==60,"four-seat test season")
	check(P.starting_grid().slice(0,4)==[36,35,34,33],"test lineup")


func inspect_normal() -> void:
	check(not P.test_mode and not P.save_error,"normal restored")
	check(P.tour_progress().open_cups==4 and P.tour_progress().finished.size()==3,"normal unlocks retained")
	check(P.last_world()==FIRST_REWARD and P.last_route(FIRST_REWARD)==2,"normal route restored")
	check(P.earned(2) and P.licensed(2) and not P.licensed(36),"earned car restored and test car unavailable")
	for series in [4,5,6,7,8]:
		for index in 7:check(not P.select_route(series,index),"locked again")
	P.mode=P.CUP
	P.players=1
	P.prepare()
	check(P.last_cup()==P.cup(FIRST_REWARD) and P.cup().stage==3 and P.race_number()==4,"continue fourth race")
	check(P.track==P.cup().event(3) and P.cup().points==[30,15,21,9,6,3] and P.cup().placings.size()==18,"normal standings")
	check(P.cup().medal(P.records)==0 and P.cup().best(P.records,2)==0 and not P.best("race",finish_track),"no medals or times transferred")
	check(P.cars[0]==2 and P.difficulty==1 and P.starting_grid()==roster,"regular 1P grid")
	P.mode=P.MULTI_CUP
	P.players=4
	P.prepare()
	check(P.cup().stage==2 and P.cup().points==local_scores and P.starting_grid()==local_roster,"regular 4P grid")
	for car in P.starting_grid().slice(0,4):check(P.licensed(car),"every resumed human vehicle is legal")
	for car in P.starting_grid().slice(4):check(car in P.RIVAL_POOLS[P.difficulty],"resumed rival belongs to chosen tier")


func run() -> void:
	normal_start()
	await finish_in_test()
	load_again(true)
	inspect_test()
	check(P.set_test_mode(false),"return to normal")
	check(FileAccess.get_sha256(regular)==stamp,"regular save unchanged")
	inspect_normal()
	load_again(false)
	inspect_normal()
	check(P.set_test_mode(true),"reopen sandbox")
	inspect_test()
	check(P.set_test_mode(false),"restore again")
	inspect_normal()
	for file in [P.FILE,P.progress_name(true),P.OPTIONS]:
		check(DirAccess.remove_absolute(P.storage.path_join(file))==OK,"remove fixture")
	check(DirAccess.remove_absolute(P.storage)==OK,"release only the empty fixture directory")
	print("Dual profiles 1P and 4P, ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
