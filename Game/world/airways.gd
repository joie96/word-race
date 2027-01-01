extends RefCounted
## Passenger traffic is part of the shared world, never camera-relative.
## All the craft on an ellipse travel in the same direction. Art/Tour/
## sky_lanes.py checks the swept hull against the other lanes, road and city.
const Plan = preload("res://world/flight_plan.gd")
const Quality = preload("res://core/quality.gd")
const FLYERS := ["YellowCab","WindFerry","SkySurvey","FireKite"]


class Flight extends MultiMeshInstance3D:
	var centre: Vector3
	var longitudinal: Vector3
	var lateral: Vector3
	var climb: float
	var frequency: float
	var phase: float
	var sizes: PackedFloat32Array
	var lean: float
	var source: String
	var design: String

	func frame(t: float, index: int) -> Transform3D:
		var theta := frequency*t+phase+TAU*index/sizes.size()
		var x := cos(theta)
		var z := sin(theta)
		var rise := 2.*theta+.45
		var radial := longitudinal*x+lateral*z
		var position_on_lane := centre+radial+Vector3.UP*(climb*sin(rise))
		# The white headlamps on these three models are on local +Z.
		var tangent := (-longitudinal*z+lateral*x+Vector3.UP*(2.*climb*cos(rise)))*signf(frequency)
		var nose := tangent.normalized()
		var right := Vector3.UP.cross(nose).normalized()
		var upright := nose.cross(right)
		# The bank is greatest at the tighter ends of the oval.
		var roll := lean*signf(frequency)*(.52+.48*x*x)
		var frame_axes := Basis(right*cos(roll)+upright*sin(roll),upright*cos(roll)-right*sin(roll),nose)
		return Transform3D(frame_axes.scaled(Vector3.ONE*sizes[index]),position_on_lane)

	func move_to_time(seconds: float) -> void:
		for i in sizes.size():
			multimesh.set_instance_transform(i,frame(seconds,i))


static func build(world: Node3D, key: String, meshes: Dictionary) -> void:
	var coats := {}
	for spec: Array in Plan.HUBS[key]:
		var f := Flight.new()
		f.design=spec[0]
		f.centre=Vector3(spec[1],spec[2],spec[3])
		var direction: float=spec[4]
		f.longitudinal=Vector3(cos(direction),0.,sin(direction))*spec[5]
		f.lateral=Vector3(-sin(direction),0.,cos(direction))*spec[6]
		f.climb=spec[7]
		f.frequency=spec[8]
		f.phase=spec[9]
		f.sizes=PackedFloat32Array(spec[10])
		f.source=spec[12]
		f.lean=.073 if f.design=="WindFerry" else (.35 if f.design=="FireKite" else .195)
		f.name="Airway"+str(world.flights.size())
		f.multimesh=MultiMesh.new()
		f.multimesh.transform_format=MultiMesh.TRANSFORM_3D
		f.multimesh.mesh=meshes[f.design]
		f.multimesh.instance_count=f.sizes.size()
		f.move_to_time(world.clock)
		if not coats.has(f.source):
			var coat:=ShaderMaterial.new()
			coat.shader=preload("res://world/detail.gdshader")
			coat.set_shader_parameter("motion",13)
			coat.set_shader_parameter("sector",world.course.id)
			coat.set_shader_parameter("wear",world.WEAR)
			coat.set_shader_parameter("fields",world.FIELDS)
			coat.set_shader_parameter("enamel",Color(spec[11]))
			world.surfaces.architecture(coat,world.course.id,0)
			world.shader_list.append(coat)
			coats[f.source]=coat
		f.material_override=coats[f.source]
		f.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shape:=f.multimesh.mesh.get_aabb()
		var extent:=0.
		for size in f.sizes: extent=maxf(extent,(shape.get_center().abs()+shape.size*.5).length()*size)
		var box:=f.longitudinal.abs()+f.lateral.abs()+Vector3.UP*f.climb+Vector3.ONE*extent
		f.custom_aabb=AABB(f.centre-box,2.*box)
		f.multimesh.custom_aabb=f.custom_aabb
		f.lod_bias=[.86,1.,1.21][world.far_detail]
		var reach:=Quality.landscape_range(world.quality,1160.,true)
		Quality.visibility(f,reach,reach*.25)
		world.add_child(f)
		world.flights.append(f)
