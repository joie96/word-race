extends SceneTree
## The loop is a vertical revolution in the actual road frame. A facing
## fork exposes the driving surfaces to one another over a sustained span.
const Cam = preload("res://race/chase.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Profile = preload("res://core/profile.gd")
const DT := 1./120.
var failed := 0
var checks := 0
var frames := 0
var fleet_runs := 0
var loop_total := 0
var paired := 0
var compact := 0
var facing_total := 0
var turns := 0
var shafts := 0
var cameras: Array[Cam] = []
var peak := Vector4.ZERO
var swing := Vector4.ZERO
var shortest := 9999.
var narrow := 9999.


func expect(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		if failed<16: printerr("FAIL ",label)
		failed+=1


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.laps = 3
	Profile.steering[0] = 0
	Profile.settings.shake = false
	run.call_deferred()


func view(c: Course, e: Course.Road, first: float, last: float, lane: float, model: int, speed: float, path: Array[Course.Road]=[]) -> void:
	# The grid includes both shoulders, boosted travel and the aperture
	# of the other path. Use real vehicle and camera transforms at 120 Hz.
	var d := Driver.new(c,0,model,true,true)
	d.speed = speed
	d.road_id = e.id
	d.boosting = speed>90.
	d.lane = lane
	var label := "%s %d/%d lane %.1f " % [Course.ALL_KEYS[c.track_id],e.id,model,lane]
	var s := first
	var step := speed*Driver.Dynamics.ROAD_RATE*DT
	var prev := Vector3.ZERO
	var snapped := true
	var n := 0
	var piece:=0
	var offset:=0.
	while s<=last:
		if piece+1<path.size() and s-offset>e.length:
			offset+=e.length
			piece+=1
			e=path[piece]
			d.road_id=e.id
		d.distance = e.at(s-offset)
		var pose := d.pose()
		for j in cameras.size():
			var cam := cameras[j]
			d.input.look_back = j==3
			var before := cam.transform
			cam.follow(d,DT,snapped)
			if snapped: continue
			var rotation := rad_to_deg(before.basis.get_rotation_quaternion().angle_to(cam.basis.get_rotation_quaternion()))
			var motion := ((cam.position-before.origin)-(pose.origin-prev)).length()
			peak[j] = maxf(peak[j],rotation)
			swing[j] = maxf(swing[j],motion)
			if rotation>3.32 or motion>.87 or not cam.transform.is_finite() or cam.basis.y.dot(pose.basis.y)<.85:
				expect(false,label+"camera %d / %d angle %.3f step %.3f"%[j,n,rotation,motion])
			if j!=2:
				var aim := cam.to_local(pose*Vector3(0.,.736,0.))
				if aim.z> -3. or absf(aim.x/aim.z)>.22: expect(false,label+"lost car")
			frames+=1
		prev=pose.origin
		s+=step
		snapped=false
		n+=1
	expect(n>=120,label+"duration")


func loop(c: Course,e: Course.Road,first: float,last: float) -> void:
	loop_total+=1
	var label: String = Course.ALL_KEYS[c.track_id]+" loop "
	var start := e.sample(first)
	var end := e.sample(last)
	var top := e.sample((first+last)*.5)
	var gap := end.origin.distance_to(start.origin)
	narrow=minf(narrow,gap)
	var twin:bool=Course.ALL_KEYS[c.track_id] in ["w10","o08","v04","c10"]
	if twin:
		paired+=1
		expect(gap>28. and gap<35.,label+"side-by-side clearance")
		expect(last-first>200. and last-first<242.,label+"compact revolution")
	else:
		expect(gap>39. and gap<65.,label+"wide lead")
	expect(start.basis.y.dot(end.basis.y)>.99,label+"frame")
	expect(top.basis.y.dot(start.basis.y)<-.94,label+"inversion")
	expect(top.basis.z.dot(start.basis.z)<-.92,label+"heading")
	var height:=top.origin.y-start.origin.y
	expect((height>62. and height<77.) if twin else height>77.,label+"height")
	expect(-e.sample(lerpf(first,last,.25)).basis.z.y>.88,label+"climb")
	expect(e.sample(lerpf(first,last,.75)).basis.z.y>.88,label+"dive")
	for id in 3:
		view(c,e,first-82.,last+82.,(id-1)*6.8,[0,3,28][id],[91.,144.,144.][id])


func opposite(c: Course,e: Course.Road,first: float,last: float) -> void:
	facing_total+=1
	var label: String = Course.ALL_KEYS[c.track_id]+" overhead "
	# Follow the direct path under the entire upper span. The first
	# segment can now end at another fork, still under the same span.
	var low: Array[Course.Road]=[]
	for row in c.tour.alt:
		if int(row[0])!=e.id+1: continue
		for road_id in row: low.append(c.roads[int(road_id)])
	assert(not low.is_empty())
	var clear := 0.
	var visible := Vector2.ZERO
	for which in 2:
		var other: Array[Course.Road]=[]
		if which==0: other.assign(low)
		else: other.append(e)
		var d := Driver.new(c,0,3,true,true)
		d.speed = 94.
		for i in 180:
			var s := lerpf(first,last,i/180.)
			d.distance = e.at(s)
			d.road_id=e.id
			var index:=0
			while index+1<low.size() and low[index].end<d.distance: index+=1
			if which==1:
				d.road_id=low[index].id
				index=0
			var pose := d.pose()
			# Equal race progress is not equal position on asymmetric
			# detours. Measure the physical surface over the roof.
			var near := other[index].sample(other[index].local_m(d.distance))
			var closest := near.origin.distance_squared_to(pose.origin)
			for segment in other:
				for sample: Transform3D in segment.frames:
					var span := sample.origin.distance_squared_to(pose.origin)
					if span<closest:
						near=sample
						closest=span
			var diff := near.origin-pose.origin
			if which==0 and diff.normalized().dot(pose.basis.y)>.945 and near.basis.y.dot(pose.basis.y)<-.94 and diff.length()>34. and diff.length()<53.:
				clear+=(last-first)/180.
			var cam := cameras[0]
			cam.follow(d,DT,true)
			for ahead in [60.,80.,105.,130.,153.,182.]:
				var station := other[index].local_m(d.distance)+float(ahead)
				var link:=index
				while link+1<other.size() and station>other[link].length:
					station-=other[link].length
					link+=1
				if link==other.size()-1 and station>=other[link].length-44.: break
				var target := other[link].sample(station)
				var aim := cam.to_local(target.origin+target.basis.y)
				if aim.z< -20. and absf(aim.x/aim.z)<.83 and aim.y/(-aim.z)>.025 and aim.y/(-aim.z)<tan(deg_to_rad(cam.fov*.48)) and target.basis.y.dot(cam.basis.y)<-.73:
					visible[which]+=(last-first)/180.
					break
	shortest = minf(shortest,clear)
	print(label," opposite %.1f m in view %.1f / %.1f m"%[clear,visible.x,visible.y])
	expect(clear>125.,label+"decks must face one another")
	expect(visible.x>=45. and visible.y>=45.,label+"opponents ahead through both windscreens")
	for id in 3:
		view(c,e,12.,e.length-12.,(id-1)*6.8,[0,3,28][id],[91.,144.,144.][id])
	var full:=0.
	for arm in low: full+=arm.length
	view(c,low[0],12.,full-12.,0.,3,144.,low)


func vertical(c: Course,e: Course.Road,first: float,last: float,kind: String) -> void:
	var label:=str(Course.ALL_KEYS[c.track_id]," ",e.id," ",kind," ")
	var start:=e.sample(first)
	var end:=e.sample(last)
	var top:=e.sample((first+last)*.5)
	var sense:=1. if kind in ["cliff","lift"] else -1.
	var up:=0
	var down:=0
	for m in range(ceili(first),floori(last)):
		var slope:float=-e.sample(m).basis.z.y*sense
		if slope>.985 and m<(first+last)*.5:up+=1
		if slope<-.985 and m>(first+last)*.5:down+=1
	expect(up>60 and down>60,label+"sustained near-vertical travel on both sides")
	expect((top.origin.y-start.origin.y)*sense>130.,label+"height")
	if kind in ["cliff","well"]:
		turns+=1
		var radius:=start.origin.distance_to(Vector3(end.origin.x,start.origin.y,end.origin.z))*.5
		if radius<30.:
			compact+=1
			expect(radius>=21. and radius<27.,label+"compact U turn")
		else:expect(radius>32.,label+"wide U turn")
		expect(start.basis.z.dot(end.basis.z)<-.97,label+"real U turn")
		expect(absf(top.basis.y.y)<.06,label+"steering plane stays on the wall at the apex")
	else:
		shafts+=1
		expect(start.basis.z.dot(end.basis.z)>.97 and top.basis.y.y>.96,label+"level exit through shaft")
	for i in 3:
		view(c,e,first-61.,last+61.,(i-1)*6.8,[0,3,28][i],[91.,144.,144.][i])


# Use normal steering and pedal inputs on both coils without resetting on
# the central foot. Include the approach, the boost strips and the return
# leg on the wall. A strip passed while flying over a crest won't count.
func drive_section(c: Course,e: Course.Road,a: float,b: float,boosts:=0) -> void:
	var first := maxf(a,1.)
	var last := minf(b,e.length-1.6)
	for model in Driver.Vehicle.NAMES.size():
		var d := Driver.new(c,0,model,true,true)
		d.distance = e.at(first)
		d.road_id = e.id
		d.speed = 80.
		var done := false
		for tick in 2800:
			if d.road_id!=e.id or d.missed_time>0.: break
			var m := e.local_m(d.distance)
			if m>=last:
				done = true
				break
			if tick%4==0:
				var target := minf(d.corner_speed(e,m,0.,.87,.084),89.)
				d.input.gas = float(d.speed<=target)
				d.input.brake = clampf((d.speed-target)*.37,0.,1.)
				d.input.steer = d.aim_at(e,m,0.,.04)
			d.step(DT,(tick+1)*DT)
		expect(done and not d.rail_contacts and not d.missed_jumps,"%s/%d model %d contacts %d"%[Course.ALL_KEYS[c.track_id],e.id,model,d.rail_contacts])
		if boosts>0:
			expect(d.pad_count==boosts,"%s/%d model %d collected %d/%d strips"%[Course.ALL_KEYS[c.track_id],e.id,model,d.pad_count,boosts])
		fleet_runs+=1


func run() -> void:
	for i in 4:
		var cam := Cam.new()
		cam.mode = i%3
		root.add_child(cam)
		cameras.append(cam)
	var fleet := "--fleet" in OS.get_cmdline_user_args()
	for track in Course.Tour.EXTRAS:
		Profile.track=track
		var c := Course.new(track)
		var first_turn := {}
		for stunt in c.tour.get("tricks",[]):
			var e := c.roads[int(stunt[1])]
			if stunt[0]=="loop": loop(c,e,float(stunt[2]),float(stunt[3]))
			elif stunt[0]=="mirror": opposite(c,e,float(stunt[2]),float(stunt[3]))
			else: vertical(c,e,float(stunt[2]),float(stunt[3]),stunt[0])
			if not fleet: continue
			if stunt[0]=="loop":
				if first_turn.has(e.id): drive_section(c,e,first_turn[e.id]-102.,stunt[3]+55.)
				else: first_turn[e.id]=stunt[2]
			elif stunt[0] in ["cliff","well"]:
				var start := e.sample(stunt[2]).origin
				var end := e.sample(stunt[3]).origin
				var radius := Vector2(end.x-start.x,end.z-start.z).length()*.5
				var first := float(stunt[2])
				var last := float(stunt[3])
				var approach := first if stunt[0]=="well" else last
				for pad in e.pads:
					if pad.x>=first-10.1 and pad.x<last:
						approach=minf(approach,pad.x)
				drive_section(c,e,approach-16.,last-15.,2 if radius<30. else 3)
	if fleet:
		print("Fleet ",fleet_runs," passages with normal pedals and steering")
		expect(fleet_runs==(turns+paired/2)*Driver.Vehicle.NAMES.size(),"all hairpins and double loops")
	expect(loop_total==20 and facing_total==9 and turns==25 and shafts==10,"stunt roster")
	expect(paired==8 and compact==12,"4 twin, 12 single, 12 compact and 13 wide hairpins")
	print("Wall hairpins ",turns," vertical shafts ",shafts)
	print("Frames ",frames," peak degrees ",peak," motion ",swing)
	print("Loops ",loop_total," min lead ",narrow," facing ",facing_total," min opposite ",shortest)
	print("Vertical ribbons ",checks," checks, ",failed," failures")
	quit(1 if failed else 0)
