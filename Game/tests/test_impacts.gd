extends SceneTree
## World-space collisions, including glances through the near-parallel
## range, simultaneous squeezes and contacts between two road indices.
const Lab = preload("res://tests/lab.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Impact = preload("res://race/impact.gd")
const Hull = preload("res://race/hull.gd")
const Profile = preload("res://core/profile.gd")
var checks := 0
var failures := 0
var solver := Impact.new()
var contacts := 0
var joins := 0
var branches := 0
var worst := Vector2.ZERO


func expect(ok: bool,reason: String) -> void:
	checks += 1
	if ok: return
	if failures<14: push_error(reason)
	failures += 1


func car(c: Course,slot: int,model: int,x: float,s: float,v: Vector2) -> Driver:
	var d := Driver.new(c,slot,model,slot==0,true)
	d.lane = x
	d.distance = s
	d.previous_distance = s-.48
	d.lateral_speed = v.x
	d.speed = v.length()/Impact.RATE
	return d


func sample_hit(c: Course,model: int,side: bool,offset: float,angle: float) -> Vector4:
	var a := car(c,0,model,0.,600.,Vector2(7.,58.) if side else Vector2(0.,68.))
	var b := car(c,1,20,0.,600.,Vector2(0.,58.))
	a.heading = angle
	var delta := Vector2(-a.hull.x-b.hull.x+.5,offset) if side else Vector2(offset,-a.hull.z-b.hull.y+.5)
	# Move to the first touching position along a fixed line of travel.
	# Resolving a deep initial overlap in both axes can shift the impact
	# by a tenth of a metre between two neighbouring angle samples.
	var impact_axis := Vector2.LEFT if side else Vector2.UP
	var lo := 0.
	var hi := 1.4
	for i in 13:
		var step := (lo+hi)*.5
		var candidate := delta+impact_axis*step
		if Hull.separate(a.hull,a.yaw,b.hull,b.yaw,candidate)==Vector2.ZERO: hi=step
		else: lo=step
	delta += impact_axis*(lo-.017)
	a.lane = delta.x
	a.distance += delta.y
	a.previous_distance = a.distance-.45
	var before := Impact.velocity(a)*a.mass+Impact.velocity(b)*b.mass
	var start := a.pose().origin.distance_to(b.pose().origin)
	solver.collide([a,b])
	var after := Impact.velocity(a)*a.mass+Impact.velocity(b)*b.mass
	expect(after.distance_to(before)<.0001,"Conserved momentum for a glance")
	expect(a.car_contacts==1 and b.car_contacts==1,"Actual hull collision")
	expect(a.pose().origin.distance_to(b.pose().origin)>start,"Separated on impact")
	contacts += 1
	return Vector4(a.turn_kick,b.turn_kick,a.lateral_speed,Impact.velocity(b).y)


func glances(c: Course) -> void:
	for model in Driver.Vehicle.NAMES.size():
		for offset in [0.,.32,.88]:
			for side in [false,true]:
				var last := Vector4.ZERO
				for i in range(-150,151):
					var result := sample_hit(c,model,side,offset,i*.001)
					if i>-150:
						var k := (result-last).abs()
						worst.x = maxf(worst.x,maxf(k.x,k.y))
						worst.y = maxf(worst.y,maxf(k.z,k.w))
					last = result
	print(contacts," contacts, peak difference per .001 rad (rad/s, m/s) ",worst)
	expect(worst.x<.12 and worst.y<.14,"No transition from the face to an unrelated corner")


func crush(c: Course) -> void:
	var peak := Vector2.ZERO
	for side in [false,true]:
		for order in [[0,1,2],[0,2,1],[1,0,2],[1,2,0],[2,0,1],[2,1,0]]:
			var mid := car(c,1,20,0.,400.,Vector2(0.,60.))
			var span := 2.*mid.hull.x-.061 if side else mid.hull.y+mid.hull.z-.061
			var axis := Vector2.RIGHT if side else Vector2.DOWN
			var a := car(c,0,20,-axis.x*span,400.-axis.y*span,Vector2(0.,60.)+axis*8.)
			var b := car(c,2,20,axis.x*span,400.+axis.y*span,Vector2(0.,60.)-axis*8.)
			var cars := [a,mid,b]
			solver.collide([cars[order[0]],cars[order[1]],cars[order[2]]])
			var change := Impact.velocity(mid)-Vector2(0.,60.)
			peak.x = maxf(peak.x,change.length())
			var drift := absf(mid.lane) if side else absf(mid.distance-400.)
			expect(Impact.meet(a,mid,a.pose(),mid.pose())==null and Impact.meet(b,mid,b.pose(),mid.pose())==null,"No residual overlap at either end of a squeeze")
			peak.y = maxf(peak.y,drift)
			expect(absf(mid.turn_kick)<.0005,"No spin from centred compression")
			expect(absf(a.turn_kick)+absf(b.turn_kick)<.0005,"Square impacts stay square")
			expect(Impact.velocity(a).dot(axis)<Impact.velocity(b).dot(axis),"Outer cars rebound")
			expect(mid.car_contacts==1 and a.car_contacts==1 and b.car_contacts==1,"Single strike effect per body")
	print("Sandwich, worst velocity and positional bias (m/s, m) ",peak)
	expect(peak.x<.009,"Balanced simultaneous forces")


func beside_rail(c: Course) -> void:
	for direction in [-1.,1.]:
		var a := car(c,0,0,0.,220.,Vector2(0.,53.))
		var b := car(c,1,19,0.,220.,Vector2(8.*direction,53.))
		var limit := a.guard_contact(a.road(),a.distance,direction).x
		expect(is_finite(limit),"Test rail")
		a.lane = limit*direction
		b.lane = a.lane-direction*(a.hull.x+b.hull.x-.15)
		var old := b.lane
		solver.collide([a,b])
		expect(absf(a.lane-limit*direction)<.0001,"Do not push the outer car through the rail")
		expect((old-b.lane)*direction>.148,"Release the free body instead")
		a._confine(a.road(),a.distance,1./120.)
		expect(a.lane*direction<=limit+.001,"Lane clearance after impact")


func airborne(c: Course) -> void:
	var arc := c.roads[c.roads[c.first].exits[0]]
	var peak := Vector2.ZERO
	for model in [0,3,19,20,33]:
		var last := Vector4.ZERO
		for i in range(-175,176):
			var result := Vector4.ZERO
			for swap in 2:
				var a := car(c,0,model,-.77,arc.at(arc.length*.5),Vector2(6.,72.))
				var b := car(c,1,20,.77,arc.at(arc.length*.5),Vector2(-6.,72.))
				for d in [a,b]:
					d.road_id = arc.id
					d.air.launch(arc.frames[0].basis,d.mass,88.,79.,0.,0.,true)
					# Equal altitude is part of this test. By default weight
					# changes each car's arc even at the same launch speed.
					d.air.lift = 0.
					d.air_time = 2.
					d.air_rate = arc.length*.5
					d.flight = .5
					d.speed = 82.
				a.heading = i*.001
				var momentum := 6.*(a.mass-b.mass)
				if swap: solver.collide([b,a])
				else: solver.collide([a,b])
				expect(a.car_contacts==1 and b.car_contacts==1,"Airborne body contact")
				expect(absf(a.lateral_speed*a.mass+b.lateral_speed*b.mass-momentum)<.001,"Airborne impulse stays mutual")
				expect(a.lane<-.77 and b.lane>.77,"Airborne separation follows the overlap")
				var reading := Vector4(a.air.yaw_rate,b.air.yaw_rate,a.lateral_speed,b.lateral_speed)
				if swap==0:
					result = reading
					if i>-175: peak.x=maxf(peak.x,(result-last).length())
				else: peak.y=maxf(peak.y,(result-reading).length())
			last=result
	print("Air contact change per .001 rad and per driver permutation ",peak)
	expect(peak.x<.34 and peak.y<.021,"No abrupt switch at near-parallel flight or when swapping order")


func junctions(c: Course) -> void:
	for road in c.roads:
		for opening in road.openings:
			var s := .5*(opening.begin+opening.end)
			if s<4. or road.length-s<4.: continue
			var other := c.roads[opening.road]
			var side := 2.*opening.side-1.
			var x := side*(road.side_width(s,side)-1.4)
			var frame := road.sample(s,x)
			var target := other.local_point(frame.origin+frame.basis.x*side*1.94,opening.station(s))
			if target.x<3. or target.x>other.length-3. or absf(target.y)>other.width(target.x)-.25: continue
			var second := other.sample(target.x,target.y)
			var delta := second.origin-frame.origin
			if absf(delta.dot(frame.basis.y))>.36 or frame.basis.y.dot(second.basis.y)<.96: continue
			var turn := Driver.Dynamics.transport(second.basis,frame.basis)
			if absf(turn)>.57: continue
			var a := car(c,0,20,x,road.at(s),Vector2(side*6.,48.))
			var b := car(c,1,20,target.y,other.at(target.x),Vector2(-side*6.,48.).rotated(turn))
			a.road_id = road.id
			b.road_id = other.id
			b.heading = -turn
			var momentum := Impact.velocity(a)+Impact.velocity(b).rotated(-turn)
			var align := a.pose().origin.distance_to(b.pose().origin)
			solver.collide([a,b])
			var label := str([c.id,road.id,other.id,s])
			expect(a.car_contacts==1 and b.car_contacts==1,"Overlapping decks "+label)
			expect(a.pose().origin.distance_to(b.pose().origin)>align,"Clear shared pavement "+label)
			expect((Impact.velocity(a)+Impact.velocity(b).rotated(-turn)).distance_to(momentum)<.001,"Common tangent momentum "+label)
			if road.neighbours(other.id): branches+=1
			else: joins+=1


func release(c: Course) -> void:
	# Continue driving for a full second after the solver's first impulse.
	# Include a glancing pass, car pointing into the contact and side slip
	# with both bodies parallel. A permanent steering moment causes sticking.
	var count := 0
	var ticks := 0
	var peak := 0
	var dt := 1./120.
	for ma in [1,3,6,17]:
		for mb in [1,3,6,17]:
			for side in [1.5,3.,6.,10.]:
				for dv in [0.,5.,12.]:
					for z in [-1.4,0.,1.4]:
						for driving in [true,false]:
							var a := Driver.new(c,0,ma,true,true)
							var b := Driver.new(c,1,mb,true,true)
							var grid: Array[Driver] = [a,b]
							a.distance = 120.+z
							b.distance = 120.
							a.lane = -a.hull.x-b.hull.x+.04
							b.lane = 0.
							a.speed = 63.+dv
							b.speed = 63.
							a.heading = asin(side/(a.speed*Impact.RATE)) if driving else 0.
							a.lateral_speed = side
							a.input.gas = 1.
							b.input.gas = 1.
							var contacts_in_run := 0
							for tick in 120:
								if Impact.meet(a,b,a.pose(),b.pose()): contacts_in_run+=1
								solver.collide(grid)
								for d in grid: d.step(dt,5.+tick*dt)
							ticks += contacts_in_run
							peak = maxi(peak,contacts_in_run)
							expect(contacts_in_run>=1 and contacts_in_run<16,"release after side contact "+str([ma,mb,side,dv,z,driving]))
							count+=1
	print("%d passes, %.2f steps per contact, max %d"%[count,float(ticks)/count,peak])


func _initialize() -> void:
	Profile.testing = true
	Profile.loaded = true
	var course := Lab.straight()
	glances(course)
	release(course)
	crush(course)
	beside_rail(course)
	airborne(Course.new(0))
	for id in Course.KEYS.size(): junctions(Course.new(id))
	print("Contacts across route indices ",branches," forks and ",joins," other crossings")
	expect(joins>20 and branches>15,"Both kinds of shared pavement exercised")
	print("Impacts ",checks," checks, ",failures," failures")
	quit(int(failures>0))
