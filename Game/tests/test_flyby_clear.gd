extends SceneTree
## Sample scene depth in each live intro shot. A clearance query never
## produces screenshots. Use tour.gd --clips --study=id,moment,... to inspect a hit.
const Race = preload("res://race/race.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Flyby = preload("res://race/flyby.gd")
var frames := 0
var failures := 0
var near_misses := 0


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.settings.quality=2
	Profile.mode=Profile.QUICK
	Profile.players=1
	run.call_deferred()


func sensor(camera: Camera3D) -> void:
	var probe := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size=Vector2(2.,2.)
	var readout := ShaderMaterial.new()
	readout.shader=Shader.new()
	readout.shader.code="""
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
uniform sampler2D measured : hint_depth_texture, repeat_disable, filter_nearest;
void vertex(){ POSITION=vec4(VERTEX.xy,1.,1.); }
void fragment(){
	float sample_z=textureLod(measured,SCREEN_UV,0.).x;
	vec4 view=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,sample_z,1.);
	ALBEDO=-view.z<1.38*view.w?vec3(1.,0.,0.):
			(-view.z<4.2*view.w?vec3(0.,0.,1.):vec3(0.,1.,0.));
	ALPHA=1.;
}
"""
	readout.render_priority=127
	quad.material=readout
	probe.mesh=quad
	probe.ignore_occlusion_culling=true
	probe.extra_cull_margin=30.
	probe.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(probe)
	probe.position.z=-1.


func measure(id: int,clip: int,tick: int,picture: Image) -> void:
	var size:=picture.get_size()
	var hits:=0
	var close:=0
	var valid:=0
	for y in range(-4,5):
		for x in range(-7,8):
			var p:=picture.get_pixelv(size/2+Vector2i(x*size.x/16,y*size.y/10))
			var red := p.r>p.g+.35 and p.r>p.b+.35
			var blue := p.b>p.r+.35 and p.b>p.g+.35
			if red or blue or (p.g>p.r+.35 and p.g>p.b+.35):valid+=1
			if red: hits+=1
			if abs(x)<=2 and abs(y)<=1 and (red or blue):close+=1
	if tick==2 and clip==0: print("PROBE ",id," ",size," ",picture.get_pixelv(size/2)," ",picture.get_pixelv(size/3))
	if valid<110 or hits>=6 or close>=5:
		failures+=1
		print("COVER ",id," ",clip*100+tick," valid ",valid," hits ",hits," close ",close)
	elif hits or close:
		near_misses+=1
		print("EDGE ",id," ",clip*100+tick," hits ",hits," close ",close)
	frames+=1


func run() -> void:
	if DisplayServer.get_name()=="headless":
		quit(1)
		return
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(480,270)
	var args:=OS.get_cmdline_user_args()
	var ids: Array=[]
	for arg in args:
		if arg.is_valid_int(): ids.append(arg.to_int())
	if ids.is_empty(): ids.assign(Course.Tour.ACTIVE)
	for id: int in ids:
		Profile.track=id
		var game := Race.new()
		root.add_child(game)
		game.set_physics_process(false)
		game.start_intro()
		game.intro.hide()
		# Bright ACES transforms can desaturate the green signal. Leave
		# the camera and all depth-writing materials untouched.
		var grade: Environment = game.intro_camera.environment if game.intro_camera.environment else game.stage.env
		grade.tonemap_mode=Environment.TONE_MAPPER_LINEAR
		grade.tonemap_exposure=1.
		grade.glow_enabled=false
		grade.adjustment_enabled=false
		sensor(game.intro_camera)
		for warmup in 4: await process_frame
		var previous:=0.
		for clip in Flyby.CUTS:
			var dense:="--dense" in args
			var step:=1 if dense else (10 if clip==Flyby.GRID else (2 if "--fine" in args else 5))
			for tick in range(0 if dense else 2,100 if dense else 99,step):
				game.intro_time=(float(clip)+tick*.01)*Flyby.DURATION
				var dt:=game.intro_time-previous
				previous=game.intro_time
				game._intro_camera()
				game.stage.advance(dt)
				game.props.advance(dt)
				await process_frame
				await RenderingServer.frame_post_draw
				measure(id,clip,tick,root.get_texture().get_image())
		print("PREVIEW ",id," frames ",frames," flagged ",failures)
		game.queue_free()
		await process_frame
		await process_frame
	print("INTRO DEPTH ",ids.size()," tracks, ",frames," frames, ",near_misses," edges, ",failures," failures")
	await Profile.close_game(self,int(failures!=0))
