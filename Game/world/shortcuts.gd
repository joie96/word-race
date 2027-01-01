extends Node3D
## Shared race state lives on the course. These meshes only visualise it.
const Quality = preload("res://core/quality.gd")
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const FLAME = preload("res://world/fire.gdshader")
const FIELD = preload("res://world/forcefield.gdshader")
var wheels: Array[Node3D] = []
var views := 1
var locks: Array[Course.Relay] = []
var fields := PackedInt32Array()
var plates: Array[MeshInstance3D] = []
var heat: Array[MeshInstance3D] = []
var course: Course
var rubber: ArrayMesh
var tick := 0.


func paint(color: Color, metal: float, gloss: float, energy := 0.) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.metallic = metal
	finish.roughness = gloss
	if energy>0.:
		finish.emission_enabled = true
		finish.emission = color
		finish.emission_energy_multiplier = energy
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	return finish


func lathe(profile: Array,mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	for i in 57:
		var az := TAU*i/56.
		var dir := Vector3(cos(az),sin(az),0.)
		var n := profile.size()
		for j in n:
			var p: Vector2 = profile[j]
			var slope: Vector2 = profile[mini(j+1,n-1)]-profile[maxi(0,j-1)]
			st.set_normal((dir*slope.y-Vector3.BACK*slope.x).normalized())
			st.add_vertex(dir*p.x+Vector3.BACK*p.y)
			if not i or not j: continue
			var k := i*n+j
			for r in [k-n-1,k-1,k,k,k-n,k-n-1]: st.add_index(r)
	st.commit(rubber)


func make_wheel() -> void:
	rubber = ArrayMesh.new()
	var black := paint(Color("201e2a"),.04,.47,.3)
	var red := paint(Color("ff3b0f"),.28,.21,1.93)
	var chrome := paint(Color("fff3d4"),.87,.19,.32)
	var amber := paint(Color("ffb01c"),.41,.2,1.42)
	lathe([Vector2(.01,-.25),Vector2(1.43,-.25),Vector2(1.58,-.16),
		Vector2(1.63,-.05),Vector2(1.63,.24),Vector2(1.56,.36),Vector2(1.41,.43),
		Vector2(1.13,.45),Vector2(1.06,.39),Vector2(1.,.28),Vector2(.01,.27)],black)
	lathe([Vector2(1.48,.407),Vector2(1.44,.45),Vector2(1.385,.455)],red)
	lathe([Vector2(1.135,.44),Vector2(1.12,.47),Vector2(.98,.47),Vector2(.93,.31)],chrome)
	lathe([Vector2(.47,.35),Vector2(.4,.51),Vector2(.23,.59),Vector2(.01,.59)],chrome)
	lathe([Vector2(.99,.33),Vector2(.89,.34),Vector2(.85,.34)],amber)
	lathe([Vector2(.26,.59),Vector2(.18,.61),Vector2(.005,.61)],amber)
	var face := SurfaceTool.new()
	face.begin(Mesh.PRIMITIVE_TRIANGLES)
	face.set_material(amber)
	for j in 5:
		var spin := Basis(Vector3.BACK,TAU*j/5.)
		var p := [Vector3(.34,-.13,.44),Vector3(.37,.13,.44),Vector3(.8,.21,.49),
			Vector3(1.,.42,.46),Vector3(1.04,-.23,.46),Vector3(.64,.02,.56)]
		for a in 5:
			for m in [a,(a+1)%5,5]: face.add_vertex(spin*p[m])
	face.generate_normals()
	face.commit(rubber)


func shape(parent: Node3D,mesh: Mesh,frame: Transform3D,limit := 307.) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.transform = frame
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var reach := Quality.object_range(Profile.settings.quality,limit)
	Quality.visibility(part,reach,reach*.24)
	parent.add_child(part)
	return part


func build(c: Course) -> void:
	course = c
	if course.switches.is_empty(): return
	make_wheel()
	views = maxi(1,course.switches[0].collected_at.size())
	for relay in course.switches:
		for i in views:
			var root := Node3D.new()
			var src := course.roads[relay.origin]
			add_child(root)
			var frame := src.sample(relay.station,relay.lane)
			if src.height:
				var dir := src.frames[-1].origin-src.frames[0].origin
				frame.basis = Basis.looking_at(dir.normalized())
			root.transform = frame.translated_local(Vector3(0.,relay.height(),0.))
			wheels.append(root)
			shape(root,rubber,Transform3D.IDENTITY)
			var fire := ShaderMaterial.new()
			fire.shader = FLAME
			fire.render_priority = 2
			fire.set_shader_parameter("charge",1.)
			fire.set_shader_parameter("burst",1.)
			var plume := QuadMesh.new()
			plume.size = Vector2(6.96,7.86)
			plume.material = fire
			shape(root,plume,Transform3D(Basis.IDENTITY, Vector3(0.,.94,-.32)))
			if views>1:
				for part: MeshInstance3D in root.get_children(): part.layers = 2<<i
		if not relay.free:
			for id in relay.targets:
				var road := course.field_road(course.roads[id])
				if not fields.has(road.id): build_field(relay,road)


# A strip follows the deck across a curved wall, apron or ramp, instead
# of approximating the entire cross-section with one flat billboard.
class Strip:
	var points := PackedVector3Array()
	var coords := PackedVector2Array()
	var faces := PackedInt32Array()

	func row(base: Vector3,top: Vector3,u: float,connect: bool) -> void:
		var j := points.size()
		points.append(base)
		points.append(top)
		coords.append(Vector2(u,1.))
		coords.append(Vector2(u,0.))
		if connect:
			faces.append_array(PackedInt32Array([j-2,j-1,j,j,j-1,j+1]))

	func finish(material: Material) -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_TEX_UV] = coords
		arrays[Mesh.ARRAY_INDEX] = faces
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(0,material)
		return mesh


func build_field(relay: Course.Relay, road: Course.Road) -> void:
	var s := course.field_station(road) if road.wall else road.field_m
	var panel := Strip.new()
	var floor_light := Strip.new()
	var frame := Transform3D(Basis.IDENTITY,road.sample(s).origin)
	var repeats := 1
	if road.wall:
		# The blocking edge follows the foot of the bank. Fold the front
		# out over the closed shoulder, leaving every free lane clear.
		var nose := -1
		for i in road.count:
			var at := road.length*i/(road.count-1)
			var pos := road.sample(at,road.wall*road.wall_foot(at))
			var p := pos.origin-frame.origin
			var h := smoothstep(.0,.13,absf(road.lift(at)))
			if nose<0 and h>=.999: nose = i
			panel.row(p-pos.basis.y*.085,p+pos.basis.y*road.wall_gate_height(at),2.+at/3.,i>0)
			var a := p+pos.basis.y*.066
			floor_light.row(a-pos.basis.x*road.wall*1.13*h,a+pos.basis.x*road.wall*1.13*h,2.+at/3.,i>0)
		if nose>=0:
			var at := road.length*nose/(road.count-1)
			var foot := road.wall_foot(at)
			var pose := road.sample(at,road.wall*foot)
			var span := minf(4.65,road.wall_top(at)-foot)
			for i in 9:
				var u := i/8.
				var p := road.sample(at,road.wall*(foot+span*u)).origin-frame.origin
				var crown := pose.origin-frame.origin+pose.basis.x*road.wall*span*u
				panel.row(p-pose.basis.y*.085,crown+pose.basis.y*road.wall_gate_height(at),u,i>0)
	else:
		var left := -road.side_width(s,-1.)-.10
		var right := road.side_width(s,1.)+.10
		var width := right-left
		var n := maxi(10,ceili(width/.62))
		repeats = maxi(1,roundi(width/4.2))
		for i in n+1:
			var u := float(i)/n
			var pos := road.sample(s,lerpf(left,right,u))
			var p := pos.origin-frame.origin
			panel.row(p-pos.basis.y*.14,p+pos.basis.y*Course.SHIELD_HEIGHT,u,i>0)
			var a := p+pos.basis.y*.091
			floor_light.row(a-pos.basis.z*.98,a+pos.basis.z*1.52,u,i>0)
	var mat := ShaderMaterial.new()
	mat.shader = FIELD
	# Draw the curtain after translucent ramp panels. Mesh-centre
	# sorting alone can put a steep glass ramp in front of the gate.
	mat.render_priority = 1
	mat.set_shader_parameter("count",float(repeats))
	var sheen := mat.duplicate() as ShaderMaterial
	sheen.set_shader_parameter("floor_glow",true)
	locks.append(relay)
	fields.append(road.id)
	plates.append(shape(self,panel.finish(mat),frame,352.))
	heat.append(shape(self,floor_light.finish(sheen),frame,167.))


func advance(dt: float,time: float) -> void:
	tick += dt
	for i in wheels.size():
		var wheel := wheels[i]
		var relay := course.switches[i/views]
		var seat := i%views
		var released := relay.released if relay.collected_at.is_empty() else relay.collected_at[seat]
		var burst := clampf((time-released)*4.,0.,1.)
		wheel.visible = relay.available(time,seat) or burst<1.
		if not wheel.visible: continue
		var disc := wheel.get_child(0) as MeshInstance3D
		var plume := wheel.get_child(1) as MeshInstance3D
		disc.rotation.z = tick*2.7+i/views
		disc.position.y = .12*sin(tick*3.2+i/views)
		disc.visible = burst>=1.
		var fire := plume.mesh.surface_get_material(0) as ShaderMaterial
		fire.set_shader_parameter("age",tick+i/views)
		fire.set_shader_parameter("burst",burst)
		fire.set_shader_parameter("charge",1. if burst>=1. else 1.-burst)
	# Both meshes share the exact collision state, including the last
	# instant of an unlock and any extension for cars still on the wall.
	for i in plates.size():
		var blocked := locks[i].closed(time)
		plates[i].visible = blocked
		heat[i].visible = blocked
		if blocked:
			var material := plates[i].mesh.surface_get_material(0) as ShaderMaterial
			material.set_shader_parameter("age",tick)
