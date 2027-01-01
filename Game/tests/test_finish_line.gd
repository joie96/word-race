extends SceneTree
## Validate the actual imported diagrams, including in an exported package.
## The radar uses X/Z. In the course picker, elevation alters the projection.
const Course=preload("res://race/course.gd")
const Card=preload("res://menu/track_card.gd")
const Radar=preload("res://ui/radar.gd")
const Maps=preload("res://tests/map_cards.gd")
var failures:=0
var checks:=0
var min_border:=INF
var min_radar:=INF
var min_sharp:=1.
var bridges:=[0,0]


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok:return
	if failures<10:push_error(reason)
	failures+=1


func check_chart(title: String,chart: Texture2D,density: float,at: Vector2,axis: Vector2,tile: float,round_map: bool) -> void:
	var image:=chart.get_image()
	if not image or image.is_empty():
		expect(false,title+" no imported pixels")
		return
	expect(image.has_mipmaps(),title+" mip chain")
	var center:=Vector2(image.get_size())*.5
	var levels:=[image]
	var data:=image.get_data()
	for l: int in [1,2]:
		var chunk:=data.slice(image.get_mipmap_offset(l),image.get_mipmap_offset(l+1))
		levels.append(Image.create_from_data(image.get_width()>>l,image.get_height()>>l,false,image.get_format(),chunk))
	var cross:=Vector2(-axis.y,axis.x)
	for side: int in [-1,1]:
		for end: int in [-1,1]:
			var p:=at+axis*(tile+Maps.RIM)*side+cross*(4.*tile+Maps.RIM)*end
			if round_map:
				min_radar=minf(min_radar,81.-p.length())
				expect(p.length()<=80.99,title+" radar circle clearance")
			else:
				var margin:=center/density-p.abs()
				min_border=minf(min_border,minf(margin.x,margin.y))
				expect(margin.x>=.97 and margin.y>=.97,title+" diagram clearance")
	for i in 8:
		for col in 2:
			var spot:=at+(axis*(col-.5)+cross*(i-3.5))*tile
			var white:=(i+col)%2==0
			for level in 3:
				var scale:=1<<level
				var p:Vector2i=Vector2i((center+density*spot)/float(scale))
				var c:Color=levels[level].get_pixelv(p)
				var contrast:float=minf(c.r,minf(c.g,c.b)) if white else 1.-maxf(c.r,maxf(c.g,c.b))
				min_sharp=minf(min_sharp,contrast)
				expect(c.a>.99 and contrast>.86,title+" check %d %d scale %d"%[i,col,scale]+str([p,c]))


# Validate the complete imported base image against a fresh projection.
# Sampling at just the crossing center would miss the outline. Some decks
# also pass underneath the checkered flag or another, higher bridge.
func check_decks(title: String,chart: Texture2D,drawing: String,round_map: bool) -> void:
	var spans:=drawing.count('<g stroke-linecap="butt">')
	bridges[int(round_map)]+=spans
	expect(spans>0,title+" missing upper roads")
	var expected:=Image.new()
	if expected.load_svg_from_string(drawing)!=OK:
		expect(false,title+" invalid projection")
		return
	expected.fix_alpha_edges()
	var actual:=chart.get_image()
	expect(actual.get_size()==expected.get_size() and actual.has_mipmaps(),title+" map size")
	if actual.has_mipmaps():
		var base:=actual.get_data().slice(0,actual.get_mipmap_offset(1))
		expect(expected.get_data()==base,title+" outdated road, bridge outline or finish")


func _initialize() -> void:
	for id: int in Course.Tour.ACTIVE:
		var course:=Course.new(id)
		var grid:=course.roads[course.first]
		var card:=load(Card.path(id)) as Card
		var journey:=card.journey
		var start:=journey.get_point_position(0)
		var heading:=(journey.get_point_position(1)-start).normalized()
		var p:=grid.frames[mini(4,grid.frames.size()-1)].origin-grid.frames[0].origin
		var axis_at_line:=Vector2(p.x,p.z*.79-p.y*.66).normalized()
		expect(heading.dot(axis_at_line)>.99,"true menu direction "+str(id))
		check_chart("menu "+str(id),card.diagram,4.,start,axis_at_line,Maps.GUIDE_TILE,false)
		var plan:=Radar.projection(course)
		var road:=course.polylines()[course.first]
		var point:=plan*road[0]
		var axis:=(plan*road[1]-point).normalized()
		expect(axis.dot(Vector2(p.x,p.z).normalized())>.99,"true radar direction "+str(id))
		check_chart("race "+str(id),load(Radar.path(id)) as Texture2D,Radar.DENSITY,point,axis,Maps.RADAR_TILE,true)
		if id>=Course.Tour.FIRST:
			var layout:=Maps.Layout.new(course)
			check_decks("menu "+str(id),card.diagram,layout.svg(),false)
			check_decks("race "+str(id),load(Radar.path(id)),Maps.radar_svg(course),true)
	print("Marked crossings, guide %d, radar %d"%bridges)
	print("Finish lines ",Course.Tour.ACTIVE.size()*2," maps, margin %.2f and %.2f, contrast %.3f, "%[min_border,min_radar,min_sharp],checks," checks, ",failures," failures")
	quit(1 if failures else 0)