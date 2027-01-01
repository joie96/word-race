extends SceneTree
## Exercise each wheel and every linked entrance at physical speed, including
## expiry, two drivers approaching at once, wall riding and the three-way split.
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Profile = preload("res://core/profile.gd")
const DT := 1./120.
var total := 0
var paths := 0
var checks := 0
var failed := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		printerr("ERROR ",what)
		failed += 1


func at(c: Course,e: Course.Road,s: float,x: float,slot := 0) -> Driver:
	var d := Driver.new(c,slot,1,true,true)
	d.distance = e.at(s)
	d.lane = x
	d.road_id = e.id
	d.speed = 79.
	d.input.gas = 1.
	if e.height:
		d.flight = s/e.length
		d.air_rate = d.speed
		d.air_time = e.length/d.speed
	return d


func test_entry(c: Course,gate: Course.Road,time: float,passable: bool,info: String) -> void:
	if gate.wall:
		var s := 37.
		var run := at(c,gate,s,gate.wall*(gate.width(s)+6.),2)
		run.step(DT,time)
		var limit := gate.width(s)
		expect((run.lane*gate.wall>limit)==passable,info+" wall")
		if passable:
			run.step(DT,gate.gate.expiry+.55)
			expect(run.lane*gate.wall>limit,info+" no closing underneath")
		return
	for i in gate.entries:
		var before := c.roads[i]
		var side := before.exits.find(gate.id)*2./(before.exits.size()-1)-1.
		var d := at(c,before,before.length-.35,side*4.,1)
		d.step(DT,time)
		expect(d.message.is_empty(),info+"no branch or shortcut banner")
		expect((d.road_id==gate.id)==passable,info+" entrance "+str(gate.id))
		expect(before.exits.has(d.road_id) and d.speed>33.,info+" always has an exit")


func test_wheel(c: Course,s: Course.Relay) -> void:
	var src := c.roads[s.origin]
	# A pickup high on a second locked wall requires its own access.
	# The fixture below starts up on that surface, after the first wheel.
	if src.wall and src.gate and absf(s.lane)>12.: src.gate.expiry = 14.
	var info := "%s %d@%.1f -> %s "%[c.ALL_KEYS[c.track_id],s.origin,s.station,s.targets]
	for i in s.targets:
		test_entry(c,c.roads[i],2.,false,info+"closed")
		paths += 1
	var miss := at(c,src,s.station-.22,s.lane+(-4.5 if s.lane>0 else 4.5))
	miss.step(DT,3.)
	expect(miss.wheels==0 and s.closed(3.),info+"must aim for pickup")
	var d := at(c,src,s.station-5.,s.lane)
	for tick in 10: d.step(DT,4.+tick*DT)
	expect(d.wheels==1 and d.last_wheel==s,info+"activation")
	expect(absf(s.expiry-s.released-s.duration)<.001,info+"duration")
	var rival := at(c,src,s.station-.31,s.lane,2)
	rival.step(DT,4.2)
	expect(rival.wheels==0,info+"single pickup")
	for i in s.targets:
		var gate := c.roads[i]
		test_entry(c,gate,s.expiry-.09,true,info+"shared with another driver")
		test_entry(c,gate,s.expiry+.3,false,info+"expiry")
	var after := at(c,src,s.station-.1,s.lane,1)
	after.step(DT,s.expiry+.6)
	expect(after.wheels==1,info+"respawn")


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.laps = 3
	for id in Course.Tour.ACTIVE:
		var c := Course.new(id)
		for row in c.tour.get("half",[]):
			var lip := c.roads[int(row[0])]
			if not lip.gate or not lip.entries.has(lip.gate.origin): continue
			# The red panel sits at the start of the actual divider, beyond
			# the logical split. Allow at least 0.75 s to pass at 90 m/s.
			var source := c.roads[lip.gate.origin]
			var gap := source.length-lip.gate.station
			var label := "%s %d "%[c.ALL_KEYS[id],lip.id]
			expect(gap>29.9 and gap+lip.field_m>=67.5,label+"room to miss a wheel")
			expect(absf(lip.gate.lane)>3.01,label+"centre line bypasses wheel")
		for s in c.switches:
			c.start_switches(false)
			test_wheel(c,s)
			total += 1
		c.start_switches(true)
		for s in c.switches:
			for i in s.targets: test_entry(c,c.roads[i],3.,true,"time trial")
	expect(total==118 and paths==125,"switches across 56 physical courses")
	print("SWITCHES ",total," wheels ",paths," entrances ",checks," checks ",failed," failures")
	quit(failed)
