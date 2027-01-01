extends SceneTree
## Exercise all 36 simultaneous seasons through the production save path.
## No user preferences or game saves are opened.
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Cup = preload("res://core/cup.gd")
var checks := 0
var failures := 0


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if failures<8: push_error(reason)
	failures+=1


func seats(count: int) -> void:
	Profile.mode=Profile.CUP if count==1 else Profile.MULTI_CUP
	Profile.players=count


func reload_data() -> void:
	Profile.testing=false
	Profile.save()
	expect(not Profile.save_error,"write isolated profile")
	Profile.records=ConfigFile.new()
	Profile.selected_series.fill(0)
	Profile.cups.clear()
	Profile.medals.fill(0)
	Profile.loaded=false
	Profile.read_profile()
	Profile.testing=true


func _initialize() -> void:
	Profile.storage="user://qa-series-%d-%d/"%[OS.get_process_id(),Time.get_ticks_msec()]
	if DirAccess.make_dir_recursive_absolute(Profile.storage)!=OK:
		quit(1)
		return
	Profile.loaded=true
	Profile.testing=true
	var stage_by_grid := {}
	var active := {}
	var keys := {}
	for series in Cup.NAMES.size():
		for count in range(1,5):
			seats(count)
			Profile.select_cup(series)
			var cup := Profile.cup()
			expect(not stage_by_grid.has(cup.section),"different save slots")
			for difficulty in 3:
				var key := cup.score_key(difficulty)
				expect(not keys.has(key),"different best score keys")
				keys[key]=true
			var n := series*4+count
			Profile.difficulty=n%3
			for i in count:
				Profile.cars[i]=Profile.CAPTAINS[(i+n)%Profile.CAPTAINS.size()]
			Profile.start_cup()
			cup.stage=1+(n*5+series)%(cup.length-1)
			for i in 6: cup.points[i]=cup.stage*Cup.AWARDS[(i+n)%6]
			stage_by_grid[cup.section]=[cup.track_id(),cup.points.duplicate(),cup.difficulty,cup.cars.slice(0,count),cup.opponents.duplicate()]
	for count in range(1,5):
		seats(count)
		Profile.select_cup((count*2)%9)
		active[count]=Profile.cup().section
	var families := [[1,3],[7,12],[9,13],[8,11],[6,14],[2,4],[5,10],[0]]
	var played := {}
	var finals := {}
	var world_ids := {}
	Profile.mode=Profile.QUICK
	for i in Course.Tour.ACTIVE.size():
		var id: int = Course.Tour.ACTIVE[i]
		expect(not world_ids.has(id),"unique world entry")
		world_ids[id]=true
		var family:int=Course.Tour.FAMILY[Course.Tour.world(id)]
		expect(Course.Tour.world(id) in families[family],"art and music family")
		if i%Course.Tour.COUNT==0: played.clear()
		expect(not played.has(family),"seven distinct landscapes")
		played[family]=true
		if i%Course.Tour.COUNT==Course.Tour.COUNT-1:
			expect(not finals.has(family) and id==Course.Tour.FINALS[1+i/Course.Tour.COUNT],"different finale in every cup")
			finals[family]=true
		Profile.track=id
		Profile.track_row=i+15
		expect(Profile.race_number()==i%Course.Tour.COUNT+1,"mixed cup preview number")
		if id<15:
			Profile.track_row=Cup.CALENDAR.find(id)
			expect(Profile.race_number()==Profile.track_row+1,"classic preview number")
	for id in 15: expect(world_ids.has(id),"includes each original")
	expect(world_ids.size()==56,"no repeats across cups")
	# Also stress the reserved track slots in this new save.
	for id in Course.Tour.TOTAL:
		expect(Course.ALL_NAMES.find(Course.ALL_NAMES[id])==id,"unique selector name")
		expect(Course.ALL_KEYS.find(Course.ALL_KEYS[id])==id,"unique ghost and texture key")
		var bits := Profile.collected(id)
		bits[id]=1
		expect(Profile.register_rings(id,bits)==1,"one separate ring position")
		Profile.medals[id]=1+id%3
	reload_data()
	for count in range(1,5):
		seats(count)
		expect(Profile.last_cup().section==active[count],"resume correct series")
		for series in Cup.NAMES.size():
			Profile.select_cup(series)
			Profile.prepare()
			var cup := Profile.cup()
			var row: Array=stage_by_grid[cup.section]
			expect(Profile.track==row[0] and cup.points==row[1],"resume track and points")
			expect(Profile.difficulty==row[2] and Profile.cars.slice(0,count)==row[3],"recover grid")
			expect(cup.opponents==row[4] and cup.opponents.size()==6-count,"AI roster")
	# Reset just one four-player tour. The other 35 must survive a second save.
	seats(4)
	Profile.select_cup(7)
	var cleared := Profile.cup().section
	Profile.start_cup()
	reload_data()
	for cup in Profile.cups:
		if cup.section==cleared:
			expect(not cup.stage and not cup.points.max(),"one reset")
		else:
			var row: Array=stage_by_grid[cup.section]
			expect(cup.track_id()==row[0] and cup.points==row[1],"other cups survive")
	for id in Course.Tour.TOTAL:
		var bits := Profile.collected(id)
		expect(bits[id] and bits.count(1)==1 and Profile.medals[id]==1+id%3,"independent rings and medal")
	var file := Profile.storage.path_join(Profile.FILE)
	expect(DirAccess.remove_absolute(file)==OK,"remove test profile")
	expect(DirAccess.remove_absolute(Profile.storage.path_join(Profile.OPTIONS))==OK,"remove test settings")
	expect(DirAccess.remove_absolute(Profile.storage)==OK,"remove test directory")
	print("SEASONS ",stage_by_grid.size()," grids, ",keys.size()," score keys, ",checks," checks, ",failures," failures")
	quit(int(failures>0))
