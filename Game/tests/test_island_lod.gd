extends SceneTree
## Render a real spring maple cluster in two simultaneous views. Inspect both
## the primitive buffers and occupied pixels across all four handoffs.
const Quality=preload("res://core/quality.gd")
const Profile=preload("res://core/profile.gd")
const Landscape=preload("res://world/landscape.gd")
const Specimens=preload("res://world/specimens.gd")
const Levels=preload("res://world/leaf_levels.gd")
var bad:=0
var checks:=0
var trees:Array[MultiMeshInstance3D]
var screens:Array[SubViewport]
var eyes:Array[Camera3D]
var world:=World3D.new()
var box:AABB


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
	cam.far=1700.
	screen.add_child(cam)
	Quality.apply_surface_quality(screen,2)
	screens.append(screen)
	eyes.append(cam)


func frame(t: float) -> void:
	var lenses:=Projection.ZERO
	for i in eyes.size():
		var cam:=eyes[i]
		var step:=Levels.lens(cam).w*trees[0].lod_bias*t
		cam.position=box.get_center()+Vector3.BACK*(box.size.z*.5+step)
		lenses[i]=Levels.lens(cam)
	RenderingServer.global_shader_parameter_set(&"foliage_lenses",lenses)
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw


func coverage(img: Image) -> int:
	# Measure the entire silhouette, independently of transmittance in the
	# crown. Only a fixed fraction is sampled well inside the near handoff.
	var tally:=0
	for y in range(0,img.get_height(),2):
		for x in range(0,img.get_width(),2):
			if img.get_pixel(x,y).a>.21:tally+=1
	return tally


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	run.call_deferred()


func run() -> void:
	Quality.restore()
	view(1280)
	view(768)
	world.environment=Environment.new()
	world.environment.background_mode=Environment.BG_COLOR
	world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color=Color.WHITE
	world.environment.ambient_light_energy=1.
	var scene:=Landscape.new()
	scene.quality=2
	scene.surfaces.level=2
	scene.far_detail=2
	screens[0].add_child(scene)
	Specimens.place(scene,"IslandMaple",PackedFloat32Array([1.,0.,0.,0.,1.,0.,0.,0.,1.,0.,0.,0.]),false)
	for obj in scene.get_children():
		if obj is MultiMeshInstance3D:trees.append(obj)
	expect(trees.size()==2,"wood and crown")
	box=trees[0].custom_aabb
	expect(box==trees[1].custom_aabb and trees[0].lod_bias==trees[1].lod_bias,"identical boundaries")
	var cuts:Array=Levels.CUTS.IslandMaple
	for i in [0,1]:
		var threshold:float=cuts[i]
		for t:float in [threshold*.57,threshold]:
			var counts0:=[]
			var counts1:=[]
			for side:float in [.9998,1.0002]:
				await frame(t*side)
				for k in screens.size():
					var screen:=screens[k]
					var photo:=screen.get_texture().get_image()
					var triangles:=screen.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
					var filled:=coverage(photo)
					if side<1.:
						counts0.append(filled)
						counts1.append(triangles)
					else:
						expect(triangles!=counts1[k],"handoff "+str(t))
						var error:=absf(float(filled)/maxf(1.,counts0[k])-1.)
						expect(filled>100 and error<.024,"stable silhouette "+str(t)+" delta "+str(error))
						print("GARDENS ",screen.size.x,"px at ",snappedf(eyes[k].position.z-box.end.z,.01),"m. ",counts1[k]," to ",triangles," primitives, area ",counts0[k]," to ",filled)
			if "--photos" in OS.get_cmdline_user_args():
				await frame(t*.82)
				screens[0].get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../Build/Review320/garden-%d.png"%roundi(t*10000)))
	print("GARDENS ",checks," checks, ",bad," failures")
	RenderingServer.global_shader_parameter_set(&"foliage_lenses",Projection.ZERO)
	for screen in screens:screen.queue_free()
	await Profile.close_game(self,int(bad>0))
