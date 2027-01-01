extends SceneTree
## Off-line foliage visibility survey. A station lies at the centre of
## each equal-length interval on each physical link, including optional
## roads and jump trajectories. Each pixel needs two matching IDs.
## No captures or changes to the player's profile are saved.
const Profile = preload("res://core/profile.gd")
const Race = preload("res://race/race.gd")
const Course = preload("res://race/course.gd")
const CARS := [1,2,3,15,17,34,20,8,23,11,32,24,9,12,19]
var matte := {}
var labels: Array[String] = []
var observed := {}
var pitch:=5
var step:=7.
var full:=true


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	run.call_deferred()


func run() -> void:
	var tracks:=range(Course.KEYS.size())
	var alt_only:=false
	for flag in OS.get_cmdline_user_args():
		if flag.begins_with("--step="): step=clampf(float(flag.get_slice("=",1)),1.,1000.)
		if flag=="--compact": full=false
		if flag=="--branches": alt_only=true
		if flag.begins_with("--courses="):
			tracks.clear()
			for code in flag.get_slice("=",1).split(","):
				if not code.is_valid_int() or int(code)<0 or int(code)>=CARS.size():
					push_error("Unknown course "+code)
					quit(1)
					return
				if not int(code) in tracks: tracks.append(int(code))
	root.mode=Window.MODE_WINDOWED
	var target:=Vector2i(3840,2160) if full else Vector2i(1152,648)
	root.size=target
	pitch=5 if full else 2
	Profile.players=1
	Profile.mode=Profile.QUICK
	Profile.settings.quality=2
	var total:=0
	var links:=0
	print("SURVEY ",target," stride ",pitch," spacing ",step)
	for index in tracks:
		Profile.track=index
		Profile.cars[0]=CARS[index]
		var game:=Race.new()
		root.add_child(game)
		game.set_physics_process(false)
		game.skip_intro()
		for h in game.huds:h.visible=false
		mark_world(game)
		# Do not leave LOD selection to the test window dimensions alone.
		# Check the actual capture dimensions below as well.
		if labels.size()>10648:
			push_error("Insufficient instance ID range")
			quit(1)
			return
		var first:=true
		for road in game.course.roads:
			var primary:=road in game.course.main
			if alt_only and primary:continue
			var count:=maxi(1,ceili(road.length/step))
			links+=1
			print("LINK ",index," ",road.id," ",int(primary)," ",road.length," ",count)
			for k in count:
				var station:=road.length*(k+.5)/count
				var progress:=road.at(station)
				if game.course.resolve(progress,road.id)!=road:
					push_error("Incorrect road resolved")
					quit(1)
					return
				point_camera(game,progress,road.id)
				for frame in (18 if first else 2):
					game.stage.advance(.016)
					game.props.advance(.016)
					await process_frame
				var image := await fixed_buffer(target)
				if image==null or not await measure(image,road.id,k,station,progress):
					push_error("Cannot confirm resolution "+str(target))
					await Profile.close_game(self,1)
					return
				total+=1
				first=false
		game.queue_free()
		observed.clear()
		await process_frame
		await process_frame
		print("RELEASED ",index)
	for i in 6:await process_frame
	await RenderingServer.frame_post_draw
	print("COMPLETE ",tracks.size()," tracks ",links," links ",total," positions")
	Profile.close_game(self)


func point_camera(game: Race,progress: float,road: int) -> void:
	if Profile.track in [7,12]:game.stage.scenery.clock=progress/57.
	for d in game.drivers:
		d.stunt=0
		d.air.reset()
		d.speed=67.
		d.surge=0.
		d.travel=.53
		d.flight=-1.
		d.road_id=road
		d.distance=progress+d.slot*8.6
		d.lane=[0.,4.,-4.,-1.,4.7,-5.7][d.slot]
		d.road_id=d.road().id
		d.flight=game.course.flight(d.distance,d.road_id)
		if d.flight>=0.:d.air_time=d.road().length/d.speed
		d.draw_vehicle(1./60.)
	game.cameras[0].follow(game.drivers[0],0.,true)
	game.props.clear_camera(game.cameras)


func include_files(file: String) -> String:
	var body := ""
	for line in FileAccess.get_file_as_string(file).split("\n"):
		var key := line.strip_edges()
		if key.begins_with("#include "):
			key=key.split('"')[1]
			if not key.begins_with("res://"):key=file.get_base_dir().path_join(key)
			body+=include_files(key)+"\n"
		else:body+=line+"\n"
	return body


func tint_shader(s: Shader) -> Shader:
	if s in matte: return matte[s]
	var code:=include_files(s.resource_path)
	if not code.contains("void fragment"):return null
	var idx:=code.find("render_mode")
	var flags:=""
	if idx>=0:flags=code.substr(idx,code.find(";",idx)-idx)
	var features:=[]
	if not flags.contains("unshaded"):features.append("unshaded")
	if not flags.contains("fog_disabled"):features.append("fog_disabled")
	if not features.is_empty():
		if idx>=0:code=code.insert(code.find(";",idx),","+(",".join(features)))
		else:code=code.replace("shader_type spatial;","shader_type spatial;\nrender_mode "+",".join(features)+";")
	var pos:=code.find("void fragment")
	var first:=code.find("{",pos)
	var finish:=first
	var depth:=0
	for k in range(first,code.length()):
		if code[k]=="{":depth+=1
		elif code[k]=="}":
			depth-=1
			if depth==0:
				finish=k
				break
	if finish<=first:return null
	code=code.insert(finish,"\n ALBEDO=plant_id; EMISSION=vec3(0.);\n")
	var vert:=code.find("void vertex")
	if vert<0:return null
	code=code.insert(code.find("{",vert)+1,"\n plant_id=read_id(INSTANCE_ID);\n")
	code=code.insert(vert,"varying flat vec3 plant_id;\ninstance uniform int first_id = -1;\nuniform float coding = 1.;\nvec3 read_id(int number){\n    if(first_id<0){return vec3(0.);}\n    int j=first_id+number;\n\tif(coding<.5){j=(7357*j+6031)%10648;}\n    vec3 srgb=(vec3(float(j%22),float((j/22)%22),float(j/484))*9.+32.)/255.;\n    return pow((srgb+.055)/1.055,vec3(2.4));\n}\n")
	var plate:=Shader.new()
	plate.code=code
	matte[s]=plate
	return plate


func mark_world(game: Race) -> int:
	labels.clear()
	observed.clear()
	game.set_process(false)
	var sky:=game.stage.env
	sky.glow_enabled=false
	sky.ssr_enabled=false
	sky.ssao_enabled=false
	sky.ssil_enabled=false
	sky.fog_enabled=false
	sky.volumetric_fog_enabled=false
	sky.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	sky.tonemap_exposure=1.
	sky.adjustment_enabled=false
	game.stage.ocean_views.clear()
	for lens in game.cameras: lens.environment=sky
	root.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	root.use_taa=false
	root.msaa_3d=Viewport.MSAA_DISABLED
	game.stage.sun.shadow_enabled=false
	var world:Node=game.stage.scenery
	var sources:={}
	for kind:String in world.kit:sources[world.kit[kind]]=kind
	# Some single-level collection meshes imported without a resource
	# name. Resolve each assembled material to the actual packed mesh.
	var kits:=[load("res://assets/Scenery/Detail/Collection.glb") as PackedScene]
	var where:="res://assets/Scenery/Detail/"+str(game.course.KEYS[Profile.track])+".decor"
	var input:=FileAccess.open(where,FileAccess.READ)
	if input and input.get_buffer(4).get_string_from_ascii()=="WRD1":
		var header:Dictionary=JSON.parse_string(input.get_buffer(input.get_32()).get_string_from_utf8())
		kits.append(load("res://assets/Scenery/Detail/"+str(header.kit)+".glb") as PackedScene)
	for library:PackedScene in kits:
		var inst:=library.instantiate()
		for item:MeshInstance3D in inst.find_children("*","MeshInstance3D",true,false):
			sources[item.mesh]=String(item.name)
		inst.free()
	var filter:=RegEx.new()
	filter.compile("Acacia|Agave|AlpineFir|Banana|Bromeliad|Bush|Calathea|Canopy$|CloudShrub|Cape(Bud|Gold)|CurledFern|LaceLeaf|PrayerPlant|QuiverTree|RoundLeaf|SpearFern|CometLily|FanCoral|Ferns|FigGarden|^Fir$|FlameGinger|FlameLily|Island(Border|Maple)|Kapok|Kelp|Liana|^Lotus$|Marina|Orchid|Palm|RainTree|Raincrown|RedMaple|ShellGinger|SilverReeds|Sisal|SolarLily|SplitLeaf|Spruce|Starvine|StonePine|TreeFern|Trumpet|Winterberry|^Reef$|Tangles|BracketFungus|RockLily|WallFern|HighAlbizia|^Strangler$|^ChimneySponge$|LoopRoot|WingRoot|ForkRoot|GrowBed|^Buttress$|^Loam$")
	var materials:={}
	var n:=0
	for obj in world.find_children("*","GeometryInstance3D",true,false):
		if not obj is MultiMeshInstance3D and not obj is MeshInstance3D:continue
		var shape:Mesh=obj.multimesh.mesh if obj is MultiMeshInstance3D else obj.mesh
		if not shape:continue
		var base:ShaderMaterial=obj.material_override as ShaderMaterial
		if not base or not base.shader or base.shader.resource_path.is_empty():continue
		var tag:String=sources.get(shape,shape.resource_name)
		if base.has_meta("kind"):tag=base.get_meta("kind")
		if tag.is_empty():
			var motion=base.get_shader_parameter("motion")
			tag=base.shader.resource_path.get_file().get_basename().trim_suffix("_near")
			if motion!=null:tag+=str(motion)
		tag=tag.replace(" ","_")
		if obj.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:continue
		var slot:=[base,tag]
		if not materials.has(slot):
			var paint:=tint_shader(base.shader)
			if not paint:continue
			var coat:=base.duplicate() as ShaderMaterial
			coat.shader=paint
			materials[slot]=coat
		obj.material_override=materials[slot]
		if filter.search(tag):
			observed[materials[slot]]=true
			var next:=labels.size()
			obj.set_instance_shader_parameter("first_id",next)
			if obj is MultiMeshInstance3D:
				var mesh:MultiMesh=obj.multimesh
				for j in mesh.instance_count:
					var v:Vector3=obj.global_transform*mesh.get_instance_transform(j).origin
					print("SEED ",Profile.track," ",labels.size()," ",tag," ",v.x," ",v.y," ",v.z)
					labels.append(tag)
			else:
				var v:Vector3=obj.global_position
				print("SEED ",Profile.track," ",labels.size()," ",tag," ",v.x," ",v.y," ",v.z)
				labels.append(tag)
		n+=1
	print("BEDS ",Profile.track," ",n," batches ",labels.size()," placements ",observed.size()," materials")
	return n


# A display or DPI change can resize both the window and its buffer.
# Verify the requested pixel count independently on both ID passes.
func fixed_buffer(target: Vector2i) -> Image:
	for attempt in 5:
		if root.size!=target:
			root.size=target
			for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		var img:=root.get_texture().get_image()
		if img and img.get_size()==target and root.size==target: return img
		await process_frame
	return null


func measure(img: Image,road: int,seq: int,station: float,progress: float) -> bool:
	for material:ShaderMaterial in observed:material.set_shader_parameter("coding",0.)
	await process_frame
	var alt:=await fixed_buffer(img.get_size())
	if not alt: return false
	if alt.get_format()!=Image.FORMAT_RGBA8:alt.convert(Image.FORMAT_RGBA8)
	var other:=alt.get_data().to_int32_array()
	for material:ShaderMaterial in observed:material.set_shader_parameter("coding",1.)
	var box:=img.get_width()
	if img.get_format()!=Image.FORMAT_RGBA8:img.convert(Image.FORMAT_RGBA8)
	var pixels:=img.get_data().to_int32_array()
	var count:=PackedInt32Array()
	var cx:=PackedInt32Array()
	var cy:=PackedInt32Array()
	count.resize(labels.size())
	cx.resize(labels.size())
	cy.resize(labels.size())
	var total:=0
	for y in range(pitch/2,img.get_height(),pitch):
		for x in range(pitch/2,box,pitch):
			total+=1
			var id:=pixels[y*box+x]&0xffffff
			if id==0: continue
			var check:=other[y*box+x]
			if (check&0xffffff)==0:continue
			var r:=(id&255)-32
			var g:=((id>>8)&255)-32
			var b:=(id>>16)-32
			if r< -3 or g< -3 or b< -3 or r>192 or g>192 or b>192:continue
			var k:=((r+4)/9)+22*((g+4)/9)+484*((b+4)/9)
			if k<0 or k>=labels.size():continue
			var alt_id:=(7357*k+6031)%10648
			if absi((id&255)-32-9*(k%22))>2 or absi(((id>>8)&255)-32-9*((k/22)%22))>2 or absi(((id>>16)&255)-32-9*(k/484))>2:continue
			if absi((check&255)-32-9*(alt_id%22))>2 or absi(((check>>8)&255)-32-9*((alt_id/22)%22))>2 or absi(((check>>16)&255)-32-9*(alt_id/484))>2:continue
			count[k]+=1
			cx[k]+=x
			cy[k]+=y
	var values:=[]
	var hits:=0
	for k in labels.size():
		if count[k]<3:continue
		hits+=count[k]
		values.append([k,count[k],cx[k]/count[k],cy[k]/count[k]])
	print("PATCH ",Profile.track," ",road," ",seq," ",station," ",progress," ",hits," ",total," ",JSON.stringify(values))
	return true
