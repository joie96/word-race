extends RefCounted
## Only the conservative bed, measured beneath both visible triangulations,
## participates in culling. Water, road jumps, foliage and tunnels are not
## rasterised into the software mask.
const STRIDE:=4


static func add(parent:Node,span:float,origin:Vector2,samples:PackedFloat32Array)->void:
	var size:=roundi(sqrt(samples.size()))
	if size<2 or size*size!=samples.size():return
	var points:=PackedVector3Array()
	var faces:=PackedInt32Array()
	points.resize(samples.size())
	faces.resize(6*(size-1)*(size-1))
	var step:=STRIDE*span
	var j:=0
	for z in size:
		for x in size:
			var p:=z*size+x
			points[p]=Vector3(x*step+origin.x,samples[p],z*step+origin.y)
			if z==size-1 or x==size-1:continue
			faces[j]=p
			faces[j+1]=p+1
			faces[j+2]=p+size
			faces[j+3]=p+size
			faces[j+4]=p+1
			faces[j+5]=p+size+1
			j+=6
	var instance:=OccluderInstance3D.new()
	instance.name="RockShelter"
	var proxy:=ArrayOccluder3D.new()
	proxy.set_arrays(points,faces)
	instance.occluder=proxy
	parent.add_child(instance)
