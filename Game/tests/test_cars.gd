extends SceneTree
## Drives the entire garage over the race paths using a physical car, actual
## pickup layer and production controls. Optional --all runs the full matrix.
const Profile = preload("res://core/profile.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Props = preload("res://race/objects.gd")
const Pilot = preload("res://tests/pilot.gd")
const DT := 1.0/120.0
var failures := 0
var checks := 0


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.mode = Profile.QUICK
	run.call_deferred()


func expect(test: bool, label: String) -> void:
	checks += 1
	if not test:
		failures += 1
		push_error(label)


func outlet_test(rig: Vehicle, label: String) -> void:
	# The coil in each metal outlet is real imported geometry. Measure its
	# centre with suspension compression and steering applied, so a detached
	# or incorrectly scaled flame cannot pass just by matching a data table.
	var coils := [PackedVector3Array(),PackedVector3Array()]
	var sockets := Vector2(INF,INF)
	var front := PackedVector3Array()
	var headlights := Vector2(INF,INF)
	var projector := Vehicle.PROJECTOR_POS[rig.model] as Vector3
	var tab := false
	for mesh in rig.body.find_children("*","MeshInstance3D",true,false):
		for slot in mesh.mesh.get_surface_count():
			var finish: Material = mesh.mesh.surface_get_material(slot)
			if not finish: continue
			if finish.resource_name=="Number tab":
				tab = mesh.get_active_material(slot) is ShaderMaterial
			if finish.resource_name in ["Tail","Daylight"]:
				var lens: PackedVector3Array = mesh.mesh.surface_get_arrays(slot)[Mesh.ARRAY_VERTEX]
				var light := rig.lamp_socket
				var mat := rig.suspension.global_transform.affine_inverse()*(mesh as MeshInstance3D).global_transform
				for v in lens:
					var p := mat*v
					if finish.resource_name=="Tail":
						var side := 1 if p.x>0 else 0
						sockets[side]=minf(sockets[side],Vector3(absf(p.x),p.y,p.z).distance_to(light))
					elif absf(p.x)>.035 and p.z< -1.:
						var side := 1 if p.x>0 else 0
						var gap := Vector3(absf(p.x),p.y,p.z).distance_to(projector)
						headlights[side]=minf(headlights[side],gap)
						if p.x>0: front.append(p)
			if finish.resource_name!="Induction": continue
			var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(slot)[Mesh.ARRAY_VERTEX]
			for point in vertices:
				var p := rig.jets.to_local(mesh.to_global(point))
				if absf(p.z)<.043:
					coils[1 if p.x>0 else 0].append(p)
	expect(tab,"Race number "+label)
	expect(sockets.x<.054 and sockets.y<.054,"Running light "+label+" "+str(sockets))
	expect(front.size()>=4,"Headlamp "+label)
	if not OS.get_cmdline_user_args().has("--measure"):
		expect(headlights.x<.067 and headlights.y<.067,"Daylight flare "+label+" "+str(headlights))
	if not front.is_empty() and OS.get_cmdline_user_args().has("--measure"):
		var box := AABB(front[0],Vector3.ZERO)
		for p in front: box=box.expand(p)
		print("HEAD ",rig.model," ",Vehicle.NUMBER[rig.model]," ",box.get_center().snappedf(.001)," ",box.position.z," ",sockets)
	for j in 2:
		var nozzle := rig.jets.get_child(j*2) as MeshInstance3D
		var offset := nozzle.position-Vector3.BACK*(nozzle.mesh as CylinderMesh).height*.5
		var centre := AABB()
		for i in coils[j].size():
			if i==0: centre.position = coils[j][i]
			else: centre = centre.expand(coils[j][i])
		var gap := centre.get_center()-offset
		expect(coils[j].size()>=12 and gap.length()<.025,"Alignment %s #%d %s"%[label,j,gap])


func contact_test(rig: Vehicle, course: Course, label: String) -> void:
	# Measure the imported wheel axes against the landing deck. A tall
	# truck and a low snapfire should both roll down onto their fronts.
	var driver := Driver.new(course,0,rig.model,true,true)
	var approach := course.roads[course.first]
	var link := course.roads[approach.exits[0]]
	var deck := course.roads[link.exits[0]]
	driver.distance = deck.at(.3)
	driver.road_id = deck.id
	driver.rig = rig
	driver.air.lip = .198
	driver._touchdown(deck,.3)
	var rear_error := 0.
	var rise := 0.
	var settled := 0.
	var lowest := INF
	for tick in 53:
		driver.landed = maxf(0.,.34-tick*DT)
		driver.air.contact_age = tick*DT
		driver._suspension(DT,0.,deck,.3)
		driver.draw_vehicle(DT)
		var inverse := driver.pose().affine_inverse()
		for tire: Node3D in rig.wheels.get_children():
			var point := inverse*tire.global_position
			var gap := point.y-float(tire.get_meta("radius"))
			lowest = minf(lowest,gap)
			if point.z>0.: rear_error = maxf(rear_error,absf(gap))
			elif tick==0: rise = maxf(rise,gap)
			if tick==52: settled = maxf(settled,absf(gap))
	expect(rear_error<.032 and lowest>-.032,"Rear contact %s %.4f, %.4f"%[label,rear_error,lowest])
	expect(rise>.32 and settled<.027,"Nose settles %s %.4f, %.4f"%[label,rise,settled])


func wheel_test(model: int, wheel: MeshInstance3D, radius: float, label: String) -> void:
	var mesh := wheel.mesh
	var bore := INF
	var cover := 0.
	var width := 0.
	var finishes := 0
	var materials := 0
	for slot in mesh.get_surface_count():
		var mat := wheel.get_active_material(slot) as ShaderMaterial
		if not mat: continue
		var arrays := mesh.surface_get_arrays(slot)
		if mat.shader==Vehicle.WHEEL_FINISH:
			materials |= 1
			if not arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array: continue
			var kinds: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			for uv in kinds: finishes |= 1 << int(uv.x*5.)
		elif mat.shader==Vehicle.RUBBER:
			materials |= 2
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for point in points:
				cover = maxf(cover,Vector2(point.y,point.z).length())
				width = maxf(width,2.*absf(point.x))
			# A solid rubber end cap would hide the caliper behind the rim.
			for j in range(0,ids.size(),3):
				var p := points[ids[j]]+points[ids[j+1]]+points[ids[j+2]]
				bore = minf(bore,Vector2(p.y,p.z).length()/(3.*radius))
	expect(materials==3 and mesh.get_surface_count()==2,"Two wheel materials "+label)
	expect((finishes & 15)==15,"Machined, brushed, dark and painted metals "+label)
	expect(bore>.61 and bore<.78,"Open wheel bore %s %.3f"%[label,bore])
	expect(cover>=radius-.003 and cover<radius+.048,"Physical tread radius "+label)
	var rear := wheel.name.begins_with("Rear")
	var specs: Vector4 = Vehicle.TYRES[model]
	var x := specs.y if rear else specs.x
	var z := float(Vehicle.REAR_AXLE[model]) if rear else -float(Vehicle.FRONT_AXLE[model])
	expect(absf(absf(wheel.position.x)-x)<.002 and absf(wheel.position.z-z)<.002,"Track and wheelbase "+label)
	expect(absf(width-(specs.w if rear else specs.z))<.006,"Tyre width %s %.3f"%[label,width])


func shadow_test(rig: Vehicle,label: String) -> void:
	var refs := {}
	var casts := {}
	var total := 0
	var reduced := 0
	for part: MeshInstance3D in rig.body.find_children("*","MeshInstance3D",true,false):
		var count := 0
		for i in part.mesh.get_surface_count(): count+=part.mesh.surface_get_array_index_len(i)/3
		if part.cast_shadow==Vehicle.ShadowProxy.ONLY:
			var joint := part.get_parent()
			expect(not casts.has(joint) and part.transform==Transform3D.IDENTITY,label+" single shadow per joint")
			casts[joint]=part.get_aabb()
			reduced+=count
			continue
		expect(part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,label+" no double casting")
		var pivot: Node3D = part if part.get_parent()==rig.wheels else rig.body
		var bounds := pivot.global_transform.affine_inverse()*part.global_transform*part.get_aabb()
		refs[pivot]=refs[pivot].merge(bounds) if refs.has(pivot) else bounds
		total+=count
	expect(casts.size()==5 and refs.size()==5 and reduced>0 and reduced<total*.34,label+" shadow budget")
	for joint: Node3D in refs:
		expect(casts.has(joint),label+" wheel and body shadows")
		if not casts.has(joint):continue
		var full: AABB = refs[joint]
		var proxy: AABB = casts[joint]
		expect(full.position.distance_to(proxy.position)<.035 and full.end.distance_to(proxy.end)<.035,label+" outline "+joint.name)


func check_door(rig: Vehicle, label: String) -> void:
	# The entire printed glyph must be on one panel, in front of both the
	# inlet and the sill. Test the imported meshes at their actual scales.
	var number: int = Vehicle.NUMBER[rig.model]
	if number not in [12,19]: return
	var parts := []
	var blade: MeshInstance3D
	for piece: MeshInstance3D in rig.body.find_children("*","MeshInstance3D",true,false):
		if piece.cast_shadow==Vehicle.ShadowProxy.ONLY: continue
		parts.append([piece,piece.mesh.generate_triangle_mesh()])
		for slot in piece.mesh.get_surface_count():
			var original := piece.mesh.surface_get_material(slot)
			if not original or original.resource_name!="Race blade": continue
			blade = piece
			var coat := piece.get_active_material(slot) as ShaderMaterial
			expect(coat!=null and coat.get_shader_parameter("surface")==6,label+" print surface")
	expect(blade!=null,label+" number bezel")
	if not blade: return
	var half := .331 if number==12 else .403
	var outer := 1.027 if number==12 else 1.120
	for side: float in [-1.,1.]:
		var station := -.535 if number==12 else side*.255
		for row in range(-2,3):
			var lift := .12*row*half
			for column in range(-3,4):
				var z := station+side*(column*.125*half-.224*lift)
				var p := Vector3(side*outer,Vehicle.PRINT[rig.model].x+lift,z)
				var start := blade.to_global(p+Vector3.RIGHT*side*.17)
				var stop := blade.to_global(p-Vector3.RIGHT*side*.009)
				var closest := INF
				for pair in parts:
					var object: MeshInstance3D = pair[0]
					var mesh: TriangleMesh = pair[1]
					var hit := mesh.intersect_segment(object.to_local(start),object.to_local(stop))
					if not hit.is_empty():
						var point := blade.to_local(object.to_global(hit.position))
						closest=minf(closest,side*(p.x-point.x))
				expect(absf(closest)<.0025,"%s number exposed %s"%[label,p])


func verify_rig(index: int, course: Course) -> void:
	var label: String = Vehicle.NAMES[index]
	var rig := Vehicle.new()
	root.add_child(rig)
	rig.build(index,-1,true)
	shadow_test(rig,label)
	check_door(rig,label)
	if OS.get_cmdline_user_args().has("--measure"):
		var shape := AABB(Vector3.UP*.5,Vector3.ZERO)
		for part: MeshInstance3D in rig.body.find_children("*","MeshInstance3D",true,false):
			var bounds := rig.global_transform.affine_inverse()*part.global_transform*part.get_aabb()
			shape = shape.merge(bounds)
		print("BODY ",index," ",shape.position.snappedf(.001)," ",shape.end.snappedf(.001))
	expect(rig.body!=null and rig.enamel.size()>=2 and rig.wheels.get_child_count()==4,"Model "+label)
	expect(rig.rear!=null and rig.transfer!=null,"Lights and graphics "+label)
	for tire in rig.wheels.get_children():
		var wheel := tire as Node3D
		var height: float = wheel.position.y+rig.body.position.y
		var radius: float = wheel.get_meta("radius")
		expect(absf(height-radius)<.017,"Ground contact "+label+" "+str(tire.name))
		wheel_test(index,wheel as MeshInstance3D,radius,label+" "+str(tire.name))
	for choice: int in Profile.Designs.COUNT:
		rig.set_paint(choice)
		var color: Color = Profile.Designs.primary(index,choice)
		for finish in rig.enamel:
			expect(finish.get_shader_parameter("decorated")==(choice>=2) and finish.get_shader_parameter("lacquer")==color,"Paint %s %d"%[label,choice])
	rig.animate(DT,.62,.75,.03,.052,true,false,1.,true,.05)
	rig.suspend(-.026)
	outlet_test(rig,label)
	expect(rig.jets.visible and rig.sparks.emitting,"Turbo and contact "+label)
	var m := Transform3D.IDENTITY
	rig.stunt_effects(DT,m,.22,.68,0.,true)
	expect(rig.charge!=null and rig.charge.visible and rig.charge.halo_origin.z< -1.7,"Front charge "+label)
	var aura := rig.charge
	var dz := -aura.tip-float(Vehicle.NOSE[index])
	expect(absf(dz)<.46 and aura.halo_origin.y>.62 and aura.halo_origin.y<1.27,"Hood position "+label)
	expect(aura.cap.position.z-aura.cap.scale.z < aura.tip and aura.bolt.get_surface_count()>=4,"Corona and arcs "+label)
	# Track the two emitter positions in chassis space through an entire
	# roll and flip, including the instant the trailing end changes.
	for axis in [Vector3.FORWARD,Vector3.RIGHT]:
		for step in 24:
			var pivot := Vector3.UP*.70
			var turn := Basis(Vector3.RIGHT,1.04)*Basis(axis,step*TAU/24.)
			var pose := Transform3D(turn,pivot-turn*pivot)
			var source := aura.stream_origin(m,pose)
			var local := pose.affine_inverse()*source.origin
			expect(absf(local.x)<.001 and absf(local.y-.70)<.001 and local.z>=-rig.footprint.z and local.z<=rig.footprint.y and source.basis.is_equal_approx(pose.basis) and source.origin.z>=-.001,"Aerial wake "+label)
			var left := source*Vector3(-rig.footprint.x*.681,0.,0.)
			var right := source*Vector3(rig.footprint.x*.681,0.,0.)
			expect((right-left).normalized().dot(pose.basis.x)>.9999,"Wake rotates "+label)
	# Simulate fixed physics ticks. The two ribbons are sampled every
	# second tick and the previous 390 ms of each path stay in the mesh.
	for tick in range(48,107):
		m.origin.z = -.79*(tick-47)
		rig.transform = m
		rig.stunt_effects(DT,m,tick*DT/1.764,0.,0.,true,0.,false,1.764)
	expect(aura.wake_alpha>.9 and aura.wake.size()>=22 and aura.wake.size()<=24,"Charged wake "+label)
	expect(aura.wake[0].origin.z>aura.wake[-1].origin.z+30.,"Wake retains world history "+label)
	rig.stunt_effects(DT,m,.728,0.,0.,true,0.,false,1.764)
	expect(aura.wake_alpha==0.,"Charged wake expires "+label)
	rig.transform = Transform3D.IDENTITY
	m = Transform3D.IDENTITY
	rig.stunt_effects(DT,m,.283,0.,0.,false,0.,false,2.017)
	expect(aura.wake_alpha>.9 and aura.wake.size()==1,"New launch resets ribbons "+label)
	rig.position=Vector3(0.,0.,-23.)
	rig.stunt_effects(2.*DT,rig.transform,.29,0.,0.,false,0.,false,2.017)
	expect(aura.wake.size()==1 and aura.ages.size()==1,"No wake crossing a reset "+label)
	rig.transform=Transform3D.IDENTITY
	rig.stunt_effects(DT,m,.51,0.,0.,false,0.,false,2.017)
	expect(aura.wake_alpha==0.,"Short wake expires "+label)
	rig.stunt_effects(DT,m,.857,0.,0.,false)
	expect(aura.cap.visible and aura.plasma.get_shader_parameter("force")>.85,"Late charge "+label)
	rig.stunt_effects(DT,m,-1.,0.,.327,false)
	expect(not aura.cap.visible and aura.bolt.get_surface_count()>0,"Landing wave "+label)
	rig.stunt_effects(.4,m,-1.,0.,0.,false)
	expect(not aura.visible,"Charge decay "+label)
	contact_test(rig,course,label)
	rig.free()


# Keep the independent 15 classic driving benchmarks. They no longer
# define unlocks. test_design_drives runs the actual per-car missions.
const CLASSIC_SKILLS := [
	{level=0,skill="rings",value=35}, {level=0,skill="tricks",value=2},
	{level=1}, {level=0,skill="pad_count",value=4}, {level=0,skill="combos",value=1},
	{level=0,skill="tricks",value=8}, {level=0,skill="rings",value=30},
	{level=0,skill="boost_seconds",value=6}, {level=0,skill="wall_time",value=1},
	{level=1,skill="combos",value=3}, {level=1,skill="pad_count",value=6},
	{level=1,skill="drift_seconds",value=3}, {level=1,skill="ranges",value=2},
	{level=1,skill="rings",value=40}, {level=1,skill="tricks",value=10}
]


func drive(course: Course, model: int, props: Props) -> void:
	# This is a new race. A broken barrier or an active relay in one run
	# must never change the next driver's chances.
	course.start_switches(false)
	props.traffic.reset()
	var trace := OS.get_cmdline_user_args().has("--trace")
	var driver := Driver.new(course,0,model,true,false)
	for tick in range(1,Course.LIMITS[course.id]*120+1):
		if tick%8==1: Pilot.command(driver,props,course.id)
		var prev := driver.distance
		var before := driver.road_id
		driver.step(DT,tick*DT)
		if trace and driver.road_id!=before:
			print(" From ",before," to ",driver.road_id," lap ",driver.lap," gold ",driver.rings," charge ",snappedf(driver.nitro,.1)," pace ",snappedf(driver.speed,.1)," lane ",snappedf(driver.lane,.1)," lat ",snappedf(driver.lateral_speed,.1)," hd ",snappedf(driver.heading,.01)," turns ",driver.tricks," hard ",driver.failed_landings)
		props.collect(driver,prev)
		if driver.finish>0: break
	var report := "%s, %s: %s  %s  rings %d  tricks %d"%[Vehicle.NAMES[model],Course.NAMES[course.id],Profile.format_time(driver.finish),Profile.Unlocks.action(CLASSIC_SKILLS[course.id]),driver.rings,driver.tricks]
	if not OS.get_cmdline_user_args().has("--all"): print(report)
	expect(driver.lap==3 and driver.finish>0 and driver.finish<=Course.LIMITS[course.id],"Time "+report)
	# Position goals are checked against all five rivals in test_paint_drive.
	var condition: Dictionary = CLASSIC_SKILLS[course.id]
	if condition.has("skill"):expect(Profile.Unlocks.reached(condition,driver),"Target "+report)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var start := Time.get_ticks_msec()
	var first := Course.new(0)
	for car in Vehicle.NAMES.size(): verify_rig(car,first)
	expect(Vehicle.FILES.size()==37 and Vehicle.CLUBS.size()==5,"Roster")
	var races := 0
	for track in Course.NAMES.size():
		if args.has("--track") and track!=int(args[args.find("--track")+1]): continue
		Profile.track = track
		Profile.difficulty=CLASSIC_SKILLS[track].level
		Profile.prepare()
		var course := Course.new(track)
		var props := Props.new()
		root.add_child(props)
		props.build(course,1)
		for car in Vehicle.NAMES.size():
			if args.has("--car") and car!=int(args[args.find("--car")+1]): continue
			if args.has("--all") or args.has("--car") or car%15==track:
				drive(course,car,props)
				races += 1
		props.queue_free()
		await process_frame
		print(Course.KEYS[track],"   ",races," drives   ",Time.get_ticks_msec()-start," ms")
	print(races," solo races, ",checks," garage checks, ",failures," failures")
	quit(1 if failures>0 else 0)
