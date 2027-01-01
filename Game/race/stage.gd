extends Node3D
## Direct light, atmospheric scattering, material response and view-dependent
## rendering budget are configured once per race, shared by every viewport.
const Quality = preload("res://core/quality.gd")
const Course = preload("res://race/course.gd")
const Vehicle = preload("res://race/vehicle.gd")
const RoadMesh = preload("res://world/road_mesh.gd")
const Weather = preload("res://world/weather.gd")
const Landscape = preload("res://world/landscape.gd")
const FIELDS = preload("res://assets/data/fields.png")
const HORIZON = preload("res://race/horizon.gdshader")
# Zenith, horizon, solar colour, bounced light, fog, density, sun, exposure, cloud cover
const SKY := [
	["141637","db6486","ffae85","9cade5","382d50",.00192,1.31,.79,.46],
	["1a5d94","acd5f3","ffe6c3","bdd6ff","7093ad",.00132,1.62,.65,.46],
	["111435","7d76cf","ffddba","92afff","212959",.00081,1.67,.96,.5],
	["18588e","98d4e5","ffdb99","acd9f3","6ba2b2",.00182,1.86,.68,.54],
	["180e3f","8e72cd","dfd8ff","b2a2ff","30245a",.00083,1.48,.93,.64],
	["1f4293","c6e4ff","fff0d6","bbcfff","758bad",.00303,1.86,.72,.44],
	["344e84","ffdba7","ffd097","a2b7d5","87705e",.00218,1.79,.786,.447],
	["020b23","2b7cba","80c9f8","9cccf3","173657",.0041,1.44,.89,.42],
	["117de2","60e6f4","ffedc4","b6c8fe","daab81",.00163,2.21,.67,.55],
	["184398","c6d3f0","ffead8","acc7ef","778fc7",.00194,1.58,.65,.39],
	["447692","dbe4e6","fff6d8","bcd1ec","8aa2ad",.00274,1.87,.726,.368],
	["1d4dbf","73d2fe","ffdfab","abbbf7","c48968",.00187,2.23,.694,.47],
	["011d33","49cab3","9ff4f0","a5dee6","165052",.00391,1.47,.84,.54],
	["214586","ffb696","ffdfcc","93b5f6","687fb6",.00214,1.74,.81,.56],
	["245ca5","bdd7ef","ffeaaf","93bad2","506f6a",.00251,2.09,.685,.465]]
# Natural daylight has a much brighter sky than the road. Keep highlights
# on roofs without flooding the whole picture with the horizon colour.
const SKY_GAIN := [.68,.60,.82,.53,.73,.60,.60,.75,.70,.61,.589,.52,.67,.67,.66]
const AMBIENT := [.49,.40,.58,.42,.56,.42,.48,.45,.39,.45,.421,.49,.46,.53,.42]
const SUN := [Vector3(-1.,.112,-.124),Vector3(-.59,.74,-.36),Vector3(.7,.62,.42),
	Vector3(.13,.5,.75),Vector3(.66,.758,-.397),Vector3(.76,.67,.26),Vector3(.88,.4,.6),
	Vector3(-.23,.82,.16),Vector3(.72,.74,.58),Vector3(-.6,.59,-.76),
	Vector3(-.4,.74,.36),Vector3(-.1,.29,-.65),Vector3(-.925,.197,-.389),Vector3(.62,.27,-.8),Vector3(-.43,.68,-.46)]
var env := Environment.new()
var sun := DirectionalLight3D.new()
var course: Course
var atmosphere: Array
var quality: int
var panorama := ShaderMaterial.new()
var deck := RoadMesh.new()
var ocean := false
var level_y := 0.
var ocean_views: Array[Camera3D] = []
var elapsed := 0.
var scenery := Landscape.new()
var weather: Array[Weather] = []
var climate:=preload("res://world/climate.gd").new()


func build(path: Course, level: int, split := 1) -> void:
	course = path
	quality = level
	var id := course.id
	var world := WorldEnvironment.new()
	add_child(world)
	world.environment = env
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	panorama.shader = HORIZON
	var sky: Array = SKY[id].duplicate()
	var direction: Vector3 = SUN[id].normalized()
	if not course.tour.is_empty():
		var values: Array = Course.Tour.LIGHT[course.track_id-Course.Tour.FIRST]
		var tint := Color(values[1])
		direction = direction.rotated(Vector3.UP,deg_to_rad(values[0]))
		sky[0] = Color(sky[0]).lerp(tint*.41,.24)
		sky[1] = Color(sky[1]).lerp(tint,.38)
		sky[2] = Color(sky[2]).lerp(tint,.46)
		sky[3] = Color(sky[3]).lerp(tint,.25)
		sky[4] = Color(sky[4]).lerp(tint*(.42 if id in [7,12] else .76),.29)
		sky[5] *= values[2]
		sky[8] = clampf(sky[8]*values[2],.23,.84)
	atmosphere = sky
	panorama.set_shader_parameter("fields", FIELDS)
	if id not in [2,4] and DisplayServer.get_name()!="headless":
		var bank := Quality.texture("res://assets/Skies/%s.png"%Course.KEYS[id],level,true)
		panorama.set_shader_parameter("cloud_bank",bank)
	panorama.set_shader_parameter("sector", id)
	if id in [2,4]:preload("res://race/systems.gd").install(course,panorama,level)
	panorama.set_shader_parameter("zenith", Color(sky[0]))
	panorama.set_shader_parameter("horizon", Color(sky[1]))
	panorama.set_shader_parameter("glow", Color(sky[2]))
	panorama.set_shader_parameter("clouds_cover", sky[8])
	panorama.set_shader_parameter("sunlight",direction)
	env.sky.sky_material = panorama
	env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(sky[3])
	env.ambient_light_energy = AMBIENT[id]
	env.background_energy_multiplier = SKY_GAIN[id]
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 2.67
	env.tonemap_exposure = sky[7]*1.135
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.052 if id in [1,3,5,6,7,8,9,10,11,13,14] else 1.026
	env.adjustment_saturation = 1.121 if id in [1,3,5,6,7,8,9,10,11,13,14] else 1.074
	# On the standard profile, use the measured road radiance, material
	# visibility, local skylight map and six moving tyre contact shadows.
	# Each optional screen-space pass needs an extra normal/roughness
	# render of the whole scene. Enable them only when requested.
	env.ssr_enabled = Quality.screen_reflections()
	env.ssr_max_steps = 76 if split==1 else 48
	env.ssr_depth_tolerance = .31
	env.glow_enabled = quality>0
	env.glow_intensity = .25 if id in [0,2,4,7,10,12,13] else .20
	env.glow_hdr_threshold = 1.43
	env.ssao_enabled = Quality.enabled("occlusion",false)
	env.ssao_radius = 2.45
	env.ssao_intensity = 1.92
	env.ssao_detail = .92
	env.ssao_light_affect = .52
	env.ssao_ao_channel_affect = .8
	env.fog_enabled = true
	env.fog_light_color = Color(sky[4])
	env.fog_density = sky[5] * (.83 if id in [0,5,6,8,10,11,14] else .93)
	env.fog_sky_affect = .018
	env.fog_sun_scatter = .023
	env.fog_aerial_perspective = .14
	# Preserve air depth near the car where distant fog cannot cast a
	# shaft of light. Avoid reprojecting yesterday's shadow over a turn.
	if Quality.enabled("light",false):
		env.ssil_enabled = true
		env.ssil_radius = 4.65
		env.ssil_intensity = 1.18
		env.ssil_sharpness = .86
		env.ssil_normal_rejection = 1.03
	if Quality.enabled("fog",quality==2):
		var mist: float = [.00036,.00039,.00007,.00042,.00022,.00085,.00057,.00026,.00045,.00047,.00063,.00047,.00047,.00045,.00085][id]
		env.volumetric_fog_enabled = true
		env.volumetric_fog_length = 121.
		env.volumetric_fog_density = mist
		env.volumetric_fog_albedo = Color(sky[3]).lerp(Color.WHITE,.54)
		env.volumetric_fog_anisotropy = .38
		env.volumetric_fog_sky_affect = .19
		env.volumetric_fog_ambient_inject = .27
		env.volumetric_fog_temporal_reprojection_enabled = false
		env.fog_density *= .891
	ocean = id in [7,12]
	if ocean:
		level_y = -11. if id==7 else -28.
		# All views share the same world, while the depth fog below the
		# surface belongs to each camera separately.
		env.ambient_light_color = Color("bed9ec" if id==7 else "9fb9dc")
		env.ambient_light_energy = .41
		env.fog_density = .001096 if id==7 else .00134
		env.fog_light_color = Color("81b9de" if id==7 else "634950")
		env.tonemap_exposure = .811 if id==7 else .795
		env.background_energy_multiplier = .66
	add_child(sun)
	sun.basis = Basis.looking_at(-direction)
	sun.light_color = Color(sky[2]) if not ocean else Color("fff3df" if id==7 else "ffbf80")
	sun.light_energy = sky[6] if not ocean else (1.94 if id==7 else 2.71)
	# Low sun on the visor and broad ice can send a sharp direct
	# highlight into the camera. Some of it is also in the sky map.
	sun.light_specular = [.066,.186,.178,.184,.194,.166,.042,.114,.114,.072,.203,.114,.025,.042,.203][id]
	configure_shadows()
	var bounce := DirectionalLight3D.new()
	add_child(bounce)
	bounce.basis = Basis.looking_at(direction+Vector3.UP*.15)
	bounce.light_color = Color(sky[3])
	bounce.light_energy = .275
	bounce.light_volumetric_fog_energy = 0.
	bounce.light_specular = .18
	# Diffuse fill for vehicle paint and running gear. It affects only the
	# car layer so that canyons and the space courses retain deep shadows.
	var fill := DirectionalLight3D.new()
	add_child(fill)
	fill.light_cull_mask = Vehicle.CAR_LAYER
	fill.basis = Basis.looking_at(Vector3(-.69,-.38,.71).normalized())
	fill.light_color = Color("d5e7ff")
	fill.light_specular = .16
	fill.light_volumetric_fog_energy = 0.
	fill.light_energy = .84 if id in [0,2,4,7,12,13] else .46
	add_child(deck)
	deck.build(course,quality)
	add_child(scenery)
	scenery.build(course,quality,split)
	scenery.surfaces.roadway(deck,id)
	climate.build(course,level_y)
	for lane in [-1,1]:
		light(course.frame_at(0.)*Vector3(7.*lane,8.,0.),Color("c4e7ff"),9.,22.)
	if quality>0:
		if course.track_id==13:
			for i in 7:
				var tint := Color("58bdff") if i%2 else Color("adf9ff")
				light(Vector3(-1210.-32.*sin(i*2.),24.+i*52.,37.),tint,8.48,62.)
				light(Vector3(-581.,15.+i*43.,-650.),Color("92d6ff"),7.51,48.)
			light(Vector3(-1210.,17.,59.),Color("ff732b"),11.12,45.)
			light(Vector3(-1210.,352.,12.),Color("ff9050"),11.12,47.)
		for jump in course.jumps:
			light(jump.frames[0]*Vector3(0,4.,9.),Color("387bff"),2.9,18.)


func configure_shadows() -> void:
	var extent := Quality.shadow_distance(quality)
	sun.light_angular_distance = .49 if Quality.option("shadows",quality)==5 else .0
	sun.shadow_blur = .89 if Quality.option("shadows",quality)>=4 else 1.21
	sun.shadow_enabled = extent>0.
	sun.directional_shadow_max_distance = maxf(1.,extent)
	sun.directional_shadow_fade_start = .71
	# Offset receivers in shadow texels to remove the moving moiré from
	# large, nearly horizontal decks. Keep contact shadows under the tyres.
	sun.shadow_normal_bias = 1.14
	sun.shadow_bias = .058
	# Keep the first cascade on the car even with the long range enabled.
	# Each split camera gets its own cascades and overlapping transitions.
	sun.directional_shadow_blend_splits = true
	if extent>=230.:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_split_1 = clampf(16./maxf(1.,extent),.032,.094)
		sun.directional_shadow_split_2 = clampf(52./maxf(1.,extent),.091,.232)
		sun.directional_shadow_split_3 = clampf(151./maxf(1.,extent),.281,.53)
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_split_1 = .22


func observe(camera: Camera3D) -> void:
	var mask := camera.cull_mask & 30
	var budget := (.56 if quality==1 else 1.)*(.54 if scenery.split>2 else 1.)
	if quality>0 and Weather.CLIMATE[course.id] and mask in [2,4,8,16]:
		var volume := Weather.new()
		add_child(volume)
		volume.build(camera,course.id,level_y,scenery.roofs,budget,quality)
		weather.append(volume)
	if ocean:
		if camera not in ocean_views:
			camera.environment = env.duplicate()
			ocean_views.append(camera)
		dive(camera)
	climate.observe(self,camera,budget)


func dive(camera: Camera3D) -> void:
	var depth := smoothstep(-8.,21.,level_y-camera.global_position.y)
	var view := camera.environment
	var sky: Array = atmosphere
	view.fog_light_color = env.fog_light_color.lerp(Color(sky[4]),depth)
	view.fog_density = lerpf(env.fog_density,sky[5]*1.67,depth)
	# Wide views across the offshore circuits reach beyond the mesh at
	# grazing angles. Blend the far sky all the way into the water colour.
	var offshore := not course.tour.is_empty()
	if offshore:
		view.volumetric_fog_sky_affect = lerpf(.19,1.,depth)
		view.fog_sun_scatter = .023*(1.-depth)
	view.fog_sky_affect = lerpf(.055,1. if offshore else .91,depth)
	view.fog_aerial_perspective = lerpf(.17,0. if offshore else .028,depth)
	view.ambient_light_color = env.ambient_light_color.lerp(Color(sky[3]),depth)
	view.ambient_light_energy = lerpf(.41,.61,depth)
	view.background_energy_multiplier = lerpf(.66,.27,depth)
	view.tonemap_exposure = lerpf(env.tonemap_exposure,.947,depth)


func advance(dt: float,drivers: Array=[]) -> void:
	for i in range(ocean_views.size()-1,-1,-1):
		if not is_instance_valid(ocean_views[i]):
			ocean_views.remove_at(i)
		else: dive(ocean_views[i])
	climate.advance(dt,env)
	elapsed += dt
	deck.advance(dt)
	scenery.advance(dt)
	if scenery.hunter:scenery.hunter.advance(elapsed,dt,drivers)
	for i in range(weather.size()-1,-1,-1):
		var volume:=weather[i]
		if not is_instance_valid(volume.viewer):
			volume.queue_free()
			weather.remove_at(i)
		else:volume.advance(dt)


func light(at: Vector3, color: Color, energy: float, distance: float) -> void:
	var fill := OmniLight3D.new()
	add_child(fill)
	fill.position = at
	fill.light_color = color
	fill.light_size = Quality.highlight_size(quality,1.6)
	fill.light_energy = energy
	fill.light_specular = .035
	fill.omni_attenuation = 1.43
	fill.omni_range = distance
	fill.distance_fade_enabled = true
	fill.distance_fade_begin = 86
	fill.distance_fade_length = 36
