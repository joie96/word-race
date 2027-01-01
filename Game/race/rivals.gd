extends RefCounted
## Simultaneous local time trials. Everyone starts at the same line and
## gets the full car in their own camera. A shared mesh below each moving
## part shows the other seats a tinted, non-contact version of that car.
const UI = preload("res://ui/style.gd")
const Driver = preload("res://race/driver.gd")
var materials: Array[ShaderMaterial] = []


func build(cars: Array[Driver]) -> void:
	var all := ((1<<cars.size())-1)<<1
	for d in cars:
		var own := 2<<d.slot
		for child: VisualInstance3D in d.rig.find_children("*","VisualInstance3D",true,false):
			child.layers = (child.layers & ~1) | own
		var film := ShaderMaterial.new()
		film.shader = preload("res://race/rival.gdshader")
		film.set_shader_parameter("tint",UI.PLAYERS[d.slot])
		materials.append(film)
		for part: MeshInstance3D in d.rig.body.find_children("*","MeshInstance3D",true,false):
			# The light uses a separate chassis and wheel set. Cloning those
			# casters would draw an extra translucent body over each rival.
			if not part.mesh or part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
			var copy := MeshInstance3D.new()
			copy.mesh = part.mesh
			copy.layers = all & ~own
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			copy.lod_bias = .67
			copy.material_override = film
			copy.visibility_range_end = 160.
			part.add_child(copy)


func present(cars: Array[Driver],cameras: Array) -> void:
	for d in cars:
		var fade := Vector4.ZERO
		if d.finish<=0. and d.missed_time<=0.:
			for other in cars:
				if other==d: continue
				var offset := d.rig.position-other.rig.position
				var distance := offset.length()
				var ahead := -offset.dot(cameras[other.slot].basis.z)
				# Use the actual view axis so the rear view sees rivals behind us.
				var in_view := smoothstep(-3.,.5,ahead)
				# Disappear while passing through the local body, before obstructing
				# a chase camera, and gradually at the far range.
				fade[other.slot] = in_view*smoothstep(4.,10.,distance)*(1.-smoothstep(102.,149.,distance))
		materials[d.slot].set_shader_parameter("opacity",fade)
