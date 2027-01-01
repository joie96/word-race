extends SceneTree
## Use the same non-assisted race pilot for the classics and all new tracks.
## Sample stick commands at 15 Hz. Split low-steer intervals at any jump.
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Props = preload("res://race/objects.gd")
const Pilot = preload("res://tests/pilot.gd")
const DT := 1./120.
var failures := 0
var trace := false
# Optional offline atlas data. Sampling reads the pre-step pose without touching inputs.
var telemetry := ""

func measure(id: int,model: int) -> void:
	var track := Course.new(id)
	var props := Props.new()
	props.build(track,1)
	var car := Driver.new(track,0,model,true,true)
	for tick in 359:
		car.input.gas = float(tick>315)
		car.grid_step(DT,3.-(tick+1)*DT)
	car.release_grid()
	var total := 0
	var weak := 0
	var firm := 0
	var lean := 0.
	var run := 0
	var longest := 0
	var throttle := 0
	var changes := 0
	var sense := 0
	var held := 0
	var candidate := 0
	var samples := PackedFloat32Array()
	for tick in 36000:
		var t := (tick+1)*DT
		props.traffic.advance(DT)
		if tick%8==0:
			Pilot.command(car,props,9)
			if not telemetry.is_empty():
				var pos := car.pose().origin
				var gap := 3 if car.missed_time>0. else (2 if car.crest.active else int(car.flight>=0.))
				samples.append_array(PackedFloat32Array([pos.x,pos.y,pos.z,car.distance/track.length_m,car.input.steer,car.input.brake,car.speed*3.6,gap,car.rail_contacts,car.road_id]))
			if car.flight<0. and not car.crest.active and car.missed_time<=0.:
				var x := car.input.steer
				total+=1
				lean+=absf(x)
				if absf(x)<.16:
					weak+=1
					run+=1
					longest=maxi(longest,run)
					if trace and run%60==0: report(car,"REST%d"%run,id,model)
				else:
					run=0
				if absf(x)>=.35: firm+=1
				if car.input.brake>.03: throttle+=1
				var side:=int(signf(x)) if absf(x)>=.20 else 0
				held=held+1 if side==candidate else 1
				candidate=side
				if held>=4 and side and side!=sense:
					if sense: changes+=1
					sense=side
			else:
				run=0
				held=0
				sense=0
		var start:=car.road_id
		var miss:=car.missed_jumps
		var contacts:=car.rail_contacts
		car.step(DT,t)
		if trace:
			if car.missed_jumps>miss: report(car,"MISS%d"%start,id,model)
			if car.rail_contacts>contacts: report(car,"RAIL",id,model)
			if start!=car.road_id and car.road().height: report(car,"TAKE%d"%start,id,model)
		track.update_gate_occupancy([car],t)
		if car.missed_time<=0.: props.collect(car,car.previous_distance)
		if car.finish>0.: break
	if car.finish<=0. or not is_finite(car.finish) or total<100 or car.steering_help:
		failures+=1
		push_error("No valid unassisted finish for %d/%d"%[id,model])
	print("STICK ",JSON.stringify([Course.ALL_KEYS[id],model,total,weak,firm,lean,longest,changes,throttle,car.rail_contacts,car.missed_jumps,car.finish]))
	if not telemetry.is_empty():
		var path := telemetry.path_join("%s_%d.lap"%[Course.ALL_KEYS[id],model])
		var file := FileAccess.open(path,FileAccess.WRITE)
		if file:
			file.store_buffer(samples.to_byte_array())
			file.close()
		else:
			failures+=1
			push_error("Cannot record "+path)
	props.free()

func report(car: Driver,kind: String,id: int,model: int) -> void:
	var road:=car.road()
	print("%s %s/%d %d %.1f lane %.2f speed %.1f steer %.2f vy %.2f"%[kind,Course.ALL_KEYS[id],model,car.road_id,road.local_m(car.distance),car.lane,car.speed,car.steer,car.lateral_speed])


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.mode=Profile.TRIAL
	Profile.laps=1
	Profile.settings.laps=1
	Profile.players=1
	Profile.steering[0]=0
	var args:=OS.get_cmdline_user_args()
	trace="--trace" in args
	var tracks: Array=[]
	for value in args:
		if value.begins_with("--telemetry="):telemetry=value.trim_prefix("--telemetry=")
		if value.is_valid_int(): tracks.append(value.to_int())
	if tracks.is_empty(): tracks=Course.Tour.ACTIVE
	var fleet: Array=[Profile.CAPTAINS[0],Profile.CAPTAINS[2],Profile.CAPTAINS[4]]
	if "--all" in args: fleet=Profile.CAPTAINS
	if "--quick" in args: fleet=[Profile.CAPTAINS[0]]
	for id in tracks:
		Profile.track=id
		for model in fleet:
			Profile.cars[0]=model
			measure(id,model)
	print("Stick study ",tracks.size()*fleet.size()," laps, ",failures," failures")
	quit(1 if failures else 0)
