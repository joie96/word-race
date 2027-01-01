extends MultiMeshInstance3D
## A deterministic weather volume shared spatially, faded per split camera.
const Quality = preload("res://core/quality.gd")
const Library = preload("res://world/surface_library.gd")
const CLIMATE := [4,0,0,0,0,5,5,3,4,1,2,4,3,1,5]
const DENSITY := [145,0,0,0,0,490,660,1440,820,1840,164,850,1640,2180,770]
var viewer: Camera3D
var mat := ShaderMaterial.new()
var roofs := PackedVector3Array()
var sea : float
var marine := false
var intensity := 0.
var total := 0.
var local:=false
var target:=1.
var layer:=0
var local_kind:=""


func build(camera: Camera3D,sector: int,water: float,shelter: PackedVector3Array,budget: float,quality: int,regional:=false) -> void:
	viewer = camera
	roofs = shelter
	sea = water
	marine = CLIMATE[sector]==3
	layers = camera.cull_mask & 30
	local=regional
	if local:target=0.
	var count := int((2210 if local else DENSITY[sector])*budget)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	var card := QuadMesh.new()
	if not local and CLIMATE[sector]==5:
		card.subdivide_width=1
		card.subdivide_depth=2
	batch.mesh = card
	batch.instance_count = count
	var instances := PackedFloat32Array()
	instances.resize(count*12)
	for i in count:
		instances[i*12] = 1.
		instances[i*12+5] = 1.
		instances[i*12+10] = 1.
	batch.buffer = instances
	multimesh = batch
	custom_aabb = AABB(-Vector3.ONE*55.,Vector3.ONE*110.)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mat.shader = preload("res://world/weather.gdshader")
	layer=6 if local else CLIMATE[sector]
	mat.set_shader_parameter("climate",layer)
	mat.set_shader_parameter("waterline",water)
	if not local and CLIMATE[sector]==5:
		mat.set_shader_parameter("autumn",sector==5)
		mat.set_shader_parameter("fallen",Quality.texture(Library.CROWN,quality))
	material_override = mat
	advance(0.,true)


func local_weather(kind: int,gain: float,district: String) -> void:
	target=gain if kind else 0.
	if not kind or (layer==kind and district==local_kind):return
	layer=kind
	local_kind=district
	mat.set_shader_parameter("climate",kind)
	var pigment:=Color("64dcff")
	match district:
		"night":pigment=Color("f1ff74")
		"shoal":pigment=Color("e9afff")
		"thermal":pigment=Color("ffb569")
		"arc","rift":pigment=Color("bb94ff")
	mat.set_shader_parameter("glints",pigment)


func advance(dt: float,cut := false) -> void:
	if not is_instance_valid(viewer):
		hide()
		return
	total += dt
	global_position = viewer.global_position
	var amount := target*(smoothstep(.19,8.5,sea-global_position.y) if marine else 1.)
	# Covered stretches must not fill with snow, ash or air bubbles.
	if amount>.001:
		for center in roofs:
			var d := center.distance_squared_to(global_position)
			if d<725.: amount = minf(amount,smoothstep(212.,725.,d))
			if amount<=.001: break
	intensity = lerpf(intensity,amount,1. if cut else 1.-exp(-dt*29.))
	visible = intensity>.012
	if visible:
		mat.set_shader_parameter("wind",total)
		mat.set_shader_parameter("strength",intensity)
