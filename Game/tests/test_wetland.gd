extends SceneTree
## Validate the actual water, crown, root and soil hand-off on both meshes.
## Also runs against the Windows pack and the Direct3D renderer.
const Stage=preload("res://race/stage.gd")
const Course=preload("res://race/course.gd")
const Profile=preload("res://core/profile.gd")
const Quality=preload("res://core/quality.gd")
var checks:=0
var bad:=0
var roots:=0
var count:=0
var live:=false


func check(ok: bool, note: String) -> void:
	checks+=1
	if not ok:
		if bad<10:push_error(note)
		bad+=1


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	live=DisplayServer.get_name()!="headless"
	run.call_deferred()


func check_lake(stage: Stage,id: int,level: int) -> void:
	var land:=stage.scenery
	var site:=land.wetland
	var tag:="%d level %d "%[id,level]
	var pool:=land.get_node_or_null("Spring") as MeshInstance3D
	if id not in [47,48,51]:
		check(site==null,tag+"wrong biome")
		if pool:check(pool.material_override.get_shader_parameter("frozen")==true,tag+"lake must be frozen")
		return
	check(site!=null and pool!=null,tag+"wetland")
	if not site or not pool:return
	check(absf(pool.position.y-site.water)<.01,tag+"water datum")
	check(pool.material_override.get_shader_parameter("bank_footprint")==site.chart,tag+"lake chart")
	check(site.plants>550 and site.species.size()==10 and site.species.count(0)==0,tag+"grass variants")
	if live:
		check(site.mask!=null and site.mask.has_alpha(),tag+"root occlusion")
		check(pool.material_override.get_shader_parameter("bank_roots")==site.mask,tag+"water/land field")
	var patches:=0
	var exposed:=0
	var rock:=0
	var damp:=0
	var low:=0
	var crowns:=0
	var stalks:=0
	var rafts:=0
	for child in land.get_children():
		if not child is MultiMeshInstance3D or not String(child.name).begins_with("Rivergrass"):continue
		var m:=child.multimesh as MultiMesh
		patches+=1
		var mat:=child.material_override as ShaderMaterial
		var k:int=mat.get_shader_parameter("species_id")
		var n:=m.instance_count
		check(m.use_custom_data and n>0 and m.custom_aabb.has_volume(),tag+"batch")
		if k>=2:check(m.mesh.has_meta("overlap"),tag+"reed transitions")
		if k==4:
			var step:Vector4=mat.get_shader_parameter("pond_steps")
			var plane:=pool.mesh as PlaneMesh
			var cell:=plane.size/Vector2(plane.subdivide_width+1,plane.subdivide_depth+1)
			check(Vector2(step.x,step.y).distance_to(Vector2(pool.position.x,pool.position.z))<.001,tag+"wave origin")
			check(Vector2(step.z,step.w).distance_to(cell)<.001,tag+"wave pitch")
		count+=n
		if not live:continue
		var pixels:=int([0,1024,2048,4096][mini(Quality.option("textures",level),3)])
		if k<2:
			check(mat.get_shader_parameter("pigment").get_width()==pixels,tag+"blade detail")
			check(mat.get_shader_parameter("coverage").get_width()==pixels,tag+"blade mask detail")
		if k>=3:
			check(mat.get_shader_parameter("pigment")!=null,tag+"wetland colour")
			check(mat.get_shader_parameter("venation")!=null,tag+"wetland detail")
		for i in n:
			var root_transform:=m.get_instance_transform(i)
			var p:=root_transform.origin
			check(m.custom_aabb.has_point(p),tag+"root bounds")
			var scale:=root_transform.basis.y.length()
			if k==4:
				rafts+=1
				check(absf(p.y-site.water)<.001 and p.y-land.ground_at(p)>1.44,tag+"pad on water")
				for j in 16:
					var edge:=p+Vector3.RIGHT.rotated(Vector3.UP,j*TAU/16.)*scale*1.29
					check(edge.y-land.ground_at(edge)>.37,tag+"submerged footprint")
				continue
			if k==3:stalks+=1
			var y:=p.y+scale*(.08 if k==2 else (.029 if k==3 else .056))
			var error:=y-land.ground_at(p)
			if error>2.:
				check(id==48 and error>4.,tag+"plants on ledges")
				rock+=1
				continue
			roots+=1
			check(absf(error)<.025,tag+"root gap %.4f m"%error)
			var height:=scale*(4.38 if k==2 else (2.77 if k==3 else .948))
			check(p.y+height>site.water+.14,tag+"under water")
			if y<site.water:damp+=1
			if y<site.water+2.8:low+=1
			else:exposed+=1
			if k==2:crowns+=1
	check(patches>8,tag+"missing shore")
	if live:
		check(damp>9 and low>80 and exposed>80 and crowns>0,tag+"elevation bands")
		check(rafts>3 and stalks>31,tag+"missing marsh plants")
		if id==48:check(rock>7,tag+"missing high garden")
	print(tag," / ",site.plants," plants, ",patches," batches, water ",damp,", low ",low,", dry ",exposed,", ledges ",rock,", reeds ",stalks,", pads ",rafts)


func run() -> void:
	Quality.restore()
	for id in [47,48,51,53,8,11,37,40]:
		for tier in ([2,0,1] if id in [47,48,51] else [2]):
			var stage:=Stage.new()
			root.add_child(stage)
			stage.build(Course.new(id),tier,4 if tier==0 else 1)
			await process_frame
			if live:await RenderingServer.frame_post_draw
			check_lake(stage,id,tier)
			stage.free()
			await process_frame
	print("WETLAND ",count," plants, ",roots," measured roots, ",checks," checks, ",bad," failures")
	Profile.close_game(self,int(bad>0))
