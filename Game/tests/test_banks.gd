extends SceneTree
## Drive every wall in both directions across its fillet. Measure the actual
## camera basis in all three views and rear view at the fixed 120 Hz tick.
const Cam = preload("res://race/chase.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Profile = preload("res://core/profile.gd")
const DT := 1./120.
var checks := 0
var failed := 0
var runs := 0
var steps := 0
var banks := 0
var peak := Vector4.ZERO
var swing := Vector4.ZERO
var seam := 0.
var mount := 0.
var cameras: Array[Cam] = []
var model := 1


func expect(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		if failed<10: printerr("FAIL ",label)
		failed+=1


func car(c: Course,e: Course.Road,s: float,x: float,speed: float) -> Driver:
	var d := Driver.new(c,0,model,true,true)
	d.distance = e.at(s)
	d.road_id = e.id
	d.lane = x*e.wall
	d.input.gas = 1.
	d.speed = speed
	d.nitro = 91.
	d.input.boost = speed>90.
	return d


# At exactly the same world pose a left and right correction must both
# start to move the rack immediately, including while following a taper.
func oppose(c: Course,e: Course.Road,s: float,x: float) -> void:
	var a := car(c,e,s,x,77.)
	var b := car(c,e,s,x,77.)
	a.input.steer = e.wall
	b.input.steer = -e.wall
	var label := "%d:%d %.2f@%.2f"%[c.track_id,e.id,s,x]
	var contact := -1
	var separation := 0.
	for i in 32:
		a.step(DT,i*DT)
		b.step(DT,i*DT)
		if contact<0:
			if a.rail_contacts or b.rail_contacts: contact=i
			else: separation=maxf(separation,(a.lane-b.lane)*e.wall)
		if i==0:
			expect(a.steer*e.wall>.01 and b.steer*e.wall<-.01,label+" immediate steer")
			expect(a.steering_rate*e.wall>0. and b.steering_rate*e.wall<0.,label+" first turn")
	expect((a.heading-b.heading)*e.wall>.09,label+" independent yaw")
	if contact<0:
		expect((a.lane-b.lane)*e.wall>.42,label+" independent trajectory")
	else:
		# The closing rail can intercept both paths. Steering separates
		# them on the free surface, right up to the first real impact.
		expect(separation>.002 or contact<6,label+" no independent motion before strike %.4f, tick %d"%[separation,contact])


func ride(c: Course,e: Course.Road,pattern: int,speed: float) -> void:
	var pos: float = [e.length*.29,e.length*.32,e.length-69.,e.length-69.,e.length*.27,1.][pattern]
	var x: float = [0.,29.,35.,18.,0.,0.][pattern]
	var d := car(c,e,pos,x,speed)
	var last := d.pose()
	var end := -1
	var label := "%s %d/%d %.0f car %d"%[Course.ALL_KEYS[c.track_id],e.id,pattern,speed,model]
	for i in 228:
		if pattern==4:
			# Straddle the 45 degree point with small tyre-width corrections.
			var at := pos+speed*Driver.Dynamics.ROAD_RATE*i*DT
			if at>=e.length*.68: break
			d.distance = e.at(at)
			d.lane = (e.wall_foot(at)+Course.WALL_RADIUS*PI*.25+.1*sin(i*.27))*e.wall
		else:
			if d.road_id!=e.id:
				if end<0: end=i
				if i>=end+21: break
			d.input.steer = 0.
			match pattern:
				0,5:
					if i<68: d.input.steer=e.wall
					elif i<147: d.input.steer=-e.wall
				1:
					if i<67: d.input.steer=-e.wall
					elif i<121: d.input.steer=e.wall
				3: d.input.steer=e.wall*(.19 if i<49 else -.36)
			d.step(DT,i*DT)
		var pose := d.pose()
		for j in cameras.size():
			var cam := cameras[j]
			d.input.look_back = j==3
			var before := cam.transform
			var angle := cam.horizon_roll
			cam.follow(d,DT,i==0)
			if i==0: continue
			var change := rad_to_deg(before.basis.get_rotation_quaternion().angle_to(cam.basis.get_rotation_quaternion()))
			var relative := (cam.position-before.origin)-(pose.origin-last.origin)
			var delta := rad_to_deg(absf(angle-cam.horizon_roll))
			mount = maxf(mount,delta)
			peak[j] = maxf(peak[j],change)
			swing[j] = maxf(swing[j],relative.length())
			if pattern==4:
				seam=maxf(seam,absf(rad_to_deg(cam.horizon_roll)*e.wall-45.))
			if not cam.transform.is_finite() or delta>1.65 or change>(3.26 if j==3 else 2.64) or relative.length()>.67:
				expect(false,label+" frame %d camera %d turn %.2f horizon %.2f step %.3f"%[i,j,change,delta,relative.length()])
			if j!=2:
				var aim := cam.to_local(pose*Vector3(0.,.736,0.))
				if aim.z> -3. or absf(aim.x/aim.z)>.22: expect(false,label+" lost car")
			steps+=1
		last=pose
	runs+=1


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.laps = 3
	Profile.steering[0] = 0
	Profile.settings.shake = false
	run.call_deferred()


func run() -> void:
	for i in 4:
		var cam := Cam.new()
		cam.mode = i%3
		root.add_child(cam)
		cameras.append(cam)
	var tour:="--all" in OS.get_cmdline_user_args()
	for id in (Course.Tour.ACTIVE if tour else Course.Tour.CLASSIC):
		var c := Course.new(id)
		for e in c.roads:
			if not e.wall: continue
			for car_id in [1,3,28]:
				model=car_id
				for speed in [65.,82.,102.]:
					for pattern in 6: ride(c,e,pattern,speed)
				for x in [4.5,8.,13.4,18.,24.,32.]:
					oppose(c,e,e.length*.45,x)
				oppose(c,e,e.length-37.,16.)
				oppose(c,e,e.length-21.,10.)
			banks+=1
	for cam in cameras: cam.free()
	expect(banks==(53 if tour else 12) and runs==banks*54 and steps>banks*33000,"all wall rides")
	expect(seam<1.6,"45 degree edge")
	print("Camera peaks per tick ",peak," deg | relative travel ",swing," m")
	print("BANKS %d walls, %d runs, %d camera steps, %.3f deg max bank step, %.3f deg edge error, %d checks, %d failures"%[banks,runs,steps,mount,seam,checks,failed])
	quit(failed)
