extends RefCounted
## A deterministic list of decisions for a tour lap. The line tests use a
## constant boost distance and the camera drives use a speed-based window.
const Pilot = preload("res://tests/pilot.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")

var decisions := {}
var step := 0
var needed := 0
var lips := {}


static func variants(course: Course) -> int:
	# Two decisions on one branch make three routes in total. The inner
	# choice cannot be taken from the other lane of the first divide.
	var three: int = course.tour.get("thirds",[]).size()+course.tour.get("nested",[]).size()
	return (1<<(course.tour.alt.size()-three))*int(pow(3,three))


func _init(course: Course, mask: int) -> void:
	var third := {}
	var inner := {}
	var code := mask
	var sequence := 0
	for row in course.tour.get("thirds",[]): third[int(row[0])]=int(row[1])
	for row in course.tour.get("half",[]): lips[int(row[0])]=true
	for row in course.tour.get("nested",[]): inner[int(row[0])]=row
	for feature in course.tour.features:
		var kind: String = feature[0]
		if kind not in ["b","B","h"]: continue
		var first := int(feature[1])
		var path: Array = course.tour.alt[sequence]
		var second := int(path[0])
		sequence+=1
		var nested: Array = []
		for edge in path:
			if inner.has(int(edge)): nested=inner[int(edge)]
		var count := 3 if third.has(first) or not nested.is_empty() else 2
		var option := code%count
		code=code/count
		var use_alternate := option==1 or (not nested.is_empty() and option==2)
		if third.has(first): decisions[third[first]]=option==2
		if not nested.is_empty() and use_alternate:
			decisions[int(nested[1])]=option==1
			decisions[int(nested[2][0])]=option==2
			step+=1
		if kind=="h":
			first=course.roads[first].exits[0]
			second=course.roads[second].exits[0]
		decisions[first]=option==0
		decisions[second]=use_alternate
		step+=1
	for wheel in course.switches:
		if wants(wheel): needed+=1


func wants(wheel: Course.Relay) -> bool:
	for target in wheel.targets:
		if decisions.get(target,false): return true
	return false


func steer(d: Driver, metered:=false) -> void:
	var road := d.road()
	var controls := d.input
	var course := d.course
	controls.steer=0.
	if road.height:
		Pilot.perform(d)
		if d.jump.active and decisions.has(d.jump.high.exits[0]):
			controls.boost = decisions[d.jump.high.exits[0]] and d.jump.thrust<1.17
		return
	var s := road.local_m(fposmod(d.distance,course.length_m))
	var aim := 0.
	var limit := 150.
	controls.gas=1.
	controls.brake=0.
	controls.boost=false
	controls.flip=0.
	controls.roll=0.
	controls.drift=false
	for wheel in road.wheels:
		if not wants(wheel): continue
		if wheel.station-s>=0. and wheel.station-s<116.:
			aim=wheel.lane
			limit=61.
	var gap := road.length-s
	if road.action=="fork" and gap<89.:
		for i in road.exits.size():
			if decisions.get(road.exits[i],false):
				aim=lerpf(-4.8,4.8,float(i)/(road.exits.size()-1))
				break
	if road.action=="ramp" and gap<91.:
		var high := course.roads[road.exits[0]].exits[0]
		aim=0.
		if decisions.get(high,false) and (Pilot.launch_window(d,gap) if metered else gap<50.):
			controls.boost=true
		if gap<50. and decisions.has(high) and not decisions[high]:
			limit=58.
	Pilot.brake_for_bend(d,s,aim,limit)
	controls.steer=d.aim_at(road,s,aim,.038)
