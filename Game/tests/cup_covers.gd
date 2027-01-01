extends SceneTree
## Build a single BC7 texture with mipmaps per cup. The grid and the large
## preview share it. A matching existing cover survives a calendar rebuild.
const Tour=preload("res://core/world_tour.gd")
const Picker=preload("res://menu/world_picker.gd")
const COVERS := Picker.HERO
const SIZE := Picker.COVER_SIZE
const TARGET := "res://assets/Tracks/Cups"
const SCRATCH := "res://../Build/Review320/Circuit/"


func _initialize() -> void:
	var error:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET))
	var args:=OS.get_cmdline_user_args()
	var photos:="--portraits" in args
	if error!=OK:
		push_error(error_string(error))
		quit(1)
		return
	for i in COVERS.size():
		var id:int=COVERS[i]
		var members:=Tour.CATALOG.slice(Tour.offset(i),Tour.offset(i)+(Tour.COUNT if i else Tour.FIRST))
		assert(id in members)
		var path:=TARGET+"/cup%d.res"%i
		if not photos and ResourceLoader.exists(path):
			var existing:=load(path) as PortableCompressedTexture2D
			if existing and existing.resource_name=="race-%d"%id and existing.get_size()==Vector2(SIZE):
				print("Keep ",path," from ",id)
				continue
		var src:=Image.new()
		if not photos:
			push_error("No race portrait for finale %d. Run cup_portraits.gd --full and rebuild with --portraits."%id)
			quit(1)
			return
		var file:=ProjectSettings.globalize_path(SCRATCH+"portrait-%d.png"%id)
		error=src.load_png_from_buffer(FileAccess.get_file_as_bytes(file))
		if error!=OK or src.get_size()!=Vector2i(3840,2160):
			push_error("Missing or invalid cup source "+str(id))
			quit(1)
			return
		src.resize(SIZE.x,SIZE.y,Image.INTERPOLATE_LANCZOS)
		src.generate_mipmaps()
		var thumb:=PortableCompressedTexture2D.new()
		thumb.resource_name="race-%d"%id
		thumb.keep_compressed_buffer=true
		thumb.create_from_image(src,PortableCompressedTexture2D.COMPRESSION_MODE_BPTC)
		error=ResourceSaver.save(thumb,path)
		var copy:=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE) as PortableCompressedTexture2D
		if error!=OK or not copy or copy.get_size()!=Vector2(SIZE) or copy.get_format()!=Image.FORMAT_BPTC_RGBA or copy.get_image().get_mipmap_count()!=src.get_mipmap_count():
			push_error("Invalid cup cover "+path)
			quit(1)
			return
		print(Tour.CUPS[i]," ",path," from ",id)
	print("9 cup covers, 0 failures")
	quit()
