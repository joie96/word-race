extends RefCounted
## Prefiltered HDR radiance sampled along every road. The samples
## are shared at junctions, including the two ends of the starting line.
const Course = preload("res://race/course.gd")
const PATH := "res://assets/Scenery/%s.light"
const SIZE := 128
const STEP := 18.
const SIGNATURE := "WRL3"
const COMPRESSED := "WRZ3"
# RGB8 for a complete mip chain down to 1x1 (3 * sum of powers of 4).
# The rough surfaces use spherical convolution, not a box blur of log RGB.
const BYTES := 4*SIZE*SIZE-1
var route: Array[PackedInt32Array] = []
var points := PackedVector3Array()
var field: Texture2DArray


static func interval(e: Course.Road) -> Vector4:
	var divisions := maxi(1,ceili(e.length/STEP))
	return Vector4(e.id,e.start,divisions/(e.end-e.start),divisions)


func locate(course: Course) -> void:
	var nodes := {}
	for e in course.roads:
		var list := PackedInt32Array()
		var divisions := int(interval(e).w)
		for i in divisions+1:
			var frame := e.sample(e.length*float(i)/divisions)
			# The key is on the road. Take the measurement just above a
			# typical roof, including when the track goes upside down.
			var key := Vector3i((frame.origin*2.).round())
			if not nodes.has(key):
				nodes[key] = points.size()
				points.append(frame.origin+frame.basis.y*1.63)
			list.append(nodes[key])
		route.append(list)


func stamp() -> int:
	# A change to a road should invalidate the bake, even if the sample
	# count stays the same. Use whole centimetres to tolerate float noise.
	var hash_code := 11
	for p in points:
		for c in 3:
			hash_code = (hash_code*131+roundi(p[c]*100.))&0x7fffffff
	return hash_code


func read(course: Course) -> bool:
	var path := PATH%Course.ALL_KEYS[course.track_id]
	if not FileAccess.file_exists(path): return false
	locate(course)
	var file := FileAccess.open(path,FileAccess.READ)
	if not file: return false
	var bytes := BYTES
	var header := file.get_buffer(4).get_string_from_ascii()
	if header not in [SIGNATURE,COMPRESSED] or file.get_32()!=SIZE or file.get_32()!=points.size() or file.get_32()!=stamp():
		push_warning("Lighting needs rebuilding for "+Course.ALL_NAMES[course.track_id])
		return false
	# Only the current circuit is unpacked. Every mip level retains the exact
	# filtered bytes from the six camera views, also on the longest route.
	var raw := PackedByteArray()
	if header==COMPRESSED:
		raw=file.get_buffer(file.get_length()-16).decompress(bytes*points.size(),FileAccess.COMPRESSION_ZSTD)
		if raw.size()!=bytes*points.size(): return false
	elif file.get_length()!=16+bytes*points.size(): return false
	var data: Array[Image] = []
	for i in points.size():
		var pixels := file.get_buffer(bytes) if raw.is_empty() else raw.slice(i*bytes,(i+1)*bytes)
		var tile := Image.create_from_data(SIZE,SIZE,true,Image.FORMAT_RGB8,pixels)
		data.append(tile)
	file.close()
	field = Texture2DArray.new()
	return field.create_from_images(data)==OK


# Pack the full world position and a shared texture layer per knot.
# Interpolate only inside the current route, even across a flyover.
func bind_track(materials: Array) -> void:
	var width := 0
	for chain in route: width = maxi(width,chain.size())
	var image := Image.create_empty(width,route.size(),false,Image.FORMAT_RGBAF)
	for row in route.size():
		var chain := route[row]
		for i in chain.size():
			var index := chain[i]
			var origin := points[index]
			image.set_pixel(i,row,Color(origin.x,origin.y,origin.z,index))
	var coordinates := ImageTexture.create_from_image(image)
	for mat: ShaderMaterial in materials:
		if not mat: continue
		mat.set_shader_parameter("track_photos",field)
		mat.set_shader_parameter("photo_positions",coordinates)
		mat.set_shader_parameter("surveyed",true)


func bind(drivers: Array) -> void:
	for d in drivers:
		for material in d.rig.reflectors:
			material.set_shader_parameter("sky_samples",field)


func update(drivers: Array) -> void:
	for d in drivers:
		if not d.rig.visible: continue
		var e: Course.Road = d.road()
		var chain := route[e.id]
		var t := e.fraction(fposmod(d.distance,d.course.length_m))*(chain.size()-1)
		var a := mini(floori(t),chain.size()-2)
		var i := chain[a]
		var j := chain[a+1]
		var blend := t-a
		var start: Vector3 = d.rig.position-points[i]
		var end: Vector3 = d.rig.position-points[j]
		var weights := Vector3(i,j,blend)
		for material in d.rig.reflectors:
			material.set_shader_parameter("light_pair",weights)
			material.set_shader_parameter("offset_a",start)
			material.set_shader_parameter("offset_b",end)
