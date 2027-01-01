extends RefCounted
## Surface sets shared by the plants, mineral specimens and industrial props.
## Each stage loads only the sets it actually uses. The same meshes and
## materials serve all cameras, including the shadow pass.
const Quality = preload("res://core/quality.gd")
const SHADER = preload("res://world/miniature.gdshader")
const PETAL = preload("res://world/petal.gdshader")
const ROOT := "res://assets/miniatures/"
const SPRAYS := "res://assets/Scenery/Detail/FirBranches.png"
const FINISH := {
	"fern_02":1,"anthurium_botany_01":1,"calathea_orbifolia_01":1,"flower_gazania":2,
	"rock_moss_set_01":3,"fir_sapling_twigs":4,"fir_sapling_branches":5,
	"namaqualand_boulder_03":6,"quiver_tree_01_trunk":7,"quiver_tree_01_leaf":8,
	"moon_rock_01":9,"moon_rock_03":9,"moon_rock_07":9,"lambis_shell":10,
	"ocean_buoy":11,"industrial_caged_sconce":12,"overhead_crane":13,
	"overhead_crane_trim":0,"barrel_03":14,"modular_industrial_pipes_01_group01":0,
	"modular_industrial_pipes_01_group02":0
}


static func maps(tag: String) -> Dictionary:
	var kind: int = FINISH[tag]
	var layers := {"pigment":"diff","relief_map":"nor_gl","weather":"rough" if kind==3 else "arm"}
	if kind in [1,2,4]: layers.shape="alpha"
	if kind==11 or kind==12: layers.glow_map="emission" if kind==11 else "emissive"
	for slot: String in layers:
		layers[slot]=ROOT+tag+"_"+layers[slot]+("_2k.png" if slot=="shape" else "_2k.jpg")
	return layers


static func finish(world: Node3D,tag: String,motion: int) -> ShaderMaterial:
	var coat := ShaderMaterial.new()
	var kind: int = FINISH[tag]
	coat.shader = PETAL if kind in [1,2,4] else SHADER
	coat.set_shader_parameter("motion",motion)
	coat.set_shader_parameter("sector",world.course.id)
	coat.set_shader_parameter("finish",kind)
	coat.set_shader_parameter("fields",world.FIELDS)
	if kind==11: coat.set_shader_parameter("sea_grid",world.water_grid())
	if DisplayServer.get_name()!="headless":
		if kind==4: coat.set_shader_parameter("sprays",Quality.texture(SPRAYS,world.quality))
		var layers := maps(tag)
		for slot: String in layers:
			coat.set_shader_parameter(slot,Quality.texture(layers[slot],world.quality))
	world.shader_list.append(coat)
	return coat
