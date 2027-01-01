extends Camera3D
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Quality = preload("res://core/quality.gd")
const Profile = preload("res://core/profile.gd")
# Eye heights include the scoops, risers and exposed blowers. The check in
# tests/bonnet.gd measures them against the imported geometry.
const COCKPIT := [
	1.88,1.57,1.73,1.95,1.78,1.68,1.72,1.87,1.53,1.48,
	1.46,1.55,1.52,1.51,1.46,1.49,1.62,1.46,1.29,1.65,
	1.67,1.56,1.71,1.66,1.63,2.02,1.75,1.84,1.76,1.76,
	1.48,1.81,2.01,1.63,1.58,1.57,2.02
]
var mode := 0
var time := 0.0
var lens: ColorRect
var optics: ShaderMaterial
var strength := 0.
var wind := 0.
var pad_wind := 0.
var arm := Basis.IDENTITY
var followed: Driver
var car_depth := 4.


# The wheels wrap around an 8.2 m fillet. Integrating a camera on that
# radius directly can rotate the horizon by 600 degrees per second. Only
# the EXTRA bank about the road tangent has inertia. Direction of travel,
# camera pivot and steering continue to use this tick's chassis pose.
const BANK_LIMIT := 3.42
var horizon_roll := 0.
var roll_rate := 0.


func bank_angle(d: Driver,edge: Course.Road,s: float,dt: float,cut: bool) -> float:
	var target := 0.
	if edge.wall:
		var side := float(edge.wall)
		var arc := Course.WALL_RADIUS*PI*.5
		var climb := side*d.lane-edge.wall_foot(s)
		var reach := edge.wall_top(s)-edge.wall_foot(s)
		var lead := 0.
		if not cut:
			# Anticipate both steering and the receding upper rail. Vertical
			# speed at a closed gate must not tilt the camera on the flat lane.
			var taper := s>edge.length*.5
			var ahead := minf(edge.length,s+d.speed*Driver.Dynamics.ROAD_RATE*(.157 if taper else .091))
			var limit := edge.wall_top(ahead)-edge.wall_foot(ahead)-1.4
			var relative := climb+side*(d.lateral_speed+d.side_kick)*.097
			lead = clampf(minf(relative,limit)-climb,-9.6 if taper else -6.2,6.2)
		if not edge.gate or not edge.gate.closed(d.race_time) or d.wall_permit:
			target = side*PI*.5*smoothstep(-2.43,arc+2.43,climb+lead)
			target *= smoothstep(.0,4.35,reach)
	if cut or dt<=0.:
		horizon_roll = target
		roll_rate = 0.
	elif not is_zero_approx(target) or horizon_roll!=0. or roll_rate!=0.:
		var want := clampf((target-horizon_roll)*12.8,-BANK_LIMIT,BANK_LIMIT)
		roll_rate = lerpf(roll_rate,want,1.-exp(-dt*34.))
		horizon_roll = clampf(horizon_roll+roll_rate*dt,-PI*.5,PI*.5)
		if absf(target-horizon_roll)<.00014 and absf(roll_rate)<.003:
			horizon_roll = target
			roll_rate = 0.
	return horizon_roll


# Blend the floor, arc and upright normals across the join. This is
# always at least max(x,0), keeping the full clearance at the seam.
# It depends only on the current eye, so steering has no follow delay.
static func bank_overlap(x: float,span: float) -> float:
	if x>=span: return x
	if x<=-span: return 0.
	return (x+span)*(x+span)*.25/span


# Project the boom into the open side of the curved deck. The nearest
# contact can be the floor, the arc or the vertical wall, even if the
# wheels are on a different one of those three surfaces.
func clear_bank(eye: Vector3,edge: Course.Road,at: float) -> Vector3:
	var t := clampf(at,0.,edge.length)
	var frame := edge.sample(t)
	var side := float(edge.wall)
	var local := frame.affine_inverse()*eye
	var foot := edge.wall_foot(t)
	var centre := Vector2(foot,Course.WALL_RADIUS)
	var radial := Vector2(bank_overlap(side*local.x-centre.x,1.56),-bank_overlap(centre.y-local.y,1.56))
	var span := radial.length()
	var limit := Course.WALL_RADIUS-.98
	if span>limit-.84:
		var lift := -radial*(bank_overlap(span-limit,.84)/span)
		local.x += side*lift.x
		local.y += lift.y
	return eye.lerp(frame*local,smoothstep(.0,.15,absf(edge.lift(t))))


func install_effect(parent: Node) -> void:
	if not Profile.settings.blur or Profile.settings.quality==0: return
	lens = ColorRect.new()
	parent.add_child(lens)
	lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	optics = ShaderMaterial.new()
	optics.shader = preload("res://race/speed.gdshader")
	lens.material = optics
	lens.hide()


func setup(index: int) -> void:
	cull_mask = 1 | (2 << index)
	near = .075
	far = Quality.horizon(Profile.settings.quality)
	current = true


func follow(d: Driver, dt: float, snap := false, spectating := false) -> void:
	var changed := followed!=d or snap or d.reset_cooldown>=2. or d.reentry>=Driver.REENTRY_TIME
	followed = d
	time += dt
	var pose := d.pose()
	if d.missed_time>0.: pose.origin += d.fall_offset()
	# Keep the road visible under the wheels without following every
	# centimetre of suspension travel. There is no delayed camera spring.
	pose.origin -= pose.basis.y*(d.crest.height+d.fall_clearance)*.63
	# The speedometer includes vertical velocity on a drop. Lens zoom is
	# driven by the forward component so it cannot snap shut on contact.
	var forward_speed := d.speed
	if d.flight>=0. and d.air_pace>0.:
		forward_speed = lerpf(d.lip_speed,d.air_pace,smoothstep(.0,.36,d.flight))
	# A collision changes speed in a single tick. Spread its optical
	# compression over the impulse, without delaying the camera pivot.
	var lens_speed := speed_angle(forward_speed)
	var pace := smoothstep(0.,84.,forward_speed)
	if d.flight<0.:
		if d.collision>0.:
			var rebound := smoothstep(.0,.245,.26-d.collision)
			lens_speed = lerpf(speed_angle(d.impact_speed),lens_speed,rebound)
			pace = lerpf(smoothstep(0.,84.,d.impact_speed),pace,rebound)
		if d.landed>0. and d.air_pace>0.:
			var settle := smoothstep(.0,.267,.34-d.landed)
			lens_speed = lerpf(speed_angle(d.air_pace),lens_speed,settle)
			pace = lerpf(smoothstep(0.,84.,d.air_pace),pace,settle)
	var rear := d.input.look_back and not spectating
	if spectating: mode = 1
	if d.input.camera_tap and not spectating:
		mode = (mode+1)%3
		snap = true
	var boost := d.boosting or d.flight>=0
	if optics:
		var target := smoothstep(47.,96.,d.speed)*(.96 if boost else .46) if not d.finish else 0.
		strength = lerpf(strength,target,1. if snap else 1.-exp(-dt*11.))
		# Thrust gets an immediate pressure pulse, even halfway through
		# a jump, with a short tail. Timing is local to this viewport and
		# stops with the game. A free turbo has a warmer colour.
		var impulse := (.34+.66*smoothstep(18.,93.,forward_speed))*d.boost_ratio if not d.finish else 0.
		wind = lerpf(wind,impulse,1. if snap else 1.-exp(-dt*(27. if impulse>wind else 7.6)))
		pad_wind = lerpf(pad_wind,float(d.pad_time>0.),1. if snap else 1.-exp(-dt*13.))
		lens.visible = strength>.025 or wind>.01
		optics.set_shader_parameter("strength",strength)
		optics.set_shader_parameter("airflow",Vector3(wind,pad_wind,time))
	var flight := smoothstep(.0,.228,d.flight)*(1.-smoothstep(.743,1.,d.flight)) if d.flight>=0. else 0.
	# Keep the rear axle at a similar scale for compact castings and long
	# dragsters. The boom pulls away again for the full stunt silhouette.
	var chase_distance := clampf(7.31+(d.hull.y-2.27)*.73+(d.hull.x-.98)*1.44,6.91,8.48)
	var edge := d.road()
	var s := edge.local_m(fposmod(d.distance,d.course.length_m))
	var height: float = [2.91,4.83,COCKPIT[d.model]][mode]
	var setback: float = [chase_distance,12.95,-.76][mode]
	if rear:
		height = 2.98
		setback = -8.0
	# Tilt up over the roof on approach. Stay clear of the chassis
	# during the stunt and until a hard landing has settled. Short
	# connecting decks between two jumps keep the wide view throughout.
	var pullout := 0.
	if mode==2 and not rear:
		if d.flight>=0. or d.missed_time>0.: pullout = 1.
		else:
			var to_ramp := edge.length-s
			if edge.action!="ramp":
				if edge.exits.size()==1 and d.course.roads[edge.exits[0]].action=="ramp":
					to_ramp += d.course.roads[edge.exits[0]].length
				else: to_ramp = INF
			if absf(d.heading)>1.57: to_ramp = INF
			pullout = 1.-smoothstep(1.,35.,to_ramp)
			var hold := 3.21/d.air.contact_rate+.094*(1.-d.air.quality)
			var returning := 1.-smoothstep(hold,hold+.39,d.air.contact_age)
			# Short connectors between consecutive jumps can end partway
			# down a deck. Ease across its seam even after a weak boost.
			var bridge := (1.-smoothstep(35.,77.,to_ramp))*(1.-smoothstep(.82,1.61,d.air.contact_age))
			returning = maxf(returning,bridge)
			pullout=maxf(pullout,returning)
	var on_boom := pullout>0.
	if on_boom:
		height = 2.91
		setback = chase_distance
	var hood := mode==2 and not on_boom and not rear
	if not hood: height += pace*.207+flight*1.687
	if not rear and (mode!=2 or on_boom):
		var fly_out := 1.57 if mode==1 else 9.68-chase_distance
		setback += pace*.323+flight*fly_out
	# When the tyres touch, a diagonal stunt's residual twist moves from
	# the free rotation into the wheel heading. Transfer that component
	# as the suspension loads. Actual steering still acts in this tick.
	var chassis := d.heading
	if d.air.contact_age<.28:
		chassis -= d.landing_yaw*(1.-smoothstep(0.,.28,d.air.contact_age))
	var car_up := pose.basis.y
	# Live heading of the vehicle, measured in the contact plane. Drift
	# angle is the extra body rotation relative to that heading. No
	# centreline, branch preview or look-at point steers this mount.
	var axes := pose.basis
	var wall := edge.wall!=0
	var bank := bank_angle(d,edge,s,dt,changed)
	if wall:
		var flat := edge.sample(s).basis
		var physical := atan2(axes.x.dot(flat.y),axes.x.dot(flat.x))
		axes = axes*Basis(Vector3.BACK,bank-physical)
	elif bank!=0.:
		axes = axes*Basis(Vector3.BACK,bank)
	if d.flight>=0.:
		# Stabilise the stunt around the car's own heading. Contact can
		# change pitch and bank but a candidate landing must not pan the
		# camera to a different bearing. Use the same yaw gain in the air.
		var level := -axes.z
		level.y = 0.
		if level.length_squared()>.01:
			var flat := Basis.looking_at(level.normalized(),Vector3.UP)
			var pitch := -atan(.345*smoothstep(.125,.74,d.flight))
			var flying := flat*Basis(Vector3.RIGHT,pitch)
			var start := d.jump.lip.basis if d.jump.active else edge.frames[0].basis
			var contact := d.jump.receiving if d.jump.active else edge.frames[-1].basis
			var normal := flat.transposed()*contact.y
			var finish := flat*Basis.looking_at(normal.cross(Vector3.RIGHT).normalized(),normal)
			axes = start.slerp(flying,smoothstep(.0,.26,d.flight))
			axes = axes.slerp(finish,smoothstep(.745,1.,d.flight))
	if rear and wall:
		# Looking back puts the eye eight metres AHEAD of the axle. Ease
		# only the inward sweep of that mount before it hits the curved
		# wall. Keep the driver's live yaw and the normal chase untouched.
		var inward:=maxf(0.,chassis*edge.wall-.18)
		var blend:=smoothstep(0.,35.,minf(s,edge.length-s))
		chassis-=edge.wall*(inward-.52*tanh(inward/.52))*blend*(1.-smoothstep(1.24,2.77,absf(chassis)))
	arm = (axes*Basis(Vector3.UP,-chassis)).orthonormalized()
	if d.cross_hold>0.:
		var w := smoothstep(.0,Driver.CROSS_TIME,d.cross_hold)
		arm = Basis(Quaternion.IDENTITY.slerp(d.surface_change,w))*arm
	var follow_at := pose.origin+arm*Vector3(0.,height,setback)
	if hood:
		# Move the mount with the body in a drift. Turn the sightline only
		# partly with the bonnet, preserving a view of the road ahead.
		follow_at = d.body_frame()*Vector3(0.,height+d.heave+d.body_pitch*.83,setback)
	if not hood and wall and d.missed_time<=0.:
		var at := s+(follow_at-pose.origin).dot(-pose.basis.z)
		# Only a physical wall can shorten the arm. Ordinary guard rails
		# are below the camera and never pull it back to the road centre.
		var guard := smoothstep(.0,12.,minf(s,edge.length-s))
		follow_at = follow_at.lerp(clear_bank(follow_at,edge,at),guard)
	elif not hood and not edge.height and d.flight<0. and d.missed_time<=0.:
		# On a loop the road curves towards the end of the camera boom.
		# A rear view can cross the surface even though the chassis is clear.
		# Measure the actual rise along the lane, including banked sections.
		var rise := 0.
		var span := (follow_at-pose.origin).dot(-pose.basis.z)
		for fraction in [.55,.84,1.]:
			# A flight guide has no physical surface. Sampling the last few
			# metres of an incoming arc as pavement used to lift the arm by
			# 4.5 m in a single tick on touchdown.
			var station: float = s+span*fraction
			if station<0. and d.course.roads[edge.entries[0]].height!=0.: continue
			if station>edge.length and edge.action=="ramp": continue
			var grade := d.course.ahead(edge,s,span*fraction,d.lane,d.launch_long)
			var point := (pose.origin+pose.basis.y*.81).lerp(follow_at,fraction)
			var normal := grade.basis.y
			var slope := normal.dot(arm.y)
			if slope<.51: continue
			var gap := (point-grade.origin).dot(normal)
			var clearance := .79
			if station>=0. and station<=edge.length and not edge.wall:
				var x := d.lane+(point-grade.origin).dot(grade.basis.x)
				var margin := edge.side_width(station,x)-absf(x)
				clearance += .73*(1.-smoothstep(.0,1.2,margin))
			rise = maxf(rise,(clearance-gap)/(fraction*slope))
		if rise>0.:
			follow_at += arm.y*minf(4.5,rise)
	var up := arm.y
	var focus := pose.origin+pose.basis.y*.23+up*.506 if wall or bank!=0. else pose.origin+pose.basis.y*.736
	var view: Basis
	if hood:
		view = arm*Basis(Vector3.RIGHT,-.01)
	else:
		var eye_to_car := (focus-follow_at).normalized()
		view = Basis.looking_at(eye_to_car,up)
		var lift := edge.on_ramp(s) if d.flight<0. else 1.-smoothstep(0.,.114,d.flight)
		var tilt := lerpf(.154 if mode==1 else .183,.097,flight)-.035*lift
		if rear: tilt=.153
		view = view*Basis(Vector3.RIGHT,tilt)
	if on_boom and pullout<1.:
		var eye := d.body_frame()*Vector3(0.,COCKPIT[d.model]+d.heave+d.body_pitch*.83,-.76)
		var sight := arm*Basis(Vector3.RIGHT,-.01)
		view = sight.slerp(view,pullout)
		follow_at = eye.lerp(follow_at,pullout)+up*(.81*sin(pullout*PI))
	var shake := 0.
	var roll := 0.
	if Profile.settings.shake:
		shake = d.collision*(.094+.268*d.impact_strength)*smoothstep(0.,.024,.26-d.collision)
		shake += d.landed*(.123+.085*d.landing_force)*smoothstep(0.,.03,.34-d.landed)
		roll = clampf(d.steer*.017*pace+d.steering_rate*.007,-.032,.032)*(1.-flight)
	if hood:
		roll*=.3
		shake*=.32
	# A contact or camera cut never leaves a delayed positional spring.
	basis = (view*Basis(Vector3.FORWARD,roll)).orthonormalized()
	position = follow_at + basis.x*shake*sin(97*time)+basis.y*shake*sin(77*time)
	if Profile.settings.shake and d.collision>0. and not rear:
		var phase := clampf(1.-d.collision/.26,0.,1.)
		var recoil := sin(phase*PI*2.)*pow(1.-phase,2.)*d.impact_strength
		position += basis*Vector3(d.contact_point.x*.269,.047,d.contact_point.y*.22)*recoil*(.47 if hood else 1.)
	car_depth = maxf(.45,(position-pose.origin-car_up*.70).dot(basis.z))
	var wide := 5.0 if Profile.players in [2,3] and get_viewport().get_visible_rect().size.aspect()<1.25 else 0.
	fov = 56.+lens_speed+flight*2.28+wide


static func speed_angle(velocity: float) -> float:
	return smoothstep(0.,84.,velocity)*8.6+3.85*smoothstep(83.,105.,velocity)
