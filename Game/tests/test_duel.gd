extends SceneTree
## Shared start line, camera-specific non-contact rivals and independent pickups.
const Profile = preload("res://core/profile.gd")
const Driver = preload("res://race/driver.gd")
const Race = preload("res://race/race.gd")
const Pilot = preload("res://tests/pilot.gd")
const Seating = preload("res://race/seating.gd")
const Course = preload("res://race/course.gd")
const Props = preload("res://race/objects.gd")
const DT := 1./120.
var failures := 0
var checks := 0


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.settings.quality = 0
	Profile.settings.laps = 1
	Profile.mode = Profile.MULTI_TRIAL
	Profile.players = 4
	run.call_deferred()


func expect(condition: bool,reason: String) -> void:
	checks+=1
	if condition: return
	if failures<12: push_error(reason)
	failures+=1


func fire_wheels() -> void:
	var total := 0
	for id in Course.NAMES.size():
		var c := Course.new(id)
		var props := Props.new()
		root.add_child(props)
		props.build(c,4)
		expect(not props.traffic.course and props.shortcuts.plates.is_empty(),"no traffic or switching gates in local time trials")
		expect(props.shortcuts.wheels.size()==c.switches.size()*4,"four independent views per wheel")
		for i in c.switches.size():
			var w := c.switches[i]
			var src := c.roads[w.origin]
			total+=1
			var cars: Array[Driver] = []
			for slot in [2,0,3,1]:
				var d := Driver.new(c,slot,slot,true,true)
				d.lane = w.lane
				d.race_time = 3.
				d.nitro = 0.
				d._activate(src,w.station)
				d._activate(src,w.station)
				expect(d.wheels==1 and is_equal_approx(d.nitro,13.*d.charge_rate) and not w.closed(3.),"all seats get exactly one charge from the same pickup")
				expect(d.message=="FIRE WHEEL   +%d NX"%roundi(13.*d.charge_rate),"wheel reports individual charge")
				props.shortcuts.advance(DT,3.4)
				for k in 4:
					var wheel := props.shortcuts.wheels[i*4+k]
					expect(wheel.visible==w.available(3.4,k) and wheel.get_child(0).layers==(2<<k),"pickup visibility per seat")
				cars.append(d)
			for d in cars:
				d.race_time = 3.01+w.duration
				d._activate(src,w.station)
				expect(d.wheels==2 and is_equal_approx(d.nitro,26.*d.charge_rate),"each seat has its own cooldown")
				d.nitro=d.tank_capacity-3.
				d.race_time+=w.duration+.1
				d._activate(src,w.station)
				expect(d.wheels==3 and d.nitro==d.tank_capacity and d.message=="FIRE WHEEL   +3 NX  •  FULL","wheel credits remaining space")
				d.race_time+=w.duration+.1
				d._activate(src,w.station)
				expect(d.wheels==4 and d.nitro==d.tank_capacity and d.message=="FIRE WHEEL   TANK FULL","no phantom credit when full")
		props.free()
	print("Independent fire wheels ",total)


func start(count: int) -> Race:
	Profile.mode = Profile.MULTI_TRIAL
	Profile.players = count
	Profile.track = 1
	Profile.steering.fill(0)
	Profile.cars = [0,0,1,25]
	Seating.begin(3,[3,7,9])
	for i in count-1: Seating.join([-1,9,7][i])
	var race := preload("res://race/race.tscn").instantiate() as Race
	root.add_child(race)
	race.set_physics_process(false)
	race.input_enabled = false
	race.countdown = 0.
	return race


func rival_geometry(r: Race,d: Driver) -> void:
	var film := r.rivals.materials[d.slot]
	var others := (((1<<r.drivers.size())-1)<<1) & ~(2<<d.slot)
	var sources := 0
	var copies := 0
	var casters := 0
	for part: MeshInstance3D in d.rig.body.find_children("*","MeshInstance3D",true,false):
		if not part.mesh: continue
		if part.material_override==film:
			copies+=1
			var original := part.get_parent() as MeshInstance3D
			expect(original!=null and original.mesh==part.mesh and original.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"rivals only copy visible car parts")
			expect(part.layers==others and part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"non-shadowing rival only appears in the other views")
		elif part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			casters+=1
		else:
			sources+=1
	expect(casters==5,"one chassis and four wheel shadows on the original")
	expect(copies==sources and copies>0,"one rival copy per visible part")


func overlap(count: int) -> void:
	var r := start(count)
	expect(r.drivers.size()==count and not r.ghost and r.rivals!=null and not r.trial,"only the local racers")
	expect(Profile.laps==3,"time trials always use three laps")
	for d in r.drivers:
		rival_geometry(r,d)
		expect(d.human and d.lane==0. and d.distance==0. and d.road_id==r.course.first,"same starting line")
		d.input.gas = 1.
		expect(r.cameras[d.slot].cull_mask==(1|(2<<d.slot)),"each camera sees its own model")
		r.props.take(d,0)
		expect(d.rings==1 and not (r.props.rings[0].layers & (2<<d.slot)),"one ring per seat")
	expect(not r.props.rings[0].visible,"all players collected their ring")
	for i in 740: r._physics_process(DT)
	r._process(0.)
	expect(absf(r.drivers[0].distance-r.drivers[1].distance)<.001 and absf(r.drivers[0].lane-r.drivers[1].lane)<.001,"two identical cars pass through one another")
	var deck := r.stage.deck
	var footprint: Vector4i = deck.surface.get_shader_parameter("contact_by_seat")
	for j in count: expect(footprint[j]==j+1,"own shadow at each seat")
	r.drivers[0].rig.hide()
	r._process(0.)
	for mat in [deck.surface,deck.glass,r.props.panel_finish]:
		if not mat: continue
		footprint=mat.get_shader_parameter("contact_by_seat")
		expect(not footprint.x and footprint.y==1,"ghost footprint removal without misassigning another car")
	r.drivers[0].rig.show()
	var opacity: Vector4 = r.rivals.materials[0].get_shader_parameter("opacity")
	expect(is_zero_approx(opacity[1]),"ghost fades when overlapped")
	for d in r.drivers: expect(not d.car_contacts,"no vehicle collisions")
	r.drivers[0].finish = r.elapsed
	for i in 3750: r._physics_process(DT)
	expect(not r.finished and r.remaining<0.,"no 30 second timeout in a time duel")
	expect(r.huds[0].watching and r.cameras[0].cull_mask==r.cameras[r.huds[0].watching.slot].cull_mask,"spectator sees the watched player's opaque car")
	r.free()


func full_race() -> void:
	Profile.track = 1
	Profile.record("trial",101.)
	Profile.record("lap",46.)
	Profile.record("race",154.)
	var r := start(2)
	for i in 39000:
		if i%8==0:
			for d in r.drivers:
				if not d.finish and (d.slot==1 or i>180): Pilot.command(d,r.props,1,true)
		r._physics_process(DT)
		if r.finished: break
	expect(r.finished and r.drivers[0].finish>0 and r.drivers[1].finish>0,"both finish after three laps")
	expect(r.overlay.board.size()==2 and r.overlay.title==r.order[0].label+" WINS","fastest time wins")
	expect(r.order[0].finish<r.order[1].finish and r.overlay.summary.contains("Fastest lap"),"overall and lap times are distinct")
	expect(Profile.best("lap",1)==46. and Profile.best("race",1)==154. and Profile.best("trial",1)==101. and not Profile.medals[1],"no solo record writes")
	for d in r.drivers:
		expect(d.lap_times.size()==3,"all three timed laps")
		var times := Array(d.lap_times)
		expect(absf(times.reduce(func(a,b): return a+b,0.)-d.finish)<.00001,"splits cover the race")
		expect(times.min()==d.best_lap,"highlight personal best")
	print("Duel times ",r.drivers[0].finish," and ",r.drivers[1].finish)
	r.free()


func joint_places() -> void:
	var r := start(4)
	for d in r.drivers:
		d.finish=[107.1114,107.1116,107.1111,107.1119][d.slot]
		d.best_lap=[34.1111,35.,34.1114,34.8][d.slot]
		d.lap_times=PackedFloat64Array([d.best_lap,36.,d.finish-36.-d.best_lap])
	r._rank()
	r._result()
	expect(r.overlay.title=="TIE","shared first down to a millisecond")
	expect(r.overlay.summary.contains("P1 + P3"),"all fastest drivers")
	for d in r.drivers: expect(d.rank==(1 if d.slot%2==0 else 3),"joint places and skipped rank")
	r.free()


func run() -> void:
	fire_wheels()
	joint_places()
	for count in range(2,5):
		overlap(count)
		await process_frame
	full_race()
	Seating.clear()
	await process_frame
	print("Local time trial ",checks," checks, ",failures," failures")
	quit(int(failures>0))
