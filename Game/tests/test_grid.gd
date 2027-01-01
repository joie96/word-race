extends SceneTree
## Countdown, brake / reverse, handbrake and pad contracts at different tick rates.
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Gearbox = preload("res://core/gearbox.gd")
var failures := 0
var checks := 0


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures<=10: push_error(label)


func launch(c: Course, hz: int, timing: float, lift: bool) -> float:
	var d := Driver.new(c,0,0,true,true)
	var box := Gearbox.new(0)
	var dt := 1./float(hz)
	for tick in range(3*hz-1,0,-1):
		var time := tick*dt
		d.input.gas = float(time<=timing and not (lift and time<.12))
		d.grid_step(dt,time)
		box.step(d,dt)
		expect(d.distance==0. and d.speed==0. and d.nitro==28.,"grid creep")
	expect(lift or timing<.34 or (box.pitch>box.idle*1.35 and d.wheelspin>4.),"engine follows gas")
	d.release_grid()
	expect(d.perfect_start==(timing>=dt and timing<=.5 and not lift),"timed launch at %.5f before green (%d Hz)"%[timing,hz])
	d.input.gas = 1.
	for tick in hz: d.step(dt,tick*dt)
	expect(d.nitro==28. and not d.boosting,"start must not cost tank energy")
	return d.distance


func controls(c: Course,hz: int) -> void:
	var dt := 1./float(hz)
	var d := Driver.new(c,0,0,true,true)
	d.steering_help = 0
	d.input.brake = 1.
	for i in 2*hz: d.step(dt,i*dt)
	expect(d.reverse_speed>12. and d.distance< -10. and d.road_id==c.last and d.lap==1,"back through grid")
	d.input.gas = 1.
	d.input.brake = 0.
	for i in 2*hz: d.step(dt,2.+i*dt)
	expect(d.speed>20. and d.distance>0. and d.lap==1 and d.reverse_speed==0.,"resume forward")
	d = Driver.new(c,0,0,true,true)
	d.steering_help = 0
	d.input.drift = true
	for i in hz: d.step(dt,i*dt)
	expect(d.distance==0. and d.reverse_speed==0.,"handbrake cannot reverse")
	d.distance = 100.
	d.speed = 63.
	d.input.steer = .65
	d.input.gas = 1.
	for i in roundi(hz*.56):
		d.input.drift = i==0
		d.step(dt,i*dt)
	expect(d.drift and d.slide>.48 and d.nitro>28. and d.nitro<31.6,"tap to sustain drift")
	d.input.steer = .112
	for i in roundi(hz*.27): d.step(dt,.56+i*dt)
	expect(d.drift and d.slide<.16,"small steering input sustains a shallow drift")
	d.input.brake = .85
	d.step(dt,.84)
	expect(not d.drift,"brake exits drift")
	for i in hz: d.step(dt,1.+i*dt)
	expect(d.speed<40. and d.slide==0. and not d.drift,"braking keeps grip")


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	var c := Course.new(0)
	for hz in [60,120,240]:
		var best := launch(c,hz,.5,false)
		for timing in [.36,.25,1./hz]:
			expect(is_equal_approx(launch(c,hz,timing,false),best),"full window, same boost")
		for delay in [2.83,1.82,1.,.5+1./hz,.35,0.]:
			var ordinary := launch(c,hz,delay,delay==.35)
			expect(best>ordinary+2.,"perfect launch adds distance")
		var d := Driver.new(c,0,0,true,true)
		var dt := 1./float(hz)
		d.input.gas = 1.
		d.input.brake = 1.
		d.grid_step(dt,1.)
		d.input.brake = 0.
		d.grid_step(dt,.3)
		d.release_grid()
		expect(not d.perfect_start,"lifting the brake is not a timed throttle press")
		d.grid_step(dt,1.)
		d.input.gas = 0.
		d.grid_step(dt,.55)
		d.input.gas = .75
		d.grid_step(dt,.42)
		d.input.gas = .66
		d.grid_step(dt,.02)
		d.release_grid()
		expect(d.perfect_start,"re-press and hold with an analog trigger")
		controls(c,hz)
	var wins := [0,0,0]
	var pads := 0
	for id in 15:
		c = Course.new(id)
		for difficulty in 3:
			Profile.difficulty = difficulty
			for i in range(1,6):
				var d := Driver.new(c,i,(13*i+id*3)%35,false,false)
				var start := d.distance
				for tick in range(359,0,-1): d.grid_step(1./120.,tick/120.)
				expect(d.grid_load>.8 and d.distance==start,"opponent grid")
				d.release_grid()
				wins[difficulty]+=int(d.perfect_start)
		for pad in c.pads:
			var d := Driver.new(c,0,0,true,true)
			var road := c.roads[int(pad.z)]
			d.road_id = road.id
			d.distance = pad.x
			d.lane = pad.y
			d.speed = 50.
			d.input.gas = 1.
			d._drive(1./120.,road,road.local_m(pad.x))
			expect(d.boosting and d.pad_count==1 and d.speed>50. and is_equal_approx(d.nitro,28.+(7.*d.charge_rate/120. if d.wall_ride else 0.)),"pad acceleration only "+str([id,pad,d.nitro,d.wall_ride,d.pad_count]))
			pads+=1
	expect(wins[0]<wins[1] and wins[1]<wins[2] and wins[2]<75,"difficulty")
	print("GRID launches ",wins," / 75, pads ",pads,", ",checks," checks, ",failures," failures")
	quit(int(failures>0))
