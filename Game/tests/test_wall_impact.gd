extends SceneTree
## Drive into the rendered end rail and take the clear line on the same road.
## Compare both walls and three wheelbases without audio or camera effects.
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Pilot = preload("res://tests/pilot.gd")
const DT := 1./120.
var bad := 0
var checks := 0
var panels := 0
var strikes := 0
var minimum := 1.
var maximum := 0.
var sounds := 0


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if bad<18: printerr("FAIL ",reason)
	bad+=1


func sound(event: String) -> void:
	if event=="bump": sounds+=1


func test(c: Course,e: Course.Road,car_id: int) -> void:
	var direction := float(e.wall)
	var s := e.length*.5
	var label := "%s %d #%d "%[Course.ALL_KEYS[c.track_id],e.id,car_id]
	if e.gate: e.gate.expiry = 100.
	# Hold a free wall lane under a taper without tyre slip. The upper rail
	# is still several metres away, so progress itself cannot drag it down.
	while s<e.length-3. and absf(e.lift(s))>.76: s+=.46
	var car := Driver.new(c,0,car_id,true,true)
	car.distance=e.at(s)
	car.road_id=e.id
	car.speed=77.
	car.steering_help=0
	car.lane=(e.wall_top(s)-9.)*direction
	var before := car.lane
	car.travel=car.speed*Driver.Dynamics.ROAD_RATE*DT
	car._ground_distance(e,s,e.sample(s,car.lane).basis)
	expect(car.lane==before,label+"no transport")
	car._confine(e,s,DT)
	expect(car.rail_contacts==0 and car.lane==before,label+"free lane")
	car.input.gas=1.
	car.cue.connect(sound)
	var count := sounds
	var hit := false
	var initial := car.speed
	for tick in 650:
		var old := car.speed
		car.step(DT,tick*DT)
		if car.rail_contacts>0 and not hit:
			var at := e.local_m(fposmod(car.distance,c.length_m))
			var contact := car.guard_contact(e,at,direction)
			var loss := (old-car.speed)/old
			minimum=minf(minimum,loss)
			maximum=maxf(maximum,loss)
			expect(car.road_id==e.id and contact.y<-.12,label+"slope")
			expect(absf(contact.x-absf(car.lane))<.38,label+"on surface")
			expect(car.impact_strength>.5 and loss>.13,label+"front impact %.3f"%loss)
			expect(direction*car.lateral_speed<0. and sounds>count,label+"reaction")
			hit=true
			strikes+=1
		if car.road_id!=e.id: break
	expect(hit,label+"missed normal contact")
	expect(car.road_id!=e.id and car.speed>initial*.09,label+"stuck")
	expect(car.rail_contacts<4 and car.missed_jumps==0,label+"repeat or reset")
	# Flat deck is never blocked by the closing bank.
	var clear := Driver.new(c,0,car_id,true,true)
	clear.distance=e.at(s)
	clear.speed=minf(75.,Pilot.bend_limit(clear,s,0.))
	clear.road_id=e.id
	clear.input.gas=1.
	clear.lane=0.
	for tick in 320:
		var station := e.local_m(clear.distance)
		clear.input.brake=0.
		clear.input.gas=1.
		Pilot.brake_for_bend(clear,station,0.)
		clear.input.steer=clear.aim_at(e,station,0.)
		clear.step(DT,tick*DT)
		if clear.road_id!=e.id: break
	expect(clear.rail_contacts==0 and clear.road_id!=e.id,label+"flat passage")


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.mode=Profile.QUICK
	Profile.players=1
	Profile.steering[0]=0
	for id in Course.Tour.CLASSIC+Course.Tour.EXTRAS:
		var c := Course.new(id)
		for e in c.roads:
			if not e.wall: continue
			panels+=1
			for i in [1,3,28]: test(c,e,i)
	expect(panels>=12 and strikes==panels*3,"one distinct physical strike per approach")
	print("BANK EXIT %d panels, %d strikes, loss %.3f..%.3f, %d checks, %d failures"%[panels,strikes,minimum,maximum,checks,bad])
	quit(int(bad>0))
