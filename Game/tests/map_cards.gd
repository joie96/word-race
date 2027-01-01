extends SceneTree
## Build the track diagrams once after changing a .road file. Run headless
## first, import the SVGs, then run with --cards to bind the new pictures.
const Course = preload("res://race/course.gd")
const Card = preload("res://menu/track_card.gd")
const UI = preload("res://ui/style.gd")
const Radar = preload("res://ui/radar.gd")
const Overpasses=preload("res://tests/map_overpasses.gd")
const DIRECTORY := "res://assets/Tracks/guides"
const SIZE := Vector2(320,192)
const GUIDE_TILE := 3.5
const RADAR_TILE := 3.25
const RIM := 1.65


# Both projections place the same eight by two checks across the actual
# finish. The dark backing and fine light edge separate them from either
# ribbon. Bake into the shared map so split screen adds no draw calls.
class Finish:
	static func svg(at: Vector2,axis: Vector2,tile: float) -> String:
		var cols:=PackedStringArray()
		cols.append('<g id="finish" transform="translate(%.4f %.4f) rotate(%.5f)">'%[at.x,at.y,rad_to_deg(axis.angle())])
		for border: float in [RIM,.47,0.]:
			var extent:=Vector2(tile,4.*tile)+Vector2.ONE*border
			var tint:="#ffffff" if border==.47 else "#050811"
			cols.append('<rect x="%.3f" y="%.3f" width="%.3f" height="%.3f" fill="%s"/>'%[-extent.x,-extent.y,extent.x*2.,extent.y*2.,tint])
		for i in 8:
			cols.append('<rect x="%.3f" y="%.3f" width="%.3f" height="%.3f" fill="#ffffff"/>'%[-tile if i%2==0 else 0.,float(i-4)*tile,tile,tile])
		cols.append('</g>')
		return "\n".join(cols)


	static func guide_scale(bounds: Rect2,start: Vector2,direction: Vector2) -> float:
		var scale_map := minf(297./maxf(1.,bounds.size.x),168./maxf(1.,bounds.size.y))
		# Keep a consistent stripe size even when the grid sits on a map edge.
		var reach:=direction.normalized().abs()
		var inset:=reach*(GUIDE_TILE+RIM)+Vector2(reach.y,reach.x)*(4.*GUIDE_TILE+RIM)
		var space:=SIZE*.5-inset-Vector2.ONE
		var offset:=(start-bounds.get_center()).abs()
		return minf(scale_map,minf(space.x/maxf(1.,offset.x),space.y/maxf(1.,offset.y)))


class Layout:
	var card := Card.new()
	var lines: Array[PackedVector2Array] = []
	var elevations: Array[PackedFloat32Array] = []
	var road_ids := PackedByteArray()
	var grid_direction := Vector2.ZERO


	func _init(course: Course) -> void:
		card.id = course.track_id
		card.jumps = course.jumps.size()
		if not course.tour.is_empty():
			var labels := PackedStringArray()
			var sections := ""
			for area in course.tour.features: sections+=str(area[0]).to_lower()
			if course.tour.has("inverted"): labels.append("INVERTED FORK")
			if course.tour.has("thirds"): labels.append("THREE-WAY FORK")
			var names:={"loop":"LOOP","mirror":"INVERTED","cliff":"VERTICAL HAIRPIN",
				"well":"LOW HAIRPIN","dive":"DIVE SHAFT","lift":"STEEP CLIMB"}
			for trick: Array in course.tour.get("tricks",[]):
				var tag:String=names[trick[0]]
				if tag not in labels:labels.append(tag)
			if "i" in sections and "INVERTED" not in labels and not course.tour.has("inverted"): labels.append("INVERTED")
			for section in course.roads:
				if section.ice.y>0.:
					labels.insert(mini(2,labels.size()),"ICE PATCHES")
					break
			if card.id in Course.Tour.SPIRALS: labels.append("SPIRAL")
			if course.tour.has("half"):labels.append("HALF RAMP")
			if "q" in sections: labels.append("CORKSCREW")
			if "h" in sections: labels.append("HIGH ROUTE")
			if "b" in sections and not course.tour.has("half"): labels.append("SHORTCUT")
			if "n" in sections or course.tour.has("necks"):labels.append("NARROWS")
			if "l" in sections or "r" in sections: labels.append("WALL RIDE")
			if "t" in sections: labels.append("GALLERY")
			if not labels.size(): labels.append("RAMP")
			if not course.switches.is_empty(): labels.append("FIRE WHEEL")
			card.features="   •   ".join(labels.slice(0,3))
		card.length_m = course.length_m
		card.journey = Curve2D.new()
		card.journey.bake_interval = 1.15
		var bounds := Rect2()
		road_ids.resize(course.roads.size())
		for road in course.roads:
			var line := PackedVector2Array()
			var levels:=PackedFloat32Array()
			for i in road.frames.size():
				if i%4!=0 and i+1!=road.frames.size(): continue
				var p := road.frames[i].origin
				var pt := Vector2(p.x,p.z*.79-p.y*.66)
				if lines.is_empty() and line.is_empty(): bounds.position=pt
				line.append(pt)
				levels.append(p.y)
				bounds=bounds.expand(pt)
			lines.append(line)
			elevations.append(levels)
		var grid := lines[course.first]
		# On Wildwood the first straight is shorter than one marker
		# sample. Keep its exact tangent before thinning the arrow path.
		grid_direction = grid[1]-grid[0]
		var scale_map := Finish.guide_scale(bounds,grid[0],grid_direction)
		card.panel_width = clampf(bounds.size.x*scale_map+66.,239.,360.)
		for n in lines.size():
			var path := PackedVector2Array()
			var levels:=PackedFloat32Array()
			for i in lines[n].size():
				var p := (lines[n][i]-bounds.get_center())*scale_map
				if path.is_empty() or p.distance_squared_to(path[-1])>.024:
					path.append(p)
					levels.append(elevations[n][i])
			lines[n]=path
			elevations[n]=levels
		for road in course.main:
			road_ids[road.id]=1
			for p in lines[road.id]:
				var count := card.journey.point_count
				if count==0 or card.journey.get_point_position(count-1).distance_squared_to(p)>.064:
					card.journey.add_point(p)
		card.journey.add_point(card.journey.get_point_position(0))


	func svg_path() -> String:
		return DIRECTORY+"/%s.svg"%Course.ALL_KEYS[card.id]


	func svg() -> String:
		var document := PackedStringArray()
		document.append('<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="768" viewBox="-160 -96 320 192" fill="none" stroke-linecap="round" stroke-linejoin="round">')
		var paths := PackedStringArray()
		for line in lines:
			var points := PackedStringArray()
			for p in line: points.append("%.3f,%.3f"%[p.x,p.y])
			paths.append("M"+" ".join(points))
		# A second leg must never obscure the first one at the fork.
		document.append('<path stroke="#%s" stroke-width="9.3" d="%s"/>'%[UI.NIGHT.to_html(false)," ".join(paths)])
		for main in 2:
			var matching := PackedStringArray()
			for i in paths.size():
				if road_ids[i]==main: matching.append(paths[i])
			if matching.is_empty(): continue
			document.append('<path stroke="#%s" stroke-width="%.1f" d="%s"/>'%[UI.AQUA.to_html(false) if main else "94acd3",4.6 if main else 3.2," ".join(matching)])
		if card.id>=Course.Tour.FIRST:
			document.append(Overpasses.ink(Overpasses.spans(lines,elevations,road_ids,false),false))
		var start := card.journey.get_point_position(0)
		document.append(Finish.svg(start,grid_direction,GUIDE_TILE))
		document.append("</svg>\n")
		return "\n".join(document)


static func radar_spans(course:Course) -> Array:
	var lines:Array[PackedVector2Array]=[]
	var elevations:Array[PackedFloat32Array]=[]
	var chosen:=PackedByteArray()
	var plan:=Radar.projection(course)
	for road in course.roads:
		var path:=PackedVector2Array()
		var levels:=PackedFloat32Array()
		chosen.append(int(course.main.has(road)))
		for i in road.frames.size():
			if i%6!=0 and i+1!=road.frames.size(): continue
			var v:=road.frames[i].origin
			var p:=plan*Vector2(v.x,v.z)
			if not path.is_empty() and p.distance_squared_to(path[-1])<.0016:continue
			path.append(p)
			levels.append(v.y)
		lines.append(path)
		elevations.append(levels)
	return Overpasses.spans(lines,elevations,chosen,true)


static func radar_svg(course: Course) -> String:
	var transform := Radar.projection(course)
	var lines := PackedStringArray()
	var main := PackedStringArray()
	var paths := course.polylines()
	var start := transform*paths[course.first][0]
	for id in paths.size():
		var points := PackedStringArray()
		var previous := Vector2.INF
		for source in paths[id]:
			var p := transform*source
			if p.distance_squared_to(previous)<.0016: continue
			points.append("%.3f,%.3f"%[p.x,p.y])
			previous=p
		if points.size()<2: continue
		var line := "M"+" ".join(points)
		lines.append(line)
		if course.main.has(course.roads[id]): main.append(line)
	# Projected loops can reverse direction by 180 degrees. A round
	# join has a bounded radius even when adjoining segments coincide.
	var pixels := Radar.WIDTH*Radar.DENSITY
	var half := Radar.WIDTH/2
	var parts := PackedStringArray([
		'<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="-%d -%d %d %d" fill="none" stroke-linecap="round" stroke-linejoin="round">'%[pixels,pixels,half,half,Radar.WIDTH,Radar.WIDTH],
		'<circle r="81" fill="#020c21" fill-opacity="0.675" stroke="#6995b9" stroke-opacity="0.34" stroke-width="0.8"/>',
		'<path stroke="#74b9dd" stroke-opacity="0.69" stroke-width="1.8" d="M-57.50 -57.05 A81 81 0 0 1 65.45 47.72"/>',
		'<path stroke="#%s" stroke-width="7.8" d="%s"/>'%[UI.NIGHT.to_html(false)," ".join(lines)],
		'<path stroke="#79badc" stroke-width="2.7" d="%s"/>'%" ".join(lines),
		'<path stroke="#bbe6f7" stroke-width="3.2" d="%s"/>'%" ".join(main),
	])
	if course.track_id>=Course.Tour.FIRST:
		parts.append(Overpasses.ink(radar_spans(course),true))
	parts.append(Finish.svg(start,transform*paths[course.first][1]-start,RADAR_TILE))
	parts.append("</svg>\n")
	return "\n".join(parts)


func _initialize() -> void:
	var cards := "--cards" in OS.get_cmdline_user_args()
	var radar_only := "--radar" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Radar.DIRECTORY))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY))
	var first := Course.Tour.FIRST if "--tour" in OS.get_cmdline_user_args() else 0
	for id in Course.Tour.ACTIVE:
		if id<first:continue
		var course := Course.new(id)
		if not cards:
			var plate := FileAccess.open(Radar.path(id),FileAccess.WRITE)
			if not plate:
				push_error("Cannot write race map "+str(id))
				quit(1)
				return
			plate.store_string(radar_svg(course))
			plate.close()
			if radar_only:
				print("Radar ",Course.ALL_KEYS[id])
				continue
		var layout := Layout.new(course)
		var card := layout.card
		if cards:
			card.diagram=load(layout.svg_path()) as Texture2D
			card.picture=load("res://assets/Tracks/preview%d.jpg"%id) as Texture2D
			if not card.diagram or not card.picture or ResourceSaver.save(card,Card.path(id))!=OK:
				push_error("Missing or unwritable track card "+str(id))
				quit(1)
				return
		else:
			var f := FileAccess.open(layout.svg_path(),FileAccess.WRITE)
			f.store_string(layout.svg())
			f.close()
		print(Course.ALL_KEYS[id]," ",card.journey.point_count," moving marker points")
	quit()
