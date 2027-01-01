extends RefCounted
## Attitude and control torques measured in the launch plane. Tracks only
## the airborne car, never a camera or a desired number of rotations.
const ROLL_RATE := 9.55
const PITCH_RATE := 9.45
const RESPONSE := 15.0
const GOOD_ANGLE := .706
const TURN := TAU-.398
var rotation := Quaternion.IDENTITY
var omega := Vector2.ZERO
var integral := Vector2.ZERO
var travel := Vector2.ZERO
var inverted := false
var diagonal := Vector2.ZERO
var command := 0
var yaw_rate := 0.
var lip := 0.
var kick := 0.
var trim := 0.
var lift := 0.
var height := 0.
var vertical := 0.
var start_speed := 0.
var duration_scale := 1.
var pace_delta := 0.
var tilt := Quaternion.IDENTITY
var contact_age := 10.
var contact_rate := 16.
var impact_angle := 0.
var skid_angle := 0.
var quality := 1.
var crash_load := 0.
var safe := true
var out := false
var bot_first := 0
var bot_next := 0
var bot_wait := 0.
var bot_rate := 0.
var bot_roll := 0.


func launch(axes: Basis,mass: float,speed: float,entry: float,steering: float,angle: float,charged: bool) -> void:
	rotation = Quaternion.IDENTITY
	omega = Vector2.ZERO
	integral = Vector2.ZERO
	travel = Vector2.ZERO
	diagonal = Vector2.ZERO
	inverted = false
	command = 0
	contact_age = 10.
	crash_load = 0.
	lip = asin(clampf(-axes.z.y,-1.,1.))
	start_speed = speed
	height = 0.
	vertical = 0.
	yaw_rate = steering*.36
	out = false
	# The induction strip sets the main impulse. Approach speed, suspension
	# unloading and the angle on the lip change its normal component.
	var effort := clampf((entry-73.)/26.,-1.,1.)
	var load := clampf(1.09-mass,-.27,.25)
	var side := 1.-cos(angle)
	lift = clampf(effort*1.36+load*2.7-side*3.1,-2.36,2.38)
	pace_delta = effort*1.67+load*1.82-6.1*side
	duration_scale = 1.+lift*.0103
	kick = (.117 if charged else .079)+.018*lift
	trim = .283+.061*load+.056*side


func plan(slot: int,model: int,laps: int,track: int,road: int,visit: int,skill: int,duration: float) -> void:
	# Distinct but repeatable driving styles. Each opponent chooses a trick
	# and operates the same analogue controls the local player uses.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7343*model+39541*track+24367*road+35491*laps+1151*slot+2339*visit
	var style := posmod(slot*5+track+road/2+laps*3+visit,7)
	bot_first = [0,1,-1,2,-2,1,-1][style]
	bot_next = 0
	if style==6 and skill==0: bot_first = 0
	bot_rate = rng.randf_range(.79,.987)
	var seconds := TAU/(bot_rate*(PITCH_RATE if absi(bot_first)==2 else ROLL_RATE))
	var wait := rng.randf_range(.046,.43)
	if skill>0 and style in [1,5,6] and duration>2.14 and rng.randf()<.49+.15*skill:
		bot_next = (-2 if style==5 else 2) if style!=6 else -1
		bot_rate = rng.randf_range(.963,1.)
		wait = rng.randf_range(.045,.17)
	bot_wait = minf(wait,maxf(.022,duration-seconds-.24))
	bot_roll = rng.randf_range(-.247,.247)
	# Vary the stick inputs only. The launch state and aerodynamic
	# response must be identical to a player's with the same approach.


func predicted() -> Vector2:
	# Integrated angular velocity after the stick has been released.
	return integral+omega/RESPONSE


func pilot(seconds: float) -> Vector2:
	if seconds<bot_wait: return Vector2.ZERO
	var first := vector_for(bot_first)
	if bot_first==0:
		if seconds<bot_wait+.17: return Vector2(bot_roll,0.)
		return Vector2.ZERO
	var angle := predicted()
	var remaining := TAU-angle.dot(first)
	if remaining>.015: return first*minf(bot_rate,remaining*17.)
	if not bot_next: return Vector2.ZERO
	var follow := vector_for(bot_next)
	var more := TAU-(angle-first*TAU).dot(follow)
	return follow*clampf(more*17.,0.,bot_rate)


static func vector_for(action: int) -> Vector2:
	if absi(action)==2: return Vector2(0.,signf(action))
	if absi(action)>=3:
		return Vector2(signf(action),-1. if absi(action)==3 else 1.).normalized()
	return Vector2(signf(action),0.)


# Help finish only a turn the player took through inversion and mostly
# completed. Predict where it would stop, including the angular momentum
# already present at release. The extra torque still has to turn the car
# through the usual threshold before it can earn a trick.
func finish_turn(level: int) -> Vector2:
	if not inverted or level==0: return Vector2.ZERO
	var coast := travel+omega/RESPONSE
	var angle := coast.length()
	var minimum: float = [TAU,5.67,5.31,4.89][level]
	if angle<minimum or angle>=TAU or omega.dot(coast)<-.01: return Vector2.ZERO
	var limit: float = [0.,2.08,4.12,5.89][level]
	return coast.normalized()*minf((TAU-angle)*19.,limit)


func advance(dt: float,roll: float,pitch: float,assist := 0) -> int:
	# Exact integration of a damped rate with piecewise constant torque.
	# Coasting stops at an arbitrary attitude. There is no snap to a turn.
	vertical -= (height*21.+vertical*6.6)*dt
	height = clampf(height+vertical*dt,-1.7,1.7)
	var axes := Vector2(roll,-pitch).limit_length()
	var target := axes*Vector2(ROLL_RATE,PITCH_RATE)
	if assist>0 and absf(roll)+absf(pitch)<.035 and inverted:
		target += finish_turn(assist)
	var decay := 1.-exp(-dt*RESPONSE)
	var change := (target-omega)*decay
	var motion := target*dt-change/RESPONSE
	omega += change
	yaw_rate *= 1.-decay
	integral += motion
	travel += motion
	# Both axes have to turn together for a corkscrew. Integrating signed
	# displacement rejects a pair of opposed flicks and sequential half turns.
	if minf(absf(motion.x),absf(motion.y))>.4142*maxf(absf(motion.x),absf(motion.y)):
		diagonal += motion
	if motion.length_squared()>1e-12:
		var axis := Vector3(motion.y,0.,-motion.x).normalized()
		rotation = (Quaternion(axis,motion.length())*rotation).normalized()
	var y_up := (rotation*Vector3.UP).y
	if y_up<-.59: inverted = true
	if omega.length()>.075 or y_up<.995: command = dominant(omega if omega.length()>.1 else travel)
	else: command = 0
	if inverted and travel.length()>=TURN and y_up>.773:
		var completed := dominant(travel)
		if absi(completed)>2 and diagonal.dot(vector_for(completed))<TURN*.57:
			completed = 5 # free rotation, outside the eight challenge directions
		travel -= travel.normalized()*TAU
		diagonal = Vector2.ZERO
		inverted = false
		return completed
	# Going halfway and then returning along the same axis is not a turn.
	if travel.length()<.11 and y_up>.99:
		inverted = false
		diagonal = Vector2.ZERO
	return 0


static func dominant(value: Vector2) -> int:
	if minf(absf(value.x),absf(value.y))>.4142*maxf(absf(value.x),absf(value.y)):
		return int(signf(value.x))*(3 if value.y<0. else 4)
	if absf(value.x)>=absf(value.y): return int(signf(value.x))
	return int(signf(value.y))*2


func lift_at(phase: float) -> float:
	return lift*4.*phase*(1.-phase)


func airborne(axes: Basis,seconds: float) -> Basis:
	# The launch gives the nose a short upward kick. Once airborne the
	# residual pitch rate follows time and mass, independent of the slope
	# of the guide beneath the car and of the time remaining to touchdown.
	var tangent := asin(clampf(-axes.z.y,-1.,1.))
	var free := lip+kick*(1.-exp(-5.4*seconds))-trim*seconds
	return Basis(Vector3.RIGHT,free-tangent)*Basis(rotation)


func steady(dt: float,level: int,axes: Basis,duration: float,remaining: float) -> void:
	# Stabilise a small residual tilt in the final half second after release.
	# Apply a bounded angular correction only. Keep the driver's accumulated
	# turn, combo progress, yaw, landing point and jet travel independent.
	if remaining>=.54 or level==0 or omega.length_squared()>1. or inverted: return
	var normal := rotation*Vector3.UP
	var tangent := asin(clampf(-axes.z.y,-1.,1.))
	var free := lip+kick*(1.-exp(-5.4*duration))-trim*duration
	var target := Basis(Vector3.RIGHT,tangent-free)*Vector3.UP
	var error := normal.angle_to(target)
	if error<.064 or error>1.09: return
	var authority: float = [0.,.14,.47,1.][level]
	var strength := authority*(1.-smoothstep(.31,.54,remaining))*(1.-smoothstep(.86,1.09,error))
	var torque := minf(1.48,(error-.064)*3.1)
	var adjust := Quaternion(normal.cross(target).normalized(),dt*torque*strength)
	rotation = (adjust*rotation).normalized()


func land(axes: Basis,seconds: float,slip: float,miss: bool) -> float:
	var basis := airborne(axes,seconds)
	var twist := 0.
	if basis.y.y>.36: twist = clampf(atan2(-basis.z.x,basis.z.z),-.69,.69)
	tilt = (Basis(Vector3.UP,twist)*basis).get_rotation_quaternion().normalized()
	if tilt.w<0.: tilt = -tilt
	impact_angle = acos(clampf(basis.y.y,-1.,1.))
	skid_angle = slip+twist
	out = miss
	var unload := maxf(impact_angle,absf(skid_angle)*.76)
	safe = not miss and impact_angle<GOOD_ANGLE and absf(skid_angle)<1.02
	# Leave a little room for sideways tyre scrub on a clean landing.
	quality = 1.-smoothstep(.24,1.14,unload)
	if not safe: quality *= .41
	if out: quality = 0.
	contact_age = 0.
	# The existing quality curve saturates near 65 degrees. Keep
	# distinguishing a sideways scrape from a flat roof impact above it.
	crash_load = 0.
	if not safe:
		var roll := smoothstep(GOOD_ANGLE,PI,impact_angle)
		var slide := smoothstep(1.02,2.4,absf(skid_angle))*.56
		crash_load = maxf(roll,slide)
	contact_rate = lerpf(6.6,17.8,quality)/(1.+.47*crash_load)
	return twist


func contact() -> Basis:
	if contact_age*contact_rate>=8.: return Basis.IDENTITY
	# The struck corner loads and releases the springs, leaving the
	# rotation continuous through contact even for a failed landing.
	var t := contact_age*contact_rate
	var weight := exp(-.887*t)*(cos(.79*t)+1.123*sin(.79*t))
	return Basis(Quaternion.IDENTITY.slerp(tilt,weight))


func reset() -> void:
	contact_age = 10.
	crash_load = 0.
	out = false
	tilt = Quaternion.IDENTITY
	rotation = Quaternion.IDENTITY
	omega = Vector2.ZERO
	yaw_rate = 0.
