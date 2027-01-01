extends SceneTree
## Build real race geometry with the dummy display, or check a range of IDs
## from a packaged build. No display, profile writes or player interaction.
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Stage = preload("res://race/stage.gd")
const Flyby = preload("res://race/flyby.gd")
const Field = preload("res://world/radiance.gd")
const Radar = preload("res://ui/radar.gd")
const Card = preload("res://menu/track_card.gd")
const Props = preload("res://race/objects.gd")
var failures := 0
var checks := 0
const Types = preload("res://world/specimens.gd")
var snapshots := {}
var target := ""


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if failures<18: push_error(reason)
	failures+=1


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	run.call_deferred()


func check_passages(key: String,scene: Node3D) -> void:
	# Headless runs normally skip the geometry payload. Validate it in the
	# exported pack too, where a missing file or stale fork matters most.
	var source:=FileAccess.open("res://assets/Scenery/Passes/"+key+".scape",FileAccess.READ)
	expect(source!=null,key+" missing passages")
	if not source:return
	expect(source.get_buffer(4).get_string_from_ascii()=="WRA1",key+" passage format")
	var header:Dictionary=JSON.parse_string(source.get_buffer(source.get_32()).get_string_from_utf8())
	expect(header.track==key and absf(float(header.length)-scene.course.length_m)<.02,key+" passage survey")
	var rooms:Array=scene.arcades.rooms
	expect(rooms.size()>=2 and rooms.size()==header.rooms.size() and rooms.size()==scene.arcades.shelters.size(),key+" loaded passages")
	var fork_count:=0
	var mechanisms:=0
	var bytes:=0
	for room:Dictionary in rooms:
		if room.branch:fork_count+=1
		expect(not room.shade.is_empty() and not room.groups.is_empty(),key+" "+room.title+" cover")
		for row:Array in room.intervals:
			var edge=scene.course.roads[int(row[0])]
			expect(row[1]>=0. and row[1]<row[2] and row[2]<=edge.length+.02,key+" "+room.title+" attachment")
		expect(room.motion.size()<=16 and (not room.stone or room.motion.is_empty()),key+" motion table")
		mechanisms+=int(not room.motion.is_empty())
		for motion:Array in room.motion:
			var shaft:=Vector3(motion[4],motion[5],motion[6])
			expect(motion[0] in ["fan","orbit","mill","rail"] and shaft.is_normalized() and absf(motion[7])>.2,key+" shaft and speed")
		for batch:Array in room.groups:
			expect(int(batch[0]) in [0,1],key+" "+room.title+" hardware tier")
			bytes+=32+40*int(batch[1])+4*int(batch[2])
	expect(fork_count>0,key+" sheltered junction")
	var block:=source.get_buffer(source.get_length()-source.get_position())
	source.close()
	expect(bytes==int(header.bytes) and block.decompress(bytes,FileAccess.COMPRESSION_DEFLATE).size()==bytes,key+" passage vertices and indices")
	if DisplayServer.get_name()!="headless":
		expect(scene.arcades.count>=rooms.size() and scene.arcades.triangles>0,key+" visible passages")
		var running:=0
		for surface:ShaderMaterial in scene.shader_list:
			if surface.shader!=scene.arcades.FINISH:continue
			var pivots=surface.get_shader_parameter("pivots")
			if not pivots is PackedVector4Array or pivots.is_empty():continue
			var axes:PackedVector4Array=surface.get_shader_parameter("drive_axes")
			if axes.is_empty() or axes[0].w==0.:continue
			expect(axes.size()==16 and pivots.size()==16,key+" loaded shafts")
			running+=1
		expect(mechanisms==running,key+" shared moving surfaces")


func check_floor(key:String,scene:Node3D) -> void:
	var real:=DisplayServer.get_name()!="headless"
	var land:bool=not scene.heights.is_empty()
	var source:="res://assets/Scenery/Survey/"+key+".wth"
	expect(FileAccess.file_exists(source)==land,key+" terrain survey")
	if real:
		expect((scene.watershed!=null)==land,key+" non-repeating field active")
		expect(scene.has_node("RockShelter")==land,key+" conservative terrain occlusion")
	if not land:return
	var survey:=FileAccess.open(source,FileAccess.READ)
	if not survey:return
	var side:int=(scene.tile_count-1)*2+1
	expect(survey.get_buffer(4).get_string_from_ascii()=="WRH2" and survey.get_16()==side and survey.get_16()==2,key+" physical survey size")
	if real:expect(scene.watershed.get_width()==side and scene.watershed.get_image().has_mipmaps(),key+" mipmapped valley")
	if scene.course.id not in [8,11]:return
	var primary:=FileAccess.open("res://assets/Scenery/"+key+".scape",FileAccess.READ)
	primary.seek(4)
	var info:Dictionary=JSON.parse_string(primary.get_buffer(primary.get_32()).get_string_from_utf8())
	var installed:=0
	var extended:=0
	for kind:String in info.table:
		var count:=int(info.table[kind])
		if not scene.FOOTINGS.has(kind):
			primary.seek(primary.get_position()+48*count)
			continue
		var m:=primary.get_buffer(48*count).to_float32_array()
		var base:Vector4=scene.FOOTINGS[kind]
		for i in range(0,m.size(),12):
			var t:=Transform3D(Vector3(m[i],m[i+1],m[i+2]),Vector3(m[i+3],m[i+4],m[i+5]),Vector3(m[i+6],m[i+7],m[i+8]),Vector3(m[i+9],m[i+10],m[i+11]))
			var extension:float=scene.footing(t,base)
			installed+=1
			if extension>0.:extended+=1
			var buried:=true
			for sx in [-1,0,1]:
				for sz in [-1,0,1]:
					var toe:=t*Vector3(sx*base.x,base.z-extension,sz*base.y)
					var grade:float=scene.ground_at(toe)
					if is_finite(grade) and grade<toe.y-.01:buried=false
			expect(buried,key+" "+kind+" seated on the dune")
	expect(installed>0 and extended>0,key+" sandstone footings")


func check_dressing(key: String,scene: Node3D) -> void:
	check_passages(key,scene)
	var primary := FileAccess.open("res://assets/Scenery/"+key+".scape",FileAccess.READ)
	primary.seek(4)
	var info: Dictionary=JSON.parse_string(primary.get_buffer(primary.get_32()).get_string_from_utf8())
	var size := int(info.size)
	var positions := 0
	for kind: String in info.table:
		var count := int(info.table[kind])
		positions+=count
		var high := int(info.elevated.get(kind,0))
		expect(high>=0 and high<=count,key+" elevated "+kind)
	var shade := int(info.occlusion)*int(info.occlusion)
	var length := primary.get_position()+48*positions+shade+(4-shade%4)%4+8*size*size
	expect(primary.get_length()==length and int(info.deposition)==size,key+" complete terrain, deposition and contact fields")
	primary.close()
	expect(info.regions.size()==4 and not info.signatures.is_empty(),key+" landscape districts")
	for sector: Array in info.regions:
		expect(not sector[0].is_empty() and sector[1]>=0 and sector[1]<=scene.course.length_m+1.,key+" district address")
	if size:
		var material_found := false
		for mat: ShaderMaterial in scene.shader_list:
			if mat.shader!=scene.bedrock or mat.get_shader_parameter("terrain")!=true: continue
			var sheet := mat.get_shader_parameter("deposits") as Texture2D
			material_found=mat.get_shader_parameter("toured_surface")==true and sheet and sheet.get_width()==size and sheet.get_height()==size
		expect(material_found,key+" terrain material coverage")
	var annex := FileAccess.open("res://assets/Scenery/Detail/"+key+".decor",FileAccess.READ)
	annex.seek(4)
	var props: Dictionary=JSON.parse_string(annex.get_buffer(annex.get_32()).get_string_from_utf8())
	annex.close()
	expect(props.palette==info.accent and not props.annex.is_empty(),key+" finish")
	for model: String in props.annex:
		expect(props.models.has(model) and scene.has_node(NodePath(model)),key+" installed "+model)
	if key.begins_with("o"):
		var instrument := scene.get_node_or_null("Orrery") as MultiMeshInstance3D
		expect(instrument!=null and instrument.extra_cull_margin>=10. and instrument.material_override.get_shader_parameter("motion")==12,key+" swept orbits")
	if key.begins_with("u"):
		# NightBells pulses entirely in the vertex shader. Turtles and
		# rays also use a node following a horizontal swimming circuit.
		var marine := int(scene.pelagic!=null and (scene.pelagic.feature!=null or scene.pelagic.arms!=null))
		for batch in scene.get_children():
			if batch is not MultiMeshInstance3D or not batch.material_override: continue
			if batch.material_override.get_meta("kind","") in Types.MARINE:
				marine+=batch.multimesh.instance_count
		expect(marine==1,key+" one marine encounter")
		expect(scene.roofs.size()>=9,key+" cover under start lock")


# --survey exports one copy of each live Godot replacement mesh and all
# instances for the extra Blender pass. The dummy driver cannot read them.
func capture(key: String,scene: Node3D) -> void:
	var poses := {}
	for batch in scene.get_children():
		if batch is not MultiMeshInstance3D or batch is Types.Swimmer: continue
		var shape := batch.multimesh.mesh as ArrayMesh
		if not shape or not shape.has_meta("specimen"): continue
		var info: Dictionary=shape.get_meta("specimen")
		var kind: String=batch.material_override.get_meta("kind")
		var tag: String=kind+"_"+info.slot
		if not snapshots.has(tag):
			var file:=FileAccess.open(target.path_join(tag+".mesh"),FileAccess.WRITE)
			expect(shape.get_surface_count()==1,key+" single surface "+tag)
			var arrays:=shape.surface_get_arrays(0)
			var v: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var f: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			file.store_32(v.size())
			file.store_32(f.size())
			file.store_buffer(v.to_byte_array())
			file.store_buffer(f.to_byte_array())
			file.close()
			snapshots[tag]=true
		if not poses.has(tag): poses[tag]=PackedFloat32Array()
		var buffer: PackedFloat32Array=poses[tag]
		for i in batch.multimesh.instance_count:
			var frame: Transform3D=batch.transform*batch.multimesh.get_instance_transform(i)
			for p: Vector3 in [frame.basis.x,frame.basis.y,frame.basis.z,frame.origin]:
				buffer.append(p.x)
				buffer.append(p.y)
				buffer.append(p.z)
	var manifest := {}
	var stream := FileAccess.open(target.path_join(key+".poses"),FileAccess.WRITE)
	for tag: String in poses:
		var data: PackedFloat32Array=poses[tag]
		manifest[tag]=[stream.get_position(),data.size()/12]
		stream.store_buffer(data.to_byte_array())
	stream.close()
	var meta := FileAccess.open(target.path_join(key+".json"),FileAccess.WRITE)
	meta.store_string(JSON.stringify(manifest))
	meta.close()


# As in race_lines.py, a pitch loop by itself doesn't count as a hairpin.
# Compare heading variation per metre, using the in-game camera path.
func steering_rate(c: Course) -> float:
	var total:=0.
	var before:=Vector3.ZERO
	for step in range(0,ceili(c.length_m),3):
		var ray:=(c.base_frame(step+6.).origin-c.base_frame(step-6.).origin).normalized()
		if step>0:
			var fade:=1.-smoothstep(.58,.82,maxf(absf(ray.y),absf(before.y)))
			total+=absf(Vector2(ray.x,ray.z).angle_to(Vector2(before.x,before.z)))*fade
		before=ray
	return total/c.length_m


func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--survey" in args:
		if DisplayServer.get_name()=="headless":
			push_error("Geometry readback requires the graphics driver.")
			quit(2)
			return
		target=ProjectSettings.globalize_path("res://../Build/Review320/MeshSurvey")
		DirAccess.make_dir_recursive_absolute(target)
	var ids := []
	for arg in args:
		if arg.is_valid_int(): ids.append(arg.to_int())
	if ids.is_empty(): ids=Course.Tour.ACTIVE
	var previous: Course
	for id in ids:
		Profile.track=id
		var c := Course.new(id)
		var key: String = Course.ALL_KEYS[id]
		var label := key+" "
		# A technical round can be a little shorter when the actual
		# steering load rises. Check complete cup bands in test_progression.py.
		if not c.tour.is_empty():
			if previous and c.tour.cup==previous.tour.cup and c.tour.number>previous.tour.number:
				var longer:=c.length_m>previous.length_m
				expect(longer or (c.length_m>.92*previous.length_m and steering_rate(c)>steering_rate(previous)),label+"progressive length or steering among additions")
			previous=c
		var stage := Stage.new()
		root.add_child(stage)
		var level := 0 if "--low" in args else 2
		stage.build(c,level,4 if "--split" in args else 1)
		var props := Props.new()
		stage.add_child(props)
		props.build(c,1)
		expect(stage.scenery.total>220 and stage.scenery.detail_count>0,label+"landmarks and detail meshes")
		check_floor(key,stage.scenery)
		if not c.tour.is_empty():
			check_dressing(key,stage.scenery)
			if not target.is_empty(): capture(key,stage.scenery)
		expect(props.rings.size()==100,label+"ring meshes")
		expect(not stage.scenery.sound_sites.is_empty(),label+"environmental audio anchors")
		var cam := Camera3D.new()
		stage.add_child(cam)
		stage.observe(cam)
		for j in 17:
			Flyby.shot(cam,c,float(j)/16.)
			expect(cam.global_transform.is_finite() and cam.fov>40.,label+"preview camera")
		stage.advance(.016)
		expect(ResourceLoader.exists(Radar.path(id)),label+"radar")
		if "--final" in args:
			var field := Field.new()
			expect(field.read(c),label+"radiance")
			var page := load(Card.path(id)) as Card
			expect(page and page.id==id and (id<Course.Tour.FIRST or not page.features.is_empty()) and page.picture and page.diagram and page.jumps==c.jumps.size() and absf(page.length_m-c.length_m)<.02,label+"preview")
		print(key," ",stage.scenery.total," props, ",stage.scenery.detail_count," detail, ",stage.scenery.roofs.size()," roof samples")
		stage.queue_free()
		await process_frame
	print("TOUR WORLDS ",ids.size()," tracks, ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
