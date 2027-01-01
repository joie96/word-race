extends SceneTree
## Reference exposures for Art/Environment/test_strata.py. Constant orthographic
## scale, neutral light, no atmospheric or object occlusion. A sweep covers
## the floor, vertical walls and the two different rainforest vault materials.
const Quality=preload("res://core/quality.gd")
const Profile=preload("res://core/profile.gd")
const Landscape=preload("res://world/landscape.gd")
const Course=preload("res://race/course.gd")
const Library=preload("res://world/surface_library.gd")
const DIR="res://../Build/Review320"
const SCALE=8
const HEIGHT=128
const WIDTH=192
var count:=0
var bad:=0

func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	run.call_deferred()

func run() -> void:
	var prefix:="old" if OS.get_cmdline_user_args().has("--before") else "new"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	Quality.restore()
	var screen:=SubViewport.new()
	screen.size=Vector2i(WIDTH,HEIGHT)*SCALE
	screen.world_3d=World3D.new()
	screen.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(screen)
	var cam:=Camera3D.new()
	cam.set_orthogonal(HEIGHT,1.,300.)
	screen.add_child(cam)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color.MAGENTA
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.32
	screen.world_3d.environment=env
	var sun:=DirectionalLight3D.new()
	sun.light_energy=1.89
	screen.add_child(sun)
	sun.look_at(Vector3(-.72,-.49,-.53))
	var plane:=MeshInstance3D.new()
	var shape:=PlaneMesh.new()
	shape.size=Vector2(WIDTH,HEIGHT)
	plane.mesh=shape
	screen.add_child(plane)
	var flat:=Image.create(2,2,false,Image.FORMAT_RF)
	var ground:=ImageTexture.create_from_image(flat)
	for id:int in Library.RELIEF:
		var set_up:=Landscape.new()
		set_up.course=Course.new(id)
		set_up.surfaces.level=2
		set_up.bedrock=load("res://world/strata/%s/outcrop.gdshader"%Landscape.STONE_BEDS[id])
		var file:=FileAccess.open("res://assets/Scenery/%s.scape"%Course.KEYS[id],FileAccess.READ)
		file.seek(4)
		var info:Dictionary=JSON.parse_string(file.get_buffer(file.get_32()).get_string_from_utf8())
		set_up.read_watershed(info)
		for pose in (3 if id in [6,14] else 2):
			var mat:=ShaderMaterial.new()
			mat.shader=set_up.bedrock
			set_up.configure(mat)
			plane.position=Vector3(187.,0.,271.)
			if pose==0:
				if id in [6,14]:set_up.surfaces.forest_floor(mat)
				if id in [7,12]:set_up.surfaces.bind_to(mat,"cast","aerial_beach_01")
				mat.set_shader_parameter("terrain",true)
				mat.set_shader_parameter("relief",ground)
				mat.set_shader_parameter("cell_size",300.)
				shape.orientation=PlaneMesh.FACE_Y
				cam.position=plane.position+Vector3.UP*64.
				cam.look_at(plane.position,Vector3.FORWARD)
			else:
				if pose==2:
					mat=set_up.finish("CrownVault")
				shape.orientation=PlaneMesh.FACE_Z
				cam.position=plane.position+Vector3.BACK*64.
				cam.look_at(plane.position)
			plane.material_override=mat
			for i in 4:await process_frame
			await RenderingServer.frame_post_draw
			var img:=screen.get_texture().get_image()
			var name:="strata-%s-%02d-%d.png"%[prefix,id,pose]
			var ok:=img.save_png(DIR.path_join(name))==OK
			var sample:=img.get_pixel(441,521)
			var flat_frame:=sample==img.get_pixel(146,327) and sample==img.get_pixel(1434,71) and sample==img.get_pixel(674,771)
			if not ok or flat_frame or sample.v<.012 or sample.is_equal_approx(Color.MAGENTA):
				push_error(name)
				bad+=1
			count+=1
			print(name,"  ",sample.to_html())
		set_up.free()
	plane.queue_free()
	await process_frame
	print("STRATA ",count," maps, ",bad," failures")
	screen.queue_free()
	await Profile.close_game(self,int(bad>0))
