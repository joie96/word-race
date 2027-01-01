extends RefCounted
## High relief props, local colour accents and structural trim. One mesh for
## each assembly, instanced in cells and shared by all split-screen players.
const Quality = preload("res://core/quality.gd")
const Airways = preload("res://world/airways.gd")
const Specimens = preload("res://world/specimens.gd")
const Course = preload("res://race/course.gd")
const SHADER = preload("res://world/detail.gdshader")
const Miniature = preload("res://world/miniature.gd")
const PATH := "res://assets/Scenery/Detail/"
# Form zero is the tree and its soil, created by Landscape.finish().
const PLANTS := {
	"WingRoot":0, "ForkRoot":0, "LoopRoot":0,
	"Liana":2, "BracketFungus":3, "Bromeliad":4, "RockLily":4, "FigGarden":8
}
const CELL := [116.,213.,347.]
const REACH := [218.,435.,1160.]
const DRIFT := [0.,1.1,2.4,4.5,5.3,0.]
# Godot chooses LOD using the closest point of the complete batch. A
# small cell prevents one roadside tree from selecting the finest mesh
# for a whole hillside. Scales are relative to the authored source size.
const BUDGET := {
	"StonePine":Vector2(43.,1.),"RedMaple":Vector2(67.,1.),
	"AlpineFir":Vector2(46.,1.),"Acacia":Vector2(73.,1.),
	"WingRoot":Vector2(61.,1.),"ForkRoot":Vector2(61.,1.),"LoopRoot":Vector2(61.,1.),
	"BracketFungus":Vector2(57.,1.),"Liana":Vector2(41.,1.),
	"PortalIntake":Vector2(68.,1.),"HeatExchanger":Vector2(65.,1.),"VortexCap":Vector2(78.,1.),
	"Moraine":Vector2(77.,1.),"BasaltOrgan":Vector2(68.,1.),
	"Serac":Vector2(74.,1.),"ChimneySponge":Vector2(37.,1.),"ReefPlinth":Vector2(58.,1.),
	"CometLily":Vector2(43.,1.),"SolarLily":Vector2(43.,1.),
	"Bromeliad":Vector2(45.,1.),"RockLily":Vector2(45.,1.),"FigGarden":Vector2(55.,1.),
	"BeaconA":Vector2(56.,.87),
	"SpruceB":Vector2(46.,1.),"SandstoneA":Vector2(55.,.36),
	"QuiverTreeA":Vector2(42.,.42),"QuiverTreeB":Vector2(42.,.64),
	"LaceLeafA":Vector2(51.,.56),"ConchA":Vector2(58.,.54),
	"PrayerPlantA":Vector2(51.,.58),"RoundLeafA":Vector2(51.,.51)
}


static func add_to(world: Node3D, id: int) -> void:
	read_library(world,id,"")
	read_library(world,id,"-collection")


static func read_library(world: Node3D,id: int,suffix: String) -> void:
	var key: String = Course.ALL_KEYS[world.course.track_id]
	var path := PATH+key+suffix+".decor"
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii()!="WRD1":
		push_error("Cannot open detail scenery for "+key)
		return
	var n := file.get_32()
	var info: Dictionary = JSON.parse_string(file.get_buffer(n).get_string_from_utf8())
	if info.get("course")!=key or not info.has("kit") or info.get("models",{}).is_empty():
		push_error("Invalid detail scenery for "+key)
		return
	var shapes := {}
	var annex: Array = info.get("annex",[])
	var libraries: Array = [info.kit]
	if not annex.is_empty(): libraries.append("Tour")
	for kit: String in libraries:
		var source := load(PATH+kit+".glb") as PackedScene
		if not source:
			push_error("Missing detail model library for "+key)
			return
		var gallery := source.instantiate() as Node3D
		for item in gallery.find_children("*","MeshInstance3D",true,false):
			var label := String(item.name)
			if kit=="Tour" and not label in annex: continue
			shapes[label]=item.mesh
		gallery.free()
	var city := id in [1,3] and suffix.is_empty()
	if city: Airways.build(world,key,shapes)
	var materials := {}
	for name: String in info.models:
		var props: Array = info.models[name]
		var count := int(props[0])
		var group := int(props[1])
		var motion := int(props[2])
		if count<1 or group<0 or group>=CELL.size() or motion<0 or motion>=DRIFT.size() or file.get_length()-file.get_position()<count*48:
			push_error("Invalid placement data for "+key+"/"+name)
			return
		var data := file.get_buffer(count*48).to_float32_array()
		if city and name in Airways.FLYERS:
			world.total+=count
			world.detail_count+=count
			continue
		if world.course.track_id==7 and name=="SealClamp":
			var kept := PackedFloat32Array()
			for i in range(0,data.size(),12):
				if world.dive_joint(Vector3(data[i+9],data[i+10],data[i+11])):
					kept.append_array(data.slice(i,i+12))
			data = kept
			count = data.size()/12
			if not count: continue
		var casts: bool = props[3] and world.shadow_tier>1 and (group!=0 or world.shadow_tier>2)
		for child: String in Specimens.ATTACHMENTS.get(name,[]):
			Specimens.place(world,child,data,casts)
		if Specimens.CRESTS.has(name):
			var pieces := Specimens.crest_rows(name,data)
			var alternate := pieces[0].size()/12
			if alternate:
				Specimens.place(world,Specimens.CRESTS[name],pieces[0],casts)
				world.total+=alternate
				world.detail_count+=alternate
				count-=alternate
				if count==0: continue
				data=pieces[1]
		if Specimens.TYPES.has(name):
			Specimens.place(world,name,data,casts)
			world.total+=count
			world.detail_count+=count
			continue
		if name=="Beacon":
			data.append_array(world.buoy_anchors)
			world.buoy_anchors=PackedFloat32Array()
		if info.get("finishes",{}).has(name):
			# Rigid assemblies with multiple finishes share one transform
			# per placement. Count the assembled model only once.
			for shape: String in info.finishes[name]:
				var tag: String = info.finishes[name][shape]
				if not shapes.has(shape) or not Miniature.FINISH.has(tag):
					push_error("Missing mesh or coating for "+shape+" / "+tag)
					return
				var spec := [tag,motion]
				if not materials.has(spec): materials[spec]=Miniature.finish(world,tag,motion)
				assemble(world,shapes[shape],materials[spec],data,shape,group,motion,props[3])
			world.total+=count
			world.collection_count+=count
			continue
		if not shapes.has(name):
			push_error("Missing detail model "+name)
			continue
		if name=="Acacia" or world.VARIETIES.has(name):
			var plant: ShaderMaterial = world.botany(name) if name=="Acacia" else world.flower(name)
			assemble(world,shapes[name],plant,data,name,group,motion,props[3])
			world.total+=count
			world.detail_count+=count
			continue
		var form := int(PLANTS.get(name,-1))
		var coat_key := -1-form if form>=0 else motion
		if name in ["ChimneySponge","ReefPlinth"]: coat_key=6
		if name=="Serac": coat_key=8
		if name in ["PortalIntake","HeatExchanger","VortexCap"]: coat_key=9
		if name=="Nacelle": coat_key=10
		if name in annex: coat_key=12 if name=="Orrery" else 11
		if name in ["GreenhousePot","GrowBed","SkyGarden"]: coat_key=7
		# The terrace roots are rigid. Their wet bark, leaves and sun
		# response share the exact same material as the parent bank.
		if form==0 and not materials.has(coat_key):
			materials[coat_key]=world.finish("Loam")
		if not materials.has(coat_key):
			var coat := ShaderMaterial.new()
			if coat_key in [6,8]:
				coat.shader = SHADER
				coat.set_shader_parameter("motion",coat_key)
				coat.set_shader_parameter("sector",id)
				if coat_key==6: coat.set_shader_parameter("water_pattern",world.ICE)
				if DisplayServer.get_name()!="headless":
					var maps := Specimens.PATH+("reef-rock-" if coat_key==6 else "ice-")
					coat.set_shader_parameter("cast_albedo",Quality.texture(maps+"color.png",world.quality))
					coat.set_shader_parameter("cast_normal",Quality.texture(maps+"normal.png",world.quality))
					coat.set_shader_parameter("cast_arm",Quality.texture(maps+"orm.png",world.quality))
				world.shader_list.append(coat)
			elif form>0:
				coat.shader = world.GROVE
				world.surfaces.grove(coat,form)
				coat.set_shader_parameter("fields",world.FIELDS)
				world.shader_list.append(coat)
			elif motion == 5:
				# Scenic rock uses the same seams, sand, moss and snow as the terrain.
				coat.shader = world.bedrock
				world.configure(coat,63)
				coat.set_shader_parameter("motion",63)
				if world.groups.has("rock"):
					var cliffs: ShaderMaterial = world.groups.rock
					for k in ["relief","relief_corner","cell_size","terrain_stride","sky_view","patch_span","deposits","toured_surface"]:
						var value: Variant = cliffs.get_shader_parameter(k)
						if value != null: coat.set_shader_parameter(k,value)
			else:
				coat.shader = SHADER
				coat.set_shader_parameter("motion",coat_key)
				coat.set_shader_parameter("sector",id)
				coat.set_shader_parameter("wear",world.WEAR)
				coat.set_shader_parameter("fields",world.FIELDS)
				# Share material sources and the animation clock with the base kit.
				if coat_key in [11,12]:
					world.surfaces.tour_finish(coat,id,info.palette)
				elif coat_key in [9,10]:
					world.surfaces.bind_to(coat,"cast","blue_metal_plate")
				else:
					world.surfaces.architecture(coat,id,0)
				if coat_key==7 and DisplayServer.get_name()!="headless":
					world.surfaces.blade(coat,"leaf","anthurium_botany_01")
					world.surfaces.petals(coat)
				world.shader_list.append(coat)
			materials[coat_key] = coat
		assemble(world,shapes[name],materials[coat_key],data,name,group,motion,props[3])
		world.total+=count
		if suffix.is_empty(): world.detail_count+=count
		else: world.collection_count+=count
	assert(file.get_position()==file.get_length())
	file.close()


# One wide source between the twin prisms. The model's transform follows
# the normal of the vertical track, including the two curved transitions.
static func lift_light(world: Node3D,pose: Transform3D) -> void:
	var light := OmniLight3D.new()
	light.name="LiftLight"
	light.position=pose*Vector3(0.,-2.85,0.)
	light.light_color=Color("ff923f")
	light.light_energy=7.1
	light.light_specular=.00063
	light.light_size=Quality.highlight_size(world.quality,2.78)
	light.omni_range=22.8
	light.omni_attenuation=1.09
	light.distance_fade_enabled=true
	light.distance_fade_begin=122.
	light.distance_fade_length=72.
	world.add_child(light)


static func vent(world: Node3D,mouth: Vector3) -> void:
	var plume := MeshInstance3D.new()
	plume.name="HarbourExhaust"
	var volume := BoxMesh.new()
	volume.size=Vector3(68.,142.,74.)
	plume.mesh=volume
	plume.basis=Basis(Vector3.RIGHT,-.984)
	plume.position=mouth+plume.basis*Vector3(0.,65.,9.)
	plume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var vapour := ShaderMaterial.new()
	vapour.shader=preload("res://world/plume.gdshader")
	vapour.set_shader_parameter("fields",world.FIELDS)
	vapour.set_shader_parameter("samples",[8,12,16,24][Quality.option("lod",world.quality)-1])
	vapour.render_priority=-6
	world.shader_list.append(vapour)
	plume.material_override=vapour
	Quality.visibility(plume,Quality.landscape_range(world.quality,1120.,true),396.)
	world.add_child(plume)


static func flare(world: Node3D,pose: Transform3D) -> void:
	var mouth := pose*Vector3(0.,45.33,0.)
	var fire := MeshInstance3D.new()
	var volume := BoxMesh.new()
	volume.size=Vector3(10.,12.,10.)
	fire.mesh=volume
	fire.name="PilotFlame"
	var scale := pose.basis.y.length()
	fire.scale=Vector3.ONE*scale
	fire.position=mouth+Vector3.UP*(5.73*scale)
	fire.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := ShaderMaterial.new()
	glow.shader=preload("res://world/pilot.gdshader")
	glow.set_shader_parameter("fields",world.FIELDS)
	glow.set_shader_parameter("samples",[7,10,14,18][Quality.option("lod",world.quality)-1])
	world.shader_list.append(glow)
	fire.material_override=glow
	Quality.visibility(fire,Quality.landscape_range(world.quality,1160.,true),366.)
	world.add_child(fire)
	var light := OmniLight3D.new()
	light.position=mouth+Vector3.UP*2.16
	light.light_color=Color("ff832f")
	light.light_energy=16.7
	light.light_specular=.14
	light.light_size=Quality.highlight_size(world.quality,1.36)
	light.omni_range=22.
	light.omni_attenuation=1.3
	light.distance_fade_enabled=true
	light.distance_fade_begin=178.
	light.distance_fade_length=93.
	world.add_child(light)


static func assemble(world: Node3D,shape: Mesh,material: ShaderMaterial,data: PackedFloat32Array,
		name: String,group: int,motion: int,shadow: bool) -> void:
	var cells := {}
	shape=world.LeafLevels.pair_forms(shape,name)
	material=world.matching_material(shape,material)
	var budget: Vector2 = BUDGET.get(name,Vector2(CELL[group],0.))
	var width := clampf(budget.x*.83,24.,167.)
	for i in range(0,data.size(),12):
		var basis := Basis(Vector3(data[i],data[i+1],data[i+2]),Vector3(data[i+3],data[i+4],data[i+5]),Vector3(data[i+6],data[i+7],data[i+8]))
		var p := Vector3(data[i+9],data[i+10],data[i+11])
		var cell := Vector2i(floori(p.x/width),floori(p.z/width))
		if not cells.has(cell): cells[cell]=[]
		cells[cell].append(Transform3D(basis,p))
		if name=="PilotStack": flare(world,Transform3D(basis,p))
		if world.near_detail:
			match name:
				"Firebox": world.local_light(p+basis*Vector3(0.,6.,8.7),Color("ff8638"),4.4,19.)
				"Bathyscope": world.local_light(p+basis*Vector3(0.,1.,7.),Color("7cfcff"),2.9,17.)
				"InductionTower": world.local_light(p+basis*Vector3(0.,12.,4.),Color("81beff"),3.4,17.)
		if name=="LiftPrism": lift_light(world,Transform3D(basis,p))
		if name=="TerminalVent": vent(world,p)
	for cell: Vector2i in cells:
		var parts: Array = cells[cell]
		var mm: MultiMesh = world.make_batch(name,shape,parts)
		var batch := MultiMeshInstance3D.new()
		batch.name = name
		batch.multimesh = mm
		batch.material_override = material
		var radius := mm.get_aabb().size.length()*.5
		var limit := Quality.landscape_range(world.quality,REACH[group],group==2)
		var reach := minf(limit+radius,Quality.horizon(world.quality)*.987)
		Quality.visibility(batch,reach,clampf(reach*.286,93.,537.))
		batch.lod_bias = [.58,.91,1.08][group]*[.66,.814,1.][world.far_detail]
		if budget.y>0.:
			var maximum := .0
			for pose: Transform3D in parts:
				var dims := pose.basis.get_scale()
				maximum=maxf(maximum,dims[dims.max_axis_index()])
			batch.lod_bias = budget.y*maximum*[.83,.94,1.][world.far_detail]
		if motion: batch.extra_cull_margin=DRIFT[motion]
		# The orbital array turns around its local vertical. Its swept
		# radius is 20.69 m, up to 1.26 times the source size.
		if name=="Orrery": batch.extra_cull_margin=10.
		if not shadow or world.shadow_tier<=1 or (group==0 and world.shadow_tier<=2):
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Only the cells passing between a camera and its car need a cut-out.
		# All other instances can be depth-tested before reading the coating.
		world.leaf_shadows(batch)
		world.sightline.register(batch,parts,world.shader_list)
		world.add_child(batch)
