extends RefCounted
## An unbanked, flat test section shared by the vehicle measurements.
const Course = preload("res://race/course.gd")


static func straight() -> Course:
	var c := Course.new()
	var r := c.roads[c.first]
	c.length_m = 4096.
	r.start = 0.
	r.end = c.length_m
	r.length = c.length_m
	r.rate = 1.
	r.wall = 0
	r.action = ""
	r.wheels.clear()
	r.pads.clear()
	for i in r.count:
		r.widths[i]=100.
		r.ramp[i]=0.
		r.frames[i]=Transform3D(Basis.IDENTITY, Vector3.FORWARD*(i*r.length/(r.count-1)))
	return c
