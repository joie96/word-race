extends SceneTree
## Measure the real needle coverage and the visible layer of snow, not just
## vertex counts. Two cameras use the same tree but have different LODs.
const Quality=preload("res://core/quality.gd")
const Profile=preload("res://core/profile.gd")
const Landscape=preload("res://world/landscape.gd")
const Specimens=preload("res://world/specimens.gd")
const Levels=preload("res://world/leaf_levels.gd")
var trees:Array[MultiMeshInstance3D]
var screens:Array[SubViewport]
var eyes:Array[Camera3D]
var world:=World3D.new()
var box:AABB
var bad:=0
var checks:=0

func expect(ok: bool,label: String) -> void:
	checks+=1
	if ok:return
	if bad<10:push_error(label)
	bad+=1

func view(width: int) -> void:
	var screen:=SubViewport.new()
	screen.size=Vector2i(width,width*9/16)
	screen.world_3d=world
	screen.transparent_bg=true
	screen.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(screen)
	var cam:=Camera3D.new()
	cam.fov=61.
	cam.far=2400.
	screen.add_child(cam)
	Quality.apply_surface_quality(screen,2)
	screens.append(screen)
	eyes.append(cam)

func frame(t: float,yaw: float,slope := 0.,offset := 0.) -> void:
	var lenses:=Projection.ZERO
	for i in eyes.size():
		var cam:=eyes[i]
		var step:=Levels.lens(cam).w*trees[0].lod_bias*t
		var forward:=Vector3(sin(yaw),slope,cos(yaw)).normalized()
		# Distance to the nearest point of the cell, also on an oblique
		# approach. The support plane is only correct along a principal axis.
		var lo:=0.
		var hi:=box.size.length()+step
		for j in 23:
			var radius:=(lo+hi)*.5
			var outside:=((forward*radius).abs()-box.size*.5).max(Vector3.ZERO)
			if outside.length()<step:lo=radius
			else:hi=radius
		cam.position=box.get_center()+forward*hi
		cam.look_at(trees[0].multimesh.mesh.custom_aabb.get_center())
		cam.rotate_object_local(Vector3.UP,offset)
		lenses[i]=Levels.lens(cam)
	RenderingServer.global_shader_parameter_set(&"foliage_lenses",lenses)
	for j in 3:await process_frame
	await RenderingServer.frame_post_draw

func angles() -> void:
	# Record both buffers bracketing each switch with a centred camera.
	# Turn the camera 30 degrees and repeat from sloping terrain. The
	# projection used by the dither must still match native mesh LODs.
	var native: Array[Vector2i]=[]
	var cuts: Array[float]=[]
	for cut: float in [Levels.POWDER[0],Levels.POWDER[1]]:
		cuts.append(cut*.57)
		cuts.append(cut)
	for broad in [false,true]:
		if broad:
			# Retain a single measurable tree inside an irregular cell.
			box=box.expand(box.position+Vector3(-41.,-4.,-33.)).expand(box.end+Vector3(10.,19.,24.))
			for obj in trees:
				obj.multimesh.custom_aabb=box
				obj.custom_aabb=box
				Levels.bind(obj,"AlpineFir")
		for approach:Vector2 in [Vector2.ZERO,Vector2(PI/4,0.),Vector2(-.245,.24),Vector2(-2.78,-.19)]:
			for offset:float in [0.,.533]:
				for i in cuts.size():
					var pair: Array[Vector2i]=[Vector2i.ZERO,Vector2i.ZERO]
					for side in 2:
						await frame(cuts[i]*[.9998,1.0002][side],approach.x,approach.y,offset)
						for k in screens.size():
							pair[k][side]=screens[k].get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
					if native.size()<=i:native.append(pair[0])
					for size in pair:
						expect(size.x>0 and size.y>0 and size.x!=size.y and size==native[i],
							"oblique transition %d at %s, %s expected %s"%[i,approach,size,native[i]])
	print("POWDER native switches ",native)

func areas(photo: Image) -> Vector2:
	var pixels:=Vector2.ZERO
	for y in range(photo.get_height()):
		for x in range(photo.get_width()/4,photo.get_width()*3/4):
			var c:=photo.get_pixel(x,y)
			if c.a<.39:continue
			pixels.x+=1.
			if c.r>.46 and c.b>.46 and c.g>.46:pixels.y+=1.
	return pixels

func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	run.call_deferred()

func run() -> void:
	Quality.restore()
	var args:=OS.get_cmdline_user_args()
	if "--lod" in args:
		Quality.custom["lod"]=clampi(int(args[args.find("--lod")+1]),1,4)
	view(1536)
	view(928)
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color=Color.WHITE
	world.environment.ambient_light_energy=1.
	var scene:=Landscape.new()
	scene.quality=2
	scene.surfaces.level=2
	scene.far_detail=Quality.detail(scene.quality,4 if "--split" in args else 1)
	screens[0].add_child(scene)
	Specimens.place(scene,"AlpineFir",PackedFloat32Array([1.,0.,0.,0.,1.,0.,0.,0.,1.,0.,0.,0.]),false)
	for obj in scene.get_children():
		if obj is MultiMeshInstance3D:trees.append(obj)
	expect(trees.size()==3,"wood, needles and snow")
	box=trees[0].custom_aabb
	for tree in trees:expect(box==tree.custom_aabb and tree.lod_bias==trees[0].lod_bias,"identical boundaries")
	var tag:="before" if "--before" in args else "after"
	print("Powder detail ",Quality.option("lod",scene.quality)," far ",scene.far_detail," bias ",trees[0].lod_bias)
	var cuts: Array = Levels.POWDER
	var samples: Array=[]
	for cut: float in [cuts[0],cuts[1]]:
		for value:float in [.56,.57,.67,.78,.85,.96,1.]:samples.append(value*cut)
	# Probe the old switch at the same camera positions. At .060 the
	# former far crown lost most of its snow in a single frame.
	# The original sample used a unit LOD bias. Cancel the high-preset
	# multiplier so the distance to the tree really is identical.
	for value:float in [.0576,.060]:
		samples.append(value/trees[0].lod_bias)
	samples.append(cuts[1]*1.36)
	samples.sort()
	for yaw:float in [0.,PI*.5,PI,PI*1.5]:
		for t:float in samples:
			var prev:=[]
			var counts:=[]
			for side:float in [.9998,1.0002]:
				await frame(t*side,yaw)
				for k in screens.size():
					var screen:=screens[k]
					var photo:=screen.get_texture().get_image()
					var triangles:=screen.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
					var count:=areas(photo)
					if side<1.:
						prev.append(count)
						counts.append(triangles)
					else:
						var ratio:=count.y/maxf(1.,count.x)
						var delta:=absf(count.y/maxf(1.,prev[k].y)-1.)
						expect(count.x>250. and ratio>.14,"missing powder "+str(t)+" ratio "+str(ratio))
						expect(delta<.065,"discontinuity "+str(t)+" step "+str(delta))
						print("SNOW %d %d %.5f %d %d %.3f %.4f %.4f %.4f"%[k,roundi(yaw*180./PI),t,counts[k],triangles,eyes[k].position.distance_to(box.get_center()),ratio,delta,count.x/prev[k].x])
						if k==0 and yaw==0. and "--photos" in args:
							photo.save_png(ProjectSettings.globalize_path("res://../Build/Review320/pine-%s-%d.png"%[tag,roundi(t*100000)]))
		if "--one" in args:break
	if "--angles" in args:await angles()
	print("SNOW ",checks," checks, ",bad," failures")
	RenderingServer.global_shader_parameter_set(&"foliage_lenses",Projection.ZERO)
	for screen in screens:screen.queue_free()
	await Profile.close_game(self,int(bad>0))
