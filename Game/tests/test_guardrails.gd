extends SceneTree
## Cross-check the finite guard solver against the actual sampled
## profiles. A coordinate handoff may never be a source of impulse.
const Profile=preload("res://core/profile.gd")
const Course=preload("res://race/course.gd")
const Driver=preload("res://race/driver.gd")
const Guard=preload("res://race/guardrail.gd")
const Impact=preload("res://race/impact.gd")
const Lab=preload("res://tests/lab.gd")
const Hull=preload("res://race/hull.gd")
const DT:=1./120.
var checks:=0
var bad:=0
var open_samples:=0
var closed_samples:=0
var visible:=0
var selections:=0
var overlaps:=0


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if bad<16: push_error(reason)
	bad+=1


func shapes() -> void:
	var c:=Lab.straight()
	for model in 37:
		var car:=Driver.new(c,0,model,true,true)
		var hull:=car.hull
		for i in 25:
			var yaw:=(i-12)*.115
			for side in [-1.,1.]:
				var middle:=Guard.segment(hull,yaw*side,-5.,5.,12.,12.,.75,.75)
				var extent:=Hull.lateral(hull,yaw,side)
				expect(absf(middle.x+extent-12.)<.00002,"Whole guard agrees with body projection")
				# The sliced outline is on the physical fillet. Check it
				# by projecting into the original rounded rectangle.
				for depth in [-.91,-.56,.0,.35,.76,.98]:
					var z:float=depth*hull.z
					var x:=Guard.section(hull,yaw*side,z)
					if not is_finite(x): continue
					var point:=Vector2(x,z).rotated(side*yaw)
					var axis:=point.clamp(Vector2(-hull.x,-hull.y)+Vector2.ONE*Hull.RADIUS,Vector2(hull.x,hull.z)-Vector2.ONE*Hull.RADIUS)
					expect(absf(point.distance_to(axis)-Hull.RADIUS)<.0001 and x<=extent+.0001,"Rounded corner contact")
				var tip:=Guard.segment(hull,yaw*side,car.bound+.02,car.bound+1.,12.,10.,.15,.42)
				expect(tip.x==INF,"No contact beyond bumper")


func gaps(c: Course,r: Course.Road) -> void:
	if r.field_m>=0.:
		var s:=r.field_m-1.
		var d:=Driver.new(c,0,3,true,true)
		d.road_id=r.id
		d.distance=r.at(s)
		d.lane=0.
		d.speed=79.
		d._confine(r,s,DT)
		expect(d.rail_contacts==1 and d.speed<20. and d.distance<r.at(s),"Tall gate stops the nose at the red glass")
		closed_samples+=1
	for f in c.forks:
		if f!=r: continue
		for j in f.exits.size():
			var d:=Driver.new(c,0,20,true,true)
			d.distance=f.end-.05
			d.road_id=f.id
			d.lane=lerpf(-3.8,3.8,float(j)/(f.exits.size()-1))
			d.speed=82.
			d.notify("25 / 100 RINGS",.68)
			d._advance(f,f.length-.05,.22)
			expect(d.message=="25 / 100 RINGS" and d.message_time==.68,"A route choice must not post a HUD message")
			expect(d.speed==82. and d.turn_kick==0. and d.lateral_speed==0. and d.rail_contacts==0,"Selecting an exit cannot hit a field")
			selections+=1


func edges(c: Course,r: Course.Road) -> void:
	if r.height or r.wall: return
	var step:=r.length/(r.count-1)
	var d:=Driver.new(c,0,r.id%37,true,true)
	d.road_id=r.id
	var n:=ceili(d.bound/step)+1
	for side in 2:
		var sign_side:=side*2.-1.
		for i in range(1,r.count-1):
			var s:=i*step
			if r.rails[i][side]>=.99 and i%7!=2: continue
			d.distance=r.at(s)
			d.lane=(r.side_width(s,sign_side)-.13)*sign_side
			d.heading=.28*sin(i)
			d.lateral_speed=12.*sign_side
			d.side_kick=1.5*sign_side
			d.speed=72.
			var empty:=true
			for j in range(maxi(0,i-n),mini(r.count,i+n+1)):
				if r.guard(j*step,sign_side)>=Course.GUARD_CONTACT:
					empty=false
					break
			var contact:=d.guard_contact(r,s,sign_side)
			if not empty:
				if not is_finite(contact.x):continue
				var position:=s+contact.w
				# Witness lies on the actual above-road guard profile.
				var top:=r.guard(position,sign_side)
				expect(top>=Course.GUARD_CONTACT-.0001,"Recessed witness "+str([c.track_id,r.id,position,contact,top]))
				expect(absf(r.side_width(position,sign_side)-contact.x)<=d.bound+.01,"Finite segment within hull")
				visible+=1
				continue
			expect(not is_finite(contact.x),"No guard along recessed edge")
			if r.field_m>=0. and absf(s-r.field_m)<d.bound+1.5: continue
			var before:=Vector4(d.lane,d.lateral_speed,d.side_kick,d.speed)
			d._confine(r,s,DT)
			expect(before==Vector4(d.lane,d.lateral_speed,d.side_kick,d.speed) and d.rail_contacts==0,"No impulse or soft wall on shared deck")
			var shift:=Impact.displace(d,.26*sign_side)
			expect(absf(shift-.26*sign_side)<.00001,"Car collision moves freely over seam")
			open_samples+=1
	for opening in r.openings:
		expect(opening.hints.size()>=2 and opening.begin>=0. and opening.end<=r.length+.001,"Well-formed seam")
		overlaps+=1


func losses() -> void:
	var c:=Lab.straight()
	var e:=c.roads[c.first]
	for side in [-1.,1.]:
		var losses:=[]
		for ratio in [.04,.21,.42,.76]:
			var d:=Driver.new(c,0,1,true,true)
			d.distance=e.at(400.)
			d.lane=(e.width(400.)-d.hull.x+.12)*side
			d.speed=80.
			d.lateral_speed=d.speed*Driver.Dynamics.ROAD_RATE*ratio*side
			d.boosting=true
			d.collision=.19
			d._confine(e,400.,DT)
			losses.append(80.-d.speed)
			expect(d.lateral_speed*side<0. and d.speed<79. and d.speed>20.,"Glide along wall even during feedback cooldown")
		print("Rail losses km/h at 288 km/h ",losses.map(func(x):return snappedf(x*3.6,.01)))
		expect(losses[0]<losses[1] and losses[1]<losses[2] and losses[2]<losses[3],"Graded speed loss")


func _initialize()->void:
	Profile.testing=true
	Profile.loaded=true
	Profile.laps=3
	shapes()
	losses()
	for id in Course.Tour.ACTIVE:
		var c:=Course.new(id)
		c.start_switches(false)
		var before := closed_samples
		var required := {}
		for wheel in c.switches:
			for index in wheel.targets:
				var access := c.roads[index]
				if not access.wall:
					var front := c.field_road(access)
					expect(front.entrance==wheel and front.field_m>=0.,"Missing red front on "+str([id,index]))
					required[front.id]=true
		for r in c.roads: gaps(c,r)
		expect(closed_samples-before==required.size(),"One visible front per distinct gate on "+str(id))
		# A closed fork must have exactly the ordinary guard contacts
		# all the way up to the transverse curtain.
		for r in c.roads: edges(c,r)
		c.start_switches(true)
		for r in c.roads: edges(c,r)
	# Two original shortcuts have two gated approaches to one ramp.
	# Both must keep a single physical wall after their merge.
	expect(open_samples>2000 and visible>5000 and selections>=100 and closed_samples==91 and overlaps>200,"All circuits covered")
	print("Open surfaces ",open_samples," exposed rails ",visible," red fronts ",closed_samples," selections ",selections," overlaps ",overlaps)
	print("GUARD ",checks," checks, ",bad," failures")
	quit(int(bad>0))
