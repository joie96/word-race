extends SceneTree
## Physical district markers, masking and split-screen camera lifetimes.
const Profile=preload("res://core/profile.gd")
const Course=preload("res://race/course.gd")
const Driver=preload("res://race/driver.gd")
const Stage=preload("res://race/stage.gd")
const Climate=preload("res://world/climate.gd")
const Space=preload("res://core/acoustic_space.gd")
const Plan=preload("res://world/district_plan.gd")
const Roads=preload("res://world/road_mesh.gd")
var checks:=0
var bad:=0
var events:=0
var species:=0
var tested:=0
const Systems=preload("res://race/systems.gd")
const Skyline=preload("res://world/skyline.gd")
var peaks:=0
var planets:={}



func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.settings.quality=2
	run.call_deferred()


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok:return
	if bad<18:push_error(reason)
	bad+=1


func centres(c: Course) -> void:
	var key: String=Course.ALL_KEYS[c.track_id]
	var found:=Climate.zones(c)
	expect(found.size()>=3,key+" lacks different settings")
	var sound:=Space.new()
	sound.regions=found
	var types: Dictionary={}
	for row: Array in found:
		events+=1
		var name_text: String=row[0]
		types[name_text]=true
		var label:=key+" / "+name_text
		expect(Climate.AIR.has(name_text),label)
		var spot: Vector3=row[1]
		var ahead: Vector3=row[2]
		var reach: float=row[3]
		var road:=c.roads[int(row[5])]
		var p:=road.sample(road.local_m(row[4])).origin
		if name_text in Roads.WEATHER:
			# The storm axis is 2.9 m above the middle of its road envelope.
			expect(Climate.weight(row,p)>.99 and p.distance_to(spot)<reach*.06,label+" road outside cloud core")
		else:
			expect(p.distance_to(spot)<1.9,label+" metre mismatch %.2f"%p.distance_to(spot))
		expect(absf(ahead.length()-1.)<.003 and reach>67.,label+" axis and range")
		expect(Climate.weight(row,spot)>.999 and Climate.weight(row,spot+ahead*reach*1.04)==0.,label+" volume")
		var last:=1.
		for index in range(1,51):
			var weight:=Climate.weight(row,spot+ahead*reach*float(index)/50.)
			expect(last+.0001>=weight and weight>=last-.06,label+" discontinuity")
			last=weight
		if name_text in Roads.WEATHER:
			expect(Climate.weight(row,spot+ahead.cross(Vector3.UP).normalized()*81.)==0.,label+" rain leaking across returns")
		if name_text in Space.AREAS:
			expect(sound.sample_zones(spot).is_equal_approx(Space.AREAS[name_text]),label+" sound at centre")
		if name_text=="hunt":expect(road.height>0.,label+" upper flight")
	expect(types.size()>=3,key+" needs distinct physical sections")
	expect(sound.sample_zones(Vector3.ONE*19000.)==Vector4.ZERO,key+" ambience returns to base")


func chase(stage: Stage,viewer: Camera3D,key: String) -> void:
	var animal:=stage.scenery.hunter
	if not animal:return
	species+=1
	expect(animal.feature.mesh.get_surface_count()==1,key+" mesh")
	expect(animal.feature.mesh.surface_get_array_index_len(0)>2250000,key+" preserve high-detail mesh")
	expect(animal.feature.material_override==animal.mat,key+" skin")
	var origin:=animal.centre
	var step:=1./120.
	var ramp:=stage.course.roads[animal.ramp_id]
	for index in 6:
		var pace:float=[52.,87.,139.][index%3]
		var boost:=index>=3
		var d:=Driver.new(stage.course,0,16,true,true)
		var other:=Driver.new(stage.course,1,16,true,true)
		d.steering_help=0
		d.input.gas=1.
		d.speed=pace
		d.input.boost=boost
		d.nitro=d.tank_capacity
		d.road_id=ramp.id
		d.distance=ramp.at(ramp.length-37.)
		var mouth:=0.
		var strikes:=0
		var delta:=0.
		var old:=animal.lunge
		var cries:=animal.calls
		var snaps:=animal.bites
		var gap:=INF
		var nearest:=INF
		var lag:=INF
		var event_in_flight:=false
		for tick in 610:
			var now:=tick*step
			d.step(step,now)
			# Copy a second car to the same arc on the bank side.
			# Keep its nose clear even when the chosen car is inboard.
			other.road_id=d.road_id
			other.distance=d.distance
			other.lane=5.1*d.pose().basis.x.dot(animal.bank)
			other.jump=d.jump
			other.speed=d.speed
			other.flight=d.flight
			var pack:=[d,other] if index==4 else [d]
			var played:=animal.bites
			viewer.global_position=origin+animal.ahead*(180.-now*137.)
			animal.advance(now,step,pack)
			mouth=maxf(mouth,animal.mouth)
			delta=maxf(delta,absf(animal.lunge-old))
			if old<.92 and animal.lunge>=.92:strikes+=1
			old=animal.lunge
			if animal.bites>played:
				event_in_flight=d.jump.active
				lag=absf(animal.elapsed+.036)
			if not d.jump.active:continue
			for member:Driver in pack:
				var pos:=member.pose().origin+Vector3.UP
				var distance:=animal.snout.distance_to(pos)
				gap=minf(gap,distance)
				if member==d:nearest=minf(nearest,distance)
		var note:=key+str([pace,boost,gap,nearest])
		expect(mouth>.97 and strikes==1,note+" one full gesture "+str([mouth,strikes]))
		expect(delta<.041 and animal.lunge<.001 and animal.stance<.001,note+" smooth return "+str([delta,animal.lunge,animal.stance]))
		expect(animal.calls==cries+1 and animal.bites==snaps+1 and event_in_flight and lag<.014,note+" spatial cues once at contact")
		expect(gap>3.1 and nearest<(11.8 if index==4 else (7.2 if boost else 12.)),note+" clean near miss")
		print("Hunt ",note," call ",animal.calls," bite ",animal.bites)
	# Moving the camera alone cannot summon the dinosaur.
	viewer.global_position=origin-animal.ahead*65.
	for i in 41:animal.advance(12.+i*.03,.03)
	expect(not animal.engaged,key+" transverse rejection")


# At the crown a pump spits lava as much as 26 m sideways from the
# baked origin. Even a high approach must leave room for the splash.
func fountains(stage:Stage,key:String,source:FileAccess,table:Dictionary) -> void:
	var total:=int(table.get("LavaJet",0))
	var shape:Mesh=stage.scenery.kit.LavaJet
	expect((total>0)==(shape.resource_name=="Caldera fountain"),key+" open fountain")
	if not total:return
	var a:=shape.surface_get_arrays(0)
	var bands:={}
	var ok:=true
	for i in a[Mesh.ARRAY_INDEX]:
		if i<0 or i>=a[Mesh.ARRAY_VERTEX].size():
			ok=false
			break
		bands[floori(a[Mesh.ARRAY_TEX_UV][i].x)]=true
	expect(ok and bands.has_all([8,14,25,81,82,83]) and not bands.has(37),key+" pool, basalt, jets and spray only")
	expect(shape.custom_aabb.end.y>=90. and shape.custom_aabb.end.x>=27.,key+" motion bounds")
	# The headless renderer returns identity from get_instance_transform.
	# Count the live instances but check the baked placement matrices.
	var count:=0
	var sites:=PackedVector3Array()
	for batch in stage.scenery.get_children():
		if not batch is MultiMeshInstance3D or batch.multimesh.mesh!=shape:continue
		count+=batch.multimesh.instance_count
		if DisplayServer.get_name()!="headless":
			for i in batch.multimesh.instance_count:
				sites.append(batch.multimesh.get_instance_transform(i).origin)
	for label in table:
		if label=="LavaJet":break
		source.seek(source.get_position()+48*int(table[label]))
	var data:=source.get_buffer(48*total).to_float32_array()
	var nearest:=INF
	for i in range(0,data.size(),12):
		var socket:=Vector3(data[i+9],data[i+10],data[i+11])
		var scale:=Vector3(data[i+3],data[i+4],data[i+5]).length()
		if not sites.is_empty():expect(sites.has(socket),key+" live fountain")
		for e:Course.Road in stage.scenery.course.roads:
			for j in e.frames.size():
				var delta:=e.frames[j].origin-socket
				if delta.y< -15. or delta.y>96.*scale:continue
				var radius:=Vector2(delta.x,delta.z).length()-e.widths[j]
				nearest=minf(nearest,radius/scale)
	expect(count==total and nearest>30.,key+" jet count and path clearance")
	print(key," fountains ",count," closest deck ",snappedf(nearest,.1)," local m")


func horizon(stage:Stage,key:String) -> void:
	var spring:=stage.scenery.get_node_or_null("Spring") as MeshInstance3D
	var ice:=key in ["e03","e05","e06"]
	expect(is_instance_valid(spring)==(ice or key in ["s03","s05","s04","s07"]),key+" local pool")
	if spring:
		var surf:=spring.material_override as ShaderMaterial
		expect(surf.get_shader_parameter("frozen")==ice,key+" thermal state")
		expect(surf.get_shader_parameter("bathymetry")!=null and surf.get_shader_parameter("pitch")==stage.scenery.stride,key+" relief")
		expect(spring.mesh is PlaneMesh and spring.basis.is_conformal(),key+" uniform horizontal surface")
		if DisplayServer.get_name()!="headless":
			expect(surf.get_shader_parameter("soil_scan")!=null,key+" lake bed")
			for channel:String in ["lake_ice","lake_cracks","lake_orm"]:
				expect((surf.get_shader_parameter(channel)!=null)==ice,key+" "+channel)
	var arch:=stage.scenery.get_node_or_null("SandstoneArch") as MeshInstance3D
	expect(is_instance_valid(arch)==(key in ["c02","c07"]),key+" natural bridge")
	if arch:
		var data:Dictionary=arch.mesh.get_meta("specimen")
		expect(data.name=="red-sandstone-arch" and data.maps.size()==9 and data.lods.size()==3,key+" natural bridge materials")
		if DisplayServer.get_name()!="headless":
			for channel:String in data.maps:
				expect(arch.material_override.get_shader_parameter(channel)!=null,key+" bridge "+channel)
	var vents:=0
	var buried:=0
	for child in stage.scenery.get_children():
		if not child.name.begins_with("Caldera_"):continue
		var cone:=child as MeshInstance3D
		var data:Vector3=cone.get_instance_shader_parameter("vent")
		var mat:=cone.material_override as ShaderMaterial
		expect(mat.get_shader_parameter("bathymetry")==stage.scenery.relief and mat.get_shader_parameter("pitch")==stage.scenery.stride,key+" mountain relief")
		expect(data.x<=cone.position.y-16. and cone.custom_aabb.size.x>99.,key+" low skirt")
		if data.y>.69:vents+=1
		buried+=1
	# Placements follow the new terrain. Compare the rendered count to
	# the two independently baked lists as well as the active eruption.
	var source:=FileAccess.open("res://assets/Scenery/%s.scape"%key,FileAccess.READ)
	source.seek(4)
	var size:=source.get_32()
	var info:Dictionary=JSON.parse_string(source.get_buffer(size).get_string_from_utf8())
	fountains(stage,key,source,info.table)
	source.close()
	var volcano:=key in ["v03","v05","v07","v10"]
	expect(buried==int(info.table.get("Vulcan",0)) and buried==info.get("calderas",[]).size(),key+" loaded calderas")
	expect((buried>=10 and vents==1) if volcano else (buried==0 and vents==0),key+" active vent")
	var sky:=stage.panorama
	if Systems.SYSTEMS.has(key):
		expect(sky.get_shader_parameter("galaxy")==true,key+" missing system")
		var primary:Vector4=sky.get_shader_parameter("globe")
		var secondary:Vector4=sky.get_shader_parameter("luna")
		var axis:Vector3=sky.get_shader_parameter("globe_axis")
		var planet:=Vector3(primary.x,primary.y,primary.z)
		var moon:=Vector3(secondary.x,secondary.y,secondary.z)
		expect(not planets.has(primary) and planet.is_normalized() and moon.is_normalized() and axis.is_normalized(),key+" orbit")
		planets[primary]=true
		expect(planet.angle_to(moon)>asin(primary.w)+asin(secondary.w)+.12,key+" overlapping celestial discs")
		if sky.get_shader_parameter("bands"):
			expect(absf(axis.dot(planet))>.1,key+" edge-on rings")
		if DisplayServer.get_name()!="headless":
			expect(sky.get_shader_parameter("dust_map")!=null and sky.get_shader_parameter("rock_map")!=null,key+" lunar surface")
	else:
		expect(sky.get_shader_parameter("galaxy")!=true,key+" planetary sky on wrong course")
	var found:=0
	for child in stage.scenery.get_children():
		if not child.name.begins_with("Summit_"):continue
		found+=1
		var summit:=child as MeshInstance3D
		var desc:Dictionary=summit.mesh.get_meta("specimen")
		expect(desc.name=="mountain-peak" and desc.lods.size()==3 and desc.maps.size()==9,key+" summit detail")
		var skin:=summit.material_override as ShaderMaterial
		var level:float=skin.get_shader_parameter("ceiling")
		expect(absf(level+205.-stage.course.bounds.get_center().y)<.2,key+" cloud level")
		expect(summit.position.y<level-36. and (summit.global_transform*(Vector3.UP*717.)).y>level+190.,key+" hidden footing")
		if DisplayServer.get_name()!="headless":
			for channel:String in desc.maps:expect(skin.get_shader_parameter(channel)!=null,key+" summit "+channel)
	peaks+=found
	expect(found==Skyline.PEAKS.get(key,[]).size(),key+" skyline count")


# Locations of real shelter and climate at driving height. The offline
# geometry check joins these spans to each route through the course.
# A ray through the edge of a volume is not a sustained change of setting.
func record_spans(stage:Stage,key:String) -> void:
	var marine:=stage.course.id in [7,12]
	var halls:=stage.scenery.arcades
	var spans:=[]
	for rd in stage.course.roads:
		var n:=ceili(rd.length/3.5)
		var present:={}
		var along:=[]
		for i in n+1:
			var s:float=i*rd.length/n
			var pose:Transform3D=rd.sample(s)
			var p:=pose.origin+pose.basis.y*3.1
			var zones:={}
			for row in stage.climate.events:
				var level:=Climate.sea_weight(row,p,stage.level_y) if marine else Climate.weight(row,p)
				if level>=.56:zones[row[0]]=true
			for j in halls.shelters.size():
				if halls.shelters[j].shelter(p)>=.2:zones["#"+str(j)]=true
			for label in present.keys():
				if i==n or label not in zones:
					if s-present[label]>=35.:
						along.append([label,snappedf(present[label],.1),snappedf(s,.1)])
					present.erase(label)
			for label in zones:
				if not present.has(label):present[label]=s
		spans.append(along)
	print("DRIVING_SPANS ",key," ",JSON.stringify(spans))


func split_screen(c: Course) -> void:
	tested+=1
	var key: String=Course.ALL_KEYS[c.track_id]
	var stage:=Stage.new()
	root.add_child(stage)
	stage.build(c,2,4)
	horizon(stage,key)
	if "--coverage" in OS.get_cmdline_user_args():record_spans(stage,key)
	for child in stage.scenery.get_children():
		if not child.name.begins_with("District_"):continue
		var piece:=child as MeshInstance3D
		var radius:float=piece.material_override.get_shader_parameter("reach")
		expect(piece.visibility_range_fade_mode==GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF and piece.visibility_range_end_margin>0.,key+" engine fade")
		expect(piece.visibility_range_end-piece.visibility_range_end_margin>radius*2.61,key+" outside material fade")
	var cams: Array[Camera3D]=[]
	for i in 5:
		var cam:=Camera3D.new()
		cam.cull_mask=1|(2<<mini(i,3))
		stage.add_child(cam)
		cam.global_position=Vector3(14400.,258.,23700.)
		stage.observe(cam)
		cams.append(cam)
	cams[4].queue_free()
	await process_frame
	await process_frame
	stage.advance(.016)
	var climate:=stage.climate
	expect(climate.watchers.size()==4 and climate.veils.size()==4 and climate.in_air.size()==4,key+" preview camera released")
	if stage.weather:expect(stage.weather.size()==4,key+" weather node count")
	var viewer:=cams[0]
	viewer.current=true
	for i in range(1,4):
		var other:=cams[i]
		expect(viewer.environment!=other.environment and viewer.environment!=stage.env,key+" independent environments")
		expect(other.cull_mask & climate.veils[viewer].layers==0,key+" independent sky particles")
	var baseline:=cams[1].environment.fog_density
	var halls:=stage.scenery.arcades
	expect(halls.rooms.size()>=2 and halls.rooms.size()==halls.shelters.size(),key+" indoor and outdoor sections")
	var choices:=0
	for room in halls.rooms:
		if room.branch:choices+=1
		var centre:Array=room.shade[room.shade.size()/2]
		viewer.global_position=Vector3(centre[0],centre[1]+3.,centre[2])
		stage.advance(.06)
		expect(halls.cover(viewer.global_position).a>.2 and climate.in_air[viewer],key+" no light in "+room.title)
		var exposure:=viewer.environment.tonemap_exposure
		for i in 4:stage.advance(.025)
		expect(absf(viewer.environment.tonemap_exposure-exposure)<.00001,key+" indoor exposure buildup")
		expect(not climate.in_air[cams[1]] and absf(cams[1].environment.fog_density-baseline)<.00001,key+" indoor split leakage")
	expect(choices>0,key+" missing indoor choice")
	for row in climate.events:
		viewer.global_position=row[1]
		stage.advance(.07)
		expect(climate.in_air[viewer],key+" no transition at "+row[0]+" y=%.1f water=%.1f"%[row[1].y,stage.level_y])
		expect(not climate.in_air[cams[1]] and absf(cams[1].environment.fog_density-baseline)<.00001,key+" split leakage")
		if stage.course.id in [7,12]:
			if row[0] in ["rays","sunbreak"]:
				var tint:=viewer.environment.fog_light_color
				expect(tint.g>tint.r and viewer.environment.fog_density<.0017,key+" clear water from the upper deck")
			var opposite: Vector3=row[1]
			opposite.y=stage.level_y+(-8. if opposite.y>stage.level_y else 8.)
			expect(Climate.sea_weight(row,opposite,stage.level_y)==0.,key+" wet/dry zone crossover")
		var first:=viewer.environment.fog_density
		for i in 4: stage.advance(.04)
		expect(absf(viewer.environment.fog_density-first)<.00001,key+" fog buildup")
		viewer.global_position=cams[1].global_position
		stage.advance(.03)
		expect(not climate.in_air[viewer] and absf(viewer.environment.fog_density-baseline)<.00001,key+" return to base")
	chase(stage,viewer,key)
	stage.queue_free()
	await process_frame


func run() -> void:
	var full: bool="--all" in OS.get_cmdline_user_args() or "--coverage" in OS.get_cmdline_user_args()
	expect(Plan.EVENTS.size()==Course.Tour.EXTRAS.size(),"all tour courses have atmospheric plans")
	for id in Course.Tour.EXTRAS:
		var c:=Course.new(id)
		centres(c)
		if full or id in [20,29,37,53,57,63,64,74,81,94]:await split_screen(c)
	expect(species==3,"three ambushes")
	if full:
		expect(planets.size()==5,"five distinct skies on new space courses")
		expect(peaks==5,"five snow caps")
	print("Districts %d centres, %d split-screen courses, %d ambushes, %d checks, %d failures"%[events,tested,species,checks,bad])
	quit(1 if bad else 0)
