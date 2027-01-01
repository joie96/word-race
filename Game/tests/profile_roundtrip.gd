extends SceneTree
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Ghost = preload("res://race/ghost.gd")
const Driver = preload("res://race/driver.gd")
const Controls = preload("res://race/controls.gd")


func _initialize() -> void:
	save_test.call_deferred()


func save_test() -> void:
	# Two independent invocations: write in a separate directory, then relaunch.
	Profile.storage = ProjectSettings.globalize_path("user://qa-roundtrip")
	DirAccess.make_dir_recursive_absolute(Profile.storage)
	var save := OS.get_cmdline_user_args().has("--write")
	var scene := Node3D.new()
	root.add_child(scene)
	var driver := Driver.new(Course.new(2),0,1,true,true)
	if save:
		Profile.loaded = true
		Profile.track = 2
		Profile.records.set_value("designs","car29",1)
		Profile.cup().stage = 1
		Profile.settings.laps = 5
		Profile.settings.vertical = 1
		Profile.settings.music = 0
		Profile.settings.track_song = 4
		Profile.settings.sound = 6
		Profile.settings.ambience = 9
		Profile.settings.vehicle_sound = 10
		Profile.settings.signals = 3
		Profile.settings.menu_sound = 7
		# A full ring collection in the profile must never substitute
		# for hitting a ring target in the stipulated race.
		var rings := PackedByteArray()
		rings.resize(100)
		rings.fill(1)
		Profile.register_rings(11,rings)
		Profile.register_rings(14,rings)
		for model in [6,3,14,29]: Profile.records.set_value("unlocks","car%d"%model,true)
		var series_one:=Profile.cup(1)
		series_one.begin([29],[1],0)
		series_one.stage=3
		series_one.points=[27,22,12,10,8,5]
		series_one.opponents=PackedInt32Array([0,1,16,22,28])
		var ordinary:=Profile.cup(3)
		ordinary.begin([14],[0],2)
		ordinary.stage=1
		ordinary.points=[7,10,5,3,2,1]
		Profile.cup().cars[0] = 3
		Profile.cup().points = [10,7,5,3,2,1]
		Profile.save()
		if Profile.save_error: quit(1);return
		Profile.cup().points = [17,17,10,6,3,3]
		Profile.cup().stage = 2
		Profile.records.set_value("designs","car3",3)
		Profile.cars[2] = 3
		Profile.paints[2] = 2
		Controls.rebind(0,0,KEY_F,false)
		Controls.rebind(2,5,JOY_BUTTON_Y,true)
		Profile.steering.assign([0,2,3,1])
		Profile.record("trial",147.38)
		Profile.record("lap",50.02)
		Profile.record("race",154.74)
		Profile.record("rings",56,true)
		if Profile.record("trial",161.23) or Profile.record("race",171.32) or Profile.record("lap",54.09):
			push_error("A slower time replaced a personal best")
			quit(9)
			return
		Profile.record("rings",61,true)
		Profile.save()
		if Profile.save_error: quit(2);return
		var ghost := Ghost.new()
		ghost.setup(scene,driver)
		for i in 121:
			driver.distance = i
			ghost.update(float(i)/60,driver)
		ghost.save(1)
		print("Saved profile, replaced previous save, recorded ghost.")
	else:
		Profile.read_profile()
		if Profile.settings.music!=0 or Profile.settings.track_song!=4 or Profile.settings.sound!=6 or Profile.settings.ambience!=9 or Profile.settings.vehicle_sound!=10 or Profile.settings.signals!=3 or Profile.settings.menu_sound!=7:
			push_error("Audio settings were not restored")
			quit(10)
			return
		if Profile.settings.vertical!=1 or Profile.settings.laps!=5 or Profile.paint_count(3)!=2 or Profile.paint_count(29)!=1 or Profile.cup().stage!=2 or Profile.cup().points[0]!=17 or Profile.cup().cars[0]!=3 or Profile.best("trial",2)!=147.38:
			push_error("Profile was not restored")
			quit(3)
			return
		if Profile.paints[2]!=2 or Profile.cars[2]!=3 or Profile.steering!=[0,2,3,1] or Profile.records.has_section_key("options","assist"):
			push_error("Garage selection was not restored")
			quit(6)
			return
		if Controls.keys[0]!=KEY_F or Controls.keys[8]!=KEY_W or Controls.pads[2][5]!=JOY_BUTTON_Y or Controls.pads[2][10]!=JOY_BUTTON_A:
			push_error("Bindings were not restored")
			quit(7)
			return
		var replay := Ghost.new()
		replay.setup(scene,driver)
		if not replay.rig: quit(4);return
		replay.update(1.0,driver)
		if absf(replay.state.distance-60)>.1 or replay.rig.model!=1:
			quit(5)
			return
		driver.distance = 61.5
		replay.update(2.5,driver)
		if replay.rig.visible or absf(replay.comparison-1.475)>.01:
			push_error("Ghost difference after replay finish")
			quit(8)
			return
		if Profile.best("lap",2)!=50.02 or Profile.best("race",2)!=154.74 or Profile.best("rings",2)!=61:
			push_error("Records or rings lost")
			quit(10)
			return
		if Profile.Unlocks.count(Profile.records)!=4 or Profile.licensed(25) or Profile.licensed(18) or Profile.licensed(5):
			push_error("A completed ring collection or an unfinished cup granted a vehicle.")
			quit(11)
			return
		var ordinary:=Profile.cup(3)
		if (ordinary.stage!=1 or ordinary.track_id()!=ordinary.event(1) or
				ordinary.cars[0]!=14 or ordinary.difficulty!=2 or ordinary.points[0]!=7):
			push_error("Unrelated cup save replaced.")
			quit(12)
			return
		Profile.mode=Profile.CUP
		Profile.select_cup(1)
		if not Profile.can_attempt(5):
			push_error("Cannot resume Sky to Sea.")
			quit(13)
			return
		Profile.prepare()
		var series_one:=Profile.cup()
		if (series_one.stage!=3 or series_one.points!=[27,22,12,10,8,5] or
				series_one.opponents!=PackedInt32Array([0,1,16,22,28]) or
				Profile.track!=series_one.event(3) or Profile.active_prize()!=5 or Profile.cars[0]!=29 or
				Profile.paints[0]!=1 or Profile.difficulty!=0):
			push_error("Incorrect Sky to Sea resume after a full restart.")
			quit(14)
			return
		print("Restored ghost, records, car, paint, bindings and cup standings.")
		print("Two regular cup calendars resumed, 0 failures")
	scene.queue_free()
	await process_frame
	quit()
