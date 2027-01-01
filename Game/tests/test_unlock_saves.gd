extends SceneTree
## With real saves in a fresh directory, leave before pressing Continue,
## switch profiles between heats and reload immediately after a cup win.
## Standings here are fixtures. The 68 races are driven in test_licence_drive.
const P=preload("res://core/profile.gd")
const Race=preload("res://race/race.gd")
const League=P.Unlocks
var checks:=0
var failures:=0


func expect(ok:bool,label:String) -> void:
	checks+=1
	if ok:return
	if failures<12:push_error(label)
	failures+=1


func reload_disk() -> void:
	P.loaded=false
	P.read_profile()
	expect(not P.save_error and not P.testing and not P.test_mode,"fresh read, real regular profile")


func _initialize() -> void:
	P.storage="user://qa-prizes-%d-%d/"%[OS.get_process_id(),Time.get_ticks_msec()]
	if DirAccess.make_dir_absolute(P.storage)!=OK:
		quit(1)
		return
	reload_disk()
	P.settings.quality=0
	run.call_deferred()


func drive(prize:int,lesson:=-1) -> Race:
	expect(P.can_attempt(prize),"reachable event "+str(prize))
	var job:Dictionary=League.TASKS[prize]
	P.mode=[P.QUICK,P.TRIAL,P.CUP,P.SCHOOL][job.kind]
	P.settings.laps=3
	P.cars[0]=29 if prize==5 else job.get("driver",1 if prize==4 else 0)
	P.difficulty=job.get("level",0)
	P.track=job.get("track",0)
	if lesson>=0:P.lesson=lesson
	if P.is_cup():
		P.select_cup(job.series)
		if not P.cup().stage:P.start_cup()
	return start_race()


func start_race() -> Race:
	var race:=preload("res://race/race.tscn").instantiate() as Race
	root.add_child(race)
	race.input_enabled=false
	race.set_physics_process(false)
	race.skip_intro()
	race.countdown=-2.
	for d in race.drivers:
		d.finish=102.+d.slot
		d.best_lap=32.+d.slot
	race.elapsed=102.
	race._rank()
	return race


func before_continue(race:Race,ids:Array) -> void:
	race._result()
	var board:=race.overlay
	expect(not P.save_error and board.visible and board.next_prize==0 and board.reveal==null,"saved while showing only results")
	expect(board.prizes.map(func(x):return x.id)==ids,"expected "+str(ids)+" got "+str(board.prizes))
	var disk:=ConfigFile.new()
	expect(disk.load(P.storage.path_join(P.FILE))==OK,"read normal save before Continue")
	var calendar:=P.TourProgress.new(disk)
	for item in board.prizes:
		match item.kind:
			"car":expect(League.obtained(disk,item.id),"car on disk")
			"cup":expect(calendar.can_enter(item.id),"cup on disk")
			"paint":expect(int(disk.get_value("designs","car%d"%item.model,0)) & (1<<(item.id-1)) != 0,"paint on disk")
	if P.is_cup():
		expect(board.cup_pages!=null and not board.cup_pages.overall and not board.ceremony,"only the heat at first")
		race.action("Continue")
		expect(board.cup_pages.overall and not board.reveal and board.next_prize==0,"cup ranking before any reward")
		expect(board.ceremony.is_empty()==(board.cup_pages.event.stage<board.cup_pages.event.length),"podium only in the final")
		for item in board.prizes:
			race.action("Continue")
			expect(board.reveal!=null and board.reveal.id==item.id and board.reveal.kind==item.kind,"reveal after both pages")
		expect(board.buttons.size()==2,"normal cup exits")
	race.queue_free()
	await process_frame
	reload_disk()


func cup_final(model:int,level:int,previous_place:int,last_place:int,ids:Array) -> void:
	# Xyron needs Kaze RS and an overall podium on Medium or Hard.
	# Save the first six results, then change the menu selections before
	# loading the final. Only the original grid and final standings count.
	var job:Dictionary=League.TASKS[17]
	P.mode=P.CUP
	P.select_cup(job.series)
	P.cars[0]=model
	P.difficulty=level
	P.start_cup()
	var previous:=[{slot=1},{slot=2},{slot=3},{slot=4},{slot=5}]
	previous.insert(previous_place-1,{slot=0})
	for stage in P.cup().length-1:P.cup().award(previous)
	P.save()
	reload_disk()
	P.mode=P.CUP
	P.select_cup(job.series)
	expect(P.cup().stage==6 and not P.earned(17),"no Xyron before the final")
	P.cars[0]=0 if model==job.driver else job.driver
	P.difficulty=0 if level else 2
	var race:=start_race()
	expect(P.difficulty==level and race.drivers[0].model==model,"garage selection cannot override the cup")
	var qualified:bool=model==job.driver and level>=job.level
	expect(P.active_prize()==(17 if qualified else -1),"correct objective after resuming")
	expect(race.huds[0].prize==-1,"no cup giveaways on the HUD")
	race.drivers[0].finish=102. if last_place==1 else 108.
	race.elapsed=108.
	race._rank()
	expect(race.drivers[0].rank==last_place,"last race position")
	await before_continue(race,ids)
	expect(P.earned(17)==(17 in ids),"independent cup and vehicle rewards")


func run() -> void:
	var race:=drive(32,0)
	race.drivers[0].rings=10
	await before_continue(race,[])
	expect(P.certificates==1 and not P.licensed(32),"first lesson retained")
	race=drive(32,1)
	race.drivers[0].boost_jump=true
	await before_continue(race,[32])
	expect(P.certificates==3 and P.licensed(32) and not P.licensed(3),"two certificates")
	race=drive(6)
	race.drivers[0].rings=25
	await before_continue(race,[6])
	race=drive(29)
	race.drivers[0].pad_count=5
	await before_continue(race,[29])
	race=drive(25)
	race.drivers[0].wall_time=1.2
	await before_continue(race,[25,2,6])
	expect(P.can_attempt(5) and P.tour_progress().open_cups==5,"both new cups saved")
	race=drive(25)
	race.drivers[0].wall_time=1.2
	await before_continue(race,[])
	for stage in 7:
		race=drive(5)
		expect(P.cup().stage==stage and P.cup().series==1 and race.drivers[0].model==29,"right stage and car after restart")
		await before_continue(race,[5,7] if stage==6 else [])
		expect(P.cup(0).stage==0 and P.cup(1).stage==(stage+1)%7,"independent cup save")
		if stage==2:
			expect(P.set_test_mode(true) and P.tour_progress().open_cups==9 and P.licensed(20),"enter test between heats")
			P.cars[0]=20
			P.paints[0]=4
			P.save()
			expect(P.set_test_mode(false),"return to normal")
			reload_disk()
			expect(P.cup(1).stage==3 and P.paint_count(20)==0 and not P.licensed(20) and not P.paint_open(20,4),"no test rewards in regular play")
		if stage<6:expect(not P.licensed(5) and not P.tour_progress().can_enter(7),"no early car or calendar")
	expect(P.licensed(5) and P.tour_progress().can_enter(7) and P.cup(1).medal(P.records)==1,"actual overall finish on disk")
	expect(League.count(P.records)==5 and P.tour_progress().open_cups==6,"five distinct prizes and three cups")
	# Exit before pressing Continue on a result that grants two kinds of
	# rewards. On a fresh read both must survive, with no replay popup.
	race=drive(4)
	race.drivers[0].pad_count=3
	race.drivers[0].boost_seconds=5.
	await before_continue(race,[4,1])
	expect(P.earned(4) and P.paint_open(1,1) and not P.paint_open(0,1) and P.paint_count(1)==1,"car and paint restored")
	race=drive(4)
	race.drivers[0].pad_count=3
	race.drivers[0].boost_seconds=5.
	await before_continue(race,[])
	expect(League.count(P.records)==6 and P.paint_count(1)==1,"replay remains idempotent")
	P.TourProgress.stamp(P.records,44,P.TourProgress.FINISH,410.)
	P.records.set_value("unlocks","car23",true)
	expect(P.can_attempt(17) and not P.tour_progress().can_enter(8),"Core Breaker ready")
	await cup_final(23,1,4,1,[])  # Final win, fourth overall.
	await cup_final(0,1,3,6,[8])  # Wrong car still unlocks Final Orbit.
	await cup_final(23,0,3,6,[])  # Correct car, Easy.
	await cup_final(23,2,3,6,[17])  # Sixth at the finish, third overall.
	for file in [P.FILE,P.progress_name(true),P.OPTIONS]:
		expect(DirAccess.remove_absolute(P.storage.path_join(file))==OK,"remove isolated "+file)
	expect(DirAccess.remove_absolute(P.storage)==OK,"clean isolated save")
	print("REWARD SAVES 19 saved results including 4 resumed finals, ",checks," checks, ",failures," failures")
	quit(int(failures>0))
