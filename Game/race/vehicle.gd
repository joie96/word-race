extends "res://race/fleet.gd"
## Visual rig. The root is the tyre contact frame, independent of body roll.
const Quality = preload("res://core/quality.gd")
const ShadowProxy = preload("res://race/silhouette.gd")
const Profile = preload("res://core/profile.gd")
const ENAMEL := preload("res://race/enamel.gdshader")
const FILAMENT := preload("res://race/filament.gdshader")
const RUNNING := [Color("365af9"),Color("aa15f9"),Color("13f891"),Color("ffc31a"),Color("ff3610")]
const LENS := preload("res://race/optic.gdshader")
const GLASS_COAT := preload("res://race/glass.gdshader")
const UNDERFRAME := preload("res://assets/Vehicles/Underframe.glb")
const CAR_LAYER := 1<<8
const RUBBER := preload("res://race/tread.gdshader")
const WHEEL_FINISH := preload("res://race/alloy.gdshader")
const DUNES := preload("res://assets/data/paint/dune.svg")
const FIELDS := preload("res://assets/data/fields.png")
const PEARL := "res://assets/data/paint/pearl.png"
const WEAVE := "res://assets/data/paint/weave.png"
const Charge = preload("res://race/charge.gd")
const Trails = preload("res://race/trails.gd")
const FINISHES := {"Pearl enamel":0,"Pacific enamel":0,"Competition stripe":1,"Sunburst":1,
	"Machined alloy":2,"Satin alloy":2,"Surf white":3,"Carbon":4,"Titanium":5,"Race blade":6}
const Designs := preload("res://race/designs.gd")

const Bodywork := preload("res://race/bodywork.gd")
var kit: Bodywork
var design_id := 0
var accents: Array[ShaderMaterial] = []
var windows: Array[ShaderMaterial] = []
var transfer: Texture2D
var deck: Texture2D
var lettering: Texture2D
var model: int
var body: Node3D
var suspension := Node3D.new()
var jets := Node3D.new()
var wheels := Node3D.new()
var shadow := MeshInstance3D.new()
var footprint := Vector3(1.05,2.38,2.44)
var on_deck := false
var rear: ShaderMaterial
var pilot: ShaderMaterial
var lamp_socket := Vector3.ZERO
var headlight: SpotLight3D
var backlight: OmniLight3D
var underbody: MeshInstance3D
var flames: Array[ShaderMaterial] = []
var brake_applied := 0.
var jet_power := 0.
var exhaust: OmniLight3D
var roll_angle := 0.0
var trail_time := 0.0
var spark_life := -1.
var landing_scrub := 0.
var sparks: GPUParticles3D
var smoke: GPUParticles3D
var marks: Trails
var charge: Charge
var premium := false
var road_height := 0.
var enamel: Array[ShaderMaterial] = []
var reflectors: Array[ShaderMaterial] = []


static func dimensions(index: int) -> Vector3:
	# Include the flared wheel arches. Leave mirrors, jets and the chrome
	# tails of the silencers out of the solid part of the car.
	var tyres: Vector4 = TYRES[index]
	var aft: Vector3 = PIPES[index]
	var flank := maxf(tyres.x+tyres.z*.5,tyres.y+tyres.w*.5)+.047
	return Vector3(flank,aft.z-.072,NOSE[index])


func detail_bias() -> float:
	var level := Quality.option("lod",Profile.settings.quality)
	return [1.,1.16,1.48,1.48][level-1]*(1. if Profile.players==1 else 2.)


func finish_quality() -> void:
	if DisplayServer.get_name()=="headless" or enamel.is_empty(): return
	var pearl := Quality.texture(PEARL,Profile.settings.quality)
	var weave := Quality.texture(WEAVE,Profile.settings.quality)
	for m in enamel:
		m.set_shader_parameter("pearl",pearl)
		m.set_shader_parameter("weave",weave)


func refresh_preview() -> void:
	# The turntable caches previous selections. Refresh already loaded
	# shells and their separate casters when a graphics preset changes.
	if not body: return
	var bias := detail_bias()
	for node in body.find_children("*","MeshInstance3D",true,false):
		node.lod_bias = bias
	finish_quality()
	if design_id>0: set_paint(design_id)


func set_paint(choice: int) -> void:
	design_id = choice if choice>=0 and choice<Designs.COUNT else 0
	if Designs.modified(design_id) and not kit:
		kit = Bodywork.new(body,wheels,model,CAR_LAYER|1,detail_bias())
		reflectors.append(kit.finish)
	if kit:kit.fit(model,design_id)
	# The first unlock changes only paint colours. Preserve all standard
	# transfers, glass trim, wheels and factory materials on that slot.
	var decorated := Designs.modified(design_id)
	var color := Designs.primary(model,design_id)
	var trim := Designs.accent(model,design_id)
	var bounds: Array = Designs.Art.SHAPES[model]
	var print_map: Texture2D
	if decorated and DisplayServer.get_name()!="headless":
		print_map = Quality.texture(Designs.pattern(model,design_id),Profile.settings.quality)
	for m in enamel:
		m.set_shader_parameter("lacquer",color)
		m.set_shader_parameter("accent",trim)
		m.set_shader_parameter("fit",Vector4(bounds[0],bounds[1],bounds[2],bounds[3]))
		m.set_shader_parameter("sill",bounds[4])
		m.set_shader_parameter("vinyl",print_map)
		m.set_shader_parameter("decorated",decorated)
	for m in accents:
		m.set_shader_parameter("stripe",trim)
	for m in windows:
		m.set_shader_parameter("prototype",not decorated and NUMBER[model]==10)
		m.set_shader_parameter("tuner",not decorated and NUMBER[model]==24)


func finish(src: StandardMaterial3D, key: String, axle: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if key=="Wheel finish":
		m.shader = WHEEL_FINISH
		accents.append(m)
		reflectors.append(m)
	elif key=="Rubber":
		m.shader = RUBBER
		m.set_shader_parameter("radius",FRONT[model] if axle.begins_with("Front") else RADII[model])
		accents.append(m)
		m.set_shader_parameter("outward",-1.0 if axle.ends_with("Left") else 1.0)
		m.set_shader_parameter("ink",preload("res://assets/data/tire.svg"))
		m.set_shader_parameter("noise_map",FIELDS)
		m.set_shader_parameter("mud",NUMBER[model] in [0,2,22,25,27,28])
	else:
		m.shader = ENAMEL
		m.set_shader_parameter("fields",FIELDS)
		m.set_shader_parameter("markings",transfer)
		m.set_shader_parameter("team",DIVISION[model])
		m.set_shader_parameter("number",NUMBER[model])
		m.set_shader_parameter("label",PRINT[model])
		m.set_shader_parameter("deck",deck)
		m.set_shader_parameter("team_name",lettering)
		m.set_shader_parameter("dune",DUNES)
		m.set_shader_parameter("surface",FINISHES[key])
		m.set_shader_parameter("car",model)
		m.set_shader_parameter("tint",src.albedo_color)
		enamel.append(m)
		reflectors.append(m)
	return m


func optics(local: Vector3, projector: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FILAMENT
	mat.set_shader_parameter("spectrum",Color("d2e7ff") if projector else RUNNING[DIVISION[model]])
	mat.set_shader_parameter("spacing",local.x)
	mat.set_shader_parameter("projector",projector)
	# Both quads share a draw, independent of the number of people playing.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sign_x in [-1,1]:
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			surface.set_uv(uv)
			surface.add_vertex(Vector3(sign_x*(local.x+.011*uv.x),uv.y*.01,0.))
	var star := MeshInstance3D.new()
	star.mesh = surface.commit()
	star.position = Vector3(0,local.y,local.z)
	star.material_override = mat
	Quality.visibility(star,Quality.object_range(Profile.settings.quality,187.),94.)
	star.extra_cull_margin = 1.3
	star.layers |= CAR_LAYER
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	suspension.add_child(star)
	return mat


func running_gear() -> void:
	var library := UNDERFRAME.instantiate()
	var chassis := "Sport"
	match NUMBER[model]:
		0,2,22,25,27,28: chassis = "Trophy"
		18,26,30,31: chassis = "Rod"
		7,10,12,16,20,21,32: chassis = "Electric"
		3,5,8,11,19,36: chassis = "Transaxle"
	underbody = MeshInstance3D.new()
	underbody.mesh = library.get_node(chassis).mesh
	library.free()
	underbody.name = "Running gear"
	var coat := ShaderMaterial.new()
	coat.shader = preload("res://race/running_gear.gdshader")
	coat.set_shader_parameter("accent",ACCENTS[model])
	coat.set_shader_parameter("fields",FIELDS)
	reflectors.append(coat)
	underbody.material_override = coat
	var a := (wheels.get_child(0) as Node3D).position
	var b := (wheels.get_child(2) as Node3D).position
	underbody.scale.z = absf(b.z-a.z)/3.
	underbody.position = Vector3(0,.098 if model==0 else .015,(a.z+b.z)*.5)
	underbody.layers |= CAR_LAYER
	underbody.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	underbody.visible = false
	suspension.add_child(underbody)


func build(index: int, skin := -1, effects := false, ghost := false) -> void:
	model = index
	if not ghost:
		transfer = load("res://assets/data/paint/stripe%02d.svg"%NUMBER[index])
		deck = load("res://assets/data/paint/deck%02d.svg"%NUMBER[index])
		lettering = load("res://assets/data/paint/club%d.svg"%DIVISION[index])
	var scene := load("res://assets/Vehicles/"+FILES[model]+".glb") as PackedScene
	body = scene.instantiate() as Node3D
	add_child(suspension)
	suspension.add_child(body)
	body.position.y = HEIGHT[index]
	var overrides := {}
	var bias := detail_bias()
	for part in body.find_children("*","MeshInstance3D",true,false):
		var obj := part as MeshInstance3D
		obj.layers |= CAR_LAYER
		# The model should reach the same LOD at the same driving
		# distance when a viewport is only half as tall.
		obj.lod_bias = bias
		if ghost:
			obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			obj.transparency = .67
		for slot in obj.mesh.get_surface_count():
			var src := obj.get_active_material(slot) as StandardMaterial3D
			if not src: continue
			var key := src.resource_name
			if not ghost and (FINISHES.has(key) or key in ["Rubber","Wheel finish"]):
				var cache_key := key+str(obj.name) if key=="Rubber" else key
				if not overrides.has(cache_key):
					overrides[cache_key] = finish(src,key,obj.name)
				obj.set_surface_override_material(slot,overrides[cache_key])
				continue
			if not ghost and key=="Number tab":
				var tag := ShaderMaterial.new()
				tag.shader = preload("res://race/tab.gdshader")
				tag.set_shader_parameter("transfer",transfer)
				tag.set_shader_parameter("logo",preload("res://assets/data/wr.svg"))
				obj.set_surface_override_material(slot,tag)
				continue
			if not ghost and key in ["Tail","Daylight","Marker","Canopy","Smoked canopy"]:
				if not overrides.has(key):
					var coat := ShaderMaterial.new()
					if key in ["Canopy","Smoked canopy"]:
						coat.shader = GLASS_COAT
						coat.set_shader_parameter("tint",GLASS[model])
						coat.set_shader_parameter("wrap",deck)
						windows.append(coat)
						if NUMBER[model]==24: coat.set_shader_parameter("dune",DUNES)
						reflectors.append(coat)
					else:
						coat.shader = LENS
						coat.set_shader_parameter("function_id",["Tail","Daylight","Marker"].find(key))
						if key=="Tail":
							rear = coat
							coat.set_shader_parameter("spectrum",RUNNING[DIVISION[model]])
					overrides[key] = coat
				obj.set_surface_override_material(slot,overrides[key])
				continue
			if not overrides.has(key):
				var m := src.duplicate() as StandardMaterial3D
				if ghost:
					m.emission_enabled = true
					m.emission = Color("149add")
					m.emission_energy_multiplier = .68
				overrides[key] = m
			obj.set_surface_override_material(slot,overrides[key])
	finish_quality()
	wheels.name = "Wheels"
	body.add_child(wheels)
	for key in ["FrontLeft","FrontRight","RearLeft","RearRight"]:
		var tire := body.get_node(key) as Node3D
		tire.reparent(wheels,false)
		tire.set_meta("angle",0.0)
		tire.set_meta("radius",FRONT[model] if tire.position.z<0 else RADII[model])
	suspension.add_child(jets)
	jets.visible = false
	if ghost:
		shadow.free()
		return
	ShadowProxy.attach(body,wheels,FILES[model],CAR_LAYER|1,bias)
	set_paint(skin+1)
	running_gear()
	var shade := PlaneMesh.new()
	footprint = dimensions(model)
	shade.size = Vector2(footprint.x*4.44,(footprint.y+footprint.z)*1.48)
	var dark := ShaderMaterial.new()
	dark.shader = preload("res://race/shade.gdshader")
	dark.render_priority = 2
	shade.material = dark
	shadow.mesh = shade
	shadow.position = Vector3(0,.087,(footprint.y-footprint.z)*.5)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	lamp_socket = LENS_POS[model]
	pilot = optics(lamp_socket,false)
	optics(PROJECTOR_POS[model],true)
	var tips: Vector3 = PIPES[model]
	jets.position = Vector3(0,tips.y,tips.z-.009)
	for side in [-1,1]:
		for core in [false,true]:
			var plume := CylinderMesh.new()
			plume.top_radius = .008
			var radius: float = THROAT[model]
			plume.bottom_radius = radius*(.91 if core else 1.42)
			plume.height = 1.65 if core else 2.45
			plume.radial_segments = 19
			plume.rings = 17
			plume.cap_top = false
			plume.cap_bottom = false
			var flame := ShaderMaterial.new()
			flame.shader = preload("res://race/thrust.gdshader")
			flame.set_shader_parameter("core",core)
			flames.append(flame)
			plume.material = flame
			var jet := MeshInstance3D.new()
			jet.mesh = plume
			jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			jet.rotation.x = PI/2
			jet.position = Vector3(side*tips.x,0,plume.height*.5)
			jets.add_child(jet)
	premium = effects
	if effects:
		exhaust = OmniLight3D.new()
		add_child(exhaust)
		exhaust.position = Vector3(0,.7,2.84)
		exhaust.light_color = Color("18bbff")
		exhaust.omni_range = 5
		exhaust.light_energy = 0
		exhaust.light_specular = .28
		headlight = SpotLight3D.new()
		add_child(headlight)
		headlight.position = Vector3(0.,.77,-NOSE[model]-.12)
		headlight.rotation.x = -.105
		headlight.light_color = Color("ceeaff")
		headlight.spot_range = 27.5
		headlight.spot_angle = 33.
		headlight.spot_angle_attenuation = 1.37
		headlight.spot_attenuation = .56
		headlight.light_size = Quality.highlight_size(Profile.settings.quality,.41)
		headlight.light_specular = .095
		headlight.light_energy = 1.42
		backlight = OmniLight3D.new()
		add_child(backlight)
		backlight.position = Vector3(.0,.76,tips.z+.216)
		backlight.omni_range = 3.2
		backlight.light_color = RUNNING[DIVISION[model]]
		backlight.light_specular = .13
		backlight.light_energy = .66
		add_wake(-1)


func add_wake(sector: int, simple := false) -> void:
	if not sparks:
		smoke = particles(false,simple)
		sparks = particles(true,simple)
		marks = Trails.new()
		marks.nozzle = PIPES[model]
		marks.tyre = Vector3(TYRES[model].y,.044,REAR_AXLE[model])
		marks.half_tread = TYRES[model].w*.39
		add_child(marks)
	var spray: ShaderMaterial = (smoke.draw_pass_1 as QuadMesh).material
	spray.set_shader_parameter("fields",FIELDS)
	var shade := Color("bdc6d6")
	if sector in [9,13]: shade = Color("e2f5ff")
	if sector in [8,11]: shade = Color("f5c99a")
	if sector in [5,6,14]: shade = Color("d1cec0")
	if sector in [7,12]: shade = Color("9bdaee")
	spray.set_shader_parameter("tint",shade)


func particles(hot: bool, simple := false) -> GPUParticles3D:
	var system := GPUParticles3D.new()
	system.emitting = false
	system.amount = (55 if simple else 106) if hot else (76 if simple else 216)
	system.lifetime = .32 if hot else .553
	system.local_coords = false
	system.fixed_fps = 60
	system.visibility_aabb = AABB(Vector3(-48,-34,-48),Vector3(96,68,96))
	system.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Quality.visibility(system,Quality.object_range(Profile.settings.quality,96. if simple else 178.),46.)
	var physics := ShaderMaterial.new()
	physics.shader = preload("res://race/shed.gdshader")
	physics.set_shader_parameter("spark",hot)
	physics.set_shader_parameter("axle",Vector2(TYRES[model].y,REAR_AXLE[model]))
	physics.set_shader_parameter("tread",TYRES[model].w*.63)
	system.process_material = physics
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://race/chip.gdshader") if hot else preload("res://race/powder.gdshader")
	mat.render_priority = 6 if hot else 4
	var piece := QuadMesh.new()
	piece.size = Vector2.ONE
	piece.material = mat
	system.draw_pass_1 = piece
	add_child(system)
	return system


func strike(point: Vector2, energy: float, velocity: float, rail: bool) -> void:
	if not sparks: return
	# Point is normalised from the centre to each separate model's hull.
	# Front is negative Z and the right side is positive X.
	var end := footprint.z if point.y<0. else footprint.y
	sparks.position = Vector3(footprint.x*point.x,.375,end*point.y)
	var p := sparks.process_material as ShaderMaterial
	p.set_shader_parameter("away",-point.normalized())
	p.set_shader_parameter("thrust",energy)
	p.set_shader_parameter("road_speed",velocity)
	spark_life = .07+.105*energy if rail else .029+.044*energy


# The low wheel chirps as it takes the load. Only a rim, flank or roof
# strike throws metal fragments. Keep it separate from a barrier hit.
func touchdown(tilt: Basis,point: Vector2,loss: float,pace: float) -> void:
	if not sparks: return
	landing_scrub = maxf(landing_scrub,minf(1.,.39+loss*.84+pace*.0013))
	if tilt.y.y>.76 or loss<.52: return
	var roof := tilt.y.y<0.
	var span: Vector4 = TYRES[model]
	var front := point.y<0.
	var side := point.x*(span.x if front else span.y)
	var end: float = -FRONT_AXLE[model] if front else REAR_AXLE[model]
	if roof:
		side = footprint.x*.68*point.x
		end = .83*point.y
	strike(point,loss,pace,false)
	sparks.position = Vector3(side,1.21 if roof else .21,end)
	spark_life = .067+.089*loss


func wake(delta: float, pace: float, slip: float, brake: bool, boosting: bool, airborne: bool, collision: float) -> void:
	var scrub := 0. if airborne or (absf(pace)<.42 and slip<.1) else maxf(slip,.46*smoothstep(29.,74.,pace) if brake else 0.)
	if not airborne: scrub = maxf(scrub,landing_scrub)
	landing_scrub = maxf(0.,landing_scrub-delta*5.2)
	if scrub>.07:
		var process := smoke.process_material as ShaderMaterial
		process.set_shader_parameter("thrust",scrub)
		process.set_shader_parameter("road_speed",pace)
	smoke.emitting = scrub>.07
	if collision<=0. and spark_life<=0.: spark_life = -1.
	sparks.emitting = not airborne and (spark_life>0. or (collision>0. and spark_life<0.))
	if spark_life>0.: spark_life = maxf(0.,spark_life-delta)
	marks.advance(delta,global_transform,scrub,boosting,airborne)


static func roll(root: Node3D, travel: float, steering: float, slip := 0.) -> void:
	for tire in root.get_node("Wheels").get_children():
		var rolling := travel+(slip if tire.position.z>0. else 0.)
		var angle := wrapf(float(tire.get_meta("angle"))-rolling/float(tire.get_meta("radius")), -PI, PI)
		tire.set_meta("angle",angle)
		var yaw := -steering*.36 if tire.position.z<0 else 0.0
		tire.basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,angle)


func animate(delta: float, travel: float, steer: float, pitch: float, bank: float, boosting: bool, airborne: bool, drift: float, brake: bool, collision: float, tire_slip := 0.) -> void:
	roll(body,travel,steer,delta*tire_slip)
	trail_time += delta
	jet_power = move_toward(jet_power,1. if boosting else 0.,delta*11.)
	# A boost in free flight is visible even during a rotation. The
	# front corona is a separate stunt effect and uses no fuel.
	jets.visible = boosting or jet_power>.02
	shadow.visible = not airborne and not on_deck
	underbody.visible = airborne
	if jets.visible:
		jets.scale.z = .38+jet_power*(.67+.116*sin(trail_time*61.)+.064*sin(trail_time*137.))
		for i in flames.size():
			flames[i].set_shader_parameter("time",trail_time+i*.16)
			flames[i].set_shader_parameter("power",jet_power)
	suspension.rotation = Vector3(pitch,0,bank)
	brake_applied = move_toward(brake_applied,1. if brake and not airborne else 0.,delta*19.)
	if rear: rear.set_shader_parameter("brake",brake_applied)
	if pilot: pilot.set_shader_parameter("stop",brake_applied)
	if exhaust:
		exhaust.light_energy = 4.37*jet_power if jets.visible else 0.0
		headlight.visible = not airborne
		backlight.visible = not airborne and not jets.visible
		var running: Color = RUNNING[DIVISION[model]]
		backlight.light_color = running.lerp(Color("ff2110"),brake_applied)
		backlight.light_energy = .183+brake_applied*2.17
	if marks:
		var slide := smoothstep(1.47,7.45,tire_slip)
		slide = maxf(slide,drift*.76)
		wake(delta,travel/maxf(.0001,delta),slide,brake,boosting,airborne,collision)


# Follow the exact triangulated deck underneath each axle. The short
# search span cannot reach a deck above or below the current road. Tests,
# ghosts, takeoff and the final two-wheel landing can use the tangent plane.
func suspend(height: float,surface: TriangleMesh = null) -> void:
	suspension.position.y = height
	var car := transform
	var up := car.basis.y
	var axis := suspension.basis.y.y
	var nodes := wheels.get_children()
	var deflection := Vector4.ZERO
	var support := 0.
	for i in nodes.size():
		var wheel := nodes[i] as Node3D
		if not wheel.has_meta("neutral"): wheel.set_meta("neutral",wheel.position)
		var base: Vector3 = wheel.get_meta("neutral")
		var p := base+body.position
		var target := p.y
		if surface:
			var radius: float = wheel.get_meta("radius")
			var center := suspension.transform*p
			var foot := car*Vector3(center.x,0.,center.z)
			var hit := surface.intersect_segment(foot+up*.246,foot-up*.246)
			if not hit.is_empty():
				var normal: Vector3 = hit.normal
				var alignment := up.dot(normal)
				if alignment>.89:
					var point: Vector3 = hit.position
					target = radius/alignment+up.dot(point-foot)
		deflection[i] = target-(suspension.transform*p).y
		support += target-p.y
	# Where the track curls up a wall, the wheel patches can both sit
	# above the tangent under the centre. Raise the sprung chassis by the
	# mean contact lift before spending the individual suspension travel.
	var correction := clampf(support*.25,-.11,.132)
	suspension.position.y = height+correction
	for i in nodes.size():
		var wheel := nodes[i] as Node3D
		var base: Vector3 = wheel.get_meta("neutral")
		wheel.position.y = base.y+clampf((deflection[i]-correction)/axis,-.154,.154)


# Build the bonnet effects before the grid. The first airborne
# frame must not create meshes or compile the two new materials.
func prepare_charge(opponent: bool) -> void:
	if charge: return
	charge = Charge.new()
	add_child(charge)
	charge.opponent = opponent
	charge.build(TEAMS[model],NOSE[model],AURA[model],premium,footprint)


func stunt_effects(dt: float,frame: Transform3D,phase: float,pulse: float,landed: float,long_jump: bool,surge := 0.,opponent := false,duration := 2.,force := 1.) -> void:
	if not charge:
		if phase<0 and surge<=0: return
		prepare_charge(opponent)
	charge.landing_weight = clampf(force,.48,1.55)
	charge.advance(dt,frame,phase,pulse,landed,long_jump,surge,duration)
