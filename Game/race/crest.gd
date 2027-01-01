extends RefCounted
## Loss of tyre contact on the ordinary road. Integrate clearance normal to
## the ribbon separately from the long ramp trajectory and its stunt count.
const Course = preload("res://race/course.gd")
var active := false
var height := 0.
var vertical := 0.
var elapsed := 0.
var locked := false
var cooldown := 0.
var unload := 0.
var tilt := Vector2.ZERO
var spin := Vector2.ZERO
var launches := 0
var falls := 0
var leaving := false
var rebound := 1.
var entry_turn := 0.


func reset(delay := .32) -> void:
	active = false
	locked = true
	cooldown = delay
	unload = 0.
	height = 0.
	vertical = 0.
	leaving = false
	tilt = Vector2.ZERO
	spin = Vector2.ZERO


func run(dt: float,road: Course.Road,s: float,velocity: float,mass: float,
		available: bool,roll: float,pitch: float,yaw_rate: float) -> float:
	var curve := road.shape(s)
	var outward := curve.x*velocity*velocity
	var turn := absf(curve.y)*velocity
	# Identical gravity for every body. The net normal load comes from
	# speed-dependent downforce and suspension rebound at the crest.
	var weight := 9.81+.00023*velocity*velocity/rebound
	if not active:
		cooldown = maxf(0.,cooldown-dt)
		if outward<weight*.57: locked = false
		# Suppress momentary spikes at seams. A crest must unload the
		# suspension for more than a frame before the rear wheels lift.
		var ready := available and not locked and cooldown<=0. and velocity>36.
		ready = ready and turn<.74 and outward>weight and s>4. and road.wall==0
		ready = ready and s>maxf(road.common.x,road.common.y)
		var room := 8.+velocity*.53
		ready = ready and s+room<road.length and road.on_ramp(s+room)==0.
		if ready:
			var axes := road.frames[int(s/road.length*(road.count-1))].basis
			ready = axes.y.y>.64 and absf(road.shape(s+velocity*.22).y)*velocity<.84
		unload = unload+dt if ready else 0.
		if unload<.021: return 0.
		launches += 1
		elapsed = 0.
		active = true
		entry_turn = absf(yaw_rate)
		vertical = (1.01+minf(1.13,.052*(outward-weight)))*rebound/sqrt(mass)
	# At speed the road drops out from under the car by v² / radius.
	# Progressive downforce keeps fast hills rideable on the toy track.
	# The road rising into the tyres brings them back into contact early.
	# The chassis may still be turning as the road straightens. Retain
	# that load briefly as the suspension unloads. No airborne input can
	# change the take-off load or add lateral thrust.
	var cornering := maxf(turn,entry_turn*exp(-elapsed*5.2))
	var load := lerpf(54.,15.,smoothstep(.19,.73,cornering))
	var settle := clampf(pow(mass/1.09,.64)/rebound,.94,1.67)+.55*smoothstep(.39,.54,elapsed)
	var acceleration := clampf(outward,-32.,load)-weight-76.*height*maxf(1.,settle)-108.*settle*(elapsed+dt*.5)
	var next := vertical+acceleration*dt
	height += (vertical+next)*dt*.5
	vertical = next
	elapsed += dt
	# Sticks apply angular torque around the centre of mass only.
	var torque := Vector2(roll,-pitch)*10./mass
	spin += (torque-6.*spin-43.*tilt)*dt
	tilt = (tilt+spin*dt).limit_length(.20)
	if height>0.: return 0.
	var contact := maxf(.01,-vertical)
	reset()
	return contact


func orientation() -> Basis:
	var load := smoothstep(.0,.13,height)
	var pitch := clampf(vertical*.014,-.079,.077)+tilt.y
	return Basis(Vector3.RIGHT,pitch*load)*Basis(Vector3.FORWARD,tilt.x*load)
