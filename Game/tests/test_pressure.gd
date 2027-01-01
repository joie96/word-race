extends SceneTree
## Check the live material, weather cutouts and both types of marine meshes.
## With --samples on a graphics driver, hand the actual game vertices and
## transforms to Art/Tour/test_pelagic.py for a full swim-cycle clearance test.
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Stage = preload("res://race/stage.gd")
const Specimens = preload("res://world/specimens.gd")
const Ocean = preload("res://world/landscape.gd")
const SPECIAL := {27:"Humpback",30:"Coils",33:"Kraken"}
# Doors, clad segments and submerged road samples in the physical survey.
# A missing dive on one branch must not be hidden by a longer dive elsewhere.
const PROFILE := {
	"u03":Vector3i(5,3,2019),
	"u05":Vector3i(6,5,4014), "u06":Vector3i(6,6,4156),
	"u09":Vector3i(4,7,4770), "u10":Vector3i(7,6,4661)
}
const DEST := "res://../Build/Review320/Divers"
var failures := 0
var checks := 0
var doors := 0
var chambers := 0
var covered := 0
var details := false

func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	run.call_deferred()


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		if failures<8:push_error(reason)
		failures+=1


func sample(key: String,scenery: Ocean,swimmer: MultiMeshInstance3D) -> void:
	var hero:=scenery.pelagic
	var kind: String
	var pet: MeshInstance3D
	var mesh: Mesh
	var period:=24.2
	var base:=Transform3D.IDENTITY
	if hero:
		kind=hero.name
		pet=hero.arms if kind=="Coils" else hero.feature
		mesh=pet.mesh
		if kind=="Kraken":period=TAU/.52
		if kind=="Coils":period=6.9
	else:
		kind=swimmer.material_override.get_meta("kind","")
		mesh=swimmer.multimesh.mesh
		base=swimmer.multimesh.get_instance_transform(0)
		if Specimens.ROUTES.has(kind):period=Specimens.ROUTES[kind].y
	var attributes:=mesh.surface_get_arrays(0)
	var pos: PackedVector3Array=attributes[Mesh.ARRAY_VERTEX]
	var blend:=PackedVector2Array()
	var rgba:=PackedColorArray()
	if attributes[Mesh.ARRAY_TEX_UV2]!=null:blend=attributes[Mesh.ARRAY_TEX_UV2]
	if attributes[Mesh.ARRAY_COLOR]!=null:rgba=attributes[Mesh.ARRAY_COLOR]
	if blend.size()!=pos.size():blend.resize(pos.size())
	if rgba.size()!=pos.size():rgba.resize(pos.size())
	var folder:=ProjectSettings.globalize_path(DEST)
	DirAccess.make_dir_recursive_absolute(folder)
	var out:=FileAccess.open(folder.path_join(key+".swim"),FileAccess.WRITE)
	var animation: Array=[]
	if not hero:
		var info: Dictionary=mesh.get_meta("specimen")
		var atlas: Image=mesh.get_meta("motion_sheet").duplicate()
		atlas.convert(Image.FORMAT_RGBH)
		animation=[Specimens.TYPES[kind][4],info.animation.frames,info.lods[0].duration,atlas.get_width(),atlas.get_height()]
		var sheet:=FileAccess.open(folder.path_join(kind+".frames"),FileAccess.WRITE)
		sheet.store_buffer(atlas.get_data())
		sheet.close()
	out.store_line(JSON.stringify([kind,pos.size(),period,animation]))
	out.store_buffer(pos.to_byte_array())
	out.store_buffer(blend.to_byte_array())
	out.store_buffer(rgba.to_byte_array())
	const FRAMES:=161
	for i in FRAMES:
		var t:=period*i/(FRAMES-1)
		var frame: Transform3D
		if hero:
			hero.advance(t)
			frame=pet.global_transform
		elif swimmer is Specimens.Swimmer:
			frame=swimmer.frame(t)*base
		else:
			frame=swimmer.global_transform*base
		out.store_buffer(PackedVector3Array([frame.basis.x,frame.basis.y,frame.basis.z,frame.origin]).to_byte_array())
	out.close()
	print(key," ",kind," ",pos.size()," vertices, period ",period)


func animals(c: Course,scene: Ocean,key: String) -> void:
	var single: MultiMeshInstance3D
	var count:=0
	for batch in scene.get_children():
		if batch is not MultiMeshInstance3D or not batch.material_override:continue
		if batch.material_override.get_meta("kind","") not in Specimens.MARINE:continue
		count+=batch.multimesh.instance_count
		single=batch
	var hero:=scene.pelagic
	if SPECIAL.has(c.track_id):
		expect(not count and hero!=null and hero.name==SPECIAL[c.track_id],key+" unique encounter")
		if hero.name=="Coils":
			expect(not hero.feature and hero.arms and hero.arms.mesh.get_surface_count()==1,key+" arms only")
			expect(hero.STRANDS.size()==4 and hero.road.id==15,key+" winding gallery")
			expect(scene.find_children("*Kraken*","",true,false).is_empty(),key+" no full octopus model")
			expect(hero.arms.material_override.get_shader_parameter("creature")==2,key+" water motion")
			var prev: float=0.
			for strand: Vector4 in hero.STRANDS:
				expect(strand.x>prev and strand.y>strand.x and strand.y<hero.road.length,key+" order")
				prev=strand.y
		else:
			var first:=hero.feature.transform
			hero.advance(3.71)
			expect(not first.is_equal_approx(hero.feature.transform) and not hero.arms,key+" active swimming")
	else:
		expect(count==1 and not hero,key+" single marine creature")
	if details:sample(key,scene,single)


func enclosed(c: Course,stage: Stage,key: String) -> void:
	var scene:=stage.scenery
	var hull:=scene.hull
	expect(hull!=null and hull.profile.course==key,key+" pressure vessel")
	if not hull:return
	var profile:=hull.profile
	doors+=int(profile.doors)
	chambers+=profile.sections.size()
	expect(profile.profile==c.tour.pressure.runs and is_equal_approx(stage.level_y,float(profile.level)),key+" header")
	expect(hull.regions.size()==profile.batches.size() and hull.regions.size()>12,key+" sectioning")
	var faces:=0
	for region in hull.regions:
		var shape:=region.mesh
		var m:=shape.surface_get_material(0) as ShaderMaterial
		expect(shape.get_surface_count()==1 and m.shader==hull.GLAZING and m.render_priority==-6,key+" glazing order")
		faces+=shape.surface_get_array_index_len(0)/3
	expect(faces==int(profile.triangles),key+" complete hull")
	var liquid:=false
	for m: ShaderMaterial in scene.shader_list:
		if m.shader==scene.LIQUID:
			liquid=true
			if profile.doors>0:
				expect(m.get_shader_parameter("soundings")==hull.texture and hull.chart.z>65.,key+" waterline")
			else:
				expect(not hull.texture and profile.tide.is_empty(),key+" fully submerged")
	expect(liquid,key+" liquid surface")
	for road in c.roads:
		var runs: Array=profile.profile.filter(func(row):return int(row[0])==road.id)
		for index in road.count:
			var data:=road.frames[index]
			if data.origin.y>=stage.level_y:continue
			var sealed:=false
			var metre:=float(index)/(road.count-1)*road.length
			for r in runs:
				if metre>=r[1]-.001 and metre<=r[2]+.001:sealed=true
			covered+=1
			expect(sealed,key+" open water over lane %d"%road.id)
	animals(c,scene,key)


func run() -> void:
	details="--samples" in OS.get_cmdline_user_args()
	if details and DisplayServer.get_name()=="headless":
		push_error("Live meshes need the graphics driver.")
		quit(1)
		return
	for id in [7,12,27,29,30,33,34]:
		Profile.track=id
		var c:=Course.new(id)
		var key:String=Course.ALL_KEYS[id]
		var stage:=Stage.new()
		root.add_child(stage)
		stage.build(c,2,1)
		if id<15:
			expect(not stage.scenery.hull and stage.scenery.roofs.size()>24 and c.tour.is_empty(),key+" classic")
		else:
			var previous:=Vector3i(doors,chambers,covered)
			enclosed(c,stage,key)
			var measured:=Vector3i(doors,chambers,covered)-previous
			expect(measured==PROFILE[key],"%s dive profile %s"%[key,measured])
		stage.queue_free()
		await process_frame
	expect(doors==28 and covered==19620 and chambers==27,"dive profile")
	print("OCEAN ",doors," doors, ",chambers," chambers, ",covered," submerged stations, ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
