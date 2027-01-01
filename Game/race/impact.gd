extends RefCounted
## Simultaneous two-body contact in a common tangent plane. All impulses
## use physical metres / second. The drivetrain has its own speed scale.
const Driver = preload("res://race/driver.gd")
const Hull = preload("res://race/hull.gd")
const RATE := Driver.Dynamics.ROAD_RATE
const MAX_SPIN := 1.84


static func velocity(car: Driver) -> Vector2:
	if car.reverse_speed>0.: return Vector2(car.lateral_speed,-car.reverse_speed*RATE*cos(car.heading))
	return Vector2(car.lateral_speed+car.side_kick,car.road_velocity())


static func inertia(car: Driver) -> float:
	var length := car.hull.y+car.hull.z
	return car.mass*(4.*car.hull.x*car.hull.x+length*length)/12.


static func face(hull: Vector3,n: Vector2,t: Vector2) -> Vector4:
	# Projection of the hard corner and of the full section onto the
	# contact tangent. A nearly flat edge has no unique support point,
	# so it contributes almost no weight to the choice of corner.
	var e := Hull.extent(hull)
	var centre := .5*(hull.z-hull.y)
	var along := t.x*signf(n.x)*e.x+t.y*(centre+signf(n.y)*e.y)
	var span := t.abs().dot(e)
	var weight := n.x*n.y
	return Vector4(along,weight*weight,t.y*centre-span,t.y*centre+span)


static func patch(a: Vector3,ya: float,b: Vector3,yb: float,n: Vector2,delta: Vector2) -> Vector2:
	# One point relative to B for both lever arms. Two independently
	# chosen corners would exert a torque even in a parallel scrape.
	var t := Vector2(-n.y,n.x)
	var project := delta.dot(t)
	var na := n.rotated(ya)
	var nb := n.rotated(yb)
	var first := face(a,-na,t.rotated(ya))
	var second := face(b,nb,t.rotated(yb))
	var low := maxf(project+first.z,second.z)
	var high := minf(project+first.w,second.w)
	var middle := .5*project
	var corner := ((project+first.x)*first.y+second.x*second.y)/maxf(1e-8,first.y+second.y)
	# Use the angle across BOTH faces. Near the fillet, the nearest
	# normal can change rapidly between the axes of the two cars.
	var slant := minf(absf(na.x)+absf(nb.x),absf(na.y)+absf(nb.y))
	var joint := lerpf(clampf(middle,low,high),clampf(corner,low,high),smoothstep(.002,.224,slant))
	var reach_a := na.abs().dot(Hull.extent(a))-.5*(a.z-a.y)*na.y
	var reach_b := nb.abs().dot(Hull.extent(b))+.5*(b.z-b.y)*nb.y
	return n*(.5*(delta.dot(n)-reach_a+reach_b))+t*joint


static func rewind(car: Driver,back: float) -> void:
	# Resolve a rear impact within the last step. Never teleport a racer
	# ahead across a lap trigger or through the exit of a fork.
	if back<.0001: return
	var edge := car.course.roads[car.road_id]
	var sign_on_road := signf(car.distance-car.previous_distance)
	if sign_on_road==0.: return
	var crossed := absf(car.distance-car.previous_distance)
	var station := edge.local_m(fposmod(car.distance,car.course.length_m))
	var room := station if sign_on_road>0. else maxf(0.,edge.length-station-.0001)
	var used := minf(back*edge.rate,minf(room*edge.rate,crossed))
	car.distance -= used*sign_on_road
	car.travel = move_toward(car.travel,0.,used/edge.rate)


static func displace(car: Driver,side: float) -> float:
	if absf(side)<.00001: return 0.
	var edge := car.course.roads[car.road_id]
	if car.flight<0.:
		var s := edge.local_m(fposmod(car.distance,car.course.length_m))
		var direction := signf(side)
		var available := car.guard_contact(edge,s,direction).x-car.lane*direction
		side = direction*clampf(available,0.,absf(side))
	car.lane += side
	return side


static func separate(a: Driver,b: Driver,push: Vector2,turn: float) -> void:
	var ratio := a.mass/(a.mass+b.mass)
	var da := push.rotated(-turn)
	var db := -push.rotated(turn)
	var side_a := da.x*(1.-ratio)
	var side_b := db.x*ratio
	var used_a := displace(a,side_a)
	var wanted_b := side_b-(side_a-used_a)
	var used_b := displace(b,wanted_b)
	if absf(used_b-wanted_b)>.00001: displace(a,used_b-wanted_b)
	if da.y*(a.distance-a.previous_distance)<0.: rewind(a,absf(da.y))
	if db.y*(b.distance-b.previous_distance)<0.: rewind(b,absf(db.y))


static func response(car: Driver,v: Vector2,kick: float) -> void:
	# Record every impulse, even while collision sound is on cooldown.
	# The tyre solver uses this component only during ground contact.
	if not car.air_controls(): car.impact_slip += v.x-car.lateral_speed
	car.side_kick = 0.
	car.lateral_speed = v.x
	var face_sign := -1. if absf(car.heading)>PI*.5 else 1.
	if car.reverse_speed>0.:
		car.reverse_speed = clampf(-v.dot(Vector2(sin(car.heading),cos(car.heading)))/RATE,0.,13.5)
	var forward := maxf(0.,face_sign*v.y)*face_sign
	car.speed = 0. if car.reverse_speed>0. else Vector2(v.x,forward).length()/RATE
	if absf(car.heading)>.86 and car.speed>.01:
		car.traversal.rolling = forward/(car.speed*RATE)
	var before := car.turn_kick
	car.turn_kick = clampf(before+kick,-MAX_SPIN,MAX_SPIN)
	if not car.air_controls(): car.impact_spin += car.turn_kick-before


# Velocity constraints for this simulation step. Neither the order of the
# drivers nor the sound/rumble cooldown decides who receives a force.
class Contact:
	var a: Driver
	var b: Driver
	var turn: float
	var normal: Vector2
	var tangent: Vector2
	var depth: float
	var start: Vector4
	var ra: Vector2
	var rb: Vector2
	var ia: float
	var ib: float
	var inverse: Vector3
	var rebound: float
	var friction: float
	var load := 0.
	var slide := 0.
	var strike := 0.


static func relative(hit: Contact) -> Vector2:
	# Positive steering is clockwise in (lane, progress) coordinates.
	var a := hit.a
	var b := hit.b
	var va := velocity(a).rotated(hit.turn)
	var vb := velocity(b).rotated(-hit.turn)
	var wa := a.turn_kick+a.steering_rate
	var wb := b.turn_kick+b.steering_rate
	return vb-va+Vector2(hit.rb.y,-hit.rb.x)*wb-Vector2(hit.ra.y,-hit.ra.x)*wa


static func detect(a: Driver,b: Driver,delta: Vector2,turn: float) -> Contact:
	var yaw_a := a.yaw-turn
	var yaw_b := b.yaw+turn
	var push := Hull.separate(a.hull,yaw_a,b.hull,yaw_b,delta)
	var depth := push.length()
	if depth<.00001: return null
	var normal := push/depth
	var tangent := Vector2(-normal.y,normal.x)
	var hit := Contact.new()
	hit.a = a
	hit.b = b
	hit.turn = turn
	hit.normal = normal
	hit.tangent = tangent
	hit.depth = depth
	hit.start = Vector4(a.lane,a.distance,b.lane,b.distance)
	hit.rb = patch(a.hull,yaw_a,b.hull,yaw_b,normal,delta)
	hit.ra = hit.rb-delta
	hit.ia = inertia(a)
	hit.ib = inertia(b)
	var inv := 1./a.mass+1./b.mass
	var an := hit.ra.cross(normal)
	var bn := hit.rb.cross(normal)
	var at := hit.ra.cross(tangent)
	var bt := hit.rb.cross(tangent)
	hit.inverse = Vector3(inv+an*an/hit.ia+bn*bn/hit.ib,inv+at*at/hit.ia+bt*bt/hit.ib,
		an*at/hit.ia+bn*bt/hit.ib)
	var approach := relative(hit)
	var closing := maxf(0.,approach.dot(normal))
	# A door scrape should release across the track without matching the
	# other driver's pace. Soften the spring below walking speed, and let
	# crush absorb a larger fraction of a high-speed impact.
	var side := smoothstep(.38,.93,absf(normal.x))
	var spring := lerpf(.24,.43,side)*smoothstep(.15,2.4,closing)
	hit.rebound = closing*spring*(1.-.33*smoothstep(12.,32.,closing))
	var glancing := smoothstep(.25,6.,absf(approach.dot(tangent)))
	hit.friction = lerpf(.14,.047,glancing)*(1.-.50*side)
	return hit


static func solve(hit: Contact) -> void:
	var a := hit.a
	var b := hit.b
	var approach := relative(hit)
	var closing := approach.dot(hit.normal)
	if closing<.015 and hit.load<=0.: return
	hit.strike = maxf(hit.strike,closing)
	# Project the total impulse, not every iteration independently.
	# Two separating cars can release pressure but never attract.
	var load := maxf(0.,hit.load+(closing+hit.rebound)/hit.inverse.x)
	var jn := load-hit.load
	var slip := approach.dot(hit.tangent)-jn*hit.inverse.z
	var slide := clampf(hit.slide+slip/hit.inverse.y,-hit.friction*load,hit.friction*load)
	var jt := slide-hit.slide
	hit.load = load
	hit.slide = slide
	if absf(jn)+absf(jt)<.00001: return
	var impulse := hit.normal*jn+hit.tangent*jt
	response(a,velocity(a)+impulse.rotated(-hit.turn)/a.mass,-hit.ra.cross(impulse)/hit.ia)
	response(b,velocity(b)-impulse.rotated(hit.turn)/b.mass,hit.rb.cross(impulse)/hit.ib)


# When the front tyres point into a neighbouring door, a lateral
# impulse alone dies away under power and both cars rub forever.
# Allow only the converging part of the wheel headings to settle with
# the impulse. A parallel shunt moves both cars without steering them.
static func deflect(hit: Contact) -> void:
	var a := hit.a
	var b := hit.b
	if hit.load<.001 or absf(hit.normal.x)<.54 or a.air_controls() or b.air_controls(): return
	var heading_a := a.heading+a.impact_turn-hit.turn
	var heading_b := b.heading+b.impact_turn+hit.turn
	# Front-to-front collisions do not need the steering impulse intended
	# to release two nearly parallel vehicles rubbing doors.
	if cos(heading_b-heading_a)<0.: return
	# Relative lateral approach changes sign while facing backwards,
	# the angular correction still has to reduce the signed difference.
	if (sin(heading_b)-sin(heading_a))*hit.normal.x<=0.: return
	var crossing := angle_difference(heading_a,heading_b)
	var force := hit.load*absf(hit.normal.x)
	var weight_a := b.mass/(a.mass+b.mass)
	var limit := force*(1./a.mass+1./b.mass)/maxf(17.,(a.speed+b.speed)*.5*RATE)
	var angle := clampf(crossing*1.14,-limit,limit)
	a.impact_turn += angle*weight_a
	b.impact_turn -= angle*(1.-weight_a)


static func strike(hit: Contact) -> void:
	if hit.load<.001 or hit.strike<=1.85: return
	var a := hit.a
	var b := hit.b
	# Both seats feel the same collision, scaled by the change of speed
	# of their own vehicle. Do not feed this perceptual gain into impulses.
	var shock_a := hit.strike*.68+.49*hit.load/a.mass
	var shock_b := hit.strike*.68+.49*hit.load/b.mass
	a.hit(0.,0.,b.slot,Hull.local_hit(hit.ra,a.hull,a.yaw-hit.turn),shock_a)
	b.hit(0.,0.,a.slot,Hull.local_hit(hit.rb,b.hull,b.yaw+hit.turn),shock_b)


static func overlap(hit: Contact) -> float:
	# Squeezing a third car can close a gap that has just been cleared.
	# Count motion already applied to either body within this substep.
	var a := hit.a
	var b := hit.b
	var da := Vector2(a.lane-hit.start.x,(a.distance-hit.start.y)/a.course.roads[a.road_id].rate)
	var db := Vector2(b.lane-hit.start.z,(b.distance-hit.start.w)/b.course.roads[b.road_id].rate)
	return minf(hit.depth+.001,.59)-(da.rotated(hit.turn)-db.rotated(-hit.turn)).dot(hit.normal)


static func resolve(pairs: Array[Contact]) -> void:
	# Sweeps alternate direction to propagate forces through a pack.
	# Hold restitution at the original approach speed throughout.
	var count := pairs.size()
	for iteration in (4 if count==1 else 12):
		for n in count:
			solve(pairs[n if iteration%2==0 else count-1-n])
	if count>1:
		# Use the largest strike for the sound, sparks and rumble.
		pairs.sort_custom(func(x: Contact,y: Contact)->bool: return x.strike>y.strike)
	for hit in pairs:
		deflect(hit)
		strike(hit)
	for iteration in (1 if count==1 else 10):
		var cleared := true
		for i in count:
			var hit := pairs[i if iteration%2==0 else count-1-i]
			var left := overlap(hit) if count>1 else minf(hit.depth+.001,.59)
			if left<.0002: continue
			separate(hit.a,hit.b,hit.normal*left,hit.turn)
			cleared = false
		if cleared: break


static func ground(a: Driver,b: Driver,delta: Vector2,turn: float) -> void:
	var hit := detect(a,b,delta,turn)
	if hit==null: return
	resolve([hit])


# A fork, a bank or a merge can move the two lane origins several metres
# apart. Use physical positions even on the same road. Lap distance and
# graph membership have no bearing on whether two doors touch.
static func meet(a: Driver,b: Driver,one: Transform3D,two: Transform3D) -> Contact:
	var offset := one.origin-two.origin
	if one.basis.y.dot(two.basis.y)<.38: return null
	var middle := one.basis.slerp(two.basis,.5)
	if absf(offset.dot(middle.y))>.66: return null
	var plane := Vector2(offset.dot(middle.x),-offset.dot(middle.z))
	var turn := .5*Driver.Dynamics.transport(two.basis,one.basis)
	return detect(a,b,plane,turn)


var frames: Array[Transform3D] = []
var contacts: Array[Contact] = []


func collide(drivers: Array[Driver]) -> void:
	if frames.size()!=drivers.size(): frames.resize(drivers.size())
	for i in drivers.size():
		var a := drivers[i]
		if a.finish or a.missed_time>0. or a.reentry>0.: continue
		frames[i] = a.pose()
		for j in i:
			var b := drivers[j]
			if b.finish or b.missed_time>0. or b.reentry>0.: continue
			var reach := a.bound+b.bound
			var gap := frames[i].origin.distance_squared_to(frames[j].origin)
			if a.air_controls() or b.air_controls():
				if gap<49.: airborne(a,b)
				continue
			if gap>=reach*reach: continue
			var hit := meet(a,b,frames[i],frames[j])
			if hit: contacts.append(hit)
	if contacts.is_empty(): return
	resolve(contacts)
	contacts.clear()


static func air_velocity(car: Driver,axes: Basis) -> Vector3:
	if car.flight<0.:
		var ground_v := velocity(car)
		return axes.x*ground_v.x-axes.z*ground_v.y+axes.y*car.crest.vertical
	if car.jump.active:
		var along := -axes.z
		along.y = 0.
		return along.normalized()*car.air_rate+Vector3.UP*car.jump.vertical+axes.x*car.lateral_speed
	var arc := car.course.roads[car.road_id]
	var s := arc.length*car.flight
	var start := maxf(0.,s-.44)
	var end := minf(arc.length,s+.44)
	var step := arc.sample(end,car.lane).origin-arc.sample(start,car.lane).origin
	var climb := car.air.lift*4.*(1.-2.*car.flight)*car.air_rate/arc.length
	return step*car.air_rate/(end-start)+axes.x*car.lateral_speed+Vector3.UP*(climb+car.air.vertical)


static func change_flight(car: Driver,axes: Basis,impulse: Vector3,lever: Vector3) -> void:
	var local := axes.transposed()*impulse
	if car.flight<0.:
		if car.crest.active:
			car.crest.vertical = clampf(car.crest.vertical+local.y/car.mass,-8.,6.)
			var spin := axes.transposed()*lever.cross(impulse)/inertia(car)
			car.crest.spin += Vector2(-spin.z,spin.x).limit_length(2.4)
		response(car,velocity(car)+Vector2(local.x,-local.z)/car.mass,-lever.cross(impulse).dot(axes.y)/inertia(car))
		return
	var dv := local/car.mass
	var roll := axes.transposed()*lever.cross(impulse)/inertia(car)
	car.lateral_speed += dv.x
	var planned := car.air_rate if car.jump.active else car.road().length/maxf(.2,car.air_time)
	var rate := clampf(car.air_rate-dv.z*.74,planned*.74,planned*1.21)
	if car.jump.active:
		car.jump.kick = clampf(car.jump.kick+rate-car.air_rate,-19.,19.)
	car.air_pace += rate-car.air_rate
	car.air_rate = rate
	car.air.vertical = clampf(car.air.vertical+dv.y,-8.,8.)
	car.air.yaw_rate = clampf(car.air.yaw_rate-roll.y,-2.8,2.8)
	car.air.omega += Vector2(-roll.z,roll.x).limit_length(2.65)


static func airborne(a: Driver,b: Driver) -> void:
	var frame_a := a.pose()
	var frame_b := b.pose()
	if frame_a.origin.distance_squared_to(frame_b.origin)>49.: return
	var ma := a.body_frame()
	var mb := b.body_frame()
	var pa := ma*Vector3(0.,.675,0.)
	var pb := mb*Vector3(0.,.675,0.)
	var radius_a := a.hull.x*.897
	var radius_b := b.hull.x*.897
	var closest := Geometry3D.get_closest_points_between_segments(
		pa-ma.basis.z*(a.hull.z-radius_a),pa+ma.basis.z*(a.hull.y-radius_a),
		pb-mb.basis.z*(b.hull.z-radius_b),pb+mb.basis.z*(b.hull.y-radius_b))
	var delta: Vector3 = closest[0]-closest[1]
	var depth := radius_a+radius_b-delta.length()
	if depth<=0.: return
	var basis := frame_a.basis.slerp(frame_b.basis,.5)
	var normal := delta.normalized()
	if normal.length_squared()<.5:
		normal = (pa-pb).normalized()
		if normal.length_squared()<.5: normal = basis.x if a.slot>b.slot else -basis.x
	var local := basis.transposed()*normal
	var push := minf(depth+.001,.323)
	var turn := .5*Driver.Dynamics.transport(frame_b.basis,frame_a.basis)
	separate(a,b,Vector2(local.x,-local.z)*push,turn)
	var ratio := a.mass/(a.mass+b.mass)
	if a.flight>=0.: a.air.height += normal.y*push*(1.-ratio)
	elif a.crest.active: a.crest.height = maxf(0.,a.crest.height+normal.dot(frame_a.basis.y)*push*(1.-ratio))
	if b.flight>=0.: b.air.height -= normal.y*push*ratio
	elif b.crest.active: b.crest.height = maxf(0.,b.crest.height-normal.dot(frame_b.basis.y)*push*ratio)
	var relative := air_velocity(b,frame_b.basis)-air_velocity(a,frame_a.basis)
	var closing := relative.dot(normal)
	if closing<=.01: return
	# Resolve both torques about a single point. With nearly parallel
	# capsules the closest pair jumps between the tips. Centre the
	# load progressively on the common span, in either body order.
	var point: Vector3 = .5*(closest[0]+closest[1]+normal*(radius_b-radius_a))
	var alignment := ma.basis.z.dot(mb.basis.z)
	if absf(alignment)>.988:
		var axis := (ma.basis.z+mb.basis.z*signf(alignment)).normalized()
		var reach := axis.dot(pb-pa)
		var scale_along := axis.dot(ma.basis.z)
		var low := maxf((radius_a-a.hull.z)*scale_along,reach+(radius_b-(b.hull.z if alignment>0. else b.hull.y))*scale_along)
		var high := minf((a.hull.y-radius_a)*scale_along,reach+((b.hull.y if alignment>0. else b.hull.z)-radius_b)*scale_along)
		if low<=high:
			var correction := clampf(reach*.5,low,high)-(point-pa).dot(axis)
			point += axis*correction*smoothstep(.988,1.,absf(alignment))
	var lever_a := point-pa
	var lever_b := point-pb
	var denominator := 1./a.mass+1./b.mass+lever_a.cross(normal).length_squared()/inertia(a)+lever_b.cross(normal).length_squared()/inertia(b)
	var impulse := normal*(1.16*closing/denominator)
	change_flight(a,frame_a.basis,impulse,lever_a)
	change_flight(b,frame_b.basis,-impulse,lever_b)
	if closing>2.65:
		var first := ma.basis.transposed()*lever_a
		var second := mb.basis.transposed()*lever_b
		a.hit(0.,0.,b.slot,Hull.local_hit(Vector2(first.x,-first.z),a.hull,0.),closing)
		b.hit(0.,0.,a.slot,Hull.local_hit(Vector2(second.x,-second.z),b.hull,0.),closing)
