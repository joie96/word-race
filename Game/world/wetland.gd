extends RefCounted
## Vegetation on the actual sand banks, including the island and palm shelves.
## The two terrain pitches have their own root heights and contact field.
const Quality = preload("res://core/quality.gd")
const Forms = preload("res://world/leaf_levels.gd")
const BLADES = preload("res://world/rivergrass.gdshader")
const PATH := "res://assets/Scenery/Shore/"
const REEDS := 7
const SPECIES := 10
const SPECIMENS := "res://assets/Specimens/"
const MARSH := ["common-reed-bank","water-lily-pads-bank"]
const REACH := [1.,1.,1.17,1.27,1.18]

var pads: ShaderMaterial
var mask: ImageTexture
var chart: Vector4
var water: float
var plants := 0
var species := PackedInt32Array()


func bind(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter(&"bank_footprint",chart)
	if mask: mat.set_shader_parameter(&"bank_roots",mask)


func cover(world: Node3D, mat: ShaderMaterial) -> void:
	bind(mat)
	if not mask: return
	for part in ["diffuse","nor_gl","arm"]:
		mat.set_shader_parameter("turf_"+part,Quality.texture(PATH+"meadow-"+part+".jpg",world.quality))


func models() -> Array[Mesh]:
	var file:=FileAccess.open(PATH+"tufts.shore",FileAccess.READ)
	var out: Array[Mesh]=[]
	if not file or file.get_buffer(4).get_string_from_ascii()!="WRG1" or file.get_32()!=REEDS:
		push_error("Missing grass library")
		return out
	for k in REEDS:
		var texture:=file.get_32()
		var count:=file.get_32()
		var indices:=file.get_32()
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=file.get_buffer(count*12).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL]=file.get_buffer(count*12).to_vector3_array()
		arrays[Mesh.ARRAY_TEX_UV]=file.get_buffer(count*8).to_vector2_array()
		arrays[Mesh.ARRAY_INDEX]=file.get_buffer(indices*4).to_int32_array()
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.set_meta(&"bank_tint",texture)
		out.append(mesh)
	file.close()
	var rushes:=load("res://assets/Specimens/reed-fronds.res") as ArrayMesh
	out.append(Forms.pair_forms(rushes,"SilverReeds",true))
	for name in MARSH:
		var plant:=load(SPECIMENS+name+".res") as ArrayMesh
		out.append(Forms.pair_forms(plant,name,true))
	return out


func blade(world: Node3D, channel: int, reach: float) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=BLADES
	if channel==2: mat.set_meta(&"kind","SilverReeds")
	elif channel>=3: mat.set_meta(&"kind",MARSH[channel-3])
	mat.set_shader_parameter(&"species_id",channel)
	mat.set_shader_parameter(&"shore_level",water)
	mat.set_shader_parameter(&"range_m",reach)
	if mask:
		if channel>=3:
			var source:=SPECIMENS+String(MARSH[channel-3])+"-"
			mat.set_shader_parameter(&"pigment",Quality.texture(source+"pigment.png",world.quality))
			mat.set_shader_parameter(&"venation",Quality.texture(source+"relief_map.png",world.quality))
		elif channel==2:
			mat.set_shader_parameter(&"pigment",Quality.texture("res://assets/Specimens/reed-fronds-pigment.jpg",world.quality))
		else:
			var prefix:=PATH+("runner" if channel==0 else "tussock")
			mat.set_shader_parameter(&"pigment",Quality.texture(prefix+"-diffuse.jpg",world.quality))
			mat.set_shader_parameter(&"coverage",Quality.texture(prefix+"-alpha.jpg",world.quality))
	world.shader_list.append(mat)
	return mat


func place(world: Node3D, key: String, row: Array) -> void:
	var file:=FileAccess.open(PATH+key+".shore",FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii()!="WRO2":
		push_error("Missing oasis "+key)
		return
	var edge:=file.get_32()
	file.get_32() # Scenery CRC verified by the offline asset check.
	chart=Vector4(file.get_float(),file.get_float(),file.get_float(),1.)
	water=file.get_float()
	if absf(water-row[1])>.01 or edge!=704:
		push_error("Stale oasis "+key)
		return
	if world.stride==2:
		var skip:=file.get_32()
		file.seek(file.get_position()+4+skip)
	var size:=file.get_32()
	var length:=file.get_32()
	var data:=file.get_buffer(size).decompress(length,FileAccess.COMPRESSION_DEFLATE)
	file.close()
	var offset:=edge*edge*4
	if data.size()!=length or length<offset+4:
		push_error("Bad bank data "+key)
		return
	if DisplayServer.get_name()!="headless":
		var image:=Image.create_from_data(edge,edge,false,Image.FORMAT_RGBA8,data.slice(0,offset))
		image.generate_mipmaps()
		mask=ImageTexture.create_from_image(image)
	var brushes:=models()
	if brushes.size()!=SPECIES: return
	var density:=Quality.option("lod",world.quality)
	var length_m:=Quality.landscape_range(world.quality,333.,false)
	var mats: Array[ShaderMaterial]=[]
	for index in REACH.size():
		mats.append(blade(world,index,length_m*float(REACH[index])))
	pads=mats[4]
	var batches:=data.decode_u32(offset)
	offset+=4
	species.resize(SPECIES)
	for b in batches:
		var k:=data.decode_u32(offset)
		var total:=data.decode_u32(offset+4)
		offset+=8
		var share:float=[.52,.766,1.,1.][density-1]
		if k>REEDS:share=[.69,.86,1.,1.][density-1]
		var count:=maxi(1,roundi(share*total))
		var bounds:=data.slice(offset,offset+24).to_vector3_array()
		offset+=24
		var values:=data.slice(offset,offset+count*64).to_float32_array()
		offset+=total*64
		var shape:=brushes[k]
		var batch:=MultiMeshInstance3D.new()
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.mesh=shape
		mm.instance_count=count
		mm.buffer=values
		# The native bounds only know the stationary blades. Keep room for
		# the tips in a gust, including the high reeds at the water's edge.
		mm.custom_aabb=AABB(bounds[0],bounds[1]-bounds[0]).grow(.84)
		batch.name="Rivergrass%d_%d"%[k,b]
		batch.multimesh=mm
		var id:=k-REEDS+2 if k>=REEDS else int(shape.get_meta(&"bank_tint"))
		batch.material_override=mats[id]
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.lod_bias=[.83,1.04,1.27,1.59][density-1]
		batch.visibility_range_end=length_m*float(REACH[id])+12.
		if k>=REEDS: Forms.transitions(batch)
		world.add_child(batch)
		plants+=count
		species[k]+=count
	if offset!=length: push_error("Truncated oasis data "+key)


func follow(pool: Transform3D, plane: PlaneMesh) -> void:
	if not pads: return
	# Sample the very same three wave vertices as the water above that bed.
	var step:=plane.size/Vector2(plane.subdivide_width+1,plane.subdivide_depth+1)
	pads.set_shader_parameter(&"pond_steps",Vector4(pool.origin.x,pool.origin.z,step.x,step.y))
	pads.set_shader_parameter(&"pond_axis",Vector2(pool.basis.z.x,pool.basis.z.z))
