extends SceneTree
## Inspect the actual field vertices and drive at the side of every lock.
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Profile = preload("res://core/profile.gd")
const Gates = preload("res://world/shortcuts.gd")
const DT := 1./120.
var checks := 0
var failures := 0
var fields := 0
var ramps := 0
var walls := 0
var entries := 0
var attempts := 0
var faces := 0
var approaches := 0
var impacts := 0


func expect(ok: bool,what: String) -> void:
	checks += 1
	if not ok:
		if failures<20: printerr("FAIL ",what)
		failures += 1


func car(c: Course,e: Course.Road,s: float,x: float) -> Driver:
	var d := Driver.new(c,0,1,true,true)
	d.distance = e.at(s)
	d.road_id = e.id
	d.lane = x
	d.speed = 88.
	d.input.gas = 1.
	return d


func wall_test(c: Course,e: Course.Road,label: String,g: Gates,index: int) -> void:
	walls += 1
	for part in [.08,.17,.25,.32,.49,.61,.77,.89]:
		var s: float = part*e.length
		var d := car(c,e,s,e.wall*(e.wall_foot(s)-1.4))
		d.input.steer = e.wall
		d.lateral_speed = 17.*e.wall
		d.side_kick = 6.*e.wall
		d.nitro = 90.
		d.input.boost = true
		for i in 30:
			d.step(DT,2.+i*DT)
			var at := e.local_m(fposmod(d.distance,c.length_m))
			expect(not d.wall_permit and d.shortcuts==0 and d.lane*e.wall<e.wall_foot(at)-.7,label+" closed at %.2f"%at)
		attempts += 1
	# Keep both meshes hidden through expiry. A second driver
	# can enter while another car is still on the wall.
	e.gate.expiry = 3.
	var at := e.length*.38
	var high := e.wall*(e.width(at)+10.)
	var a := car(c,e,at,high)
	var b := car(c,e,at+12.,e.wall*e.wall_foot(at))
	b.human = false
	b.slot = 1
	a.step(DT,2.99)
	c.update_wall_occupancy([a,b])
	g.advance(DT,2.99)
	expect(not g.plates[index].visible and not g.heat[index].visible,label+" no panel under rider")
	for i in 30:
		var t := 3.+i*DT
		a.step(DT,t)
		b.step(DT,t)
		c.update_wall_occupancy([b,a])
		g.advance(DT,t)
		expect(a.wall_access and a.shortcuts==1 and a.lane*e.wall>e.width(at)+7.,label+" expiry")
		expect(b.wall_permit and not e.gate.closed(t) and not g.plates[index].visible,label+" stays open for second car")
	a.lane = 0.
	a.step(DT,3.55)
	c.update_wall_occupancy([a,b])
	g.advance(DT,3.55)
	expect(not a.wall_permit and not e.gate.closed(3.55) and not g.plates[index].visible,label+" AI holds the gate alone")
	b.lane = 0.
	b.step(DT,3.56)
	c.update_wall_occupancy([a,b])
	g.advance(DT,3.56)
	expect(e.gate.closed(3.56) and g.plates[index].visible and g.heat[index].visible,label+" closed when empty")
	a.input.steer = e.wall
	a.lateral_speed = 16.*e.wall
	for j in 55: a.step(DT,3.57+j*DT)
	expect(not a.wall_permit and a.lane*e.wall<e.wall_foot(at),label+" no back door")
	e.gate.expiry = -1.


func fork_test(c: Course,e: Course.Road,label: String) -> void:
	for source in e.entries:
		var parent := c.roads[source]
		for lane in [-8.,-3.,0.,3.,8.]:
			var d := car(c,parent,parent.length-.21,lane)
			d.step(DT,1.)
			expect(d.road_id!=e.id and d.shortcuts==0,label+" fork "+str(lane))
			attempts += 1
		for id in parent.exits:
			var free := c.roads[id]
			if free==e or not free.neighbours(e.id): continue
			var side := 1. if free.nearby.y==e.id else -1.
			for phase in [.15,.37,.57,.72]:
				var s: float = free.common[int(side>0.)]*phase
				var d := car(c,free,s,side*(free.side_width(s,side)-1.41))
				d.input.steer = side
				d.lateral_speed = 17.*side
				d.side_kick = 9.*side
				for i in 32:
					d.step(DT,2.+i*DT)
					expect(d.shortcuts==0 and d.flight<0. and (d.road_id!=e.id or e.field_m<0. or e.local_m(fposmod(d.distance,c.length_m))<=e.field_m),label+" closed beyond glass "+str(s))
				attempts += 1


# Integrate the complete final approach so high speed, bumper length and
# the transition from a shared entrance cannot skip the contact station.
func fleet_test(c: Course,road: Course.Road,tag: String) -> void:
	for model in Driver.Vehicle.RATINGS.size():
		for boost in [false,true]:
			c.start_switches(false)
			var d := Driver.new(c,0,model,true,true)
			d.distance = road.at(maxf(.1,road.field_m-6.))
			d.road_id = road.id
			d.lane = 0.
			d.input.gas = 1.
			d.speed = 102. if boost else 48.
			d.nitro = 90.
			d.input.boost = boost
			for tick in 35:
				d.step(DT,5.+DT*tick)
				if d.field_contact: break
			expect(d.field_contact and d.road_id==road.id and road.local_m(d.distance)<road.field_m,
					tag+" solid at speed for model "+str(model)+" boost "+str(boost))
			impacts+=1


func opponent_exit(c: Course,road: Course.Road,tag: String) -> void:
	for lane in [-3.,0.,3.]:
		var d := Driver.new(c,1,1,false,true)
		c.start_switches(false)
		d.road_id = road.id
		d.previous_road = road.entries[0]
		d.distance = road.at(maxf(.01,road.field_m-4.))
		d.lane = lane
		d.speed = 80.
		var peak := 0.
		var backed := false
		var retreat := 0.
		var steps := 0
		for i in 480:
			var before := d.pose().origin
			d.think(DT,5.+DT*i,[d])
			d.step(DT,5.+DT*i)
			peak = maxf(peak,before.distance_to(d.pose().origin))
			steps += 1
			if d.reverse_speed>0.: backed = true
			if backed and d.road_id==road.id:
				retreat = maxf(retreat,road.field_m-road.local_m(d.distance))
			if i>25 and not d.road().entrance and d.speed>20.: break
		expect(retreat<5. and steps*DT<3.6,tag+" exit without a long reverse")
		expect(backed and peak<2. and not d.road().entrance and d.speed>20. and not d.missed_jumps,tag+" continuous exit after panel")


func inspect(c: Course,g: Gates,index: int) -> void:
	var road := c.roads[g.fields[index]]
	var tag := str(c.id)+"/"+str(road.id)
	var obj := g.plates[index]
	var arrays := obj.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var coords: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var s := c.field_station(road)
	var left := -road.side_width(s,-1.)-.10
	var right := road.side_width(s,1.)+.10
	if road.wall:
		var start := 2*road.count
		expect(points.size()==start+18 and arrays[Mesh.ARRAY_INDEX].size()==6*(road.count-1+8),tag+" one folded gate")
		var heat := g.heat[index].mesh.surface_get_arrays(0)
		expect(heat[Mesh.ARRAY_TEX_UV]==coords.slice(0,start) and heat[Mesh.ARRAY_VERTEX].size()==start,tag+" no transverse glow")
		var seam := points.slice(0,start).find(points[start])
		expect(seam>=0 and points[seam+1].is_equal_approx(points[start+1]),tag+" joined front")
		var at := road.length*(seam/2)/(road.count-1)
		var foot := road.wall_foot(at)
		for j in 9:
			var p := road.sample(at,road.wall*(foot+coords[start+2*j].x*minf(4.65,road.wall_top(at)-foot)))
			expect((obj.transform*points[start+2*j]).distance_to(p.origin)<.09,tag+" outside free deck")
		expect(points[seam+1].distance_to(points[seam])>4.6 and points[start-2].distance_to(points[start-1])<1.6,tag+" tapered bank")
	if road.action=="ramp": ramps += 1
	var u := -1.
	var side_rows := 0
	if not road.wall:
		faces += 1
		fleet_test(c,road,tag)
		opponent_exit(c,road,tag)
		var rows := maxi(10,ceili((right-left)/.62))+1
		expect(points.size()==2*rows and arrays[Mesh.ARRAY_INDEX].size()==6*(rows-1),tag+" single transverse curtain, no extra rails")
		expect(g.heat[index].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()==points.size(),tag+" only one local reflection")
		expect(road.field_m==s,tag+" actual panel location")
		for lane in [left+2.7,0.,right-2.7]:
			for yaw in [-.42,0.,.42]:
				var d := car(c,road,maxf(.01,s-4.),lane)
				d.heading = yaw
				d._confine(road,s-4.,DT)
				expect(not d.field_contact and d.rail_contacts==0,tag+" freely approach front")
				d.distance=road.at(s-1.6)
				d._confine(road,s-1.6,DT)
				expect(d.field_contact and d.speed<20. and d.shortcuts==0,tag+" hard stop")
				expect(road.local_m(d.distance)<s-1.6,tag+" no penetration")
				var before := d.pose().origin
				var peak := 0.
				for tick in 120:
					d.step(DT,1.+tick*DT)
					var pos := d.pose().origin
					peak = maxf(peak,before.distance_to(pos))
					before = pos
					expect(d.missed_time==0. and d.reentry==0. and d.recovery_alpha()==0.,tag+" no cut after impact")
				expect(peak<1. and d.missed_jumps==0,tag+" continuous movement after impact %.2f"%peak)
				if yaw==0. and lane==0.:
					var contact := d.distance
					d.input.gas = 0.
					d.input.brake = 1.
					for tick in 77: d.step(DT,2.+tick*DT)
					expect(d.distance<contact-.21,tag+" reverse away from the closed panel")
				road.entrance.expiry=10.
				var through := car(c,road,s-1.6,lane)
				through._confine(road,s-1.6,DT)
				expect(not through.field_contact,tag+" open gate")
				road.entrance.expiry=-1.
				approaches+=1
	var last := Vector3.ZERO
	for j in range(0,2*road.count if road.wall else points.size(),2):
		var lower := obj.transform*points[j]
		var upper := obj.transform*points[j+1]
		expect((coords[j].x>1.5)==(road.wall!=0),tag+" direction matches contact surface")
		if coords[j].x>1.5:
			var at := road.length*side_rows/(road.count-1)
			var p := road.sample(at,road.wall*road.wall_foot(at))
			expect(lower.distance_to(p.origin-p.basis.y*.085)<.005,tag+" side contact")
			if absf(road.lift(at))>.13: expect(upper.distance_to(lower)>1.3,tag+" side height")
			side_rows+=1
			continue
		var a := coords[j].x
		if j==0: expect(is_zero_approx(a),tag+" first edge")
		elif j>0: expect(a>u and lower.distance_to(last)<.74,tag+" no gaps")
		var pos := road.sample(s,lerpf(left,right,a))
		expect(lower.distance_to(pos.origin-pos.basis.y*.14)<.005,tag+" deck")
		expect((upper-lower).dot(pos.basis.y)>4.,tag+" curtain")
		last = lower
		u = a
	if not road.wall: expect(is_equal_approx(u,1.),tag+" far edge")
	expect(side_rows==(road.count if road.wall else 0),tag+" entire arc")
	fields += 1


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.laps = 3
	for id in Course.NAMES.size():
		var c := Course.new(id)
		c.start_switches(false)
		var g := Gates.new()
		g.build(c)
		g.advance(.21,1.)
		for i in g.fields.size(): inspect(c,g,i)
		for edge in c.roads:
			if not edge.gate: continue
			var label := "%d/%d "%[id,edge.id]
			var index := g.fields.find(c.field_road(edge).id)
			expect(index>=0 and g.locks[index]==edge.gate,label+" assigned")
			expect(g.plates[index].visible and g.heat[index].visible,label+" red")
			if edge.wall: wall_test(c,edge,label,g,index)
			else: fork_test(c,edge,label)
			edge.gate.expiry=12.
			for now in [1.,10.4,10.48,11.,11.64,12.-DT]:
				g.advance(DT,now)
				expect(not g.plates[index].visible and not g.heat[index].visible,label+" unlocked %.3f"%now)
			g.advance(DT,12.)
			expect(g.plates[index].visible and g.heat[index].visible,label+" rearmed")
			edge.gate.expiry=-1.
			entries+=1
		g.free()
	print("Single transverse panels ",faces,", blocked and open approaches ",approaches,", fleet impacts ",impacts)
	expect(entries==45 and fields==43 and faces==33 and approaches==297 and impacts==2442,"all approaches and merged gates")
	print("FIELDS %d entrances, %d fields (%d ramps, %d walls), %d attempts, %d checks, %d failures"%[entries,fields,ramps,walls,attempts,checks,failures])
	quit(failures)
