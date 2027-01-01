extends SceneTree
## The travel clock, approach vectors and population must be the same in
## every viewport. sky_lanes.py checks the full swept clearance offline.
const Air=preload("res://world/airways.gd")
const Course=preload("res://race/course.gd")
const Profile=preload("res://core/profile.gd")
const Landscape=preload("res://world/landscape.gd")
const Objects=preload("res://race/objects.gd")
const Quality=preload("res://core/quality.gd")
var checks:=0
var bad:=0
var lanes:=0
var cars:=0
var pads:=0


func expect(ok: bool,label: String) -> void:
	checks+=1
	if ok:return
	if bad<10:push_error(label)
	bad+=1


func count(key: String) -> Dictionary:
	var counts:={}
	for file_name: String in [key+".scape","Detail/"+key+".decor"]:
		var f:=FileAccess.open("res://assets/Scenery/"+file_name,FileAccess.READ)
		f.seek(4)
		var data:Dictionary=JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
		var models:Dictionary=data.get("models",data.get("table"))
		for k in Air.FLYERS+["Shuttle"]:
			if models.has(k):counts[k]=int(models[k][0] if models[k] is Array else models[k])
	return counts


func flight(key: String, f: Air.Flight) -> void:
	var period:=TAU/absf(f.frequency)
	var shape:=f.multimesh.mesh.get_aabb()
	expect(f.design in ["YellowCab","WindFerry","FireKite"],key+" coherent design")
	for i in f.sizes.size():
		var origin:=f.frame(0.,i)
		var end:=f.frame(period,i)
		expect(origin.origin.distance_to(end.origin)<.001 and origin.basis.is_equal_approx(end.basis),key+" closed")
		expect(f.frame(1.,i).origin.distance_to(origin.origin)>3.,key+" travel")
		for n in 72:
			var t:=period*n/72.
			var at:=f.frame(t,i)
			var direction:=f.frame(t-.02,i).origin.direction_to(f.frame(t+.02,i).origin)
			expect(direction.dot(at.basis.z.normalized())>.999,key+" heading")
			expect(at.basis.y.normalized().dot(Vector3.UP)>.85 and at.basis.determinant()>0.,key+" bank")
			# Project onto the lateral plane, removing the simultaneous climb.
			var lateral:=Vector3.UP.cross(direction)
			expect(at.basis.y.dot(lateral)*(f.centre-at.origin).dot(lateral)>0.,key+" into curve")
			expect(f.custom_aabb.encloses(at*shape),key+" cull region")
		cars+=1
	lanes+=1


func city(c: Course) -> void:
	var key:String=Course.ALL_KEYS[c.track_id]
	var remaining:=count(key)
	var city_world:=Landscape.new()
	root.add_child(city_world)
	city_world.build(c,2,4 if c.track_id%2 else 1)
	expect(city_world.flights.size()>=10,key+" live routes")
	for render in city_world.get_children():
		if render is MultiMeshInstance3D:
			expect(render.name not in ["Shuttle","SkySurvey","FireKite","YellowCab","WindFerry"],key+" parked flight")
	city_world.advance(.63)
	for f in city_world.flights:
		remaining[f.source]-=f.sizes.size()
		if DisplayServer.get_name()!="headless":
			expect(f.multimesh.get_instance_transform(0).origin.distance_to(f.frame(.63,0).origin)<.0005,key+" live position")
		flight(key,f)
	for k in remaining:expect(remaining[k]==0,key+" accounted for "+k)
	city_world.free()


func strips(c: Course) -> void:
	for quality in [1,2,3,4]:
		Quality.custom.distance=quality
		var stage:=Objects.new()
		stage.build(c,1)
		expect(stage.pads.size()==c.pads.size() and stage.pads.size()==stage.beacons.size(),"every pad has a marker")
		for j in stage.pads.size():
			var a:=stage.pads[j]
			var b:=stage.beacons[j]
			expect(a.position.is_equal_approx(b.position) and a.custom_aabb==b.custom_aabb,"shared origin and bounds")
			expect(a.visibility_range_end==b.visibility_range_end and a.visibility_range_end_margin==b.visibility_range_end_margin and a.visibility_range_fade_mode==b.visibility_range_fade_mode,"shared fade")
			expect(is_equal_approx(a.visibility_range_end,Quality.object_range(Profile.settings.quality,285.)),"player distance")
			pads+=1
		stage.free()


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	run.call_deferred()


func run() -> void:
	for id in Course.Tour.CLASSIC+Course.Tour.EXTRAS:
		var c:=Course.new(id)
		if c.id in [1,3]:city(c)
		if "--flight-only" not in OS.get_cmdline_user_args():strips(c)
		await process_frame
	Quality.restore()
	print("AIR ",cars," craft, ",lanes," lanes, ",pads," pad variants, ",checks," checks, ",bad," failures")
	await Profile.close_game(self,int(bad>0))
