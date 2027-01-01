extends SceneTree
## Measure the primitive counts actually drawn for the individually modelled
## LODs, on one screen and in simultaneous views of the same MultiMesh.
const Quality = preload("res://core/quality.gd")
const Profile = preload("res://core/profile.gd")
const Detail = preload("res://world/detail.gd")
const LeafLevels=preload("res://world/leaf_levels.gd")
const Specimens = preload("res://world/specimens.gd")
const SUBJECTS := {"Summit":["StonePine","RedMaple","BasaltOrgan"],"Collection":["SpruceB"],
	"Zephyr":["PortalIntake"],"Reactor":["HeatExchanger","VortexCap"],
	"Tundra":["AlpineFir","Serac","Moraine"],"Voyager":["CometLily","SolarLily"],
	"Pelagic":["ChimneySponge","ReefPlinth"],"Sunbird":["NileAgave"],"Orchard":["FigGarden","Bromeliad","RockLily","Acacia","BracketFungus","Liana","WingRoot","ForkRoot","LoopRoot"],
	"Worlds":["Terminal","Banana","Kapok","Canopy","RainTree","HighAlbizia","HighKapok","Raincrown","Palm","Bush","Fir","LightMast",
		"Marina","Sawmill","Ripsaw","SawMotor","LogRollers","Lotus","Orchid","OrchidSpray","Starvine","Trumpet",
		"Strangler","FigArch","RootArch","Buttress","Loam","Sisal","Calathea"]}
const DEPTH := [2.,4.,8.,10.,12.,16.,20.,24.,32.,48.,64.,96.,128.,192.,256.,384.,512.,1024.,2048.]
var checks := 0
var failures := 0


func expect(condition: bool,label: String) -> void:
	checks+=1
	if condition: return
	if failures<10: push_error(label)
	failures+=1


func view(world: World3D, size: Vector2i) -> SubViewport:
	var image := SubViewport.new()
	image.world_3d=world
	image.size=size
	image.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(image)
	var cam := Camera3D.new()
	cam.fov=63.6858
	cam.far=3400.
	image.add_child(cam)
	Quality.apply_surface_quality(image,2)
	return image


func drawn(image: SubViewport) -> int:
	return image.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)


func settle() -> void:
	for frame in 4: await process_frame
	await RenderingServer.frame_post_draw


func projection(screen: SubViewport, tree: MultiMeshInstance3D, label: String, counts: Array[int], actual: int) -> void:
	var cam:=screen.get_camera_3d()
	var eye:=LeafLevels.lens(cam)
	var box:=tree.multimesh.get_aabb()
	var position:=cam.global_position
	var gap:=position.distance_to(position.clamp(box.position,box.end))
	var expected:=counts.size()-1
	for step:float in LeafLevels.CUTS[label]:
		var threshold:=step*tree.lod_bias*eye.w
		if absf(gap-threshold)<.01:return # rounding exactly at a boundary
		if gap>=threshold:expected-=1
	expect(actual==counts[expected],label+" projected LOD at "+str(gap)+" for "+str(screen.size))


func measure(label: String, mesh: ArrayMesh, native := false) -> void:
	var world := World3D.new()
	var screen := view(world,Vector2i(3840,2160))
	var other := view(world,Vector2i(1914,1074))
	var library := MultiMesh.new()
	library.mesh=mesh
	library.transform_format=MultiMesh.TRANSFORM_3D
	library.instance_count=1
	library.set_instance_transform(0,Transform3D(Basis.IDENTITY,-mesh.get_aabb().get_center()))
	var tree := MultiMeshInstance3D.new()
	tree.multimesh=library
	if native:
		tree.lod_bias=1.
	elif Detail.BUDGET.has(label):
		tree.lod_bias=Detail.BUDGET[label].y
	else:
		tree.lod_bias=.61 if label in ["Bush","Fir","LightMast","Sisal","Calathea"] else .88
	var material := StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	tree.material_override=material
	tree.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var distances := DEPTH.duplicate()
	# The sawmill spans the whole factory yard. The test camera starts
	# inside its bounds, then crosses two LOD thresholds just past the exit.
	if label=="Sawmill":
		for z in range(196,640,8): distances.append(float(z))
		distances.sort()
	var full: int = mesh.surface_get_array_index_len(0)/3
	# Compare the actual draws with the imported index buffers. A skipped
	# level, partial mesh or a second visible batch must fail this test.
	var authored: Array[int]=[full]
	var stride := 4 if mesh.surface_get_array_len(0)>=65536 else 2
	var packed := RenderingServer.mesh_get_surface(mesh.get_rid(),0)
	for part in packed.get("lods",[]):
		var indices: PackedByteArray=part.index_data
		expect(indices.size()%(stride*3)==0,label+" complete triangle indices")
		authored.append(indices.size()/(stride*3))
	authored.sort()
	if native:
		var info: Dictionary = mesh.get_meta("specimen")
		var intended: Array[int] = []
		for layer: Dictionary in info.lods: intended.append(int(layer.indices)/3)
		intended.sort()
		expect(authored==intended and intended.size()>=2,label+" native source buffers")
	else:
		expect(authored.size()==4 and authored[-1]==full,label+" four source levels")
	await settle()
	var empty := drawn(screen)
	var outside := drawn(other)
	screen.add_child(tree)
	var previous := []
	for lod in [1,2,3,4]:
		Quality.custom.lod=lod
		Quality.apply_surface_quality(screen,2)
		Quality.apply_surface_quality(other,2)
		var unique := {}
		var stats := []
		for z in distances:
			screen.get_camera_3d().position.z=z
			other.get_camera_3d().position.z=1024. if z<64. else 8.
			await settle()
			var count := drawn(screen)-empty
			var second := drawn(other)-outside
			if LeafLevels.CUTS.has(label):
				projection(screen,tree,label,authored,count)
				projection(other,tree,label,authored,second)
			expect(count>0 and count<=full,label+" visible geometry")
			if not stats.is_empty(): expect(count<=stats[-1],label+" less detail at distance")
			if not previous.is_empty(): expect(count>=previous[stats.size()],label+" quality order")
			if z==8. or z==1024.:
				expect(count>second if z==8. else count<second,label+" independent split views")
			unique[count]=true
			stats.append(count)
		var drawn_levels := unique.keys()
		drawn_levels.sort()
		expect(drawn_levels==authored,label+" all model stages at "+str(lod))
		# Keep curved skirts at the top of the spruce. A flatter profile
		# would expose the upper trunk between the rows of branches.
		# The far bank must still touch all three types of aerial roots.
		var fraction:=.1 if Detail.BUDGET.has(label) else (.25 if label in ["Fir","Raincrown","Loam"] else .2)
		# Each trailing leaf keeps its lobes and tip even on the last LOD.
		if label in ["Liana","FigGarden"]: fraction=.11
		if native: fraction=.68
		expect(stats[-1]<full*fraction,label+" far reduction")
		if lod>=3: expect(stats[0]==full,label+" full source close to camera")
		print("LOD ",label," ",lod," ",full," drawn ",stats)
		previous=stats
	Quality.restore()
	other.queue_free()
	screen.queue_free()
	await settle()


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	run.call_deferred()


func run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("A GPU is required to verify rendered geometry")
		quit(1)
		return
	Quality.restore()
	for kit: String in SUBJECTS:
		var path := "res://assets/Scenery/" if kit=="Worlds" else Detail.PATH
		var gallery: Node = load(path+kit+".glb").instantiate()
		for subject: String in SUBJECTS[kit]:
			var item := gallery.find_child(subject,true,false) as MeshInstance3D
			expect(item!=null and item.mesh!=null,subject+" imported")
			expect(not gallery.find_child(subject+"_Form*",true,false),subject+" alternate geometry folded into LODs")
			if item and item.mesh: await measure(subject,item.mesh)
		gallery.free()
	var seen := {}
	for entry: Array in Specimens.TYPES.values():
		for role: String in entry[1]:
			var key: String = entry[0]+"-"+role
			if seen.has(key): continue
			seen[key]=true
			var shape := load(Specimens.PATH+key+".res") as ArrayMesh
			expect(shape!=null and shape.has_meta("specimen"),key+" baked LOD set")
			if shape!=null: await measure(key,shape,true)
	print("%d distance checks, %d failures."%[checks,failures])
	await Profile.close_game(self,1 if failures else 0)
