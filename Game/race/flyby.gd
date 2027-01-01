extends RefCounted
## Guide the camera along the same surface frames as a racer, including
## overhanging loops. Menu pictures share the actual flyover locations.
const Course = preload("res://race/course.gd")
# Route, progress at the two ends of the shot, lateral and vertical move,
# target distance and lateral bias. All coordinates are in track metres.
const SHOTS := [
	[0,436.,500., -7.,-1., 9.,4., 69.,0.],
	[0,1192.,1263., -7.,1., 11.,6., 77.,0.],
	[2,938.,988., -5.,.5, 6.9,4.1, 61.,2.],
	[3,686.,748., -6.,2., 11.,6.1, 67.,5.],
	[0,924.,986., 6.,1., 12.,6.5, 89.,-22.],
	[6,373.,430., 6.,-1., 7.,5.4, 66.,0.],
	[1,701.,771., -4.,4., 8.,5.2, 55.,1.],
	[0,433.,509., -6.,2., 9.5,5., 74.,0.],
	[1,224.,291., -6.,1., 12.,4., 78.,-3.],
	[1,268.,326., 1.,5., 9.,4., 67.,0.],
	[5,382.,446., -4.,1.5, 5.,2.5, 78.,0.],
	[13,3092.,3140., -7.,1., 12.,5., 112.,0.],
	[10,2721.,2810., -5.9,-4.1, 10.1,5.1, 76.,-12.],
	[37,3910.,3980., -5.,1., 8.,5.5, 64.,0.],
	[8,786.,858., -2.4,-5., 10.5,6., 80.,-23.]
]
const STILLS := [.52,.43,.58,.67,.67,.61,.41,.42,.49,.52,.56,.63,.36,.735,.42]


static func shot(camera: Camera3D, course: Course, phase: float) -> void:
	if not course.tour.is_empty():
		tour_shot(camera,course,phase)
		return
	var s: Array = SHOTS[course.id]
	var route: int = s[0]
	var t := lerpf(phase,smoothstep(0.,1.,phase),.54)
	var d := lerpf(s[1],s[2],t)
	var start := course.base_frame(d,route)
	var target := course.base_frame(d+s[7],route)
	var point := target * Vector3(s[8],4.7,0.)
	var aim := start.basis.y
	if course.id==10:
		point = Vector3(0.,lerpf(9.,6.5,t),291.)
		aim = Vector3.UP
	elif course.id==11:
		point = Vector3(164.,51.,951.)
		aim = Vector3.UP
	elif course.id==12:
		point = target * Vector3(s[8],7.,0.)
		aim = Vector3.UP
	camera.position = start * Vector3(lerpf(s[3],s[4],t),lerpf(s[5],s[6],t),0.)
	camera.look_at(point,aim)
	camera.fov = lerpf(54.,59.,t)
	if course.id==10: camera.fov -= 9.
	if course.id==11: camera.fov -= 4.

# Each director's cue frames one real feature, not necessarily the first.
# Feature index, signed distance from its start, and the lateral entry position.
# The same camera run gives us a location photo and a continuous fly-through.
const MONTAGE := [
	# Sky
	[0,-122,5], [0,14,-6], [1,82,6], [0,108,-3], [1,-42,5],
	[1,-78,-6], [1,50,3], [1,79,-5], [2,-106,6], [5,17,-4],
	# Ocean
	[0,-121,5], [0,-122,-4], [1,61,-6], [0,-65,5], [0,110,-6],
	[3,-20,4], [1,63,-3], [1,-112,6], [2,-84,5], [4,43,-5],
	# Ice
	[0,-124,5], [0,56,-5], [1,108,-4], [0,-5,6], [1,-77,4],
	[2,-51,-6], [0,44,-4], [3,66,-5], [1,72,5], [3,-74,6],
	# Desert
	[0,-120,5], [1,-68,-5], [1,72,-6], [0,-88,5], [2,102,4],
	[3,-41,6], [5,-64,-5], [4,71,-5], [3,59,3], [6,-109,6],
	# Forest
	[0,-72,-5], [0,98,6], [1,18,-5], [0,-98,6], [1,73,-4],
	[0,-41,6], [2,115,5], [2,44,3], [0,-81,-6], [0,-124,5],
	# Space
	[0,117,-6], [1,-29,6], [0,68,-5], [1,-72,5], [1,39,4],
	[2,-57,-5], [3,-102,4], [0,56,-3], [3,16,6], [0,-120,5],
	# Mountain & volcano
	[0,-95,5], [0,15,4], [1,74,6], [0,-29,-6], [1,-68,5],
	[1,104,-4], [3,37,5], [1,85,5], [3,-57,-5], [6,-83,-6],
	# Canyon
	[0,-118,6], [1,79,6], [0,-26,-5], [1,-76,4], [2,51,-4],
	[2,111,5], [4,37,-6], [2,-93,-6], [4,-30,4], [7,41,-5]
]


# Close passes at a landmark. Midpoint, lateral start and finish, both eye
# heights, look-ahead, lateral aim and focal height in track metres.
const VISTAS := {
	17: [2533.0, 5.0, -4.0, 6.6, 4.2, 68.0, 4.0, 8.2],
	18: [1028.0, 4.0, -3.0, 6.1, 3.8, 78.0, -1.0, 14.4],
	19: [4080.0, -5.0, 4.0, 5.96, 3.3, 83.0, 0.0, 10.0],
	20: [1668.0, 6.0, -4.3, 6.76, 3.4, 72.0, 0.0, 11.0],
	21: [808.0, -3.0, 4.0, 4.5, 4.1, 79.0, -4.0, 15.0],
	22: [1776.,-1.,4.,6.,4.7,50.,1.,6.],
	23: [4595.0, 4.7, -6.0, 5.96, 3.3, 83.0, 0.0, 10.0],
	24: [5138.,1.,7.,9.,3.8,64.,-20.,3.7],
	25: [175.0, -4.0, 4.0, 7.6, 4.1, 71.0, 3.0, 4.7],
	27: [980.0, -4.0, 2.0, 5.6, 4.0, 66.0, 2.0, 12.5],
	28: [717.0, -3.0, 6.0, 6.2, 4.0, 66.0, 14.0, 8.0],
	29: [2741.,1.,-7.,8.5,6.6,72.,-35.,11.],
	30: [4438.0, -5.0, 4.0, 5.76, 3.3, 78.0, 0.0, 6.0],
	33: [2292.0, 3.0, -4.0, 9.0, 5.5, 83.0, -25.0, 12.2],
	34: [6336.0, -5.0, 4.0, 5.96, 3.3, 83.0, 0.0, 10.0],
	36: [256.0, -1.0, 6.0, 6.2, 3.6, 53.0, 4.0, 3.1],
	37: [1572.0, -5.0, 4.0, 5.96, 3.3, 83.0, 0.0, 10.0],
	39: [3985.0, -5.0, 4.0, 6.76, 3.4, 72.0, 0.0, 11.0],
	40: [1912.0, 3.1, -4.3, 7.76, 4.4, 77.0, 0.0, 6.0],
	41: [7337.0, -5.0, 4.0, 5.96, 3.3, 83.0, 0.0, 10.0],
	44: [3533.,-5.,6.,5.,9.5,73.,11.,2.1],
	45: [1939.0, -3.0, 4.0, 10.7, 7.8, 72.0, 5.0, 1.3],
	46: [193.,-5.,4.,8.3,4.,66.,15.,4.],
	48: [4143.0, -5.0, 4.0, 9.76, 6.4, 86.0, 2.0, -5.0],
	49: [2831.0, -5.0, 4.0, 6.76, 3.4, 72.0, 0.0, 14.0],
	51: [3928.0, -5.0, 4.0, 5.96, 3.3, 83.0, 0.0, 10.0],
	54: [2190.,-5.,4.,8.4,4.6,73.,3.,5.],
	58: [3252.0, -5.0, 4.0, 6.76, 3.4, 72.0, 0.0, 2.4],
	60: [480.0, -5.0, 4.0, 6.76, 3.4, 72.0, 0.0, 11.0],
	62: [179.0, -5.0, 4.0, 6.46, 3.3, 56.0, 1.0, 7.0],
	63: [152.,6.,-4.,9.,3.9,75.,-12.,1.3],
	65: [181.,-7.,4.,6.6,3.8,72.,17.,5.9],
	69: [155.0, 4.0, -3.0, 7.8, 4.5, 72.0, 4.0, 11.8],
	71: [1595.,-3.,6.,9.,5.4,78.,15.,5.5],
	73: [3089.0, -5.0, 4.0, 5.96, 3.3, 83.0, 0.0, 10.0],
	74: [850.0, -5.0, 4.0, 5.96, 3.3, 83.0, 0.0, 10.0],
	75: [2302.,5.,-4.,7.2,4.1,66.,-3.,3.8],
	77: [156.0, -4.0, 4.0, 7.2, 6.2, 69.0, -4.0, 13.4],
	78: [2143.0, -5.0, 4.0, 5.96, 3.3, 83.0, 0.0, 10.0],
	79: [2070.0, -5.0, 4.0, 7.76, 4.4, 77.0, 0.0, 6.0],
	80: [3273.,6.,-2.,12.,7.,78.,6.,14.],
	84: [3398.0, 3.3, -4.7, 9.76, 6.4, 86.0, 2.0, -5.0],
	86: [1054.,1.,-6.,7.8,5.6,68.,7.,7.],
	88: [1249.,-4.,5.,7.5,4.4,61.,14.,2.7],
	91: [958.0, 2.5, -3.2, 6.76, 3.4, 72.0, 0.0, 2.4],
	92: [606.,3.,-6.,4.2,7.4,74.,-10.,3.3],
	93: [7305.0, 4.6, -5.0, 6.76, 3.4, 72.0, 0.0, 2.4],
	94: [10180.0, -5.0, 4.0, 6.76, 3.4, 72.0, 0.0, 11.0]
}


const AMBUSH := 64
const Districts = preload("res://world/district_plan.gd")

static func clearing() -> Array:
	for zone: Array in Districts.EVENTS[Course.ALL_KEYS[AMBUSH]]:
		if zone[0]=="hunt":return zone
	return []


static func tour_shot(camera: Camera3D,course: Course,phase: float) -> void:
	if course.track_id==AMBUSH:
		# Follow the airborne line across the chasm, above the lower road.
		var zone:=clearing()
		var centre: Vector3=zone[1]
		var ahead: Vector3=zone[2].slide(Vector3.UP).normalized()
		var across:=Vector3.UP.cross(ahead)
		var ease:=lerpf(phase,smoothstep(0.,1.,phase),.38)
		camera.position=centre+ahead*lerpf(-99.,-37.,ease)+across*lerpf(-17.,-5.,ease)+Vector3.UP*lerpf(-4.2,-1.,ease)
		camera.look_at(centre+across*lerpf(25.,22.,ease)+Vector3.UP*.1,Vector3.UP)
		camera.fov=lerpf(56.,65.,ease)
		return
	if VISTAS.has(course.track_id):
		var view: Array = VISTAS[course.track_id]
		var ease := lerpf(phase,smoothstep(0.,1.,phase),.48)
		var distance_m := float(view[0])+lerpf(-33.,33.,ease)
		var vantage := course.base_frame(distance_m)
		var subject := course.base_frame(distance_m+view[5])
		camera.position=vantage*Vector3(lerpf(view[1],view[2],ease),lerpf(view[3],view[4],ease),0.)
		camera.look_at(subject*Vector3(view[6]*(1.18-.48*ease),view[7],0.),vantage.basis.y)
		camera.fov=lerpf(58.,54.,ease)
		return
	var cue: Array = MONTAGE[course.track_id-Course.Tour.FIRST]
	var feature: Array = course.tour.features[cue[0]]
	var section := course.roads[int(feature[1])]
	var kind := str(feature[0]).to_lower()
	var t := lerpf(phase,smoothstep(.0,1.,phase),.38)
	var roll := kind=="q"
	var crossing := kind=="b"
	var wall := kind=="l" or kind=="r"
	var jump := kind=="s" or kind=="h"
	var travel := 83. if jump or roll else (96. if crossing else 132.)
	var d := section.start+float(cue[1])+(t-.5)*travel
	# Hold the common road when a gated alternative is closed.
	var base := course.base_frame(d)
	var distance := lerpf(80.,57.,t) if not jump else lerpf(60.,44.,t)
	var follow := course.base_frame(d+distance)
	var side := lerpf(cue[2],-.58*cue[2],t)
	var height := lerpf(6.7,3.8,t)
	if roll: height=lerpf(4.5,2.4,t)
	if wall: height=lerpf(7.7,4.2,t)
	camera.position = base*Vector3(side,height,0.)
	var aim := -3. if kind=="l" else (3. if kind=="r" else 0.)
	camera.look_at(follow*Vector3(aim,2.9,0.),base.basis.y)
	camera.fov = lerpf(68.,60.,t)+(4. if roll or wall else (-5. if crossing else 0.))


# The first shot remains the authored menu photograph. The other four road
# shots use separate stations, then the last camera moves around the actual
# player's front axle. Planning runs once, before the grid clock can move.
const DURATION := 6.25
const CUTS := 6
const PERIOD := DURATION*CUTS
const TITLES := ["Flyover","Racing Line","Launch","Reverse View","Panoramic View","Starting Grid"]
const CORNER := 1
const RAMP := 2
const REVERSE := 3
const HIGH := 4
const GRID := 5
var stations := PackedFloat64Array()
var sides := PackedFloat64Array()
var ceiling := PackedFloat64Array()
var hero := Transform3D.IDENTITY
var launch := false
var landing := false
var relay_side := 0.
var course_ref: Course
var half_gate := false
var wheel_point := Vector3.ZERO
var ramp_point := Vector3.ZERO


func make(course: Course,grid: Transform3D,roofs: PackedVector3Array) -> void:
	course_ref=course
	hero=grid
	launch=false
	landing=false
	half_gate=false
	relay_side=0.
	stations.resize(CUTS)
	stations.fill(-1.)
	sides.resize(CUTS)
	ceiling.resize(CUTS)
	ceiling.fill(1.)
	if course.tour.is_empty():
		var cue: Array = SHOTS[course.id]
		stations[0]=.5*(cue[1]+cue[2])
	elif course.track_id==AMBUSH:
		stations[0]=float(clearing()[4])-79.
	elif VISTAS.has(course.track_id):
		stations[0]=VISTAS[course.track_id][0]
	else:
		var cue: Array = MONTAGE[course.track_id-Course.Tour.FIRST]
		var feature: Array = course.tour.features[cue[0]]
		stations[0]=course.roads[int(feature[1])].start+float(cue[1])
	stations[GRID]=0.
	# Pick a lip that can be seen from its approach. Relay City has no
	# launch, so that slot shows its split. Never invent a jump for a road.
	var best := -INF
	var lip := -1.
	for section in course.main:
		if section.action!="ramp": continue
		var d := section.end-81.
		var back := false
		if separation(d)<166.:
			# Some authored opening shots already cover the only ramp.
			# Look upstream from the landing in that case.
			var arrival := course.roads[section.exits[0]].end+81.
			if separation(arrival)>separation(d):
				d=arrival
				back=true
		var score := separation(d)-70.*absf(course.turn(d,65.))
		if d>87. and score>best:
			lip=d
			best=score
			landing=back
			launch=true
	# On a straight shared approach one tracking shot can frame both
	# the fire wheel and the offset ramp. Keep the camera over the open
	# road and look at the real panel, not at the bypass after the fork.
	for row in course.tour.get("half",[]):
		var ramp:=course.roads[int(row[0])]
		var wheel:=ramp.gate
		if not wheel or not ramp.entries.has(wheel.origin): continue
		var approach:=course.roads[wheel.origin]
		if approach not in course.main or wheel.station<70.: continue
		var spot:=approach.at(wheel.station)-13.
		if separation(spot)<220. or approach.length-wheel.station+ramp.field_m>110.: continue
		var source:=approach.sample(wheel.station,wheel.lane)
		var panel:=ramp.sample(ramp.field_m)
		if source.basis.z.dot(panel.basis.z)<.95: continue
		wheel_point=source*Vector3(0.,wheel.height(),0.)
		ramp_point=panel*Vector3(0.,2.55,0.)
		half_gate=true
		launch=true
		landing=false
		lip=spot
		break
	if launch: stations[RAMP]=lip
	if not launch and not course.forks.is_empty():
		for fork in course.forks:
			if fork.end<176. or fork not in course.main: continue
			var d: float = fork.end-82.
			if separation(d)>best:
				best=separation(d)
				stations[RAMP]=d
	if stations[RAMP]<0.: stations[RAMP]=course.length_m*.55
	for i in [CORNER,REVERSE,HIGH]:
		best=-INF
		# Use gentle banking and a clear sightline for the low tracking
		# camera. Keep the crane away from the insides of loops.
		for sample in range(165,roundi(course.length_m)-197,37):
			var d := float(sample)
			var frame := course.base_frame(d)
			var ahead := course.base_frame(d+94.)
			var behind := course.base_frame(d-88.)
			var arc := absf(course.turn(d-55.,110.))
			var clarity := minf(frame.basis.y.dot(behind.basis.y),frame.basis.y.dot(ahead.basis.y))
			var flying := course.flight(d)>=0. or course.flight(d-54.)>=0. or course.flight(d+54.)>=0.
			var gap := separation(d)
			var score := minf(gap,course.length_m*.155)+gap*.14
			if gap<200.: score-=2.*(200.-gap)
			score-=maxf(0.,.89-clarity)*370.+maxf(0.,.72-frame.basis.y.y)*275.
			if flying: score-=360.
			if i==CORNER: score-=absf(arc-.76)*175.
			elif i==REVERSE: score-=absf(arc-.31)*139.
			else:
				score+=clampf(behind.origin.y-ahead.origin.y,-30.,33.)*1.52-arc*55.
				if under_cover(frame.origin,roofs,72.): score-=125.
			if score>best:
				best=score
				stations[i]=d
	# Carry the signed bank of the road, with an outward entry on a bend.
	for i in range(1,GRID):
		var d: float = stations[i]
		var bend := course.turn(d-42.,84.)
		sides[i]=signf(bend) if absf(bend)>.06 else (1. if (course.track_id+i)%2 else -1.)
		for offset in [-54.,0.,54.]:
			if under_cover(course.base_frame(d+offset).origin,roofs,43.):
				ceiling[i]=.53
				break
	# A relay can be on the ramp approach itself. Cross the plane of
	# the flame at the shoulder, even with a low camera under a roof.
	for wheel in course.switches:
		var source := course.roads[wheel.origin]
		if source not in course.main: continue
		var distance := source.at(wheel.station)-stations[RAMP]
		if absf(distance)>66.: continue
		relay_side=-signf(wheel.lane) if absf(wheel.lane)>.01 else -sides[RAMP]
		break


func separation(at: float) -> float:
	var nearest := course_ref.length_m
	for other in stations:
		if other<0.: continue
		var distance := absf(wrapf(at-other,-course_ref.length_m*.5,course_ref.length_m*.5))
		nearest=minf(nearest,distance)
	return nearest


static func under_cover(point: Vector3,roofs: PackedVector3Array,radius: float) -> bool:
	for p in roofs:
		if p.distance_squared_to(point)<radius*radius: return true
	return false


func record(camera: Camera3D,index: int,phase: float) -> void:
	if not index:
		shot(camera,course_ref,phase)
		return
	var u := lerpf(phase,smoothstep(0.,1.,phase),.38)
	if index==GRID:
		# The start places P1 on the right. Stay in the clear strip toward
		# the middle of the grid, outside the body and in front of the car.
		var a := lerpf(-1.22,.19,u)
		var radius := lerpf(7.7,9.3,u)
		camera.position=hero*Vector3(sin(a)*radius,lerpf(2.,3.55,u),-cos(a)*radius)
		camera.look_at(hero*Vector3(0.,.69,.2),hero.basis.y)
		camera.fov=lerpf(50.,43.,u)
		return
	var d := stations[index]
	var side := sides[index]
	var roof := ceiling[index]
	var offset := 0.
	var aim := 0.
	var eye := 0.
	var look := 0.
	var focus := 2.4
	match index:
		CORNER:
			# Start beyond the wheel at the crest of Magma Switch. Pass
			# the blocks in Guardian Valley, Cloud Crossing and Double Helix on the left.
			d+=lerpf(-26. if course_ref.track_id==10 else -58.,55.,u)
			offset=side*lerpf(.54,-.27,u)
			if course_ref.track_id==51:offset-=.45*smoothstep(.22,.74,u)
			if course_ref.track_id in [19,73]:offset-=.34*smoothstep(.35,.8,u)
			# Pass to the right of the inside block on the station turn.
			if course_ref.track_id==44:offset+=.39*smoothstep(.4,.83,u)
			# Stay on the open side of the final warning block in Jungle Rush.
			if course_ref.track_id==64:offset+=.43*smoothstep(.43,.88,u)
			# Clear the inside of Lava Coil before looking into its exit.
			if course_ref.track_id==81:offset+=.23*smoothstep(.07,.4,u)*(1.-smoothstep(.48,.93,u))
			eye=lerpf(3.35,1.88,u)
			look=lerpf(51.,36.,u)
			camera.fov=lerpf(71.,62.,u)
			focus=1.48
		RAMP:
			d+=lerpf(-50.,43.,u)*(-1. if landing else 1.)
			offset=side*lerpf(-.52,.25,u) if relay_side==0. else relay_side*lerpf(.43,.64,u)
			eye=lerpf(3.7,8.7,u)*roof
			if course_ref.track_id in [48,70,84]:
				# Stay between each centre relay and the outer approach light.
				offset*=.79
				eye-=.95*smoothstep(.3,.72,u)
			look=lerpf(80.,59.,u)*(-1. if landing else 1.)
			focus=2.8
			camera.fov=lerpf(58.,69.,u)
			if course_ref.track_id==7:
				# Abyss Run's drop enters a glass conduit with a central rib.
				# Shoot the ramp along the final straight, below its crown.
				d = stations[index]+lerpf(28.,69.,u)
				offset=lerpf(-.59,.32,u)
				eye=lerpf(4.,8.5,u)
				focus=1.5
				look=lerpf(40.,31.,u)
		REVERSE:
			# The crest on Polar Towers hides the road if the reverse
			# move extends as far as the following steep descent.
			var stop := -14. if course_ref.track_id==13 else -58.
			# Finish the reverse move before the cones at Crush Depth.
			if course_ref.track_id==34: stop=-46.
			d+=lerpf(46.,stop,u)
			offset=side*lerpf(-.53,.61,u)
			eye=lerpf(5.2,2.9,u)*maxf(roof,.8)
			look=lerpf(-61.,-51.,u)
			aim=side*2.7
			focus=1.3
			camera.fov=lerpf(62.,52.,u)
		HIGH:
			# Rise on the open side of the arch in Solar Eclipse
			# and the overhead branch in Jade Delta.
			d+=lerpf(-16. if course_ref.track_id in [53,57] else -43.,42.,u)
			offset=side*lerpf(.56,-.52,u)
			eye=lerpf(11.9,5.6,u)*roof
			look=lerpf(37.,68.,u)
			aim=side*lerpf(-3.,.5,u)
			focus=1.5
			camera.fov=lerpf(66.,59.,u)
	var frame := course_ref.base_frame(d)
	var target := course_ref.base_frame(d+look)
	var lane := offset*minf(13.,course_ref.width_at(d))
	camera.position=frame*Vector3(lane,eye,0.)
	if index==RAMP and half_gate:
		var target_point:=wheel_point.lerp(ramp_point,lerpf(.26,1.,smoothstep(.0,.68,u)))
		camera.look_at(target_point,frame.basis.y)
	else:
		camera.look_at(target*Vector3(aim,focus,0.),frame.basis.y)
