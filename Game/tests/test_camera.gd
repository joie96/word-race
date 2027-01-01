extends SceneTree
## Sweep both paths of each ramp from the approach through touchdown.
## --tour covers the active calendar, including all its additional ramps.
## A flight guide cannot physically obstruct the chase boom.
const RampCoverage = preload("res://tests/ramp_coverage.gd")
const Cam = preload("res://race/chase.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Profile = preload("res://core/profile.gd")
const DT := 1./120.
var tour:=false
var ramps:=RampCoverage.CLASSIC
var incomplete:=0
var largest := Vector3.ZERO
var steps := 0
var checks := 0
var mount_error := Vector3.ZERO
var worst := []
# Held approach, coasting, and doses near both sides of the upper lip.
var doses := [-1.,0.]
func _initialize() -> void:
	Profile.testing = true
	Profile.loaded = true
	Profile.settings.shake = 0
	Profile.laps=3
	run.call_deferred()

func run() -> void:
	tour="--tour" in OS.get_cmdline_user_args()
	if tour:ramps+=RampCoverage.EXTRA
	if OS.get_cmdline_user_args().has("--metered"):
		doses.append_array([.19,.33,.417,.45,.475,.492,.508,.524,.65])
	var failures := 0
	for mode in 3:
		if not sweep(mode): failures+=1
	print(checks," live flight mounts. Max change on redirected exit, stunt and yaw error: ",mount_error)
	if incomplete!=0 or checks!=ramps*3*2*4 or mount_error.length()>.0001:
		push_error("The air mount must use the present vehicle heading, independently of the exit and roll")
		failures+=1
	print("Camera transitions in three views over ",ramps*doses.size()," paths, ",failures," failures")
	quit(failures)


# Rotate only the possible exit, then roll the body and finally turn
# the car. Only the last change may turn the camera, in the same tick.
func check_mount(probe: Cam,d: Driver) -> void:
	probe.follow(d,DT,true)
	var view := probe.transform
	var joint := probe.arm
	var landing := d.jump.receiving
	var roll := d.air.rotation
	var heading := d.heading
	d.jump.receiving = landing*Basis(Vector3.UP,1.31)
	probe.follow(d,DT)
	var exit_error := maxf(probe.position.distance_to(view.origin),probe.basis.z.distance_to(view.basis.z))
	d.air.rotation = Quaternion(Vector3(.4,.1,.91).normalized(),2.69)*roll
	probe.follow(d,DT)
	var stunt_error := maxf(probe.position.distance_to(view.origin),probe.basis.y.distance_to(view.basis.y))
	d.heading += .39
	probe.follow(d,DT)
	var turned := joint*Basis(Vector3.UP,-.39)
	var response := maxf(probe.arm.z.distance_to(turned.z),probe.arm.y.distance_to(turned.y))
	mount_error = mount_error.max(Vector3(exit_error,stunt_error,response))
	d.heading = heading
	d.air.rotation = roll
	d.jump.receiving = landing
	checks+=1


func sweep(mode: int) -> bool:
	var cam := Cam.new()
	cam.mode = mode
	var probe := Cam.new()
	probe.mode = mode
	root.add_child(probe)
	largest = Vector3.ZERO
	steps = 0
	worst.clear()
	root.add_child(cam)
	for j in (Course.Tour.ACTIVE if tour else Course.Tour.CLASSIC):
		var c := Course.new(j)
		for ramp in c.roads:
			if ramp.action!="ramp": continue
			for dose: float in doses:
				var high := dose<0.
				var d := Driver.new(c,0,1,true,true)
				d.speed = 77.
				d.distance = ramp.at(maxf(0.,ramp.length-37.))
				d.road_id = ramp.id
				d.nitro = d.tank_capacity
				d.input.gas=1.
				d.input.boost=high
				d.input.brake=float(dose==0.)
				var air := -1
				var phase := 0
				var prev := Transform3D()
				var peak := Vector3.ZERO
				var time := -1.
				var when_jump := -1.
				for i in 660:
					if d.flight>=0:
						if dose>0.: d.input.boost = d.jump.elapsed<dose
						air=1
						d.input.brake=0.
						d.input.steer=0.
					elif air>0:
						air+=1
						if air>(90 if mode==2 else 27): break
						d.input.steer=0.
					else: d.input.steer=d.aim_at(ramp,ramp.local_m(d.distance),0.)
					var prior := cam.basis
					var fv := cam.fov
					d.step(DT,(i+1)*DT)
					cam.follow(d,DT,i==0)
					if dose<=0. and d.jump.active and phase<4 and d.flight>=[.08,.38,.77,.94][phase]:
						check_mount(probe,d)
						phase += 1
					var relative := cam.global_transform
					relative.origin -= d.pose().origin
					if i>0:
						var turn := rad_to_deg(prior.get_rotation_quaternion().angle_to(cam.basis.get_rotation_quaternion()))
						var offset := relative.origin.distance_to(prev.origin)
						var lens := absf(fv-cam.fov)
						if lens>.64 and OS.get_cmdline_user_args().has("--trace"):
							print("Lens ",j," / ",ramp.id," tick ",i," air ",air," speed ",d.speed," collision ",d.collision," road ",d.road_id," landing ",d.landed," velocity ",d.lateral_speed," fov ",fv," -> ",cam.fov)
						if turn>peak.x: time=d.flight if d.flight>=0. else -float(i)
						if offset>peak.y: when_jump=d.flight if d.flight>=0. else -float(i)
						peak=peak.max(Vector3(turn,offset,lens))
						steps+=1
					prev=relative
				if air<2 or d.flight>=0.:
					incomplete+=1
					if incomplete<=4:push_error("Incomplete launch on "+str([c.ALL_KEYS[j],ramp.id,dose,air]))
				largest=largest.max(peak)
				worst.append([peak.x,peak.y,peak.z,c.ALL_KEYS[j],ramp.id,dose,time,when_jump])
	worst.sort_custom(func(a,b):return a[0]>b[0])
	if OS.get_cmdline_user_args().has("--trace"):
		for r in worst.slice(0,7): print(r)
	var worst_turn: Array = worst[0]
	worst.sort_custom(func(a,b):return a[1]>b[1])
	print("Mode ",mode," steps ",steps," rotation,offset,lens: ",largest," largest offset on ",worst[0])
	var max_travel: float = [.35,.51,.51][mode]
	var complete := worst.size()==ramps*doses.size() and steps>17500*doses.size()
	var continuous := largest.x<1.8 and largest.y<max_travel and largest.z<.68
	if not complete: push_error("Expected %d camera passes. Got %d in %d steps."%[ramps*doses.size(),worst.size(),steps])
	if not continuous: push_error("Discontinuous camera at a launch or landing "+str(worst_turn)+" / "+str(worst[0]))
	probe.free()
	cam.free()
	return complete and continuous
