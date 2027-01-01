extends MeshInstance3D
## Exhaust and rubber traces from the actual sockets and rolling contacts.
## Store samples in world space so the wake stays behind in a banked turn.
const PERIOD := 1./60.
const LIFE := 1.21
var strip := ImmediateMesh.new()
var paint := ShaderMaterial.new()
var clock := 0.
var previous := 0.
var samples: Array = []
var running := 0
var is_hot := false
var tyre := Vector3(.9,.047,1.44)
var half_tread := .146
var nozzle := Vector3(.61,.46,2.38)
var run := 0.


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = strip
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paint.shader = preload("res://race/scrub.gdshader")
	paint.set_shader_parameter("fields",preload("res://assets/data/fields.png"))
	paint.render_priority = 3
	material_override = paint


func advance(dt: float, frame: Transform3D, scrub: float, boost: bool, airborne: bool) -> void:
	clock += dt
	if clock-previous<PERIOD-.0001: return
	previous = clock
	var mode := 2 if boost and not airborne else (1 if scrub>.12 and not airborne else 0)
	if mode==0 and samples.is_empty(): return
	while not samples.is_empty() and clock-samples[0][0]>(.23 if is_hot else LIFE):
		samples.pop_front()
	if mode>0:
		if mode!=running:
			samples.clear()
			is_hot = mode==2
			paint.set_shader_parameter("hot",is_hot)
		if not samples.is_empty():
			var step := frame.origin.distance_to(samples[-1][1].origin)
			if step>4.5: samples.clear()
			run += step
		else:
			run = 0.
		samples.append([clock,frame,scrub,run])
	running = mode
	strip.clear_surfaces()
	if samples.size()<2: return
	for s in [-1,1]:
		strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for point in samples:
			var p: Transform3D = point[1]
			var fade := clampf(1.-(clock-point[0])/(.23 if is_hot else LIFE),0.,1.)
			var color := Color(.044,.586,1.,fade*fade*.76) if is_hot else Color(.01,.02,.03,fade*point[2]*.59)
			var width := .024+.105*fade if is_hot else half_tread
			var foot := nozzle if is_hot else tyre
			foot.x *= s
			for k in [-1,1]:
				strip.surface_set_color(color)
				strip.surface_set_uv(Vector2(.5+k*.5,point[3]))
				strip.surface_add_vertex(p*(foot+Vector3.RIGHT*k*width))
		strip.surface_end()
