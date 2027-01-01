extends RefCounted
## One two-motor mixer for each local driver. The first component is the
## high-frequency motor. The second gives slower, heavier impacts. Keep a
## short device timeout even at full throttle so focus loss cannot latch it.
const Profile = preload("res://core/profile.gd")
const Driver = preload("res://race/driver.gd")
const Gearbox = preload("res://core/gearbox.gd")
const LEVELS := ["p1","p2","p3","p4","engine","tyres","road","jet","impact"]
const SURFACES := [.21,.27,.39,.33,.06,.36,.83,.44,.49,.16]
const TICK := 1./60.
const TIMEOUT := .096
var driver: Driver
var transmission: Gearbox
var output := Vector2.ZERO
var sent := Vector2.ZERO
var device := -1
var supported := false
var clock := 0.
var next_send := 0.
var refresh := 0.
var was_grid := false
var lifted := false
var gas := 0.
var idle := 0.
var spin := 0.
var rotation := 0.
var motor := Vector2.ZERO
var tyres := Vector2.ZERO
var road := Vector2.ZERO
var jet := Vector2.ZERO
var impact := Vector2.ZERO
var taps: Array[Vector4] = []
var running := false


func _init(car: Driver) -> void:
	driver = car
	transmission = Gearbox.new(car.model)
	driver.cue.connect(note)


static func strength(index: int) -> float:
	return float(Profile.feedback[LEVELS[index]])*.1


func tap(light: float,heavy: float,duration: float,channel := 8) -> void:
	var gain := strength(channel)
	if gain<=0. or duration<=0.: return
	taps.append(Vector4(light*gain,heavy*gain,duration,duration))


func note(key: String) -> void:
	if not running: return
	var d := driver
	match key:
		"bump","land":
			if d.landed>0. and d.air.contact_age<.001:
				var hard := 1.-d.air.quality
				tap(.12+.32*hard,.18+.36*d.landing_force,.11+.11*hard)
			else:
				var force := d.impact_strength
				if d.contact_slot<0:
					tap(.64*force,.77*force,.079+.143*force)
				else:
					# Brief high-frequency crack at first contact, then a
					# heavier, longer pulse through the chassis.
					tap(.51*force,.15*force,.045+.022*force)
					tap(.042*force,force,.128+.15*force)
		"wheel": tap(.19,.28,.119,7)
		"thud": tap(.19,.38,.115)
		"pylon": tap(.12,.13,.073)
		"field": tap(.42,.28,.16)
		"surge": tap(.41,.36,.206,7)
		"launch": tap(.075,.21,.103,6)
		"boost": tap(.24,.27,.142,7)


func stop() -> void:
	if device>=0 and supported and sent!=Vector2.ZERO: Input.stop_joy_vibration(device)
	device = -1
	running = false
	supported = false
	sent = Vector2.ZERO
	output = Vector2.ZERO
	motor = Vector2.ZERO
	tyres = Vector2.ZERO
	road = Vector2.ZERO
	jet = Vector2.ZERO
	impact = Vector2.ZERO
	taps.clear()
	was_grid = false
	lifted = false
	gas = 0.
	idle = 0.
	next_send = 0.
	refresh = 0.


func update(delta: float,grid: bool,send: bool) -> void:
	var pad := driver.input.pad
	if pad<0 or not driver.input.using_pad or driver.finish>0. or driver.missed_time>0. or driver.reset_cooldown>=2. or strength(driver.slot)<=0.:
		if running: stop()
		return
	if pad!=device:
		stop()
		device = pad
		supported = send and not Profile.testing and DisplayServer.get_name()!="headless" and Input.has_joy_vibration(pad)
	running = true
	sample(delta,grid)
	if not supported: return
	next_send -= delta
	refresh -= delta
	if output==Vector2.ZERO:
		if sent!=Vector2.ZERO: Input.stop_joy_vibration(device)
		sent = Vector2.ZERO
		next_send = 0.
		return
	if next_send>.00001 or (refresh>0. and sent.distance_squared_to(output)<.00045): return
	sent = output
	Input.start_joy_vibration(device,output.x,output.y,TIMEOUT)
	next_send = TICK
	refresh = .048


func sample(dt: float,grid: bool) -> void:
	var d := driver
	clock += dt
	var coast := d.air_controls()
	var throttle := 0. if coast else d.input.gas
	var brake := 0. if coast else d.input.brake
	var t := smoothstep(.01,.94,throttle)
	# Keep the tachometer working even when effects volume is zero.
	transmission.step(d,dt)
	var rpm := clampf(transmission.pitch/transmission.redline,0.,1.1)
	spin = fposmod(spin+TAU*(7.+rpm*9.)*dt,TAU)
	rotation = fposmod(rotation+d.travel*.89,TAU)
	# A held trigger on touchdown is not a fresh pull.
	if throttle>.14 and gas<=.14 and not coast and not lifted and d.landed<=0.:
		var punch := 1.-smoothstep(8.,65.,d.speed)
		tap(.17*t,.28*t*punch,.138,4)
	if not grid and was_grid and throttle>.12: tap(.24*t,.41*t,.19,4)
	if transmission.changed and not grid and not coast: tap(.077,.157,.075,4)
	if lifted and not d.crest.active:
		tap(.039,.055+.175*smoothstep(.23,1.52,-d.heave_velocity),.076,6)
	lifted = d.crest.active
	was_grid = grid
	gas = throttle
	if grid and throttle>.05: idle += dt
	else: idle = 0.
	motor = Vector2.ZERO
	tyres = Vector2.ZERO
	road = Vector2.ZERO
	jet = Vector2.ZERO
	impact = Vector2.ZERO
	if grid:
		var rev := t*(.84+.16*sin(spin))*(.48+.52*exp(-idle*1.45))
		motor = Vector2(.146,.259)*rev
	elif not coast:
		# Engine load fades with speed. The rear tyres give a distinct,
		# fast judder during wheelspin, then quieten as the car hooks up.
		var load := maxf(.0,transmission.torque)*t
		motor = Vector2(.105+.044*sin(spin),.218)*load*(1.-smoothstep(19.,88.,d.speed))
		var slip := smoothstep(.043,.39,absf(d.tire_slip))
		var moving := smoothstep(2.,21.,d.speed)
		var slide := moving*maxf(slip,d.slide*.83)
		var spinout := smoothstep(2.,19.,d.wheelspin)*t
		var strain := maxf(brake,.73*d.slide if d.input.drift else 0.)*moving
		var lock := smoothstep(.51,.967,strain)*(.5+.5*sin(clock*TAU*11.4))
		tyres = Vector2(.28*spinout+.26*slide+.213*lock,.114*spinout+.152*slide+.224*strain+.144*lock)
		if d.scrape>0.: tyres += Vector2(.115,.087)*moving
		var edge := d.road()
		var s := edge.local_m(fposmod(d.distance,d.course.length_m))
		var surface := 0
		for stripe in edge.paving:
			if stripe[0]>s: break
			surface = int(stripe[1])
		var rough: float = SURFACES[surface]*smoothstep(23.,77.,d.speed)
		var travel := smoothstep(.18,1.67,absf(d.heave_velocity))
		road = Vector2(rough*(.087+.052*sin(rotation)),.139*travel+rough*.039)
	if d.boosting:
		jet = Vector2(.166+.04*sin(clock*TAU*14.1),.136 if coast else .218)*d.boost_ratio
	# Superimpose short impacts on the sustained channels. A small gear
	# change cannot cancel a major hit or cut a boost pulse short.
	for i in range(taps.size()-1,-1,-1):
		var pulse := taps[i]
		var envelope := smoothstep(0.,.77,pulse.z/pulse.w)
		impact = merge(impact,Vector2(pulse.x,pulse.y)*envelope)
		pulse.z -= dt
		if pulse.z<=0.: taps.remove_at(i)
		else: taps[i] = pulse
	var drive := merge(motor*strength(4),tyres*strength(5))
	var track := merge(road*strength(6),jet*strength(7))
	output = merge(merge(drive,track),impact)*strength(d.slot)
	if output.length_squared()<.0012: output = Vector2.ZERO


static func merge(a: Vector2,b: Vector2) -> Vector2:
	return (a+b-a*b).clamp(Vector2.ZERO,Vector2.ONE)
