extends SceneTree
## Public menus unlock complete calendars only. Campaign tasks respect the same gates.
const Profile = preload("res://core/profile.gd")
const Progress = Profile.TourProgress
const Tour = Progress.Tour
var failures := 0
var checks := 0


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if failures<10: push_error(reason)
	failures+=1


func human(place: int,finish := 137.) -> Dictionary:
	return {"rank":place,"finish":finish,"human":true}


func blank(mode := Profile.QUICK) -> void:
	Profile.records=ConfigFile.new()
	Profile.mode=mode
	Profile.laps=3
	Profile.medals.fill(0)


# Count reachable IDs, not catalogue rows. All races in an unlocked cup,
# including its finale and all shared routes, must be valid from day one.
func verify(expected_cups: int,expected_tracks: int) -> void:
	var p:=Profile.tour_progress()
	expect(p.open_cups==expected_cups,"open cups "+str(expected_cups))
	var ids:={}
	for cup in 9:
		var allowed:=p.can_enter(cup)
		var total:=15 if not cup else 7
		expect(Progress.length(cup)==total,"calendar length")
		expect(not p.can_pick(cup,-1) and not p.can_pick(cup,total),"invalid position")
		for pos in total:
			var id:=Progress.course(cup,pos)
			expect(p.can_pick(cup,pos)==allowed,"whole cup or nothing")
			if allowed: ids[id]=true
	expect(ids.size()==expected_tracks and p.open_tracks==ids.size(),"count distinct roads only")
	expect(not p.can_pick(-1,4) and not p.can_pick(9,0),"invalid cup")


func thresholds() -> void:
	blank(Profile.TRIAL)
	verify(3,25)
	for series in Tour.CUPS.size():
		expect(Profile.tour_progress().can_enter(series)==(series in [0,1,3]),"classic, rookie, wildcard")
	expect(Profile.last_world()==0 and Profile.last_route(8)==-1,"fresh profile")
	expect(Profile.select_route(1,6) and Profile.last_route(1)==6,"open final stage")
	var old:=Profile.track_row
	expect(not Profile.select_route(6,0) and not Profile.select_route(1,7),"reject closed and invalid")
	expect(Profile.track_row==old and Profile.last_world()==1,"rejected choice unchanged")
	for id in [1,1,2,2]:
		expect(Profile.tour_result(id,[human(1)]).is_empty(),"shared tracks count once")
	expect(Profile.tour_progress().finished.size()==2,"distinct visits")
	expect(Profile.tour_result(44,[human(1)]).is_empty(),"cannot qualify on locked course")
	expect(Profile.tour_result(19,[human(1)])==PackedStringArray([Tour.CUPS[2]]),"three visits")
	verify(4,30)
	expect(Profile.tour_progress().finished[19]==Progress.FINISH,"no rank from time trial")
	Profile.mode=Profile.QUICK
	expect(Profile.tour_result(19,[human(4)]).is_empty(),"fourth misses podium")
	expect(Profile.tour_result(19,[human(3)])==PackedStringArray([Tour.CUPS[6]]),"third is enough")
	expect(Profile.tour_result(19,[human(1)]).is_empty(),"cup awarded just once")
	verify(5,35)
	finish_cup(1,6,7)
	verify(6,40)
	expect(Profile.tour_result(63,[human(2)]).is_empty(),"second misses the win")
	expect(Profile.tour_result(63,[human(1)])==PackedStringArray([Tour.CUPS[4]]),"Thunder Falls win")
	verify(7,46)
	expect(Profile.tour_result(44,[human(1,240.)]).is_empty(),"race time does not equal a trial")
	Profile.mode=Profile.TRIAL
	Profile.laps=1
	expect(Profile.tour_result(44,[human(1,125.)]).is_empty(),"one lap is not a three-lap trial")
	Profile.laps=3
	expect(Profile.tour_result(44,[human(1,465.001)]).is_empty(),"one ms too late")
	expect(Profile.tour_result(44,[human(1,465.)])==PackedStringArray([Tour.CUPS[5]]),"exact cutoff")
	expect(Profile.tour_result(44,[human(1,500.)]).is_empty(),"a slower retry cannot close the cup")
	verify(8,51)
	finish_cup(5,3,8)
	verify(9,56)
	for series in Tour.CUPS.size():
		expect(Profile.select_route(series,Progress.length(series)-1),"immediate access to last stage")


func finish_cup(source:int,place:int,target:int) -> void:
	var board:=Profile.Cup.new(2,source)
	var before:=preload("res://core/prizes.gd").new()
	board.stage=board.length-1
	board.points[0]=58
	board.finish(Profile.records,0,1)
	expect(before.changes().is_empty(),"no premature cup on stage win")
	if place<6:
		board.stage=board.length
		board.finish(Profile.records,2,place+1)
		expect(before.changes().is_empty(),"missed cup podium")
	board.stage=board.length
	board.finish(Profile.records,2,place)
	expect(before.changes()==[{kind="cup",id=target}],"cup finish and exactly one unlock")


func shortcuts() -> void:
	blank()
	var ai:={"human":false,"finish":110.,"rank":1}
	expect(Profile.tour_result(19,[ai,human(2,0.),human(3,-1.),human(5,INF)]).is_empty(),"DNFs and rivals")
	expect(Profile.tour_progress().finished.is_empty(),"no score for a nonfinish")
	expect(Profile.tour_result(19,[ai,human(5),human(2)])==PackedStringArray([Tour.CUPS[6]]),"guest podium")
	blank(Profile.SCHOOL)
	expect(Profile.tour_result(0,[human(1)]).is_empty() and Profile.tour_progress().finished.is_empty(),"lessons excluded")
	blank()
	for id in [1,2]:Profile.tour_result(id,[human(5)])
	var view:=Profile.tour_progress()
	expect(not view.can_enter(2) and not view.can_enter(6),"two cups still locked")
	expect(not Profile.can_attempt(15),"Absolute Zero inaccessible")
	expect(Profile.tour_result(19,[human(1)])==PackedStringArray([Tour.CUPS[2],Tour.CUPS[6]]),"two distinct cups from a single finish")
	expect(Profile.can_attempt(15) and Profile.tour_progress().can_enter(6),"two new venues")
	expect(Profile.tour_result(19,[human(1)]).is_empty(),"no repeat reward")
	blank()
	for id in Tour.TOTAL:
		if id not in Tour.ACTIVE:Progress.stamp(Profile.records,id,1)
	expect(Profile.tour_progress().finished.is_empty(),"archived circuits")
	for id in Tour.CLASSIC:Profile.tour_result(id,[human(1)])
	expect(Profile.tour_progress().open_cups==4,"no substitute for a named cup qualifier")
	Profile.mode=Profile.MULTI_TRIAL
	expect(Profile.tour_result(44,[human(1,468.),human(2,420.)])==PackedStringArray([Tour.CUPS[5]]),"best valid guest time")
	blank()
	for id in [32,3,6,14]:
		Profile.records.set_value("unlocks","car%d"%id,true)
	expect(not Profile.can_attempt(15) and not Profile.select_route(2,6),"events respect the course lock")
	for id in [1,2,3]:Progress.stamp(Profile.records,id,4)
	expect(Profile.can_attempt(15) and Profile.select_route(2,6) and Profile.track==44,"time trial opens together with its venue")


func read_disk() -> void:
	Profile.records=ConfigFile.new()
	Profile.cups.clear()
	Profile.medals.fill(0)
	Profile.loaded=false
	Profile.read_profile()
	Profile.testing=true


func version_boundary() -> void:
	blank()
	Profile.storage="user://qa-calendar-%d-%d/"%[OS.get_process_id(),Time.get_ticks_msec()]
	expect(DirAccess.make_dir_recursive_absolute(Profile.storage)==OK,"open isolated directory")
	var old:=ConfigFile.new()
	old.set_value("cup","medal6",1)
	old.set_value("circuit2_65","lap",32.)
	old.set_value("circuit2_76","rings",33)
	old.set_value("circuit2_75","trial",103.)
	old.set_value("series",Profile.Cup.new(2,8).score_key(2),41)
	old.set_value("tour","owned8",true)
	old.set_value("tour","place6",1)
	old.set_value("options","music",3)
	var before:=Profile.storage.path_join("world-race-v2.cfg")
	expect(old.save(before)==OK,"old profile")
	var source:=FileAccess.get_sha256(before)
	read_disk()
	var p:=Profile.tour_progress()
	expect(p.finished.is_empty() and not p.can_enter(8),"no inherited finishes or access")
	expect(Profile.best("lap",65)==0. and not Profile.medals[6] and not Profile.cup(8).best(Profile.records,2),"new career")
	expect(Profile.settings.music==3,"audio setting")
	for id in [1,2,19,63]:Progress.stamp(Profile.records,id,1)
	Progress.stamp(Profile.records,44,Progress.FINISH,444.)
	for series in [1,5]:Profile.records.set_value("series",Profile.Cup.new(1,series).score_key(0)+"_rank",1)
	p=Profile.tour_progress()
	expect(p.open_cups==9 and Profile.select_route(7,6),"current results open all cups")
	Profile.testing=false
	Profile.save()
	expect(not Profile.save_error,"round trip")
	read_disk()
	expect(Profile.last_world()==7 and Profile.last_route(7)==6,"last position persisted")
	expect(Profile.tour_progress().finished==p.finished and Profile.tour_progress().series_open==p.series_open,"same-version results")
	expect(FileAccess.get_sha256(before)==source,"previous profile is untouched")
	for fname in ["world-race-v2.cfg",Profile.FILE,Profile.OPTIONS]:
		expect(DirAccess.remove_absolute(Profile.storage.path_join(fname))==OK,"remove isolated file")
	expect(DirAccess.remove_absolute(Profile.storage)==OK,"clean isolated save")


func _initialize() -> void:
	Profile.testing=true
	Profile.loaded=true
	thresholds()
	shortcuts()
	version_boundary()
	print("TOUR PROGRESS ",checks," checks, ",failures," failures")
	quit(int(failures>0))
