extends SceneTree
## Where does the actual chase camera put the landing deck during a jump?
## --photos with explicit course IDs also renders a single full-size view
## per course. Never save captures during normal test runs.
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Rig = preload("res://race/vehicle.gd")
const Chase = preload("res://race/chase.gd")
const Stage = preload("res://race/stage.gd")
const Props = preload("res://race/objects.gd")
const Field = preload("res://world/radiance.gd")
const DT := 1./120.
var samples := 0
var failed := 0
var photos := false
var rays := {}
var worst := 0.
var lens := Chase.new()


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.mode=Profile.TRIAL
	Profile.settings.quality=2
	run.call_deferred()


func view(c: Course,ramp: Course.Road,high: bool,stage: Stage) -> void:
	var car := Driver.new(c,0,1,true,true)
	var key: String = Course.ALL_KEYS[c.track_id]
	c.start_switches(true,1)
	car.road_id=ramp.id
	car.distance=ramp.at(ramp.length-5.)
	car.speed=82.
	car.nitro=car.tank_capacity
	car.launch_reserve=1.38 if high else 0.
	car.input.boost=high
	car.input.gas=1.
	car.input.brake=float(not high)
	lens.follow(car,0.,true)
	for i in 50:
		car.step(DT,(i+1)*DT)
		lens.follow(car,DT)
		if car.flight>=0.: break
	if car.flight<0. or car.launch_long!=high:
		push_error("%s launch %d"%[key,ramp.id])
		failed+=1
		return
	car.input.gas=0.
	car.input.boost=false
	car.input.brake=0.
	var seen := false
	var picture := false
	for i in 750:
		if car.flight<0. or car.flight>.68: break
		car.step(DT,(i+51)*DT)
		lens.follow(car,DT)
		if car.flight<.33: continue
		var goal := car.road().frames[-1].origin+Vector3.UP*.35
		var local := lens.to_local(goal)
		var clip := maxf(absf(local.x)*.75,absf(local.y))/maxf(.001,-local.z)/tan(deg_to_rad(lens.fov*.5))
		if clip<.96: seen=true
		if car.flight>=.47 and not picture:
			worst=maxf(worst,clip)
			picture=true
			var eye := lens.global_position
			rays[key].append([ramp.id,high,[eye.x,eye.y,eye.z],[goal.x,goal.y,goal.z]])
			if stage:
				var rig := Rig.new()
				stage.add_child(rig)
				rig.build(1,-1,true)
				rig.on_deck=true
				car.rig=rig
				car.draw_vehicle(DT)
				for k in 10:
					stage.advance(DT)
					await process_frame
				await RenderingServer.frame_post_draw
				var path := "res://../Build/Review320/jump-%s.jpg"%key
				var result := root.get_texture().get_image().save_jpg(ProjectSettings.globalize_path(path),.97)
				if result!=OK: failed+=1
				break
	samples+=1
	if not seen or not picture:
		push_error("Camera missed %s %d high %s"%[key,ramp.id,high])
		failed+=1


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var ids := []
	for arg in args:
		if arg.is_valid_int(): ids.append(arg.to_int())
	photos="--photos" in args and not ids.is_empty()
	if ids.is_empty(): ids=Course.Tour.EXTRAS
	if photos:
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(1280,720)
		Profile.apply_display(root)
	root.add_child(lens)
	lens.setup(0)
	for id in ids:
		Profile.track=id
		var c := Course.new(id)
		rays[Course.ALL_KEYS[id]]=[]
		var ramps := c.roads.filter(func(e): return e.action=="ramp")
		if ramps.is_empty(): continue
		if photos:
			var stage := Stage.new()
			root.add_child(stage)
			stage.build(c,2)
			var field := Field.new()
			if field.read(c): field.bind_track([stage.deck.surface,stage.deck.glass])
			var props := Props.new()
			stage.add_child(props)
			props.build(c,1)
			stage.observe(lens)
			await view(c,ramps[-1] if "--first" not in args else ramps[0],"--low" not in args,stage)
			stage.queue_free()
			await process_frame
		else:
			for ramp in ramps:
				for high in [false,true]: await view(c,ramp,high,null)
	if "--sightlines" in args:
		var file := FileAccess.open(ProjectSettings.globalize_path("res://../Build/Review320/sight.json"),FileAccess.WRITE)
		if not file:
			failed+=1
		else:
			file.store_string(JSON.stringify(rays))
			file.close()
	print("Camera ",samples," landings, max offset at 47% of flight ",snappedf(worst,.001),", ",failed," failures")
	await Profile.close_game(self,int(failed>0))
