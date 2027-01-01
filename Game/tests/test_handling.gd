extends SceneTree
## The no-assist test observes the chassis in world coordinates. Measuring
## only lane or local yaw cannot distinguish auto-steering from a bend.
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Profile = preload("res://core/profile.gd")
const Controls = preload("res://race/controls.gd")
const Cam = preload("res://race/chase.gd")
const DT := 1./120.
var fails := 0
var checks := 0
var largest := 0.
var pan := 0.


func expect(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		fails+=1
		if fails<14: push_error(label)


func _initialize() -> void:
	Profile.testing = true
	Profile.loaded = true
	Profile.laps = 3
	Profile.steering.assign([0,1,2,3])
	Profile.settings.shake = 0
	run.call_deferred()


func throttle(c: Course,slot: int,hz: int) -> void:
	var d := Driver.new(c,slot,0,true,true)
	var origin := d.pose()
	var dt := 1./hz
	d.input.gas = 1.
	var first := 0.
	var turn := 0.
	var offset := 0.
	var slip := 0.
	for j in 17*hz:
		d.step(dt,(j+1)*dt)
		if d.rail_contacts>0 or d.flight>=0.:
			first = d.distance
			break
		var frame := d.body_frame()
		offset = maxf(offset,absf((frame.origin-origin.origin).dot(origin.basis.x)))
		var nose := -frame.basis.z
		turn = maxf(turn,absf(atan2(origin.basis.x.dot(nose),-origin.basis.z.dot(nose))))
		slip = maxf(slip,absf(d.steering_rate))
		if d.distance>710.: break
	var label := "%d Hz %s"%[hz,Profile.STEERING_LEVELS[slot]]
	print(label," first rail or lip %.1f m, maximum world yaw %.2f deg, steering %.3f, travelled %.1f m"%[first,rad_to_deg(turn),slip,d.distance])
	expect(d.steering_help==slot,label+" garage level")
	if slot==0:
		expect(slip<.0000001 and first>195. and first<211. and offset<1.17 and turn<.026,label+" coasting line on Nimbus Rise")
		d.input.steer = -signf(d.lane)
		var returned := false
		for i in hz*2:
			d.step(dt,20.+i*dt)
			if absf(d.lane)<2.: returned = true; break
		expect(returned,label+" steer away from rail")
	else:
		var threshold: float = [0.,215.,241.,610.][slot]
		expect(slip>.07 and d.distance>threshold,label+" selected correction")
		if slot==1: expect(d.distance<235.,label+" partial help still needs driver steering")


# Keep the gas held after brushing the wall. A first hit alone would
# not catch a car that starts following the guide after each collision.
func sustained_throttle() -> void:
	var largest_fraction := 0.
	for track in Course.NAMES.size():
		var c := Course.new(track)
		c.start_switches(false)
		var d := Driver.new(c,0,0,true,true)
		d.input.gas = 1.
		var rack := 0.
		var first := -1.
		for tick in 14400:
			d.step(DT,(tick+1)*DT)
			rack=maxf(rack,absf(d.steering_rate))
			if first<0. and (d.rail_contacts>0 or d.missed_jumps>0): first = d.distance
			if d.lap>1: break
		var fraction := d.distance/c.length_m
		largest_fraction = maxf(largest_fraction,fraction)
		if OS.get_cmdline_user_args().has("--trace"):
			print(c.KEYS[track]," first ",roundi(first)," m / after 120 s ",roundi(d.distance)," m   ",snappedf(100.*fraction,.1),"%  yaw rate ",rack)
		expect(first>=0. and rack<.000001 and d.lap==1,"No steering even after a rail impact in "+c.NAMES[track])
	print("Throttle only, 15 tracks, 120 s each. Furthest ",snappedf(100.*largest_fraction,.1)," % of a lap")


func camera(c: Course) -> void:
	var a := Cam.new()
	var b := Cam.new()
	root.add_child(a)
	root.add_child(b)
	var d := Driver.new(c,0,1,true,true)
	d.speed = 78.
	d.road_id = c.first
	d.distance = 100.
	for mode in 3:
		a.mode = mode
		b.mode = mode
		for i in 194:
			d.distance = 100.+i*.8
			d.heading = (.44 if i%2 else -.44)*(.4+.6*sin(i*.36))
			d.lane = sin(i*.075)*3.
			d.input.look_back = i%29==0
			d.drift_angle = .23*sin(i*.111)
			d.speed = 104. if i%4==0 else 68.
			a.follow(d,DT)
			var forward := d.pose().basis*Basis(Vector3.UP,-d.heading)
			expect(a.arm.z.distance_to(forward.z)<.00001,"Camera uses vehicle heading %d"%mode)
			# Give a fresh camera an unrelated previous pose and a different
			# step. Both mounts must give the exact same image on this frame.
			b.position = Vector3(535.,-104.,302.)
			b.basis = Basis(Vector3.UP,PI)
			b.arm = Basis(Vector3.RIGHT,2.)
			b.follow(d,1./37.,true)
			var difference := maxf(a.position.distance_to(b.position),maxf(a.basis.x.distance_to(b.basis.x),a.basis.z.distance_to(b.basis.z)))
			largest = maxf(largest,difference)
			expect(difference<.000021 and absf(a.fov-b.fov)<.00001,"Immediate mount %d"%mode)
			if mode!=2:
				var point := a.to_local(d.pose()*Vector3(0.,.736,0.))
				var pixels := absf(point.x)*540./maxf(.125,-point.z)/tan(deg_to_rad(a.fov*.5))
				pan=maxf(pan,pixels)
				expect(point.z< -4. and pixels<93.,"Keep the car in frame")
	a.free()
	b.free()


func button(code: JoyButton,down: bool,device := 12) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func axis(code: JoyAxis,value: float,device := 12) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = code
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func gamepad(c: Course) -> void:
	var d := Driver.new(c,0,0,true,true)
	var p := d.input
	axis(JOY_AXIS_TRIGGER_RIGHT,.55)
	axis(JOY_AXIS_LEFT_X,-.58)
	p.poll(0,1,12)
	expect(p.gas>.49 and p.gas<.57 and p.steer<-.37 and p.steer>-.62,"Analogue pedals and left stick")
	expect(p.roll==0. and p.flip==0.,"Steering never rolls the car")
	axis(JOY_AXIS_RIGHT_X,.42)
	axis(JOY_AXIS_RIGHT_Y,-.88)
	axis(JOY_AXIS_TRIGGER_LEFT,.67)
	button(JOY_BUTTON_A,true)
	p.poll(0,1,12)
	expect(p.roll>.23 and p.roll<.39 and p.flip>.78 and p.steer<-.37,"Independent right stick, diagonal")
	expect(p.brake>.61 and p.brake<.71 and p.boost,"Brake and boost")
	button(JOY_BUTTON_A,false)
	axis(JOY_AXIS_TRIGGER_LEFT,0.)
	axis(JOY_AXIS_RIGHT_X,.063)
	axis(JOY_AXIS_RIGHT_Y,-.077)
	button(JOY_BUTTON_RIGHT_SHOULDER,true)
	button(JOY_BUTTON_LEFT_SHOULDER,true)
	button(JOY_BUTTON_RIGHT_STICK,true)
	button(JOY_BUTTON_Y,true)
	p.poll(0,1,12)
	expect(p.boost and p.look_back and p.camera_tap and p.recover_tap and p.roll==0. and p.flip==0.,"Alternate boost / camera / reset / deadzone")
	p.poll(0,1,12)
	expect(not p.camera_tap and not p.recover_tap,"Edge-sensitive camera and reset")
	for k in [JOY_BUTTON_Y,JOY_BUTTON_RIGHT_STICK,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]: button(k,false)
	axis(JOY_AXIS_LEFT_X,0.)
	axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	axis(JOY_AXIS_RIGHT_X,0.)
	axis(JOY_AXIS_RIGHT_Y,0.)
	button(JOY_BUTTON_B,true)
	Controls.rebind(0,1,JOY_BUTTON_B,true)
	p.poll(0,1,12)
	expect(p.brake==1. and p.gas==0. and not p.boost,"Custom gamepad")
	button(JOY_BUTTON_B,false)
	Controls.reset_slot(0,true)


func pad_field(c: Course) -> void:
	# Inject four device streams at once. Assignment by the operating system
	# still needs a physical test. Poll the assigned IDs explicitly here.
	var field: Array[Driver] = []
	var ids := [9,11,10,12]
	Controls.rebind(0,0,Controls.LT,true)
	Controls.rebind(2,5,JOY_BUTTON_Y,true)
	Controls.rebind(3,4,JOY_BUTTON_B,true)
	for slot in 4:
		field.append(Driver.new(c,slot,slot,true,false))
		var id: int = ids[slot]
		axis(JOY_AXIS_TRIGGER_RIGHT,.22+.18*slot,id)
		axis(JOY_AXIS_TRIGGER_LEFT,.81 if slot==0 else .0,id)
		axis(JOY_AXIS_LEFT_X,-.9+.6*slot,id)
		axis(JOY_AXIS_RIGHT_X,1. if slot%2 else -1.,id)
		axis(JOY_AXIS_RIGHT_Y,1. if slot>=2 else -1.,id)
		button(JOY_BUTTON_Y,true,id)
	button(JOY_BUTTON_RIGHT_STICK,true,ids[0])
	button(JOY_BUTTON_LEFT_SHOULDER,true,ids[1])
	button(JOY_BUTTON_B,true,ids[3])
	for slot in 4:
		var d:=field[slot]
		var p:=d.input
		p.poll(slot,4,ids[slot])
		var gas:=.81 if slot==0 else .22+.18*slot
		expect(p.pad==ids[slot] and d.steering_help==slot,"P%d device and level"%slot)
		expect(absf(p.gas-(gas-.035)/.965)<.002 and (p.brake>.1)==(slot==0),"P%d isolated trigger swap"%slot)
		expect(absf(p.steer-Controls.axis_response(-.9+.6*slot))<.002,"P%d stick"%slot)
		expect(p.roll==(-1. if slot%2==0 else 1.) and p.flip==(1. if slot<2 else -1.),"P%d independent air axes"%slot)
		expect(p.camera_tap==(slot==0) and p.look_back==(slot==1),"P%d camera inputs"%slot)
		expect(p.boost==(slot==2) and p.recover_tap==(slot!=2) and p.drift==(slot==3),"P%d individual bindings"%slot)
	for slot in 4:
		var id: int = ids[slot]
		for code in [JOY_BUTTON_Y,JOY_BUTTON_B,JOY_BUTTON_RIGHT_STICK,JOY_BUTTON_LEFT_SHOULDER]: button(code,false,id)
		for code in [JOY_AXIS_TRIGGER_RIGHT,JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_LEFT_X,JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y]: axis(code,0.,id)
		Controls.reset_slot(slot,true)
		var p:=field[slot].input
		p.poll(slot,4,id)
		expect(not p.gas and not p.brake and not p.steer and not p.roll and not p.flip and not p.camera_tap and not p.drift and not p.recover_tap and not p.boost and not p.look_back,"P%d released"%slot)


func run() -> void:
	var course := Course.new(1)
	for hz in [60,120,240]:
		for slot in 4: throttle(course,slot,hz)
	var previous := 0.
	for slot in 4:
		var amount := Driver.Dynamics.correction(slot,.9,-.08,0.,0.,2.)
		expect(amount>previous if slot else amount==0.,"Distinct correction strengths")
		previous=amount
	var d := Driver.new(course,0,0,true,true)
	d.input.gas = 1.
	d.input.steer = -.63
	d.speed = 55.
	for i in 11: d.step(DT,i*DT)
	d.input.brake = .63
	d.step(DT,.1)
	d.input.brake = 0.
	for i in 9: d.step(DT,.1+i*DT)
	expect(not d.drift and d.slide==0.,"Service brake keeps rear grip")
	sustained_throttle()
	camera(course)
	gamepad(course)
	pad_field(course)
	print("Camera delta ",largest," maximum offset at 1080p ",snappedf(pan,.1)," px")
	print("Handling ",checks," checks, ",fails," failures")
	quit(1 if fails else 0)
