extends RefCounted
## Rotation of the tyres and progress on the track are independent. In
## particular, driving in D after a U-turn must decrease race progress.
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")

# Longitudinal component of the tyre vector while turning broadside. On
# ordinary lines the existing lateral tyre solver determines the remaining
# component. The sign cannot be reconstructed from lateral speed alone.
var rolling := NAN
var incoming := {}
var wrong_way := false
var counterflow := 0.
var reversing_m := 0.


func reset() -> void:
	rolling = NAN
	wrong_way = false
	counterflow = 0.
	reversing_m = 0.


static func normalized_yaw(angle: float) -> float:
	if absf(angle)<=PI: return angle
	return wrapf(angle,-PI,PI)


# Keep the normal turn-in and ice response on racing lines. As the car
# turns across the road, relax the component along the pavement as well.
# It crosses zero continuously, even with zero lateral speed at a rail.
func traction(heading: float,pace: float,lateral: float,grip: float,dt: float) -> void:
	if absf(heading)<.86 or pace<.02:
		rolling = NAN
		return
	var f := cos(heading)
	if is_nan(rolling):
		rolling = f if absf(heading)>1.1 else sqrt(maxf(0.,1.-pow(lateral/pace,2.)))
	rolling = lerpf(rolling,f,1.-exp(-grip*dt))


func along(heading: float,pace: float,lateral: float) -> float:
	var normal := sqrt(maxf(0.,pace*pace-lateral*lateral))
	if absf(heading)<=.86: return normal
	var through := cos(heading) if is_nan(rolling) else clampf(rolling,-1.,1.)
	# Blend away from the unsigned solution well before a right angle.
	return lerpf(normal,through*pace,smoothstep(.86,1.28,absf(heading)))


func transport(forward: float,lateral: float,pace: float,angle: float) -> void:
	if is_nan(rolling) or pace<.02: return
	rolling = clampf((forward*cos(angle)-lateral*sin(angle))/pace,-1.,1.)


func warn(d: Driver,dt: float) -> void:
	if not d.human or d.finish or d.missed_time>0. or d.flight>=0.:
		wrong_way = false
		counterflow = 0.
		reversing_m = 0.
		return
	var delta := d.distance-d.previous_distance
	var rearward := cos(d.heading)
	# A brief correction in R is not a wrong-way event. The warning
	# persists while stopped facing traffic and clears on a real turn.
	if d.reverse_speed>.01 and delta<0.:
		reversing_m -= delta
	elif delta>.001 or d.input.brake<.08:
		reversing_m = 0.
	var away := rearward<-.26 and (delta<-.001 or d.speed<2. or wrong_way)
	if away or reversing_m>14.:
		counterflow = minf(.28,counterflow+dt)
	elif rearward>.05 or (d.reverse_speed>0. and delta>.001):
		counterflow = maxf(0.,counterflow-3.5*dt)
	if counterflow>=.18: wrong_way = true
	elif counterflow<=.001: wrong_way = false


# At a reverse fork follow the previous deck if it is still reachable.
# On a fresh approach prefer a continuous surface on the driver's side.
# Never enter an airborne guide as if it were drivable pavement.
func previous(d: Driver,edge: Course.Road) -> int:
	if edge.id==d.course.first: return d.course.last
	var best := -1
	var cost := INF
	var remembered: int = incoming.get(edge.id,-1)
	var end := edge.sample(0.,d.lane)
	for index in edge.entries:
		var r := d.course.roads[index]
		if r.height: continue
		var point := r.sample(r.length,d.lane)
		var gap := point.origin.distance_squared_to(end.origin)
		if gap>4. or end.basis.y.dot(point.basis.y)<.78: continue
		var score := gap+(1.-end.basis.z.dot(point.basis.z))*4.
		# A closed field across the full width is a physical panel.
		# Prefer a free sibling until a driver commits to another exit.
		if r.entrance and r.entrance.closed(d.race_time) and not d.field_contact: score += 12.
		if index==d.previous_road: score -= .34
		elif index==remembered: score -= .25
		if edge.entries.size()>1:
			var side := -d.lane*.11+d.input.steer*.7
			var approach := r.sample(maxf(0.,r.length-23.),d.lane)
			var spread := end.basis.x.dot(approach.origin-end.origin)
			score += clampf(side,-1.,1.)*clampf(spread*.08,-1.,1.)
		if score<cost:
			cost = score
			best = index
	return best


func retreat(d: Driver,edge: Course.Road,s: float) -> void:
	var base := floorf(d.distance/d.course.length_m)*d.course.length_m
	while s<0.:
		var id := previous(d,edge)
		if id<0:
			# The back of a real jump is an exposed ledge. Let the vehicle
			# drive off it and use the normal fall and recovery sequence.
			# Backing into the lip at parking speed stops the manoeuvre.
			d.distance = base+edge.at(.01)
			if d.reverse_speed<=0. and d.speed>2.:
				d._fall_from_crest(edge.sample(0.,d.lane).basis)
			d.speed = 0.
			d.reverse_speed = 0.
			d.lateral_speed = 0.
			d.travel = 0.
			return
		if edge.id==d.course.first: base -= d.course.length_m
		edge = d.course.roads[id]
		s += edge.length
		d.road_id = id
		d.previous_road = -1
		d.wall_access = false
		d.wall_counted = false
		d.wall_permit = false
	d.distance = base+edge.at(s)
