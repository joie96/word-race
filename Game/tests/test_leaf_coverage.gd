extends SceneTree
## Inspect the imported textures used for alpha-tested leaves. A lost
## alpha channel turns the canopy into polygons, while a bad mip chain
## thins out the foliage when viewed from a greater distance.
const Specimens = preload("res://world/specimens.gd")
const Library = preload("res://world/surface_library.gd")
const Quality = preload("res://core/quality.gd")
var checked := 0
var failures := 0


func expect(ok: bool,label: String) -> void:
	checked+=1
	if not ok:
		failures+=1
		if failures<=14: push_error(label)


func inspect(path: String,cut: float) -> void:
	var tex := load(path) as Texture2D
	expect(tex!=null,path+" resource")
	if not tex: return
	var settings := ConfigFile.new()
	expect(settings.load(path+".import")==OK,path+" import data")
	expect(settings.get_value("params","mipmaps/preserve_alpha_test_coverage",false),path+" coverage")
	var threshold: float = settings.get_value("params","mipmaps/alpha_test_threshold",-1.)
	expect(is_equal_approx(threshold,cut),path+" cutout threshold")
	var atlas := tex.get_image()
	expect(atlas!=null and not atlas.is_empty(),path+" readable atlas")
	if not atlas or atlas.is_empty(): return
	var w := atlas.get_width()
	var h := atlas.get_height()
	expect(atlas.has_mipmaps() and atlas.get_format()==Image.FORMAT_BPTC_RGBA,path+" mip format")
	var levels := 0
	while (maxi(w,h)>>levels)>1: levels+=1
	expect(atlas.get_mipmap_count()==levels,path+" full mip chain")
	# The two lower profile settings must start at a prefiltered level
	# of this exact image. An explicit texture setting overrides the LOD.
	for tier in 4:
		Quality.custom.textures=tier+1
		Quality.custom.lod=4-tier
		var mips := Quality.texture(path,2).get_image()
		var skip := 0
		while (maxi(w,h)>>skip)>[1024,2048,4096,4096][tier]: skip+=1
		expect(mips.get_size()==Vector2i(w>>skip,h>>skip),path+" dimensions "+str(tier))
		expect(mips.get_format()==atlas.get_format() and mips.get_mipmap_count()==levels-skip,path+" levels "+str(tier))
		expect(mips.get_data()==atlas.get_data().slice(atlas.get_mipmap_offset(skip)),path+" texture data "+str(tier))
	Quality.restore()
	if atlas.is_compressed() and atlas.decompress()!=OK:
		expect(false,path+" decompress")
		return
	atlas.convert(Image.FORMAT_RGBA8)
	var pixels := atlas.get_data()
	var coverage := []
	var a := ceili(cut*255.)
	for j in atlas.get_mipmap_count()+1:
		var nx := maxi(1,w>>j)
		var ny := maxi(1,h>>j)
		# Very small levels are quantised in 4x4 blocks. At 64 pixels
		# there is still enough information to check the silhouette.
		if mini(nx,ny)<64: break
		var visible := 0
		var start := atlas.get_mipmap_offset(j)+3
		for i in range(start,start+nx*ny*4,4):
			if pixels[i]>=a: visible+=1
		var fraction := float(visible)/(nx*ny)
		if j==0:
			expect(fraction>.035 and fraction<.95,path+" no cutout")
		else:
			var tolerance := .025 if cut==.39 else .05
			expect(absf(fraction-coverage[0])<tolerance,path+" coverage at "+str(nx)+" × "+str(ny))
		coverage.append(snappedf(fraction,.0001))
	expect(coverage.size()>=4,path+" leaf resolution")
	print(path.get_file().trim_suffix(".png")," ",w,"x",h," ",coverage)


func shader_cut(file: String,cut: float,ext: String=".gdshaderinc") -> void:
	var pattern := RegEx.new()
	if pattern.compile(r"(?m)^\s*ALPHA_SCISSOR_THRESHOLD\s*=\s*(\d*\.\d+)\s*;")!=OK:
		expect(false,"invalid coverage pattern")
		return
	var code := FileAccess.get_file_as_string("res://world/"+file+ext)
	var matches := pattern.search_all(code)
	expect(matches.size()==1 and is_equal_approx(matches[0].get_string(1).to_float(),cut),file+" shader threshold")


func canopy_cut() -> void:
	# The close palm strips need a slightly more open mask than a
	# complete frond. The shadow cascade must make the identical choice.
	var threshold := RegEx.new()
	if threshold.compile(r"(?m)^\s*ALPHA_SCISSOR_THRESHOLD\s*=\s*leaf_cutoff\(leaf_uv\)\s*;")!=OK:
		expect(false,"invalid leaf cutoff pattern")
		return
	for path: String in ["leaves.gdshaderinc","leaf_shadow.gdshader"]:
		var shader := FileAccess.get_file_as_string("res://world/"+path)
		expect(shader.contains('#include "leaf_motion.gdshaderinc"') and threshold.search_all(shader).size()==1,path+" shared cutout")
	var motion := FileAccess.get_file_as_string("res://world/leaf_motion.gdshaderinc")
	expect(motion.contains("return (palmette && coords.x>.5 && coords.y>.5) ? .322 : .39;"),"Palm strips and frond mask")


func _initialize() -> void:
	canopy_cut()
	shader_cut("botany",.41)
	var fern := FileAccess.get_file_as_string("res://world/wall_fern.gdshader")
	expect(fern.contains("const float FERN_CUT = .34;"),"Fern cutoff")
	var masks := {Library.CROWN:.39,Library.PALM:.39,Library.FROND:.39}
	for spec: Array in Specimens.TYPES.values():
		if "snow" in spec[1]:
			var snow:=load(Specimens.PATH+spec[0]+"-snow.res") as ArrayMesh
			var caps: Dictionary=snow.get_meta("specimen")
			expect(caps.mask and caps.maps.pigment=="Frost.png" and caps.maps.relief_map=="FrostLight.png","Spruce surface")
			masks[Specimens.PATH+caps.maps.pigment]=.41
		if "leaves" not in spec[1]: continue
		var mesh := load(Specimens.PATH+spec[0]+"-leaves.res") as ArrayMesh
		var info: Dictionary=mesh.get_meta("specimen")
		for chart: String in ["maps","spring"]:
			if not info.has(chart): continue
			for uniform: String in info[chart]:
				if not uniform.begins_with("pigment"): continue
				# The agave blades use opaque geometry, only the teeth
				# on their edge use a separate transparent texture.
				if spec[0]=="agave-rosette" and uniform!="pigment_spines": continue
				masks[Specimens.PATH+info[chart][uniform]]=.34 if spec[0]=="harts-tongue-fern" else .41
	expect(masks.size()==18 and masks.has(Specimens.PATH+"Needles.png"),"leaf mask inventory")
	for path: String in masks: inspect(path,masks[path])
	print(checked," checks, ",failures," failures on ",masks.size()," masks")
	quit(int(failures>0))
