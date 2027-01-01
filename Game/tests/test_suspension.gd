extends SceneTree
## Sample all road surfaces with production models. Compare the signed
## tyre clearance before and after the suspension follows the triangles.
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Driver = preload("res://race/driver.gd")
const Deck = preload("res://world/road_mesh.gd")
var failures := 0
var hits := 0
var missed := 0
var old_error := 0.
var new_error := 0.
var peak := 0.
var large := 0
var index := 0
var sampled := {}
var trace := false


var branches := {}
var old_missed := 0
var old_hits := 0
var errors := []
var dives := 0
var air := 0
var lift_max := 0.
var drop_max := 0.

func sample(rig: Vehicle,surface: TriangleMesh,pose: Transform3D,guide: Transform3D,edge: int, station: float, lane: float) -> void:
	rig.transform = pose
	var n := pose.basis.y
	rig.suspend(.014,surface)
	var neutral := rig.body.position
	for tire: Node3D in rig.wheels.get_children():
		var base: Vector3 = neutral+tire.get_meta("neutral")
		var radius: float = tire.get_meta("radius")
		var original := guide*base
		var h := guide.basis.y
		var foot := original-h*radius
		var before := surface.intersect_segment(foot+h*1.25,foot-h*1.25)
		if before.is_empty():
			old_missed+=1
		else:
			var before_normal: Vector3 = before.normal
			old_hits+=1
			old_error+=absf(before_normal.dot(original-before.position)-radius)
		var center := pose*(rig.suspension.transform*(neutral+tire.position))
		var point := center-n*radius
		var hit := surface.intersect_segment(point+n*1.25,point-n*1.25)
		if hit.is_empty():
			missed+=1
			if trace and missed<12: print("OFF ",rig.model," ",edge," ",station," ",lane," ",tire.name)
			continue
		var axis: Vector3 = hit.normal
		var target: Vector3 = hit.position
		var signed_dist := axis.dot(center-target)-radius
		var error := absf(signed_dist)
		hits+=1
		new_error+=error
		if trace: errors.append(error)
		if error>.06:
			large+=1
			if signed_dist<0:
				dives+=1
				drop_max=maxf(drop_max,error)
			else:
				air+=1
				lift_max=maxf(lift_max,error)
			if not branches.has(edge): branches[edge]=[0,station,station,0.,0.,0.,0.]
			var stats: Array = branches[edge]
			stats[0]+=1
			stats[2]=station
			if absf(stats[3])<error:
				stats[3]=signed_dist
				stats[4]=station
				stats[5]=lane
				stats[6]=axis.dot(n)
		if not is_finite(error): failures+=1
		peak=maxf(peak,error)


func run() -> void:
	Profile.loaded=true
	Profile.testing=true
	trace=OS.get_cmdline_user_args().has("--trace")
	var dense := OS.get_cmdline_user_args().has("--dense")
	var wall := OS.get_cmdline_user_args().has("--wall")
	var active: Vehicle
	for id in Course.NAMES.size():
		var course := Course.new(id)
		var deck := Deck.new()
		deck.build(course,2)
		var surface := course.running_surface
		if not surface:
			quit(1)
			return
		var first_hit := hits
		var first_miss := missed
		var base_error := new_error
		branches.clear()
		for r in course.roads:
			if r.height or r.length<6.1: continue
			if index%6==0:
				if active: active.free()
				active=Vehicle.new()
				root.add_child(active)
				var model := (index/6)%Vehicle.NAMES.size()
				sampled[model]=true
				active.build(model)
				active.suspension.rotation=Vector3(.013,0,.026)
			index+=1
			if wall and not r.wall: continue
			var pieces:=ceili((r.length-6.)/(1.58 if dense or wall else 4.15))
			for step in pieces+1:
				var s:=lerpf(3.,r.length-3.,step/float(pieces))
				var steering := -(.254 if dense or wall else .115)*sin(s*.348)
				var lanes := PackedFloat32Array([-r.side_width(s,-1.)+1.9,0.,r.side_width(s,1.)-1.9])
				if dense:
					for side: float in [-1.,1.]:
						var w := r.side_width(s,side)-1.9
						lanes.append(side*w*.35)
						lanes.append(side*w*.71)
				if (dense or wall) and r.wall:
					var extent := absf(r.lift(s))*Course.WALL_TRAVEL
					for dx: float in [1.1,3.8,6.4,8.5,10.6,13.,16.,20.,24.,28.,31.,extent-1.9]:
						if dx<=extent-1.9 and dx>0.: lanes.append(r.wall*(r.width(s)+dx))
					var bound := r.width(s)+extent-Driver.wall_clearance(r,s,Vehicle.dimensions(active.model),steering)
					for n in lanes.size():
						if lanes[n]*r.wall>bound: lanes[n]=bound*r.wall
					lanes.append(bound*r.wall)
				for lane in lanes:
					var pose := r.axle_frame(s,lane,Vehicle.FRONT_AXLE[active.model],Vehicle.REAR_AXLE[active.model])
					var yaw := Basis(Vector3.UP,-steering)
					var guide := r.sample(s,lane)
					pose.basis*=yaw
					guide.basis*=yaw
					sample(active,surface,pose,guide,r.id,s,lane)
		deck.free()
		if trace:
			for j in branches:
				print(course.KEYS[id],"/",j," %d in %.2f-%.2f peak %.4f at %.2f/%.2f align %.2f"%branches[j])
		print(course.KEYS[id]," ",hits-first_hit," wheels ",missed-first_miss," no deck, mean gap mm ",snappedf(1000.*(new_error-base_error)/maxi(1,hits-first_hit),.001))
		await process_frame
	active.free()
	if trace:
		errors.sort()
		for f: float in [.5,.9,.95,.99,.995,.999,.9999]:
			print(f," ",errors[int(f*errors.size())]*1000.)
	print("old ",old_hits," missed ",old_missed," clips ",dives," max ",drop_max," air ",air," max ",lift_max)
	if hits<(1000 if wall else 100000) or missed or new_error>old_error*.12:
		failures+=1
	if not wall and (sampled.size()!=37 or large>0): failures+=1
	print(sampled.size()," models, ",hits," contacts, ",missed," edges, mean mm ",old_error*1000./old_hits," -> ",new_error*1000./hits," >60mm ",large," peak ",peak,", ",failures," failures")
	quit(int(failures>0))


func _initialize() -> void:
	run.call_deferred()
