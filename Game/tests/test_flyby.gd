extends SceneTree
## Exercise the same six moving cameras, the stationary grid and P1 input.
const Course=preload("res://race/course.gd")
const Profile=preload("res://core/profile.gd")
const Race=preload("res://race/race.gd")
const Flyby=preload("res://race/flyby.gd")
const Seating=preload("res://race/seating.gd")
var checks := 0
var failures := 0
var samples := 0
var wheel_passes := 0
var wheel_reveals := 0
var peak := 0.
var turn := 0.


func _initialize() -> void:
	Profile.testing=true
	Profile.loaded=true
	Profile.settings.quality=0
	run.call_deferred()


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if failures<24: push_error(reason)
	failures+=1


func camera_path(cam: Camera3D,id: int) -> void:
	var road := Course.new(id)
	var director := Flyby.new()
	director.make(road,road.base_frame(-70.),PackedVector3Array())
	if director.half_gate:
		wheel_reveals+=1
		var panel := director.ramp_point
		for u in [.25,.5,.75,1.]:
			director.record(cam,Flyby.RAMP,u)
			var view := cam.to_local(panel)
			expect(view.z< -15. and absf(view.x/view.z)<.47 and absf(view.y/view.z)<.32,"panel framed "+str(id))
			if u==.25:
				var wheel := cam.to_local(director.wheel_point)
				expect(wheel.z< -15. and absf(wheel.x/wheel.z)<.46 and absf(wheel.y/wheel.z)<.29,"pickup framed "+str(id))
	var visited := []
	for i in Flyby.CUTS:
		var timing := int(Flyby.DURATION*60)
		var prev := Transform3D.IDENTITY
		var distance := 0.
		var speed := 0.
		var rotation := 0.
		for tick in timing+1:
			director.record(cam,i,float(tick)/timing)
			var frame := cam.transform
			if tick==timing/2:
				for origin in visited:
					expect(frame.origin.distance_to(origin)>32.,"overlapping shots "+str(id)+" "+str(i))
				visited.append(frame.origin)
			if not frame.is_finite() or not is_equal_approx(frame.basis.determinant(),1.):
				expect(false,"non-finite basis "+str(id))
				break
			if tick:
				var step := frame.origin.distance_to(prev.origin)
				distance+=step
				speed=maxf(speed,step)
				rotation=maxf(rotation,rad_to_deg(prev.basis.get_rotation_quaternion().angle_to(frame.basis.get_rotation_quaternion())))
			prev=frame
			samples+=1
		var info := "%d shot %d distance %.1f max step %.2f m %.2f deg"%[id,i,distance,speed,rotation]
		if speed>.8 or rotation>3.: print("TRACKING ",info)
		expect(speed<1. and rotation<4. and distance>8.,info)
		peak=maxf(peak,speed)
		turn=maxf(turn,rotation)
	# Exercise the tighter low-roof framing even on open tracks.
	for wheel in road.switches:
		var src := road.roads[wheel.origin]
		if src not in road.main or absf(src.at(wheel.station)-director.stations[Flyby.RAMP])>66.: continue
		var rel := src.sample(wheel.station,wheel.lane).affine_inverse()
		director.ceiling[Flyby.RAMP]=.53
		var clearance := INF
		for i in 376:
			director.record(cam,Flyby.RAMP,float(i)/375.)
			var p := rel*cam.global_position
			if absf(p.z)<3.: clearance=minf(clearance,absf(p.x))
		if is_finite(clearance):
			wheel_passes+=1
			expect(clearance>3.7,"intro crosses relay on "+str(id)+" at "+str(clearance))


func input_race(count: int) -> void:
	Profile.mode=Profile.MULTI if count>1 else Profile.QUICK
	Profile.players=count
	Profile.track=7
	Seating.clear()
	if count>1:
		Seating.begin(100,[100,101,102,103])
		for i in range(1,count): expect(Seating.join(100+i),"join")
	change_scene_to_file("res://race/race.tscn")
	await scene_changed
	var game := current_scene as Race
	game.set_physics_process(false)
	game.start_intro()
	var origin := game.drivers[0].rig.position
	var seen := {}
	for tick in range(2*int(Flyby.PERIOD*30)+10):
		game._physics_process(1./30.)
		if not game.intro: break
		seen[game.intro.clip]=true
	expect(game.intro!=null and seen.size()==Flyby.CUTS,"two loops with all shots")
	expect(game.countdown==3. and game.elapsed==0. and not game.finished,"grid and timer held")
	expect(game.drivers[0].rig.position==origin and not game.drivers[0].grid_throttle,"parked cars")
	if not game.intro:return
	var time := game.intro_time
	game.pause_race(0)
	game._physics_process(.25)
	expect(game.intro_time==time,"preview paused")
	game.action("Continue")
	var key := InputEventKey.new()
	key.pressed=true
	key.keycode=KEY_SPACE
	game._input(key)
	expect(game.intro!=null,"no start via drift")
	key.keycode=KEY_ENTER
	key.echo=true
	game._input(key)
	expect(game.intro!=null,"held Enter ignored")
	key.echo=false
	if count>1:
		var pad := InputEventJoypadButton.new()
		pad.button_index=JOY_BUTTON_A
		pad.pressed=true
		pad.device=101
		game._input(pad)
		expect(game.intro!=null,"guest cannot start")
		pad.device=100
		game._input(pad)
	else: game._input(key)
	expect(not game.intro and game.countdown==3. and game.intro_camera==null,"host starts")
	game._physics_process(1./120.)
	expect(game.countdown<3. and game.countdown>2.9,"normal countdown")
	if count>1:
		for h in game.huds: expect(h.get_parent().visible,"viewport restored")
	else:expect(game.huds[0].visible,"HUD restored")
	unload_current_scene()
	await process_frame
	Seating.clear()


func run() -> void:
	var cam := Camera3D.new()
	root.add_child(cam)
	for id in Course.Tour.ACTIVE: camera_path(cam,id)
	expect(wheel_passes>=9 and wheel_reveals==4,"ramp shots near the fire wheels")
	cam.queue_free()
	for count in [1,2,4]: await input_race(count)
	print("FLYBY ",Course.Tour.ACTIVE.size()," tracks, ",6*Course.Tour.ACTIVE.size()," shots, ",samples," samples, max ",peak," m, ",turn," degrees, ",checks," checks, ",failures," failures")
	await Profile.close_game(self,int(failures>0))
