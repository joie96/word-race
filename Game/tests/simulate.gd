extends SceneTree
const Pilot = preload("res://tests/pilot.gd")
const Profile = preload("res://core/profile.gd")
const Race = preload("res://race/race.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")

var failures := 0
var render := false
var dt := 1.0/120
var folder := ProjectSettings.globalize_path("res://../Build/Previews")


func _initialize() -> void:
	render = DisplayServer.get_name()!="headless"
	if render:
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1920,1080)
	Profile.testing = true
	Profile.loaded = true
	Profile.settings.laps = 1
	if render: DirAccess.make_dir_recursive_absolute(folder)
	run.call_deferred()


func expect(value: bool, note: String) -> void:
	if not value:
		failures += 1
		push_error(note)


func capture(scene: Race, file: String) -> void:
	if not render: return
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	expect(img.save_jpg(folder.path_join(file+".jpg"),.95)==OK,"Save "+file)


func run() -> void:
	var start := Time.get_ticks_msec()
	for count in [1,2,3,4]:
		for id in Course.NAMES.size():
			if count>1 and id!=[0,0,6,9,14][count]: continue
			Profile.players = count
			Profile.mode = Profile.QUICK if count==1 else Profile.MULTI
			for i in count: Profile.cars[i] = (id*3+i*8)%37
			Profile.track = id
			var scene := preload("res://race/race.tscn").instantiate() as Race
			root.add_child(scene)
			scene.set_physics_process(false)
			scene.input_enabled = false
			expect(scene.drivers.size()==6 and scene.huds.size()==count,"Views / drivers")
			if count>1:
				scene.start_intro()
				for i in 77: scene._physics_process(dt)
				await capture(scene,"intro-%d"%id)
				scene.skip_intro()
				expect(scene.huds[0].get_parent().visible,"Split views restored")
			await capture(scene,"grid%d-%d"%[count,id])
			if (count==1 and id==0) or count==4:
				scene.pause_race()
				await capture(scene,"paused-%d"%count)
				scene.action("Continue")
			if count==1:
				var lens := scene.cameras[0]
				lens.mode = 2
				lens.follow(scene.drivers[0],0,true)
				await capture(scene,"bonnet-%d"%id)
				lens.mode = 0
				lens.follow(scene.drivers[0],0,true)
			var shots: Array = [.11,.24,.46,.74,.91].map(func(p): return roundi(p*scene.course.length_m))
			var peak := 0.
			var collisions := 0
			var primary := scene.drivers[0]
			for frame in range(22000):
				if frame%8==0:
					for index in count:
						var d := scene.drivers[index]
						if not d.finish: Pilot.command(d,scene.props,id if index==0 else -1)
				var before := primary.pose().origin
				scene._physics_process(dt)
				peak = maxf(peak,before.distance_to(primary.pose().origin))
				if scene.finished: break
				if count==1 and id==0 and frame==972:
					await capture(scene,"boost-trail")
				collisions = primary.car_contacts+primary.rail_contacts
				if not shots.is_empty() and primary.distance>shots[0]:
					var s := int(shots.pop_front())
					if count==1 or shots.size()==2: await capture(scene,"drive%d-%d-%d"%[count,id,s])
			print("course ",id," humans ",count," time ",snappedf(scene.elapsed,.01)," ranking ",scene.drivers.map(func(d): return [d.rank,roundi(d.distance),roundi(d.finish),d.rings])," tricks ",primary.tricks," impacts ",collisions," peak ",snappedf(peak,.01))
			expect(scene.finished and scene.overlay.visible and primary.finish>0,"Finish")
			expect(primary.air_count==0 or primary.tricks>=1,"Stunts")
			expect(peak<2.8,"No jumps in position on course %d"%id)
			for j in count: expect(scene.drivers[j].finish>0,"P%d finished course %d"%[j+1,id])
			expect(primary.rig.transform.is_finite() and scene.cameras[0].transform.is_finite(),"Orientation")
			if id==0: await capture(scene,"result-%d"%count)
			scene.queue_free()
			await process_frame
	print("Simulation checks: ",failures," failures in ",Time.get_ticks_msec()-start," ms")
	quit(failures)
