extends RefCounted
## A stage owns the material cache. There are deliberately no texture preloads
## here. The next circuit can reclaim the entire previous biome, including mips.
const Quality = preload("res://core/quality.gd")
const Course = preload("res://race/course.gd")
var level := 2
const PATH := "res://assets/surfaces/"
const CHANNELS := ["albedo", "normal", "arm"]
# Painting rules and equipment for the other fourteen circuits can be
# eliminated before the pipeline is built. Only retain shader programs
# across races. Texture sets and the light field belong to the stage.
static var coatings: Dictionary = {}
const ROAD_INPUTS := ["wear","fields","frost_lines","resin","lamp","stripe","wetness",
	"grid_line","gallery_entry","gallery_span","gallery_count"]
# Tile span in track metres, mean linear luminance, relief and local contrast.
# The large aerial captures and tiny samples need different projection scales.
const TILE := {
	"marble_cliff_04": Vector4(38., .414, .72, .92),
	"red_laterite_soil_stones": Vector4(6.6, .066, .69, .78),
	"aerial_rocks_02": Vector4(58., .128, .95, .88),
	"forest_leaves_02": Vector4(7., .194, .52, .69),
	"rock_pitted_mossy": Vector4(16., .378, .72, .95),
	"forest_ground_06": Vector4(6.6, .066, .67, .93),
	"coast_land_rocks_01": Vector4(32., .066, 1.03, .87),
	"coral_gravel": Vector4(7.7, .196, .91, .71),
	"rock_06": Vector4(34., .155, 1.21, .94),
	"aerial_sand": Vector4(19.2, .279, .58, .69),
	"aerial_beach_01": Vector4(30., .244, 1.08, .96),
	"marble_cliff_05": Vector4(31., .275, 1.31, .96),
	"snow_02": Vector4(6.4, .38, .79, 1.17),
	"dark_rock_02": Vector4(17., .036, 1.14, 1.12),
	"burned_ground_01": Vector4(7.3, .121, .97, .87),
	"sandstone_cracks": Vector4(16., .407, 1.23, 1.12),
	"seaside_rock": Vector4(19.4, .055, 1.15, 1.03),
	"coral_ground_02": Vector4(7.1, .236, .67, .71),
	"rock_face_03": Vector4(18.9, .159, .98, 1.05),
	"snow_field_aerial": Vector4(56., .265, .89, .45),
	"mossy_rock": Vector4(19.7, .155, 1.31, .94),
	"forest_ground_05": Vector4(5.5, .065, .93, .93),
	"moon_01": Vector4(13., .187, 1.17, 1.27),
	"blue_metal_plate": Vector4(5.2, .045, 1.21, .71),
	"concrete_wall_004": Vector4(6., .17, .81, 1.24),
	"sandstone_blocks_04": Vector4(10.3, .406, 1.31, 1.07),
	"metal_plate_02": Vector4(4.7, .071, 1.03, .56),
	"asphalt_track": Vector4(3.2, .0143, .52, .35),
	"painted_concrete_02": Vector4(6.1, .087, .53, .88),
	"chinese_cedar_bark": Vector4(3.3, .059, 1.11, 1.),
	"bark_brown_02": Vector4(5.4, .095, 1.18, 1.),
	"hinoki_planks": Vector4(14.625, .211, 1.24, 1.),
	"palm_tree_bark": Vector4(2.2, .299, 2.06, 1.),
}
const RELIEF := {
	0:["marble_cliff_04","red_laterite_soil_stones"],
	5:["aerial_rocks_02","forest_leaves_02"],
	6:["rock_pitted_mossy","forest_ground_06"],
	7:["coast_land_rocks_01","coral_gravel"],
	8:["rock_06","aerial_sand"],
	9:["marble_cliff_05","snow_02"],
	10:["dark_rock_02","burned_ground_01"],
	11:["sandstone_cracks","aerial_sand"],
	12:["seaside_rock","coral_ground_02"],
	13:["rock_face_03","snow_field_aerial"],
	14:["mossy_rock","forest_ground_05"]
}

var active := {}


func bind_to(material: ShaderMaterial, role: String, key: String) -> void:
	var shape: Vector4 = TILE[key]
	material.set_shader_parameter(role+"_tile", Vector4(1./shape.x,1./shape.y,shape.z,shape.w))
	# CLI physics tests never draw and have no graphics context.
	if DisplayServer.get_name()=="headless": return
	if not active.has(key):
		var maps: Array[Texture2D] = []
		for suffix: String in CHANNELS:
			maps.append(Quality.texture(PATH + key + "/" + suffix + ".jpg",level))
		active[key] = maps
	for i in CHANNELS.size():
		material.set_shader_parameter(role+"_"+CHANNELS[i], active[key][i])


const MOSS := "res://assets/Scenery/Detail/Moss003_4K-JPG_"
const PLATES := "res://assets/Scenery/Detail/MetalPlates015B_2K-JPG_"
const FLOW := "res://assets/Scenery/Detail/Lava001_4K-JPG_"
const FRACTURE := "res://assets/data/om2-joints.vap"
var joints: ImageTexture3D


static func read_joints(tier: int) -> ImageTexture3D:
	var file := FileAccess.open(FRACTURE,FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii()!="WRJ1": return null
	var bytes := 16+96*96*96+144*144*144+192*192*192
	if file.get_length()!=bytes or tier<1 or tier>3: return null
	for index in range(1,4):
		var span := 48*(1+index)
		if file.get_32()!=span: return null
		if tier!=index:
			file.seek(file.get_position()+span*span*span)
			continue
		var layers: Array[Image] = []
		for z in span:
			layers.append(Image.create_from_data(span,span,false,Image.FORMAT_R8,file.get_buffer(span*span)))
		var volume := ImageTexture3D.new()
		if volume.create(Image.FORMAT_R8,span,span,span,false,layers)==OK: return volume
		break
	return null


const SAWN := "res://assets/Scenery/Detail/LogRings_"


func mill(material: ShaderMaterial, kind: int) -> void:
	material.set_shader_parameter("assembly",kind)
	if kind==1:
		growth(material)
		if DisplayServer.get_name()=="headless": return
		for role: String in ["rings","rings_normal","rings_roughness"]:
			var file: String={"rings":"Diffuse","rings_normal":"Normal","rings_roughness":"Roughness"}[role]
			material.set_shader_parameter(role,Quality.texture(SAWN+file+".jpg",level))
	else:
		bind_to(material,"steel","blue_metal_plate")
		if kind==0: bind_to(material,"board","hinoki_planks")


func observation_deck(material: ShaderMaterial) -> void:
	bind_to(material,"cast","blue_metal_plate")
	if DisplayServer.get_name()=="headless": return
	material.set_shader_parameter("vent",Quality.texture(PLATES+"Color.jpg",level))
	material.set_shader_parameter("vent_normal",Quality.texture(PLATES+"NormalGL.jpg",level))
	material.set_shader_parameter("vent_roughness",Quality.texture(PLATES+"Roughness.jpg",level))


func volcanic(material: ShaderMaterial,liquid := false) -> void:
	if DisplayServer.get_name()=="headless": return
	material.set_shader_parameter("embers",Quality.texture(FLOW+"Emission.jpg",level))
	if liquid:
		material.set_shader_parameter("crust_normal",Quality.texture(FLOW+"NormalGL.jpg",level))
		return
	if not joints: joints=read_joints(mini(3,Quality.option("textures",level)))
	if not joints: push_error("Could not read the lava joint field")
	material.set_shader_parameter("joints",joints)


func rainforest(material: ShaderMaterial, id: int) -> void:
	material.set_shader_parameter("sector",id)
	bind_to(material,"face",RELIEF[id][0])
	moss(material)


func moss(material: ShaderMaterial) -> void:
	if DisplayServer.get_name()=="headless": return
	material.set_shader_parameter("carpet",Quality.texture(MOSS+"Color.jpg",level))
	material.set_shader_parameter("carpet_normal",Quality.texture(MOSS+"NormalGL.jpg",level))


func cliff(material: ShaderMaterial, id: int) -> void:
	if not RELIEF.has(id): return
	bind_to(material, "face", RELIEF[id][0])
	bind_to(material, "soil", RELIEF[id][1])


func forest_floor(material: ShaderMaterial) -> void:
	bind_to(material,"cast","forest_leaves_02")
	moss(material)


func growth(material: ShaderMaterial) -> void:
	material.set_shader_parameter("old_growth",true)
	bind_to(material,"fig","bark_brown_02")


const CROWN := "res://assets/Scenery/Detail/Crown.png"
const CROWN_LIGHT := "res://assets/Scenery/Detail/CrownLight.png"
const FROND := "res://assets/Scenery/Detail/Frond.png"
const FROND_LIGHT := "res://assets/Scenery/Detail/FrondLight.png"
const PALM := "res://assets/Scenery/Detail/PalmLeaf.png"
const PALM_LIGHT := "res://assets/Scenery/Detail/PalmLeafLight.png"
const Miniature = preload("res://world/miniature.gd")
const IVY := "res://assets/Scenery/Detail/LeafSet017_4K-JPG_"
const POLYPORE := "res://assets/Scenery/Detail/Polypore.png"
const BLADES := {
	0:"anthurium_botany_01",
	4:"anthurium_botany_01", 5:"quiver_tree_01_leaf", 6:"calathea_orbifolia_01",
	7:"anthurium_botany_01", 8:"anthurium_botany_01"
}


func blade(material: ShaderMaterial,role: String,key: String) -> void:
	var source := Miniature.maps(key)
	material.set_shader_parameter(role,Quality.texture(source.pigment,level))
	material.set_shader_parameter(role+"_normal",Quality.texture(source.relief_map,level))


func petals(material: ShaderMaterial) -> void:
	var folder := "res://assets/Scenery/Detail/"
	material.set_shader_parameter("petal",Quality.texture(folder+"Petal.png",level))
	material.set_shader_parameter("petal_normal",Quality.texture(folder+"PetalVein.png",level))


func stalks(material: ShaderMaterial) -> void:
	var folder := "res://assets/Scenery/Detail/"
	material.set_shader_parameter("stipe",Quality.texture(folder+"Stipe.png",level))
	material.set_shader_parameter("stipe_normal",Quality.texture(folder+"StipeGrain.png",level))


func pollen(material: ShaderMaterial) -> void:
	var folder := "res://assets/Scenery/Detail/"
	material.set_shader_parameter("pollen",Quality.texture(folder+"Pollen.png",level))
	material.set_shader_parameter("grain_normal",Quality.texture(folder+"PollenGrain.png",level))


func climber(material: ShaderMaterial, prefix: String) -> void:
	material.set_shader_parameter("ivy_color" if prefix=="ivy" else prefix,Quality.texture(IVY+"Color.jpg",level))
	material.set_shader_parameter(prefix+"_normal",Quality.texture(IVY+"NormalGL.jpg",level))
	material.set_shader_parameter(prefix+"_roughness",Quality.texture(IVY+"Roughness.jpg",level))


func grove(material: ShaderMaterial, form: int) -> void:
	material.set_shader_parameter("form",form)
	if form==0:
		growth(material)
		forest_floor(material)
	if DisplayServer.get_name()=="headless": return
	# Single blades on opaque, curved geometry sample the same source maps
	# as the smaller CC0 specimens. Do not duplicate them in the PCK.
	if BLADES.has(form): blade(material,"leaf",BLADES[form])
	if form==2:
		climber(material,"leaf")
		stalks(material)
	if form==3: material.set_shader_parameter("polypore",Quality.texture(POLYPORE,level))
	if form in [4,8]:
		petals(material)
		pollen(material)


# Detail models use the same material budget as the existing kit.
# Keep the accent off driving guides, safety walls and pickup colours.
const TOUR_COLOURS := {
	"pearl":"b4ddff","aqua":"2fe5e6","rose":"ed65a0","cobalt":"3166ef",
	"amber":"ff9a24","lilac":"b997ff","coral":"f55634","indigo":"6651e5",
	"blue":"399cf7","jade":"2fcaa4","cyan":"43e2ff","copper":"d36522",
	"gold":"ffbc3d","lime":"bacb35"
}


func tour_finish(material: ShaderMaterial,id: int,palette: String) -> void:
	var colour := Color(String(TOUR_COLOURS[palette]))
	material.set_shader_parameter("enamel",colour)
	var skin: String = {
		0:"blue_metal_plate",1:"metal_plate_02",2:"blue_metal_plate",3:"metal_plate_02",
		4:"blue_metal_plate",5:"metal_plate_02",6:"hinoki_planks",7:"blue_metal_plate",
		8:"sandstone_blocks_04",9:"painted_concrete_02",10:"metal_plate_02",
		11:"sandstone_blocks_04",12:"blue_metal_plate",13:"painted_concrete_02",
		14:"hinoki_planks"
	}[id]
	bind_to(material,"cast",skin)


func architecture(material: ShaderMaterial, id: int, motion: int) -> void:
	if motion==67:
		bind_to(material, "cast", "concrete_wall_004")
		return
	if motion==66:
		bind_to(material, "cast", "blue_metal_plate")
		return
	if motion==64:
		bind_to(material, "cast", RELIEF[id][1] if id in [6,14] else "forest_leaves_02")
		return
	if motion in [13,61]:
		bind_to(material, "cast", "moon_01")
		return
	if id in [8,11]:
		bind_to(material, "cast", "sandstone_blocks_04")
	elif id in [1,3,5,6,9,10,13,14]:
		bind_to(material, "cast", "concrete_wall_004")
	else:
		bind_to(material, "cast", "blue_metal_plate")


static func coating(id: int, transparent: bool) -> Shader:
	var key := 2*id+int(transparent)
	if not coatings.has(key):
		# File-backed variants are compiled into the export. This avoids
		# compiling the full set of road materials in the first lap.
		var suffix := "_glass" if transparent else ""
		coatings[key] = load("res://world/coatings/%s%s.gdshader"%[Course.KEYS[id],suffix])
	return coatings[key]


static func specialize(mat: ShaderMaterial, id: int, transparent: bool) -> void:
	if DisplayServer.get_name()=="headless": return
	var inputs := {}
	for name: String in ROAD_INPUTS:
		var value: Variant = mat.get_shader_parameter(name)
		if value != null: inputs[name] = value
	mat.shader = coating(id,transparent)
	for name: String in inputs: mat.set_shader_parameter(name,inputs[name])


func roadway(deck: Node3D, id: int) -> void:
	specialize(deck.surface,id,false)
	if deck.glass and id not in [9,13]: specialize(deck.glass,id,true)
	var aggregate := "asphalt_track" if id in [5,6,8,10,11,14] else "painted_concrete_02"
	bind_to(deck.surface, "bed", aggregate)
	if id in [6,12,14] and DisplayServer.get_name()!="headless":
		var base := "res://assets/Scenery/Detail/"+("Quay" if id==12 else "Mill")
		deck.surface.set_shader_parameter("plate_enamel",Quality.texture(base+"Enamel.png",level))
		deck.surface.set_shader_parameter("plate_stamp",Quality.texture(base+"Stamp.png",level))
	if id in [9,13] and DisplayServer.get_name()!="headless":
		# The mill channels are unused on polar tracks. Reuse those
		# samplers for the existing CC0 lake scan at the selected LOD.
		var polar_dir := "res://assets/Specimens/ice-"
		deck.surface.set_shader_parameter("plate_enamel",Quality.texture(polar_dir+"color.png",level))
		deck.surface.set_shader_parameter("plate_stamp",Quality.texture(polar_dir+"normal.png",level))
	if deck.glass: bind_to(deck.glass, "bed", aggregate)
	bind_to(deck.rail, "trim", "metal_plate_02")
