extends Node3D
## Shared track furniture. Every split camera sees its own uncollected rings.
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Quality = preload("res://core/quality.gd")
const LeafLevels = preload("res://world/leaf_levels.gd")
const Profile = preload("res://core/profile.gd")
const PAD = preload("res://world/pad.gdshader")
var traffic := preload("res://world/traffic.gd").new()
var shortcuts := preload("res://world/shortcuts.gd").new()
var panel_finish := ShaderMaterial.new()
var pulse := ShaderMaterial.new()
var pointer := QuadMesh.new()
var beacons: Array[MeshInstance3D] = []
var clock := 0.
var course: Course
var rings: Array[MeshInstance3D] = []
var locations := PackedVector2Array()
var branches := PackedByteArray()
const CATCH_HEIGHT := 1.44
const AIR_REACH := Vector3(2.1,3.21,2.13)
var shared_air: Array[PackedInt32Array] = []
var pads: Array[MeshInstance3D] = []
var all_layers := 0
var gold := ShaderMaterial.new()
var banked := ShaderMaterial.new()
var flares: Array[MeshInstance3D] = []
var ages := PackedFloat32Array()
var observers: Array[Driver] = []
var overhead := PackedByteArray()
var secured := PackedByteArray()
var near_planes := PackedVector4Array([Vector4.ZERO,Vector4.ZERO,Vector4.ZERO,Vector4.ZERO])


func item(mesh: Mesh, frame: Transform3D, limit: float) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.transform = frame
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Quality.visibility(obj,limit,maxf(14.,.24*limit))
	add_child(obj)
	return obj


func ring_lod(around: int,across: int) -> PackedInt32Array:
	var indices := PackedInt32Array()
	for i in range(0,48,around):
		for j in range(0,14,across):
			var a := i*15+j
			var b := a+15*around
			indices.append_array(PackedInt32Array([b,a+across,a,b,b+across,a+across]))
	return indices


func ring_mesh(torus: TorusMesh,material: Material) -> ArrayMesh:
	# The close silhouette is identical to the original high-detail torus.
	# Pick the index buffer per eye, using the errors projected in pixels.
	var mesh := ArrayMesh.new()
	var levels := {.031:ring_lod(2,1),.072:ring_lod(3,2),.189:ring_lod(4,2)}
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,torus.get_mesh_arrays(),[],levels)
	mesh.surface_set_material(0,material)
	return mesh


func build(path: Course, humans: int) -> void:
	course = path
	course.start_switches(Profile.mode in [Profile.TRIAL,Profile.MULTI_TRIAL,Profile.SCHOOL],humans if Profile.mode==Profile.MULTI_TRIAL else 0)
	add_child(shortcuts)
	shortcuts.build(course)
	add_child(traffic)
	if Profile.mode!=Profile.MULTI_TRIAL: traffic.build(course)
	all_layers = ((1<<humans)-1)<<1
	var torus := TorusMesh.new()
	torus.inner_radius = .79
	torus.outer_radius = 1.035
	torus.rings = 48
	torus.ring_segments = 14
	gold.shader = preload("res://world/token.gdshader")
	banked.shader = gold.shader
	banked.set_shader_parameter("banked",true)
	var distance := Quality.ring_distance(Profile.settings.quality)
	gold.set_shader_parameter("sight",distance)
	banked.set_shader_parameter("sight",distance)
	var yellow := ring_mesh(torus,gold)
	var silver := ring_mesh(torus,banked)
	var earned := Profile.collected(course.track_id)
	if Profile.is_local() or Profile.mode in [Profile.SCHOOL,Profile.TRIAL]: earned.fill(0)
	secured = PackedByteArray(earned)
	for i in humans:
		var burst := QuadMesh.new()
		burst.size = Vector2(6.7,6.7)
		var shine := ShaderMaterial.new()
		shine.shader = preload("res://world/catch.gdshader")
		shine.render_priority = 3
		burst.material = shine
		var flare := item(burst,Transform3D.IDENTITY,60.)
		flare.visible = false
		flare.layers = 2<<i
		flares.append(flare)
		ages.append(1.)
		overhead.append(0)
		observers.append(null)
	shared_air.resize(course.roads.size())
	for pickup in course.rings:
		var r := course.roads[int(pickup.z)]
		locations.append(Vector2(pickup.x,pickup.y))
		branches.append(r.id)
		var frame := r.sample(r.local_m(pickup.x),pickup.y).translated_local(Vector3(0,CATCH_HEIGHT,0))
		# Short and long arcs share the same first metres of flight. Only
		# consider siblings at that ramp. Nearby unrelated bridges, tunnels
		# and the far side of the loop never share a pickup by proximity.
		if r.height!=0.:
			for id in course.roads[r.entries[0]].exits:
				if course.roads[id].height!=0.:
					shared_air[id].append(rings.size())
		var ring := item(silver if earned[rings.size()] else yellow,frame.rotated_local(Vector3.RIGHT,PI/2),distance)
		ring.layers = all_layers
		ring.extra_cull_margin = 1.1
		rings.append(ring)
	panel_finish.shader = PAD
	pulse.shader = preload("res://world/beacon.gdshader")
	pointer.size = Vector2(5.05,6.35)
	pointer.material = pulse
	for pad in course.pads:
		var r := course.roads[int(pad.z)]
		build_pad(r,r.local_m(pad.x),pad.y)


func clear_camera(cameras: Array,active := true,opening: Camera3D=null) -> void:
	# Several views may be following one driver, with different camera
	# modes. Preserve every pickup for the other players as we pass it.
	var lenses:=Projection.ZERO
	for i in cameras.size():
		var camera: Camera3D = cameras[i]
		if active: lenses[i]=LeafLevels.lens(camera)
		var eye := camera.global_position
		near_planes[i] = Vector4(eye.x,eye.y,eye.z,cameras[i].car_depth)
	gold.set_shader_parameter("eyes",near_planes)
	banked.set_shader_parameter("eyes",near_planes)
	var eyes := Projection(near_planes[0],near_planes[1],near_planes[2],near_planes[3])
	RenderingServer.global_shader_parameter_set(&"chase_eyes",eyes if active else Projection.ZERO)
	if opening: lenses[0]=LeafLevels.lens(opening)
	RenderingServer.global_shader_parameter_set(&"foliage_lenses",lenses)


func advance(dt: float,time := 0.) -> void:
	shortcuts.advance(dt,time)
	if traffic.course: traffic.advance(dt)
	clock += dt
	panel_finish.set_shader_parameter("time",clock)
	pulse.set_shader_parameter("time",clock)
	gold.set_shader_parameter("time",clock)
	banked.set_shader_parameter("time",clock)
	for i in flares.size():
		if ages[i]>=1.: continue
		ages[i] += dt/(.132 if overhead[i] else .19)
		var burst := flares[i]
		burst.visible = ages[i]<1.
		if not burst.visible: continue
		var face := burst.mesh.surface_get_material(0) as ShaderMaterial
		face.set_shader_parameter("t",ages[i])
		var frame := observers[i].pose()
		if overhead[i]:
			# Brief spark above the hood. A full-size hoop could mask the
			# nose and be mistaken for the much larger stunt shockwave.
			var light := frame.translated_local(Vector3(0.,2.34,lerpf(-.62,.39,ages[i])))
			burst.transform = light.scaled_local(Vector3.ONE*.481)
		else:
			burst.transform = frame.translated_local(Vector3(0.,1.06,lerpf(-1.36,2.4,ages[i])))


func build_pad(road: Course.Road,s: float,x: float) -> void:
	# Several rows and columns let the boost strip follow even a vertical wall.
	var geom := SurfaceTool.new()
	geom.begin(Mesh.PRIMITIVE_TRIANGLES)
	geom.set_material(panel_finish)
	var origin := road.sample(s,x).origin
	for i in 13:
		var t := i/6.-1.
		for j in 9:
			var u := j/4.-1.
			var m := road.sample(s+t*5.25,x+u*3.03)
			geom.set_normal(m.basis.y)
			geom.set_uv(Vector2(u,t))
			geom.add_vertex(m.origin-origin+m.basis.y*.109)
			if not i or not j: continue
			var a := i*9+j
			for v in [a-10,a-1,a-9,a-9,a-1,a]: geom.add_index(v)
	# Cull and fade both parts as one sign, from the strip's world centre.
	# Offset the chevrons in their vertex shader to keep identical origins.
	var sight := Quality.object_range(Profile.settings.quality,285.)
	var tile := item(geom.commit(),Transform3D(Basis.IDENTITY,origin),sight)
	var arrow := item(pointer,road.sample(s,x),sight)
	var volume := AABB(Vector3(-8.2,-8.2,-8.2),Vector3.ONE*16.4)
	tile.custom_aabb=volume
	arrow.custom_aabb=volume
	pads.append(tile)
	beacons.append(arrow)


func collect(driver: Driver, before: float) -> void:
	if traffic.course: traffic.contact(driver)
	var launch := driver.jump.low.id if driver.jump.active else driver.road_id
	if driver.flight>=0. and not shared_air[launch].is_empty():
		# Use actual separation in the flight frame. Tilted nose plus the
		# ring radius gives more reach vertically than across the lane. Roll
		# and flip inputs cannot take away a ring the trajectory would touch.
		var center := driver.pose().translated_local(Vector3.UP*CATCH_HEIGHT)
		for i in shared_air[launch]:
			if driver.collected[i]: continue
			var offset := center.basis.transposed()*(rings[i].position-center.origin)
			if (offset/AIR_REACH).length_squared()<=1.: take(driver,i)
	var progress := fposmod(driver.distance,course.length_m)
	var start := locations.bsearch(Vector2(progress-3.5,-INF))
	for i in range(start,locations.size()):
		var ring := locations[i]
		if ring.x>progress+1.6: break
		if driver.collected[i] or (driver.road_id!=branches[i] and not (driver.previous_road==branches[i] and progress-ring.x<2.1)): continue
		if absf(ring.y-driver.lane)>2.1: continue
		# Progress can overlap another arc or the road beneath the car.
		# Air pickups were resolved above, entirely in three dimensions.
		if course.roads[branches[i]].height:
			if driver.flight>=0.: continue
			var from_air := driver.pose().translated_local(Vector3.UP*CATCH_HEIGHT)
			if ((from_air.affine_inverse()*rings[i].position)/AIR_REACH).length_squared()>1.: continue
		elif driver.flight>=0.:
			var deck := driver.pose().affine_inverse()*rings[i].position
			if absf(deck.y-CATCH_HEIGHT)>1.12 or absf(deck.z)>2.36 or absf(deck.x)>2.1: continue
		if before>=0 and ring.x+2.3<fposmod(before,course.length_m) and progress>=fposmod(before,course.length_m): continue
		take(driver,i)
	var road := course.roads[driver.road_id]
	if road.shared_rings.is_empty() or driver.flight>=0.: return
	var s := road.local_m(progress)
	if s>maxf(road.common.x,road.common.y): return
	for ref in road.shared_rings:
		if absf(ref.x-s)>3.4 or absf(ref.y-driver.lane)>2.35: continue
		var i := int(ref.z)
		if driver.collected[i] or not road.open_to(course.roads[branches[i]],s,driver.race_time): continue
		# Horizontal reach is the same as on the owning lane. Use the
		# actual height as well to reject a diverging ramp or bridge.
		var local := road.sample(s,driver.lane).inverse()*rings[i].position
		if absf(local.x)>2.1 or absf(local.y-CATCH_HEIGHT)>.54: continue
		if local.z>=-1.6 and local.z<=2.3: take(driver,i)


func take(driver: Driver,i: int) -> void:
	driver.collect(i)
	if not driver.human: return
	rings[i].layers &= ~(2<<driver.slot)
	rings[i].visible = rings[i].layers!=0
	if driver.slot>=flares.size(): return
	var face := flares[driver.slot].mesh.surface_get_material(0) as ShaderMaterial
	face.set_shader_parameter("banked",secured[i]!=0)
	ages[driver.slot] = 0.
	overhead[driver.slot] = int(driver.flight>=0.)
	face.set_shader_parameter("flight",overhead[driver.slot]!=0)
	observers[driver.slot] = driver
