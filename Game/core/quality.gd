extends RefCounted
## The display controls and the rendering preset are independent. Changing a
## preset leaves VSync, a frame cap and an explicit resolution alone.
const Lang = preload("res://i18n/language.gd")
const MAIN := "Display & Graphics"
const EXTRA := "Advanced Graphics"
const PAGES := [MAIN,EXTRA]
const SCREEN := "Display Mode"
const PRESET := "Graphics Preset"
const RESET := "Restore Defaults"
const PROFILES := ["Performance","Medium","High","Ultra"]
const LABELS := ["Default","Low","Medium","High","Ultra"]
const KEYS := ["scale","sync","limit","textures","lod","edges",
	"filter","distance","shadows","reflections","occlusion","light","fog"]
const NAMES := ["Render Resolution","VSync","Frame Rate Cap","Texture Quality","Level of Detail","Anti-Aliasing",
	"Anisotropic Filtering","View Distance","Shadow Quality","Reflections","Ambient Occlusion","Indirect Lighting","Volumetric Fog"]
const VALUES := [
	["Default","75 %","90 %","100 %","115 %","125 %"],
	["Off","On","Adaptive"],["Unlimited","60","90","120","144","165","240"],
	LABELS,LABELS,["Default","FXAA","SMAA","2× MSAA","4× MSAA","8× MSAA"],
	["Default","Off","2×","4×","8×","16×"],LABELS,["Default","Off","Low","Medium","High","Ultra"],
	["Default","Low","Standard","High"],["Default","Off","On"],
	["Default","Standard","High"],["Default","Off","On"]
]
const HELP := [
	["3D resolution for each player’s view.","100% matches the window resolution."],
	["Syncs the frame rate to your display.","Adaptive mode adjusts at low frame rates."],
	["Sets the maximum frame rate.","Driving physics still run at 120 Hz."],
	["Sets the sharpness of surface details.","Higher settings use more video memory."],
	["Controls how far away you can see fine","details on cars and in the scenery."],
	["Smooths edges on cars, rails, and cables.","More samples take longer to render."],
	["Keeps road markings and patterns sharp","when viewed at shallow angles."],
	["How far you can see rings, signs, and buildings.","Distant objects fade out gradually."],
	["Adjusts the sharpness and range of sun shadows.","Ultra softens shadows in the distance."],
	["Standard broadens highlights on paint.","High also reflects objects on screen."],
	["Adds shading to seams, edges, and crevices.","Tire shadows are always on."],
	["High adds color from nearby surfaces.","Track lighting is always on."],
	["Shows light shafts in fog and clouds.","This adds rendering work for each view."]
]
const RENDER_SCALE := [1.,.75,.9,1.,1.15,1.25]
const SHADOW_RANGE := [0.,0.,120.,240.,420.,650.]
const FRAME_LIMIT := [0,60,90,120,144,165,240]
const SYNC := [DisplayServer.VSYNC_DISABLED,DisplayServer.VSYNC_ENABLED,DisplayServer.VSYNC_ADAPTIVE]
# Performance, Medium, High. Ultra adds the most expensive effects without
# changing the physics or creating a fourth gameplay detail tier.
const DEFAULTS := {"scale":[1,2,3],"textures":[1,2,3],"lod":[1,2,3],"edges":[1,2,3],
	"filter":[2,3,4],"distance":[1,2,3],"shadows":[1,2,4],"reflections":[1,2,2],"occlusion":[1,1,1],
	"light":[1,1,1],"fog":[1,1,2]}
const ULTRA := {"textures":4,"lod":4,"edges":4,"filter":5,"distance":4,"shadows":5,
	"reflections":3,"occlusion":2,"light":2,"fog":2}
static var custom := {
	"scale":0,"sync":0,"limit":0,"textures":0,"lod":0,"edges":0,
	"filter":0,"distance":0,"shadows":0,"reflections":0,"occlusion":0,"light":0,"fog":0
}


static func restore() -> void:
	for key in KEYS: custom[key] = 0


static func read(file: ConfigFile) -> void:
	for i in KEYS.size():
		custom[KEYS[i]] = clampi(int(file.get_value("video",KEYS[i],0)),0,VALUES[i].size()-1)


static func save(file: ConfigFile) -> void:
	for key in KEYS: file.set_value("video",key,custom[key])


static func option(key: String,level: int) -> int:
	if custom[key]!=0 or not DEFAULTS.has(key): return custom[key]
	return DEFAULTS[key][level]


static func preset(level: int) -> int:
	var matches := true
	var extreme := level==2
	for key: String in ULTRA:
		var v := option(key,level)
		matches = matches and v==DEFAULTS[key][level]
		extreme = extreme and v==ULTRA[key]
	if extreme: return 3
	return level if matches else -1


static func select(index: int,settings: Dictionary) -> void:
	settings.quality = mini(index,2)
	for key: String in ULTRA:
		custom[key] = ULTRA[key] if index==3 else 0


static func entries(page: String) -> Array:
	if page==MAIN:
		return [SCREEN]+NAMES.slice(0,3)+[PRESET]+NAMES.slice(3,6)+[EXTRA,RESET,"Back"]
	return NAMES.slice(6)+["Back"]


static func adjustable(item: String) -> bool:
	return item in NAMES or item in [SCREEN,PRESET]


static func label(index: int,level: int) -> String:
	return VALUES[index][option(KEYS[index],level)]


static func value(item: String,settings: Dictionary) -> String:
	if item==SCREEN: return "Fullscreen" if settings.window else "Windowed"
	if item==PRESET:
		var profile := preset(settings.quality)
		return PROFILES[profile] if profile>=0 else "Custom"
	return label(NAMES.find(item),settings.quality)


static func change(item: String,delta: int,settings: Dictionary) -> void:
	if item==SCREEN:
		settings.window = 1-int(settings.window)
	elif item==PRESET:
		var profile := preset(settings.quality)
		if profile<0: select(settings.quality,settings)
		else: select(wrapi(profile+delta,0,PROFILES.size()),settings)
	else:
		var i := NAMES.find(item)
		if i<0: return
		var key: String = KEYS[i]
		var first := 1 if DEFAULTS.has(key) else 0
		var v := wrapi(option(key,settings.quality)+delta,first,VALUES[i].size())
		# Cycling never lands on a duplicate "preset" value.
		custom[key] = 0 if key!="scale" and first and DEFAULTS[key][settings.quality]==v else v


static func hint(item: String,level: int) -> Array:
	if item==SCREEN: return ["Play in a window or in fullscreen."]
	if item==PRESET:
		if preset(level)<0: return ["Custom settings are active. Press left or",Lang.text("right to restore the ")+Lang.text(PROFILES[level])+Lang.text(" preset first.")]
		return ["Sets graphics quality for all tracks.","You can adjust individual settings afterward."]
	if item==RESET: return ["Restores High quality and 100% resolution.","Turns off VSync and the frame rate cap."]
	if item==EXTRA: return ["Adjust view distance, shadows, and lighting."]
	if item in NAMES: return HELP[NAMES.find(item)]
	return ["Changes are saved automatically."]


static func enabled(effect: String,preset_value: bool) -> bool:
	return preset_value if custom[effect]==0 else custom[effect]==2


# A single finite-size source selects a more expensive lighting path
# across the viewport. Keep every source, its tint, energy, attenuation
# and range. Only the lowest reflection tier uses point highlights.
static func highlight_size(level: int,radius: float) -> float:
	return radius if option("reflections",level)>=2 else .0


static func screen_reflections(in_garage: bool=false) -> bool:
	return in_garage if custom.reflections==0 else custom.reflections==3


static func render_scale(level: int) -> float:
	return RENDER_SCALE[option("scale",level)]


static func antialias(level: int,_count: int) -> Viewport.MSAA:
	return [Viewport.MSAA_DISABLED,Viewport.MSAA_DISABLED,Viewport.MSAA_DISABLED,
		Viewport.MSAA_2X,Viewport.MSAA_4X,Viewport.MSAA_8X][option("edges",level)]


static func apply_surface_quality(view: Viewport,level: int) -> void:
	# Pixel-space error. A model close to a camera can always reach the
	# original, unabridged mesh. Each quadrant evaluates its own screen size.
	view.mesh_lod_threshold = [3.7,2.1,1.08,.46][option("lod",level)-1]
	var t := option("textures",level)-1
	view.anisotropic_filtering_level = [Viewport.ANISOTROPY_DISABLED,Viewport.ANISOTROPY_2X,
		Viewport.ANISOTROPY_4X,Viewport.ANISOTROPY_8X,Viewport.ANISOTROPY_16X][option("filter",level)-1]
	view.texture_mipmap_bias = [.58,.22,0.,-.28][t]


# All six bodies and all views can reference one reduced texture. Hold
# only weak references so the next track can reclaim the last biome.
static var mip_views := {}


static func texture(path: String,level: int,sky := false) -> Texture2D:
	var quality := option("textures",level)
	if quality>=3: return load(path) as Texture2D
	var limit := (1024 if quality==1 else 2048)*(2 if sky else 1)
	var key := "%s@%d"%[path,limit]
	if mip_views.has(key):
		var current: Texture2D = mip_views[key].get_ref()
		if current: return current
	var source := load(path) as Texture2D
	if not source: return source
	var size := Vector2i(source.get_size())
	var skip := 0
	while maxi(size.x,size.y)>limit:
		size = Vector2i(maxi(1,size.x>>1),maxi(1,size.y>>1))
		skip += 1
	if skip==0: return source
	# Reuse the prefiltered BC blocks. No JPEG decoding, CPU resizing or
	# runtime recompression. All mips below the new top level stay intact.
	var image := source.get_image()
	if not image or image.get_mipmap_count()<skip: return source
	var tail := image.get_data().slice(image.get_mipmap_offset(skip))
	var reduced := Image.create_from_data(size.x,size.y,true,image.get_format(),tail)
	if not reduced or reduced.is_empty(): return source
	var texture_view := ImageTexture.create_from_image(reduced)
	mip_views[key] = weakref(texture_view)
	return texture_view


static func shadow_pixels(level: int,count: int) -> int:
	# Four 1080p quadrants share the same total number of sun-shadow
	# samples as a 4K view. The preset never shortens shadow distance.
	var tier := option("shadows",level)
	if tier>=5: return 8192
	if tier>=4 and count<=2: return 4096
	return 2048


static func shadow_filter(level: int) -> RenderingServer.ShadowQuality:
	return RenderingServer.SHADOW_QUALITY_SOFT_HIGH if option("shadows",level)==5 else RenderingServer.SHADOW_QUALITY_SOFT_LOW


static func detail(level: int,count: int) -> int:
	var models := option("lod",level)-1
	return mini(models,1) if count>=3 and models<3 else mini(models,2)


static func distance_level(level: int) -> int:
	return option("distance",level)-1


static func shadow_distance(level: int) -> float:
	return SHADOW_RANGE[option("shadows",level)]


static func ring_distance(level: int) -> float:
	return [328.,515.,780.,1180.][distance_level(level)]


static func guide_distance(level: int) -> float:
	return [320.,440.,580.,760.][distance_level(level)]


static func horizon(level: int) -> float:
	return [1710.,2440.,3220.,4350.][distance_level(level)]


static func visibility(node: GeometryInstance3D,limit: float,span: float) -> void:
	node.visibility_range_end = limit
	node.visibility_range_end_margin = minf(limit*.43,span)
	node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


static func object_range(level: int,limit: float) -> float:
	return limit*[1.,1.36,1.96,2.77][distance_level(level)]


static func landscape_range(level: int,limit: float,distant: bool) -> float:
	if distant: return [.87,.93,.97,.99][distance_level(level)]*horizon(level)
	return minf(horizon(level)*.93,limit*[.87,1.17,1.51,2.01][distance_level(level)])
