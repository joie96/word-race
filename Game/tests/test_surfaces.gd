extends SceneTree
## Exercise the same compressed resources as the shipped game. Can be run
## from a source project or against an exported PCK using an external script.
const Library = preload("res://world/surface_library.gd")
const Course = preload("res://race/course.gd")
const Guide = preload("res://menu/guide.gd")
const Radar = preload("res://ui/radar.gd")
const MapCards = preload("res://tests/map_cards.gd")
const Field = preload("res://world/radiance.gd")
const Roads = preload("res://world/road_mesh.gd")
const Storm = preload("res://world/storm_field.gd")
const Stage = preload("res://race/stage.gd")
const Detail = preload("res://world/detail.gd")
const LeafLevels=preload("res://world/leaf_levels.gd")
const Quality = preload("res://core/quality.gd")
const Showroom = preload("res://menu/showroom.gd")
const Profile = preload("res://core/profile.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Miniature = preload("res://world/miniature.gd")
const SMALL := ["concrete_wall_004","metal_plate_02","moon_01","chinese_cedar_bark"]
var checks := 0
var workshop_only := 0
var failures := 0
var skies := 0
var maps := 0
var copies := 0
var components := 0
var triangles := 0
var detail_maps := {}
var abyss_run_clamps := PackedVector3Array()
var coatings := {}
var loaded_coats := {}
var seen := {}
var libraries := {}
var all_shapes := {}
var used := {}


func expect(ok: bool, label: String) -> void:
	checks+=1
	if ok: return
	if failures<18: push_error(label)
	failures+=1


func compressed(path: String, size: Vector2i) -> void:
	var tex := load(path) as CompressedTexture2D
	expect(tex!=null,"Missing "+path)
	if not tex: return
	expect(Vector2i(tex.get_size())==size,path+" dimensions")
	expect(tex.get_format()==Image.FORMAT_BPTC_RGBA,path+" format")
	var image := tex.get_image()
	expect(image!=null and image.is_compressed(),path+" VRAM texture")
	if image:
		expect(image.get_size()==size,path+" import resized")
		var largest := maxi(size.x,size.y)
		var levels := 0
		while largest>1:
			largest >>= 1
			levels+=1
		expect(image.get_mipmap_count()==levels,path+" missing mips")
		expect(image.get_data_size()>=size.x*size.y,path+" truncated")


func ambient_sources(folder: String,source: String,prefix: String,channels: Array,edge: int) -> void:
	var file := FileAccess.open(folder.path_join("Art/Environment/"+source+".csv"),FileAccess.READ)
	expect(file!=null,source+" source manifest")
	if not file: return
	var header := file.get_csv_line()
	expect(header.size()==9 and header[8]=="file",source+" source schema")
	var archive := prefix.get_file().trim_suffix("_")
	var asset := archive.get_slice("_",0)
	while not file.eof_reached():
		var entry := file.get_csv_line()
		if entry.size()==1 and entry[0].is_empty(): continue
		expect(entry.size()==9,"Malformed "+source+" source")
		if entry.size()!=9: continue
		var field := entry[8].get_file().get_basename().get_slice("_",2)
		var path := prefix+field+".jpg"
		expect(field in channels and entry[8]=="Game/"+path.trim_prefix("res://"),source+" channel "+field)
		if field not in channels: continue
		channels.erase(field)
		expect(entry[3]=="CC0-1.0" and entry[1]=="ambientCG" and entry[2]=="https://ambientcg.com/view?id="+asset,field+" "+source+" source")
		expect(entry[0]==asset and entry[4]=="https://ambientcg.com/get?file="+archive+".zip",field+" upstream archive")
		expect(int(entry[6])==edge and int(entry[7])==edge,field+" dimensions")
		expect(entry[5]==FileAccess.get_sha256(path),field+" CC0 "+source+" checksum")
		compressed(path,Vector2i(edge,edge))
	expect(channels.is_empty(),asset+" scans missing")


func volcanic_sources(folder: String) -> void:
	ambient_sources(folder,"lava",Library.FLOW,["Emission","NormalGL"],4096)
	ambient_sources(folder,"moss",Library.MOSS,["Color","NormalGL"],4096)
	ambient_sources(folder,"plates",Library.PLATES,["Color","NormalGL","Roughness"],2048)
	for tier in [1,2,3]:
		var data := Library.read_joints(tier)
		expect(data!=null,"Basalt field "+str(tier))
		if data:
			var size := Vector3i(data.get_width(),data.get_height(),data.get_depth())
			expect(size==Vector3i.ONE*48*(tier+1) and data.get_format()==Image.FORMAT_R8,"Basalt grid "+str(tier))


func volcanic_stage(stage: Node3D,id: int) -> void:
	var volume: ImageTexture3D=stage.scenery.surfaces.joints
	expect((id==10)==(volume!=null),"Basalt volume resident "+str(id))
	if id!=10: return
	var seen := {}
	var active: Dictionary=stage.scenery.surfaces.active
	for mat: ShaderMaterial in stage.scenery.shader_list:
		var file := mat.shader.resource_path.get_file().replace("_near","")
		if file in ["outcrop.gdshader","basalt.gdshader","molten.gdshader","fluid.gdshader"]:
			seen[file]=true
			expect(mat.get_shader_parameter("embers")==Quality.texture(Library.FLOW+"Emission.jpg",2),"Shared ash "+file)
			if file=="outcrop.gdshader":
				expect(mat.get_shader_parameter("joints")==volume,"Shared basalt volume")
			else:
				expect(mat.get_shader_parameter("crust_normal")==Quality.texture(Library.FLOW+"NormalGL.jpg",2),"Lava relief "+file)
			if file in ["basalt.gdshader","molten.gdshader"]:
				expect(mat.get_shader_parameter("wall_normal")==active.dark_rock_02[1],"Shared basalt rock "+file)
		if file=="tube.gdshader" and mat.get_shader_parameter("mode")==14:
			seen.sleeve=true
			expect(mat.get_shader_parameter("cast_albedo")==active.blue_metal_plate[0],"Furnace sleeve")
	expect(seen.size()==5,"Volcanic scenery coverage")


# The playable sources and their import settings are always required.
# Only the pre-conversion scans and meshes stay in the local art workshop.
# A direct test or -FullVerification also requires every upstream original.
func source_digest(folder: String, path: String, expected: String) -> void:
	expect(expected.length()==64 and expected.is_valid_hex_number(), path+" SHA-256 metadata")
	var target := folder.path_join(path)
	var originals := ["Art/Environment/Models", "Art/Environment/Leaves", "Art/Environment/Specimens"]
	if path.get_base_dir() in originals and OS.get_cmdline_user_args().has("--build-inputs") and not FileAccess.file_exists(target):
		workshop_only += 1
		return
	expect(FileAccess.get_sha256(target)==expected, path+" checksum")


func cast_sources(folder: String,table: String,slug: String) -> void:
	var file := FileAccess.open(folder.path_join("Art/Environment/"+table+".csv"),FileAccess.READ)
	expect(file!=null,"Missing material source manifest")
	if not file: return
	var header := file.get_csv_line()
	expect(header.size()==9 and header[7]=="channel","Material source schema")
	var channels := ["color","normal","orm"]
	while not file.eof_reached():
		var entry := file.get_csv_line()
		if entry.size()==1 and entry[0].is_empty(): continue
		expect(entry.size()==9,"Malformed material source")
		if entry.size()!=9: continue
		var field := entry[7]
		var path := entry[8]
		expect(field in channels and path=="Art/Environment/Specimens/"+slug+"-"+field+"-2k.ktx2","Material channel "+field)
		if field not in channels: continue
		channels.erase(field)
		expect(entry[0]==slug and entry[3]=="CC0-1.0" and entry[1]=="tevy" and entry[2]=="https://tevy.dev/materials/"+slug,field+" material source")
		expect(entry[4]==entry[2]+"/v1/"+field+"-2k.ktx2",field+" pinned material download")
		source_digest(folder,path,entry[5])
		compressed("res://assets/Specimens/"+slug+"-"+field+".png",Vector2i(2048,2048))
	expect(channels.is_empty(),"Missing textures on "+slug)


func attachments(stage: Node3D,key: String,id: int) -> void:
	var seen := {}
	for mat: ShaderMaterial in stage.scenery.shader_list:
		if mat.shader.resource_path.get_file().replace("_near","")!="detail.gdshader": continue
		var label: Variant = mat.get_shader_parameter("motion")
		if label==7:
			seen.bed=true
			paired_blade(mat,"leaf","anthurium_botany_01",key)
			isolated_petal(mat,key)
		if label in [9,10]:
			seen[label]=true
			for channel: String in Library.CHANNELS:
				var path := Library.PATH+"blue_metal_plate/"+channel+".jpg"
				expect(mat.get_shader_parameter("cast_"+channel)==Quality.texture(path,2),key+" painted metal "+channel)
		if label in [6,8]:
			var coating := "reef-rock" if label==6 else "ice"
			seen[coating]=true
			var maps := {"cast_albedo":"color","cast_normal":"normal","cast_arm":"orm"}
			for role: String in maps:
				var path := "res://assets/Specimens/"+coating+"-"+str(maps[role])+".png"
				expect(mat.get_shader_parameter(role)==Quality.texture(path,2),key+" shared "+coating+" texture "+role)
			if label==6: expect(mat.get_shader_parameter("water_pattern")==stage.scenery.ICE,key+" reef light")
	expect(seen.has("bed")==(id in [6,14]),key+" greenhouse pots and suspended gardens")
	expect(seen.has("reef-rock")==(id in [7,12]),key+" reef sponges")
	expect(seen.has("ice")==(id in [9,13]),key+" ice prisms")
	expect(seen.has(9)==(id in [0,1,3]),key+" animated intake fans")
	expect(seen.has(10)==(id in [1,3]),key+" nacelle coating")


func sources() -> void:
	# A packaged game uses the imported files. In the source tree, also
	# verify each artist credit, declared licence and raw file digest.
	if not FileAccess.file_exists("res://project.godot"): return
	var folder := ProjectSettings.globalize_path("res://../")
	var manifest := FileAccess.open(folder.path_join("Art/Environment/surfaces.csv"),FileAccess.READ)
	expect(manifest!=null,"Missing surface manifest")
	if not manifest: return
	var rows := {}
	var header := manifest.get_csv_line()
	expect(header.size()==9 and header[7]=="sha256","Material manifest schema")
	while not manifest.eof_reached():
		var entry := manifest.get_csv_line()
		if entry.size()==1 and entry[0].is_empty(): continue
		expect(entry.size()==9,"Malformed material manifest row")
		if entry.size()!=9: continue
		var path := "Game/assets/surfaces/%s/%s.jpg"%[entry[0],entry[1]]
		expect(entry[8]==path and not rows.has(path),path+" duplicate or mislabelled")
		expect(entry[6]=="CC0-1.0" and not entry[4].is_empty() and entry[5]=="https://polyhaven.com/a/"+entry[0],path+" provenance")
		expect(Library.TILE.has(entry[0]) and entry[1] in Library.CHANNELS,path+" unassigned")
		expect(entry[7].length()==64 and FileAccess.get_sha256(folder.path_join(path))==entry[7],path+" checksum")
		rows[path]=true
	expect(rows.size()==maps,"Missing entries in material manifest")
	manifest = FileAccess.open(folder.path_join("Art/Environment/models.csv"),FileAccess.READ)
	expect(manifest!=null,"Missing model manifest")
	if not manifest: return
	header=manifest.get_csv_line()
	expect(header.size()==10 and header[6]=="sha256","Model manifest schema")
	var subjects := {}
	var files := {}
	while not manifest.eof_reached():
		var entry := manifest.get_csv_line()
		if entry.size()==1 and entry[0].is_empty(): continue
		expect(entry.size()==10,"Malformed model manifest row")
		if entry.size()!=10: continue
		var path := entry[9]
		expect(entry[3]=="CC0-1.0" and not entry[1].is_empty() and entry[2]=="https://polyhaven.com/a/"+entry[0],path+" provenance")
		expect(entry[5].length()==64 and not files.has(path),path+" duplicate or no upstream hash")
		source_digest(folder,path,entry[6])
		if path.begins_with("Game/assets/"):
			expect(detail_maps.has(path.replace("Game/","res://")),path+" unused map")
			expect(entry[6]==entry[5] and entry[7]=="2048" and entry[8]=="2048",path+" altered map")
		else:
			expect(path.begins_with("Art/Environment/Models/") and path.get_extension() in ["gltf","bin"],path+" source")
		files[path]=true
		subjects[entry[0]]=true
	expect(subjects.size()==17 and files.size()==detail_maps.size()+2*subjects.size(),"Complete model sources")
	manifest = FileAccess.open(folder.path_join("Art/Environment/leaves.csv"),FileAccess.READ)
	expect(manifest!=null,"Missing canopy source manifest")
	if not manifest: return
	header=manifest.get_csv_line()
	expect(header.size()==9 and header[5]=="sha256","Leaf manifest schema")
	var leaves := ["flower_gazania_diff_8k.jpg","flower_gazania_nor_gl_8k.jpg",
		"flower_stinkkruid_diff_4k.jpg","flower_stinkkruid_nor_gl_4k.jpg"]
	for layer: String in ["Color","NormalGL","Roughness","Opacity"]:
		leaves.append("LeafSet017_4K-JPG_"+layer+".jpg")
	for atlas: String in ["island_tree_02_leaves_","fern_02_","tree_small_02_leaves_","shrub_01_","jacaranda_tree_leaves_","pine_tree_01_twig_","fir_tree_01_twig_"]:
		for layer: String in ["diff","alpha","nor_gl","arm"]:
			leaves.append(atlas+layer+"_4k"+(".png" if layer=="alpha" else ".jpg"))
	while not manifest.eof_reached():
		var entry := manifest.get_csv_line()
		if entry.size()==1 and entry[0].is_empty(): continue
		expect(entry.size()==9,"Malformed canopy manifest row")
		if entry.size()!=9: continue
		var path := entry[8]
		if entry[0]=="LeafSet017":
			var file_name := path.get_file()
			var folder_name := "Art/Environment/Leaves/" if file_name.ends_with("_Opacity.jpg") else "Game/assets/Scenery/Detail/"
			expect(file_name in leaves and path==folder_name+file_name,path+" ivy channel or duplicate")
			leaves.erase(file_name)
			expect(entry[3]=="CC0-1.0" and entry[1]=="ambientCG" and entry[2]=="https://ambientcg.com/view?id=LeafSet017",path+" provenance")
			expect(entry[4]=="https://ambientcg.com/get?file=LeafSet017_4K-JPG.zip",path+" source")
			expect(entry[6]=="4096" and entry[7]=="4096",path+" raw CC0 ivy scan")
			source_digest(folder,path,entry[5])
			if path.begins_with("Game/"): compressed(path.replace("Game/","res://"),Vector2i(4096,4096))
			continue
		var prefix := "Art/Environment/Leaves/"
		var layer := path.trim_prefix(prefix)
		expect(path.begins_with(prefix) and layer in leaves,path+" leaf channel or duplicate")
		leaves.erase(layer)
		expect(entry[3]=="CC0-1.0" and not entry[1].is_empty() and entry[2]=="https://polyhaven.com/a/"+entry[0] and layer.begins_with(entry[0]+"_"),path+" provenance")
		expect(entry[4].begins_with("https://dl.polyhaven.org/file/ph-assets/") and entry[4].ends_with("/"+path.get_file()),path+" upstream")
		var expected := "8192" if entry[0]=="flower_gazania" else "4096"
		expect(entry[6]==expected and entry[7]==expected,path+" raw CC0 leaf scan")
		source_digest(folder,path,entry[5])
	expect(leaves.is_empty(),"Missing leaf scans")
	cast_sources(folder,"reef","reef-rock")
	cast_sources(folder,"ice","ice")
	volcanic_sources(folder)
	if workshop_only:
		print("Verified metadata for ",workshop_only," external art originals. Raw hashes require the workshop.")
	for layer: String in ["enamel","patina"]:
		compressed("res://assets/Scenery/Detail/Papyrus_"+layer+".jpg",Vector2i(2048,2048))
	for layer: String in ["Pollen","PollenGrain"]:
		compressed("res://assets/Scenery/Detail/"+layer+".png",Vector2i(512,512))
	for layer: String in ["Petal","PetalVein"]:
		compressed("res://assets/Scenery/Detail/"+layer+".png",Vector2i(1536,512))


func surface_sets() -> void:
	for key: String in Library.TILE:
		var info: Vector4 = Library.TILE[key]
		expect(info.is_finite() and info.x>0. and info.y>0. and info.z>0. and info.w>0.,key+" mapping")
		for channel: String in Library.CHANNELS:
			var size := Vector2i.ONE*(2048 if channel=="arm" or key in SMALL else 4096)
			if key=="palm_tree_bark": size = Vector2i(2048,4096)
			compressed(Library.PATH+key+"/"+channel+".jpg",size)
			maps+=1
	for id in Course.NAMES.size():
		compressed("res://assets/Tracks/preview%d.jpg"%id,Vector2i(3840,2160))
		if id in [2,4]: continue
		compressed("res://assets/Skies/%s.png"%Course.KEYS[id],Vector2i(8192,2048))
		skies+=1
	expect(maps==99 and skies==13,"Surface library coverage")
	for role: String in ["Diffuse","Normal","Roughness"]:
		compressed(Library.SAWN+role+".jpg",Vector2i(2048,2048))
	for tag: String in Miniature.FINISH:
		for path: String in Miniature.maps(tag).values():
			compressed(path,Vector2i(2048,2048))
			expect(not detail_maps.has(path),path+" duplicate detail map")
			detail_maps[path]=true
	expect(detail_maps.size()==70,"Complete detail maps")
	compressed(Miniature.SPRAYS,Vector2i(2048,2048))
	for finish in ["pearl","weave"]:
		compressed("res://assets/data/paint/%s.png"%finish,Vector2i(2048,2048))
	for name in ["MillEnamel","MillStamp","QuayEnamel","QuayStamp","Crown","CrownLight","Frond","FrondLight","PalmLeaf","PalmLeafLight"]:
		compressed(Detail.PATH+name+".png",Vector2i(4096,4096))
	for name in ["PortSkin","PortProfile"]:
		compressed(Detail.PATH+name+".png",Vector2i(4096,2560))


func imported_levels(mesh: ArrayMesh, label: String) -> Array:
	var sorted_levels: Array = [mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]]
	if DisplayServer.get_name()!="headless":
		var packed := RenderingServer.mesh_get_surface(mesh.get_rid(),0)
		var wide := mesh.surface_get_array_len(0)>=65536
		for level in packed.get("lods",[]):
			var indices: PackedByteArray=level.index_data
			if wide:
				sorted_levels.append(indices.to_int32_array())
			else:
				var unpacked := PackedInt32Array()
				unpacked.resize(indices.size()/2)
				for k in unpacked.size(): unpacked[k]=indices.decode_u16(k*2)
				sorted_levels.append(unpacked)
		expect(sorted_levels.size()==4,label+" levels")
	return sorted_levels


const MILL_PARTS := ["Sawmill","Lumber","LogRollers","Ripsaw","SawMotor"]


func timber_charts(mesh: ArrayMesh,label: String) -> void:
	var layer := mesh.surface_get_arrays(0)
	var pos: PackedVector3Array=layer[Mesh.ARRAY_VERTEX]
	var slots: PackedVector2Array=layer[Mesh.ARRAY_TEX_UV]
	var charted := label=="Lumber" or label=="Sawmill"
	var uv := PackedVector2Array()
	if charted: uv=layer[Mesh.ARRAY_TEX_UV2]
	var previous := 800000
	for idx: PackedInt32Array in imported_levels(mesh,label):
		var clean := true
		var sawn := 0
		var bark := 0
		var cuts := 0
		var seam := 0
		var offsets := Vector4(INF,INF,INF,INF)
		var radius := 0.
		var low := INF
		var high := -INF
		for i in range(0,idx.size(),3):
			var material := floori(slots[idx[i]].x)
			var wood := charted and material in [13,34]
			if wood and material==13: bark+=1
			if wood and material==34: sawn+=1
			var start := INF
			var end := -INF
			for c in range(i,i+3):
				var t := idx[c]
				var v := pos[t]
				clean=clean and floori(slots[t].x)==material and v.is_finite()
				if label=="Ripsaw": radius=maxf(radius,Vector2(v.x,v.y).length())
				if not wood: continue
				var q := uv[t]
				clean=clean and q.is_finite()
				if label=="Lumber":
					var stem := clampi(roundi((v.x+8.64)/5.76),0,3)
					if material==13:
						start=minf(q.x,start)
						end=maxf(q.x,end)
						# The four trunks are staggered. Check that the grain
						# advances uniformly along each individual axis.
						var shift := q.y+.151*v.z
						if is_inf(offsets[stem]): offsets[stem]=shift
						clean=clean and absf(shift-offsets[stem])<.004
						if absf(q.x)<.004: seam|=1
						if absf(q.x-3.)<.004: seam|=2
					else:
						var r := q.distance_to(Vector2(.481,.512))
						clean=clean and r>.289 and r<.38 and absf(v.z)>21.
						cuts|=1<<(stem*2+int(v.z>0.))
				elif material==34:
					low=minf(low,q.x)
					high=maxf(high,q.x)
					clean=clean and q.y>=-.005 and q.y<=2.01
			if label=="Lumber" and material==13: clean=clean and end-start<.251
		expect(clean,label+" material boundaries and chart seams")
		if label=="Lumber": expect(cuts==255 and seam==3,"Eight oriented cuts and three wraps of bark")
		if label=="Sawmill": expect(high-low>3.1 and pos.size()>=65536,"Full planks on 32-bit hall mesh")
		if label=="Ripsaw": expect(radius>13.82 and radius<13.86,"Same swept blade radius at every level")
		if charted: expect(bark>200 and sawn>200,label+" timber surfaces")
		expect(idx.size()<previous and idx.size()>2100,label+" ordered detail tiers")
		previous=idx.size()


func cave_material(stage: Node3D,id: int) -> void:
	var present: bool=stage.scenery.groups.has("karst")
	expect(present==(id==6 or id==14),"Karst distribution "+str(id))
	if not present: return
	var mat: ShaderMaterial=stage.scenery.groups.karst
	for name: String in ["carpet","carpet_normal"]:
		var tex := mat.get_shader_parameter(name) as Texture2D
		var file := Library.MOSS+("NormalGL" if name=="carpet_normal" else "Color")+".jpg"
		expect(tex is CompressedTexture2D and tex.resource_path==file and tex.get_width()==4096,"Cave moss "+name)
	for channel: String in Library.CHANNELS:
		var texture := mat.get_shader_parameter("face_"+channel) as Texture2D
		expect(texture is CompressedTexture2D and texture.resource_path==Library.PATH+Library.RELIEF[id][0]+"/"+channel+".jpg","Cave "+channel)


func mill_material(stage: Node3D,id: int) -> void:
	for kind: String in MILL_PARTS:
		var present: bool=stage.scenery.groups.has(kind)
		expect(present==(id==14),kind+" regional finish "+str(id))
		if not present: continue
		var mat: ShaderMaterial=stage.scenery.groups[kind]
		expect(mat.get_shader_parameter("assembly")==MILL_PARTS.find(kind),kind+" mill shader")
		if kind=="Lumber":
			for channel: String in ["rings","rings_normal","rings_roughness"]:
				var cut := mat.get_shader_parameter(channel) as Texture2D
				expect(cut is CompressedTexture2D and cut.get_width()==2048 and cut.resource_path.contains("LogRings_"),channel+" cut wood map")
			expect(mat.get_shader_parameter("fig_normal")!=null,"Log bark depth")
		else:
			expect(mat.get_shader_parameter("steel_arm")!=null,kind+" metallic mill coating")
			if kind=="Sawmill":
				for channel: String in ["albedo","normal","arm"]:
					var wood := mat.get_shader_parameter("board_"+channel) as Texture2D
					expect(wood is CompressedTexture2D and wood.resource_path.ends_with("/hinoki_planks/"+channel+".jpg"),"Hinoki "+channel)


func papyrus_atlas(mesh: ArrayMesh) -> void:
	expect(mesh!=null,"Papyrus column imported")
	if not mesh: return
	var layer := mesh.surface_get_arrays(0)
	var pos: PackedVector3Array=layer[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array=layer[Mesh.ARRAY_TEX_UV]
	var previous := 60000
	for idx: PackedInt32Array in imported_levels(mesh,"Papyrus"):
		# The original atlas occupies the unit square. The extra course of
		# stone below the ground is unwrapped separately, starting at u=1.5.
		var top := -INF
		var bottom := INF
		var clean := true
		var slices := 0
		var feet := 0
		for i in range(0,idx.size(),3):
			var base := uv[idx[i]].x>1.25
			if base: feet+=1
			for c in range(i,i+3):
				var t := idx[c]
				var v := uv[t]
				clean = clean and (v.x>1.25)==base and v.y>=-.002 and v.y<=1.002
				if base:
					clean = clean and v.x>=1.49 and v.x<=2.51
				else:
					clean = clean and v.x>=-.002 and v.x<=1.002
				var h := pos[t].y
				top=maxf(top,h)
				bottom=minf(bottom,h)
				if h>16.74 and h<18.66: slices|=1<<clampi(int((h-16.74)/.38),0,4)
		expect(slices==31 and feet>=6 and clean,"Papyrus neck rings and separate foundation atlas")
		expect(absf(top-23.82)<.032 and absf(bottom+11.25)<.032,"Top and bottom on all papyrus meshes")
		expect(idx.size()<previous and idx.size()>4980,"Papyrus detail tiers")
		previous=idx.size()


func papyrus_material(stage: Node3D,id: int) -> void:
	var present: bool=stage.scenery.groups.has("papyrus")
	expect(present==(id==8 or id==11),"Papyrus distribution "+str(id))
	if not present: return
	var coat: ShaderMaterial=stage.scenery.groups.papyrus
	for field: String in ["enamel","patina"]:
		var tex := coat.get_shader_parameter(field) as Texture2D
		expect(tex!=null and tex.get_width()==2048 and tex is CompressedTexture2D,field+" papyrus atlas")
		expect(tex!=null and tex.resource_path.ends_with("/Papyrus_"+field+".jpg"),"Papyrus channels")
	expect(coat.get_shader_parameter("cast_normal")!=null,"Sandstone grain on painted papyrus")


func observation_decks(mesh: ArrayMesh) -> void:
	# The shell and its window band use different repeat counts. Verify
	# all four elevations and the upper signal room at every distance.
	expect(mesh!=null,"Observation deck geometry")
	if not mesh: return
	var layer := mesh.surface_get_arrays(0)
	var positions: PackedVector3Array=layer[Mesh.ARRAY_VERTEX]
	var coords: PackedVector2Array=layer[Mesh.ARRAY_TEX_UV]
	var chart: PackedVector2Array=layer[Mesh.ARRAY_TEX_UV2]
	expect(chart.size()==coords.size(),"Observation deck unwrapping")
	if chart.size()!=coords.size(): return
	for indices in imported_levels(mesh,"Observation deck"):
		var windows := {}
		var ring := 0.
		var border := 0.
		var seams := 0.
		for base in range(0,indices.size(),3):
			var lo := INF
			var hi := -INF
			for c in range(base,base+3):
				var i: int = indices[c]
				var slot := floori(coords[i].x)
				var uv := chart[i]
				if slot==32: ring=maxf(ring,uv.x)
				if slot!=18: continue
				var deck := floori((positions[i].y+50.)/14.)
				windows[deck]=maxf(windows.get(deck,0.),uv.x)
				border=maxf(border,uv.y)
				lo=minf(lo,uv.x)
				hi=maxf(hi,uv.x)
			if hi>lo: seams=maxf(seams,hi-lo)
		expect(windows.size()==5 and absf(float(windows.get(3,0.))-18.)<.08,"All window bands")
		expect(absf(float(windows.get(0,0.))-24.)<.08 and absf(float(windows.get(5,0.))-12.)<.08,"Window pitch")
		expect(ring>2.91 and border>.95 and seams<1.26,"Seam continuity and vent relief")


func observatory_material(stage: Node3D,id: int) -> void:
	var present: bool=stage.scenery.groups.has("observatory")
	expect(present==(id in [1,2,3,4,7,12]),"Observation tower sets "+str(id))
	if not present: return
	var coat: ShaderMaterial=stage.scenery.groups.observatory
	expect(coat.get_shader_parameter("sector")==id and coat in stage.scenery.shader_list,"Deck clock")
	for field: String in ["vent","vent_normal","vent_roughness"]:
		var texture := coat.get_shader_parameter(field) as Texture2D
		expect(texture!=null and texture.get_width()==2048 and texture is CompressedTexture2D,field+" plate maps")


func flower_charts(mesh: ArrayMesh,label: String) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var slots: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var coordinates: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
	var previous := 100000
	for idx: PackedInt32Array in imported_levels(mesh,label):
		var pigment := false
		var point := false
		var stem:=0
		var wraps:=0
		var widest:=0.
		var clean := true
		var sides := 0
		var petals := 0
		for i in idx:
			var code := floori(slots[i].x)
			var q := Vector2(coordinates[i].x,-coordinates[i].y)
			clean=clean and q.is_finite() and q.x>=-1.003 and q.x<=1.003 and q.y>=-.003 and q.y<=1.003
			if code==12:
				petals+=1
				if q.x<-.997: sides|=1
				if q.x>.997: sides|=2
				if q.y<.003: sides|=4
				if q.y>.997: sides|=8
			if code in [10,31] and slots[i].x-code>.5:
				stem+=1
				if q.x<.003: wraps|=1
				if q.x>.997: wraps|=2
				if q.y<.003: wraps|=4
				if q.y>.997: wraps|=8
			if code==30:
				var r := q.distance_to(Vector2(.5,.5))
				clean=clean and r<.347
				pigment=pigment or r>.337
				point=point or r<.016
		for tri in range(0,idx.size(),3):
			var first:=idx[tri]
			if slots[first].x-floorf(slots[first].x)<.5:continue
			for c in 3:
				var a:=coordinates[idx[tri+c]]
				var b:=coordinates[idx[tri+(c+1)%3]]
				widest=maxf(widest,absf(a.x-b.x))
		expect(stem>120 and wraps==15 and widest<=.201,label+" continuous stem charts")
		expect(clean and sides==15 and petals>=440,label+" intact petal, vein and lip")
		expect(pigment==point and point==(label in ["Starvine","Trumpet"]),label+" pollen mapped from rim to face")
		expect(idx.size()<previous and idx.size()>2000,label+" ordered levels")
		previous=idx.size()


func check_leaf_shadows(scenery: Node3D,key: String) -> void:
	scenery.advance(.125)
	var checked := {}
	for batch in scenery.get_children():
		if batch is not MultiMeshInstance3D: continue
		var material := batch.material_override as ShaderMaterial
		if not material or material.shader!=preload("res://world/leaves.gdshader"): continue
		var caster := batch.get_node_or_null("LeafShadow") as MultiMeshInstance3D
		if DisplayServer.get_name()!="headless":
			var bounds:AABB=batch.custom_aabb if batch.custom_aabb.has_volume() else batch.multimesh.get_aabb()
			var edges:Vector3=batch.get_instance_shader_parameter(&"leaf_edges")
			expect(edges.x>0. and edges.z>edges.y and edges.y>edges.x,key+" ordered foliage steps")
			expect(bounds.get_center().is_equal_approx(batch.get_instance_shader_parameter(&"leaf_center")),key+" leaf cell centre")
			expect((bounds.size*.5).is_equal_approx(batch.get_instance_shader_parameter(&"leaf_radius")),key+" leaf cell bounds")
			if caster:
				for property:String in ["leaf_edges","leaf_center","leaf_radius"]:
					expect(caster.get_instance_shader_parameter(property)==batch.get_instance_shader_parameter(property),key+" leaf shadow follows "+property)
		if material.get_shader_parameter("shrub")==true or material.get_shader_parameter("palmette")==true:
			expect(not caster,key+" direct palm and fern shadows")
			continue
		expect(caster!=null and batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,key+" single crown shadow")
		if not caster: continue
		expect(caster.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and caster.multimesh==batch.multimesh,key+" same geometry for the crown and shadow")
		expect(caster.custom_aabb==batch.custom_aabb and caster.lod_bias==batch.lod_bias and caster.layers==batch.layers,key+" same bounds and LOD")
		expect(caster.visibility_range_end==batch.visibility_range_end and caster.visibility_range_end_margin==batch.visibility_range_end_margin and caster.visibility_range_fade_mode==batch.visibility_range_fade_mode,key+" matching shadow fade")
		var silhouette := caster.material_override as ShaderMaterial
		if checked.has(material):
			expect(checked[material]==silhouette,key+" shared leaf shadow material")
			continue
		checked[material]=silhouette
		expect(silhouette.get_shader_parameter("wind")==scenery.clock,key+" leaf shadow follows the wind")
		expect(silhouette.shader==preload("res://world/leaf_shadow.gdshader") and scenery.shader_list.has(silhouette),key+" animated shadow")
		for prop: String in ["silhouette","wind","acacia","height","rooted_crown"]:
			expect(silhouette.get_shader_parameter(prop)==material.get_shader_parameter(prop),key+" crown shadow "+prop)


func ivy_charts(mesh: ArrayMesh) -> void:
	var a:=mesh.surface_get_arrays(0)
	var pos:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var slots:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var charts:PackedVector2Array=a[Mesh.ARRAY_TEX_UV2]
	expect(pos.size()>65535 and pos.size()==charts.size(),"Marina shared stem and 4K leaf atlas")
	const BASES := [Vector2(926,1308),Vector2(3058,1194),Vector2(938,2610),Vector2(3174,2464),Vector2.ZERO,Vector2(3104,3913)]
	var last:=500000
	var grouping:={}
	for idx:PackedInt32Array in imported_levels(mesh,"Marina"):
		var blades:=0
		var petioles:=0
		var valid:=true
		var ages:={}
		var plates:={}
		var anchors:={}
		for j in range(0,idx.size(),3):
			var first:=idx[j]
			var hue:=floori(slots[first].x)
			if hue==11 and charts[first].x<-.5:
				petioles+=1
				for p in range(j,j+3):
					valid=valid and absf(charts[idx[p]].x+1.)<.003
			elif hue==10:
				blades+=1
				var age:=floori(charts[first].x)
				ages[age]=true
				for p in range(j,j+3):
					var i:=idx[p]
					var u:=charts[i].x-float(age)
					var v:=-charts[i].y
					valid=valid and charts[i].is_finite() and u>.03 and u<.953 and v>.01 and v<.99
					var photo:=2*(int(v>.35)+int(v>.684))+int(u>.5)
					plates[photo]=true
					# Every form includes the same measured vein endpoint.
					if photo>=0 and photo<BASES.size() and (Vector2(u,v)*4096.-BASES[photo]).length()<2.12:
						anchors[i]=true
		expect(valid and ages.size()==8 and plates.size()==5 and not plates.has(4),"Marina atlas bounds, five scans and eight age groups")
		expect(anchors.size()==496 and blades>=496*9 and petioles>=62*64,"Marina 62 complete vines, eight leaves each")
		var bins:={}
		for i:int in anchors:
			var point:Vector3=pos[i]
			valid=valid and point.z>19.27 and point.y>12.2
			var key:=Vector3i((point*20.).round())
			bins[key]=int(bins.get(key,0))+1
		if grouping.is_empty():grouping=bins
		expect(valid and bins==grouping,"Marina leaf attachment points persistent in LOD")
		expect(blades<last,"Marina ordered outlines")
		last=blades


func folded_shoots(mesh: ArrayMesh, label: String) -> void:
	var a:=mesh.surface_get_arrays(0)
	var pos:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var coords:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	if a[Mesh.ARRAY_COLOR]==null:
		expect(false,label+" lost fold stream")
		return
	var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
	if colors.size()!=pos.size():
		expect(false,label+" missing shoot colours")
		return
	var levels:=imported_levels(mesh,label)
	for level in levels.size():
		var seen:={}
		var wood:=0
		var folded:=0
		var area:=0.
		var max_delta:=0.
		var correct:=true
		for i:int in levels[level]:
			if seen.has(i):continue
			seen[i]=true
			var leaf:=floori(coords[i].x)==57 if label=="Acacia" else coords[i].x<0.
			var code:=colors[i]
			if not leaf:
				wood+=1
				correct=correct and code.a>.99
				continue
			folded+=1
			correct=correct and floori(code.a*4.)==level
			var delta:=(Vector3(code.r,code.g,code.b)*255.-Vector3.ONE*128.)*(1.4/127.)
			max_delta=maxf(max_delta,delta.length())
			correct=correct and delta.is_finite() and delta.length()<2.1
			area+=delta.length()
		expect(correct and folded>=2200,label+" vertex folds "+str(level))
		expect((level==3 and max_delta<.001) or (level<3 and area>91. and max_delta>.3),label+" approach next shape "+str(level))
		print("FOLD ",label," ",level," ",folded," folded vertices / ",wood," wood vertices, maximum ",max_delta)


func fern_charts(mesh: ArrayMesh, atlas: Texture2D) -> void:
	# All 19 fans retain the same five stems. A dropped or compressed
	# wind channel can make a detached tip at the next detail boundary.
	var layer := mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = layer[Mesh.ARRAY_VERTEX]
	var coords: PackedVector2Array = layer[Mesh.ARRAY_TEX_UV]
	var anim: PackedVector2Array = layer[Mesh.ARRAY_TEX_UV2]
	if anim.size()!=coords.size():
		expect(false,"Fern wind coordinates")
		return
	var stems := [339./631.,404./604.,413./636.,275./492.,354./520.]
	var joins := PackedVector2Array()
	for q in 5: joins.append(Vector2((q+.5)*.2+(stems[q]-.5)*.176,.954))
	var levels := imported_levels(mesh,"Bush")
	for level in levels.size():
		var seen := {}
		var tip := [0,0,0,0,0]
		var root := [0,0,0,0,0]
		var live := true
		for i: int in levels[level]:
			if seen.has(i): continue
			seen[i]=true
			var uv := Vector2(-1.-coords[i].x,coords[i].y)
			var q := floori(uv.x*5.)
			if q<0 or q>=5:
				live=false
				continue
			live=live and uv.is_finite() and anim[i].is_finite() and floori(4.*anim[i].y)==level
			live=live and absf(uv.y-(.954-.921*anim[i].x))<.002 and absf(uv.x-(q+.5)*.2)<.09
			if anim[i].x>.999: tip[q]+=1
			if uv.distance_to(joins[q])<.001:
				live=live and pos[i].length()<.003
				root[q]+=1
		var rows:int=[5,3,3,2][level]
		for q in 5:
			live=live and tip[q]==19*rows and (level==3 or root[q]>=1)
		expect(live,"Fern shape "+str(level)+" tips "+str(tip)+" roots "+str(root))
		expect(levels[level].size()==3*[9120,2280,1140,570][level],"Fern faces "+str(level))
	if not atlas:return
	var image:=atlas.get_image()
	if not image or (image.is_compressed() and image.decompress()!=OK):
		expect(false,"Fern BPTC mask")
		return
	image.convert(Image.FORMAT_RGBA8)
	var pixels:=image.get_data()
	for mip in 5:
		var w:=image.get_width()>>mip
		var start:=image.get_mipmap_offset(mip)
		for point:Vector2 in joins:
			var px:=Vector2i(point*Vector2(w,w))
			expect(pixels[start+4*(px.y*w+px.x)+3]>=100,"Visible fern join "+str(point)+" mip "+str(mip))


func palm_charts(mesh: ArrayMesh, atlas: Texture2D) -> void:
	# A petiole uses another part of the sheet than its central stem.
	# Every join must survive UV compression and share a wind coordinate.
	var layer := mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = layer[Mesh.ARRAY_VERTEX]
	var coords: PackedVector2Array = layer[Mesh.ARRAY_TEX_UV]
	var anim: PackedVector2Array = layer[Mesh.ARRAY_TEX_UV2]
	if anim.size()!=coords.size():
		expect(false,"Palm wind coordinates")
		return
	var leaves := {}
	var centre := {}
	var lifts := {}
	var levels := imported_levels(mesh,"Palm")
	for level in levels.size():
		var seen := {}
		var classes := [0,0,0,0]
		var live := true
		for i: int in levels[level]:
			if coords[i].x>=0. or seen.has(i): continue
			seen[i]=true
			var uv := Vector2(-1.-coords[i].x,coords[i].y)
			var q := int(uv.x>.5)+2*int(uv.y>.5)
			classes[q]+=1
			live=live and uv.is_finite() and uv.x>.003 and uv.y>.003 and uv.x<.997 and uv.y<.997 and anim[i].is_finite()
			live=live and anim[i].x>=-.001 and anim[i].x<=1.001 and floori(4.*anim[i].y)==level
			if level!=0: continue
			var k := Vector4(pos[i].x,pos[i].y,pos[i].z,anim[i].x)
			if q==3: leaves[k]=[uv,anim[i].y]
			else:
				centre[k]=uv
				lifts[k]=anim[i].y
		expect(live and classes[0]>0 and classes[1]>0 and classes[2]>0,"Palm frond atlas "+str(level))
		expect((classes[3]>0)==(level==0),"Individual leaflets at close range")
	var roots := []
	for k: Vector4 in leaves:
		if not centre.has(k): continue
		roots.append_array([leaves[k][0],centre[k]])
		expect(leaves[k][1]==lifts[k],"Folding lifts the whole blade with its petiole")
	expect(roots.size()==1814,"Palm leaflet sockets "+str(roots.size()/2)+"/907")
	if not atlas: return
	var image := atlas.get_image()
	if not image or (image.is_compressed() and image.decompress()!=OK):
		expect(false,"Palm BPTC mask")
		return
	image.convert(Image.FORMAT_RGBA8)
	var pixels := image.get_data()
	for mip in 5:
		var w := image.get_width()>>mip
		var start := image.get_mipmap_offset(mip)
		var total := 0
		for point: Vector2 in roots:
			var px := Vector2i(point*Vector2(w,w))
			if pixels[start+4*(px.y*w+px.x)+3]>=100:total+=1
		print("PALM sockets level ",mip," ",total,"/",roots.size())
		expect(total==roots.size(),"Visible palm joins "+str(mip))


func wood_charts() -> void:
	# The entire crown can be shared by several LODs. A lossy join can
	# leave the close chart intact but replace UV2 by zeros on distant arms.
	const TREES := ["Palm","Kapok","RainTree","HighAlbizia","HighKapok","Canopy","RootArch","FigArch","Strangler","Acacia","Buttress","Loam",
		"WingRoot","LoopRoot","ForkRoot","BracketFungus","Liana","Sisal","Calathea","Banana","Bromeliad","RockLily","FigGarden"]
	const SLOTS := {"Acacia":[30,58],"BracketFungus":[23,32,59],"Liana":[26,28,34],
		"Sisal":[10,11,31],"Calathea":[10,11,31],"Banana":[10,11],
		"Bromeliad":[26,28,29,32,44],"RockLily":[26,28,34,35],"FigGarden":[26,28,34,56]}
	var found := {}
	for path: String in ["res://assets/Scenery/Worlds.glb",Detail.PATH+"Orchard.glb"]:
		var content := (load(path) as PackedScene).instantiate()
		for item: MeshInstance3D in content.find_children("*","MeshInstance3D",true,false):
			var label := String(item.name)
			expect(not label.contains("_Form"),label+" separate LOD node")
			if label in MILL_PARTS: timber_charts(item.mesh,label)
			if label=="Terminal": observation_decks(item.mesh)
			if label=="Lotus": papyrus_atlas(item.mesh)
			if label=="Marina": ivy_charts(item.mesh)
			if LeafLevels.CUTS.has(label) and label not in ["Palm","Bush"]: folded_shoots(item.mesh,label)
			if label=="Bush": fern_charts(item.mesh,(load(Library.FROND) as Texture2D) if DisplayServer.get_name()!="headless" else null)
			if label=="Palm": palm_charts(item.mesh,(load(Library.PALM) as Texture2D) if DisplayServer.get_name()!="headless" else null)
			if label in ["Orchid","OrchidSpray","Starvine","Trumpet"]: flower_charts(item.mesh,label)
			if label not in TREES: continue
			found[label] = true
			var mesh := item.mesh as ArrayMesh
			if not mesh:
				expect(false,label+" forest ArrayMesh")
				continue
			var layer := mesh.surface_get_arrays(0)
			var coords: PackedVector2Array=layer[Mesh.ARRAY_TEX_UV]
			var chart: Variant=layer[Mesh.ARRAY_TEX_UV2]
			expect(chart!=null and chart.size()==coords.size(),label+" missing grain chart")
			if chart==null or chart.size()!=coords.size(): continue
			var close := 0
			for index: int in layer[Mesh.ARRAY_INDEX]: close=maxi(close,index)
			var blade := label in ["Sisal","Calathea","Banana"]
			var bounds := [Rect2(),Rect2()]
			var width := [0,0]
			var ruled := [0,0]
			var contact := [0,0]
			var leaves := [{},{}]
			var rim:=[0,0]
			var live := true
			for i in coords.size():
				var slot := floori(coords[i].x)
				if slot not in SLOTS.get(label,[13]): continue
				var group := int(i>close)
				width[group]+=1
				var uv: Vector2 = chart[i]
				if blade:
					bounds[group]=Rect2(uv,Vector2.ZERO) if width[group]==1 else bounds[group].expand(uv)
				if label=="Liana":
					if not Rect2(0.,0.,1.,1.).has_point(uv):live=false
					var cell:=Vector2i(int(uv.x>.5),int(uv.y>.35)+int(uv.y>.72))
					leaves[group][cell]=true
				if label=="BracketFungus":
					var r:=uv.distance_to(Vector2(.5,.5))
					if r>.468:live=false
					if r>.444:rim[group]+=1
				if uv.length_squared()>.00001: ruled[group]+=1
				if coords[i].y<.91: contact[group]+=1
				if not uv.is_finite() or not coords[i].is_finite(): live=false
			expect(live,label+" invalid forest coordinates")
			for i in 2:
				if blade:
					# Both margins and both ends must survive attribute compression.
					var region: Rect2=bounds[i]
					expect(region.position.distance_to(Vector2(-1,0))<.002 and region.end.distance_to(Vector2.ONE)<.002,label+" leaf extent "+str(i))
				if label=="Liana":expect(leaves[i].size()==5 and not leaves[i].has(Vector2i(0,2)),"five separate ivy charts")
				if label=="BracketFungus":expect(rim[i]>=16,"continuous cap rim")
				var ratio := .876 if (label in ["Liana","Bromeliad","RockLily","FigGarden"] or blade) else .95
				expect(width[i]>=32 and ruled[i]>ratio*width[i],label+" longitudinal chart "+str(i))
				expect(contact[i]>0,label+" ambient visibility "+str(i))
		content.free()
	for label: String in TREES: expect(found.has(label),label+" missing from forest library")
	if DisplayServer.get_name()=="headless": return
	for level: int in [0,1,2,3,2]:
		Quality.select(level,Profile.settings)
		var large := [Library.CROWN,Library.CROWN_LIGHT,Library.FROND,Library.FROND_LIGHT,Library.PALM,Library.PALM_LIGHT,Library.PATH+"bark_brown_02/albedo.jpg",Library.PATH+"bark_brown_02/normal.jpg"]
		large.append_array([Library.MOSS+"Color.jpg",Library.MOSS+"NormalGL.jpg"])
		large.append_array([Library.FLOW+"Emission.jpg",Library.FLOW+"NormalGL.jpg"])
		var small := [Library.PATH+"bark_brown_02/arm.jpg"]
		for tag: String in ["anthurium_botany_01","flower_gazania","quiver_tree_01_leaf","calathea_orbifolia_01"]:
			var blade := Miniature.maps(tag)
			small.append_array([blade.pigment,blade.relief_map])
		for name: String in ["Petal","PetalVein"]:
			var blade := Quality.texture(Detail.PATH+name+".png",Profile.settings.quality)
			expect(blade.get_size()==(Vector2(768,256) if level==0 else Vector2(1536,512)),name+" isolated petal mip")
		for path: String in large+small:
			var tex := Quality.texture(path,Profile.settings.quality)
			var native := 4096 if path in large else 2048
			expect(tex!=null and tex.get_width()==mini(native,[1024,2048,4096,4096][level]),path+" mip selection "+str(level))
	Quality.restore()


func litter(material: ShaderMaterial, key: String) -> void:
	for channel: String in Library.CHANNELS:
		var texture := Quality.texture(Library.PATH+"forest_leaves_02/"+channel+".jpg",2)
		expect(texture!=null and material.get_shader_parameter("cast_"+channel)==texture,key+" leaf litter "+channel)
	for suffix: String in ["Color","NormalGL"]:
		var texture := Quality.texture(Library.MOSS+suffix+".jpg",2)
		var binding := "carpet" if suffix=="Color" else "carpet_normal"
		expect(texture!=null and material.get_shader_parameter(binding)==texture,key+" moss "+suffix)


func seabed_surfaces(stage: Node3D, key: String, id: int) -> void:
	var beds := 0
	for mat: ShaderMaterial in stage.scenery.shader_list:
		if mat.shader!=stage.scenery.bedrock or not mat.get_shader_parameter("terrain"): continue
		beds+=1
		var shade := mat.get_shader_parameter("sky_view") as Texture2D
		# Check the actual levels returned by the renderer. The generated
		# ImageTexture can report false even with a complete mip chain.
		var img := shade.get_image() if shade!=null else null
		expect(img!=null and img.get_size()==Vector2i(1537,1537) and img.get_mipmap_count()==10,
			key+" filtered reef contact shadows")
		var layers := {"cast":"aerial_beach_01","soil":Library.RELIEF[id][1]}
		for role: String in layers:
			for channel: String in Library.CHANNELS:
				var bound := mat.get_shader_parameter(role+"_"+channel) as Texture2D
				var path := Library.PATH+str(layers[role])+"/"+channel+".jpg"
				expect(bound!=null and bound==Quality.texture(path,2),key+" seabed "+path)
	expect(beds==1,key+" terrain shader")


func forest_surfaces(stage: Node3D,key: String) -> void:
	# All tree assemblies in one stage share the same texture objects.
	var channels := {}
	var files := {}
	const STACK := ["fig_albedo","fig_normal","fig_arm"]
	for mat: ShaderMaterial in stage.scenery.shader_list:
		var shader_name := mat.shader.resource_path.get_file().replace("_near","")
		var wanted := []
		if shader_name=="grove.gdshader":
			var form := int(mat.get_shader_parameter("form"))
			channels[form]=true
			if form==2:
				expect(mat.get_shader_parameter("stipe")==Quality.texture(Detail.PATH+"Stipe.png",2),key+" climber stem")
				expect(mat.get_shader_parameter("stipe_normal")==Quality.texture(Detail.PATH+"StipeGrain.png",2),key+" stem relief")
				var scans:={"leaf":"Color","leaf_normal":"NormalGL","leaf_roughness":"Roughness"}
				for uniform_name:String in scans:
					var src:=Library.IVY+str(scans[uniform_name])+".jpg"
					expect(mat.get_shader_parameter(uniform_name)==Quality.texture(src,2),key+" climber "+uniform_name)
			if form==3:
				expect(mat.get_shader_parameter("polypore")==Quality.texture(Library.POLYPORE,2),key+" shelf pigment and relief")
			if Library.BLADES.has(form):
				var tag: String=Library.BLADES[form]
				paired_blade(mat,"leaf",tag,key)
			if form in [4,8]:
				isolated_petal(mat,key)
				expect(mat.get_shader_parameter("pollen")==Quality.texture(Detail.PATH+"Pollen.png",2),key+" wall pollen")
				expect(mat.get_shader_parameter("grain_normal")==Quality.texture(Detail.PATH+"PollenGrain.png",2),key+" wall anther relief")
			if form==0:
				wanted.append_array(STACK)
				litter(mat,key+" bank")
		elif shader_name=="outcrop.gdshader" and mat.get_shader_parameter("terrain")==true:
			litter(mat,key+" terrain")
			channels["forest_floor"]=true
		elif shader_name=="leaves.gdshader":
			var shrub: bool = mat.get_shader_parameter("shrub")==true
			var palm: bool = mat.get_shader_parameter("palmette")==true
			var tint := Quality.texture(Library.FROND if shrub else (Library.PALM if palm else Library.CROWN),2)
			var stamp := Quality.texture(Library.FROND_LIGHT if shrub else (Library.PALM_LIGHT if palm else Library.CROWN_LIGHT),2)
			expect(mat.get_shader_parameter("bough")==tint,key+" crown pigment")
			expect(mat.get_shader_parameter("silhouette")==tint,key+" shadow uses the same leaf atlas")
			expect(mat.get_shader_parameter("foliage_light")==stamp,key+" leaf lighting")
			if palm:
				for texture_key: String in Library.CHANNELS:
					var atlas := Quality.texture(Library.PATH+"palm_tree_bark/"+texture_key+".jpg",2)
					expect(atlas!=null and mat.get_shader_parameter("wood_"+texture_key)==atlas,key+" palm bark "+texture_key)
			channels["frond" if shrub else ("palm" if palm else "canopy")]=true
			if mat.get_shader_parameter("acacia")==true: channels["acacia"]=true
			if mat.get_shader_parameter("old_growth")==true:
				channels["leaves"]=true
				wanted.append_array(STACK)
		for k in wanted:
			var tex := mat.get_shader_parameter(k) as Texture2D
			var width := 2048 if k=="fig_arm" else 4096
			expect(tex!=null and tex.get_width()==width,key+"/"+shader_name+" "+k)
			if not tex: continue
			if k in STACK:
				var path := Library.PATH+"bark_brown_02/"+String(k).trim_prefix("fig_")+".jpg"
				expect(tex==Quality.texture(path,2),key+" CC0 bark "+k)
			if files.has(k): expect(files[k]==tex,key+" duplicated "+k)
			files[k]=tex
	for name in ["forest_floor","leaves","canopy","frond","palm","acacia",0,2,3,4,5,6,7,8]:
		expect(channels.has(name),key+" missing jungle material "+str(name))


func isolated_petal(mat: ShaderMaterial,key: String) -> void:
	for slot: String in ["petal","petal_normal"]:
		var path := Detail.PATH+("Petal.png" if slot=="petal" else "PetalVein.png")
		var layer := mat.get_shader_parameter(slot) as Texture2D
		expect(layer!=null and layer.get_size()==Vector2(1536,512) and layer==Quality.texture(path,2),key+" 8K Gazania "+slot)


func greenhouse(stage: Node3D,key: String,id: int) -> void:
	var seen := {}
	var gates := 0
	for mat: ShaderMaterial in stage.scenery.shader_list:
		var name := mat.shader.resource_path.get_file().replace("_near","")
		if name=="blossom.gdshader":
			seen[int(mat.get_shader_parameter("variety"))]=true
			if mat.get_shader_parameter("variety") in [1,4]:
				expect(mat.get_shader_parameter("pollen")==Quality.texture(Detail.PATH+"Pollen.png",2),key+" pollen pigment")
				expect(mat.get_shader_parameter("grain_normal")==Quality.texture(Detail.PATH+"PollenGrain.png",2),key+" pollen relief")
			isolated_petal(mat,key)
			if mat.get_shader_parameter("variety") in [0,1,4]:
				expect(mat.get_shader_parameter("stipe")==Quality.texture(Detail.PATH+"Stipe.png",2),key+" green stem")
				expect(mat.get_shader_parameter("stipe_normal")==Quality.texture(Detail.PATH+"StipeGrain.png",2),key+" stem relief")
			if mat.get_shader_parameter("variety")!=4: paired_blade(mat,"leaf","anthurium_botany_01",key)
		if name=="station.gdshader" and id==3 and int(mat.get_shader_parameter("motion"))==33:
			var layers := {"ivy_color":"Color","ivy_normal":"NormalGL","ivy_roughness":"Roughness"}
			for role: String in layers:
				var path := Detail.PATH+"LeafSet017_4K-JPG_"+str(layers[role])+".jpg"
				expect(mat.get_shader_parameter(role)==Quality.texture(path,2),key+" "+role)
			gates+=1
	expect(gates>0 if id==3 else gates==0,key+" hanging ivy")
	var expected := [0,1,2,3] if id in [2,4] else ([0] if id==6 else [])
	if id in [8,11]: expected=[4]
	expect(seen.size()==expected.size(),key+" blossom varieties")
	for form in expected: expect(seen.has(form),key+" flower family "+str(form))


func paired_blade(mat: ShaderMaterial,role: String,tag: String,key: String) -> void:
	var pair := Miniature.maps(tag)
	for slot: String in ["pigment","relief_map"]:
		var input := role if slot=="pigment" else role+"_normal"
		var layer := mat.get_shader_parameter(input) as Texture2D
		expect(layer!=null and layer.get_width()==2048 and layer==Quality.texture(pair[slot],2),key+" "+role+" "+tag+" "+slot)


func rotor(name: String,mesh: ArrayMesh) -> void:
	var attrs := mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = attrs[Mesh.ARRAY_VERTEX]
	var pivots: PackedVector2Array = attrs[Mesh.ARRAY_TEX_UV2]
	expect(pivots.size()==positions.size(),name+" intake pivot chart")
	var fixed := 0
	var left := 0
	var right := 0
	var radius := 0.
	var limit := 3.98 if name=="PortalIntake" else (3.37 if name=="HeatExchanger" else 9.31)
	var socket := Vector2(20.17,8.81) if name=="PortalIntake" else Vector2(9.91,0.)
	var axis_ok := true
	for i in pivots.size():
		var p := positions[i]
		var q := pivots[i]
		if q.length_squared()<.5:
			fixed+=1
			continue
		if name=="VortexCap":
			if q.distance_to(Vector2(0.,1.))>.004: axis_ok=false
			radius=maxf(radius,Vector2(p.x,p.z).length())
		else:
			if q.abs().distance_to(socket)>.015: axis_ok=false
			radius=maxf(radius,(Vector2(p.x,p.y)-q).length())
		if q.x< -1.: left+=1
		else: right+=1
	expect(axis_ok and fixed>200 and right>200,name+" fixed shroud and rotating impeller")
	expect(left==0 if name=="VortexCap" else left==right,name+" matched paired axes")
	expect(radius>.73*limit and radius<.765*limit,name+" complete blade arc inside throat")


func review_library(name: String) -> void:
	var scene := load(Detail.PATH+name+".glb") as PackedScene
	expect(scene!=null,"Library "+name)
	if not scene: return
	var gallery := scene.instantiate()
	var shapes := {}
	for item: MeshInstance3D in gallery.find_children("*","MeshInstance3D",true,false):
		var key := String(item.name)
		var mesh := item.mesh
		expect(not shapes.has(key),name+"/"+key+" duplicate")
		shapes[key]=true
		all_shapes[name+"/"+key]=true
		expect(mesh!=null and mesh.get_surface_count()==1,name+"/"+key+" shared coating")
		if not mesh: continue
		expect(mesh.get_aabb().is_finite() and mesh.get_aabb().has_volume(),key+" bounds")
		var uv: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		expect(uv.size()>0 and uv.size()==mesh.surface_get_array_len(0),key+" paint indices")
		if key in ["PortalIntake","HeatExchanger","VortexCap"]: rotor(key,mesh)
		if key in ["SolarLily","CometLily"]:
			var attr := mesh.surface_get_arrays(0)
			var coords: PackedVector2Array = attr[Mesh.ARRAY_TEX_UV2]
			var ok := coords.size()==uv.size()
			var count := 0
			for i in coords.size():
				var pt := coords[i]
				if not pt.is_finite() or pt.x<-.003 or pt.y<-.003 or pt.x>1.003 or pt.y>1.003: ok=false
				if pt.x>.03 and pt.y>.03: count+=1
			expect(ok and count>3000,key+" continuous plant chart")
		if name=="Collection":
			var num: int = mesh.surface_get_array_index_len(0)/3
			triangles+=num
			if key not in ["BypassFrame","CoolingRack"]:
				components+=1
				var valid_uv := true
				for point in uv:
					if not point.is_finite(): valid_uv=false
				expect(valid_uv and num>0,key+" detail mesh")
				var tangents: PackedFloat32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TANGENT]
				expect(tangents.size()==4*uv.size(),key+" tangent basis")
				continue
		var valid := true
		var occlusion := false
		for coord in uv:
			if not coord.is_finite() or coord.x<0. or coord.x>=60. or coord.y<.19 or coord.y>1.003: valid=false
			if coord.y<.97: occlusion=true
		expect(valid,key+" invalid palette or ambient visibility")
		expect(occlusion,key+" missing ambient visibility")
	libraries[name]=shapes
	gallery.free()


func review_layout(id: int,suffix: String="") -> int:
	var key: String = Course.KEYS[id]
	var file := FileAccess.open(Detail.PATH+key+suffix+".decor",FileAccess.READ)
	expect(file!=null,key+" placements")
	if not file: return 0
	expect(file.get_buffer(4).get_string_from_ascii()=="WRD1",key+" header")
	var size := file.get_32()
	var info: Dictionary = JSON.parse_string(file.get_buffer(size).get_string_from_utf8())
	expect(info.course==key and not info.models.is_empty(),key+" identity")
	if not libraries.has(info.kit): review_library(info.kit)
	var count := 0
	for name: String in info.models:
		var row: Array = info.models[name]
		var n := int(row[0])
		if name=="WallFern":
			expect(n>=1 and info.kit=="Orchard" and ResourceLoader.exists("res://assets/Specimens/harts-tongue-fern-leaves.res"),key+" CC0 wall ferns")
		elif info.get("finishes",{}).has(name):
			expect(n>=1 and info.kit=="Collection" and not info.finishes[name].is_empty(),key+"/"+name+" assembly")
			for part: String in info.finishes[name]:
				var tag: String=info.finishes[name][part]
				seen[info.kit+"/"+part]=true
				coatings[tag]=true
				expect(libraries[info.kit].has(part) and Miniature.FINISH.has(tag),part+" material")
		else:
			seen[info.kit+"/"+name]=true
			expect(n>=1 and libraries[info.kit].has(name),key+"/"+name+" geometry")
		expect(int(row[1]) in range(Detail.REACH.size()) and int(row[2]) in range(Detail.DRIFT.size()) and row[3] is bool,key+"/"+name+" binding")
		var raw := file.get_buffer(48*n).to_float32_array()
		expect(raw.size()==n*12,key+"/"+name+" cardinality")
		for m in range(0,raw.size(),12):
			var basis := Basis(Vector3(raw[m],raw[m+1],raw[m+2]),Vector3(raw[m+3],raw[m+4],raw[m+5]),Vector3(raw[m+6],raw[m+7],raw[m+8]))
			var p := Vector3(raw[m+9],raw[m+10],raw[m+11])
			expect(p.is_finite() and basis.is_finite() and basis.determinant()>.000001,key+"/"+name+" transform")
			if id==7 and name=="SealClamp": abyss_run_clamps.append(p)
		count+=n
	expect(file.get_position()==file.get_length() and count>0,key+" layout size")
	copies+=count
	return count


func race_map(course: Course) -> void:
	var radar := Radar.new()
	radar.setup(course)
	var key: String = Course.KEYS[course.id]+" radar "
	var size := Radar.WIDTH*Radar.DENSITY
	expect(FileAccess.get_file_as_string(Radar.path(course.id)).replace("\r","")==MapCards.radar_svg(course),key+"source")
	expect(radar.texture.get_size()==Vector2(size,size),key+"resolution")
	var image := radar.texture.get_image()
	expect(image.has_mipmaps(),key+"mipmaps")
	expect(image.get_pixel(0,0).a<.01 and image.get_pixel(size-1,size-1).a<.01,key+"transparent corners")
	var tested := 0
	var radius := 0.
	var start := radar.point(course.roads[course.first].frames[0].origin)
	var axis := (radar.chart*course.polylines()[course.first][1]-start).normalized()
	var bar := Vector2(1.,4.)*MapCards.RADAR_TILE+Vector2.ONE*(MapCards.RIM+.35)
	for road in course.roads:
		for frame: Transform3D in road.frames:
			var p := radar.point(frame.origin)
			radius = maxf(radius,p.length())
			var uv := Vector2i(p*Radar.DENSITY+Vector2.ONE*(size*.5))
			var pixel := image.get_pixelv(uv)
			# The stripe crosses the road at right angles. Its alternating
			# cells and the outline are checked separately in test_finish_line.
			var along := absf(axis.dot(p-start))
			var across := absf(axis.cross(p-start))
			var on_ink := (along<=bar.x and across<=bar.y) or pixel.b>.65
			expect(pixel.a>.98 and on_ink,key+"position "+str(tested))
			tested+=1
	expect(radius<=Radar.SAFE_RADIUS+.001 and radius>=61.9,key+"marker clearance")
	print(key,tested," samples, outer radius %.2f"%radius)
	radar.free()


func guide_map(course: Course) -> void:
	race_map(course)
	var guide := Guide.new()
	var card := guide.rebuild(course.id,Course.NAMES.size())
	var layout := MapCards.Layout.new(course)
	var name: String = Course.KEYS[course.id]+" menu "
	expect(card.id==course.id and is_equal_approx(card.length_m,course.length_m),name+"identity")
	expect(card.jumps==course.jumps.size(),name+"ramps")
	expect(layout.lines.size()==course.roads.size(),name+"forks")
	expect(card.diagram.resource_path==layout.svg_path(),name+"diagram")
	expect(card.picture.resource_path=="res://assets/Tracks/preview%d.jpg"%course.id,name+"image")
	expect(FileAccess.get_file_as_string(layout.svg_path()).replace("\r","")==layout.svg(),name+"stale SVG")
	expect(card.diagram.get_size()==Vector2(1280,768),name+"4x diagram")
	expect(card.diagram.get_image().has_mipmaps(),name+"diagram mipmaps")
	expect(is_equal_approx(card.panel_width,layout.card.panel_width),name+"panel")
	expect(card.journey.point_count==layout.card.journey.point_count,name+"arrow count")
	for i in mini(card.journey.point_count,layout.card.journey.point_count):
		expect(card.journey.get_point_position(i).distance_to(layout.card.journey.get_point_position(i))<.001,name+"arrow "+str(i))
	var paths: Array[PackedVector2Array] = []
	var bounds := Rect2()
	for road in course.roads:
		var points := PackedVector2Array()
		for i in road.frames.size():
			if i%4!=0 and i+1!=road.frames.size(): continue
			var p := road.frames[i].origin
			var pt := Vector2(p.x,p.z*.79-p.y*.66)
			if paths.is_empty() and points.is_empty(): bounds.position=pt
			bounds=bounds.expand(pt)
			points.append(pt)
		paths.append(points)
	var grid := paths[course.first]
	var scale := MapCards.Finish.guide_scale(bounds,grid[0],grid[1]-grid[0])
	for road in course.roads:
		var k := road.id
		expect(bool(layout.road_ids[k])==course.main.has(road),name+"main branch "+str(k))
		var projected := PackedVector2Array()
		for point in paths[k]:
			var p := (point-bounds.get_center())*scale
			if projected.is_empty() or p.distance_squared_to(projected[-1])>.024: projected.append(p)
		expect(projected==layout.lines[k],name+"projection "+str(k))
	var n := card.journey.point_count
	expect(n>1 and card.journey.get_point_position(0)==card.journey.get_point_position(n-1),name+"closed loop")
	guide.rebuild((course.id+1)%Course.NAMES.size(),Course.NAMES.size())
	guide.distance=12.
	expect(guide.rebuild(course.id,Course.NAMES.size())==card and guide.distance==0.,name+"return")
	expect(guide.wanted.size()<=7 and guide.cards.size()<=7,name+"bounded prefetch")
	for i in [0,5,10]:
		if i/Guide.GROUP_SIZE!=course.id/Guide.GROUP_SIZE:
			expect(guide.wanted.has(i),name+"group "+str(i))
	guide.rebuild(0,1)
	expect(guide.wanted==[0],name+"locked challenge")
	guide.release_cards()
	expect(not guide.active and guide.cards.is_empty() and guide.wanted.is_empty(),name+"release")
	guide.free()


func runtime(id: int, count: int, extra: int) -> void:
	var key: String = Course.KEYS[id]
	var course := Course.new(id)
	guide_map(course)
	var field := Field.new()
	var valid := field.read(course)
	expect(valid,key+" runtime field")
	if valid:
		expect(field.field.get_layers()==field.points.size() and field.field.has_mipmaps(),key+" light layers")
		expect(field.field.get_width()==Field.SIZE and field.field.get_height()==Field.SIZE,key+" probe size")
	for split in [1,4]:
		var stage := Stage.new()
		root.add_child(stage)
		stage.build(course,2,split)
		for glass: bool in [false,true]:
			if glass and id in [9,13]: continue
			var program := Library.coating(id,glass)
			expect(program!=null,key+" shader file")
			if program==null: continue
			expect(program.code.contains("#define ROAD_STYLE %d\n"%stage.deck.STYLE[id]),key+" coating style")
			expect(program.code.contains("#define COURSE_ID %d\n"%id),key+" coating stage")
			expect(program.code.contains("#define GLAZED")==glass,key+" glass finish")
		var expected := count
		if id==7:
			# The source kit has clamps on two out of three collars.
			# Only seven align with the nine skipped and one bare collar.
			var scenery := stage.scenery
			expect(scenery.dive_omitted.size()==9 and scenery.dive_plain.size()==1,key+" dive rings")
			var omitted := 0
			for position in abyss_run_clamps:
				if not scenery.dive_joint(position): omitted += 1
			expect(omitted==7,key+" unused clamps")
			expected -= omitted
		expect(stage.scenery.detail_count==expected,key+" scenery completeness")
		expect(stage.scenery.collection_count==extra,key+" assembly count")
		expect(stage.scenery.near_detail and stage.scenery.stride==1,key+" near geometry")
		check_leaf_shadows(stage.scenery,key)
		expect(stage.sun.shadow_enabled and stage.sun.directional_shadow_max_distance>=420.,key+" shadows")
		if id in [6,14]:
			var shaded := {}
			for obj in stage.scenery.get_children():
				if obj is not MultiMeshInstance3D: continue
				var kind: Variant = stage.scenery.kit.find_key(obj.multimesh.mesh)
				if kind not in ["Sisal","Calathea"]: continue
				expect(obj.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,key+" missing shadow on "+kind)
				shaded[kind]=true
			expect(shaded.size()==2,key+" terrace plants")
		if valid:
			field.bind_track([stage.deck.surface,stage.deck.glass])
			expect(stage.deck.surface.get_shader_parameter("track_photos")==field.field,key+" light binding")
		if DisplayServer.get_name()!="headless":
			for mat: ShaderMaterial in [stage.deck.surface,stage.deck.glass]:
				expect(mat.get_shader_parameter("wear")==stage.deck.WEAR,key+" wear")
				expect(mat.get_shader_parameter("fields")==stage.deck.FIELDS,key+" mould flow")
				expect(mat.get_shader_parameter("stripe")==Color(stage.deck.STRIPE[id]),key+" race colour")
				expect(mat.get_shader_parameter("bed_normal")!=null,key+" road bump map")
				if mat==stage.deck.glass and id in [9,13]: continue
				expect(mat.shader.code.contains("#define COURSE_ID %d\n"%id),key+" shader variant")
				var slots := mat.shader.get_shader_uniform_list()
				expect(slots.size()>16,key+" active uniforms")
			if id in [6,14]: forest_surfaces(stage,key)
			greenhouse(stage,key,id)
			attachments(stage,key,id)
			volcanic_stage(stage,id)
			observatory_material(stage,id)
			mill_material(stage,id)
			cave_material(stage,id)
			papyrus_material(stage,id)
			if id in [6,12,14]:
				for layer in ["plate_enamel","plate_stamp"]:
					var plate := stage.deck.surface.get_shader_parameter(layer) as Texture2D
					expect(plate!=null and plate.get_size()==Vector2(4096,4096),key+" "+layer)
					expect(plate!=null and plate.resource_path.get_file().begins_with("Quay" if id==12 else "Mill"),key+" die")
			if stage.deck.STORMS.has(id):
				expect(stage.deck.glass.get_shader_parameter("gallery_count")==stage.deck.STORMS[id].size(),key+" cloud masks")
			for mat: ShaderMaterial in stage.scenery.shader_list:
				if mat.shader not in [Miniature.SHADER, Miniature.PETAL]: continue
				var tex := mat.get_shader_parameter("pigment") as Texture2D
				expect(tex!=null and tex.get_width()==2048,key+" detail material")
				if not tex: continue
				var tag := tex.resource_path.get_file().trim_suffix("_diff_2k.jpg")
				loaded_coats[tag]=true
				if tag=="fir_sapling_twigs": expect(mat.get_shader_parameter("sprays")!=null,"Fir branches")
				var slots := Miniature.maps(tag)
				for k: String in slots:
					var bound := mat.get_shader_parameter(k) as Texture2D
					expect(bound!=null and bound.resource_path==slots[k],key+"/"+tag+" "+k)
			var maps_here: Dictionary = stage.scenery.surfaces.active
			expect(maps_here.has("metal_plate_02"),key+" rail material")
			if Library.RELIEF.has(id):
				for rock: String in Library.RELIEF[id]: expect(maps_here.has(rock),key+"/"+rock)
			expect(maps_here.has("aerial_beach_01")==(id in [7,12]),key+" seabed material")
			if id in [7,12]:
				expect(not maps_here.has("aerial_sand"),key+" desert tracks under water")
				seabed_surfaces(stage,key,id)
			for k: String in maps_here: used[k]=true
			# Wildwood combines the rainforest and its timber yard.
			# Allow the shared forest-floor scan only alongside those nine
			# finishes. Unexpected residents elsewhere still fail the test.
			if id==14:
				var allowed := ["mossy_rock","forest_ground_05","forest_leaves_02","bark_brown_02","palm_tree_bark",
					"blue_metal_plate","concrete_wall_004","hinoki_planks","asphalt_track","metal_plate_02"]
				for name in maps_here: expect(name in allowed,key+" unexpected surface "+str(name))
				for name in allowed: expect(maps_here.has(name),key+" missing surface "+str(name))
			else:
				expect(maps_here.size()<10,key+" too many resident sets")
			if id not in [2,4]: expect(stage.panorama.get_shader_parameter("cloud_bank")!=null,key+" sky")
		stage.free()


func weather_fields() -> void:
	for sector: int in Roads.STORMS:
		for n in Roads.STORMS[sector].size():
			var extent := Storm.box(Roads.STORMS[sector][n])
			var size := Storm.dimensions(extent)
			for mip in Storm.LEVELS:
				var cloud := Storm.load_level(sector,n,extent,mip)
				var label := "%s, mip %d"%[Storm.path(sector,n),mip]
				expect(cloud!=null,label)
				if cloud:
					var pixels := Vector3i(cloud.get_width(),cloud.get_height(),cloud.get_depth())
					expect(pixels==size and cloud.get_format()==Image.FORMAT_RGBA8,label+" grid")
					if DisplayServer.get_name()!="headless":
						var slices := cloud.get_data()
						expect(slices.size()==size.z,label+" all slices")
						if slices.size()==size.z:
							# The bore must stay open in the middle even on the coarsest grid.
							var image: Image=slices[size.z>>1]
							var cx := size.x>>1
							var cy := size.y>>1
							expect(image.get_pixel(cx,cy).r<.005,label+" open core")
							var peak := 0.
							var light := 0.
							for x in size.x:
								var v := image.get_pixel(x,cy)
								peak=maxf(peak,v.r)
								if v.r>.16: light=maxf(light,v.g)
							expect(peak>.38 and light>.16,label+" illuminated storm")
				size/=2


func shader_list(folder: String, paths: Dictionary) -> void:
	for item in DirAccess.get_files_at(folder):
		if item.ends_with(".gdshader"): paths[folder.path_join(item)] = true
	for item in DirAccess.get_directories_at(folder):
		shader_list(folder.path_join(item),paths)


func baker_sources() -> void:
	if not FileAccess.file_exists("res://project.godot"): return
	# A program referenced only by a GDScript won't reach the PC baker.
	var missing := {}
	for part in ["world","menu","race"]: shader_list("res://"+part,missing)
	var bank := load("res://world/material_bank.tres") as Resource
	expect(bank!=null and bank.has_meta("materials"),"Missing shader bank")
	if bank==null or not bank.has_meta("materials"): return
	var entries: Array = bank.get_meta("materials")
	expect(entries.size()==missing.size(),"Outdated shader bank, run Art/Environment/coatings.py")
	for mat: ShaderMaterial in entries:
		if mat and mat.shader:
			expect(missing.erase(mat.shader.resource_path),"Unexpected "+mat.shader.resource_path)
		else:
			expect(false,"Empty shader slot")
	for path in missing: expect(false,"Not prepared for export: "+path)
	print(entries.size()," registered material shaders")


func garage_finishes() -> void:
	if DisplayServer.get_name()=="headless": return
	Profile.testing=true
	Profile.loaded=true
	var garage := Showroom.new()
	root.add_child(garage)
	garage.show_car(19)
	garage.show_car(13)
	garage.set_process(false)
	var reduced: WeakRef
	for level: int in [0,2,1,3,2]:
		Quality.select(level,Profile.settings)
		garage.quality()
		var pearl := Quality.texture(Vehicle.PEARL,Profile.settings.quality)
		var weave := Quality.texture(Vehicle.WEAVE,Profile.settings.quality)
		if level==0: reduced = weakref(pearl)
		var side := 1024 if level==0 else 2048
		for tex in [pearl,weave]:
			expect(tex.get_size()==Vector2(side,side),"Finish resolution %d"%level)
		for car: Vehicle in garage.rigs.values():
			expect(not car.enamel.is_empty(),"No enamel")
			for mat: ShaderMaterial in car.enamel:
				expect(mat.get_shader_parameter("pearl")==pearl,"Duplicate or stale paint")
				expect(mat.get_shader_parameter("weave")==weave,"Duplicate or stale carbon")
			for piece: MeshInstance3D in car.body.find_children("*","MeshInstance3D",true,false):
				expect(is_equal_approx(piece.lod_bias,car.detail_bias()),"Stale geometry in garage")
		await process_frame
	garage.queue_free()
	await process_frame
	await process_frame
	expect(reduced != null and reduced.get_ref()==null,"Reduced texture retained after preset change")
	Quality.restore()


func streaks(img: Image,y: int,threshold: float) -> PackedFloat32Array:
	var start := -1
	var centers := PackedFloat32Array()
	for x in img.get_width():
		if img.get_pixel(x,y).a>threshold:
			if start<0:start=x
		elif start>=0:
			centers.append((x+start-1)*.5)
			start=-1
	return centers


func projections() -> void:
	# Measure the real alpha channel, before glow. On a glass road the
	# gaps are fully transparent and the three lenses align to the foot.
	var packed := load("res://assets/Scenery/Worlds.glb") as PackedScene
	var gallery := packed.instantiate() as Node3D
	var screen := SubViewport.new()
	screen.own_world_3d=true
	screen.transparent_bg=true
	screen.size=Vector2i(640,400)
	screen.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(screen)
	var lens := Camera3D.new()
	screen.add_child(lens)
	lens.set_orthogonal(7.,.1,500.)
	lens.position=Vector3(0.,4.395,22.)
	lens.make_current()
	var mesh := MeshInstance3D.new()
	screen.add_child(mesh)
	var mat := ShaderMaterial.new()
	mat.shader=load("res://world/guide.gdshader")
	mat.set_shader_parameter("tint",Color("40ff26"))
	mesh.material_override=mat
	for label: String in ["RightGuide","LeftGuide"]:
		mesh.mesh=gallery.find_child(label,true,false).mesh
		var right := label=="RightGuide"
		for ribbon: bool in [false,true]:
			mat.set_shader_parameter("ribbon",ribbon)
			for stamp: float in [0.,.752,3.126,12.531]:
				mat.set_shader_parameter("wind",stamp)
				for k in 2:await RenderingServer.frame_post_draw
				var img := screen.get_texture().get_image()
				var mid := 210 if ribbon else 193
				var shift := 56
				var row := streaks(img,mid, .62)
				var high := streaks(img,mid-shift,.62)
				var low := streaks(img,mid+shift,.62)
				var sources := streaks(img,359,.54)
				var field := str([label,ribbon,stamp])
				expect(row.size()==3 and high.size()==3 and low.size()==3,field+" three complete chevrons")
				if row.size()==3 and high.size()==3 and low.size()==3:
					for i in 3:
						var delta := row[i]-.5*(high[i]+low[i])
						expect((delta>30. if right else delta< -30.),field+" turn direction")
						expect(absf(high[i]-low[i])<3.,field+" matching arms")
					expect(absf(row[2]-row[0]-324.)<4.,field+" spacing")
				expect(sources.size()==3,field+" light count")
				if sources.size()==3:
					for i in 3:
						expect(absf(sources[i]-(319.5+96.*(i-1)))<2.,field+" lens position")
				# Check the gaps between strokes and the full two side edges.
				var edge := 0.
				for y in range(39,360,3):
					for x in [39,40,599,600]:edge=maxf(edge,img.get_pixel(x,y).a)
				expect(edge<.047,field+" transparent outer edge")
				if row.size()==3:
					for j in 2:
						var pixel := img.get_pixel(roundi((row[j]+row[j+1])*.5),mid)
						expect(pixel.a<.14,field+" transparent background")
	screen.free()
	gallery.free()


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	Quality.restore()
	baker_sources()
	if DisplayServer.get_name()!="headless": await projections()
	weather_fields()
	await garage_finishes()
	wood_charts()
	surface_sets()
	sources()
	for id in Course.NAMES.size():
		var count := review_layout(id)
		var extra := review_layout(id,"-collection")
		runtime(id,count,extra)
		print(Course.KEYS[id]," ",count," + ",extra," instances")
		await process_frame
	expect(libraries.size()==9 and all_shapes.size()>=123,"Library count")
	expect(components==27 and triangles>=567000,"All source triangles retained for close-ups")
	for tag: String in Miniature.FINISH:
		expect(coatings.has(tag),"Unassigned "+tag)
		if DisplayServer.get_name()!="headless": expect(loaded_coats.has(tag),"Not bound "+tag)
	print(triangles," original collection triangles, ",components," textured parts")
	for key: String in all_shapes: expect(seen.has(key),key+" unused model")
	if DisplayServer.get_name()!="headless":
		for key: String in Library.TILE: expect(used.has(key),key+" unused textures")
	print("%d scene and material checks, %d failures. %d maps, %d skies, %d kits, %d models, %d instances"%[checks,failures,maps+detail_maps.size(),skies,libraries.size(),all_shapes.size(),copies])
	quit(1 if failures else 0)
