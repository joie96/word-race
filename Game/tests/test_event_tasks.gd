extends SceneTree
## Every hint must correspond to a real unclaimed unlock. Exercising
## eligibility here does not replace the result and save/load scenarios.
const P = preload("res://core/profile.gd")
const Rules = P.Unlocks
const Tasks = preload("res://core/event_tasks.gd")
const UI = preload("res://ui/style.gd")
var failures := 0
var checks := 0
var longest := ""


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if failures<10: push_error(reason)
	failures+=1


func open_tracks() -> void:
	P.records = ConfigFile.new()
	for id in P.Course.Tour.ACTIVE: P.TourProgress.stamp(P.records,id,1)
	P.TourProgress.stamp(P.records,44,P.TourProgress.FINISH,410.)
	for source in [1,5]: P.records.set_value("series",P.cup(source).score_key(0)+"_rank",1)


func find(rows: Array[Tasks.Task],kind: int,id: int) -> Tasks.Task:
	for row in rows:
		if row.kind==kind and row.id==id:
			expect(row.goal.ends_with(".") and not row.name.is_empty(),"named reward and sentence")
			if row.goal.length()>longest.length(): longest=row.goal
			var width:=UI.face().get_string_size(row.goal,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
			expect(width<610.,"readable goal "+row.goal)
			return row
	return null


func cars() -> void:
	P.players = 1
	P.laps = 3
	for id: int in Rules.TASKS:
		var job: Dictionary = Rules.TASKS[id]
		P.records.set_value("unlocks","car%d"%id,false)
		P.mode = [P.QUICK,P.TRIAL,P.CUP,P.SCHOOL][job.kind]
		P.difficulty = job.get("level",0)
		P.cars[0] = job.get("driver",0)
		if job.has("driver"): P.records.set_value("unlocks","car%d"%job.driver,true)
		if job.kind==Rules.SERIES:
			P.select_cup(job.series)
			var grid:=P.cup()
			grid.begin(P.cars,P.paints,P.difficulty)
			P.track = grid.track_id()
			# The previous selected car is irrelevant until after the garage.
			P.cars[0] = 0
			for level in 3:
				var entry:=find(Tasks.cup_setup(grid,level),Tasks.CAR,id)
				expect((entry!=null)==(level>=job.level),"cup level "+str(id))
				if entry and job.has("driver"): expect(entry.goal.contains(Rules.car_name(job.driver)),"required car")
			P.cars[0] = grid.cars[0]
		elif job.kind==Rules.SCHOOL:
			P.lesson = job.lessons-1
			P.certificates = 0
			expect(find(Tasks.intro(),Tasks.CAR,id)==null,"no premature lesson reward")
			P.certificates = (1<<P.lesson)-1
		else: P.track = job.track
		var reward := find(Tasks.intro(),Tasks.CAR,id)
		expect(reward!=null and reward.seats==1,"missing car "+str(id))
		if job.kind!=Rules.SCHOOL:
			P.laps = 2
			expect(find(Tasks.intro(),Tasks.CAR,id)==null,"wrong laps")
			P.laps = 3
		if job.has("driver"):
			P.cars[0] = 0
			expect(find(Tasks.intro(),Tasks.CAR,id)==null,"wrong driver")
			P.cars[0] = job.driver
		if P.difficulty>0:
			P.difficulty-=1
			expect(find(Tasks.intro(),Tasks.CAR,id)==null,"too easy")
			P.difficulty+=1
		P.records.set_value("unlocks","car%d"%id,true)
		expect(find(Tasks.intro(),Tasks.CAR,id)==null,"earned car hidden")


func designs() -> void:
	P.players = 4
	for model in P.Fleet.NAMES.size():
		P.cars = [(model+1)%37,model,(model+2)%37,model]
		for id in range(1,P.Designs.COUNT):
			var job: Dictionary = Rules.DESIGN_TASKS[model][id-1]
			P.mode = P.MULTI if job.kind==Rules.RUN else P.MULTI_TRIAL
			P.track = job.track
			P.laps = 3
			P.difficulty = job.get("level",0)
			var rows := Tasks.intro().filter(func(row): return row.kind==Tasks.DESIGN and row.model==model)
			expect(rows.size()==1,"unique design for shared car "+str(model))
			var row := find(rows,Tasks.DESIGN,id)
			expect(row and row.owners()=="P2 / P4" and row.name==P.Designs.title(model,id),"both drivers")
			if row:
				var name_w := UI.face(true).get_string_size(row.name.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
				var car_w := UI.face().get_string_size("for "+str(P.Fleet.NAMES[model]),HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
				expect(name_w+car_w<412.,"space for both names and seat labels")
			if P.difficulty>0:
				P.difficulty-=1
				expect(Tasks.intro().all(func(it): return it.model!=model),"wrong design level")
				P.difficulty+=1
			P.laps = 1
			expect(Tasks.intro().all(func(it): return it.model!=model),"wrong design distance")
			P.laps = 3
			P.records.set_value("designs","car%d"%model,1<<(id-1))
			expect(Tasks.intro().all(func(it): return it.model!=model),"earned design")
			P.records.set_value("designs","car%d"%model,0)


func cups() -> void:
	P.records = ConfigFile.new()
	P.players = 1
	P.cars = [0,1,16,22]
	P.laps = 3
	P.difficulty = 0
	P.mode = P.CUP
	P.select_cup(1)
	var grid := P.cup()
	grid.begin(P.cars,P.paints,0)
	P.track = grid.event(0)
	var roles := Tasks.cup_setup(grid,0)
	expect(find(roles,Tasks.CAR,5)!=null and find(roles,Tasks.CUP,7)!=null and find(roles,Tasks.CUP,2)!=null,"Sky to Sea")
	expect(find(Tasks.intro(),Tasks.CAR,6)==null,"no quick-race car in a cup")
	P.TourProgress.stamp(P.records,P.track,4)
	expect(find(Tasks.intro(),Tasks.CUP,2)==null,"already counts")
	P.TourProgress.stamp(P.records,0,3)
	P.track = grid.event(1)
	expect(find(Tasks.intro(),Tasks.CUP,2).goal=="Finish this track.","last new track")
	grid.stage = grid.length-1
	P.track = grid.track_id()
	grid.points = [10,37,35,34,11,8]
	expect(find(Tasks.intro(),Tasks.CAR,5)==null,"out of podium contention")
	expect(find(Tasks.intro(),Tasks.CUP,7)!=null,"can still complete series")
	P.select_cup(3)
	grid = P.cup()
	grid.begin(P.cars,P.paints,0)
	expect(find(Tasks.cup_setup(grid,0),Tasks.CUP,6)!=null,"named race from the selected calendar")
	P.track = 19
	expect(find(Tasks.intro(),Tasks.CUP,6)!=null,"Cloud Crossing in a cup")
	P.mode = P.TRIAL
	expect(find(Tasks.intro(),Tasks.CUP,6)==null,"cannot secure a podium in a time trial")
	P.TourProgress.stamp(P.records,19,3)
	P.track = 44
	expect(find(Tasks.intro(),Tasks.CUP,5)!=null,"time trial cup")
	P.mode = P.QUICK
	expect(find(Tasks.intro(),Tasks.CUP,5)==null,"time goal excluded from racing")
	P.test_mode = true
	expect(Tasks.intro().is_empty() and Tasks.cup_setup(grid,2).is_empty(),"everything already open")


func _initialize() -> void:
	P.testing = true
	P.loaded = true
	open_tracks()
	cars()
	designs()
	cups()
	print("Task previews for 32 cars, 148 designs and cups, ",checks," checks, ",failures," failures. Longest: ",longest)
	quit(int(failures>0))
