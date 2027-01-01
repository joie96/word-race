extends Node2D
## The route, the chequered line and the arrow's path are built from the
## same road samples by tests/map_cards.gd. Only the arrow moves at runtime.
const Tour = preload("res://core/world_tour.gd")
const Card = preload("res://menu/track_card.gd")
const UI = preload("res://ui/style.gd")
const INTERVAL := 1./60.
const GROUP_SIZE := 5
var active: Card
var panel_width := 360.
var distance := 0.
var clock := 0.

# Keep at most seven choices on hand. Pair every asynchronous request with
# a get, including a quick departure from the selection screen.
var cards: Dictionary[int,Card] = {}
var pending: Dictionary[int,String] = {}
var wanted: Array[int] = []


var selection := -1


func want(row: int) -> void:
	var id: int = Tour.CATALOG[row] if selection>=0 else row
	if not id in wanted: wanted.append(id)


func rebuild(index: int, available := 0, catalog_row := -1) -> Card:
	selection=catalog_row
	wanted.assign([index])
	if available>1:
		# Free selection only predicts neighbours in the chosen cup. Never
		# cross from the last local position into another championship.
		var first:=Tour.offset(Tour.series(catalog_row)) if catalog_row>=0 else 0
		var row:=catalog_row-first if catalog_row>=0 else index
		for step in [-1,1,-2,2]:
			want(first+wrapi(row+step,0,available))
		var groups := ceili(float(available)/GROUP_SIZE)
		if groups>1:
			for step in [-1,1]:
				var next:=wrapi(row+step*GROUP_SIZE,0,available) if catalog_row>=0 else wrapi(floori(float(row)/GROUP_SIZE)+step,0,groups)*GROUP_SIZE
				want(first+next)
	for id in cards.keys():
		if not id in wanted: cards.erase(id)
	if pending.has(index): collect(index)
	if not cards.has(index): cards[index]=load(Card.path(index))
	active=cards[index]
	panel_width=active.panel_width
	distance=0.
	clock=0.
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()
	return active


# Start at most one upload per frame. Parallel 11 MB uploads grow the
# staging buffers past the memory required for the rest of the menu.
func fetch_next() -> void:
	for id in wanted:
		if cards.has(id): continue
		var path := Card.path(id)
		if ResourceLoader.load_threaded_request(path)==OK: pending[id]=path
		return


func collect(index: int) -> void:
	var card := ResourceLoader.load_threaded_get(pending[index]) as Card
	pending.erase(index)
	if card and index in wanted: cards[index]=card


func release_cards() -> void:
	selection=-1
	active=null
	wanted.clear()
	cards.clear()


func _exit_tree() -> void:
	release_cards()
	for id in pending.keys(): collect(id)


func _process(dt: float) -> void:
	if not pending.is_empty():
		for id in pending.keys():
			if ResourceLoader.load_threaded_get_status(pending[id])!=ResourceLoader.THREAD_LOAD_IN_PROGRESS: collect(id)
	if not wanted.is_empty() and pending.is_empty(): fetch_next()
	if not active or not is_visible_in_tree(): return
	clock+=dt
	if clock<INTERVAL: return
	distance=fposmod(distance+clock*63.,maxf(1.,active.journey.get_baked_length()))
	clock=0.
	queue_redraw()


func _draw() -> void:
	if not active: return
	draw_texture_rect(active.diagram,Rect2(-160,-96,320,192),false)
	var journey := active.journey
	if journey.point_count<2: return
	var length:=journey.get_baked_length()
	# Leave the checks clear when the player opens a course card.
	var lead:=fposmod(distance+16.,length)
	var at:=journey.sample_baked(lead)
	var before:=journey.sample_baked(fposmod(lead-3.72,length))
	var next:=journey.sample_baked(fposmod(lead+3.72,length))
	var heading:=(next-before).normalized()
	if heading.is_zero_approx(): return
	var side:=heading.orthogonal()
	var points := PackedVector2Array([at+heading*8.6,at-heading*6.4+side*6.41,at-heading*3.13,at-heading*6.4-side*6.41])
	var outline:=points.duplicate()
	outline.append(points[0])
	draw_polyline(outline,UI.NIGHT,4.,true)
	draw_colored_polygon(points,UI.WHITE)
