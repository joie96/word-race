extends SceneTree
## Voluntary practice laps. Compare the same 15 Hz controls in the five
## starting cars (or --fleet) under normal tyre, steering and flight physics.
## Run with numeric track IDs for a focused test, or no IDs for all active additions.
## A missed landing is telemetry. A stuck car, a skipped ramp, or a broken
## finish is a failure. The separate flight tests verify the landing decks.
## --early-line compares a deliberate straight approach with the same car,
## using only steering and pedal inputs before the final launch burst.
## --approaches drives the two graded run-ins with all cars. An unexpected
## lift during the final turn or a missed landing at those lips is a failure.
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Fleet = preload("res://race/fleet.gd")
const Props = preload("res://race/objects.gd")
const Pilot = preload("res://tests/pilot.gd")
const DT := 1./120.
var starts := 0
var flights := 0
var missed := 0
var failures := 0
var early_line := false
var approaches := false
var launches := 0
const RUN_INS := {"j10":[0,14],"c07":[0]}


func jumps_between(c: Course, i: int, seen: Dictionary) -> Vector2i:
	if seen.has(i): return seen[i]
	var edge := c.roads[i]
	var count := 1 if edge.action=="ramp" else 0
	var total := Vector2i(count,count)
	if i!=c.last:
		var least := 999
		var most := 0
		for j in edge.exits:
			var child := jumps_between(c,j,seen)
			least=mini(least,child.x)
			most=maxi(most,child.y)
		total+=Vector2i(least,most)
	seen[i]=total
	return total


func practice(id: int,model: int) -> void:
	var track := Course.new(id)
	var props := Props.new()
	props.build(track,1)
	var car := Driver.new(track,0,model,true,true)
	starts+=1
	for tick in 359:
		car.input.gas = float(tick>315)
		car.grid_step(DT,3.-(tick+1)*DT)
	car.release_grid()
	var jumps := 0
	var launch := ""
	var last_edge := -1
	var checking := false
	var lift := 0
	var graded := 0
	var selected: Array = RUN_INS.get(Course.ALL_KEYS[id],[]) if approaches else []
	var trace := "--trace" in OS.get_cmdline_user_args()
	var last: Array[String] = []
	var max_ticks := maxi(54000,ceili(track.length_m*Profile.laps/(48.*DT)))
	for tick in max_ticks:
		var t := (tick+1)*DT
		props.traffic.advance(DT)
		if tick%8==0:
			# Chase rings, run a lap without nitro, then use launch boost.
			Pilot.command(car,props,7 if car.lap<3 else 9)
			if car.lap==2: car.input.boost=false
			if early_line and car.flight<0. and car.road().action=="ramp":
				var ramp := car.road()
				var runway := ramp.length-ramp.local_m(fposmod(car.distance,track.length_m))
				if runway<148. and runway>43.:
					car.input.boost=false
					Pilot.brake_for_bend(car,ramp.length-runway,0.,72.)
				if runway<145.:
					car.input.steer=car.aim_at(ramp,ramp.length-runway,0.,.053)
			if trace:
				var road := car.road()
				var s := road.local_m(fposmod(car.distance,track.length_m))
				last.append("%2d %3d %+6.2f %+5.1f %4.1f %5.2f %5.2f %5.2f %3d %d"%[road.id,road.length-s,car.lane,car.lateral_speed,car.speed,car.heading,car.input.steer,car.input.brake,car.rail_contacts,int(car.crest.active)])
				if last.size()>32:last.pop_front()
		var on_ground := car.flight<0.
		var old_misses := car.missed_jumps
		if approaches and on_ground and car.road_id in selected and car.crest.active:
			var ramp := car.road()
			if ramp.length-ramp.local_m(fposmod(car.distance,track.length_m))<85.:lift+=1
		var approach := car.road_id
		car.step(DT,t)
		if on_ground and car.flight>=0.:
			if trace: print("LIP ",id," ",model," ",car.lap," ",car.road_id,"\n","\n".join(last))
			jumps+=1
			checking=approach in selected
			if checking:graded+=1
			last_edge=car.road_id
			launch="%.2f %.2f %.2f"%[car.lane,car.lateral_speed,car.speed]
		if old_misses!=car.missed_jumps:
			if checking:failures+=1
			print("MISS ",id," ",model," ",car.lap," ",last_edge," ",launch," ",snappedf(car.lane,.01))
		track.update_gate_occupancy([car],t)
		if car.missed_time<=0.: props.collect(car,car.previous_distance)
		if car.finish>0.: break
	if approaches:
		launches+=graded
		if lift or graded!=selected.size()*Profile.laps:
			failures+=1
			push_error("Run-in %s model %d, %d unsupported steps, %d launches"%[Course.ALL_KEYS[id],model,lift,graded])
	flights+=jumps
	missed+=car.missed_jumps
	var bounds := jumps_between(track,track.first,{})*Profile.laps
	var maximum := bounds.y
	var expected := bounds.x
	if car.finish<=0. or not is_finite(car.finish) or jumps<expected or jumps>maximum:
		failures+=1
		push_error("%s / %d, time %.3f, took %d of %d ramps"%[Course.ALL_KEYS[id],model,car.finish,jumps,expected])
	print("RUN ",id," ",model," ",jumps," ",car.missed_jumps," ",car.rail_contacts," ",snappedf(car.finish,.01))
	props.free()


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.mode=Profile.TRIAL
	Profile.laps=3
	Profile.settings.laps=3
	Profile.players=1
	Profile.steering[0]=0
	var args := OS.get_cmdline_user_args()
	early_line="--early-line" in args
	approaches="--approaches" in args
	var tracks := []
	for value in args:
		if value.is_valid_int(): tracks.append(value.to_int())
	if tracks.is_empty():
		if approaches:
			for key in RUN_INS:tracks.append(Course.ALL_KEYS.find(key))
		else:tracks=Course.Tour.EXTRAS
	var models := range(Fleet.NAMES.size()) if approaches or "--fleet" in args else Profile.CAPTAINS
	if "--one" in args: models=[Profile.CAPTAINS[0]]
	for id in tracks:
		Profile.track=id
		for model in models:
			Profile.cars[0]=model
			practice(id,model)
	if approaches:print("Approaches ",launches," graded departures, ",int(early_line)," early line")
	print("Practice ",starts," races, ",flights," jumps, ",missed," off deck, ",failures," failures")
	quit(1 if failures else 0)
