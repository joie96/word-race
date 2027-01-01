extends SceneTree
## Repeat each ramp in every vehicle, comparing free rotation with coasting.
## test_airinput covers actual keyboard and controller polling. Here we also
## inject arbitrary controls directly into the simulation to catch any second
## path from a steering, boost, brake or reset command into the flight path.
const RampCoverage = preload("res://tests/ramp_coverage.gd")
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Vehicle = preload("res://race/vehicle.gd")
const DT := 1./120.
var rng:=RandomNumberGenerator.new()
var count:=0
var step_count:=0
var fails:=0
var ramps:=0
var maximum:=0.
var max_side:=0.
var v_min:=1e6
var v_max:=0.
var max_rotation:=0.
var contact_diffs:=0
var touchdown_max:=0.
var end_compare:=0
var ranges:=[0,0]
var aids:=[0,0,0,0]


# Touchdown and guardrail response can run in the same physics tick. Record
# the first point of contact before a rotated corner can touch the rail.
class Probe extends Driver:
	var hit_deck:=false
	var deck_pos:=Vector3.ZERO
	var deck_lane:=0.
	var rails_before:=0
	var reset_before:=0.
	var reset_after:=0.
	func _touchdown(e:Course.Road,s:float) -> void:
		hit_deck=true
		deck_lane=lane
		deck_pos=pose().origin
		rails_before=rail_contacts
		reset_before=reset_cooldown
		super._touchdown(e,s)
		reset_after=reset_cooldown


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.mode=Profile.TRIAL
	Profile.laps=3
	rng.seed=22121926
	run.call_deferred()


func verify(ok:bool,reason:String) -> void:
	if ok: return
	fails+=1
	if fails<=8: push_error("pair %d: %s"%[count,reason])


func compare(course:Course,road:Course.Road,car:int,long_jump:bool) -> void:
	var speed:=rng.randf_range(45.,95.)
	var angle:=rng.randf_range(-.21,.21)
	var lateral:=rng.randf_range(-12.,12.)
	var lane:=rng.randf_range(-2.7,2.7)
	var level:=count%4
	var slot:=car%4
	ranges[int(long_jump)]+=1
	aids[level]+=1
	course.start_switches(true,4)
	var a:=Probe.new(course,slot,car,true,true)
	var b:=Probe.new(course,(slot+1)%4,car,true,true)
	var max_spin:=0.
	for d:Probe in [a,b]:
		d.steering_help=level
		d.distance=road.at(road.length-5.)
		d.road_id=road.id
		d.lane=lane
		d.heading=angle
		d.lateral_speed=lateral
		d.speed=speed
		d.nitro = d.tank_capacity
		d.launch_reserve=1.38 if long_jump else 0.
		d.input.gas=1.
		d.input.boost=long_jump
		d.input.brake=float(not long_jump)
		for t in 75:
			d.step(DT,(t+1)*DT)
			if d.flight>=0.: break
		verify(d.flight>=0. and d.launch_long==long_jump,"car %d track %d ramp %d requested %s"%[car,course.track_id,road.id,long_jump])
		d.input.gas=0.
		d.input.boost=false
		d.input.brake=0.
	v_min=minf(v_min,a.speed)
	v_max=maxf(v_max,a.speed)
	max_side=maxf(max_side,absf(a.lateral_speed))
	var torque:=Vector2.ZERO
	var tick:=0
	var ok:=true
	var max_d:=0.
	while a.flight>=0. and b.flight>=0. and tick<750:
		if tick%17==0:
			b.input.gas=rng.randf()
			b.input.brake=rng.randf()
			b.input.boost=rng.randf()<.5
			# Equal real thrust on both cars. Only rotation and ordinary
			# driving inputs differ between the two runs.
			a.input.boost=b.input.boost
			b.input.drift=rng.randf()<.5
			b.input.steer=rng.randf_range(-1.,1.)
			b.input.recover_tap=rng.randf()<.13
			b.input.camera_tap=rng.randf()<.24
			b.input.look_back=rng.randf()<.22
			torque=Vector2(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.))
		b.input.roll=torque.x
		b.input.flip=torque.y
		a.step(DT,1.+tick*DT)
		b.step(DT,1.+tick*DT)
		ok=ok and a.wheels==b.wheels and a.boost_seconds==b.boost_seconds and a.flight==b.flight and a.distance==b.distance and a.road_id==b.road_id
		var final_delta:=a.pose().origin.distance_to(b.pose().origin)
		if a.hit_deck and b.hit_deck:
			# Recover cannot alter flight, but the car that lands on its roof
			# must serve its own contact penalty even for an identical arc.
			for car_probe: Probe in [a,b]:
				verify(car_probe.reset_before==0.,"Recovery happened before contact")
				var expected_hold := 0. if car_probe.air.safe else .2+.43*car_probe.air.crash_load
				verify(is_equal_approx(car_probe.reset_after,expected_hold),"Landing recovery by severity")
			end_compare+=1
			verify(a.missed_jumps==b.missed_jumps,"Rotation changed whether we reached the deck")
			ok=ok and a.deck_lane==b.deck_lane and a.deck_pos==b.deck_pos
			max_d=maxf(max_d,a.deck_pos.distance_to(b.deck_pos))
			if final_delta>0.:
				contact_diffs+=1
				var rail_a:=a.rail_contacts-a.rails_before
				var rail_b:=b.rail_contacts-b.rails_before
				verify(rail_a>0 or rail_b>0,"Different position after landing with no barrier")
				touchdown_max=maxf(touchdown_max,final_delta)
				print("Pair %d at touchdown lane %.3f. After barrier %d -> %.3f m, %d -> %.3f m, difference %.4f m"%[count,a.deck_lane,rail_a,a.lane,rail_b,b.lane,final_delta])
		else:
			max_d=maxf(max_d,final_delta)
			ok=ok and a.lane==b.lane
		if a.flight>=0.:
			ok=ok and a.reset_cooldown==0. and b.reset_cooldown==0.
			ok=ok and a.speed==b.speed and a.lateral_speed==b.lateral_speed and b.air.rotation.is_normalized()
			max_spin=maxf(max_spin,b.air.rotation.angle_to(Quaternion.IDENTITY))
		tick+=1
	step_count+=tick
	max_rotation=maxf(max_rotation,max_spin)
	maximum=maxf(max_d,maximum)
	verify(tick>20 and tick<750 and a.flight<0. and b.flight<0.,"takeoff and touchdown")
	verify(ok and max_d==0.,"car %d, track %d ramp %d, trajectory error %.6f m"%[car,course.track_id,road.id,max_d])
	verify(max_spin>.06,"No rotation response")
	count+=1


func run() -> void:
	var tour := "--tour" in OS.get_cmdline_user_args()
	for track in (Course.Tour.EXTRAS if tour else range(Course.NAMES.size())):
		Profile.track=track
		var c:=Course.new(track)
		for road in c.roads:
			if road.action!="ramp": continue
			ramps+=1
			for car in Vehicle.RATINGS.size():
				for charged in [false,true]: compare(c,road,car,charged)
			await process_frame
		print("Course ",track," / ",count," pairs, ",step_count," samples, ",fails," failures")
	# Independent inventory of the current calendar (41 new layouts).
	# 46 earlier half-ramps and 10 new consecutive take-offs in addition to the full-width lips.
	var expected := RampCoverage.EXTRA if tour else RampCoverage.CLASSIC
	verify(ramps==expected and count==expected*37*2,"all combinations")
	verify(end_compare==count and step_count>(2860000 if tour else 850000),"Touchdown coverage")
	verify(aids.min()>=int(expected*37/2.) and ranges[0]==expected*37 and ranges[1]==expected*37,"Assist and boost coverage")
	print("Pairs touching down ",end_compare,". Diverging after barrier response ",contact_diffs," maximum ",touchdown_max," m")
	print("Aids ",aids," short / long ",ranges)
	print("Speed range ",v_min," - ",v_max," m/s, peak lateral ",max_side," m/s at takeoff. Max angle ",rad_to_deg(max_rotation)," deg")
	print("Fleet: ",ramps," ramps, ",Vehicle.RATINGS.size()," cars, ",count," paired jumps, ",step_count," samples. Maximum position error ",maximum," m, ",fails," failures")
	quit(int(fails>0))
