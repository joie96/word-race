extends SceneTree
## The two flights leave the same ramp but rapidly separate. An airborne
## pickup can be touched from the sibling arc only while spatially close.
const Course = preload("res://race/course.gd")
const RampCoverage = preload("res://tests/ramp_coverage.gd")
const Driver = preload("res://race/driver.gd")
const Objects = preload("res://race/objects.gd")
const Profile = preload("res://core/profile.gd")
const DT := 1./120.
var checks := 0
var failures := 0
var arcs := 0
var shared := 0
var landing := 0
var heard := 0
var awarded := 0


func count_cue(key: String) -> void:
	if key=="ring": heard += 1


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<12: push_error(reason)


func exercise(props: Objects,ramp: Course.Road,long_jump: bool,slot: int,off_line := false) -> Driver:
	var course := props.course
	# These flights start after the switch that opens the ramp. Simulate
	# collecting it, as in a real split-screen race. Do not remove the gate.
	if ramp.entrance and ramp.entrance.closed(0.):
		ramp.entrance.take(0.,slot)
		expect(not ramp.entrance.closed(0.),"Access wheel opens ramp")
	var car := Driver.new(course,slot,35,true,true)
	car.cue.connect(count_cue)
	var exact := true
	car.road_id = ramp.id
	car.distance = ramp.at(maxf(0.,ramp.length-48.))
	car.previous_distance = car.distance
	car.speed = 76.
	car.lane = 4.65 if off_line else 0.
	car.input.gas = 1.
	car.input.boost = long_jump
	if long_jump: car.nitro = car.tank_capacity
	car.input.brake = 0. if long_jump else 1.
	var branch := ramp.choice(0.,long_jump)
	var label := "%s %d→%d "%[Course.ALL_KEYS[course.track_id],ramp.id,branch]
	var fired := false
	var ring_count := 0
	var launch_energy := 0.
	var wheels := 0
	var layers := PackedInt32Array()
	for obj in props.rings: layers.append(obj.layers)
	for i in 550:
		if car.flight<0.:
			car.input.steer = car.aim_at(ramp,ramp.local_m(car.distance),4.65 if off_line else 0.)
		if car.flight>=0:
			if not fired:
				fired = true
				arcs+=1
				expect(car.road_id==branch,label+"incorrect flight")
				launch_energy=car.nitro
				wheels=car.wheels
			car.input.boost = false
			car.input.steer = 0.
			car.input.brake = 0.
			car.input.roll = float(car.air_time*car.flight>.12 and car.air_time*car.flight<.99)
		car.step(DT,(i+1)*DT)
		if car.flight<0. and fired: break
		if car.flight<0.: continue
		var energy_before := car.nitro
		# A rotation can also trigger a sound during step(). Count only
		# the contact callback, not a simultaneous stunt on the same tick.
		var before := heard
		props.collect(car,car.previous_distance)
		if heard-before!=car.rings-ring_count: exact = false
		if car.rings==ring_count: continue
		var just_caught := car.rings-ring_count
		if OS.get_cmdline_user_args().has("--trace"):
			print(label," tick ",i," phase ",car.flight," lane ",car.lane," NX ",energy_before," +",just_caught," now ",car.nitro," rings ",car.rings," takeoff ",launch_energy)
		# The same tick must not pay or play the catch animation twice.
		ring_count=car.rings
		awarded += just_caught
		props.collect(car,car.previous_distance)
		expect(heard-before==just_caught,label+"no duplicate ring sound")
		expect(car.rings==ring_count,label+"duplicate ring")
		expect(is_equal_approx(car.nitro,minf(car.tank_capacity,energy_before+just_caught*2.375*car.charge_rate)),label+"charge at pickup")
		# Shortcut wheels can also hang over a jump. Test their separate bonus.
		expect(is_equal_approx(car.nitro,minf(car.tank_capacity,launch_energy+(ring_count*2.375+13.*(car.wheels-wheels))*car.charge_rate)),label+"total charge")
		for k in props.rings.size():
			var ring := props.rings[k]
			if ring.layers==layers[k]: continue
			if off_line: print("Offline contact ",k," at lane ",car.lane," offset ",car.pose().affine_inverse()*ring.position)
			expect(car.collected[k] and (layers[k]^ring.layers)==(2<<slot),label+"player mask")
			layers[k]=ring.layers
			var offset := car.pose().translated_local(Vector3.UP*Objects.CATCH_HEIGHT).affine_inverse()*ring.position
			expect((offset/Objects.AIR_REACH).length_squared()<=1.0001,label+"pickup distance")
			if props.branches[k]==branch: continue
			var owner := course.roads[props.branches[k]]
			if owner.height==0.:
				expect(owner==car.jump.surface and car.jump.travelled>=car.jump.short_m,label+"wrong landing deck")
				expect(absf(offset.y)<1.13 and absf(offset.z)<2.37,label+"ring under deck")
				landing+=1
				continue
			shared+=1
			expect(owner.height>0. and owner.id in ramp.exits and not long_jump,label+"unrelated branch")
			var delta := car.pose().translated_local(Vector3.UP*Objects.CATCH_HEIGHT).origin.distance_to(ring.position)
			expect(delta<=Objects.AIR_REACH.y+.001,label+"distant ring")
	expect(exact,label+"one cue per pickup")
	expect(fired and car.flight<0.,label+"landing")
	return car


func run() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.mode = Profile.MULTI
	Profile.players = 4
	var tour := "--tour" in OS.get_cmdline_user_args()
	var routes := Course.Tour.EXTRAS if tour else range(Course.NAMES.size())
	for id in routes:
		Profile.track=id
		var course := Course.new(id)
		var props := Objects.new()
		props.build(course,4)
		var flown := 0
		for approach in course.roads:
			if approach.action!="ramp": continue
			# Every pickup is eligible only on its own flight or a flight out
			# of this particular ramp, even if a different branch overlaps.
			for edge in approach.exits:
				for ring in props.shared_air[edge]:
					expect(props.branches[ring] in approach.exits,"crossed ramps")
			var low := exercise(props,approach,false,0)
			var high := exercise(props,approach,true,1)
			flown+=1
			if id==0 and approach.id==0:
				expect(low.rings==3,"Vault short: "+str(low.rings))
				expect(high.rings==10,"Vault long: "+str(high.rings))
				for k in 10:
					expect(props.rings[k].layers==(24 if k<3 else 26),"independent split player collection")
				var miss := exercise(props,approach,false,2,true)
				expect(miss.rings==0,"missed alignment: "+str(miss.rings))
				var repeat := exercise(props,approach,false,3)
				expect(repeat.rings==3 and repeat.collected==low.collected,"same flight in viewport four")
				expect(props.rings[0].layers==8 and props.rings[0].visible,"third player still sees the ring")
		expect(RampCoverage.complete(course,flown),"Both ring paths on track %d"%id)
		props.free()
		await process_frame
	var pairs := RampCoverage.EXTRA if tour else RampCoverage.CLASSIC
	# The classic test also checks an intentional miss and a fourth local player.
	expect(arcs==pairs*2+(0 if tour else 2) and awarded>0,"Coverage of both flights on every ramp")
	print("Checked one cue per pickup for ",awarded," airborne rings")
	print(checks," pickup checks on ",arcs," flights (",shared," catches from the lower path, ",landing," within reach on the deck), ",failures," failures")
	quit(int(failures!=0))


func _initialize() -> void:
	run.call_deferred()
