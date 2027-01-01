extends RefCounted
## Broad rooms over branch points, arched cuts along a single exit and
## open galleries under return roads. These assets never supply collision.
const Quality = preload("res://core/quality.gd")
const Course = preload("res://race/course.gd")
const Library = preload("res://world/surface_library.gd")
const FINISH = preload("res://world/arcade.gdshader")
const PATH := "res://assets/Scenery/Passes/%s.scape"
# Main tint, secondary trim, rock tint
const TONES := {
	"terminal":["c4e3eb","ffc242","668497"], "atrium":["acdadb","42bfef","4a7c90"],
	"dock":["5586b0","f5b337","556679"], "quay":["3989a8","ffc458","22476b"],
	"station":["91c2d7","fc9241","89c6e7"], "snowbreak":["a6b0bb","f63a2e","719ab9"],
	"foundry":["9e5e3b","f68c28","764947"], "mine":["95654a","efb23c","765443"],
	"airlock":["696696","fdb54c","65528b"], "relay":["3b527f","21e0dd","324971"],
	"reactor":["80506e","f8902b","825355"], "coil":["5e5678","f09931","55465f"],
	"sun":["d0914c","faaf27","ebaa68"], "tomb":["7b5947","ebb045","ba8d5d"],
	"sanctuary":["438877","e0b158","507749"], "ruins":["68906b","dd9942","638650"],
	"mesa":["b7663e","ff9d38","c47146"], "wadi":["c0874f","fcbc3f","d69a58"],
	"sapphire":["507eba","f4af2a","58aedd"], "ice":["81a7b6","ffa142","96cfea"],
	"roots":["608445","fdc032","77a846"], "gorge":["428261","ff932b","627e49"],
	"basalt":["8c4640","ff982e","77615a"], "rift":["703935","ff9729","683935"],
	"vent":["477983","de6939","216079"], "reef":["4971a7","50dcfa","378b8d"]
}
var rooms: Array = []
var count := 0
var triangles := 0


# Sample in world space. A lap coordinate conflates simultaneous upper
# and lower routes and leaks the colour of the tunnel into the sunlight.
class Canopy:
	var box: AABB
	var samples:=PackedVector3Array()
	var wash: Color
	var opacity:=1.

	func _init(room: Dictionary) -> void:
		var plate:=Color(room.glow)
		wash=plate.lerp(Color("d5dff2"),.42)
		opacity={"both":.47,"sky":.37,"left":.78,"right":.78}.get(room.window,1.)
		if room.kind in ["reef","quay","vent"]: opacity*=.68
		for point: Array in room.shade:
			var p:=Vector3(point[0],point[1],point[2])
			if samples.is_empty(): box=AABB(p,Vector3.ZERO)
			else: box=box.expand(p)
			samples.append(p)
		box=box.grow(34.)

	func shelter(p: Vector3) -> float:
		if not box.has_point(p):return 0.
		var best:=34.*34.
		for point in samples:
			best=minf(best,p.distance_squared_to(point))
			if best<=196.:return opacity
		# Independent 3-D attenuation in bends and overpasses.
		return opacity*(1.-smoothstep(14.,34.,sqrt(best)))


var shelters: Array[Canopy]=[]


func cover(p:Vector3) -> Color:
	var total:=0.
	var peak:=0.
	var hue:=Color(0,0,0,0)
	for item:Canopy in shelters:
		var weight:=item.shelter(p)
		if weight<=0.:continue
		hue+=item.wash*weight
		total+=weight
		peak=maxf(peak,weight)
	if total>0.:hue/=total
	hue.a=peak
	return hue


static func vector(values: Array) -> Vector3:
	return Vector3(values[0],values[1],values[2])


func material(world: Node3D, id: int, room: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader=FINISH
	var style: String=room.kind
	var tones: Array=TONES[style]
	var masonry:=style in ["sun","tomb","sanctuary","ruins"]
	var ice:=style in ["ice","sapphire"]
	var volcanic:=style in ["rift","basalt","vent"]
	var vegetal:=style in ["gorge","roots"]
	var dry:=style in ["mesa","wadi"]
	var stone: String=Library.RELIEF[id][0] if Library.RELIEF.has(id) else "painted_concrete_02"
	var panels:="blue_metal_plate" if id in [1,3,7,12] else "metal_plate_02"
	if masonry:panels="sandstone_blocks_04"
	elif vegetal:panels="chinese_cedar_bark"
	elif dry:panels="sandstone_cracks"
	elif ice:panels="snow_02"
	elif volcanic:panels="dark_rock_02"
	if not room.stone and not masonry:stone=panels
	world.surfaces.bind_to(mat,"rock",stone)
	world.surfaces.bind_to(mat,"skin",panels)
	# One transform table per hall, shared by its main mesh and fittings.
	# The normal scene clock drives it, so pausing freezes all four views.
	var drives:Array=room.motion
	if not drives.is_empty():
		var pivots:=PackedVector4Array()
		var axes:=PackedVector4Array()
		pivots.resize(16)
		axes.resize(16)
		assert(drives.size()<=16)
		for j in drives.size():
			var part:Array=drives[j]
			pivots[j]=Vector4(part[1],part[2],part[3],float(part[0]=="rail"))
			axes[j]=Vector4(part[4],part[5],part[6],part[7])
		mat.set_shader_parameter("pivots",pivots)
		mat.set_shader_parameter("drive_axes",axes)
	mat.set_shader_parameter("tint",Color(tones[0]))
	mat.set_shader_parameter("trim",Color(tones[1]))
	mat.set_shader_parameter("mineral",Color(tones[2]))
	mat.set_shader_parameter("lamp",Color(room.glow))
	mat.set_shader_parameter("fields",world.FIELDS)
	mat.set_shader_parameter("rockwork",room.stone)
	mat.set_shader_parameter("masonry",masonry)
	mat.set_shader_parameter("frozen",ice)
	mat.set_shader_parameter("molten",volcanic)
	mat.set_shader_parameter("foliage",vegetal)
	mat.set_shader_parameter("subsea",id in [7,12])
	mat.set_shader_parameter("crossfade",Quality.option("textures",world.quality)>=2)
	if vegetal or style in ["sanctuary","ruins"]:world.surfaces.blade(mat,"blade","calathea_orbifolia_01")
	if volcanic:world.surfaces.volcanic(mat)
	if volcanic or id in [7,12] or not room.stone:world.shader_list.append(mat)
	return mat


func load_into(world: Node3D,course: Course) -> void:
	var key: String=Course.ALL_KEYS[course.track_id]
	var file:=FileAccess.open(PATH%key,FileAccess.READ)
	if not file:
		push_error("Missing passages on "+key)
		return
	var tag:=file.get_buffer(4).get_string_from_ascii()
	if tag!="WRA1":
		push_error("Invalid passages on "+key)
		return
	var size:=file.get_32()
	var head: Dictionary=JSON.parse_string(file.get_buffer(size).get_string_from_utf8())
	assert(head.track==key and absf(float(head.length)-course.length_m)<.02)
	rooms=head.rooms
	var plain:=DisplayServer.get_name()=="headless"
	var data:=PackedByteArray()
	if not plain:
		data=file.get_buffer(file.get_length()-file.get_position()).decompress(int(head.bytes),FileAccess.COMPRESSION_DEFLATE)
		assert(data.size()==int(head.bytes))
	file.close()
	var index:=0
	var tier:=Quality.option("lod",world.quality)
	for room: Dictionary in rooms:
		var shade:=Canopy.new(room)
		shelters.append(shade)
		world.roofs.append_array(shade.samples)
		if plain:continue
		var mat:=material(world,course.id,room)
		for batch: Array in room.groups:
			var n:=int(batch[1])
			var m:=int(batch[2])
			var fine:=int(batch[0])>0
			if fine and tier<2:
				index+=32+40*n+4*m
				continue
			var arrays:=[]
			arrays.resize(Mesh.ARRAY_MAX)
			for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
				var stride:=12 if slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL] else 8
				var stop:=index+8+n*stride
				arrays[slot]=bytes_to_var(data.slice(index,stop))
				index=stop
			arrays[Mesh.ARRAY_INDEX]=data.slice(index,index+4*m).to_int32_array()
			index+=4*m
			var mesh:=ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			mesh.surface_set_material(0,mat)
			var geometry:=MeshInstance3D.new()
			geometry.name="Passage_%d_%s"%[count,room.kind]
			geometry.mesh=mesh
			geometry.position=vector(room.origin)
			# The cable itself encloses its full travel. Keep a little
			# room for the cabin ends and the orbiting satellites.
			if not room.motion.is_empty():geometry.extra_cull_margin=6.
			if fine:
				geometry.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				# At high detail the fittings share the parent's full horizon.
				if tier==2:
					geometry.visibility_range_end=558.
					geometry.visibility_range_end_margin=98.
					geometry.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			elif world.shadow_tier>=2:
				geometry.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
			else:
				geometry.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			world.add_child(geometry)
			count+=1
			triangles+=m/3
		if Quality.option("light",world.quality)>=2:
			for spot: Array in room.lights:
				world.local_light(vector(spot),Color(room.glow),6.45*float(spot[3]),25.8)
	assert(plain or index==data.size())
