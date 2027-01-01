extends SceneTree
# Standard single player menu through normal results. Fixtures set final
# times and skills so that independent failure cases are reproducible.
const P=preload("res://core/profile.gd")
const F=P.Fleet
const U=P.Unlocks
const Race=preload("res://race/race.gd")
const Menu=preload("res://menu/menu.gd")
const Hints=preload("res://menu/unlock_hints.gd")
var checks:=0
var failures:=0
var starts:=0
var photos:=false

func _initialize() -> void:
	P.testing=true
	P.loaded=true
	P.resume_menu=true
	photos="--photos" in OS.get_cmdline_user_args()
	P.settings.quality=2 if photos else 0
	run.call_deferred()

func expect(ok:bool,what:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func shoot(label:String) -> void:
	if not photos:return
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	expect(root.get_texture().get_image().save_jpg("user://manual-"+label+".jpg",.982)==OK,"save "+label)

func open_race(prize:int,model:int,level:int,laps:int,active:bool) -> Race:
	var job:Dictionary=U.TASKS[prize]
	var m:=current_scene as Menu
	expect(m.page=="Main Menu" and m.items.size()==4,"regular home")
	P.settings.laps=laps
	m.choose("Single Player")
	m.choose(U.KINDS[job.kind])
	if job.kind==U.RUN:m.choose(P.DIFFICULTIES[level])
	expect(m.page=="Car","garage reached")
	m.focus_index(model)
	expect(m.team_cars[m.cursor]==model and not m.showroom.locked,"unlocked driver")
	m.choose(F.NAMES[model])
	expect(m.page=="Select Cup","cup picker")
	var region:=U.required_cup(prize)
	m.choose(P.Cup.NAMES[region])
	expect(m.page=="Track","track selection")
	var rows:=Hints.route_rows(job.track,m.picker.progress)
	expect(not rows.is_empty() and rows.front().blocked!=active,"wrong or valid setup indicated")
	m.choose(U.venue(prize))
	await scene_changed
	var race:=current_scene as Race
	starts+=1
	race.set_physics_process(false)
	race.input_enabled=false
	expect(P.cars[0]==model and race.drivers[0].model==model and race.course.track_id==job.track,"no substitution")
	expect(P.mode==([P.QUICK,P.TRIAL][job.kind]) and P.laps==laps,"mode & laps retained")
	expect(P.active_prize()==(prize if active else -1),"correct goal")
	expect(race.huds[0].prize==P.active_prize(),"HUD consistent")
	if "--intro" in OS.get_cmdline_user_args():
		expect(race.intro!=null and not race.intro.tasks.opened,"intro starts unobstructed")
		var car_tasks := race.intro.tasks.rows.filter(func(row):return row.kind==race.intro.tasks.Tasks.CAR)
		expect(car_tasks.size()==int(active) and (not active or car_tasks[0].id==prize),"intro consistent")
	if photos and active and starts==4 and race.intro:
		race.intro_time=1.8
		race._intro_camera()
		await shoot("preview")
	race.skip_intro()
	race.countdown=-2.
	for i in 4:race._physics_process(1./120.)
	expect(not race.finished and not P.earned(prize),"no early grant")
	return race

func finish(race:Race,t:float,want:Array) -> void:
	for d in race.drivers:
		d.finish=t+d.slot*1.35
		d.best_lap=d.finish/P.laps
	race.elapsed=t
	race._rank()
	race._result()
	var b:=race.overlay
	expect(b.visible and b.next_prize==0 and not b.reveal,"results first")
	expect(b.prizes==want,"finish "+str(starts)+" got "+str(b.prizes)+" wanted "+str(want))
	expect(b.buttons.size()==(3 if want.is_empty() else 1),"normal actions")
	for item in want:
		race.action("Continue")
		expect(b.reveal!=null and b.reveal.id==item.id and b.reveal.kind==item.kind,"reveal")
	expect(b.buttons.size()==3,"race actions restored")
	if starts==1:
		race.action("Select Track")
		await scene_changed
		var m:=current_scene as Menu
		expect(m.page=="Track" and m.series_id==0 and m.items[m.cursor]==U.venue(35),"back to actual event")
		var rows:=Hints.route_rows(14,m.picker.progress)
		expect(rows.size()==1 and rows.front().blocked and rows.front().title=="Car "+F.NAMES[35] and rows.front().goal.contains("in the "+F.NAMES[24]+" ("+F.TEAMS[24]+")"),"remaining goal and required driver")
		for i in 5:m.back()
		expect(m.page=="Main Menu","same back stack")
	else:
		race.action("Back to Menu")
		await scene_changed

func run() -> void:
	if photos:
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(1280,720)
		root.gui_disable_input=true
	P.restore_progress(ConfigFile.new())
	P.records.set_value("unlocks","car24",true)
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	var race:=await open_race(35,1,1,3,false)
	race.drivers[0].tricks=14
	race.drivers[0].combos=2
	await finish(race,258.,[{kind="paint",id=3,model=1}])
	expect(not P.earned(35) and P.paint_open(1,3) and P.paint_count(1)==1 and not P.paint_open(24,3),"paint only with different car")
	race=await open_race(35,24,0,3,false)
	race.drivers[0].tricks=14
	await finish(race,245.,[])
	race=await open_race(35,24,2,2,false)
	race.drivers[0].tricks=14
	await finish(race,160.,[])
	race=await open_race(35,24,1,3,true)
	if photos:
		var player:=race.drivers[0]
		for tick in 610:
			player.think(1./120.,race.elapsed,race.drivers)
			race._physics_process(1./120.)
		await shoot("jump-goal")
	race.drivers[0].tricks=13
	await finish(race,250.,[])
	race=await open_race(35,24,1,3,true)
	race.drivers[0].tricks=14
	race.elapsed=P.Course.LIMITS[14]+1.
	race._physics_process(1./120.)
	expect(not race.finished,"a paint deadline cannot end a race")
	await finish(race,295.,[{kind="car",id=35}])
	expect(P.earned(35) and P.paint_count(1)==1,"car does not require paint deadline")
	P.records.set_value("unlocks","car26",true)
	# The first time trial will also count as the third distinct finish.
	# That cup is independent of the model used to set the time.
	P.TourProgress.stamp(P.records,63,1)
	var j:Dictionary=U.TASKS[11]
	for i in 4:
		race=await open_race(11,26 if i>0 else 0,0,3,i>0)
		race.drivers[0].combos=4 if i==2 else 5
		await finish(race,j.limit+(.001 if i==1 else 0.),[{kind="car",id=11}] if i==3 else ([{kind="cup",id=2}] if i==0 else []))
		expect(P.earned(11)==(i==3),"total time + combos with Sixteen Red")
	print("NORMAL EVENTS ",starts," starts, ",checks," checks, ",failures," failures")
	quit(int(failures>0))
