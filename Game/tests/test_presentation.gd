extends SceneTree
## Measure the poses actually submitted to the renderer, *after* the race
## has prepared the frame, on the approach to the first bend in Nimbus Rise.
## Example: --headless --fixed-fps 165 --script res://tests/test_presentation.gd
const Race = preload("res://race/race.gd")
const Profile = preload("res://core/profile.gd")
const Driver = preload("res://race/driver.gd")


class Observe extends Node:
	var race: Race
	var previous := Vector3.ZERO
	var previous_eye := Vector3.ZERO
	var cases := 0
	var frozen := 0
	var skipped := 0
	var max_error := 0.
	var max_cam := 0.
	var max_offset := 0.
	var sum := 0.
	var look := false
	var report := false
	var min_alpha := 1.
	var max_alpha := 0.

	func _process(dt: float) -> void:
		if report: return
		var d := race.drivers[0]
		var cam := race.cameras[0]
		var here := d.rig.position
		var eye := cam.position
		var alpha := float(Engine.get_physics_interpolation_fraction())
		if race.elapsed>.53 and race.elapsed<2.1:
			var ds := previous.distance_to(here)
			var dc := previous_eye.distance_to(eye)
			var period := d.speed*Driver.Dynamics.ROAD_RATE*dt
			var normalized := ds/period
			var err := absf(normalized-1.)
			max_error=maxf(max_error,err)
			max_cam=maxf(max_cam,absf(dc/period-1.))
			var known := d.body_frame()
			var predicted := known.origin-known.basis.z*d.speed*Driver.Dynamics.ROAD_RATE*alpha/120.
			max_offset=maxf(max_offset,predicted.distance_to(here))
			max_alpha=maxf(max_alpha,alpha)
			min_alpha=minf(min_alpha,alpha)
			if ds<.01 or dc<.01: frozen+=1
			if normalized>1.3: skipped+=1
			sum+=err
			cases+=1
			if look and cases<17: print("Ratio ",snappedf(normalized,.01)," delta ",snappedf(dt,.00001)," alpha ",snappedf(alpha,.001))
		previous=here
		previous_eye=eye
		if race.elapsed<2.15: return
		print("Render %d Hz, %d frames, %d duplicates, %d long steps, mean error %.4f, peak body %.4f camera %.4f, phase %.4f m, fraction %.3f~%.3f"%[roundi(1./dt),cases,frozen,skipped,sum/maxi(cases,1),max_error,max_cam,max_offset,min_alpha,max_alpha])
		report=true
		var ok := cases>40 and frozen==0 and skipped==0 and max_offset<.052 and max_error<.08 and max_cam<.089
		print("Presentation ",cases," samples, ",int(not ok)," failures")
		Profile.close_game(get_tree(),int(not ok))


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.players=1
	Profile.mode=Profile.TRIAL
	Profile.track=1
	Profile.cars[0]=0
	Profile.settings.shake=0
	Profile.steering[0]=0
	run.call_deferred()


func run() -> void:
	var race:=Race.new()
	root.add_child(race)
	current_scene=race
	race.input_enabled=false
	race.countdown=0.
	race.drivers[0].speed=58.
	race.drivers[0].input.gas=1.
	var obs:=Observe.new()
	obs.process_priority=50
	obs.race=race
	obs.look=OS.get_cmdline_user_args().has("--trace")
	root.add_child(obs)
