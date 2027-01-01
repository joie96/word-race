extends Node3D
## Runtime scenery and terrain reader. Batching uses spatial cells per mesh
## so that different split-screen cameras can cull independently.
const Quality = preload("res://core/quality.gd")
const Fountain = preload("res://world/fountain.gd")
const LeafLevels = preload("res://world/leaf_levels.gd")
const Airways = preload("res://world/airways.gd")
const Specimens = preload("res://world/specimens.gd")
const Course = preload("res://race/course.gd")
const Roads = preload("res://world/road_mesh.gd")
const SET = preload("res://assets/Scenery/Worlds.glb")
const STATION = preload("res://world/station.gdshader")
const GROVE = preload("res://world/grove.gdshader")
const BEDROCK = preload("res://world/outcrop.gdshader")
# The renderer can eliminate unused strata, reef shaders, snow deposition
# and forest litter at compile time. The sector still supplies its palette.
const STONE_BEDS := {
	0:"canyon",5:"river",6:"forest",7:"reef",8:"dunes",9:"polar",
	10:"caldera",11:"temple",12:"reef",13:"polar",14:"forest"
}
var bedrock:Shader=BEDROCK
# Cross section in metres at the blue chevron tunnel. Mirror the
# right half about x = 0 as in Art/clearance.py.
const SIGNAL := [Vector2(0.,-5.8),Vector2(10.7,-5.8),Vector2(12.48,-3.18),
	Vector2(12.48,1.63),Vector2(12.36,5.46),Vector2(9.46,7.88),Vector2(0.,7.88)]
# Lower service passages beneath the city. Distances correspond to
# the twelve plates around the hull, with longer roof and floor sections.
const VENTILATOR := [Vector2(0.,-7.),Vector2(9.68,-7.),Vector2(13.72,-3.17),
	Vector2(14.03,1.1),Vector2(12.32,7.23),Vector2(10.21,9.45),Vector2(0.,9.45)]
const GLYPH = preload("res://world/vision.gdshader")
const LIQUID = preload("res://world/fluid.gdshader")
const TUBE = preload("res://world/tube.gdshader")
const WINDOW = preload("res://world/window.gdshader")
const BEDDING = preload("res://assets/data/bedding.png")
const STRATA = preload("res://assets/data/strata.png")
const ICE = preload("res://assets/data/fracture.png")
const DUST = preload("res://assets/data/sediment.png")
const FIELDS = preload("res://assets/data/fields.png")
const WEAR = preload("res://assets/data/polymer.png")
const COLORS := [
	["8b6451","b4805d","956848"],["485373","7087a0","44773c"],["714034","9c5431","696456"],
	["54586d","727f8f","608221"],["625079","a87f6d","345086"],["656058","958776","488031"],
	["65523b","79532d","478028"],["224d5c","3d6864","13af8a"],["be835b","f7ce8c","858237"],
	["517395","a9ccde","49727a"],["615f58","596046","4f7535"],["ce9258","f1bb73","865328"],
	["27625c","43847d","3a944d"],["43618a","9fc7ee","35818a"],["5f5941","796845","2e782c"]]
const SMALL := ["Buoy","LightMast","Scree","Bush","Reef","Timber","Fir"]
const MEDIUM := ["Rampart","Lotus","BillLeft","BillRight","Kapok","RainTree","HighAlbizia","HighKapok","Brace","Column","Arrow","ArrowLeft","Palm","Orchid","Starvine","Trumpet","Canopy","Vulcan","Boulder","Spires","Torii"]
const ROCKS := ["Massif","Saddle","Cirque","Schist","Col","Horn","Mesa","Karst","Butte","Boulder","Shiver","Iceberg","Basalt","Crag","Stack","Ridge","Plateau","Shelf","Crust","Tor","Scree","Spires"]
const MILL := ["Sawmill","Lumber","LogRollers","Ripsaw","SawMotor"]
const ANIM := ["Blades","Auger","Blade","Ripsaw","Wheel","Cogwheel","Spindle"]
const FOLIAGE := {"Ferns":"fern","Raincrown":"canopy","Kapok":"canopy","RainTree":"canopy","HighAlbizia":"canopy","HighKapok":"canopy",
	"Canopy":"canopy","Palm":"palm","Bush":"fern"}
# Godot chooses a LOD per spatial cell. Match the size of the cell to
# the spacing of the models independently of the horizon fade.
const CELL_SIZE := {"Starvine":66.,"Trumpet":66.,"Orchid":53.,"OrchidSpray":53.,
	"Lumber":64.,"LogRollers":64.,"SawMotor":79.,
	"Terminal":118.,"Lotus":72.,"Banana":54.,"Sisal":44.,"Calathea":41.,"LightMast":59.,"Palm":71.,"Bush":99.,"Ferns":62.,"Fir":86.,"Kapok":79.,
	"RainTree":79.,"HighAlbizia":48.,"HighKapok":48.,"Canopy":79.,"Raincrown":84.,"Strangler":84.,
	"Buttress":68.,"Loam":77.,"RootArch":84.,"FigArch":84.}
var course: Course
var quality := 2
var near_detail := true
var far_detail := 2
var shadow_tier := 4
var split := 1
var clock := 0.
var total := 0
var detail_count := 0
var collection_count := 0
var relief: ImageTexture
var heights := PackedFloat32Array()
var tile_count := 0
var terrain_edge := Vector2.ZERO
var terrain_step := 1.
var stride := 1
var groups := {}
var sightline := preload("res://world/sightline.gd").new()
var rotors: Array[Node3D] = []
var hubs: Array[Node3D] = []
var cabins: Array[MeshInstance3D] = []
var spans: Array[Transform3D] = []
var shader_list: Array[ShaderMaterial] = []
var leaf_casters := {}
var swimming := {}
var visitors: Array[Specimens.Swimmer] = []
var flights: Array[Airways.Flight] = []
const Predator = preload("res://world/predator.gd")
var hunter: Predator
const Pelagic = preload("res://world/pelagic.gd")
var pelagic: Pelagic
const PressureHull = preload("res://world/pressure_hull.gd")
var hull: PressureHull
var arcades:=preload("res://world/arcades.gd").new()
var surfaces := preload("res://world/surface_library.gd").new()
var base_material: ShaderMaterial
var kit := {}
var buoy_anchors := PackedFloat32Array()
var tube_materials := {}
const AcousticSpace = preload("res://core/acoustic_space.gd")
var sound_sites := PackedVector3Array()
var roofs := PackedVector3Array()
var sources: Array[Vector3] = []
var mist_material: ShaderMaterial


# Compact, linear physical data generated from this exact elevation grid.
# One unique survey spans the valley, independent of how often the material
# repeat is visible. The same coordinates are used by nearby cliff meshes.
const Shelter=preload("res://world/shelter.gd")
const Wetland = preload("res://world/wetland.gd")
var wetland: Wetland
var watershed: ImageTexture
var watershed_frame:=Vector4.ZERO


func read_watershed(info: Dictionary) -> void:
	if DisplayServer.get_name()=="headless":return
	var key:String=Course.ALL_KEYS[course.track_id]
	var file:=FileAccess.open("res://assets/Scenery/Survey/"+key+".wth",FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii()!="WRH2":
		push_error("Missing surface survey "+key)
		return
	var side:=file.get_16()
	var multiple:=file.get_16()
	file.get_32() # Elevation CRC verified in the content build.
	var span:=file.get_float()
	var cells:=(int(info.size)-1)/Shelter.STRIDE+1
	if multiple==0 or side!=(int(info.size)-1)*multiple+1 or not is_equal_approx(span,float(info.step)) or file.get_length()!=16+(side*side+cells*cells)*4:
		push_error("Outdated surface survey "+key)
		return
	var data:=Image.create_from_data(side,side,false,Image.FORMAT_RGBA8,file.get_buffer(side*side*4))
	data.generate_mipmaps()
	var proxy:=file.get_buffer(cells*cells*4).to_float32_array()
	Shelter.add(self,span,Vector2(info.origin[0],info.origin[1]),proxy)
	watershed=ImageTexture.create_from_image(data)
	watershed_frame=Vector4(info.origin[0],info.origin[1],.5/side,float(multiple)/(span*side))


func bind_watershed(material: ShaderMaterial) -> void:
	if not watershed:return
	material.set_shader_parameter("survey_field",watershed)
	material.set_shader_parameter("survey_frame",watershed_frame)


func configure(material: ShaderMaterial, motion := 0) -> void:
	var colors: Array = COLORS[course.id]
	if course.id==10: surfaces.volcanic(material)
	if material.shader == bedrock:
		surfaces.cliff(material, course.id)
	else:
		surfaces.architecture(material, course.id, motion)
	bind_watershed(material)
	material.set_shader_parameter("fields",FIELDS)
	material.set_shader_parameter("strata",STRATA)
	material.set_shader_parameter("bedding",BEDDING)
	material.set_shader_parameter("sediment",DUST)
	material.set_shader_parameter("fracture",ICE)
	material.set_shader_parameter("wear",WEAR)
	material.set_shader_parameter("sector",course.id)
	material.set_shader_parameter("stone",Color(colors[0]))
	material.set_shader_parameter("earth",Color(colors[1]))
	material.set_shader_parameter("moss",Color(colors[2]))
	material.set_shader_parameter("snow_line",53. if course.id in [9,13] else 2000.)
	shader_list.append(material)


# Keep the entire crown, including its exact pose and wind phase, in
# the cascades. A shadow only needs the outline, never bark or lighting.
func leaf_shadows(batch: MultiMeshInstance3D) -> void:
	LeafLevels.transitions(batch)
	var mat:=batch.material_override as ShaderMaterial
	if not mat or mat.shader!=preload("res://world/leaves.gdshader"): return
	LeafLevels.bind(batch,batch.name)
	if batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: return
	if mat.get_shader_parameter("shrub")==true or mat.get_shader_parameter("palmette")==true: return
	if not leaf_casters.has(mat):
		var shadow:=ShaderMaterial.new()
		shadow.shader=preload("res://world/leaf_shadow.gdshader")
		for parameter: String in ["silhouette","wind","acacia","height","rooted_crown"]:
			shadow.set_shader_parameter(parameter,mat.get_shader_parameter(parameter))
		leaf_casters[mat]=shadow
		shader_list.append(shadow)
	var caster:=MultiMeshInstance3D.new()
	caster.name="LeafShadow"
	caster.multimesh=batch.multimesh
	caster.material_override=leaf_casters[mat]
	caster.custom_aabb=batch.custom_aabb
	caster.extra_cull_margin=batch.extra_cull_margin
	caster.lod_bias=batch.lod_bias
	caster.layers=batch.layers
	caster.visibility_range_end=batch.visibility_range_end
	caster.visibility_range_end_margin=batch.visibility_range_end_margin
	caster.visibility_range_fade_mode=batch.visibility_range_fade_mode
	caster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	LeafLevels.bind(caster,batch.name)
	LeafLevels.transitions(caster)
	batch.add_child(caster)


func botany(kind: String) -> ShaderMaterial:
	var label: String = "canopy" if kind=="Acacia" else FOLIAGE[kind]
	var tall:=kind in ["HighAlbizia","HighKapok"]
	var key := "canopy-tall" if tall else (kind if kind in ["Acacia","Raincrown"] else label)
	if groups.has(key): return groups[key]
	var m := ShaderMaterial.new()
	m.shader = preload("res://world/leaves.gdshader")
	var shrub := label=="fern"
	var picture: String = surfaces.FROND if shrub else (surfaces.PALM if label=="palm" else surfaces.CROWN)
	var radiance: String = surfaces.FROND_LIGHT if shrub else (surfaces.PALM_LIGHT if label=="palm" else surfaces.CROWN_LIGHT)
	var leaves := Quality.texture(picture,quality)
	# The shadow sampler reads the same alpha from the same resident
	# texture. Save anisotropic sampling for the camera-facing pass.
	m.set_shader_parameter("wind",clock)
	m.set_shader_parameter("bough",leaves)
	m.set_shader_parameter("silhouette",leaves)
	m.set_shader_parameter("foliage_light",Quality.texture(radiance,quality))
	m.set_shader_parameter("shrub",shrub)
	m.set_shader_parameter("palmette",label=="palm")
	m.set_shader_parameter("acacia",kind=="Acacia")
	m.set_shader_parameter("fields",FIELDS)
	if label=="canopy" and kind!="Raincrown" and course.id in [6,14]:
		surfaces.growth(m)
	elif kind not in ["Ferns","Bush","Raincrown"]:
		surfaces.bind_to(m, "wood", "palm_tree_bark" if kind=="Palm" else "chinese_cedar_bark")
	m.set_shader_parameter("sector",course.id)
	var height:=6. if shrub else (17. if kind=="Palm" else 30.)
	if tall: height=54.6
	elif kind=="Raincrown": height=63.
	elif kind=="Acacia": height=38.
	m.set_shader_parameter("height",height)
	m.set_shader_parameter("rooted_crown",kind=="Raincrown")
	shader_list.append(m)
	groups[key] = m
	return m


const VARIETIES := {"Orchid":0,"OrchidSpray":0,"Starvine":1,"Trumpet":1,"CometLily":2,"SolarLily":3,"NileAgave":4}


# Flower colour is authored per forest. Night markings are anchored to
# the glade in the world, so two players can see it from different roads.
const FLOWER_BEDS:={
	"j01":["ffc48a","ec4873"], "j02":["ff67cf","9bfffe"],
	"j03":["ffab4a","48ffae"], "j04":["a883ff","63c5ff"],
	"j06":["ffa661","c688ff"], "j08":["b85df4","58ffec"],
	"j09":["e3a8ff","6ccaff"], "j10":["ff5143","79f7e3"]
}


func flower(kind: String) -> ShaderMaterial:
	var variety: int = VARIETIES[kind]
	var key := "bloom"+str(variety)
	if groups.has(key): return groups[key]
	var coat := ShaderMaterial.new()
	coat.shader=preload("res://world/blossom.gdshader")
	coat.set_shader_parameter("variety",variety)
	var garden:String=Course.ALL_KEYS[course.track_id]
	if FLOWER_BEDS.has(garden):
		coat.set_shader_parameter("petal_dye",Color(FLOWER_BEDS[garden][0]))
		coat.set_shader_parameter("nectar",Color(FLOWER_BEDS[garden][1]))
		for district:Array in preload("res://world/district_plan.gd").EVENTS[garden]:
			if district[0]!="night":continue
			var centre:Vector3=district[1]
			coat.set_shader_parameter("glade",Vector4(centre.x,centre.y,centre.z,district[3]))
	coat.set_shader_parameter("fields",FIELDS)
	if DisplayServer.get_name()!="headless":
		if variety!=4: surfaces.blade(coat,"leaf","anthurium_botany_01")
		surfaces.petals(coat)
		if variety<2 or variety==4: surfaces.stalks(coat)
		if variety in [1,4]: surfaces.pollen(coat)
	shader_list.append(coat)
	groups[key]=coat
	return coat


func finish(kind: String) -> ShaderMaterial:
	if VARIETIES.has(kind): return flower(kind)
	if kind in ["CrownVault","WildBridge","CanopyCut"]:
		if groups.has("karst"): return groups.karst
		var wall := ShaderMaterial.new()
		wall.shader=preload("res://world/karst.gdshader")
		wall.set_shader_parameter("bedding",BEDDING)
		wall.set_shader_parameter("fields",FIELDS)
		surfaces.rainforest(wall,course.id)
		groups.karst=wall
		return wall
	if kind in MILL:
		if groups.has(kind): return groups[kind]
		var finish_mill := ShaderMaterial.new()
		finish_mill.shader=preload("res://world/mill.gdshader")
		surfaces.mill(finish_mill,MILL.find(kind))
		groups[kind]=finish_mill
		return finish_mill
	if kind=="Lotus":
		if groups.has("papyrus"): return groups.papyrus
		var stone := ShaderMaterial.new()
		stone.shader=preload("res://world/papyrus.gdshader")
		surfaces.bind_to(stone,"cast","sandstone_blocks_04")
		if DisplayServer.get_name()!="headless":
			for channel: String in ["enamel","patina"]:
				var file := "res://assets/Scenery/Detail/Papyrus_"+channel+".jpg"
				stone.set_shader_parameter(channel,Quality.texture(file,quality))
		groups.papyrus=stone
		return stone
	if kind=="Terminal":
		if groups.has("observatory"): return groups.observatory
		var tower := ShaderMaterial.new()
		tower.shader = preload("res://world/terminal.gdshader")
		tower.set_shader_parameter("sector",course.id)
		tower.set_shader_parameter("water_pattern",ICE)
		surfaces.observation_deck(tower)
		shader_list.append(tower)
		groups.observatory = tower
		return tower
	var motion := 0
	if kind in ["LeftGuide","RightGuide"]:
		if groups.has("guide"): return groups.guide
		var guide := ShaderMaterial.new()
		guide.shader = preload("res://world/guide.gdshader")
		guide.set_shader_parameter("reach",Quality.guide_distance(quality))
		guide.set_shader_parameter("tint",Color("aaff24") if course.id in [0,5,6,14] else Color("11ff94"))
		if course.id in [2,4,6,8,11,14]:
			guide.set_shader_parameter("tint",Color("40ff26"))
			guide.set_shader_parameter("ribbon",true)
		if course.id in [1,3]: guide.set_shader_parameter("tint",Color("67ff28"))
		guide.render_priority = 1
		shader_list.append(guide)
		groups.guide = guide
		return guide
	if kind in ["MeshCeiling","Condensation"]:
		var glass := ShaderMaterial.new()
		glass.shader = preload("res://world/hothouse.gdshader")
		glass.set_shader_parameter("wire",kind=="MeshCeiling")
		glass.set_shader_parameter("fields",FIELDS)
		glass.render_priority = -4
		shader_list.append(glass)
		return glass
	if kind in ["PowerBeam","BeamColumn","SunPlasma"]:
		var column := ShaderMaterial.new()
		column.shader = preload("res://world/power_beam.gdshader")
		column.set_shader_parameter("fields",FIELDS)
		column.set_shader_parameter("temple",kind=="SunPlasma")
		shader_list.append(column)
		return column
	if kind=="LifterJets":
		var jet := ShaderMaterial.new()
		jet.shader = preload("res://world/plasma.gdshader")
		jet.set_shader_parameter("fields",FIELDS)
		shader_list.append(jet)
		return jet
	if kind in ["PolarGlass","CitadelGlass"]:
		var vault := ShaderMaterial.new()
		vault.shader = preload("res://world/polar_glass.gdshader")
		vault.set_shader_parameter("fields",FIELDS)
		vault.set_shader_parameter("fracture",ICE)
		vault.render_priority = -7
		return vault
	if kind=="Biosphere":
		var house := ShaderMaterial.new()
		house.shader = preload("res://world/biosphere.gdshader")
		house.set_shader_parameter("fields",FIELDS)
		house.set_shader_parameter("green",course.id==2)
		house.render_priority = -5
		shader_list.append(house)
		return house
	if kind in ["Cataract","LavaJet","Furnace","Bore","Sepulchre","Crucible"]:
		var stream := ShaderMaterial.new()
		stream.shader = preload("res://world/molten.gdshader") if kind in ["Cataract","LavaJet"] else preload("res://world/basalt.gdshader")
		if course.id==10:
			surfaces.volcanic(stream,true)
			surfaces.bind_to(stream,"wall","dark_rock_02")
		stream.set_shader_parameter("fields",FIELDS)
		stream.set_shader_parameter("strata",STRATA)
		stream.set_shader_parameter("bedding",BEDDING)
		stream.set_shader_parameter("fracture",ICE)
		shader_list.append(stream)
		return stream
	if kind=="Vault": motion = 62
	if kind=="Exchanger": motion = 67
	if kind in ["Planter","GroveBelt"]: motion = 64
	if kind=="Airship": motion = 35
	if kind=="Banana": motion = 65
	if kind=="BotanicCollar": motion = 37
	if kind in ["Caisson","Breakwater"]: motion = 39
	if kind=="TideHall": motion = 45
	if kind=="TideWorks": motion = 46
	if kind=="Manta": motion = 47
	if kind=="TideDock": motion = 48
	if kind=="FrozenCut": motion = 49
	if kind=="CuttingHead": motion = 50
	if kind=="SecondHead": motion = 51
	if kind in ["DrillLining","DrillBase"]: motion = 52
	if kind in ["Dynamo","Collector"]: motion = 40
	if kind=="GalleryScreen": motion = 44
	if kind=="SolarWall": motion = 41
	if kind=="SolarWallGold": motion = 42
	if kind=="SolarWallBlue": motion = 43
	if kind in ["TestLaunch","TestLanding"]: motion = 38
	if FOLIAGE.has(kind): return botany(kind)
	if kind in ["Vision","Colossus"]: motion = 4 if kind=="Vision" else 19
	if kind in ["Repeater","Marina","Concourse","Dockside","Aerostat","SkyAd"]: motion = 33
	if kind in ["Skull","SignalTiles"]: motion = 28
	if kind=="SkyDragon": motion = 31
	if kind=="ScanBeam": motion = 32
	if kind=="QuarryNet": motion = 29
	if kind in ["Limestone","TwinBluff","BlueDivide","SlateBridge","FlueRidge","FumeArch"]: motion = 34
	if kind in ["Smelter","KilnArc","Sluice"]: motion = 30
	if kind=="Lift": motion = 7
	if kind in ["HoverLifter","Escort"]: motion = 24
	if kind in ["Spires","Scree"]: motion = 8
	if kind in ["Arrow","ArrowLeft"]: motion = 9
	if kind=="StartArch": motion = 10
	if kind=="RoyalVault": motion = 25
	if kind=="CrimsonSpan": motion = 26
	if kind in ["Pharaoh","Guardian","Jackal","Sphinx","SphinxPass"]: motion = 27
	if kind=="BillLeft": motion = 11
	if kind=="BillRight": motion = 12
	if kind.begins_with("Meteor"): motion = 13
	if kind=="MeteorReef": motion = 61
	if kind in ["Loam","Buttress"]: motion = 18
	if kind=="Sisal": motion = 53
	if kind=="Calathea": motion = 54
	if kind in ["Heliconia","TwinLift","CanopyTower"]: motion = 55
	if kind=="MistCurtain": motion = 56
	if kind=="GardenLetters": motion = 57
	if kind=="Extractor": motion = 58
	if kind=="Scout": motion = 59
	if kind=="Dish": motion = 60
	if kind=="Throat": motion = 66
	if kind in ["FigArch","RootArch","Strangler"]: motion = 18
	if kind in ["LockHouse","Transit"]: motion = 20
	if kind=="Pressure": motion = 23
	if kind=="Flare": motion = 21
	if kind in ["Archive","Exchange"]: motion = 22
	if kind=="Portico": motion = 14
	if kind.begins_with("District"): motion = 15
	if motion==0 and kind in ROCKS and kind not in ["Shiver","Iceberg","Crust","Shelf"]:
		if not groups.has("rock"):
			var rock := ShaderMaterial.new()
			rock.shader = bedrock
			configure(rock)
			groups.rock = rock
		return groups.rock
	if groups.has(motion): return groups[motion]
	var m := ShaderMaterial.new()
	if motion in [4,19,28,31,32]:
		m.shader = GLYPH
		m.set_shader_parameter("titan",motion==19)
		m.set_shader_parameter("warning",motion==28)
		m.set_shader_parameter("dragon",motion==31)
		m.set_shader_parameter("beam",motion==32)
		shader_list.append(m)
	elif motion in [18,53,54,65]:
		m.shader = GROVE
		var form := {18:0,53:5,54:6,65:7}[motion] as int
		surfaces.grove(m,form)
		m.set_shader_parameter("fields",FIELDS)
		shader_list.append(m)
	else:
		m.shader = bedrock if motion==34 else STATION
		configure(m, motion)
		m.set_shader_parameter("motion",motion)
		if motion==33:
			if course.id==3 and DisplayServer.get_name()!="headless":
				surfaces.climber(m,"ivy")
			var team := preload("res://assets/data/radio_sand_reapers.svg")
			if course.id==1: team = preload("res://assets/data/radio_tidebreak.svg")
			if course.id==2: team = preload("res://assets/data/radio_neon_circuit.svg")
			if course.id in [3,6,14]: team = preload("res://assets/data/radio_iron_fangs.svg")
			m.set_shader_parameter("title_panel",team)
			m.set_shader_parameter("nitro_panel",preload("res://assets/data/nitro.svg") if course.id in [6,14] else preload("res://assets/data/tour.svg"))
		if motion in [10,11,12,14,41,42,43,44]:
			m.set_shader_parameter("title_panel",preload("res://assets/data/tour.svg"))
			m.set_shader_parameter("nitro_panel",preload("res://assets/data/nitro.svg"))
	groups[motion] = m
	return m


func build(c: Course,level: int,count: int) -> void:
	course = c
	quality = level
	if STONE_BEDS.has(c.id):bedrock=load("res://world/strata/%s/outcrop.gdshader"%STONE_BEDS[c.id]) as Shader
	split = count
	surfaces.level = level
	var models := Quality.option("lod",level)
	near_detail = models>1 and (split<=2 or models>=3)
	far_detail = Quality.detail(level,split)
	shadow_tier = Quality.option("shadows",level)
	var root := SET.instantiate() as Node3D
	for child in root.find_children("*","MeshInstance3D",true,false):
		var source := child as MeshInstance3D
		kit[String(source.name)] = source.mesh
	root.free()
	kit["Ferns"] = kit["Bush"]
	var file := FileAccess.open("res://assets/Scenery/%s.scape"%Course.ALL_KEYS[c.track_id],FileAccess.READ)
	var signature := file.get_buffer(4).get_string_from_ascii()
	assert(signature=="WRS2")
	var size := file.get_32()
	var info: Dictionary = JSON.parse_string(file.get_buffer(size).get_string_from_utf8())
	var field := PackedByteArray()
	if info.size>0:
		read_watershed(info)
		tile_count = int(info.size)
		terrain_edge = Vector2(info.origin[0],info.origin[1])
		terrain_step = float(info.step)
		stride = 1 if near_detail else 2
		var mark := file.get_position()
		var field_bytes := tile_count*tile_count*4
		file.seek_end(-field_bytes)
		field = file.get_buffer(field_bytes)
		heights = field.to_float32_array()
		file.seek(mark)
	var code: String = Course.KEYS[c.id]
	var chart: Dictionary = Specimens.MINERALS.get(code,{})
	var elevated: Dictionary = info.get("elevated",{})
	var minerals := {}
	var anchors := AcousticSpace.anchors(c)
	var vents:=PackedFloat32Array()
	for key: String in info.table:
		var n := int(info.table[key])
		var data := file.get_buffer(n*48).to_float32_array()
		if key in anchors:
			for offset in range(9,data.size(),12):
				sound_sites.append(Vector3(data[offset],data[offset+1],data[offset+2]))
		if not kit.has(key) and not Specimens.TYPES.has(key):
			push_error("Missing mesh "+key)
			continue
		if key=="Shuttle" and c.id in [1,3]:
			# The city timetable installs the replacement transport in the Zephyr kit.
			total+=n
		elif key=="Vulcan" and info.has("calderas"):
			vents=data
			total+=n
		elif key=="Buoy":
			# Shared material, geometry and draw batches with the other
			# navigation marks. The collection is read after the landscape.
			buoy_anchors=data
			total+=n
		elif chart.has(key):
			Specimens.mineral_batches(code,key,data,minerals)
		else:
			place(key,data,int(elevated.get(key,0)))
	for group: String in minerals:
		var records: PackedFloat32Array = minerals[group]
		var shadow := shadow_tier>=3 if group in ["SandSlabs","GneissBank"] else shadow_tier>=2
		var shelves:=int(elevated.get("Scree",0)) if group=="SandSlabs" else 0
		Specimens.place(self,group,records,shadow,shelves)
		total+=records.size()/12
	if info.size>0:
		var width := int(info.get("occlusion",0))
		var shade := file.get_buffer(width*width) if width>0 else PackedByteArray()
		var survey := int(info.get("deposition",0))
		var zones := PackedByteArray()
		if survey>0:
			# WRS2 stores the optional material field just before the heights.
			file.seek_end(-8*survey*survey)
			zones=file.get_buffer(4*survey*survey)
		if info.has("spring") and c.id in [8,11]:
			wetland=Wetland.new()
			wetland.place(self,Course.ALL_KEYS[c.track_id],info.spring)
		ground(info,field,shade,zones)
	file.close()
	preload("res://world/detail.gd").add_to(self,c.id)
	if course.id in [1,3]:
		preload("res://world/summit.gd").add_to(self)
		cloud_layer()
	if c.tour.has("pressure"):
		hull=PressureHull.new()
		hull.build(self,c)
	if info.has("sandstone"):rock_bridge(info.sandstone.pose)
	if info.has("spring"):spring(info.spring)
	if not vents.is_empty():preload("res://world/igneous.gd").add_to(self,vents,info.calderas)
	if course.id in [5,6,7,9,10,12,13,14]: water(info.water)
	if not hull:
		for row in info.tubes: tunnel(c.roads[int(row[0])],int(row[1]),int(row[2]),int(row[3]))
	# The original structures and point lights below use absolute addresses.
	# New courses carry their own tunnel intervals and landscape placements.
	if not c.tour.is_empty():
		arcades.load_into(self,c)
		preload("res://world/phenomena.gd").new().build(self)
		if info.has("special_dive"):
			pelagic=Pelagic.new()
			pelagic.build(self,info.special_dive)
		if info.has("hunt"):
			hunter=Predator.new()
			hunter.build(self,info.hunt)
		if level>0: haze()
		return
	if c.id in [7,12]:
		var origin := c.roads[0].frames[0].origin
		var axis := Vector3.RIGHT if c.id==7 else Vector3(.8660254,0.,-.5)
		for j in range(-72 if c.id==7 else -96,41,12):
			roofs.append(origin+axis*j)
			if not near_detail or j%24!=0: continue
			var source := OmniLight3D.new()
			source.position = origin+axis*j+Vector3.UP*9.1
			source.light_color = Color("ffc992" if c.id==7 else "9aeaff")
			source.light_energy = 7.72
			source.light_specular = .002
			source.light_size = Quality.highlight_size(quality,3.14)
			source.omni_range = 31.7
			source.distance_fade_enabled = true
			source.distance_fade_begin = 64.
			source.distance_fade_length = 29.
			add_child(source)
	if c.id==14:
		var mill := c.roads[15]
		for j in range(60,337,6):
			var center := mill.frames[j].origin
			roofs.append(center)
			if near_detail and j%24==12:
				var work := OmniLight3D.new()
				work.position = center+Vector3.UP*10.4
				work.light_color = Color("fff4d8") if j%48==12 else Color("b8e3f7")
				work.omni_range = 31.7
				work.light_energy = 7.23
				work.light_specular = .004
				work.light_size = Quality.highlight_size(quality,3.19)
				work.distance_fade_enabled = true
				work.distance_fade_begin = 64.
				work.distance_fade_length = 36.
				add_child(work)
	if c.id in [8,11]:
		var origin := c.roads[c.first].frames[0]
		var axis := Vector3(-.5,0.,-.8660254) if c.id==8 else Vector3.FORWARD
		for j in range(-102 if c.id==8 else -114,40 if c.id==8 else 70,12):
			var p := origin.origin+axis*j
			roofs.append(p)
			if not near_detail or (j+6)%24!=0: continue
			var glow := OmniLight3D.new()
			glow.position = p+Vector3.UP*8.15
			glow.light_color = Color("7acfff" if c.id==8 else "ddedff")
			glow.light_energy = 5.34 if c.id==8 else 3.17
			glow.light_specular = .002
			glow.light_size = Quality.highlight_size(quality,3.04)
			glow.omni_range = 26.4
			glow.distance_fade_enabled = true
			glow.distance_fade_begin = 57.
			glow.distance_fade_length = 36.
			add_child(glow)
	if c.id in [5,6,13,14]: caverns()
	if c.id==10: projection_rooms()
	if c.id in [9,13]:
		var origin := c.roads[c.first].frames[0]
		for j in range(-109,125,9):
			var p := origin.origin-origin.basis.z*j
			roofs.append(p)
			if not near_detail or (j+109)%27!=0: continue
			var glow := OmniLight3D.new()
			glow.position = p+Vector3.UP*8.15
			glow.light_color = Color("c3ebff" if j<32 else "ffedd3")
			glow.light_energy = (4.36 if c.id==9 else 3.71) if j<32 else 6.29
			glow.light_specular = .0017
			glow.light_size = Quality.highlight_size(quality,3.04)
			glow.omni_range = 26.4
			glow.distance_fade_enabled = true
			glow.distance_fade_begin = 57.
			glow.distance_fade_length = 36.
			add_child(glow)
	if c.id==9:
		for j in [27,32,33,34,35]:
			var road := c.roads[j]
			for i in range(0,road.frames.size(),7):
				var center := road.frames[i].origin
				if center.distance_to(Vector3(-256.,-42.,-472.))<191.:
					roofs.append(center)
	if c.id==13:
		for e: Course.Road in c.roads:
			for i in range(0,e.frames.size(),7):
				var p := e.frames[i].origin
				if (Vector2(p.x+1210.,p.z-21.).length()<84. and p.y<358.) or (Vector2(p.x+593.,p.z+650.).length()<61. and p.y<301.):
					roofs.append(p)
	if level>0: haze()


func cloud_layer() -> void:
	if DisplayServer.get_name()=="headless": return
	# When a city mesh is fading at the horizon it moves into the alpha
	# pass. Keep distant fan blades and beacons behind the cloud shell.
	for finish_mat in shader_list:
		if finish_mat.render_priority==0:finish_mat.render_priority=-20
	var stream := FileAccess.open("res://assets/data/cloud.vap",FileAccess.READ)
	if not stream or stream.get_buffer(4).get_string_from_ascii()!="VAP1":
		push_error("Missing or invalid cloud field")
		return
	var width := stream.get_32()
	var height := stream.get_32()
	var depth := stream.get_32()
	if width!=144 or height!=144 or depth!=72 or stream.get_length()!=16+3*width*height*depth:
		push_error("Incomplete cloud field")
		return
	var slices: Array[Image] = []
	for i in depth:
		slices.append(Image.create_from_data(width,height,false,Image.FORMAT_RGB8,stream.get_buffer(3*width*height)))
	stream.close()
	var cloud := ImageTexture3D.new()
	var err := cloud.create(Image.FORMAT_RGB8,width,height,depth,false,slices)
	if err!=OK:
		push_error("Cloud volume unavailable")
		return
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/cloudbank.gdshader")
	mat.set_shader_parameter("fields",FIELDS)
	mat.set_shader_parameter("vapour",cloud)
	mat.set_shader_parameter("center",course.bounds.get_center())
	mat.set_shader_parameter("morning",course.id==1)
	mat.set_shader_parameter("steps",12 if quality==2 and split==1 else (6 if quality>0 else 4))
	mat.render_priority = -29
	shader_list.append(mat)
	var sky := PlaneMesh.new()
	sky.size = Vector2.ONE*5300.
	sky.subdivide_width = 16
	sky.subdivide_depth = 16
	sky.material = mat
	var bank := MeshInstance3D.new()
	bank.mesh = sky
	bank.position = course.bounds.get_center()-Vector3.UP*205.
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bank)
	preload("res://world/stratus.gd").build(self,shader_list,preload("res://world/road_mesh.gd").passages(course),quality,split)


func caverns() -> void:
	# Keep atmospheric particles out of the three tunnel systems. Use metres
	# along the individual route, including the low and high fork at the ridge.
	var rooms := [[5,986,1089],[8,0,45],[9,0,45],[13,26,179],[14,0,104],
				[15,0,98],[16,52,206],[19,0,183],[26,74,330],[27,29,181],
				[34,2,122],[37,28,639]]
	if course.id==6:
		rooms = [[10,66,156],[15,650,802],[15,1042,1215],[24,118,386],[24,941,1222]]
	if course.id==13:
		rooms = [[37,100,188],[38,0,60],[39,0,123],[40,0,64],
				[41,0,125],[42,0,108],[43,0,164],[44,0,58],[45,0,57]]
	if course.id==14:
		rooms = [[2,278,365],[5,106,261],[13,87,244],[19,439,615]]
	for row in rooms:
		var e: Course.Road = course.roads[row[0]]
		for s in range(row[1],row[2],9):
			var f := e.sample(float(s))
			roofs.append(f.origin)
			if not near_detail or (s-row[1])%36!=0: continue
			if course.id==13 and e.id in [38,40,42,44]: continue
			var lamp := OmniLight3D.new()
			var molten := course.id==5 and e.id==37 and s>=331 and s<=548
			lamp.position = f.origin + (f.basis.y*8.74 if not molten else Vector3.DOWN*5.5)
			lamp.light_color = Color("ff722c" if molten else "709efa")
			lamp.light_energy = 8.86 if molten else 4.93
			if course.id==13:
				# Drive lights are attached to a portal, shared by both arcs.
				lamp.light_color = Color("98c4ff") if s%72 else Color("476aff")
				lamp.light_energy = 4.12 if e.id==41 else 3.63
				lamp.position += f.basis.x*(7.3 if s%72 else -7.3)
			if course.id in [6,14]:
				lamp.light_color = Color("92defa") if e.id in [2,10,19] else Color("ffc071")
				lamp.light_energy = 3.11 if e.id==10 else 4.87
				if course.id==14 and e.id in [5,13]:
					lamp.light_color = Color("92cdff")
					lamp.light_energy = 3.02
					lamp.position += f.basis.x*(8.1 if e.id==5 else -8.1)
			lamp.light_size = Quality.highlight_size(quality,.41 if course.id==13 else 3.64)
			lamp.light_specular = 0. if course.id==13 else .0052
			lamp.omni_range = 43.8
			lamp.omni_attenuation = 1.21
			lamp.distance_fade_enabled = true
			lamp.distance_fade_begin = 64.
			lamp.distance_fade_length = 36.
			add_child(lamp)


func projection_rooms() -> void:
	for e: Course.Road in course.roads:
		for i in range(0,e.frames.size(),6):
			var p := e.frames[i].origin
			if (absf(p.x)<74. and p.z>128. and p.z<621.) or (p.x>=74. and p.x<160. and absf(p.z-467.)<25.) or (absf(p.x-444.)<41. and p.z<36. and p.z> -301.):
				roofs.append(p)
	if quality==0: return
	var lamps := [Vector3(0,-38,168),Vector3(0,1.3,146),Vector3(0,-15,249),
			Vector3(0,19,424),Vector3(48,22,465),Vector3(0,21,517),
			Vector3(-34,19,290),Vector3(34,19,290),Vector3(0,1,357),Vector3(444,30,8),
			Vector3(451,32,-79),Vector3(444,41,-158),Vector3(444,14,-271)]
	for p: Vector3 in lamps:
		var lamp := OmniLight3D.new()
		lamp.position = p
		lamp.light_color = Color("7edfff") if p.x<200. else Color("ff893f")
		lamp.light_energy = 4.3 if p.x<200. else 5.2
		lamp.light_specular = .018
		lamp.light_size = Quality.highlight_size(quality,.22)
		lamp.omni_range = 63.
		lamp.omni_attenuation = 1.17
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 64.
		lamp.distance_fade_length = 36.
		add_child(lamp)


func ground_at(p: Vector3) -> float:
	# The generated PlaneMesh divides a cell from (1,0) to (0,1).
	# Match its triangles, including the coarser mesh in four-way races.
	if heights.is_empty(): return -INF
	var grid := (Vector2(p.x,p.z)-terrain_edge)/(terrain_step*stride)
	var c := Vector2i(grid.floor())*stride
	if mini(c.x,c.y)<0 or maxi(c.x,c.y)+stride>=tile_count: return -INF
	var f := grid-grid.floor()
	var i := c.x+c.y*tile_count
	var dx := stride
	var dy := tile_count*stride
	var left := heights[i+dy]
	var right := heights[i+dx]
	if f.x+f.y<=1.:
		return heights[i]*(1.-f.x-f.y)+right*f.x+left*f.y
	return heights[i+dx+dy]*(f.x+f.y-1.)+right*(1.-f.y)+left*(1.-f.x)


func casts_shadow(kind: String,small: bool,medium: bool) -> bool:
	if kind in Specimens.MARINE: return false
	if shadow_tier<=1 or (shadow_tier==2 and medium): return false
	# Leaf clusters along the banks and the extension arms of the lamps
	# need a visible point of contact in the nearest shadow cascade.
	if small: return shadow_tier>=4 and kind in ["Sisal","Calathea","LightMast","Fir","Bush","Buoy","Timber","Reef"]
	if kind.begins_with("District"): return false
	return kind not in ["Boulder","Column","Arrow","ArrowLeft","LeftGuide","RightGuide","Emitter",
		"Vision","Colossus","Skull","SignalTiles","SkyDragon","ScanBeam","Orbiter",
		"Biosphere","PolarGlass","CitadelGlass","LifterJets","BeamColumn","PowerBeam"]


# The first SC2 dive is a single uninterrupted run of pressure collars.
# Thin that run only. Fittings use the same positions, even at low LOD.
var dive_omitted := PackedVector3Array()
var dive_plain := PackedVector3Array()


func dive_joint(pos: Vector3) -> bool:
	for p in dive_omitted:
		if p.distance_squared_to(pos)<.04: return false
	for p in dive_plain:
		if p.distance_squared_to(pos)<.04: return false
	return true


func local_light(where: Vector3,tone: Color,energy: float,radius: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position=where
	lamp.light_color=tone
	lamp.light_energy=energy
	lamp.light_specular=.008
	lamp.light_size=Quality.highlight_size(quality,2.52)
	lamp.omni_range=radius
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=62.
	lamp.distance_fade_length=36.
	add_child(lamp)


# Mixed-LOD clusters use the existing masked material. Do not send all
# distant city walls and the entire height field through a discard shader.
func matching_material(shape: Mesh,material: ShaderMaterial) -> ShaderMaterial:
	if not shape.has_meta("form_cut") or material.shader not in [STATION,bedrock]:return material
	var paired:=material.duplicate() as ShaderMaterial
	paired.shader=preload("res://world/station_near.gdshader") if material.shader==STATION else preload("res://world/outcrop_near.gdshader")
	shader_list.append(paired)
	return paired


func place(kind: String,data: PackedFloat32Array,elevated: int=0) -> void:
	if Specimens.TYPES.has(kind):
		Specimens.place(self,kind,data,casts_shadow(kind,kind in SMALL,kind in MEDIUM))
		total+=data.size()/12
		return
	var cells := {}
	var small := kind in SMALL or kind in ["Sisal","Calathea"]
	var medium := kind in MEDIUM or kind in ["Banana","OrchidSpray","Planter","Pressure","Emitter","LeftGuide","RightGuide","Gantry"]
	var width := float(CELL_SIZE.get(kind,275. if small else (401. if medium else 712.)))
	if kind in LeafLevels.PEAKS:width=343.
	elif kind in ROCKS:width=131. if kind in ["Schist","Cirque","Boulder","Scree"] else 219.
	elif CELL_SIZE.has(kind):width*=.74
	elif not small and not medium:width=407.
	var limit := 311. if small else (541. if medium else 1630.)
	var sky_garden := course.id in [1,3] and FOLIAGE.has(kind)
	if FOLIAGE.has(kind): limit = 211. if small else 378.
	if sky_garden: limit = 448. if small else 836.
	# Trunk and foliage use different shaders. The two batches must have
	# identical cells, bounds and hysteresis or the tree sheds its crown.
	var fig := kind in ["Strangler","Raincrown"]
	var fig_box: AABB
	if fig:
		limit = 785.
		fig_box = (kit["Strangler"] as Mesh).get_aabb().merge((kit["Raincrown"] as Mesh).get_aabb())
	var distant := kind in ["Halo","Mesa","Vault","Karst","Butte","Vulcan","Iceberg","Pyramid"]
	if kind in ROCKS and kind not in ["Scree","Spires","Boulder"]: distant = true
	if kind.begins_with("Meteor") or kind.begins_with("District"): distant = true
	if distant: limit = 2110.
	if kind in ["Cirque","Schist"]: limit = 988. if near_detail else 593.
	limit = Quality.landscape_range(quality,limit,distant)
	var guidance := kind in ["LeftGuide","RightGuide","Arrow","ArrowLeft","Emitter"]
	# Projectors and signs stay resident through the shader's entire fade.
	if guidance: limit = maxf(limit,Quality.guide_distance(quality)*1.42)
	var material := finish(kind)
	var shape := LeafLevels.ridge(kit[kind] as Mesh,kind,far_detail)
	if kind=="LavaJet" and course.track_id!=10:
		shape=Fountain.new().build(shape,far_detail)
	shape=LeafLevels.pair_forms(shape,kind)
	kit[kind]=shape
	material=matching_material(shape,material)
	var plunge := kind=="Pressure" and course.track_id==7
	var prior := Vector3.ZERO
	for i in range(0,data.size(),12):
		if small and not near_detail and (i/12)%3==1: continue
		var m := Basis(Vector3(data[i],data[i+1],data[i+2]),Vector3(data[i+3],data[i+4],data[i+5]),Vector3(data[i+6],data[i+7],data[i+8]))
		var p := Vector3(data[i+9],data[i+10],data[i+11])
		if plunge:
			if i and prior.distance_squared_to(p)>55.*55.: plunge=false
			prior=p
			if plunge:
				var collar := i/12
				if collar%2:
					dive_omitted.append(p)
					continue
				# Keep the illuminated rim but lose the heavy clamp assembly
				# at the middle of the roll, where it crosses the horizon.
				if collar==8: dive_plain.append(p)
		# Entries on an actual shelf, terrace or planter have already
		# been raycast against that mesh. The terrain is far below them.
		if i<data.size()-12*elevated and FOLIAGE.has(kind) and kind not in ["Ferns","Raincrown"] and not heights.is_empty():
			var soil := ground_at(p)
			if is_finite(soil):
				var root := minf(1.48,m.y.length()*(.29 if kind=="Bush" else 1.))
				# Lower only. High crowns have already been checked against the
				# race, stunt and wall-ride corridors when the level was baked.
				p.y = minf(p.y,soil-root)
		total += 1
		if kind in ["Marina","Control","Portico"] and near_detail:
			var glow := OmniLight3D.new()
			glow.position = p+m.y*6.2
			glow.light_color = Color("7ea9ff") if kind=="Portico" else Color("86eaff")
			glow.light_energy = 7.8
			glow.light_specular = .023
			glow.light_size = Quality.highlight_size(quality,3.2)
			glow.omni_range = 30.
			glow.omni_attenuation = 1.08
			glow.distance_fade_enabled = true
			glow.distance_fade_begin = 77.
			glow.distance_fade_length = 49.
			add_child(glow)
		if kind=="Gantry" and quality>0 and (near_detail or i%24==0):
			var beam := SpotLight3D.new()
			beam.position = p+m.y*10.15
			beam.basis = Basis.looking_at(-m.y.normalized(),m.z.normalized())
			beam.light_color = Color("99ceff")
			beam.light_energy = 12.32
			beam.light_size = Quality.highlight_size(quality,1.89)
			beam.light_specular = .0008
			beam.spot_range = 21.3
			beam.spot_angle = 43.1
			beam.spot_angle_attenuation = .71
			beam.spot_attenuation = 1.17
			beam.distance_fade_enabled = true
			beam.distance_fade_begin = 99.
			beam.distance_fade_length = 57.
			add_child(beam)
		if kind in ["HoverLifter","Escort"] and near_detail:
			for side in [-1.,1.]:
				var jet := OmniLight3D.new()
				jet.position = p-m.y*12.+m.x*float(side)*15.9
				jet.light_color = Color("7a99ff")
				jet.light_energy = 16.8
				jet.light_specular = .024
				jet.light_size = Quality.highlight_size(quality,3.18)
				jet.omni_range = 30.
				jet.distance_fade_enabled = true
				jet.distance_fade_begin = 86.
				jet.distance_fade_length = 36.
				add_child(jet)
		if kind=="Ripsaw" and near_detail:
			var spark := OmniLight3D.new()
			spark.position = p-m.y*8.6+m.z*3.71
			spark.light_color = Color("ffac51")
			spark.light_energy = 4.93
			spark.light_specular = .032
			spark.light_size = Quality.highlight_size(quality,3.28)
			spark.omni_range = 40.
			spark.distance_fade_enabled = true
			spark.distance_fade_begin = 93.
			spark.distance_fade_length = 65.
			add_child(spark)
		if kind=="Smelter":
			for j in range(-43,90,7): roofs.append(p+m.z*j)
		if kind=="Sluice" and quality>0:
			for side: float in [-1.,1.]:
				var glow := OmniLight3D.new()
				glow.position = p+m.y*8.46+m.x*side*15.3
				glow.light_color = Color("ff8e38")
				glow.light_energy = 11.6
				glow.light_size = Quality.highlight_size(quality,3.06)
				glow.light_specular = .024
				glow.omni_range = 31.3
				glow.omni_attenuation = 1.36
				glow.distance_fade_enabled = true
				glow.distance_fade_begin = 64.
				glow.distance_fade_length = 36.
				add_child(glow)
		if kind=="KilnArc" and near_detail:
			var kiln := OmniLight3D.new()
			kiln.position = p+m.y*8.15
			kiln.light_color = Color("ff9c54")
			kiln.light_energy = 10.36
			kiln.light_size = Quality.highlight_size(quality,3.86)
			kiln.light_specular = .006
			kiln.omni_range = 28.
			kiln.distance_fade_enabled = true
			kiln.distance_fade_begin = 64.
			kiln.distance_fade_length = 36.
			add_child(kiln)
		if kind=="Caisson" and near_detail:
			for j in 5:
				var yaw := -.613+.471*j
				var panel := SpotLight3D.new()
				panel.position = p+Vector3(sin(yaw)*45.,24.78,-cos(yaw)*45.)
				panel.basis = Basis.looking_at(Vector3.DOWN,Vector3.FORWARD)
				panel.light_color = Color("b8e3ff")
				panel.light_energy = 18.68
				panel.light_specular = .011
				panel.light_size = Quality.highlight_size(quality,3.28)
				panel.spot_angle = 52.51
				panel.spot_attenuation = 1.28
				panel.spot_range = 19.65
				panel.distance_fade_enabled = true
				panel.distance_fade_begin = 57.
				panel.distance_fade_length = 26.
				add_child(panel)
		if kind in ["Transit","LockHouse"] and not course.tour.is_empty():
			# Each start lock has its own bearing and length, including
			# the shorter one at the end of the rolling sea approach.
			var deep := kind=="Transit"
			var half_lock := 72 if deep else 48
			for offset in range(-half_lock,half_lock+1,12):
				var origin := p+m.z*float(offset)
				roofs.append(origin)
				if not near_detail or offset%24: continue
				local_light(origin+m.y*9.1,Color("9aeaff" if deep else "ffc992"),4.39,29.3)
		if kind=="LabHall":
			for j in range(-19,20,6): roofs.append(p+m.z*j)
			if near_detail:
				for offset in [-14.,.0,14.]:
					var ceiling := OmniLight3D.new()
					ceiling.position = p+m.y*5.36+m.z*offset
					ceiling.light_color = Color("fff3cd")
					ceiling.light_energy = 9.91 if course.tour.is_empty() else 4.65
					ceiling.light_specular = .009
					ceiling.light_size = Quality.highlight_size(quality,2.67)
					ceiling.omni_range = 23.4
					ceiling.omni_attenuation = 1.24
					ceiling.distance_fade_enabled = true
					ceiling.distance_fade_begin = 64.
					ceiling.distance_fade_length = 29.
					add_child(ceiling)
		if kind=="LabPressure" and near_detail:
			for j in 8:
				var theta := TAU*j/8.
				var direction := m.x*cos(theta)+m.z*sin(theta)
				var spot := SpotLight3D.new()
				spot.position = p+direction*32.1-m.y*4.12
				spot.basis = Basis.looking_at(direction-m.y*.64,m.y)
				spot.light_color = Color("c2d5ff")
				spot.light_energy = 20.5
				spot.light_size = Quality.highlight_size(quality,1.48)
				spot.light_specular = .025
				spot.spot_range = 38.4
				spot.spot_angle = 33.
				spot.spot_angle_attenuation = .75
				spot.distance_fade_enabled = true
				spot.distance_fade_begin = 103.
				spot.distance_fade_length = 64.
				add_child(spot)
		if kind=="Exchanger": sources.append(p+m.y*62.)
		if quality>0 and kind in ["SunCore","SolarWallGold","SolarWallBlue","HorizonGate"]:
			var sockets: Array[Vector3] = []
			var colour := Color("44abff")
			var reach := 32.
			var intensity := 10.77
			if kind=="SunCore":
				var count := 8 if split==1 else 4
				for j in count:
					var a := j*TAU/count
					sockets.append(Vector3(25.3*cos(a),8.36,25.3*sin(a)))
				intensity=6.01
				reach=37.
			elif kind=="HorizonGate":
				colour=Color("ffb064")
				sockets.append(Vector3(0.,8.17,-13.7))
				sockets.append(Vector3(0.,8.17,-39.62))
				reach=24.8
				intensity=8.14
			else:
				if kind=="SolarWallGold": colour=Color("ff9f3c")
				sockets.append(Vector3(4.87,-20.47,0.))
				reach=39.16
				intensity=14.32
			for socket in sockets:
				var lamp := OmniLight3D.new()
				lamp.position = p+m*socket
				lamp.light_color = colour
				lamp.light_energy = intensity
				lamp.light_specular = .008 if kind=="SunCore" else .032
				lamp.light_size = Quality.highlight_size(quality,6.17)
				lamp.omni_range = reach
				lamp.omni_attenuation = 1.33 if kind=="SunCore" else .91
				lamp.distance_fade_enabled = true
				lamp.distance_fade_begin = 89.
				lamp.distance_fade_length = 78.
				add_child(lamp)
		if kind in ["Cataract","LavaJet"] and quality>0: eruption(Transform3D(m,p))
		if quality>0 and kind in ["Adit","Refinery","Lampion"] and (kind=="Lampion" or i%36==0):
			var side_lamp := OmniLight3D.new()
			side_lamp.position = p+Vector3.UP*(4.8 if kind=="Adit" else -2.)
			if kind!="Lampion":
				side_lamp.position += m.x*(10.42 if i%72==0 else -10.42)
			side_lamp.light_color = Color("76adff") if kind=="Lampion" else Color("94cdff")
			side_lamp.light_energy = 9.4 if kind=="Lampion" else 7.24
			side_lamp.light_size = Quality.highlight_size(quality,3.18)
			side_lamp.light_specular = .0003
			side_lamp.omni_range = 31.7
			side_lamp.distance_fade_enabled = true
			side_lamp.distance_fade_begin = 64.
			side_lamp.distance_fade_length = 36.
			add_child(side_lamp)
		if kind=="Lift":
			var gondola := MeshInstance3D.new()
			gondola.mesh = shape
			gondola.material_override = material
			Quality.visibility(gondola,Quality.landscape_range(quality,1070.,false),331.)
			spans.append(Transform3D(m,p))
			cabins.append(gondola)
			add_child(gondola)
			place_cabin(cabins.size()-1)
			continue
		if kind in ANIM:
			var rotor := MeshInstance3D.new()
			rotor.mesh = shape
			rotor.material_override = material
			rotor.transform = Transform3D(m,p)
			var animated_limit := 545.
			if kind=="Cogwheel": rotor.set_meta("cog",true)
			if kind in ["Wheel","Spindle"]:
				hubs.append(rotor)
				animated_limit = 1450.
			else: rotors.append(rotor)
			Quality.visibility(rotor,Quality.landscape_range(quality,animated_limit,false),.26*animated_limit)
			add_child(rotor)
			continue
		var cell := Vector2i(floori(p.x/width),floori(p.z/width))
		if not cells.has(cell): cells[cell] = []
		cells[cell].append(Transform3D(m,p))
	for cell in cells:
		var list: Array = cells[cell]
		var meshes := footed_batch(kind,shape,list)
		var batch := MultiMeshInstance3D.new()
		if fig:
			var bounds: AABB = (list[0] as Transform3D) * fig_box
			for part: Transform3D in list:
				bounds = bounds.merge(part * fig_box)
			batch.custom_aabb = bounds.grow(.7)
		batch.name = kind
		batch.multimesh = meshes
		batch.material_override = material
		# Fade entire cells well outside the driving corridor. Include the
		# radius so a close tree cannot disappear with a distant neighbour.
		var footprint := batch.custom_aabb.size if fig else meshes.get_aabb().size
		var radius_xz := .5*Vector2(footprint.x,footprint.z).length()
		var reach := minf(Quality.horizon(quality)*.98,limit+minf(radius_xz,width*.73))
		Quality.visibility(batch,reach,clampf(reach*.238,99.,503.))
		batch.lod_bias = 2. if guidance else (.61 if small else .88)*[.57,.79,1.][far_detail]
		# The reference form is one metre across. A distant cliff can be
		# hundreds of times taller inside a MultiMesh with identity scale.
		if kind in ROCKS or kind.begins_with("Meteor"):
			var radius := 0.
			for part: Transform3D in list: radius = maxf(radius,part.basis.get_scale().length())
			batch.lod_bias = clampf(radius*[.047,.08,.124][far_detail],1.,42.)
		if kind in ["Vision","Colossus","Skull","SignalTiles","SkyDragon","ScanBeam"]: batch.lod_bias = 3.
		if not casts_shadow(kind,small,medium):
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if sky_garden: batch.lod_bias*=[1.65,2.26,2.79,3.02][Quality.option("lod",quality)-1]
		leaf_shadows(batch)
		sightline.register(batch,list,shader_list)
		add_child(batch)


# (half width, half depth, lowest edge of masonry, rim cut). Only the
# bottom two rows move. Cap stones, trim and bronze stay at their pivots.
const FOOTINGS := {
	"Guardian":Vector4(11.44,14.24,-1.54,-1.32),
	"Sphinx":Vector4(17.,41.,-.8,-.4),
	"Obelisk":Vector4(4.7,4.7,-12.,-11.),
	"Jackal":Vector4(11.,10.,-84.,-79.),
	"Hypostyle":Vector4(13.3,14.8,-33.,-32.)
}


func footing(t: Transform3D,base: Vector4) -> float:
	var p:=t.origin
	var span:=t.basis.x.abs()*base.x+t.basis.z.abs()*base.y
	var uv:=Vector2(p.x,p.z)-terrain_edge
	var half:=Vector2(span.x,span.z)
	var step:=terrain_step*stride
	var left:=Vector2i(((uv-half)/step).floor())*stride
	var right:=Vector2i(((uv+half)/step).ceil())*stride
	# All triangles below the plinth interpolate grid heights. Bury
	# the lower bevel past their minimum, even in the coarse grid.
	var bottom:=INF
	for z in range(maxi(0,left.y),mini(tile_count,right.y+1),stride):
		var row:=z*tile_count
		for x in range(maxi(0,left.x),mini(tile_count,right.x+1),stride):
			bottom=minf(bottom,heights[row+x])
	return maxf(.0,(p.y-bottom+.73)/t.basis.y.length()+base.z)


func footed_batch(kind: String,shape: Mesh,parts: Array) -> MultiMesh:
	if not FOOTINGS.has(kind) or heights.is_empty():return make_batch(kind,shape,parts)
	var base:Vector4=FOOTINGS[kind]
	var sockets:=PackedColorArray()
	var bounds:=AABB()
	var lowest:=0.
	for t:Transform3D in parts:
		var depth:=footing(t,base)
		sockets.append(Color(depth,base.w,0.,1.))
		lowest=maxf(lowest,depth)
		var box:=shape.get_aabb()
		box.position.y-=depth
		box.size.y+=depth
		bounds=bounds.merge(t*box) if bounds.has_surface() else t*box
	if lowest<=0.:return make_batch(kind,shape,parts)
	var result:=make_batch(kind,shape,parts,sockets)
	result.custom_aabb=bounds
	return result


func make_batch(_kind: String, shape: Mesh, parts: Array, sockets := PackedColorArray()) -> MultiMesh:
	var meshes := MultiMesh.new()
	meshes.transform_format = MultiMesh.TRANSFORM_3D
	meshes.mesh = shape
	meshes.use_custom_data = not sockets.is_empty()
	meshes.instance_count = parts.size()
	if meshes.use_custom_data:
		assert(sockets.size()==parts.size())
		for j in parts.size(): meshes.set_instance_custom_data(j,sockets[j])
	for j in parts.size(): meshes.set_instance_transform(j,parts[j])
	return meshes


func terrain_bounds(x: int,z: int,block: int,half: float) -> AABB:
	# The vertex shader displaces a flat patch using the height map.
	# Its bounds include the last row shared by the neighbouring patch.
	# This also covers the deep canyon under the Frostfall Rim glacier.
	var low := INF
	var high := -INF
	for row in range(z,mini(z+block+1,tile_count),stride):
		var start := row*tile_count+x
		for i in range(start,start+mini(block+1,tile_count-x),stride):
			low = minf(low,heights[i])
			high = maxf(high,heights[i])
	return AABB(Vector3(-half,low,-half),Vector3(half*2.,high-low,half*2.)).grow(.05)


func ground(info: Dictionary,bytes: PackedByteArray,shade: PackedByteArray,zones: PackedByteArray) -> void:
	var size := int(info.size)
	var step := float(info.step)
	var corner := Vector2(info.origin[0],info.origin[1])
	var im := Image.create_from_data(size,size,false,Image.FORMAT_RF,bytes)
	relief = ImageTexture.create_from_image(im)
	var mat := ShaderMaterial.new()
	mat.shader = bedrock
	configure(mat)
	mat.set_shader_parameter("terrain",true)
	if info.has("spring"):
		var lake: Array = info.spring
		mat.set_shader_parameter("lake_centre",Vector4(lake[0],lake[1],lake[2],lake[7]))
		mat.set_shader_parameter("lake_chart",Vector4(lake[3],lake[4],1./float(lake[5]),1./float(lake[6])))
	if wetland: wetland.cover(self,mat)
	if course.id in [6,14]: surfaces.forest_floor(mat)
	if course.id in [7,12]: surfaces.bind_to(mat,"cast","aerial_beach_01")
	var shadow_map: Texture2D
	if shade.size():
		var width := int(info.occlusion)
		var sky_view := Image.create_from_data(width,width,false,Image.FORMAT_R8,shade)
		sky_view.generate_mipmaps()
		shadow_map = ImageTexture.create_from_image(sky_view)
	var deposits: Texture2D
	if not zones.is_empty():
		var surface_map := Image.create_from_data(size,size,false,Image.FORMAT_RGBA8,zones)
		surface_map.generate_mipmaps()
		deposits=ImageTexture.create_from_image(surface_map)
	for surface: ShaderMaterial in [mat,groups.get(0),groups.get(8),groups.get("rock")]:
		if not surface: continue
		surface.set_shader_parameter("relief",relief)
		surface.set_shader_parameter("relief_corner",corner)
		surface.set_shader_parameter("cell_size",step)
		surface.set_shader_parameter("terrain_stride",float(stride))
		if deposits and surface.shader==bedrock:
			surface.set_shader_parameter("deposits",deposits)
			surface.set_shader_parameter("toured_surface",true)
		if shadow_map:
			surface.set_shader_parameter("sky_view",shadow_map)
			surface.set_shader_parameter("patch_span",step*(size-1))
	var block := 64
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*(block*step)
	plane.subdivide_width = block-1 if near_detail else block/2-1
	plane.subdivide_depth = plane.subdivide_width
	plane.material = mat
	for j in range(0,size-1,block):
		for k in range(0,size-1,block):
			var region := MeshInstance3D.new()
			var half := step*block*.5
			region.mesh = plane
			region.position = Vector3(corner.x+j*step+half,0,corner.y+k*step+half)
			region.custom_aabb = terrain_bounds(j,k,block,half)
			if shadow_tier<=2: region.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(region)


const WATER_SPAN := 4096.
func water_cells() -> int:
	return 181 if near_detail else 97


func water_grid() -> Vector3:
	var center := course.bounds.get_center()
	return Vector3(center.x-WATER_SPAN*.5,center.z-WATER_SPAN*.5,WATER_SPAN/water_cells())


func rock_bridge(data:Array) -> void:
	var shape:=load("res://assets/Specimens/red-sandstone-arch-stone.res") as ArrayMesh
	var m:=Basis(Vector3(data[0],data[1],data[2]),Vector3(data[3],data[4],data[5]),Vector3(data[6],data[7],data[8]))
	var span:=MeshInstance3D.new()
	span.name="SandstoneArch"
	span.transform=Transform3D(m,Vector3(data[9],data[10],data[11]))
	span.mesh=shape
	span.material_override=Specimens.finish(self,shape,Specimens.TYPES.SandTable)
	span.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	span.lod_bias=[.83,1.22,1.61][far_detail]
	add_child(span)


func bind_relief(mat:ShaderMaterial) -> void:
	mat.set_shader_parameter("fields",FIELDS)
	mat.set_shader_parameter("bathymetry",relief)
	mat.set_shader_parameter("terrain_origin",terrain_edge)
	mat.set_shader_parameter("interval",terrain_step)
	mat.set_shader_parameter("pitch",stride)


func spring(row:Array) -> void:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://world/spring.gdshader")
	bind_relief(mat)
	var tints:={"s03":"087e92","s05":"127f79","s04":"067baf","s07":"096780",
		"e03":"075a6d","e05":"073866","e06":"254381"}
	var frozen:=course.id in [9,13]
	if wetland: wetland.bind(mat)
	mat.set_shader_parameter("frozen",frozen)
	mat.set_shader_parameter("deep_tint",Color(tints[Course.ALL_KEYS[course.track_id]]))
	if DisplayServer.get_name()!="headless":
		var bed:="snow_field_aerial" if frozen else "aerial_sand"
		mat.set_shader_parameter("soil_scan",Quality.texture("res://assets/surfaces/"+bed+"/albedo.jpg",quality))
		if frozen:
			var dir := "res://assets/Specimens/ice-"
			mat.set_shader_parameter("lake_ice",Quality.texture(dir+"color.png",quality))
			mat.set_shader_parameter("lake_cracks",Quality.texture(dir+"normal.png",quality))
			mat.set_shader_parameter("lake_orm",Quality.texture(dir+"orm.png",quality))
	shader_list.append(mat)
	var ahead:=Vector3(row[3],0.,row[4])
	var pool:=MeshInstance3D.new()
	var surface:=PlaneMesh.new()
	surface.size=Vector2(row[5],row[6])*float(row[7])*2.
	if not frozen:
		surface.subdivide_width=39 if near_detail else 23
		surface.subdivide_depth=51 if near_detail else 29
	pool.name="Spring"
	pool.mesh=surface
	pool.material_override=mat
	pool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.extra_cull_margin=.48
	pool.transform=Transform3D(Basis(Vector3.UP.cross(ahead),Vector3.UP,ahead),Vector3(row[0],row[1],row[2]))
	if wetland:wetland.follow(pool.transform,surface)
	add_child(pool)


func water(h: float) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = LIQUID
	mat.set_shader_parameter("classic_site",course.tour.is_empty())
	if course.id==10: surfaces.volcanic(mat,true)
	mat.set_shader_parameter("fields",FIELDS)
	mat.set_shader_parameter("fracture",ICE)
	mat.set_shader_parameter("sector",course.id)
	shader_list.append(mat)
	if hull:
		hull.tide(mat)
	elif course.id in [7,12]:
		# The water sheet has a real opening at each diving tunnel. The
		# horizontal section of a slanted cylinder is an ellipse.
		var holes := PackedVector4Array()
		for road in course.roads:
			for i in range(1,road.count):
				var a := road.frames[i-1]
				var b := road.frames[i]
				var first := a.origin+a.basis.y*1.35
				var last := b.origin+b.basis.y*1.35
				if (first.y>=h)==(last.y>=h): continue
				var p := first.lerp(last,clampf((h-first.y)/(last.y-first.y),0.,1.))
				var axis := Vector2(a.basis.z.x,a.basis.z.z).limit_length(.974)
				holes.append(Vector4(p.x,p.z,axis.x,axis.y))
		assert(holes.size()<=16)
		mat.set_shader_parameter("mouths",holes.size())
		holes.resize(16)
		mat.set_shader_parameter("openings",holes)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*WATER_SPAN
	plane.subdivide_width = water_cells()-1
	plane.subdivide_depth = plane.subdivide_width
	plane.material = mat
	var region := MeshInstance3D.new()
	region.mesh = plane
	region.position = course.bounds.get_center()
	region.position.y = h
	if course.id==6: region.extra_cull_margin = 184.
	region.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(region)


func tunnel(e: Course.Road,first: int,last: int,mode: int) -> void:
	var glazed := mode in [1,3,5]
	for k in range(first,last+1,maxi(1,roundi(10.*(e.count-1)/e.length))):
		roofs.append(e.frames[k].origin)
	var vortex := mode==5 and course.track_id==12 and (e.id==0 or e.id==1 or (e.id==2 and first==0))
	var key := 105 if vortex else mode
	if not tube_materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = WINDOW if glazed else TUBE
		if mode==14:
			surfaces.bind_to(mat,"cast","blue_metal_plate")
		elif mode in [0,2,6,7]:
			surfaces.architecture(mat,course.id,0)
		if mode in [0,2] and DisplayServer.get_name()!="headless":
			mat.set_shader_parameter("skin",Quality.texture("res://assets/Scenery/Detail/PortSkin.png",quality))
			mat.set_shader_parameter("profile",Quality.texture("res://assets/Scenery/Detail/PortProfile.png",quality))
		if mode==5:
			mat.shader = preload("res://world/pressure.gdshader")
			mat.set_shader_parameter("current",vortex)
			# Draw the pressure hull before any transparent road top.
			mat.render_priority = -6
		mat.set_shader_parameter("fields",FIELDS)
		mat.set_shader_parameter("strata",STRATA)
		mat.set_shader_parameter("fracture",ICE)
		mat.set_shader_parameter("mode",mode)
		shader_list.append(mat)
		mat.set_shader_parameter("band",Color(Roads.RAIL[course.id]))
		tube_materials[key] = mat
	var ribs := 32 if mode in [1,3,5] else (14 if mode in [2,6,7] else 20)
	if mode==10: ribs = 12
	if mode in [11,12,13,16]: ribs = 8
	if mode==14: ribs = 32
	if mode==15: ribs = 12
	var shell := Roads.Buffer.new()
	var offset := e.frames[(first+last)/2].origin
	for j in range(first,last+1):
		var t := e.frames[j]
		for k in ribs+1:
			var angle := (float(k)/ribs-.5)*TAU
			if mode in [11,12,13,16]: angle += PI/8.
			var out := t.basis.x*sin(angle)+t.basis.y*cos(angle)
			var tangent := t.basis.x*cos(angle)-t.basis.y*sin(angle)
			var r := 15.6 if mode!=3 else 21.
			if mode==4 or mode==7: r += .65*sin(j*.36+angle*7.)+.6*sin(3.*angle+j*.118)
			var p := t.origin-offset+t.basis.y*1.35+out*r
			if mode in [11,12,13,16]:
				# Same inner envelope as the clearance check in Art/clearance.py.
				var span := 21.6 if mode==12 else 14.8
				p = t.origin-offset+t.basis.y*(1.35+cos(angle)*9.61)+t.basis.x*sin(angle)*span
				tangent = (t.basis.x*cos(angle)*span-t.basis.y*sin(angle)*9.61).normalized()
				out = (t.basis.x*sin(angle)/span+t.basis.y*cos(angle)/9.61).normalized()
			if mode in [10,15]:
				var station_point: Vector2 = VENTILATOR[mini(k,ribs-k)] if mode==10 else SIGNAL[mini(k,ribs-k)]
				if k<6: station_point.x *= -1.
				p = t.origin-offset+t.basis.y*station_point.y+t.basis.x*station_point.x
			var length_m := e.length/(e.count-1.)
			shell.point(p,-out,tangent,Vector2(angle*14.324,(j-first)*length_m),Vector2((last-j)*length_m,0.),Color.WHITE)
	shell.strip(0,ribs+1,last-first+1,true)
	var mesh := ArrayMesh.new()
	shell.apply(mesh,tube_materials[key])
	var tube := MeshInstance3D.new()
	tube.mesh = mesh
	tube.position = offset
	tube.name = "Tube_"+str(e.id)+"_"+str(first)
	tube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if glazed else GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(tube)
	if not near_detail or glazed: return
	for j in range(first+5,last,16 if mode>=11 else 26):
		var lamp := OmniLight3D.new()
		lamp.position = e.frames[j]*Vector3(0,7.,0.)
		lamp.light_color = Color("ffa657") if mode in [4,6] else Color("84cfff")
		lamp.light_energy = 9.05 if mode>=11 else 5.84
		if mode>=11: lamp.light_color = Color("ddecff" if mode!=14 else "72d6ff")
		if mode==10:
			lamp.position -= e.frames[j].basis.y*1.
			lamp.light_energy = 4.93
			lamp.light_color = Color("38e8e4")
		if mode==15:
			lamp.position -= e.frames[j].basis.y*2.
			lamp.light_color = Color("429bff")
		lamp.light_size = Quality.highlight_size(quality,.48 if course.id in [9,13] else 2.45)
		lamp.light_specular = .0018 if course.id in [9,13] else .0032
		lamp.omni_range = 31.
		lamp.omni_attenuation = 1.1
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 57.
		lamp.distance_fade_length = 29.
		add_child(lamp)


func eruption(base: Transform3D) -> void:
	var light := OmniLight3D.new()
	light.position = base * Vector3(0.,13.,5.)
	light.light_color = Color("ff6a1a")
	light.light_energy = 12.
	light.light_size = Quality.highlight_size(quality,6.)
	light.light_specular = .059
	light.omni_range = 52.
	light.omni_attenuation = 1.29
	light.distance_fade_enabled = true
	light.distance_fade_begin = 139.
	light.distance_fade_length = 52.
	add_child(light)
	var spring := MultiMeshInstance3D.new()
	var particles := MultiMesh.new()
	particles.transform_format = MultiMesh.TRANSFORM_3D
	particles.use_custom_data = true
	particles.mesh = QuadMesh.new()
	particles.instance_count = 64 if split>2 or quality==1 else 153
	for j in particles.instance_count:
		var a := fposmod(j*.381966,1.)
		var b := fposmod(j*.732051,1.)
		var c := fposmod(j*.236068,1.)
		particles.set_instance_transform(j, Transform3D(Basis.IDENTITY, Vector3((c-.5)*12.,.5,b*2.9)))
		particles.set_instance_custom_data(j,Color(a,b,c,1.))
	particles.custom_aabb = AABB(Vector3(-24.,-12.,-19.),Vector3(48.,58.,43.))
	var dust := ShaderMaterial.new()
	dust.shader = preload("res://world/fumarole.gdshader")
	dust.set_shader_parameter("fields",FIELDS)
	shader_list.append(dust)
	spring.multimesh = particles
	spring.material_override = dust
	spring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Quality.visibility(spring,Quality.landscape_range(quality,366.,false),138.)
	spring.transform = base
	add_child(spring)


func haze() -> void:
	var cloud := course.id in [1,3,5,6,9,10,13,14]
	if not cloud and sources.is_empty(): return
	mist_material = ShaderMaterial.new()
	mist_material.shader = preload("res://race/mist.gdshader")
	mist_material.set_shader_parameter("fields",FIELDS)
	mist_material.set_shader_parameter("cloudbank",cloud)
	# In the sky cities these cards are far below the racing surface.
	# Keep them behind the volumes, including when a tower occludes one.
	if course.id in [1,3]: mist_material.render_priority = -22
	if course.id in [5,6,9,10,13,14]:
		mist_material.set_shader_parameter("vapor_color",Color("c2d2d7") if course.id==10 else Color("96adbc"))
		mist_material.set_shader_parameter("opacity",.234 if course.id!=10 else .268)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(286.,121.) if cloud else Vector2(74.,101.)
	sheet.material = mist_material
	if cloud:
		var air := course.id in [1,3]
		for i in 35:
			var p := course.base_frame(course.length_m*i/35.)
			var altura := -130.+76.*sin(i*4.2) if air else -47.+24.*sin(i*8.46)
			sources.append(p.origin+Vector3(sin(4.7*i)*138.,altura,cos(2.6*i)*118.))
	for p in sources:
		var fog := MeshInstance3D.new()
		fog.mesh = sheet
		fog.position = p
		fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fog.extra_cull_margin = sheet.size.x*.54
		Quality.visibility(fog,Quality.landscape_range(quality,685.,false),193.)
		add_child(fog)


func place_cabin(i: int) -> void:
	var line := spans[i]
	var swing := clock*.083 + (i/2)*1.79
	var t := sin(swing)*.91
	var point := line.origin + line.basis.z.normalized()*(116.*t)
	# Cable equation and wheel centre are shared with Art/polar.py.
	point.y += 10.*t*t-13.*line.basis.y.length()
	cabins[i].transform = Transform3D(line.basis,point)


func advance(dt: float) -> void:
	clock += dt
	if pelagic: pelagic.advance(clock)
	for guest in visitors: guest.follow_current(clock)
	for flight in flights: flight.move_to_time(clock)
	for m in shader_list: m.set_shader_parameter("wind",clock)
	if mist_material: mist_material.set_shader_parameter("wind",clock)
	for i in cabins.size(): place_cabin(i)
	for i in rotors.size():
		var rate := .296 if rotors[i].has_meta("cog") else (1.64 if i%2 else 1.93)
		rotors[i].rotate_object_local(Vector3.BACK,dt*(rate if i%2 else -rate))
	for i in hubs.size():
		hubs[i].rotate_object_local(Vector3.UP,dt*(.068 if i%2 else -.057))
