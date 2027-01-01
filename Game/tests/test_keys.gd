extends SceneTree
## Human steering regression through Godot's keyboard path. Ten decisions per
## second. No intermediate steering values, respawning, direct pilot control or
## state edits. A quantised preview of the next bend chooses which key to press.
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const DT := 1./120.
const KEYS := [KEY_W,KEY_S,KEY_A,KEY_D]
var failures := 0
var runs := 0
var decisions := 0
var period := 12
var tracing := false
var brake_before_lip := false
var braking := 0
var launches := 0
var falls := 0
var angled := 0
var turns := 0


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.mode = Profile.TRIAL
	Profile.laps = 1
	run.call_deferred()


func set_key(code: Key,on: bool) -> void:
	if Input.is_key_pressed(code)==on: return
	var e := InputEventKey.new()
	e.keycode=code
	e.pressed=on
	Input.parse_input_event(e)


func drive(c: Course,car: int,level: int) -> void:
	Profile.steering[0]=level
	# Match Objects.build for the time trial below. A steering test has
	# no switch collector and cannot earn access to locked race branches.
	c.start_switches(Profile.mode==Profile.TRIAL)
	var d:=Driver.new(c,0,car,true,true)
	var dawdle:=0.
	var slow:=0.
	var drift:=0.
	var far:=0.
	var trace:=0
	for tick in range(120*210):
		if tick%period==0:
			var road:=d.road()
			var s:=road.local_m(fposmod(d.distance,c.length_m))
			var target:=d.aim_at(road,s,0.,period*DT) if d.flight<0. else 0.
			var press:=.30 if d.flight<0. else .27
			# The comparison run uses normal keyboard braking to settle
			# the car before the last 62 metres. Leave launch and flight
			# to the same physics as the original full-throttle run.
			var left := road.length-s
			var brake := brake_before_lip and road.action=="ramp" and left<=215. and left>62. and d.speed>65.
			if brake: braking+=1
			set_key(KEY_W,not brake)
			set_key(KEY_S,brake)
			set_key(KEY_A,target< -press)
			set_key(KEY_D,target>press)
			Input.flush_buffered_events()
			decisions+=1
		d.input.poll(0,1,-1,d.air_controls())
		var pedal_ok := (d.input.gas==1. and d.input.brake==0.) or (brake_before_lip and d.input.gas==0. and d.input.brake==1.)
		if not pedal_ok or absf(d.input.steer) not in [0.,1.]:
			push_error("Keyboard input is not digital")
			failures+=1
			break
		var before:=d.flight
		d.step(DT,(tick+1)*DT)
		if tracing and before<0. and d.flight>=0.:
			print("Launch ",c.KEYS[c.id]," level ",level," ",d.road_id," direction ",d.input.steer," release in ",period-(tick%period)-1," ticks, lane %.2f m, lateral %.2f m/s, yaw %.1f deg"%[d.lane,d.lateral_speed,rad_to_deg(d.heading)])
		if tracing and before>=0. and d.flight<0.:
			print("Land ",c.KEYS[c.id]," level ",level," ",d.air.safe," tilt ",snappedf(rad_to_deg(d.air.impact_angle),.1)," roll ",snappedf(rad_to_deg(d.air.integral.x),.1)," slip ",snappedf(rad_to_deg(d.air.skid_angle),.1)," lane %.2f m"%d.lane)
		if d.speed<15. and d.distance>110.: slow+=DT
		if d.speed<4. and d.distance>110.: dawdle+=DT
		drift=maxf(drift,absf(d.heading))
		far=maxf(far,absf(d.lane))
		if tracing and trace<d.rail_contacts:
			trace=d.rail_contacts
			print(c.KEYS[c.id]," rail ",trace," ",d.road_id," ",roundi(d.distance)," m   ",roundi(d.speed*3.6)," km/h, ",roundi(rad_to_deg(d.heading))," degrees")
		if d.finish>0.: break
	for k in KEYS: set_key(k,false)
	Input.flush_buffered_events()
	runs+=1
	launches+=d.air_count
	falls+=d.missed_jumps
	angled+=d.failed_landings-d.missed_jumps
	turns+=d.tricks
	print("%s %02d level %d finish %.2f impacts %d missed %d slow %.1f stuck %.1f heading %.1f lane %.1f jumps %d angle_fail %d turns %d"%[c.KEYS[c.id],car,level,d.finish,d.rail_contacts,d.missed_jumps,slow,dawdle,rad_to_deg(drift),far,d.air_count,d.failed_landings-d.missed_jumps,d.tricks])
	if d.finish<=0. or dawdle>2. or d.steering_help!=level:
		failures+=1


func run() -> void:
	var args:=OS.get_cmdline_user_args()
	tracing=args.has("--trace")
	brake_before_lip=args.has("--brake")
	if args.has("--period"): period=clampi(int(args[args.find("--period")+1]),4,30)
	for track in Course.NAMES.size():
		if args.has("--track") and track!=int(args[args.find("--track")+1]): continue
		var c:=Course.new(track)
		Profile.track=track
		var car:=int(args[args.find("--car")+1]) if args.has("--car") else 0
		for level in ([0,1,2,3] if args.has("--all") else [0,1]):
			drive(c,car,level)
		await process_frame
	if brake_before_lip: print(braking," braking decisions")
	print(launches," launches, ",falls," misses, ",angled," failed angles, ",turns," unintended tricks")
	print(runs," keyboard laps, ",decisions," input samples, ",failures," failures")
	quit(int(failures>0))
