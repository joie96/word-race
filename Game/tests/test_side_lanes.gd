extends "res://tests/test_tour_lines.gd"
## Start at the grid with an empty race history. For each optional side
## launch, earn the relay on the road, then try a short and a powered jump.
## Only vary the pedals and stick. No positioning or edits to the tank.
var tested := 0
var gated := 0
var cars := [0,3,19]
var shortest := INF
var longest := 0.


func approach(id: int,model: int,lip: int,far: bool) -> float:
	var course := Course.new(id)
	var ramp := course.roads[lip]
	var props := Objects.new()
	props.build(course,1)
	var d := Driver.new(course,0,model,true,false)
	var plan := Plan.new(course,0)
	# Only the selected fork and its landing are prescribed in this test.
	plan.decisions={lip:true}
	plan.decisions[course.roads[ramp.exits[0]].exits[0]]=far
	for i in 359:
		d.input.gas=float(i>315)
		d.grid_step(DT,3.-(i+1)*DT)
	d.release_grid()
	var present := false
	var crossed := false
	var touchdown := false
	var state := ""
	for tick in 22000:
		var t := (tick+1)*DT
		props.traffic.advance(DT)
		if tick%4==0: plan.steer(d)
		var prev := d.road_id
		d.step(DT,t)
		course.update_gate_occupancy([d],t)
		if d.missed_time<=0.: props.collect(d,d.previous_distance)
		if d.road_id==lip: present=true
		if prev==lip and d.flight>=0.:
			crossed=ramp.exits.has(d.road_id)
			if ramp.gate:
				crossed=crossed and not ramp.gate.free and ramp.gate.released>=0. and not ramp.gate.closed(t)
			state="v %.2f lane %.2f nx %.2f energy %.2f"%[d.lip_speed,d.lane,d.nitro,d.jump.thrust]
		if present and prev!=d.road_id and d.flight<0. and not crossed and d.distance>ramp.end: break
		if crossed and d.flight<0.:
			touchdown=true
			break
		if d.finish>0. or d.distance>ramp.end+440.:break
	var separation := d.jump.travelled
	var ok := present and crossed and touchdown and d.launch_long==far and d.missed_jumps==0
	if not ok:
		print("SIDE FAILED ",id," ",model," ",lip," ",far," entered ",present," launched ",crossed," landed ",touchdown," long ",d.launch_long," missed ",d.missed_jumps," ",state)
		failures+=1
	elif ramp.gate:gated+=1
	if trace:print("SIDE ",id," ",model," ",lip," ",far," ",state," range ",separation," lane ",d.lane," landing ",d.road_id)
	tested+=1
	props.free()
	return separation


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.mode=Profile.QUICK
	Profile.players=1
	Profile.laps=1
	Profile.settings.laps=1
	Profile.steering[0]=0
	var args:=OS.get_cmdline_user_args()
	trace="--trace" in args
	if "--model" in args:cars=[int(args[args.find("--model")+1])]
	if "--fleet" in args:cars=range(Driver.Vehicle.NAMES.size())
	for id in Course.Tour.EXTRAS:
		if "--track" in args and id!=int(args[args.find("--track")+1]):continue
		if "--cup" in args and Course.Tour.series(Course.Tour.CATALOG.find(id))!=int(args[args.find("--cup")+1]):continue
		Profile.track=id
		var course := Course.new(id)
		for row in course.tour.get("half",[]):
			var lip := int(row[0])
			var ramp := course.roads[lip]
			var fork := course.roads[ramp.entries[0]]
			if fork.to_ramp_fork!=0. or fork.ramp_saving<=0.:
				failures+=1
				push_error("Missing or ineffective shortcut on "+str([id,lip]))
			for model in cars:
				Profile.cars[0]=model
				var early := approach(id,model,lip,false)
				var late := approach(id,model,lip,true)
				var delta := late-early
				if delta<20.:
					print("RANGE FAILED ",id," ",model," ",lip," ",early," ",late)
					failures+=1
				shortest=minf(shortest,delta)
				longest=maxf(longest,delta)
		print("OPTION ",id," ",tested," trials, ",failures," failures")
	if tested==0:failures+=1
	print("SIDES ",tested," attempts, ",gated," timed, gain %.2f to %.2f m, "%[shortest,longest],failures," failures")
	quit(int(failures>0))
