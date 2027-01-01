extends SceneTree
## The mixed phase must start and end on an individual, intact silhouette.
## Verify the actual imported meshes. A shape with shared vertices cannot
## identify its level by VERTEX_ID until those ranges have been separated.
const Levels=preload("res://world/leaf_levels.gd")
const Collections=preload("res://world/specimens.gd")
const Wetland=preload("res://world/wetland.gd")
var checks:=0
var failures:=0
var forms:=0
var pairs:=0
var peaks:=0
var seen:={}


func check(ok:bool,message:String)->void:
	checks+=1
	if ok:return
	if failures<24:push_error(message)
	failures+=1


func inside(buf:PackedByteArray,width:int,lo:int,hi:int)->bool:
	if buf.size()%(width*3)!=0 or buf.is_empty():return false
	if width==4:
		for v in buf.to_int32_array():
			if v<lo or v>=hi:return false
	else:
		for offset in range(0,buf.size(),2):
			var v:=buf.decode_u16(offset)
			if v<lo or v>=hi:return false
	return true


func verify(shape:ArrayMesh,kind:String,scanned:=false)->void:
	if kind in Levels.STABLE:
		var old:=0
		for tier in 3:
			var ridge:=Levels.ridge(shape,kind,tier) as ArrayMesh
			var indices:=ridge.surface_get_array_index_len(0)
			check(ridge.has_meta("ridge_level") and indices>=old and not ridge.get("_surfaces")[0].has("lods"),kind+" stable ridge "+str(tier))
			old=indices
		check(old==shape.surface_get_array_index_len(0),kind+" full peak at high")
		peaks+=1
		return
	var mix:=Levels.pair_forms(shape,kind,scanned) as ArrayMesh
	var label:=kind+" "+shape.resource_name
	seen[kind]=true
	check(mix.has_meta("form_start") and mix.has_meta("form_cut"),label+" missing interpolation")
	if not mix.has_meta("form_start"):return
	forms+=1
	var source:Dictionary=shape.get("_surfaces")[0]
	var result:Dictionary=mix.get("_surfaces")[0]
	check(result.index_count==source.index_count and result.vertex_count>=source.vertex_count,label+" complete close model")
	check(shape.surface_get_array_index_len(0)==mix.surface_get_array_index_len(0),label+" close draw")
	check(mix.get_aabb().is_equal_approx(shape.get_aabb()),label+" intact batch bounds")
	var split:Vector3i=mix.get_meta("form_start")
	var edges:Vector3=mix.get_meta("form_cut")
	var width:=4 if result.vertex_count>65536 else 2
	var prev:PackedByteArray=result.index_data
	var lo:=0
	var prior:=0.
	var total:=mini(source.lods.size()/2,3)
	check(result.lods.size()==source.lods.size()+2*total,label+" count")
	for i in total:
		var start:float=result.lods[i*4]
		var finish:float=result.lods[i*4+2]
		var two:PackedByteArray=result.lods[i*4+1]
		var tail:PackedByteArray=result.lods[i*4+3]
		var first:=split[i]
		var stop:=split[i+1] if i+1<total else int(result.vertex_count)
		check(prior<start and start<edges[i] and finish>edges[i],label+" ordered bands "+str(i))
		check(start<edges[i]*(.665 if total<=2 else .744) and finish>edges[i]*(1.09 if total<=2 else 1.021),label+" fade completes inside geometry pair")
		check(two==prev+tail,label+" paired indices")
		check(inside(prev,width,lo,first) and inside(tail,width,first,stop),label+" separate ranges "+str(i))
		check(tail.size()/width==source.lods[i*2+1].size()/(4 if source.vertex_count>65536 else 2),label+" intact lower surface")
		prev=tail
		prior=finish
		lo=first
		pairs+=1
	for i in range(4*total,result.lods.size(),2):
		var cut:float=result.lods[i]
		check(cut>prior and inside(result.lods[i+1],width,lo,result.vertex_count),label+" valid shared tail")
		prior=cut
	check(Levels.pair_forms(mix,kind,scanned)==mix,label+" shared once")


func _initialize()->void:
	for path:String in ["Worlds","Detail/Collection","Detail/Sunbird","Detail/Tundra","Detail/Tour","Detail/Voyager","Detail/Orchard","Detail/Pelagic","Detail/Zephyr","Detail/Reactor","Detail/Shadows","Detail/Summit"]:
		var scene:Node=load("res://assets/Scenery/"+path+".glb").instantiate()
		for o:MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
			var key:=str(o.name)
			if key in Levels.FORMS or key in Levels.SHARED or key in Levels.STABLE:verify(o.mesh,key)
		scene.free()
	for key:String in Collections.TYPES:
		if key in Collections.ROUTES or key in ["AlpineFir","IslandMaple","IslandBorder"]:continue
		var draw:Array=Collections.TYPES[key]
		for part:String in draw[1]:
			var mesh:=load(Collections.PATH+draw[0]+"-"+part+".res") as ArrayMesh
			verify(mesh,key,true)
	for name:String in Wetland.MARSH:
		var marsh:=load(Wetland.SPECIMENS+name+".res") as ArrayMesh
		verify(marsh,name,true)
	check(peaks==Levels.STABLE.size(),"complete silhouette library")
	for key:String in Levels.SHARED+Levels.FORMS:
		if key=="Ferns":continue # The fern reuses the already checked Bush mesh.
		check(key in seen,key+" covered")
	print("Scenery transitions ",forms," surfaces, ",pairs," blends, ",peaks," fixed silhouettes. ",checks," checks, ",failures," failures")
	quit(int(failures>0))
