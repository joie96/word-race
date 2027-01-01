extends SceneTree
## Verify showroom swaps and same-car multiplayer at the actual mesh level.
const Profile = preload("res://core/profile.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Designs = Profile.Designs
var checks := 0
var failures := 0


func expect(ok:bool,what:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	run.call_deferred()


func check_wheel(rig:Vehicle,i:int,slot:int,original:Mesh) -> void:
	var wheel:MeshInstance3D=rig.wheels.get_child(i)
	var changed:=Designs.modified(slot)
	var rim:=wheel.get_node_or_null("Alloy") as MeshInstance3D
	var active:=rim!=null and rim.visible
	expect(active==changed,"only last three designs get new wheels")
	expect(wheel.mesh.get_surface_count()==(1 if changed else 2),"one rubber and one alloy surface")
	expect(wheel.mesh.surface_get_material(0).resource_name=="Rubber","rubber retained")
	expect(wheel.get_active_material(0) is ShaderMaterial,"tyre shader")
	expect(wheel.mesh.surface_get_array_len(0)==original.surface_get_array_len(0),"tread density")
	expect(original.get_surface_count()==2,"shared original is never modified")
	if changed:
		var r:float=wheel.get_meta("radius")
		var w:Vector4=Vehicle.TYRES[rig.model]
		expect(rim.mesh.get_surface_count()==1 and rim.get_active_material(0)==rig.kit.finish,"single rim finish")
		expect(is_equal_approx(rim.position.x,(w.z if i<2 else w.w)*signf(wheel.position.x)*.5),"outside of tyre lip")
		expect(is_equal_approx(rim.basis.x.length(),r) and is_equal_approx(rim.basis.z.length(),r),"fit rolling radius")
		expect(rim.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"retain original wheel shadow")
		var axis:Vector3=wheel.basis*Vector3.RIGHT*signf(wheel.position.x)
		expect((wheel.basis*rim.basis.x).normalized().dot(axis)>.999,"insert moves with steering")
	else:
		expect(wheel.mesh==original and wheel.get_active_material(1) is ShaderMaterial,"original alloy and shader restored")


func run() -> void:
	var meshes:={}
	var inserts:={}
	for model in Vehicle.NAMES.size():
		var a:=Vehicle.new()
		var b:=Vehicle.new()
		root.add_child(a)
		root.add_child(b)
		a.build(model)
		b.build(model,3)
		var originals:Array[Mesh]=[]
		for tire:MeshInstance3D in a.wheels.get_children():originals.append(tire.mesh)
		var contact:=a.footprint
		var wheels:={}
		expect(Designs.primary(model,0)!=Designs.primary(model,1),"independent factory colour")
		expect(Designs.Hardware.INSERTS[model].size()==3,"three wheel options")
		expect(b.design_id==4 and b.kit!=null,"build equipped kit")
		expect(a.kit==null,"stock does not allocate kit nodes")
		for slot in [0,1,2,3,4,0,4,3,2,1,0]:
			a.set_paint(slot)
			a.refresh_preview()
			Vehicle.roll(a.body,1.9,-1. if slot%2 else 1.)
			var active:bool=slot>=2
			expect(Designs.modified(slot)==active,"factory, colour, two mild builds, full kit")
			for material in a.enamel:
				expect(material.get_shader_parameter("decorated")==active,"preserve factory decals on colour variant")
				expect(material.get_shader_parameter("lacquer")==Designs.primary(model,slot),"actual colour")
				if not active:expect(material.get_shader_parameter("vinyl")==null,"release vinyl when returning to stock")
			if slot==1 and meshes.size()==3*model:expect(a.kit==null,"no wheel copies when choosing only a colour")
			expect(a.design_id==slot and (a.kit!=null and a.kit.body_part.visible)==active,"coachwork visibility")
			expect(a.footprint==contact and b.footprint==contact,"same collision box")
			expect(b.design_id==4 and b.kit.body_part.visible,"P2 selection independent")
			expect(Designs.parts(model,slot).is_empty()!=active,"garage parts list")
			if active:
				var assembly:=a.kit.body_part
				expect(assembly.mesh.get_surface_count()==1 and assembly.get_active_material(0)==a.kit.finish,"one bodywork surface")
				expect(assembly.get_aabb().position.y+a.body.position.y>.05,"ground clearance")
				expect(assembly.layers==a.kit.rims[0].layers,"same layer as wheel")
				expect(a.kit.finish!=b.kit.finish and a.kit.finish in a.reflectors,"independent reflections")
				expect(a.kit.finish.get_shader_parameter("lacquer")==Designs.primary(model,slot),"coating")
				expect(a.kit.finish.get_shader_parameter("stripe")==Designs.accent(model,slot),"trim")
				meshes[assembly.mesh]=true
				inserts[a.kit.rims[0].mesh]=true
				var hardware:=Designs.parts(model,slot).split(" & ")
				var unique:={}
				for part in hardware:unique[part]=true
				expect(hardware.size()==unique.size(),"unique parts")
				expect(hardware.size()>=3 if slot==4 else hardware.size() in [1,2],"kit size")
				expect(Designs.equipment(model,slot).size() in [1,2],"kit description")
				wheels[a.kit.rims[0].mesh]=true
				if slot!=4:
					expect(assembly.mesh!=b.kit.body_part.mesh and a.kit.rims[0].mesh!=b.kit.rims[0].mesh,"distinct kits on one model")
			for i in 4:check_wheel(a,i,slot,originals[i])
		expect(wheels.size()==3,"different wheels for all three builds")
		a.set_paint(5)
		expect(a.design_id==0 and not a.kit.body_part.visible,"no sixth design")
		a.free()
		b.free()
		await process_frame
	expect(meshes.size()==111 and inserts.size()==8,"complete casting library")
	print("Coachwork ",meshes.size()," unique kits, ",inserts.size()," rims, ",checks," checks, ",failures," failures")
	quit(int(failures>0))
