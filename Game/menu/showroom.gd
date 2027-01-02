extends Node3D
const Vehicle = preload("res://race/vehicle.gd")
const Quality = preload("res://core/quality.gd")
const Profile = preload("res://core/profile.gd")
# The benchmark skips the garage and disposes it before it enters the tree.
@onready var camera := Camera3D.new()
@onready var turntable := Node3D.new()
var selected := -1
var current: Vehicle
var locked := false
var silver := ShaderMaterial.new()
var rigs := {}
var time := 0.0
var drag := false
var direction := 0.0
var hold := 0.0
var orient_time := 0.
var orient_from := 0.
var orient_to := 0.
var manual_view := false
var preview_mode := false
var focus_zoom := 1.0
var initial_model := -1
var environment := Environment.new()


func _ready() -> void:
	silver.shader = preload("res://menu/locked.gdshader")
	var sky := Sky.new()
	var studio := ShaderMaterial.new()
	studio.shader = preload("res://menu/studio.gdshader")
	sky.sky_material = studio
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("c2dffe")
	environment.ambient_light_energy = .295
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = .773
	environment.glow_intensity = .11
	environment.glow_hdr_threshold = 2.15
	environment.fog_enabled = true
	environment.fog_density = .006
	environment.fog_light_color = Color("143056")
	environment.fog_sky_affect = .0
	environment.ssao_radius = .79
	environment.ssao_intensity = 2.71
	environment.ssao_detail = .76
	environment.ssao_light_affect = .78
	quality()
	add_child(camera)
	camera.current = true
	camera.environment = environment
	camera.position = Vector3(0,2.1,7.0)
	camera.look_at(Vector3(0,.69,0))
	camera.fov = 39.
	add_child(turntable)
	turntable.rotation.y = 2.25
	var top := CylinderMesh.new()
	top.height = .19
	top.top_radius = 3.125
	top.bottom_radius = 3.195
	top.radial_segments = 160
	var surf := ShaderMaterial.new()
	surf.shader = preload("res://menu/platform.gdshader")
	surf.set_shader_parameter("fields",preload("res://assets/data/fields.png"))
	top.material = surf
	mesh(top,Vector3(0,-.099,0))
	var base := CylinderMesh.new()
	base.height = .28
	base.top_radius = 3.125
	base.bottom_radius = 3.38
	base.radial_segments = 160
	base.material = paint(Color("101d2e"),.6,0)
	mesh(base,Vector3(0,-.331,0))
	for r in [3.052,3.184,3.307]:
		var hoop := TorusMesh.new()
		hoop.rings = 196
		hoop.ring_segments = 8
		hoop.inner_radius = r-.012
		hoop.outer_radius = r+.012
		hoop.material = paint(Color("4acbff") if r<3.2 else Color("1e74ae"),.35,2.7 if r<3.28 else .81)
		mesh(hoop,Vector3(0,.001 if r<3.1 else (-.176 if r<3.2 else (-.394 if r<4 else -.458)),0))
	var ground := PlaneMesh.new()
	ground.size = Vector2(24,24)
	var skirt := ShaderMaterial.new()
	skirt.shader = preload("res://menu/floor.gdshader")
	ground.material = skirt
	mesh(ground,Vector3(0,-.478,0))
	for j in 3:
		var light := DirectionalLight3D.new()
		add_child(light)
		light.rotation_degrees = [Vector3(-52,39,0),Vector3(-19,-127,0),Vector3(-38,-51,0)][j]
		light.light_energy = [.98,1.02,.37][j]
		light.light_specular = [.063,.032,.049][j]
		light.light_color = [Color("fff1dc"),Color("82d5ff"),Color("c5dcff")][j]
		light.shadow_enabled = j==0
		light.light_angular_distance = 0.
		light.shadow_blur = 1.77
		light.directional_shadow_max_distance = 15
	for i in 3:
		var light := OmniLight3D.new()
		add_child(light)
		light.position = [Vector3(-3.1,3.9,1.6),Vector3(2.8,1.4,-3.3),Vector3(4.2,3.8,3.2)][i]
		light.light_color = [Color("e7fbff"),Color("44beff"),Color("ffe7ba")][i]
		light.light_energy = [1.85,1.64,.96][i]
		light.light_specular = 0.
		light.light_size = 0.
		light.omni_range = 9.
	show_car(initial_model if initial_model>=0 else Profile.cars[0])


func quality() -> void:
	for vehicle: Vehicle in rigs.values(): vehicle.refresh_preview()
	Quality.apply_surface_quality(get_viewport(),Profile.settings.quality)
	get_viewport().msaa_3d = Quality.antialias(Profile.settings.quality,1)
	environment.ssr_enabled = Quality.screen_reflections(Profile.settings.quality==2)
	environment.ssao_enabled = Quality.enabled("occlusion",Profile.settings.quality>=1)
	environment.glow_enabled = Profile.settings.quality>=1


func paint(color: Color, metal: float, emission: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = .328
	m.emission_enabled = emission>0
	m.emission = color
	m.emission_energy_multiplier = emission
	return m


func mesh(geometry: Mesh, point: Vector3) -> void:
	var obj := MeshInstance3D.new()
	obj.mesh = geometry
	obj.position = point
	add_child(obj)


func show_car(id: int,preview_locked := false) -> void:
	if selected==id and locked==preview_locked: return
	locked = preview_locked
	if current:
		current.hide()
		# Keep geometry cached, release the previous 2K print.
		if current.design_id!=0: current.set_paint(0)
	manual_view = false
	orient_time = 0.
	selected = id
	if not rigs.has(id):
		var vehicle := Vehicle.new()
		turntable.add_child(vehicle)
		vehicle.build(id)
		rigs[id] = vehicle
	current = rigs[id]
	if DisplayServer.get_name()!="headless" and locked!=current.has_meta("silver"):
		for part: MeshInstance3D in current.body.find_children("*","MeshInstance3D",true,false):
			part.material_overlay = silver if locked else null
		if locked: current.set_meta("silver",true)
		else: current.remove_meta("silver")
	current.show()
	frame_turntable(get_viewport().get_visible_rect().size.aspect())
	turntable.rotation.y = 2.25
	hold = 1.6


# On a fresh selection present the side that actually changed. A player
# rotating the model can keep their angle for A/B comparisons on this car.
func preview_design(slot:int) -> void:
	var was_modified:=Profile.Designs.modified(current.design_id)
	current.set_paint(slot)
	if manual_view or drag or absf(direction)>.12:return
	if not was_modified and not Profile.Designs.modified(slot):return
	orient_from=turntable.rotation.y
	orient_to=Profile.Designs.view_angle(selected,slot)
	orient_time=.54
	hold=3.


func _process(dt: float) -> void:
	if not visible: return
	time += dt
	hold -= dt
	if absf(direction)>.12 or drag:
		manual_view=true
		orient_time=0.
	if absf(direction)>.12:
		hold = 1.15
		turntable.rotation.y += direction*dt*2.5
	elif orient_time>0.:
		orient_time=maxf(0.,orient_time-dt)
		turntable.rotation.y=lerp_angle(orient_from,orient_to,smoothstep(0.,.54,.54-orient_time))
	elif not drag and hold<0:
		turntable.rotation.y += dt*(.28 if preview_mode else .13)
	frame_turntable(get_viewport().get_visible_rect().size.aspect(),dt)


# One envelope per car, including its longest wing, tallest light bar and
# full 360-degree sweep. The in-race camera remains independent.
func frame_turntable(aspect:float,dt:float=0.) -> void:
	if selected<0 or aspect<=0.:return
	var frame:Vector3=Profile.Designs.Hardware.FRAMES[selected]
	camera.position=Vector3.UP*frame.y+camera.basis.z*frame.x
	var zoom:=rad_to_deg(2.*atan(tan(deg_to_rad(43.5*.5))*maxf(1.,16./(9.*aspect))))
	var smoothing:=1.-exp(-8.*dt) if dt>0. else 1.
	camera.fov=lerpf(camera.fov,zoom/focus_zoom,smoothing)
	camera.h_offset=-frame.z*maxf(1.,aspect/1.82)/focus_zoom
