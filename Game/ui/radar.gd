extends Sprite2D
## The overhead view stays in world X/Z even on a wall or in a loop.
## Static ink is shared by all players. Only the marker positions move.
const Course = preload("res://race/course.gd")
const DIRECTORY := "res://assets/Tracks/radar"
const WIDTH := 168
const DENSITY := 5
const SAFE_RADIUS := 70.
static var projections: Dictionary[int,Transform2D] = {}
var chart: Transform2D


static func path(id: int) -> String:
	return DIRECTORY+"/%s.svg"%Course.ALL_KEYS[id]


static func projection(course: Course) -> Transform2D:
	if projections.has(course.track_id): return projections[course.track_id]
	var box := course.bounds
	var centre := Vector2(box.get_center().x,box.get_center().z)
	# A wide diagonal loop can leave a square bounding box's inscribed
	# circle. Measure the actual outer turn and leave room for the driver.
	var radius_sq := 1.
	for road in course.roads:
		for frame: Transform3D in road.frames:
			var p := Vector2(frame.origin.x,frame.origin.z)
			radius_sq = maxf(radius_sq,p.distance_squared_to(centre))
	var factor := minf(124./maxf(box.size.x,box.size.z),SAFE_RADIUS/sqrt(radius_sq))
	var basis := Transform2D(0.,Vector2.ONE*factor,0.,-centre*factor)
	projections[course.track_id] = basis
	return basis


func setup(course: Course) -> void:
	chart = projection(course)
	texture = load(path(course.track_id)) as Texture2D
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	show_behind_parent = true


func point(world: Vector3) -> Vector2:
	return chart*Vector2(world.x,world.z)
