extends SceneTree
## Deadline, progress, scoring, car ownership and profile isolation.
## The drive and menu tests exercise real cars. Here we also probe the
## exact boundary of every rule without advancing the simulation clock.
const Profile=preload("res://core/profile.gd")
const League=Profile.Unlocks
const Fleet=Profile.Fleet
const Cup=Profile.Cup
const Course=preload("res://race/course.gd")
const Driver=preload("res://race/driver.gd")
const Prizes=preload("res://core/prizes.gd")
const Progress=Profile.TourProgress
var checks:=0
var failures:=0


func expect(ok:bool,what:String) -> void:
	checks+=1
	if ok:return
	if failures<20:push_error(what)
	failures+=1


func reset() -> void:
	Profile.testing=true
	Profile.loaded=true
	Profile.mode=Profile.QUICK
	Profile.players=1
	Profile.test_mode=false
	Profile.restore_progress(ConfigFile.new())
	Profile.settings.laps=3
	Profile.laps=3
	Profile.difficulty=0


func _initialize() -> void:
	run.call_deferred()


func all_venues() -> void:
	for id in [1,13,19,63]:Progress.stamp(Profile.records,id,1)
	Progress.stamp(Profile.records,44,Progress.FINISH,410.)
	for src in [1,5]:Profile.records.set_value("series",Profile.cup(src).score_key(0)+"_rank",1)
	expect(Profile.tour_progress().open_cups==9,"six qualifications in test fixture")


func catalogue() -> void:
	var teams:=[]
	var events:={}
	var counts:=[0,0,0,0]
	var specific:=0
	var all_models:=[]
	for row in League.PATHS:all_models.append_array(row)
	for id in Fleet.ORDER:
		var team:int=Fleet.DIVISION[id]
		var first:=not teams.has(team)
		if first:teams.append(team)
		expect(Profile.licensed(id)==first and (not first or League.STARTERS[team]==id),"captain %d"%id)
		expect(League.TASKS.has(id)!=first and all_models.count(id)==int(not first),"exactly one task %d"%id)
		if first:continue
		var job:Dictionary=League.TASKS[id]
		counts[job.kind]+=1
		var line:=League.goal(id)
		expect(line.ends_with(".") and RegEx.create_from_string("[0-9][.][0-9]").sub(line,"",true).count(".")==1 and line.length()<=165 and not line.contains("•") and not line.contains(" / "),"one short sentence "+line)
		expect(Profile.license_note(id)==League.goal(id,Profile.garage_view(),Profile.settings.laps!=3) and line.contains(League.venue(id)),"visible requirement")
		if job.has("driver"):
			specific+=1
			expect(job.driver!=id and League.tier(job.driver)<League.tier(id),"earlier required car")
			expect(line.contains("in the "+Fleet.NAMES[job.driver]+" ("+Fleet.TEAMS[job.driver]+")"),"identifies car and garage team")
		if job.kind==League.SCHOOL:continue
		var location:int=job.get("track",job.get("series",-1))
		var key:=Vector2i(job.kind,location)
		expect(not events.has(key) and League.event_for(location,job.kind)==id,"unique event")
		events[key]=id
		expect(League.required_cup(id)>=0,"active venue")
		if League.tier(id)==3:
			expect(job.kind==League.CLOCK and job.has("skill") or job.get("level",0)==2 and job.place<=2,"advanced result")
	expect(specific==8 and teams.size()==5 and counts==[19,6,5,2],"5 starters, 8 named cars and 24 open choices")
	expect(not Profile.licensed(37) and not Profile.licensed(-1) and not Profile.can_attempt(999),"unknown model")


func school() -> void:
	var d:=Driver.new(Course.new(0),0,1,true,true)
	d.rings=10
	d.boost_jump=true
	d.clean_drift=.46
	d.tricks=1
	d.combos=1
	expect(not Profile.complete_lesson(d,30.),"free race does not certify training")
	Profile.mode=Profile.SCHOOL
	var initial:=Prizes.new()
	for index in [4,3,2,1]:
		Profile.lesson=index
		expect(Profile.complete_lesson(d,45.) and initial.changes().is_empty(),"lesson 1 required for either reward")
	expect(Profile.next_lesson()==0,"circle back to the missing lesson")
	Profile.lesson=0
	d.rings=9
	expect(not Profile.complete_lesson(d,50.),"ten rings required")
	d.rings=10
	expect(not Profile.complete_lesson(d,120.1) and not Profile.complete_lesson(d,INF),"school time limit")
	d.model=32
	expect(not Profile.complete_lesson(d,34.),"no loan car")
	d.model=1
	expect(Profile.complete_lesson(d,120.) and Profile.next_lesson()==-1,"last missing lesson exactly on the deadline")
	expect(initial.changes()==[{kind="car",id=32},{kind="car",id=3}],"two distinct rewards on a single result")
	var after:=Prizes.new()
	expect(Profile.complete_lesson(d,20.) and after.changes().is_empty(),"no duplicate prizes for repeats")
	reset()


func skill_boundary(job:Dictionary,d:Driver,context:String) -> void:
	if not job.has("skill"):return
	match job.skill:
		"ranges":
			for flag in [0,1,2]:
				d.safe_ranges=flag
				expect(not League.reached(job,d),context+" both distances")
			d.safe_ranges=3
		"clean_jumps":
			d.safe_ranges=0
			expect(not League.reached(job,d),context+" cannot skip every ramp")
			d.safe_ranges=1
			d.missed_jumps=1
			expect(not League.reached(job,d),context+" missed landing")
			d.missed_jumps=0
			d.failed_landings=1
			expect(not League.reached(job,d),context+" crash")
			d.failed_landings=0
		_:
			var margin:Variant=.001 if d.get(job.skill) is float else 1
			d.set(job.skill,job.value-margin)
			expect(not League.reached(job,d),context+" below threshold")
			d.set(job.skill,job.value)
	expect(League.reached(job,d),context+" at threshold")


func boundary(id:int,d:Driver) -> void:
	reset()
	all_venues()
	var job:Dictionary=League.TASKS[id]
	var context:String=Fleet.NAMES[id]+" / "
	var level:int=job.get("level",0)
	var series:int=job.get("series",-1)
	var place:int=job.get("place",1)
	var model:int=job.get("driver",0)
	Profile.mode=[Profile.QUICK,Profile.TRIAL,Profile.CUP][job.kind]
	Profile.track=job.get("track",0)
	if series>=0:Profile.select_cup(series)
	Profile.cars[0]=model
	Profile.difficulty=level
	d.model=model
	d.rank=place
	d.finish=job.get("limit",132.)
	skill_boundary(job,d,context)
	if job.has("driver"):
		expect(not Profile.can_attempt(id) and Profile.active_prize()<0,context+" required car locked")
		expect(Profile.result_task(d,place,series)==-1,context+" no unearned selection")
		Profile.records.set_value("unlocks","car%d"%model,true)
		d.model=0
		expect(Profile.result_task(d,place,series)==-1,context+" wrong actual car")
	# Check both the pre-race hint and the result, including models that
	# share a body or team with the required car. Availability is tested
	# separately above, here each car is considered available.
	for choice in Fleet.NAMES.size():
		d.model=choice
		for difficulty in 3:
			var allowed:bool=(not job.has("driver") or choice==model) and difficulty>=level
			var label:=context+str(Fleet.NAMES[choice])+" @ "+str(difficulty)
			expect(League.matches(id,choice,difficulty,3)==allowed,label+" preview")
			expect(League.eligible(id,d,difficulty,3,place)==allowed,label+" finish")
	d.model=model
	expect(Profile.can_attempt(id) and Profile.active_prize()==id,context+" appears before start")
	for laps in [1,2,4,5]:
		expect(not League.eligible(id,d,level,laps,place),context+" laps")
	if job.kind==League.CLOCK:
		d.finish=job.limit+.001
		expect(not League.eligible(id,d,level,3,place),context+" one ms too late")
		d.finish=job.limit
	else:
		for rank in range(0,8):
			expect(League.eligible(id,d,level,3,rank)==(rank>=1 and rank<=place),context+" placing "+str(rank))
	if series>=0:expect(Profile.result_task(d,place)==-1,context+" single stage insufficient")
	d.slot=1
	expect(Profile.result_task(d,place,series)==-1,context+" not the profile holder")
	d.slot=0
	d.human=false
	expect(Profile.result_task(d,place,series)==-1,context+" no CPU")
	d.human=true
	for time in [INF,NAN,0.,-1.]:
		d.finish=time
		expect(Profile.result_task(d,place,series)==-1,context+" invalid time")
	d.finish=job.get("limit",132.)
	for mode in [Profile.QUICK,Profile.TRIAL,Profile.CUP,Profile.SCHOOL,Profile.MULTI,Profile.MULTI_TRIAL,Profile.MULTI_CUP]:
		Profile.mode=mode
		var kind: int=[League.RUN,League.CLOCK,League.SERIES,League.RUN,League.SCHOOL,League.CLOCK,League.SERIES][mode]
		expect((Profile.reward_at(Profile.track,series)==id)==(kind==job.kind),context+" mode")
	for split in [false,true]:
		Profile.mode=([Profile.MULTI,Profile.MULTI_TRIAL,Profile.MULTI_CUP] if split else [Profile.QUICK,Profile.TRIAL,Profile.CUP])[job.kind]
		Profile.players=2 if split else 1
		if series>=0:Profile.select_cup(series)
		var before:=Prizes.new()
		expect(Profile.result_task(d,place,series)==id,context+" correct result")
		expect(before.changes()==[{kind="car",id=id}],context+" exactly one reward")
		expect(Profile.earned(id) and Profile.active_prize()<0 and Profile.result_task(d,place,series)==-1,context+" replay")
		if not split:Profile.records.erase_section_key("unlocks","car%d"%id)


func paints(d:Driver) -> void:
	reset()
	var fresh:=Profile.tour_progress()
	all_venues()
	var names:={}
	var tracks:={}
	var prints:={}
	expect(League.DESIGN_TASKS.size()==Fleet.NAMES.size(),"fleet size")
	for car in Fleet.NAMES.size():
		if not Profile.licensed(car):Profile.records.set_value("unlocks","car%d"%car,true)
		expect(League.DESIGN_TASKS[car].size()==4 and Profile.Designs.Art.PRINTS[car].size()==4,"four styles")
		expect(Profile.paint_count(car)==0 and Profile.paint_open(car,0),"only original at first")
		var venues:={}
		for id in [4,2,3,1]:
			var job:Dictionary=League.DESIGN_TASKS[car][id-1]
			var title:=Profile.Designs.title(car,id)
			var path:=Profile.Designs.pattern(car,id)
			var line:=League.paint_hint(car,id)
			expect(not names.has(title) and title.length()<19,"unique title "+title)
			if id!=1:
				expect(not prints.has(path) and ResourceLoader.exists(path),"printed vinyl "+path)
				expect(ResourceLoader.exists(path.get_base_dir()+"/chips/"+path.get_file()),"dashboard sample "+path)
				prints[path]=true
			else:
				expect(not Profile.Designs.modified(id) and Profile.Designs.primary(car,id)!=Fleet.COLORS[car],"factory colour")
			expect(RegEx.create_from_string("[0-9][.][0-9]").sub(line,"",true).count(".")==1 and line.contains(League.car_name(car)) and line.contains(Course.ALL_NAMES[job.track]),"single named objective "+line)
			expect(not venues.has(job.track) and job.track in Course.Tour.ACTIVE and (id!=1 or fresh.can_visit(job.track)),"separate active venues, first always reachable")
			names[title]=true
			venues[job.track]=true
			tracks[job.track]=true
			Profile.track=job.track
			Profile.difficulty=job.get("level",0)
			Profile.cars[0]=car
			d.model=car
			d.slot=0
			d.finish=133.
			d.human=true
			d.rank=job.get("place",1)
			skill_boundary(job,d,title)
			for mode in [Profile.QUICK,Profile.TRIAL,Profile.MULTI,Profile.MULTI_TRIAL,Profile.CUP,Profile.MULTI_CUP,Profile.SCHOOL]:
				if mode in ([Profile.QUICK,Profile.MULTI] if job.kind==League.RUN else [Profile.TRIAL,Profile.MULTI_TRIAL]):continue
				Profile.mode=mode
				expect(not Profile.award_paint(d),"wrong mode")
			Profile.mode=Profile.QUICK if job.kind==League.RUN else Profile.TRIAL
			if job.kind==League.RUN:
				d.rank+=1
				expect(not Profile.award_paint(d),"placement")
				d.rank-=1
				if job.level>0:
					Profile.difficulty-=1
					expect(not Profile.award_paint(d),"difficulty")
					Profile.difficulty+=1
			for laps in [1,2,4,5]:
				Profile.laps=laps
				expect(not Profile.award_paint(d),"wrong lap count")
			Profile.laps=3
			for t in [0.,INF,NAN,-1.]:
				d.finish=t
				expect(not Profile.award_paint(d),"finish required")
			d.finish=133.
			d.human=false
			expect(not Profile.award_paint(d),"no AI awards")
			d.human=true
			d.model=(car+1)%Fleet.NAMES.size()
			expect(not Profile.award_paint(d),"wrong vehicle")
			d.model=car
			if car%2:
				Profile.mode=Profile.MULTI if job.kind==League.RUN else Profile.MULTI_TRIAL
				d.slot=1
				Profile.cars[1]=car
				expect(not Profile.award_paint(d),"seat not yet joined")
				Profile.players=2
			var before:=Prizes.new()
			expect(Profile.award_paint(d) and not Profile.award_paint(d),"independent, once "+title)
			expect(before.changes()==[{kind="paint",id=id,model=car}],"specific design "+title)
			expect(Profile.paint_count(car)==venues.size() and Profile.paint_open(car,id),"exactly one edition earned")
			if car+1<Fleet.NAMES.size():expect(not Profile.paint_open(car+1,id),"no shared slot unlock")
			Profile.players=1
	expect(names.size()==148 and prints.size()==111 and tracks.size()==56,"complete set")
	expect(not Profile.paint_open(37,1) and not Profile.paint_open(0,5) and not Profile.paint_open(0,-1),"invalid slot blocked")
	expect(Profile.save_progress() and Profile.set_test_mode(true),"separate save")
	for car in Fleet.NAMES.size():
		expect(Profile.paint_count(car)==4,"test access")
	expect(Profile.set_test_mode(false),"return to normal")
	for car in Fleet.NAMES.size():
		expect(Profile.paint_count(car)==4,"normal design collection persisted")


func remaining_goals() -> void:
	var road:=Course.new(0)
	for id in League.TASKS:
		var job:Dictionary=League.TASKS[id]
		if League.school(id):continue
		var d:=Driver.new(road,0,0,true,true)
		var line:=League.progress(id,d,5)
		expect(line.ends_with(".") and not line.contains("•") and not line.contains("/"),"single live requirement "+line)
		if job.has("limit"):expect(line.contains(League.clock(job.limit)),"live deadline")
		if not job.has("skill"):continue
		match job.skill:
			"combo_chain":
				d.combo_chain=2
				d.sequence.streak=2
				expect(League.progress(id,d).contains("next combo"),"one more in streak")
				d.sequence.streak=0
				expect(League.progress(id,d).contains("3 combos in a row"),"restart streak")
				d.combo_chain=3
			"clean_jumps":
				d.failed_landings=1
				expect(League.progress(id,d).contains("again"),"cannot undo a missed landing")
				continue
			"ranges":
				d.safe_ranges=1
				expect(League.progress(id,d).contains("short jump"),"missing short jump")
				d.safe_ranges=2
				expect(League.progress(id,d).contains("long jump"),"missing long jump")
				d.safe_ranges=3
			_:
				if job.skill=="rings":
					d.rings=job.value-1
					expect(League.progress(id,d).contains("one more ring"),"last ring")
				if job.skill=="wall_time":
					d.wall_time=job.value-.04
					expect(League.progress(id,d).contains("0.1 s"),"round outstanding time up")
				d.set(job.skill,job.value)
		var finish:=League.progress(id,d)
		expect(finish!=line and not finish.contains("more "),"only final condition "+finish)
		if job.get("place",0)==1:expect(finish=="Win the race.","only win remains")


func run() -> void:
	reset()
	catalogue()
	remaining_goals()
	school()
	var d:=Driver.new(Course.new(0),0,0,true,true)
	for id in League.TASKS:
		if not League.school(id):boundary(id,d)
	paints(d)
	print("LICENCES 5 starters, 32 awards, 8 named cars, 148 designs, ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
