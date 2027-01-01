extends RefCounted
## Physical cloud volumes for the three storm passages. A level is a complete
## 3D field so a low texture budget never needs to upload the other levels.
const Course = preload("res://race/course.gd")
const MAGIC := "WRV2"
const LEVELS := 3


static func box(a: Array) -> Vector3:
	var r := maxf(a[2].x,a[2].y)
	return Vector3(r+48.,r+42.,a[0].distance_to(a[1])*.5+19.)


static func dimensions(extent: Vector3) -> Vector3i:
	var shape := Vector3i((extent*(2./16.)).ceil())*16
	return shape.maxi(48)


static func path(sector: int, n: int) -> String:
	return "res://assets/data/%s-%d.vap"%[Course.KEYS[sector],n]


static func load_level(sector: int, n: int, extent: Vector3, mip: int) -> ImageTexture3D:
	var file := FileAccess.open(path(sector,n),FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii()!=MAGIC: return null
	var size := Vector3i(file.get_32(),file.get_32(),file.get_32())
	if size!=dimensions(extent) or mip<0 or mip>=LEVELS: return null
	for level in LEVELS:
		var length := file.get_32()
		if length<=0 or file.get_position()+length>file.get_length(): return null
		if level<mip:
			file.seek(file.get_position()+length)
			size/=2
			continue
		var bytes := size.x*size.y*4
		var source := file.get_buffer(length).decompress(bytes*size.z,FileAccess.COMPRESSION_ZSTD)
		if source.size()!=bytes*size.z: return null
		var slices: Array[Image]=[]
		for z in size.z:
			slices.append(Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,source.slice(z*bytes,(z+1)*bytes)))
		var volume := ImageTexture3D.new()
		if volume.create(Image.FORMAT_RGBA8,size.x,size.y,size.z,false,slices)==OK: return volume
		break
	return null
