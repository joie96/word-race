extends SceneTree
## Check the same gate, car and traffic data as the race. No GPU or user profile.
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Traffic = preload("res://world/traffic.gd")
const Profile = preload("res://core/profile.gd")
const DT := 1./120.
var failures := 0
var checks := 0
var fronts := 0
var departures := 0
var longest := 0.
var markers := 0
var wall_gap := INF
var panel_gap := INF
var committed := 0


func expect(ok: bool,reason: String) -> void:
	checks += 1
	if ok: return
	if failures<12: push_error(reason)
	failures += 1


func expiry(c: Course,r: Course.Road,label: String) -> void:
	var a := Driver.new(c,0,1,true,true)
	var b := Driver.new(c,1,24,false,true)
	var gate := r.entrance
	c.start_switches(false)
	a.road_id = r.id
	a.distance = r.at(r.field_m-3.)
	b.road_id = r.id
	b.distance = r.at(maxf(0.,r.field_m-11.))
	c.update_gate_occupancy([a,b],1.)
	expect(gate.closed(1.),label+"approach cannot open a closed gate")
	gate.expiry = 2.
	c.update_gate_occupancy([a,b],2.-DT)
	expect(not gate.closed(2.),label+"open at expiry")
	a.distance = r.at(r.field_m+1.5)
	c.update_gate_occupancy([a],2.)
	expect(not gate.closed(2.),label+"rear axle still in doorway")
	a.distance = r.at(r.field_m+a.bound+.5)
	c.update_gate_occupancy([b,a],2.+DT)
	expect(not gate.closed(2.+DT),label+"stationary AI holds gate")
	b.distance = r.at(r.field_m+b.bound+.5)
	c.update_gate_occupancy([a,b],2.1)
	expect(gate.closed(2.1),label+"rearm as soon as both have cleared")
	b.distance = r.at(r.field_m-5.)
	c.update_gate_occupancy([b],2.2)
	expect(gate.closed(2.2),label+"cannot reopen by proximity")
	gate.expiry = 3.
	b.speed = 102.
	var entry := r if r.field_m>=25. else c.roads[r.entries[0]]
	b.road_id = entry.id
	b.distance = entry.at(r.field_m-25.+(0. if entry==r else entry.length))
	c.update_gate_occupancy([b],3.-DT)
	expect(not gate.closed(3.),label+"fast approach protected before fork")
	b.missed_time = .5
	c.update_gate_occupancy([b],3.)
	expect(gate.closed(3.),label+"no invisible driver holding panel")
	b.missed_time = 0.
	b.speed = 0.
	gate.expiry = 4.
	c.update_gate_occupancy([b],4.-DT)
	expect(gate.closed(4.),label+"stationary car 25 m away does not hold")
	if r.action=="ramp" and r.field_m>=36.:
		# A car can already be on the launch road when the timer runs
		# out. Exercise the last 0.8 s as on Magma Switch and Sunken Grid.
		b.road_id = r.id
		b.distance = r.at(r.field_m-35.)
		b.speed = 54.
		gate.expiry = 5.
		c.update_gate_occupancy([b],5.-DT)
		expect(not gate.closed(5.),label+"already committed to the ramp")
		b.distance=r.at(r.field_m+b.bound+.5)
		c.update_gate_occupancy([b],5.)
		expect(gate.closed(5.),label+"close after clearing the ramp")
		committed+=1
	c.start_switches(false)


func leave(c: Course,r: Course.Road,side: float,label: String,model: int,power: float,lane: float) -> void:
	var d := Driver.new(c,0,model,true,true)
	d.road_id = r.id
	d.distance = r.at(r.field_m-4.)
	d.lane = lane*side
	d.speed = 82.
	d.input.gas = 1.
	var start := -1
	var peak := 0.
	var exit_tick := -1
	var low := r.field_m
	for i in 600:
		var before := d.pose().origin
		d.step(DT,5.+DT*i)
		peak = maxf(peak,before.distance_to(d.pose().origin))
		if d.road_id==r.id:
			if d.field_contact and start==-1:
				start = i
				d.input.steer = side*power
			if start>=0: low = minf(low,r.local_m(d.distance))
		elif exit_tick==-1:
			exit_tick = i
			d.input.steer = 0.
		if exit_tick>=0 and d.speed>18.: break
	var elapsed := (exit_tick-start)*DT
	longest = maxf(longest,elapsed)
	expect(start>=0 and exit_tick>start and elapsed<3.6 and d.speed>17. and d.road_id!=r.id,label+"steer out with throttle")
	expect(r.field_m-low<5. and peak<1. and d.missed_jumps==0 and d.reentry<=0.,label+"no reset or long reverse")
	departures += 1


func obstacles(c: Course) -> void:
	var tr := Traffic.new()
	tr.build(c)
	expect(c.cleared_markers.size()==tr.pieces.size(),str(c.track_id)+" physical markers match the exported course")
	for p in tr.pieces:
		markers += 1
		var box := p.part.mesh.get_aabb()
		var road := c.roads[int(p.location.z)]
		if road.wall and road.gate:
			for corner in 8:
				var pos := road.local_point(p.frame*box.get_endpoint(corner),p.location.x)
				wall_gap = minf(wall_gap,road.wall_foot(pos.x)-road.wall*pos.y)
		for front in c.fronts:
			var s := front.field_m
			var b := front.sample(s).affine_inverse()*p.frame*box
			var width := front.side_width(s,1.)+front.side_width(s,-1.)+.2
			var panel := AABB(Vector3(-front.side_width(s,-1.)-.1,-.16,-.1),Vector3(width,5.3,.2))
			var delta := (panel.position-b.end).max(b.position-panel.end)
			panel_gap = minf(panel_gap,delta[delta.max_axis_index()])
		for q in tr.pieces:
			if q==p: break
			var b := p.frame.affine_inverse()*q.frame*q.part.mesh.get_aabb()
			expect(not b.intersects(box),str(c.id)+" overlapping props")
	tr.free()


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.laps = 3
	var tour := "--tour" in OS.get_cmdline_user_args()
	for id in Course.Tour.ACTIVE if tour else range(Course.NAMES.size()):
		var c := Course.new(id)
		for r in c.fronts:
			var label := "%d/%d "%[id,r.id]
			var side := 1. if r.rails[0].y<.5 else -1.
			var s := r.field_m
			expect(s>4. and r.guard(s-.01,side)==0. and r.guard(s+.01,side)>.001,label+"panel flush with emerging rail")
			expiry(c,r,label)
			leave(c,r,side,label,1,.34,0.)
			leave(c,r,side,label,12,.55,-2.5)
			leave(c,r,side,label,24,1.,2.5)
			fronts += 1
		obstacles(c)
	print("Covered ",committed," long ramp entrances")
	expect(fronts==(91 if tour else 33) and markers==(1085 if tour else 509),"Every front and all obstacles")
	if tour:expect(committed==67,"All longer ramp entrances")
	expect(wall_gap>.30 and panel_gap>.24,"Clear of both bank and ramp closures")
	print("CLEARANCE %d fronts, %d exits (max %.2fs), %d objects (wall %.2fm, ramp %.2fm), %d checks, %d failures"%[
			fronts,departures,longest,markers,wall_gap,panel_gap,checks,failures])
	quit(failures)
