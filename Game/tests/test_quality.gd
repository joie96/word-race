extends SceneTree
## Covers the settings menu, preset overrides, all four viewport counts
## and the visibility/geometry guarantees of every high-quality course.
const Quality = preload("res://core/quality.gd")
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Race = preload("res://race/race.gd")
const RoadMesh = preload("res://world/road_mesh.gd")
const Rumble = preload("res://race/rumble.gd")
var checks := 0
var bad := 0
var instances := 0
var tiles := 0
var base := {}


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if bad<12: push_error(reason)
	bad+=1


func settings() -> void:
	expect(Quality.KEYS.size()==Quality.VALUES.size() and Quality.KEYS.size()==Quality.HELP.size(),"All option data")
	expect(Quality.NAMES.size()==Quality.KEYS.size() and Quality.custom.size()==Quality.KEYS.size(),"All option controls")
	for i in Quality.KEYS.size():
		var key: String = Quality.KEYS[i]
		var count: int = Quality.VALUES[i].size()
		for value in range(-1,count+1):
			var file := ConfigFile.new()
			file.set_value("video",key,value)
			Quality.read(file)
			expect(Quality.custom[key]==clampi(value,0,count-1),"load "+key)
			for level in 3: expect(not Quality.label(i,level).is_empty(),"named value")
			var copy := ConfigFile.new()
			Quality.save(copy)
			expect(copy.get_value("video",key)==clampi(value,0,count-1),"persist "+key)
	Quality.restore()
	expect(Quality.render_scale(2)==1. and Quality.ring_distance(2)==780. and Quality.shadow_distance(2)==420.,"High default")
	expect(Quality.FRAME_LIMIT[Quality.custom.limit]==0 and Quality.custom.sync==0,"Default no cap")
	for count in range(1,5):
		expect(Quality.shadow_pixels(2,count)==(4096 if count<=2 else 2048),"Per-view shadow map")
		for shadow in range(1,6):
			Quality.custom.shadows = shadow
			var size: int = [2048,2048,2048,4096 if count<=2 else 2048,8192][shadow-1]
			expect(Quality.shadow_pixels(2,count)==size,"Grouped shadow resolution")
			expect(Quality.shadow_distance(1)==Quality.SHADOW_RANGE[shadow],"Grouped shadow distance")
			expect((Quality.shadow_filter(2)==RenderingServer.SHADOW_QUALITY_SOFT_HIGH)==(shadow==5),"Grouped shadow filter")
		Quality.custom.shadows = 0
		expect(Quality.antialias(2,count)==Viewport.MSAA_2X,"Preset MSAA")
		expect(Quality.detail(2,count)==(2 if count<=2 else 1),"Far budget only")
		for index in range(1,Quality.RENDER_SCALE.size()):
			Quality.custom.scale = index
			expect(Quality.render_scale(2)==Quality.RENDER_SCALE[index],"Render scale override")
		for index in range(1,6):
			Quality.custom.edges = index
			expect(Quality.antialias(2,count)==maxi(index-2,0),"MSAA override")
		for index in range(1,5):
			Quality.custom.lod = index
			var far_budget:=mini(index-1,2 if count<=2 or index==4 else 1)
			expect(Quality.detail(0,count)==far_budget and Quality.detail(2,count)==far_budget,"Object detail override")
			for tex in range(1,5):
				Quality.custom.textures = tex
				var view:=SubViewport.new()
				Quality.apply_surface_quality(view,2)
				expect(is_equal_approx(view.mesh_lod_threshold,[3.7,2.1,1.08,.46][index-1]),"Independent mesh budget")
				expect(is_equal_approx(view.texture_mipmap_bias,[.58,.22,0.,-.28][tex-1]),"Independent texture sampling")
				for f in range(1,6):
					Quality.custom.filter=f
					Quality.apply_surface_quality(view,2)
					expect(view.anisotropic_filtering_level==f-1,"Texture filtering override")
				view.free()
		Quality.restore()
	for tier in 4:
		Quality.custom.reflections=tier
		for base in 3:
			var width := Quality.highlight_size(base,3.8)
			expect(is_equal_approx(width,3.8 if (tier>=2 or (tier==0 and base>0)) else 0.),"Reflection width")
			expect(Quality.screen_reflections()==(tier==3),"Reflections on the track")
			expect(Quality.screen_reflections(base==2)==(tier==3 or (tier==0 and base==2)),"Reflections in the garage")
	for field in ["occlusion","light","fog"]:
		for value in 3:
			Quality.custom[field] = value
			for preset in [false,true]:
				expect(Quality.enabled(field,preset)==(preset if value==0 else value==2),"Effect override")
	Quality.restore()


func edges() -> void:
	# Make sure independently selected rail LODs meet on both ends.
	for cols in [PackedInt32Array([0,1,3,4,6,7,8,9,10,11,12,14,15,16,17]),PackedInt32Array([0,6,8,9,11,12,16,17])]:
		for rows: int in [3,4,5,37,110]:
			for invert in [false,true]:
				var buffer := RoadMesh.Buffer.new()
				buffer.strip(0,11,rows,true)
				buffer.strip(rows*11,18,rows,invert)
				buffer.strip(rows*29,18,rows,not invert)
				var indices := buffer.rail_indices(cols)
				expect(indices.size()<buffer.index.size() and indices.size()%3==0,"Reduced index count")
				expect(indices.slice(0,(rows-1)*60)==buffer.index.slice(0,(rows-1)*60),"Untouched pavement")
				var correct := true
				var ends := {}
				for ix in range((rows-1)*60,indices.size(),3):
					var side := 1 if indices[ix]>=rows*29 else 0
					var points := PackedVector2Array()
					for k in 3:
						var v := indices[ix+k]-rows*(11+side*18)
						if v<0 or v>=rows*18: correct = false
						points.append(Vector2(v%18,v/18))
						if v/18 in [0,rows-1]: ends[indices[ix+k]] = true
					var facing := (points[1]-points[0]).cross(points[2]-points[0])
					if facing==0. or (facing>0.)!=(invert!=(side==1)): correct = false
				expect(ends.size()==72 and correct,"Every seam point, correct triangle winding")


func menu_input() -> void:
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	var menu := current_scene
	menu.show_page("Options",0)
	await process_frame
	var split_row: int = menu.items.find("2-Player Split")
	expect(split_row>=0 and Profile.settings.vertical==0,"Horizontal by default")
	if split_row>=0:
		menu.focus_index(split_row)
		for layout in [1,0]:
			menu.adjust(1)
			await process_frame
			expect(Profile.settings.vertical==layout and menu.buttons[split_row].text.contains("VERTICAL" if layout else "HORIZONTAL"),"2P switch, label and preview")
			for slot in 2:
				var region := Rect2(slot*.5,0.,.5,1.) if layout else Rect2(0.,slot*.5,1.,.5)
				expect(Profile.screen_rect(2,slot)==region,"2P orientation")
			expect(Profile.screen_rect(1,0)==Rect2(0.,0.,1.,1.) and Profile.screen_rect(3,2)==Rect2(0.,.5,1.,.5) and Profile.screen_rect(4,3)==Rect2(.5,.5,.5,.5),"Other layouts unchanged")
			for button: Button in menu.buttons:
				expect(button.get_global_rect().end.y<menu.back_button.get_global_rect().position.y,"Options stop before the footer")
	menu.focus_index(0)
	menu.choose(Quality.MAIN)
	await process_frame
	expect(menu.page==Quality.MAIN and menu.items.size()<=11,"Short display menu")
	var visited: Array[String] = []
	for page in Quality.PAGES:
		if page==Quality.EXTRA:
			menu.focus_index(menu.items.find(Quality.EXTRA))
			menu.choose(Quality.EXTRA)
			await process_frame
			expect(menu.page==Quality.EXTRA and menu.items.size()<=8,"Grouped advanced settings")
		for index in menu.items.size():
			var item: String = menu.items[index]
			var i := Quality.NAMES.find(item)
			if i<0: continue
			var key: String = Quality.KEYS[i]
			visited.append(key)
			menu.focus_index(index)
			var labels := {}
			for j in Quality.VALUES[i].size()-(1 if Quality.DEFAULTS.has(key) else 0):
				expect(menu.cursor==index,"Select "+key)
				expect(menu.buttons[index].text==menu.row(index).to_upper(),"Reflect "+key)
				var caption := Quality.value(item,Profile.settings)
				expect(not labels.has(caption),"No duplicate value "+item)
				labels[caption]=true
				menu.adjust(1)
			expect(Quality.custom[key]==(3 if key=="scale" else 0),"Wrap "+key)
			menu.adjust(-1)
			expect(Quality.custom[key]!=0,"Reverse "+key)
			menu.adjust(1)
	visited.sort()
	var ordered := Quality.KEYS.duplicate()
	ordered.sort()
	expect(visited==ordered,"Exactly one row per setting")
	menu.back()
	await process_frame
	expect(menu.page==Quality.MAIN and menu.items[menu.cursor]==Quality.EXTRA,"Back to advanced entry")
	menu.focus_index(menu.items.find(Quality.PRESET))
	for profile in [3,0,1,2]:
		menu.adjust(1)
		expect(Quality.preset(Profile.settings.quality)==profile,"Preset "+str(profile))
	menu.focus_index(menu.items.find("Texture Quality"))
	menu.adjust(1)
	expect(Quality.preset(Profile.settings.quality)==-1 and Quality.option("lod",2)==3,"Custom texture only")
	menu.focus_index(menu.items.find("Level of Detail"))
	menu.adjust(-1)
	expect(Quality.option("lod",2)==2 and Quality.option("textures",2)==4 and Quality.option("filter",2)==4,"Independent LOD, textures and filtering")
	Quality.custom.limit=3
	Quality.select(0,Profile.settings)
	expect(Quality.custom.limit==3 and Quality.render_scale(0)==1.,"Profile keeps display options")
	menu.choose(Quality.RESET)
	for key in Quality.KEYS: expect(Quality.custom[key]==0,"Restore "+key)
	menu.show_page("Vibration",0)
	await process_frame
	for i in Rumble.LEVELS.size():
		var key: String = Rumble.LEVELS[i]
		var original: int = Profile.feedback[key]
		menu.focus_index(i)
		for j in 11:
			expect(Profile.feedback[key]==(original+j)%11,"Gain "+key)
			menu.adjust(1)
		expect(Profile.feedback[key]==original,"Wrap gain "+key)
	for index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_LEFT]:
		var button := menu.buttons[1] as Button
		var point := button.get_global_rect().position+Vector2(36,12)
		if index==MOUSE_BUTTON_LEFT:
			var width := button.get_theme_font("font").get_string_size(button.text.get_slice("‹",0),HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
			point.x = button.get_global_rect().position.x+27.+width
		var e := InputEventMouseButton.new()
		e.pressed = true
		e.position = point
		e.button_index = index
		var before: int = Profile.feedback.p2
		root.push_input(e,true)
		expect(menu.cursor==1 and Profile.feedback.p2==before+(1 if index==MOUSE_BUTTON_WHEEL_UP else -1),"Mouse adjusts hovered choice")
		e.pressed = false
		root.push_input(e,true)


func model_visibility() -> void:
	for i in Vehicle.NAMES.size():
		var rig := Vehicle.new()
		root.add_child(rig)
		rig.build(i)
		var total := 0
		var coated := 0
		for node: MeshInstance3D in rig.body.find_children("*","MeshInstance3D",true,false):
			for k in node.mesh.get_surface_count():
				var material := node.get_active_material(k) as ShaderMaterial
				if material==null or material.shader!=Vehicle.ENAMEL: continue
				var arrays := node.mesh.surface_get_arrays(k)
				total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				if arrays[Mesh.ARRAY_COLOR]!=null: coated += (arrays[Mesh.ARRAY_COLOR] as PackedColorArray).size()
		expect(coated>10000 and coated==total,"Baked visibility "+Vehicle.NAMES[i]+" "+str(coated)+"/"+str(total))
		rig.free()


func geometry(game: Race) -> void:
	var scenery := game.stage.scenery
	var count := Profile.players
	# Course.id identifies a visual style shared by several ribbons.
	# Compare the two layouts on the same road, not across the whole cup.
	var id := game.course.track_id
	var sun := game.stage.sun
	expect(scenery.near_detail and scenery.stride==1,"Terrain density")
	expect(game.stage.deck.surface.get_shader_parameter("wear")!=null,"Road wear")
	expect(sun.shadow_enabled and sun.directional_shadow_max_distance==420. and sun.directional_shadow_fade_start<.8,"Soft shadow range")
	expect(sun.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and sun.directional_shadow_blend_splits,"Four blended cascades")
	expect(absf(sun.directional_shadow_split_1*420.-16.)<.1,"Near cascade")
	expect(game.stage.env.glow_enabled and game.stage.env.volumetric_fog_enabled,"Same atmospheric effects")
	expect(game.props.rings.size()==100,"Ring count")
	var guide := scenery.finish("RightGuide")
	expect(guide.get_shader_parameter("reach")==580.,"High marker fade distance")
	for part in scenery.get_children():
		if part is MultiMeshInstance3D and part.material_override==guide:
			expect(part.visibility_range_end-part.visibility_range_end_margin>=580.,"Marker cell visible through shader fade")
	for ring in game.props.rings:
		expect(ring.visibility_range_end==780. and ring.visibility_range_end_margin>180.,"Long ring fade")
	for node: GeometryInstance3D in game.find_children("*","GeometryInstance3D",true,false):
		if not node.visibility_range_end: continue
		instances += 1
		expect(node.visibility_range_fade_mode==GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF and node.visibility_range_end_margin>0.,"Fade "+str(node.name))
	for i in count:
		var camera := game.cameras[i]
		var view := camera.get_viewport()
		expect(camera.far>=3200. and camera.near<.1,"Frustum")
		expect(view.scaling_3d_scale==1. and view.msaa_3d==Viewport.MSAA_2X and view.screen_space_aa==Viewport.SCREEN_SPACE_AA_SMAA,"Native and AA")
		if count>1:
			var size := Vector2i((game.huds[i].size*root.get_stretch_transform().get_scale()).round())
			var expected := Profile.screen_rect(count,i)
			var area := game.huds[i].get_global_rect().grow(1.)
			var canvas := root.get_visible_rect().size
			expect(area.position.is_equal_approx(expected.position*canvas) and area.size.is_equal_approx(expected.size*canvas),"HUD aligned to correct seat")
			expect(view.size==size,"Split screen pixel size "+str(view.size)+" "+str(size))
		expect(not game.drivers[i].rig.enamel.is_empty(),"Near paint")
		for part: MeshInstance3D in game.drivers[i].rig.body.find_children("*","MeshInstance3D",true,false):
			expect(part.lod_bias>=1.47*(1.9 if count>1 else 1.),"Protect model detail")
	var key := [game.stage.deck.total_triangles,scenery.total,scenery.detail_count,scenery.terrain_step]
	if base.has(id): expect(base[id]==key,"Same near geometry split versus single")
	else: base[id] = key
	if scenery.heights.is_empty(): return
	for child in scenery.get_children():
		if not child is MeshInstance3D or not child.mesh is PlaneMesh or child.mesh.material==null: continue
		var shader := child.mesh.material as ShaderMaterial
		if not shader or shader.shader!=scenery.bedrock: continue
		tiles += 1
		var box := child.custom_aabb as AABB
		expect(child.mesh.subdivide_width==63 and child.mesh.subdivide_depth==63,"Full terrain mesh")
		var at := (Vector2(child.position.x-box.size.x*.5,child.position.z-box.size.z*.5)-scenery.terrain_edge)/scenery.terrain_step
		var x := roundi(at.x)
		var z := roundi(at.y)
		var bounded := true
		for row in range(z,z+65):
			for index in range(row*scenery.tile_count+x,row*scenery.tile_count+x+65):
				var height := scenery.heights[index]
				if height<box.position.y or height>box.end.y: bounded=false
		expect(bounded,"No displaced vertex culled")


func light_shapes() -> void:
	var lamps: Array = []
	Profile.track = 10
	Profile.players = 1
	Profile.mode = Profile.QUICK
	Profile.settings.quality = 2
	for tier in [0,1]:
		Quality.custom.reflections = tier
		change_scene_to_file("res://race/race.tscn")
		await scene_changed
		var game := current_scene as Race
		game.set_physics_process(false)
		var total := 0
		var large := 0
		var current: Array = []
		for lamp: Light3D in game.find_children("*","Light3D",true,false):
			if lamp is DirectionalLight3D: continue
			var reach: float=lamp.omni_range if lamp is OmniLight3D else lamp.spot_range
			current.append([lamp.get_class(),reach,lamp.light_energy,lamp.light_color,lamp.light_specular])
			total+=1
			if lamp.light_size>0.: large+=1
		expect(total>12,"The volcanic tunnel, spill and car lights are present")
		expect(not game.stage.env.ssr_enabled,"Point and broad lights both retain the environment reflections")
		if tier==0:
			lamps=current
			expect(large>8,"Full reflections on High")
		else:
			expect(large==0,"All direct lights respect point highlights")
			expect(lamps==current,"Light number, range, energy, colour and response stay intact")
	Quality.custom.reflections=0


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.settings.quality = 2
	run.call_deferred()


func run() -> void:
	settings()
	edges()
	await menu_input()
	model_visibility()
	await light_shapes()
	var all := "--all" in OS.get_cmdline_user_args()
	var selection := range(Course.NAMES.size()) if all else [1,9]
	if "--tour" in OS.get_cmdline_user_args(): selection=Course.Tour.ACTIVE
	for id in selection:
		for layout in ([1,2,-2,3,4] if id==1 else [1,4]):
			var count := absi(layout)
			Profile.settings.vertical=int(layout<0 or count>=3)
			Profile.players = count
			Profile.mode = Profile.MULTI if count>1 else Profile.QUICK
			Profile.track = id
			change_scene_to_file("res://race/race.tscn")
			await scene_changed
			var game := current_scene as Race
			game.set_physics_process(false)
			game.skip_intro()
			await process_frame
			geometry(game)
		print("Render inventory ",id," ",base[id])
	expect(base.size()==selection.size() and tiles>=72 and instances>=1200,"Every track, terrain and objects covered")
	Quality.custom.scale = 4
	Quality.custom.edges = 4
	Quality.custom.lod = 4
	Quality.custom.textures = 4
	Quality.custom.shadows = 5
	Quality.custom.distance = 4
	Quality.custom.reflections = 3
	for key in ["occlusion","light"]: Quality.custom[key] = 2
	Quality.custom.fog = 1
	Profile.players = 4
	Profile.track = 1
	change_scene_to_file("res://race/race.tscn")
	await scene_changed
	var game := current_scene as Race
	var stage := game.stage
	for cam in game.cameras:
		var view := cam.get_viewport()
		expect(view.msaa_3d==Viewport.MSAA_4X and is_equal_approx(view.scaling_3d_scale,1.15),"Respect custom sampling")
		expect(cam.far==4350.,"Custom horizon")
	expect(stage.scenery.far_detail==2 and stage.sun.directional_shadow_max_distance==650. and stage.sun.light_angular_distance>0.,"Respect shadow and distance overrides")
	expect(stage.env.ssr_enabled and stage.env.ssao_enabled and stage.env.ssil_enabled and not stage.env.volumetric_fog_enabled,"Individual effects")
	expect(game.props.rings[0].visibility_range_end==1180.,"Maximum ring range")
	expect(stage.scenery.finish("LeftGuide").get_shader_parameter("reach")==760.,"Maximum guide range")
	print("Quality ",selection.size()," tracks, ",tiles," tiles, ",instances," fading instances")
	print("Quality ",checks," checks, ",bad," failures")
	quit(int(bad>0))
