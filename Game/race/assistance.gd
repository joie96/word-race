extends RefCounted
## Steering torque only. Never writes the pedals, drift, jet, position,
## velocity, camera or route. Level zero bypasses this object.
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Dynamics = preload("res://race/dynamics.gd")
var yaw := 0.


# Allow a deliberate lane change on a shared deck. Only reduce the
# component fighting the input, and only while a legal crossing remains.
# Neutral steering retains support through the approach to both exits.
func crossing_factor(d: Driver,r: Course.Road,s: float,assist: float) -> float:
	if d.steer*assist>=0. or d.steer*d.input.steer<=0. or d.cross_hold>0.: return 1.
	var side := int(d.steer>0.)
	var room := r.common[side]-s
	if room<=5. or r.nearby[side]<0: return 1.
	var other := d.course.roads[r.nearby[side]]
	if other.gate and other.gate.closed(d.race_time): return 1.
	var input := minf(absf(d.steer),absf(d.input.steer))
	return 1.-smoothstep(.055,.36,input)*smoothstep(5.,11.,room)


# While an adjacent route is open the driver may choose either side.
# When the other side is closed, anticipate the continuing curve just
# like an ordinary bend, even if the pavement is still shared.
func can_change_route(d: Driver,r: Course.Road,s: float) -> bool:
	for side in 2:
		if s>=r.common[side] or r.nearby[side]<0: continue
		var other := d.course.roads[r.nearby[side]]
		if not other.entrance or not other.entrance.closed(d.race_time): return true
	return false


func correction(d: Driver,r: Course.Road,s: float,axes: Basis,lock: float) -> float:
	var level := d.steering_help
	yaw = 0.
	if lock<=.01: return 0.
	var v := d.speed*Dynamics.ROAD_RATE
	var manual := d.steer*lock
	var intent := smoothstep(.08,.98,absf(d.steer))
	var ramp := smoothstep(0.,1.,1.-(r.length-s)/108.) if r.action=="ramp" else 0.
	# Follow the bend at the tyre patch on Light. Use progressively more
	# preview on Medium, Strong, on ramps and at high speeds.
	var anticipation: float = [0.,.0,.078,.205][level]
	var preview := maxf(d.travel,anticipation*v*sqrt(d.inertia))
	if r.action=="ramp": preview = minf(preview,maxf(.001,r.length-s))
	var look := d.course.ahead(r,s,preview,d.lane,d.launch_long,d.race_time).basis
	var rate := -Dynamics.transport(axes,look)*v/maxf(preview,.001)
	var base := Dynamics.correction(level,rate,d.heading,manual,d.slide,lock)
	if level==1 and ramp<=0.:
		yaw=base*crossing_factor(d,r,s,base)
		return yaw
	# During a steady bend the front tyres need some slip. Correcting
	# heading to exactly zero would push the car towards the outer rail.
	var grip := Dynamics.lateral_grip(d.speed,v*sin(d.heading)-d.lateral_speed,d.slide,d.grip_factor,d.mass)
	var bank := axes.x.y*(13. if d.wall_ride else 9.)
	var lean := clampf((rate+bank/maxf(v,14.))/grip,-.22,.22)
	var drift := d.heading-asin(clampf(d.lateral_speed/maxf(v,1.),-.98,.98))
	var trend := (d.steering_rate+d.turn_kick-rate)*.078*d.inertia
	var angle := lean-d.heading+.14*(drift-lean)-trend
	# Keep the chosen line. A soft margin inside the guard protects a
	# neutral stick without pulling the driver off a split or a high wall.
	var normal := r.side_width(s,d.lane)-d.hull.x
	var margin := clampf(normal*.295,1.6,4.)
	var shared := s<maxf(r.common.x,r.common.y)
	if shared and level==3: shared = can_change_route(d,r,s)
	if (r.action=="fork" and r.length-s<57.) or shared: margin = normal*.68
	# The bank is usable road only while open. With the curtain down,
	# keep a neutral stick on the flat deck, leaving enough room to
	# follow an immediate tight bend or a split after the wall.
	if r.wall and r.wall*d.lane>0. and (d.wall_permit or not r.gate or not r.gate.closed(d.race_time)):
		margin = maxf(margin,r.wall_top(s)-d.hull.x-1.6)
	margin = lerpf(margin,2.1,ramp)
	var predicted := d.lane+d.lateral_speed*lerpf(.09,.19,ramp)
	var outside := predicted-clampf(predicted,-margin,margin)
	var center := clampf(-outside*lerpf(2.33,2.98,ramp)/maxf(v,18.),-.32,.32)
	# Just before the lip a large correction risks carrying more sideways
	# momentum across the gap. Prioritise a straight departure at that point.
	if ramp>0.: center *= smoothstep(.11,.54,(r.length-s)/maxf(v,1.))
	# Anticipate only bends that approach full steering lock. Take a little
	# more of the inside line before the tyres run out of lateral force.
	# Keep the driver's line across splits, walls and jump entries.
	var speed_load := smoothstep(67.,84.,v)
	var lead := lerpf(.384,.54,speed_load)
	var available := r.length-s-preview
	# A tight corner can start immediately after a bank. Continue the
	# preview through its single exit for cars on the flat lane only.
	var bank_exit := level==3 and r.wall and not d.wall_permit and not d.wall_ride and r.exits.size()==1 and r.length-s<v*.86 and d.lane*r.wall<r.wall_foot(s)
	if bank_exit: available += d.course.roads[r.exits[0]].length
	if level==3 and (not r.wall or bank_exit) and ramp<=0. and v>29. and available>v*.20 and not shared:
		var interval := minf(available/v,lead)
		var later := d.course.ahead(r,s,preview+v*interval,d.lane,d.launch_long,d.race_time).basis
		var next := -Dynamics.transport(look,later)/interval
		var load := smoothstep(.70,1.31,absf(next)/lock)*smoothstep(.20,lead,interval)
		var room := 1.-smoothstep(.17,.61,signf(next)*predicted/maxf(normal,1.))
		angle += clampf((next-.63*rate)*(.208+.04*speed_load),-.22,.22)*load*room
	var aim := rate+(angle+center)*lerpf(6.56,8.17,ramp)
	var weight := 1. if level==3 else (.46 if level==2 else .0)
	weight = lerpf(weight,[0.,.54,.79,1.][level],ramp)
	var response := clampf(aim,-lock,lock)*(1.-.72*d.slide)
	response *= 1.-intent
	yaw = lerpf(base,response,weight)
	yaw *= crossing_factor(d,r,s,yaw)
	return yaw
