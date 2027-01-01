extends SceneTree
## Photograph the existing course and car models in a private stage.
## Run on a private GPU test desktop. Pass --full for 3840 × 2160 source
## frames, optionally followed by the IDs to reshoot. See Art/Tour/README.md.
## The stage never loads a profile, starts a race or writes a save.
const Quality = preload("res://core/quality.gd")
const Field = preload("res://world/radiance.gd")
const Course = preload("res://race/course.gd")
const Stage = preload("res://race/stage.gd")
const Profile = preload("res://core/profile.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Driver = preload("res://race/driver.gd")
const OUTPUT := "res://../Build/Review320/Circuit/"

# Each finale has its own lens and cast. Arrays hold car IDs, liveries and
# the shot (metres, eye in chassis space, vertical field of view, camera
# roll, steering angle in radians, boost and horizontal composition).
const SETS := {
	14: [[0,2,1], [-1,-1,-1],
		[822., Vector3(-3.26, 0.78, 6.75), 41.0, -2.0, -0.18, true, -0.14]],
	30: [[24,11,0], [-1,-1,-1],
		[4420., Vector3(1.79, 1.48, 6.15), 42.0, -3.0, 0.12, true, 0.12]],
	44: [[32,13,22], [-1,-1,-1],
		[3535., Vector3(4.1,1.42,-6.82), 40., -6., -.18, false, .24]],
	54: [[22,6,14], [-1,-1,-1],
		[2177., Vector3(-3.91, 1.82, 6.65), 38.0, -8.0, -0.18, true, -0.11]],
	84: [[34,1,16], [-1,-1,-1],
		[3398., Vector3(-3.3,1.77,7.01), 43., 7., -.18, true, -.16]],
	94: [[19,9,13], [8,-1,-1],
		[10179., Vector3(4.71, 2.1, 6.44), 42.0, 10.0, 0.21, true, 0.37]],
	24: [[29,16,2], [-1,-1,-1],
		[5179., Vector3(-5.7,1.27,-6.15), 37., 6., .22, false, -.38]],
	63: [[3,14,0], [16,-1,-1],
		[190., Vector3(1.22, 1.48, -6.79), 37.0, -11.0, -0.06, false, -0.27]],
	74: [[1,35,0], [-1,3,-1],
		[861., Vector3(2.34, 1.08, -7.16), 33.0, 8.0, -0.33, false, 0]]
}


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	run.call_deferred()


func pose(d: Driver,metres: float,offset: float,angle: float,nitro: bool,step: float) -> void:
	var link:=d.course.resolve(metres)
	d.road_id=link.id
	d.lane=offset
	d.distance=metres
	d.heading=angle
	d.front_steer=-angle*1.35
	d.body_roll=-angle*.086
	d.slide=absf(angle)*1.3
	d.boosting=nitro
	d.travel=step
	d.speed=72.
	d.flight=d.course.flight(metres)
	if d.flight>=0.:
		d.air.launch(link.frames[0].basis,d.mass,72.,72.,0.,angle,nitro)
		d.air_time=link.length/90.
		d.air.rotation=Quaternion(Vector3.BACK,(-.32 if d.slot==0 else .19))
	d.draw_vehicle(step/72.)


func frame(course: Course,cam: Camera3D,drivers: Array,params: Array,step:=.82) -> void:
	var z:float=params[0]
	var eye:Vector3=params[1]
	var side:=signf(eye.x)
	var direction:=signf(eye.z)
	var lead:Driver=drivers[0]
	pose(lead,z,-side*1.0,params[4],params[5],step)
	pose(drivers[1],z+direction*6.7,side*(2.5 if absf(eye.x)<2. else .03),-params[4]*.54,true,step)
	pose(drivers[2],z+direction*12.7,-side*5.3,params[4]*.56,false,step)
	var base:=lead.pose()
	cam.position=base*eye
	var target:=base*Vector3(direction*float(params[6]),.67,0.)
	cam.look_at(target,base.basis.y)
	cam.rotate_object_local(Vector3.BACK,deg_to_rad(params[3]))
	cam.fov=params[2]


# Integrate the actual wheel and chassis poses over the virtual shutter
# interval. The lens travels with the lead car. The road, wheels and rivals
# move by their respective 3D displacements during each sample.
const DARKROOM := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2DArray exposures : filter_nearest, repeat_disable;
uniform int samples;
void fragment() {
	vec3 light = vec3(0.0);
	for (int i=0; i<samples; ++i) {
		vec3 sample_rgb = textureLod(exposures, vec3(UV, float(i)), 0.0).rgb;
		light += pow(sample_rgb, vec3(2.2));
	}
	COLOR = vec4(pow(light / float(samples), vec3(1.0 / 2.2)), 1.0);
}
"""


func expose(course:Course,cam:Camera3D,drivers:Array,shot:Array,stage:Stage,field:Field,size:Vector2i,length:float) -> Image:
	var count:=24 if size.x>=3000 else 10
	var frames:Array[Image]=[]
	var stride:=length/count
	for n in count:
		var step:=shot.duplicate()
		step[0]+=stride*(n+.5)-length*.5
		frame(course,cam,drivers,step,stride)
		if field:field.update(drivers)
		stage.deck.contacts(drivers)
		stage.advance(stride/72.,drivers)
		await process_frame
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		if image.get_size()!=size:return null
		frames.append(image)
	var film:=Texture2DArray.new()
	if film.create_from_images(frames)!=OK:return null
	frames.clear()
	var lens:=ShaderMaterial.new()
	lens.shader=Shader.new()
	lens.shader.code=DARKROOM
	lens.set_shader_parameter("samples",count)
	lens.set_shader_parameter("exposures",film)
	var pane:=ColorRect.new()
	root.add_child(pane)
	pane.material=lens
	pane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 3:await process_frame
	await RenderingServer.frame_post_draw
	var still:=root.get_texture().get_image()
	root.remove_child(pane)
	pane.free()
	return still


func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not "--test" in args or DisplayServer.get_name()=="headless":
		push_error("Use the renderer in test mode")
		quit(1)
		return
	var folder:=ProjectSettings.globalize_path(OUTPUT)
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		push_error("Cannot create "+folder)
		quit(1)
		return
	var full:="--full" in args
	root.mode=Window.MODE_WINDOWED
	var resolution:=Vector2i(3840,2160) if full else Vector2i(1280,720)
	root.size=resolution
	Profile.settings.quality=2
	Quality.restore()
	for option in Quality.ULTRA: Quality.custom[option]=Quality.ULTRA[option]
	Profile.apply_display(root)
	var selected:=[]
	for token in args:
		if token.is_valid_int():selected.append(token.to_int())
	if selected.is_empty():selected.assign(Course.Tour.FINALS)
	var count:=0
	for id in selected:
		if id not in Course.Tour.FINALS or not SETS.has(id):
			push_error("Missing finale composition for track "+str(id))
			await Profile.close_game(self,1)
			return
		var course:=Course.new(id)
		var stage:=Stage.new()
		root.add_child(stage)
		stage.build(course,2)
		var cam:=Camera3D.new()
		stage.add_child(cam)
		cam.current=true
		cam.near=.15
		cam.far=1800.
		var drivers:=[]
		for j in 3:
			var model: int=SETS[id][0][j]
			var d:=Driver.new(course,j,model,j==0,true)
			d.rig=Vehicle.new()
			stage.add_child(d.rig)
			d.rig.build(model,SETS[id][1][j],true)
			d.rig.on_deck=true
			d.rig.prepare_charge(j!=0)
			drivers.append(d)
		var field:=Field.new()
		var lit:=field.read(course)
		if lit:
			field.bind_track([stage.deck.surface,stage.deck.glass])
			field.bind(drivers)
		var args_shot:Array=SETS[id][2]
		frame(course,cam,drivers,args_shot)
		stage.observe(cam)
		if lit:field.update(drivers)
		stage.deck.contacts(drivers)
		for b in (18 if full else 10):
			for d in drivers:d.draw_vehicle(1./60.)
			stage.advance(1./60.,drivers)
			await process_frame
		await RenderingServer.frame_post_draw
		var picture:=await expose(course,cam,drivers,args_shot,stage,field if lit else null,resolution,.91)
		if not picture:
			push_error("Incomplete exposure")
			await Profile.close_game(self,1)
			return
		var name:="portrait-%d"%id
		print("Cup still ",name," cam ",cam.position," at ",drivers[0].distance," m")
		var path:=ProjectSettings.globalize_path(OUTPUT+name+(".png" if full else ".jpg"))
		if picture.get_size()!=resolution or (picture.save_png(path) if full else picture.save_jpg(path,.97))!=OK:
			push_error("Image not captured at full resolution")
			await Profile.close_game(self,1)
			return
		count+=1
		drivers.clear()
		field=null
		stage.queue_free()
		for j in 8:await process_frame
		RenderingServer.force_sync()
	print("Cup stills ",count,", 0 failures")
	await Profile.close_game(self)
