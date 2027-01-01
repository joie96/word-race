extends SceneTree
## Exercise different orders with actual result and save rules. See
## test_paint_drive and test_licence_drive for real driving and timing.
const Profile=preload("res://core/profile.gd")
const League=Profile.Unlocks
const Prizes=preload("res://core/prizes.gd")
var checks:=0
var failures:=0
var paths:=0
var seen:={}
var head:=0
var rng:=RandomNumberGenerator.new()


class Slip:
	extends RefCounted
	var model:=0
	var slot:=0
	var rank:=1
	var human:=true
	var finish:=100.
	var rings:=70
	var boost_jump:=true
	var tricks:=14
	var combos:=6
	var combo_chain:=3
	var clean_drift:=.5
	var drift_seconds:=8.
	var clean_jumps:=0
	var missed_jumps:=0
	var failed_landings:=0
	var safe_ranges:=3
	var ranges:=2
	var perfect_jumps:=4
	var pad_count:=6
	var boost_seconds:=7.
	var wall_time:=2.
	var shortcuts:=1
	var wheels:=2


func expect(ok:bool,what:String) -> void:
	checks+=1
	if ok:return
	if failures<10:push_error("Path %d / target %d / "%[paths,head]+what)
	failures+=1


func check_delta(before:Prizes) -> void:
	for item in before.changes():
		var key:String="%s%d.%d"%[item.kind,item.get("model",-1),item.id]
		expect(not seen.has(key),"duplicate "+key)
		seen[key]=1
		expect(item.keys().size()==(3 if item.kind=="paint" else 2),"only real rewards")


func complete(id:int) -> void:
	head=id
	var rule:Dictionary=League.TASKS[id]
	var before:=Prizes.new()
	var slip:=Slip.new()
	Profile.players=1
	Profile.laps=3
	Profile.mode=[Profile.QUICK,Profile.TRIAL,Profile.CUP,Profile.SCHOOL][rule.kind]
	Profile.difficulty=rule.get("level",0)
	slip.model=rule.get("driver",League.STARTERS[rng.randi_range(0,4)])
	Profile.cars[0]=slip.model
	expect(Profile.licensed(slip.model),"actual selection unlocked")
	if rule.kind==League.SCHOOL:
		for i in rule.lessons:
			Profile.lesson=i
			expect(Profile.complete_lesson(slip,60.),"lesson")
	else:
		var series:int=rule.get("series",-1)
		if series>=0:
			Profile.select_cup(series)
			var grid:=Profile.cup()
			grid.begin(Profile.cars,Profile.paints,Profile.difficulty)
			for i in grid.length:
				Profile.track=grid.event(i)
				Profile.tour_result(Profile.track,[slip])
				expect(Profile.result_task(slip,1)==-1,"a single heat cannot grant a championship")
				grid.stage=i+1
			grid.finish(Profile.records,0,1)
		else:
			Profile.track=rule.track
			Profile.tour_result(Profile.track,[slip])
			Profile.award_paint(slip)
		expect(Profile.active_prize()==id,"matching event %d"%id)
		expect(Profile.result_task(slip,1,series)==id,"unlocked")
		expect(Profile.result_task(slip,1,series)==-1,"no duplicate")
	expect(Profile.earned(id),"award saved")
	check_delta(before)


func explore(skip_school:bool) -> void:
	paths+=1
	seen.clear()
	Profile.restore_progress(ConfigFile.new())
	expect(League.count(Profile.records)==0 and Profile.tour_progress().open_cups==3,"fresh state")
	expect(Profile.can_attempt(30),"hard Highway 35 win allowed immediately")
	expect(not Profile.can_attempt(2),"Double Barrel needs its actual car")
	for step in 33:
		var possible:=[]
		for id in League.TASKS:
			if Profile.earned(id) or (skip_school and League.school(id)):continue
			var job:Dictionary=League.TASKS[id]
			var ok:=Profile.tour_progress().can_enter(League.required_cup(id)) and (not job.has("driver") or Profile.earned(job.driver))
			expect(ok==Profile.can_attempt(id),"no hidden prerequisites on %d"%id)
			if ok:possible.append(id)
		if possible.is_empty():break
		if paths==1:complete(possible.front())
		elif paths==2:complete(possible.back())
		elif paths==3 and step==0:complete(30)
		else:complete(possible[rng.randi_range(0,possible.size()-1)])
	for id in League.TASKS:
		var optional:bool=skip_school and id in [32,3,19,24,35]
		expect(Profile.earned(id)!=optional,"access "+str(id))
	expect(Profile.tour_progress().open_cups==9,"all cups reachable")
	expect(Profile.certificates==(0 if skip_school else 31),"school optional")
	Profile.mode=Profile.QUICK
	Profile.difficulty=2
	Profile.laps=3
	var slip:=Slip.new()
	var available:=0
	for model in Profile.Fleet.NAMES.size():
		if not Profile.earned(model):continue
		slip.model=model
		Profile.cars[0]=model
		for job in League.DESIGN_TASKS[model]:
			Profile.mode=Profile.QUICK if job.kind==League.RUN else Profile.TRIAL
			Profile.track=job.track
			if job.has("skill"):slip.set(job.skill,job.value)
			var before:=Prizes.new()
			Profile.award_paint(slip)
			check_delta(before)
		expect(Profile.paint_count(model)==4,"all individual designs "+str(model))
		available+=4
	expect(available==(128 if skip_school else 148) and seen.size()==(161 if skip_school else 186),"all accessible rewards, once")


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	rng.seed=351
	for run in 36:explore(run>=24)
	print("UNLOCK PATHS ",paths," profiles incl. 12 without school, ",checks," checks, ",failures," failures")
	quit(int(failures>0))
