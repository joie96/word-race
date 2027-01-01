extends SceneTree
## Exercise contacts at racing speed, each marker on its native cross section.
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Traffic = preload("res://world/traffic.gd")
const Profile = preload("res://core/profile.gd")
const DT := 1./120.
var checks := 0
var bad := 0
var stops := 0
var posts := 0
var rebounds := 0
var banked := 0
var measured := false
var loose_hits := [0,0]


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		if bad<10: printerr("ERROR ",what)
		bad += 1


func hit(c: Course,traffic: Traffic,index: int) -> void:
	traffic.reset()
	var p := traffic.pieces[index]
	if p.heavy: stops += 1
	else: posts += 1
	var d := Driver.new(c,0,index%37,true,true)
	var r := c.roads[int(p.location.z)]
	var name := "%s %d #%d"%[c.KEYS[c.id],r.id,index]
	if p.frame.basis.y.y<.965: banked+=1
	d.distance = r.at(maxf(.02,p.location.x-4.))
	d.lane = p.location.y
	d.road_id = r.id
	d.speed = 78.
	d.input.gas = 1.
	d.input.boost = index%2!=0
	if d.input.boost: d.nitro = d.tank_capacity
	var last := d.speed
	var multiple := false
	for tick in 9:
		d.step(DT,(tick+1)*DT)
		last = d.speed
		multiple = d.impact_time>0.
		traffic.contact(d)
		if p.age>=0.: break
	expect(p.age>=0. and d.knocked>0 and not p.stamp.visible,name+" hit")
	expect(c.cleared_markers[index]==1,name+" AI sees the open gap")
	expect(p.velocity.is_finite() and p.velocity.dot(p.frame.basis.y)>0.,name+" launched")
	var minimum := (.09 if p.heavy else .027)*(.5 if multiple else 1.)
	expect(d.speed<=last*(1.-minimum) and d.speed>last*.67 and d.contact_this_step,name+" response at "+str(last)+" to "+str(d.speed))
	var count := d.knocked
	traffic.contact(d)
	expect(d.knocked==count,name+" no second hit")
	var valid := true
	var landed := false
	for tick in 212:
		traffic.advance(DT)
		if p.touching and not landed:
			landed=true
			second_car(c,traffic,index)
		valid = valid and p.part.transform.is_finite()
	if landed: rebounds+=1
	expect(valid and traffic.moving.is_empty() and not p.part.visible,name+" clears the track")
	traffic.reset()
	expect(p.part.visible and p.stamp.visible and p.part.transform==p.frame,name+" returned")
	expect(c.cleared_markers[index]==0,name+" AI sees restored marker")


func impulse_samples(c: Course,traffic: Traffic) -> void:
	var d := Driver.new(c,0,20,true,true)
	var measures := {}
	for p in traffic.pieces:
		if measures.has(p.heavy): continue
		var ratios := []
		for mass in [.79,1.09,1.48]:
			d.mass=mass
			for dx in [0.,1.,-1.]:
				var expected := 0.
				for scenario in 4:
					p.reset()
					d.speed=80.
					d.side_kick=0.
					d.impact_time=.09 if scenario==3 else 0.
					d.boosting=scenario==1
					d.surge=float(scenario==2)
					p.kick(d,Vector2(dx*(d.hull.x+(1.35 if p.heavy else .46))*.89,d.hull.z))
					var loss := 1.-d.speed/80.
					var out := p.frame.basis.x.dot(p.velocity)
					expect(loss>0. and loss<.2,"Always slow down, including chained hits")
					expect(is_zero_approx(d.side_kick) and absf(out)<.001 if dx==0. else d.side_kick*dx<0. and out*dx>0.,"Predictable contact direction")
					if not scenario:
						expected=loss
						ratios.append(loss)
					elif scenario==3: expect(loss<expected,"Repeated hit is damped")
					else: expect(is_equal_approx(loss,expected),"No boost immunity")
		expect(ratios[0]>ratios[3] and ratios[3]>ratios[6],"Heavy car resists obstacles")
		for i in [0,3,6]:
			expect(ratios[i]>ratios[i+1] and is_equal_approx(ratios[i+1],ratios[i+2]),"Glancing hit is lighter and symmetric")
		p.reset()
		d.crest.height=2.1
		expect(not p.reachable(d),"Clears the obstacle")
		d.crest.height=0.
		expect(p.reachable(d),"Back on road")
		measures[p.heavy]=ratios[3]
	if measures.size()==2:
		expect(measures[true]>2.*measures[false],"Barrier costs more than a cone")
		print("Direct hit at 288 km/h ",snappedf(288.*measures[false],.1)," km/h cone, ",snappedf(288.*measures[true],.1)," km/h barrier")
		measured=true


# Catch an actual rotating piece on its first rebound. Its authored
# position may already be dozens of metres behind the following driver.
func second_car(c: Course,traffic: Traffic,index: int) -> void:
	var p:=traffic.pieces[index]
	var r:=c.roads[int(p.location.z)]
	var q:=r.local_point(p.center,minf(r.length,p.location.x+21.))
	if q.x<5. or q.x>=r.length-.3 or absf(q.y)>r.side_width(q.x,q.y)-1.: return
	if p.center.distance_to(r.sample(q.x,q.y).origin)>1.33: return
	if p.center.distance_to(p.frame.origin)<8. or p.age>=1.12: return
	var follower:=Driver.new(c,1,index%37,true,true)
	follower.distance=r.at(q.x-2.)
	follower.road_id=r.id
	follower.lane=q.y
	follower.speed=82.
	follower.boosting=index%2==0
	var old:=follower.speed
	var frame:=follower.pose()
	var age:=p.age
	var velocity:=p.velocity
	var label:="%s %d #%d second "%[c.KEYS[c.id],r.id,index]
	# Neither the first driver nor a car on the other deck can be
	# charged for this rebound. A piece pulling away is harmless too.
	var driver:=Driver.new(c,0,index%37,true,true)
	driver.distance=follower.distance
	driver.road_id=r.id
	driver.lane=q.y
	driver.speed=old
	p.loose_contact(driver,driver.pose())
	expect(driver.speed==old and not driver.knocked,label+"first driver")
	follower.crest.active=true
	follower.crest.height=4.8
	p.loose_contact(follower,follower.pose())
	expect(follower.speed==old and not follower.knocked,label+"above")
	follower.crest.reset()
	p.velocity=-frame.basis.z*116.
	p.loose_contact(follower,frame)
	expect(follower.speed==old and not follower.knocked,label+"receding")
	p.velocity=velocity
	p.loose_contact(follower,frame)
	if follower.knocked==0:
		# Not every cross section at two metres actually touches.
		return
	expect(follower.speed<old and follower.speed>old*.88 and follower.contact_this_step,label+"speed")
	expect(p.velocity!=velocity and p.age==age and traffic.moving.count(p)==1,label+"one trajectory")
	p.touching=true
	var after:=follower.speed
	p.loose_contact(follower,frame)
	expect(follower.speed==after and follower.knocked==1,label+"one hit")
	p.touching=false
	loose_hits[int(p.heavy)]+=1


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.laps = 3
	run.call_deferred()


func run() -> void:
	for id in Course.NAMES.size():
		var c := Course.new(id)
		var traffic := Traffic.new()
		root.add_child(traffic)
		traffic.build(c)
		for index in traffic.pieces.size(): hit(c,traffic,index)
		if not measured: impulse_samples(c,traffic)
		traffic.queue_free()
		await process_frame
	expect(measured and stops==228 and posts==281,"marker total")
	expect(rebounds>0 and banked>0,"tilted deck and rebound")
	print("Follow-up contacts after rebound: ",loose_hits)
	expect(loose_hits[0]>0 and loose_hits[1]>0,"Loose cones and barriers both slow a following car")
	print(stops," barriers, ",posts," cones, ",banked," banked, ",rebounds," rebounds, ",checks," checks, ",bad," failures")
	quit(bad)
