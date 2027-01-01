extends SceneTree
## Start on the dry approach, then use only ordinary throttle, steering
## and brake inputs. The survey is an optional test artifact and never
## part of gameplay. Usage after running Art/Tour/test_ice.py --probe.
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Fleet = preload("res://race/fleet.gd")
const DT := 1./120.
var runs := 0
var failures := 0
var max_error := 0.
var tick_count := 0
var slow := INF
var fast := 0.
var entry_speed := 0.


static func line(points: Array,m: float) -> float:
	for i in range(1,points.size()):
		if m<=points[i][0]:
			var a: Array=points[i-1]
			var b: Array=points[i]
			return lerpf(a[1],b[1],smoothstep(a[0],b[0],m))
	return points[-1][1]


static func approach(d: Driver,e: Course.Road,s: float,points: Array,pace: float) -> void:
	var v := d.speed*Driver.Dynamics.ROAD_RATE
	# Preview the desired lane from the rack and tyre response.
	var target := line(points,s-e.ice.x+v*(.34+.026*d.inertia))
	d.input.steer=d.aim_at(e,s,target)
	d.input.gas=clampf((pace+.6-d.speed)*.72,0.,1.)
	d.input.brake=clampf((d.speed-pace-.45)*.55,0.,1.)


func drive(c: Course,e: Course.Road,id: int,probe: Dictionary,pace: float) -> void:
	var points: Array = probe.line
	var crossing: Array = probe.crossing
	var contact_outside := false
	var on_ice := 0.
	# A fast entry needs dry braking distance before the first bend.
	var runup := 110. if entry_speed>pace else 47.
	var start := e.ice.x-runup
	assert(start>=0.)
	var d := Driver.new(c,0,id,true,true)
	d.road_id = e.id
	d.distance = e.at(start)
	d.speed = maxf(entry_speed,pace)
	d.lane = line(points,-runup)
	var slip := 0.
	var error := 0.
	var at := 0.
	var complete := false
	for tick in 3600:
		var s := e.local_m(d.distance)
		if d.road_id!=e.id:break
		if s>=e.ice.y+10.:
			complete=true
			break
		var m := s-e.ice.x
		if tick%4==0:approach(d,e,s,points,pace)
		error=maxf(error,absf(line(points,m)-d.lane))
		var cold := e.frozen_axles(s,d.lane,d.yaw,Fleet.FRONT_AXLE[id],Fleet.REAR_AXLE[id],Fleet.TYRES[id])
		if cold!=Vector2.ZERO:
			if crossing.is_empty() or m<crossing[0]-3. or m>crossing[1]+3.:
				contact_outside = true
			if minf(cold.x,cold.y)>.9: on_ice+=DT
		d.step(DT,(tick+1)*DT)
		if d.ice_slip>slip:
			slip=d.ice_slip
			at=s
		tick_count+=1
		slow=minf(slow,d.speed)
		fast=maxf(fast,d.speed)
	max_error=maxf(max_error,error)
	runs+=1
	var expected := slip==0. if crossing.is_empty() else (slip>.95 and on_ice>=.1 and on_ice<1.3)
	if not complete or d.rail_contacts or contact_outside or not expected or d.ice_slip>.02:
		failures+=1
		print("SLIP ",c.track_id," ",e.id," ",id," at ",snappedf(at,.1)," cold ",snappedf(slip,.001)," error ",snappedf(error,.01)," rail ",d.rail_contacts," done ",complete," outside ",contact_outside," seconds ",on_ice," exit ",d.ice_slip)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--probe") or args.find("--probe")+1>=args.size():
		printerr("Needs --probe <validation file>")
		quit(2)
		return
	var targets: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(args[args.find("--probe")+1]))
	Profile.loaded=true
	Profile.testing=true
	Profile.players=1
	Profile.mode=Profile.TRIAL
	Profile.steering[0]=0
	var quick := args.has("--quick")
	var pace := float(args[args.find("--pace")+1]) if args.has("--pace") else 43.
	if args.has("--entry"): entry_speed=float(args[args.find("--entry")+1])
	var models := Profile.CAPTAINS if quick else range(Fleet.NAMES.size())
	for track in targets:
		var c := Course.new(int(track))
		Profile.track=c.track_id
		for road in targets[track]:
			var e := c.roads[int(road)]
			for id in models:
				drive(c,e,id,targets[track][road],pace)
	print("ICE LINES ",runs," trips, ",tick_count," ticks, speed ",slow," to ",fast,", max error ",max_error," m, ",failures," failures")
	quit(1 if failures>0 or runs!=models.size()*12 else 0)
