extends SceneTree
## Replay the same pedals and wheel with a local and a computer driver.
## Include the real AI on a second straight with no charge or pickup.
const Profile = preload("res://core/profile.gd")
const Driver = preload("res://race/driver.gd")
const Lab = preload("res://tests/lab.gd")
const Fleet = preload("res://race/fleet.gd")
const DT := 1./120.
var failures := 0
var comparisons := 0
var peak_error := 0.


func expect(ok: bool, label: String) -> void:
	if ok: return
	if failures<8: push_error(label)
	failures += 1


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.mode = Profile.QUICK
	Profile.steering[0] = 0
	var course := Lab.straight()
	var road := course.roads[course.first]
	road.markers.clear()
	road.ring_line.clear()
	for model in Fleet.RATINGS.size():
		var label := "Car %d "%model
		Profile.difficulty = 2
		var local := Driver.new(course,0,model,true,true)
		var rival := Driver.new(course,1,model,false,true)
		var top := Driver.Dynamics.top_speed(Fleet.RATINGS[model].speed)
		expect(local.vmax==top and rival.vmax==top,label+"speed rating")
		var drifting := false
		var boosted := false
		for i in 3000:
			for car: Driver in [local,rival]:
				car.input.gas = float(i<2890)
				car.input.boost = i>=2520 and i<2660
				car.input.steer = .71 if i>=2700 and i<2770 else 0.
				car.input.drift = i>=2700 and i<2710
				car.input.brake = float(i>=2890)
				car.step(DT,(i+1)*DT)
			if i==2519: expect(is_equal_approx(local.speed,top),label+"full throttle reaches rated speed")
			if i<2520 and rival.speed>top+.001:
				expect(false,label+"unpowered overspeed")
				break
			peak_error = maxf(peak_error,absf(local.speed-rival.speed))
			comparisons += 1
			if local.speed!=rival.speed or local.distance!=rival.distance or local.nitro!=rival.nitro \
					or local.slide!=rival.slide or local.lane!=rival.lane:
				expect(false,label+"different result at tick "+str(i))
				break
			drifting = drifting or rival.drift
			boosted = boosted or rival.speed>top+.5
		expect(drifting and boosted and rival.speed<top,label+"boost, drift and braking exercised")
		for level in 3:
			Profile.difficulty = level
			rival = Driver.new(course,1,model,false,true)
			rival.nitro = 0.
			rival.speed = top-1.
			var pack := [rival]
			for i in 240:
				rival.think(DT,2.+i*DT,pack)
				rival.step(DT,2.+i*DT)
				if rival.speed>top+.001 or rival.ai_target>top+.001 or rival.boosting:
					expect(false,label+"unearned power at difficulty "+str(level))
					break
	print("Fair play: %d models, %d ticks, max speed difference %.6f, %d failures"%[
		Fleet.RATINGS.size(),comparisons,peak_error,failures])
	quit(int(failures>0))
