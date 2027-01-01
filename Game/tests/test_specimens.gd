extends SceneTree
## Inspect the actual runtime batches. Optionally pass the exact transforms
## to the offline driving-envelope check, including ground-adjusted roots.
const Types = preload("res://world/specimens.gd")
const Landscape = preload("res://world/landscape.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Quality = preload("res://core/quality.gd")
var checks := 0
var failures := 0
var output := ""
var seen := {}


func expect(ok: bool,label: String) -> void:
	checks+=1
	if ok: return
	if failures<12: push_error(label)
	failures+=1


func counts(code: String) -> Dictionary:
	var result := {}
	for suffix: String in [code+".scape","Detail/"+code+".decor"]:
		var file := FileAccess.open("res://assets/Scenery/"+suffix,FileAccess.READ)
		file.seek(4)
		var data: Dictionary = JSON.parse_string(file.get_buffer(file.get_32()).get_string_from_utf8())
		var props: Dictionary = data.get("table",data.get("models"))
		if data.has("table") and Types.MINERALS.has(code):
			var batches := {}
			var total := 0
			for family: String in props:
				var count := int(props[family])
				var rows := file.get_buffer(48*count).to_float32_array()
				if Types.MINERALS[code].has(family):
					Types.mineral_batches(code,family,rows,batches)
					total+=count
			for label: String in batches:
				props[label]=batches[label].size()/12.
				total-=int(props[label])
			expect(total==0,code+" retained rock placements")
		if data.has("models"):
			for name: String in props.keys():
				var n := int(props[name][0])
				var rows := file.get_buffer(48*n).to_float32_array()
				if not Types.CRESTS.has(name): continue
				var parts := Types.crest_rows(name,rows)
				expect(parts[0].size()+parts[1].size()==n*12,code+" retained "+name)
				expect(not parts[0].is_empty() and not parts[1].is_empty(),code+" mixed "+name)
				props[Types.CRESTS[name]]=[parts[0].size()/12]
		file.close()
		for kind: String in Types.TYPES:
			var source := kind
			for assembly: String in Types.ATTACHMENTS:
				if kind in Types.ATTACHMENTS[assembly]: source=assembly
			if not props.has(source): continue
			if kind=="Shuttle" and code in ["vc1","vc2"]:
				# These slots use the airborne passenger kit. test_airways checks every flight.
				continue
			var n := int(props[source] if props[source] is float else props[source][0])
			for role: String in Types.TYPES[kind][1]:
				result[kind+"/"+role]=n*Types.members(kind).size()
	return result


func verify_craft(info: Dictionary,mat: ShaderMaterial,attr: Array) -> void:
	var tag: String=info.key
	var address: PackedVector2Array=attr[Mesh.ARRAY_TEX_UV2]
	var colours: PackedColorArray=attr[Mesh.ARRAY_COLOR]
	var points: PackedVector3Array=attr[Mesh.ARRAY_VERTEX]
	var coords: PackedVector2Array=attr[Mesh.ARRAY_TEX_UV]
	var expected := 12 if info.name=="comms-satellite" else (8 if info.name=="speedboat" else 9)
	expect(info.lods.size()==3 and info.maps.size()==expected,tag+" complete finishes")
	expect(mat.shader==Types.FLEET,tag+" shader")
	var start := 0
	for lod in info.lods.size():
		var until := start+int(info.lods[lod].vertices)
		var rotors := {}
		var cells := 0
		var engine := 0
		var windows := 0
		for i in range(start,until):
			var flags := address[i].round()
			if flags.x<0. or flags.x>7. or flags.y<0. or flags.y>1023. or roundi(colours[i].a*2.)!=lod:
				expect(false,tag+" coating at "+str(i))
				break
			var p := points[i]
			match int(flags.x):
				1:
					cells+=1
					if not coords[i].is_equal_approx(coords[i].round()) and coords[i].distance_to(coords[i].round())>.003:
						expect(false,tag+" solar panel chart")
						break
				4: windows+=1
				5,6:
					var main := flags.x==5.
					var centre := Vector2(.78,.15) if main else Vector2(.98,.35)
					var pos := Vector2(absf(p.x),p.y if main else p.z)
					if pos.distance_to(centre*5.05)>.975:
						expect(false,tag+" rotor outside its shroud")
						break
					rotors[Vector2(signf(p.x),flags.x)]=true
				7: engine+=1
		match info.name:
			"comms-satellite": expect(cells==48,tag+" six panels, both faces")
			"speedboat": expect(windows>0,tag+" front screen")
			"submersible": expect(rotors.size()==4 and windows>0,tag+" four propellers and dome")
			"scifi-fighter": expect(windows>0 and engine>0,tag+" cockpit and engine liners")
		start=until


func inspect_plants(meta: Dictionary,mat: ShaderMaterial,stream: Array) -> void:
	var tag: String=meta.key
	var points: PackedVector3Array=stream[Mesh.ARRAY_VERTEX]
	var chart: PackedVector2Array=stream[Mesh.ARRAY_TEX_UV]
	var move: PackedVector2Array=stream[Mesh.ARRAY_TEX_UV2]
	var offset := 0
	var solid: bool=meta.slot=="fronds"
	var reed: bool=meta.name=="reed"
	var pine: bool=meta.name=="pruned-garden-pine"
	var seaweed: bool=meta.name=="kelp-seaweed"
	expect(meta.lods.size()==3,tag+" detailed, middle and distant")
	if solid:
		expect(mat.shader==Types.SEABED and not meta.mask and meta.maps.size()==3,tag+" solid fronds")
		if not reed: expect(mat.get_shader_parameter("water_pattern")!=null,tag+" moving caustics")
	else:
		expect(mat.shader==Types.NEEDLES and meta.mask,tag+" cutout")
		expect(meta.maps.pigment=="Needles.png" and meta.maps.relief_map=="NeedlesLight.png",tag+" paired needle atlas")
	for lod in meta.lods.size():
		var until := offset+int(meta.lods[lod].vertices)
		var cells := {}
		var contact := 0
		var tips := 0
		var valid := true
		for i in range(offset,until):
			if solid:
				var p := points[i]
				var uv := chart[i]
				valid=valid and uv.x>=-.001 and uv.y>=-.001 and uv.x<=1.001 and uv.y<=1.001
				var t := clampf((p.y-(.084 if reed else (.97 if seaweed else 3.14)))/(4.11 if reed else (14.97 if seaweed else 11.16)),0.,1.)
				valid=valid and absf(move[i].y-t)<.001 and absf(move[i].x-smoothstep(0.,1.,t))<.001
				if p.y<0. and move[i].x==0.: contact+=1
				if p.y>(3.6 if reed else 13.) and move[i].x>.90: tips+=1
			else:
				var tile := Vector2i((chart[i]*4.).floor())
				valid=valid and tile.x in ([0,1] if pine else [2,3]) and tile.y in [0,1,2,3]
				cells[tile]=true
		expect(valid,tag+" mapped corners "+str(lod))
		if solid:
			expect(contact>6 and tips>6,tag+" fixed roots and flexible tips "+str(lod))
			expect(meta.lods[lod].indices>=3*([14000,6000,2000] if reed else [16000,6000,2000])[lod],tag+" full geometry "+str(lod))
		else:
			expect(cells.size()>=(8 if lod==0 else 2),tag+" chart variety "+str(lod))
		offset=until


func verify_model(shape: ArrayMesh,mat: ShaderMaterial,tag: String) -> void:
	var info: Dictionary = shape.get_meta("specimen")
	var box := shape.custom_aabb
	expect(info.key==tag and box.size.x>0. and box.size.y>0. and box.size.z>0.,tag+" imported")
	var attr := shape.surface_get_arrays(0)
	var positions: PackedVector3Array = attr[Mesh.ARRAY_VERTEX]
	var number := 0
	var last := 2147483647
	for layer: Dictionary in info.lods:
		expect(layer.vertices>0 and layer.indices>0 and layer.indices<last,tag+" index count")
		last=int(layer.indices)
		number+=int(layer.vertices)
	expect(positions.size()==number,tag+" vertex count")
	var address: PackedVector2Array = attr[Mesh.ARRAY_TEX_UV2]
	var normal: PackedVector3Array = attr[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = attr[Mesh.ARRAY_TEX_UV]
	var tangents: PackedFloat32Array = attr[Mesh.ARRAY_TANGENT]
	expect(normal.size()==number and address.size()==number and uv.size()==number and tangents.size()==4*number,tag+" streams")
	for j in number:
		if not box.grow(.015).has_point(positions[j]) or not normal[j].is_normalized() or not uv[j].is_finite():
			expect(false,tag+" attribute "+str(j))
			break
	if DisplayServer.get_name()!="headless":
		var levels: Array = RenderingServer.mesh_get_surface(shape.get_rid(),0).get("lods",[])
		if shape.has_meta("form_cut") or mat.get_meta("kind") in Types.ATTACHMENTS.GardenIsland or info.name=="snowy-spruce":
			var changes:=1 if info.name=="snowy-spruce" and info.slot!="snow" else 2
			expect(levels.size()==2*changes and shape.has_meta("overlap"),tag+" paired LOD transitions")
			for j in changes:
				var count:=int(info.lods[j].indices)+int(info.lods[j+1].indices)
				var width:=4 if number>65536 else 2
				expect(levels[2*j].index_data.size()==count*width and levels[2*j+1].index_data.size()==int(info.lods[j+1].indices)*width,tag+" complete pair "+str(j))
		else:
			expect(levels.size()+1==info.lods.size(),tag+" native LOD buffers")
		var maps: Dictionary = info.spring if mat.get_meta("kind")=="IslandMaple" and info.has("spring") else info.maps
		for param: String in maps:
			var tex := mat.get_shader_parameter(param) as Texture2D
			expect(tex!=null and tex.resource_path==Types.PATH+maps[param],tag+" "+param)
	if info.slot=="fronds" or (info.slot=="leaves" and info.name in ["pruned-garden-pine","juniper-shrub"]):
		inspect_plants(info,mat,attr)
	if info.name=="snowy-spruce":
		expect(info.lods.size()==3 and is_equal_approx(info.lods[1].cut,.018) and is_equal_approx(info.lods[2].cut,.06),tag+" linked snow levels")
		expect(mat.get_shader_parameter("species")==6 and is_equal_approx(mat.get_shader_parameter("sway"),.14),tag+" uniform wind across materials")
	if info.slot=="snow":
		expect(mat.shader==Types.FROST and info.mask,tag+" masked real snow")
		var offsets:=0
		for i in 3:
			var size: int=12-3*i
			var groups: int=[1381,518,518][i]
			var apex: int=[41,22,22][i]
			var distinct:={}
			var aligned:=true
			var coat: PackedColorArray=attr[Mesh.ARRAY_COLOR]
			for j in groups:
				var origin:=offsets
				var width:=9 if i==2 and j in [457,511] else size
				var block:=Vector2i((uv[origin]*4.).floor())
				distinct[block]=true
				for v in range(origin,origin+width):
					if Vector2i((uv[v]*4.).floor())!=block or coat[v].a>.19: aligned=false
				offsets+=width
			var tip:=offsets
			for v in range(tip,tip+apex):
				if coat[v].a<.99:aligned=false
			offsets=tip+apex
			expect(aligned and distinct.size()==16,tag+" continuous branch masks LOD "+str(i))
		expect(offsets==number,tag+" complete snow cover")
	if info.slot=="hull": verify_craft(info,mat,attr)
	if info.slot=="meteor":
		var family: String=mat.get_meta("kind")
		var slot: int=Types.TYPES[family][4]
		expect(mat.shader in [Types.MINERAL,preload("res://world/mineral_near.gdshader")],tag+" standard or camera-safe rock material")
		expect(slot in [41,42,43] and int(mat.get_shader_parameter("species"))==slot,tag+" unique fragment palette")
		expect(info.lods.size()==3 and info.maps.size()==9,tag+" complete maps")
		var pigments: PackedColorArray=attr[Mesh.ARRAY_COLOR]
		var first := 0
		for i in info.lods.size():
			var stop := first+int(info.lods[i].vertices)
			var valid := true
			for j in range(first,stop):
				if absf(pigments[j].a-i*.5)>.006: valid=false
			expect(valid,tag+" triangle chart "+str(i))
			first=stop
		if DisplayServer.get_name()!="headless":
			var grain:=mat.get_shader_parameter("detail_normal") as Texture2D
			expect(grain!=null and grain.resource_path.contains("/rock_face_03/"),tag+" crack relief")
	if not info.has("animation"): return
	var sheet := shape.get_meta("motion_sheet") as Image
	var w := sheet.get_width()
	var f := int(info.animation.frames)
	expect(sheet.get_format()==Image.FORMAT_RGBAH and sheet.get_height()==2*(f+1)*ceili(float(number)/w),tag+" motion dimensions")
	if DisplayServer.get_name()!="headless":
		expect(mat.get_shader_parameter("motion_sheet") is Texture2D,tag+" animation uploaded")
	var travel := 0.
	for i in number:
		var col := i%w
		var row := i/w*(f+1)
		if Vector2(col,i/w)!=address[i].round():
			expect(false,tag+" clip address failure")
			break
		var sample_a := sheet.get_pixel(col,row)
		var sample_b := sheet.get_pixel(col,row+f)
		var sample_c := sheet.get_pixel(col,row+f/2)
		if sample_a!=sample_b:
			expect(false,tag+" open motion seam")
			break
		var rest := Vector3(sample_a.r,sample_a.g,sample_a.b)
		if rest.distance_to(positions[i])>.032:
			expect(false,tag+" pose and geometry do not match")
			break
		travel=maxf(travel,rest.distance_to(Vector3(sample_c.r,sample_c.g,sample_c.b)))
	expect(travel>.006,tag+" moving silhouette")
	print(tag," ",number," vertex paths, ",f," frames, displacement ",snappedf(travel,.001))


const WATER_SAMPLES := 256


func check_swim(code: String,kind: String,guest: Types.Swimmer,poses: PackedFloat32Array) -> void:
	var period := guest.route.y
	var initial := guest.frame(0.)
	expect(guest.transform.is_equal_approx(initial),code+" "+kind+" current starts in phase")
	expect(initial.origin.distance_to(guest.frame(period).origin)<.001,code+" "+kind+" closed route")
	expect(initial.basis.is_equal_approx(guest.frame(period).basis),code+" "+kind+" closed bank")
	for j in WATER_SAMPLES:
		var t := period*j/WATER_SAMPLES
		var m := guest.frame(t)
		var ahead := guest.frame(t+.024).origin-guest.frame(t-.024).origin
		expect(m.is_finite() and m.basis.determinant()>0.,code+" "+kind+" finite orbit")
		expect(-m.basis.z.normalized().dot(ahead.normalized())>.9999,code+" "+kind+" facing current")
		if output.is_empty() or DisplayServer.get_name()=="headless": continue
		for i in guest.multimesh.instance_count:
			var pose := m*guest.multimesh.get_instance_transform(i)
			poses.append_array(PackedVector3Array([pose.basis.x,pose.basis.y,pose.basis.z,pose.origin]).to_byte_array().to_float32_array())


func examine(id: int,coarse := false) -> void:
	var code: String = Course.KEYS[id]
	var expected := counts(code)
	if expected.is_empty(): return
	var scene := Landscape.new()
	root.add_child(scene)
	scene.build(Course.new(id),0 if coarse else 2,4 if coarse else 1)
	if Types.MINERALS.has(code):
		expect(scene.stride==(2 if coarse else 1),code+" matching terrain resolution")
	var poses := {}
	var paths := {}
	var groups := {}
	var loaded := {}
	for batch in scene.get_children():
		if batch is not MultiMeshInstance3D: continue
		var mesh: ArrayMesh = batch.multimesh.mesh as ArrayMesh
		if not mesh or not mesh.has_meta("specimen"): continue
		var mat := batch.material_override as ShaderMaterial
		var kind: String = mat.get_meta("kind")
		var info: Dictionary = mesh.get_meta("specimen")
		var tag := kind+"/"+str(info.slot)
		expect(expected.has(tag),code+" unexpected "+tag)
		var count: int = batch.multimesh.instance_count
		expected[tag]-=count
		var spec: Array = Types.TYPES[kind]
		if not seen.has(info.key) or (info.has("spring") and not seen.has(kind)):
			if info.has("spring"): seen[kind]=true
			verify_model(mesh,mat,info.key)
			seen[info.key]=true
		expect(info.name==spec[0] and mat in scene.shader_list and batch.lod_bias>0.,code+" "+tag+" binding")
		var prop := [kind,batch.custom_aabb,batch.visibility_range_end,batch.lod_bias]
		groups[prop]=int(groups.get(prop,0))+1
		if info.slot!=spec[1][0]: continue
		if not poses.has(kind): poses[kind]=PackedFloat32Array()
		var list: PackedFloat32Array = poses[kind]
		if batch is Types.Swimmer:
			expect(Types.ROUTES.has(kind) and not paths.has(kind),code+" "+kind+" only one current")
			paths[kind]=PackedFloat32Array()
			check_swim(code,kind,batch,paths[kind])
		# The dummy rendering server returns identity for every instance.
		for i in count if DisplayServer.get_name()!="headless" else 0:
			var pose: Transform3D = batch.multimesh.get_instance_transform(i)
			expect(pose.is_finite() and pose.basis.determinant()>0.,code+" "+tag+" pose")
			if kind=="Shuttle": expect(pose.basis.y.y>=0.,code+" upright aircraft")
			if info.slot=="hull":
				var travel: float={"Lifeboat":2.02,"Shuttle":11.75,"Orbiter":5.86,"Nautilus":4.86}[kind]
				var envelope := (pose*mesh.custom_aabb).grow(travel*pose.basis.y.length())
				expect(batch.custom_aabb.grow(.02).encloses(envelope),code+" "+tag+" flight volume")
			if kind in Types.ATTACHMENTS.GardenIsland:
				var meta: Color = batch.multimesh.get_instance_custom_data(i)
				var family := Types.members(kind)
				var member: Transform3D = family[i%family.size()]
				var garden := pose*member.affine_inverse()
				expect(Vector2(meta.r,meta.g).distance_to(Vector2(garden.origin.x,garden.origin.z))<.003,code+" "+tag+" island phase")
				var inverse := Basis(Vector3.UP,-meta.a).scaled(Vector3.ONE*meta.b)
				expect((member.basis*inverse).is_equal_approx(Basis.IDENTITY),code+" "+tag+" shared lift")
			var b := pose*mesh.custom_aabb
			expect(batch.custom_aabb.grow(.05).encloses(b),code+" "+tag+" motion bounds")
			if not output.is_empty():
				pose=batch.transform*pose
				list.append_array(PackedVector3Array([pose.basis.x,pose.basis.y,pose.basis.z,pose.origin]).to_byte_array().to_float32_array())
		loaded[kind]=int(loaded.get(kind,0))+count
	if id in [7,12]:
		expect(loaded.get("Nautilus",0)==7,code+" seven fixed research sites")
		var fauna := {}
		for family: String in Types.MARINE:
			if loaded.has(family): fauna[family]=loaded[family]
		var planned := {"MoonRay":1,"BannerFish":3,"NightBells":1} if id==7 else {"GreenTurtle":1}
		expect(fauna==planned,code+" isolated wildlife, found "+str(fauna))
		expect(paths.size()==scene.visitors.size(),code+" all currents exercised")
	for tag: String in expected: expect(expected[tag]==0,code+" "+tag+" population "+str(expected[tag]))
	for prop: Array in groups: expect(groups[prop]==Types.TYPES[prop[0]][1].size(),code+" "+str(prop[0])+" matching cells")
	if not output.is_empty():
		for kind: String in poses:
			if coarse and kind not in ["SandSlabs","GneissBank"]: continue
			var ext := ".coarse" if coarse else ".poses"
			var file := FileAccess.open(output.path_join(code+"-"+kind+ext),FileAccess.WRITE)
			file.store_buffer(poses[kind].to_byte_array())
			file.close()
			if paths.has(kind):
				file=FileAccess.open(output.path_join(code+"-"+kind+".swim"),FileAccess.WRITE)
				file.store_buffer(paths[kind].to_byte_array())
			file.close()
	print(code," coarse" if coarse else ""," groups ",groups.size()," members ",loaded)
	scene.free()


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	run.call_deferred()


func run() -> void:
	Quality.restore()
	if "--specimen-layout" in OS.get_cmdline_user_args():
		if DisplayServer.get_name()=="headless":
			push_error("A graphics device is required to export effective instance transforms")
			quit(1)
			return
		var work := OS.get_environment("WR_KIT")
		if work.is_empty(): work=ProjectSettings.globalize_path("res://../Build/Work26/FieldTrip")
		output=work.path_join("assemblies")
		DirAccess.make_dir_recursive_absolute(output)
	for id in Course.KEYS.size():
		examine(id)
		await process_frame
		# Loose slabs follow the actual terrain mesh of the active preset.
		if Types.MINERALS.has(Course.KEYS[id]):
			examine(id,true)
			await process_frame
	var species := {}
	for entry: Array in Types.TYPES.values():
		for role: String in entry[1]: species[entry[0]+"-"+role]=true
	for kind: String in ["RedMaple","IslandMaple"]:
		expect(seen.has(kind),kind+" separate seasonal coating")
		seen.erase(kind)
	expect(species.size()==seen.size(),"All species used during races")
	print("%d parts, %d habitat checks, %d failures."%[seen.size(),checks,failures])
	await Profile.close_game(self,1 if failures else 0)
