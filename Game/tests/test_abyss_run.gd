extends SceneTree
## The 3.19 m fork just beyond the Abyss Run wall has a shared apron.
## Test the choice itself, a recorded crossover and complete wall exits.
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Fleet = preload("res://race/fleet.gd")
const Profile = preload("res://core/profile.gd")
const Cam = preload("res://race/chase.gd")
const DT := 1./120.
const SPEEDS := [65.,82.,102.]
const INPUTS := [-.36,-.45,-.525,-.62,-.72,-.87,-1.]
const HEADINGS := [-.48,-.22,.0,.22,.48]
const LANES := [-1.25,0.,1.25]
var checks := 0
var failures := 0
var pairs := 0
var runs := 0
var switches := 0
var aim_delta := 0.
var up_delta := 0.
var steering_error := 0.
var hood_error := 0.
var eye_delta := Vector4.ZERO
var peaks := Vector4.ZERO
var reversals := 0
var returns_to_wall := 0
var reverse_peak := 0.
var cams: Array[Cam] = []


func expect(ok: bool, label: String) -> void:
	checks+=1
	if ok: return
	if failures<10: push_error(label)
	failures+=1


func _initialize() -> void:
	Profile.testing = true
	Profile.loaded = true
	Profile.steering[0] = 0
	Profile.settings.shake = false
	Profile.laps = 3
	run.call_deferred()


func mount(d: Driver,j: int,snap := false) -> void:
	d.input.look_back = j==3
	cams[j].follow(d,DT,snap)


func compare_routes(c: Course,f: Course.Road,model: int,angle: float,x: float,speed: float) -> void:
	var left: Array[Transform3D] = []
	var pivot: Vector3
	var first: int
	for action in [-1,1]:
		var d := Driver.new(c,0,model,true,true)
		d.road_id = f.id
		d.heading = angle
		d.lane = x
		d.distance = f.at(f.length-.125)
		d.speed = speed
		d.race_time = 65.
		d.input.steer = action
		# Change only the route address. A physics step would also steer the tyres.
		d._advance(f,f.length-.125,.125)
		d.input.steer = 0.
		var label := "%s, yaw %.3f x%.2f at %.0f"%[Fleet.NAMES[model],angle,x,speed]
		if action<0:
			first = d.road_id
			pivot = d.pose().origin
		else:
			expect(first!=d.road_id,"Different exits "+label)
			expect(pivot.distance_to(d.pose().origin)<.001,"Common position "+label)
		for j in cams.size():
			mount(d,j,true)
			var cam := cams[j]
			if j==2:
				# At nonzero offsets the front wheels can already be on a
				# different slope. Check the physical bonnet mount in this case.
				var eye := d.body_frame()*Vector3(0.,Cam.COCKPIT[model]+d.heave+d.body_pitch*.83,-.76)
				hood_error = maxf(hood_error,eye.distance_to(cam.position))
				expect(eye.distance_to(cam.position)<.0001,"Bonnet mount "+label)
			if action<0:
				left.append(cam.transform)
			else:
				var prior := left[j]
				var aim := rad_to_deg(prior.basis.z.angle_to(cam.basis.z))
				var up := rad_to_deg(prior.basis.y.angle_to(cam.basis.y))
				var shift := prior.origin.distance_to(cam.position)
				aim_delta = maxf(aim_delta,aim)
				up_delta = maxf(up_delta,up)
				eye_delta[j] = maxf(eye_delta[j],shift)
				expect(aim<.01 and up<.01,"Branch pan "+label)
				expect(shift<(.005 if j==2 else .002),"Branch shift "+label)
				pairs+=1
			# Vehicle heading must move the camera immediately by the same angle.
			var before := cam.arm.z
			d.heading+=.08
			mount(d,j)
			var error := absf(rad_to_deg(before.angle_to(cam.arm.z)-.08))
			steering_error = maxf(steering_error,error)
			expect(error<.001,"Steering response "+label)
			d.heading = angle


func replay_switch(c: Course) -> void:
	# Big Bore 460, tick 170 in the original failing trace. The previous
	# two displacements give the approximate longitudinal and lateral speeds.
	var d := Driver.new(c,0,28,true,true)
	var road := c.roads[23]
	d.road_id = road.id
	d.distance = road.at(5.30)
	d.lane = -1.091
	d.steer = -.36
	d.heading = -.691
	d.steering_rate = -.79
	d.lateral_speed = -35.15
	d.speed = 71.45
	d.input.gas = 1.
	d.input.steer = -.36
	for j in cams.size(): mount(d,j,true)
	d.step(DT,171*DT)
	expect(d.road_id==24 and d.cross_hold>0.,"Big Bore 460 must cross at tick 171")
	for j in cams.size():
		var before := cams[j].transform
		mount(d,j)
		var turn := before.basis.get_rotation_quaternion().angle_to(cams[j].basis.get_rotation_quaternion())
		print("Reconstructed step #171 view %d turn %.5f deg"%[j,rad_to_deg(turn)])
		expect(rad_to_deg(turn)<1.,"Pan at the shared surface in view %d"%j)


func drive(c: Course,wall: Course.Road,model: int,speed: float,correction: float,hold: bool) -> void:
	var d := Driver.new(c,0,model,true,true)
	d.distance = wall.at(wall.length-69.)
	d.road_id = wall.id
	d.lane = 18.*wall.wall
	d.input.gas = 1.
	d.speed = speed
	d.nitro = 91.
	d.input.boost = speed>90.
	var passed := -1
	var transitions := 0
	var turned := false
	var straighten := false
	var fork := c.roads[wall.exits[0]]
	for i in 310:
		if d.road_id!=wall.id and passed<0: passed = i
		# A car sliding against the rail at full lock may need more than
		# 36 ticks to reach the second seam. Wait for both transitions.
		if passed>=0 and i>passed+36 and transitions>=2: break
		d.input.steer = wall.wall*(.19 if i<49 else correction)
		# Replay the sustained steering input, including legal U-turns.
		# Also drive every combination out through an actual fork exit.
		if not hold and absf(d.heading)>.7: straighten = true
		if straighten: d.input.steer = clampf(-d.heading*1.35,-1.,1.)
		var prev := d.road_id
		var yaw := d.heading
		d.step(DT,i*DT)
		turned = turned or absf(d.heading)>PI*.5
		if prev!=d.road_id:
			transitions+=1
			if d.cross_hold>0.: switches+=1
		for j in cams.size():
			var before := cams[j].transform
			mount(d,j,i==0)
			if prev==d.road_id or i==0: continue
			if d.road_id==wall.id and prev==fork.id:
				if j==0: returns_to_wall+=1
				# At full lock the driver's own yaw can exceed 1 degree per
				# step going back onto the wall. Bound the *added* turn.
				var expected := Basis(cams[j].arm.y,yaw-d.heading)*before.basis
				var error := rad_to_deg(expected.get_rotation_quaternion().angle_to(cams[j].basis.get_rotation_quaternion()))
				reverse_peak = maxf(reverse_peak,error)
				expect(error<1.,"Reverse turn %s tick %d view %d %.3f deg"%[Fleet.NAMES[model],i,j,error])
				continue
			var turn := before.basis.get_rotation_quaternion().angle_to(cams[j].basis.get_rotation_quaternion())
			var degrees := rad_to_deg(turn)
			peaks[j] = maxf(peaks[j],degrees)
			expect(degrees<1.,"Turn %s tick %d view %d %.3f deg"%[Fleet.NAMES[model],i,j,degrees])
	if hold and turned:
		reversals+=1
	else:
		expect(transitions>=2 and d.road_id in fork.exits,"Exit %s %.1f steer %.3f"%[Fleet.NAMES[model],speed,correction])
	runs+=1


func run() -> void:
	for j in 4:
		var camera := Cam.new()
		camera.mode = j%3
		root.add_child(camera)
		cams.append(camera)
	var c := Course.new(Course.KEYS.find("sc2"))
	var wall := c.roads[21]
	var fork := c.roads[wall.exits[0]]
	print("Abyss Run wall ",wall.id,", fork ",fork.id," length ",fork.length," m, exits ",fork.exits)
	expect(wall.wall!=0 and fork.action=="fork","Abyss Run wall and fork")
	replay_switch(c)
	for model in Fleet.NAMES.size():
		for speed: float in SPEEDS:
			for push: float in INPUTS:
				drive(c,wall,model,speed,push,true)
				drive(c,wall,model,speed,push,false)
			for angle: float in HEADINGS:
				for x: float in LANES: compare_routes(c,fork,model,angle,x,speed)
	expect(pairs==Fleet.NAMES.size()*SPEEDS.size()*HEADINGS.size()*LANES.size()*cams.size(),"View coverage")
	expect(switches>0,"Live route transfers")
	expect(reversals>0 and returns_to_wall>0,"Reverse traversal coverage")
	for cam in cams: cam.free()
	print("Matched left/right views ",pairs,", peak [aim, up, steering error] deg ",Vector3(aim_delta,up_delta,steering_error))
	print("World shift m [near, far, bonnet, rear] ",eye_delta,", bonnet mount error m ",hood_error)
	print("Sustained input reversals ",reversals,", returns to wall ",returns_to_wall,", peak additional reverse turn deg ",reverse_peak)
	print("Wall exit ",runs," drives, ",switches," shared switches, max camera turn deg ",peaks)
	print("Abyss Run ",checks," checks, ",failures," failures")
	quit(int(failures>0))
