extends SceneTree
## Drive the combinations of the route book from the actual grid, including
## timed shortcuts. Issue ordinary control commands at 30 Hz. Record entry
## only after the actual divide. A short ramp counts when the car has
## physically left its lip. Three-way forks have their own third option.
const Plan = preload("res://tests/line_plan.gd")
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Objects = preload("res://race/objects.gd")
const DT := 1./120.
var choices := 0
var paths := 0
var failures := 0
var unlocked := 0
var trace := false


func drive(id: int, course: Course, mask: int) -> void:
	paths+=1
	var plan:=Plan.new(course,mask)
	var decisions:=plan.decisions
	var step:=plan.step
	var needed:=plan.needed
	var lips:=plan.lips
	var props := Objects.new()
	props.build(course,1)
	var d := Driver.new(course,0,Profile.CAPTAINS[0],true,false)
	for tick in 359:
		d.input.gas=float(tick>315)
		d.grid_step(DT,3.-(tick+1)*DT)
	d.release_grid()
	var passed := {}
	# The longest tracks exceed 10 km. Keep the same minimum average pace
	# on those as on the original 8 km runs, at the same physics rate.
	var max_ticks := maxi(20000,ceili(course.length_m/(48.*DT)))
	for tick in max_ticks:
		var clock := (tick+1)*DT
		props.traffic.advance(DT)
		if tick%4==0: plan.steer(d)
		var prev := d.road_id
		d.step(DT,clock)
		course.update_gate_occupancy([d],clock)
		if d.missed_time<=0.: props.collect(d,d.previous_distance)
		var edge := d.road()
		if trace and prev!=edge.id:
			print(" @ ",edge.id," t ",snappedf(clock,.01)," lane ",snappedf(d.lane,.1)," v ",snappedf(d.speed,.1)," nx ",snappedf(d.nitro,.1)," wheels ",d.wheels," missed ",d.missed_jumps)
		if lips.has(prev) and edge.height and not passed.has(prev):
			var ramp := course.roads[prev]
			passed[prev]=ramp.exits.has(edge.id)
			if ramp.gate:
				if ramp.gate.free or ramp.gate.released<0. or ramp.gate.closed(clock):
					passed[prev]=false
				else: unlocked+=1
		if decisions.has(edge.id) and not passed.has(edge.id) and not lips.has(edge.id):
			if absf(edge.local_m(fposmod(d.distance,course.length_m))/edge.length-.5)<.05:
				passed[edge.id]=true
				if edge.gate:
					if edge.gate.closed(clock) or edge.gate.free or edge.gate.released<0.:
						passed[edge.id]=false
					else: unlocked+=1
		if d.finish>0.: break
	var ok := d.finish>0. and d.missed_jumps==0 and passed.size()==step and d.wheels>=needed
	for edge in decisions:
		if passed.get(edge,false)!=decisions[edge]: ok=false
	if ok: choices+=step
	else:
		failures+=1
		print("MISSED ",id," ",mask," expected ",decisions," drove ",passed," wheels ",d.wheels,"/",needed," off ",d.missed_jumps," finished ",d.finish)
	props.free()


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.mode=Profile.QUICK
	Profile.players=1
	Profile.settings.laps=1
	Profile.laps=1
	Profile.steering[0]=1
	var args := OS.get_cmdline_user_args()
	trace="--trace" in args
	for id in Course.Tour.EXTRAS:
		if args.has("--track") and id!=int(args[args.find("--track")+1]): continue
		Profile.track=id
		var course := Course.new(id)
		var paths_here := Plan.variants(course)
		for mask in paths_here:
			if args.has("--mask") and mask!=int(args[args.find("--mask")+1]): continue
			drive(id,course,mask)
		print("TRACK ",id," ",paths," laps, ",choices," route decisions, ",failures," failures")
	print("LINES ",paths," laps, ",choices," route decisions, ",unlocked," timed shortcuts, ",failures," failures")
	quit(int(failures>0))
