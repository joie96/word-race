extends RefCounted
## Sound model of the transmission, throttle plate and rotating assembly.
## It observes the actual movement of the car. Only the driver applies torque.
const Vehicle = preload("res://race/vehicle.gd")
const Driver = preload("res://race/driver.gd")

# Shift points in m/s before scaling by the car's final drive.
const LIMIT := [14.9,25.9,38.2,53.8,71.8,99.4]
enum { V8, TURBO, V10, GT, DIESEL, TURBINE, TWIN }
# Rendered sound only. Keep the model's gear changes, rev limiter, torque and
# controller vibration tied to the same drivetrain as before.
const HIGH_RATE := [.795,.737,.694,.804,.861,.709,.76]
var bank: int
var mass_class := 0.
var response := 0.
var cut_time := .12
var tire_pitch := 1.
var spinout := 0.
var drag := 0.
var brake := 0.
var whine := 0.
var shifted_down := false
var previous_crest := false
var suspension := false
var crest_time := 0.
var last_suspension := 0.
var inlet := 0.
var fuel := 0.
var jet := 0.
var purge := 0.
var ring_timer := 0.
var ring_step := 0
var ring_alternate := false
var heard_rings := 0
var pulse_time := 0.
var bump_time := 0.
var bump_partner := -1
var gear := 0
var ratio := 1.
var pitch := 1.
# Sound follows the new gear continuously. Keep the existing shorter,
# sharper torque impulse for the gamepad's independent transmission.
var acoustic_pitch := -1.
var shift_from := 0.
var tip_in := 0.
var previous_throttle := 0.
var idle := 0.
var redline := 1.
var peak := 0.
var load := 0.
var previous_speed := 0.
var torque := 0.
var clutch := 0.
var cut := 0.
var coast := 0.
var changed := false
var released := false
var skid := 0.
var voltage := 0.
var clock := 0.
var pass_time := 0.
var last_gap := -1.
var closing := 0.
var passing := false


func _init(car: int) -> void:
	var tuning: Vector3 = Vehicle.TUNING[car]
	bank = Vehicle.BANK[car]-1
	idle = tuning.x
	redline = tuning.y
	peak = tuning.z
	mass_class = float(Vehicle.WEIGHT[car]-1)/6.
	inlet = [.24,1.,.53,.39,.78,.85,.58][bank]
	# The heavy flywheels take longer to wind down. Turbo and straight-cut
	# transmissions unload with different attacks. Never apply this to speed.
	response = lerpf(23.,12.8,mass_class)*(.84 if bank==TURBINE else 1.)
	cut_time = lerpf(.085,.156,mass_class)
	tire_pitch = lerpf(1.115,.874,mass_class)
	ratio = (.953+.014*Vehicle.RATINGS[car].speed)*[.991,1.013,1.0,.978,1.01,1.0,.987][bank]
	pitch = idle
	clock = float(car)*.394


func audible_rpm() -> float:
	return acoustic_pitch if acoustic_pitch>0. else pitch


func engine_rate() -> float:
	var value := audible_rpm()
	var band := clampf((value-idle)/(redline-idle),0.,1.)
	return value*lerpf(.933,HIGH_RATE[bank],band)


func clutch_progress() -> float:
	return clampf(1.-clutch/(cut_time*(.83 if shifted_down else 1.)),0.,1.)


func unloading_db() -> float:
	if clutch<=0.: return 0.
	# Gain starts and ends at unity, with a round, shallow dip in between.
	var phase := clutch_progress()
	return smoothstep(0.,.32,phase)*(1.-smoothstep(.32,1.,phase))*(.82 if shifted_down else 1.72)


func follow_rpm(target: float,flight: bool,dt: float) -> void:
	var current := audible_rpm()
	if changed: shift_from = current
	if clutch>0.:
		var phase := clutch_progress()
		var match_rev := redline*.031*sin(PI*phase) if shifted_down else 0.
		target = lerpf(shift_from,target,smoothstep(0.,.87,phase))+match_rev
	var follow := 7.8 if flight else response*(.92 if target>current else .74)
	var next := lerpf(current,clampf(target,idle*.985,redline*1.065),1.-exp(-dt*follow))
	# Protect the mix from single-frame changes in wheel speed (grid release,
	# landing, impact or recovery). Limit the rate in octaves, not in Hz.
	var step_size := pow(2.,dt*(5.2 if next>current else 4.65))
	acoustic_pitch = clampf(next,current/step_size,current*step_size)


func step(d: Driver,dt: float) -> void:
	clock += dt
	var speed := maxf(d.speed,0.)/ratio
	var flight := d.flight>=0.
	var free := d.air_controls() or d.missed_time>0.
	suspension = previous_crest and not d.crest.active and not free and crest_time>.065 and d.reentry<=0.
	if suspension: last_suspension = crest_time
	previous_crest = d.crest.active
	crest_time = crest_time+dt if previous_crest else 0.
	ring_timer = maxf(0.,ring_timer-dt)
	pulse_time = maxf(0.,pulse_time-dt)
	bump_time = maxf(0.,bump_time-dt)
	purge = maxf(0.,purge-dt)
	changed = false
	released = false
	clutch = maxf(0.,clutch-dt)
	coast = maxf(0.,coast-dt)
	if not free and clutch<=0.:
		var old := gear
		if gear<LIMIT.size()-1 and speed>LIMIT[gear]:
			gear += 1
		elif gear>0 and speed<LIMIT[gear-1]*.824:
			gear -= 1
		if old!=gear:
			changed = true
			shifted_down = gear<old
			clutch = cut_time*(.83 if shifted_down else 1.)
			cut = 1. if gear>old else -.55
	# A rotation in mid-air never actuates the throttle.
	# Let the engine freewheel until the rear axle meets the deck again.
	var acceleration := (d.speed-previous_speed)/maxf(.0001,dt)
	previous_speed = d.speed
	torque = lerpf(torque,clampf(acceleration/13.,-1.,1.),1.-exp(-dt*12.))
	var pedal := clampf(.642+.387*torque+.134*absf(d.steer),.28,1.)
	var throttle := 1. if d.boosting else d.input.gas*pedal
	if flight: throttle=.78 if d.boosting else .34+.31*d.flight
	elif free: throttle=.72 if d.boosting else .38
	if d.grid_load>0.: throttle = d.grid_load
	if d.reverse_speed>0.: throttle = d.input.brake*.68
	if d.finish: throttle = 0.
	tip_in = clampf(tip_in*exp(-dt*7.8)+maxf(0.,throttle-previous_throttle),0.,1.)
	previous_throttle = throttle
	if load>.589 and throttle<.175 and d.speed>33. and coast<=0. and not free:
		released = true
		coast = .72
	load = lerpf(load,throttle,1.-exp(-dt*(9.7 if throttle>load else 13.)))
	var rpm: float = (speed+d.wheelspin*.223)/LIMIT[gear]
	var pull := (.29 if gear==0 else .094)*load
	rpm = clampf(maxf(rpm,.108+pull)+.006*sin(clock*7.7)+.006*sin(clock*2.589)+.036*torque,0.,1.053)
	var target := maxf(idle,redline*rpm)
	target += .099*d.slide
	if d.crest.active: target = minf(redline*1.04,target+.061)
	if flight: target = redline*(.785+.112*sin(TAU*d.flight+.49)+.068*d.flight)
	# Keep the original torque pulse for the haptic model. Sound uses the
	# ratio change and clutch travel without a second drop in RPM.
	var impulse := 0.
	if clutch>0.:
		var unloaded := target*(1.-cut*.227*clutch/cut_time)
		impulse = target-unloaded
		target = unloaded
	# Lift the revs on overrun, but avoid the flutter of a fixed high
	# whistle while the accelerator is held against the speed limiter.
	if not free and speed>12.:
		target += .017*load*sin(clock*(10.3+mass_class)) + .007*sin(clock*26.7)
		target += .041*maxf(0.,-torque)*load
	if d.speed<.1 and not flight:
		impulse = 0.
		target=idle*(1.+.014*sin(clock*17.))
		if d.reverse_speed>0.:
			target=lerpf(idle,redline*.69,d.reverse_speed/13.5)
		elif d.grid_load>.001:
			var limiter := .052*maxf(0.,sin(clock*(41.+bank)))*smoothstep(.88,.99,d.grid_load)
			target = lerpf(idle,redline,clampf(d.grid_load*.86+tip_in*.18-limiter,0.,.97))
	follow_rpm(target+impulse,flight,dt)
	pitch = lerpf(pitch,minf(target,redline*1.084),1.-exp(-dt*(8.4 if flight else response)))
	var jet_target := d.boost_ratio if d.boosting and not d.finish else 0.
	fuel = jet_target
	jet = lerpf(jet,jet_target,1.-exp(-dt*(14.8 if jet_target>jet else 7.8)))
	var drive := smoothstep(2.,59.,d.speed)
	var spin := smoothstep(1.6,20.,d.wheelspin)*(.34 if d.grid_load>0. else .87)
	spinout = move_toward(spinout,0. if free else spin,dt*9.3)
	brake = move_toward(brake,0. if free else smoothstep(.16,.98,d.input.brake)*smoothstep(1.,26.,d.speed),dt*8.)
	drag = move_toward(drag,0. if free else clampf(d.scrape*8.,0.,1.)*smoothstep(2.,44.,d.speed),dt*14.)
	var mesh := maxf(smoothstep(.15,11.,d.reverse_speed),drive*inlet*(.22+.61*load))
	whine = lerpf(whine,mesh if not free else .037,1.-exp(-dt*5.2))
	# Lateral tyre scrub, locked brakes and powered wheelspin are three
	# separate signals. A small steering correction must stay quiet.
	var slip := absf(d.lateral_speed-d.speed*Driver.Dynamics.ROAD_RATE*sin(d.heading))
	var angle := smoothstep(.047,.385,absf(d.tire_slip))
	var slide := maxf(angle,smoothstep(.81,12.3,slip))
	slide = maxf(slide,d.slide*(.68+minf(.32,absf(d.drift_angle))))
	var scrub := minf(1.,slide)*smoothstep(9.,39.,d.speed)
	skid = move_toward(skid,0. if free else maxf(scrub,maxf(.43*brake,spin)),dt*8.)
	voltage=move_toward(voltage,float(flight),dt*(5.6 if flight else 13.))


func pass_by(dt: float,distance: float) -> float:
	# Positive radial velocity is closing. Suppress the Doppler jump on
	# reset and only trigger the wake on a real, near, high-speed crossing.
	pass_time=maxf(0.,pass_time-dt)
	passing=false
	if last_gap<0. or absf(distance-last_gap)>dt*220.:
		last_gap=distance
		closing=0.
	var ds := (last_gap-distance)/maxf(.0001,dt)
	last_gap=distance
	if distance<12. and closing>6. and ds<2. and pass_time<=0.:
		passing=true
		pass_time=.88
	closing=lerpf(closing,clampf(ds,-94.,94.),1.-exp(-dt*11.))
	return 343./(343.-closing)
