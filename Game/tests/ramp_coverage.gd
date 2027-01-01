extends RefCounted
## Independent reference for pickup, driving-assist and physical stunt tests.
## Count the flight roads too. A missing branch cannot be compensated by
## another working ramp elsewhere in the tour.
const CLASSIC := 58
const EXTRA := 120 + 46 + 10 + 18 # full-width, half ramps, repeat halves, new sequences


static func complete(course, driven: int) -> bool:
	var seen := {}
	for approach in course.roads:
		if approach.action!="ramp": continue
		if approach.exits.size()!=2: return false
		var far: int=approach.exits[0]
		var near: int=approach.exits[1]
		if course.roads[far].height<=0. or course.roads[near].height>=0.: return false
		if seen.has(far) or seen.has(near): return false
		seen[far]=true
		seen[near]=true
	for road in course.roads:
		if (road.height!=0.)!=seen.has(road.id): return false
	return seen.size()==driven*2