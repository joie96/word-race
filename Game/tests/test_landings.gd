extends SceneTree
## Race each affected approach from the grid with and without driver boost.
## Record all contacts, including those after the wheels first touch down.
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Props = preload("res://race/objects.gd")
const Pilot = preload("res://tests/pilot.gd")
const DT := 1./120.
const EXITS := {"u06":1,"u10":1,"s09":2,"v10":1}
var failures := 0
var runs := 0
var total := 0


func drive(id: int, model: int, boost: bool, target: int) -> void:
	var track:=Course.new(id)
	var props:=Props.new()
	props.build(track,1)
	var car:=Driver.new(track,0,model,true,true)
	for tick in 359:
		car.input.gas=float(tick>315)
		car.grid_step(DT,3.-(tick+1)*DT)
	car.release_grid()
	var jumps:=0
	var complete:=false
	for tick in 6000:
		var t:=(tick+1)*DT
		props.traffic.advance(DT)
		if tick%8==0:
			Pilot.command(car,props,9)
			if not boost: car.input.boost=false
		var previous:=car.flight
		car.step(DT,t)
		if car.flight<0. and previous>=0.: jumps+=1
		if jumps>=target and car.air.contact_age>=1.88:
			complete=true
			break
		if car.missed_jumps>0: break
		track.update_gate_occupancy([car],t)
		if car.missed_time<=0.: props.collect(car,car.previous_distance)
	runs+=1
	total+=jumps
	if not complete or jumps!=target or car.rail_contacts!=0 or car.missed_jumps!=0:
		failures+=1
		push_error("%s vehicle %d boost %s jumps %d/%d rail %d miss %d at %.1f" % [
			Course.ALL_KEYS[id],model,boost,jumps,target,car.rail_contacts,car.missed_jumps,car.distance])
	props.free()


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.mode=Profile.TRIAL
	Profile.laps=1
	Profile.settings.laps=1
	Profile.players=1
	Profile.steering[0]=0
	for key in EXITS:
		var id:int=Course.ALL_KEYS.find(key)
		Profile.track=id
		for model in Profile.Fleet.NAMES.size():
			Profile.cars[0]=model
			for boost in [false,true]:
				drive(id,model,boost,EXITS[key])
		print(key," completed, cumulative failures ",failures)
	print("Approach runs ",runs," landings ",total,", ",failures," failures")
	quit(1 if failures>0 or runs==0 else 0)
