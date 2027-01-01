extends SceneTree
## Place four real game views in different air, water and shelter conditions.
## Render them in the same frame and check mask isolation and smooth transitions.
const Profile = preload("res://core/profile.gd")
const Quality = preload("res://core/quality.gd")
const Library = preload("res://world/surface_library.gd")
const Race = preload("res://race/race.gd")
var checks := 0
var bad := 0


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.mode = Profile.MULTI
	Profile.players = 4
	Profile.settings.quality = 2
	run.call_deferred()


func expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		push_error(label)


func run() -> void:
	for sector in [5,6,7,9,10,12,13,14]:
		Profile.track = sector
		var race := Race.new()
		root.add_child(race)
		race.set_physics_process(false)
		var stage := race.stage
		var has_roof := stage.scenery.roofs.size()>1
		expect(stage.weather.size()==4 and (has_roof or sector==5),"Weather volume "+str(sector))
		if sector in [5,6,14]:
			var sprig:=Quality.texture(Library.CROWN,2)
			for fall in stage.weather:
				var leaf := fall.multimesh.mesh as QuadMesh
				expect(leaf!=null and leaf.subdivide_width==1 and leaf.subdivide_depth==2,"Curved leaf")
				expect(fall.mat.get_shader_parameter("fallen")==sprig and fall.mat.get_shader_parameter("autumn")==bool(sector==5),"Fallen leaf source "+str(sector))
		var wp := race.course.frame_at(0.).origin
		var h := stage.level_y
		var xyz := [Vector3(wp.x,h+80,wp.z),Vector3(wp.x,h-74,wp.z),stage.scenery.roofs[1] if has_roof else wp,Vector3(wp.x+450.,h-109.,wp.z+612.)]
		for j in 4:
			var camera := race.cameras[j]
			camera.position = xyz[j]
			for i in 4:
				var weather := stage.weather[i]
				expect(bool(camera.cull_mask & weather.layers)==(i==j),"Camera masks "+str(sector))
				if i!=j and stage.ocean: expect(camera.environment!=race.cameras[i].environment,"Private sea environment")
		for frame in 5:
			stage.advance(.05)
			await process_frame
		if has_roof: expect(stage.weather[2].intensity<.01,"Shelter "+str(sector))
		expect(stage.weather[3].intensity>.8,"In the open "+str(sector))
		if stage.ocean:
			expect(stage.weather[0].intensity<.01,"Bubbles above the water")
			expect(race.cameras[0].environment.fog_density<race.cameras[1].environment.fog_density,"Depth-dependent fog")
		else: expect(stage.weather[0].intensity>.89,"Outside precipitation")
		race.cameras[2].position = xyz[3]
		stage.advance(1./120.)
		var fade := stage.weather[2].intensity
		if has_roof: expect(fade>.0 and fade<.38,"Progressive transition")
		race.queue_free()
		await process_frame
		await process_frame
	print("WEATHER ",checks," checks, ",bad," failures")
	quit(int(bad>0))
