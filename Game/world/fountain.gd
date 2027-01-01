extends RefCounted
## The shaft inside Magma Switch is attached to a ceiling. In the open
## calderas only the pool and its basalt rim are shared with that mesh.
## Build a single template per world. All animation lives on the GPU,
## with one clock per race and an independent phase per vent.

const CORE := 81
const LAPILLI := 82
const CINDERS := 83

var position:=PackedVector3Array()
var normal:=PackedVector3Array()
var uv:=PackedVector2Array()
var param:=PackedVector2Array()
var indices:=PackedInt32Array()


func basin(source: Mesh) -> void:
	var arrays:=source.surface_get_arrays(0)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var slot:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var map:=PackedInt32Array()
	map.resize(points.size())
	map.fill(-1)
	# Keep the authored footprint, pool and basalt normals. Remove all
	# three ceiling-fed streams, including their disconnected end rings.
	for i in points.size():
		if floori(slot[i].x)==37:continue
		map[i]=position.size()
		position.append(points[i])
		normal.append(arrays[Mesh.ARRAY_NORMAL][i])
		uv.append(slot[i])
		param.append(arrays[Mesh.ARRAY_TEX_UV2][i])
	for i in arrays[Mesh.ARRAY_INDEX]:
		if map[i]>=0:indices.append(map[i])


func skin(kind: int,id: int,rows: int,sides: int) -> void:
	var start:=position.size()
	# Pulses are swept over rings, detached liquid clots use an ellipsoid.
	# Wrap indices, not UVs, so both sides share identical moving edges.
	for row in rows+1:
		var t:=float(row)/rows
		var phi:=(t-.5)*PI
		var rad:=1. if kind==CORE else cos(phi)
		var y:=t if kind==CORE else sin(phi)
		for j in sides:
			var a:=TAU*float(j)/sides
			var axis:=Vector3(cos(a),0.,sin(a))
			position.append(axis*rad+Vector3.UP*y)
			normal.append(axis if kind==CORE else position[-1])
			uv.append(Vector2(float(kind)+.25,t))
			param.append(Vector2(float(id),a))
			if not row:continue
			var a0:=start+(row-1)*sides+j
			var a1:=start+(row-1)*sides+(j+1)%sides
			indices.append(a0)
			indices.append(a1)
			indices.append(a0+sides)
			indices.append(a1)
			indices.append(a1+sides)
			indices.append(a0+sides)


func build(source: Mesh,tier: int) -> ArrayMesh:
	basin(source)
	skin(CORE,0,[24,35,48][tier],[15,22,32][tier])
	for j in [5,7,9][tier]:
		skin(CORE,j+1,[16,23,29][tier],[7,10,12][tier])
	for j in [14,27,42][tier]:
		skin(LAPILLI,j,[4,5,6][tier],[5,7,9][tier])
	for j in [32,61,97][tier]:
		skin(CINDERS,j,3,[4,5,6][tier])
	var out:=[]
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX]=position
	out[Mesh.ARRAY_NORMAL]=normal
	out[Mesh.ARRAY_TEX_UV]=uv
	out[Mesh.ARRAY_TEX_UV2]=param
	out[Mesh.ARRAY_INDEX]=indices
	var shape:=ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out)
	# Includes the whole free flight and basal rocks. No mid-burst cull
	# and no LOD swap between a flat stream and the moving silhouette.
	shape.custom_aabb=AABB(Vector3(-29.,-25.,-29.),Vector3(58.,122.,58.))
	shape.resource_name="Caldera fountain"
	return shape
