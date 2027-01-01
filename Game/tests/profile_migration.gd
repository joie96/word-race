extends SceneTree
## Negative migration test. Two synthetic earlier editions have every prize
## and ongoing season. Neither can populate a freshly installed build.
const P=preload("res://core/profile.gd")
const Tour=P.Course.Tour
var failures:=0
var checks:=0

func expect(ok: bool,msg: String) -> void:
	checks+=1
	if not ok:
		if failures<10:push_error(msg)
		failures+=1


func power_profile(path: String) -> String:
	var data:=ConfigFile.new()
	data.set_value("profile","build","old")
	data.set_value("profile","test",0)
	data.set_value("session","test_build","old")
	data.set_value("options","music",7)
	data.set_value("options","vertical",1)
	data.set_value("garage","assist1",3)
	data.set_value("garage","car0",36)
	data.set_value("garage","paint0",15)
	data.set_value("academy","finished",31)
	data.set_value("cup","career",15)
	for slot in 4:
		for series in Tour.CUPS.size():
			var grid:=P.Cup.new(slot+1,series)
			data.set_value("series",grid.score_key(1)+"_won",true)
			data.set_value(grid.section,"stage",4)
			data.set_value(grid.section,"points0",22)
	for id in Tour.ACTIVE:
		data.set_value("cup","medal%d"%id,3)
		data.set_value("tour","place%d"%id,1)
		data.set_value("circuit2_%d"%id,"trial",41.)
		data.set_value(P.record_group(id),"trial",41.)
		var bits:=PackedByteArray()
		bits.resize(100)
		bits.fill(1)
		data.set_value("licences","rings%d"%id,bits)
	for car in P.Fleet.NAMES.size():data.set_value("unlocks","car%d"%car,true)
	expect(data.save(path)==OK,"fixture")
	return FileAccess.get_sha256(path)


func relaunch() -> void:
	P.loaded=false
	P.read_profile()
	expect(not P.save_error,"profile load")


func complete_set(on: bool) -> void:
	var progress:=P.tour_progress()
	expect(progress.open_cups==(9 if on else 3),"cup access")
	var unlocked:={}
	for series in Tour.CUPS.size():
		for slot in P.TourProgress.length(series):
			if progress.can_pick(series,slot):unlocked[P.TourProgress.course(series,slot)]=true
	expect(unlocked.size()==progress.open_tracks and (not on or unlocked.size()==56),"track access")
	for id in P.Fleet.NAMES.size():
		expect(P.licensed(id)==(on or id in P.CAPTAINS or P.earned(id)),"access to car %d"%id)
	expect(not P.licensed(-1) and not P.licensed(37),"roster bounds")


func numbered_previous_build(prior: String) -> void:
	# A later install finds shared options and an earlier numbered pair of
	# saves. Leaving Test enabled in that build must not unlock this one.
	var directory:=P.storage
	P.storage=directory.path_join("versioned")+"/"
	if DirAccess.make_dir_absolute(P.storage)!=OK:
		expect(false,"isolated numbered fixture")
		return
	var previous:={}
	for side in [false,true]:
		var name:="world-race-%s%s.cfg"%["test-" if side else "",prior]
		var path:=P.storage.path_join(name)
		power_profile(path)
		var data:=ConfigFile.new()
		expect(data.load(path)==OK,"fixture load")
		data.set_value("profile","build",prior)
		data.set_value("profile","test",int(side))
		expect(data.save(path)==OK,"fixture tag")
		previous[path]=FileAccess.get_sha256(path)
	var options:=P.storage.path_join(P.OPTIONS)
	var cfg:=ConfigFile.new()
	cfg.set_value("session","test_build",prior)
	cfg.set_value("options","music",9)
	cfg.set_value("garage","assist3",3)
	expect(cfg.save(options)==OK,"shared options")
	relaunch()
	expect(not P.test_mode and P.settings.music==9 and P.steering[3]==3,"old test switch ignored")
	for side in [false,true]:
		expect(P.set_test_mode(side),"new profile selection")
		complete_set(side)
		expect(P.paint_count(2)==(4 if side else 0) and not P.records.has_section("designs") and P.certificates==0 and not P.earned(36),"empty garage progress")
		expect(P.tour_progress().finished.is_empty() and not P.Unlocks.count(P.records),"empty tour and licences")
		for grid in P.cups:expect(grid.stage==0 and not grid.medal(P.records),"empty championships")
		for id in Tour.ACTIVE:
			expect(not P.best("trial",id) and not P.collected(id).count(1),"empty times and pickups")
		P.save()
		expect(not P.save_error,"current profile saved")
	relaunch()
	expect(P.test_mode,"remember test in this build")
	expect(P.set_test_mode(false),"return to fresh career")
	complete_set(false)
	for path: String in previous:
		expect(FileAccess.get_sha256(path)==previous[path],"numbered previous file untouched")
		expect(DirAccess.remove_absolute(path)==OK,"previous fixture removed")
	for path in [options,P.storage.path_join(P.FILE),P.storage.path_join(P.progress_name(true))]:
		expect(DirAccess.remove_absolute(path)==OK,"test fixture removed")
	expect(DirAccess.remove_absolute(P.storage)==OK,"empty numbered fixture directory")
	P.storage=directory


func _initialize() -> void:
	P.storage="user://qa-no-import-%d-%d/"%[OS.get_process_id(),Time.get_ticks_msec()]
	expect(DirAccess.make_dir_recursive_absolute(P.storage)==OK,"sandbox")
	var previous:={}
	for name in ["world-race-v1.cfg","world-race-v2.cfg","world-race-2.9.2.cfg","world-race-3.0.0.cfg"]:
		var path:=P.storage.path_join(name)
		previous[path]=power_profile(path)
	relaunch()
	expect(not P.test_mode and P.paint_count(2)==0 and P.certificates==0 and P.cars[0]==0 and not P.paints[0],"fresh career")
	expect(P.settings.music==7 and P.settings.vertical==1 and P.steering[1]==3,"preferences only")
	complete_set(false)
	for grid in P.cups:expect(not grid.stage and grid.medal(P.records)==0 and grid.points.max()==0,"no season")
	for id in Tour.ACTIVE:
		expect(not P.collected(id).count(1) and P.medals[id]==0 and not P.best("trial",id),"no records")
	expect(not P.tour_progress().finished and not P.Unlocks.count(P.records),"nothing imported")
	P.records.set_value("unlocks","car2",true)
	P.records.set_value("designs","car2",1)
	P.certificates=6
	P.cars[0]=2
	P.paints[0]=1
	P.track=1
	P.record("lap",42.1)
	P.cup(1).stage=3
	P.cup(1).points[0]=17
	P.cup(1).cars[0]=2
	P.selected_series[0]=1
	P.TourProgress.stamp(P.records,1,6)
	P.medals[3]=2
	P.cup(3).stage=4
	P.cup(3).points[0]=18
	P.save()
	var regular:=P.storage.path_join(P.FILE)
	var first:=FileAccess.get_sha256(regular)
	var ghost:=P.ghost_name(1)
	expect(P.set_test_mode(true) and P.test_mode,"enter")
	complete_set(true)
	expect(P.ghost_name(1)!=ghost and P.ghost_name(1).contains(P.VERSION),"ghost isolation")
	expect(not P.earned(36) and not P.earned(2) and P.cup(1).stage==0,"no fake licences or podiums")
	for id in P.Unlocks.TASKS:expect(P.can_attempt(id),"test tasks")
	for model in P.Fleet.NAMES.size():
		expect(P.paint_count(model)==4 and P.paint_open(model,4) and P.paint_open(model,1),"test-only access")
	P.paints[0]=4
	P.cars[0]=36
	P.cup(8).stage=6
	P.cup(8).points[0]=59
	P.cup(8).cars[0]=36
	P.selected_series[0]=8
	P.medals[3]=3
	P.settings.music=4
	P.steering[1]=0
	P.track=1
	P.record("lap",23.)
	for id in Tour.ACTIVE:P.TourProgress.stamp(P.records,id,1)
	P.records.set_value("unlocks","car36",true)
	P.save()
	expect(FileAccess.get_sha256(regular)==first,"regular file unchanged")
	relaunch()
	complete_set(true)
	expect(P.test_mode and P.cars[0]==36 and P.cup(8).stage==6 and P.cup(8).points[0]==59,"test grid resumed")
	expect(P.set_test_mode(false),"leave")
	for i in 2:
		complete_set(false)
		expect(not P.test_mode and P.paint_count(2)==1 and P.certificates==6 and P.licensed(2) and not P.licensed(36),"normal progress")
		expect(P.cars[0]==2 and P.paints[0]==1 and P.medals[3]==2 and P.best("lap",1)==42.1,"normal results")
		expect(P.cup(8).stage==0 and P.cup().series==1 and P.cup().stage==3 and P.cup().points[0]==17,"regular grid")
		expect(P.cup(3).stage==4 and P.cup(3).points[0]==18,"second regular grid")
		expect(P.settings.music==4 and not P.steering[1],"shared device preferences")
		expect(P.tour_progress().finished.size()==1 and P.ghost_name(1)==ghost,"real standings")
		relaunch()
	var prefs:=ConfigFile.new()
	expect(prefs.load(P.storage.path_join(P.OPTIONS))==OK and not prefs.has_section("unlocks") and not prefs.has_section("tour") and not prefs.has_section_key("garage","car0"),"clean preferences")
	for path: String in previous:expect(FileAccess.get_sha256(path)==previous[path],"older file unchanged")
	# A foreign or mismatched file renamed to the expected filename cannot
	# leak data or cause an overwrite, even if a toggle is requested.
	var testfile:=P.storage.path_join(P.progress_name(true))
	var altered:=power_profile(testfile)
	expect(not P.set_test_mode(true) and P.save_error and not P.test_mode,"foreign test file refused")
	expect(FileAccess.get_sha256(testfile)==altered and FileAccess.get_sha256(regular)==first,"no overwrite")
	for path: String in previous:expect(DirAccess.remove_absolute(path)==OK,"old synthetic file removed")
	for path in [regular,testfile,P.storage.path_join(P.OPTIONS)]:
		expect(DirAccess.remove_absolute(path)==OK,"synthetic profile removed")
	numbered_previous_build("3.0.0-test.1")
	numbered_previous_build("3.5.1-test.1")
	numbered_previous_build(P.VERSION+"-prior")
	expect(DirAccess.remove_absolute(P.storage)==OK,"empty fixture directory removed")
	print("Version isolation and Test ",checks," checks, ",failures," failures")
	quit(int(failures>0))
