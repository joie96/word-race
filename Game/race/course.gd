extends RefCounted
## The runtime road graph. Progress is continuous across forks and merges.
## Each link has its own metre scale, tangent, bank and cross section.
const NAMES := ["Volt Vault", "Nimbus Rise", "Relay City", "Cirrus Heights", "Orbit Break",
	"Mistfall Pass", "Jade Caldera", "Abyss Run", "Sphinx Sands", "Frostfall Rim",
	"Magma Switch", "Pyramid Dash", "Sunken Grid", "Polar Towers", "Wildwood"]
const KEYS := ["clng","vc2","sp2","vc1","sp1","om1","vj2","sc2","ed1","ic2","om2","ed2","sc1","ic1","vj1"]
const LIMITS := [258,150,219,189,186,258,276,318,258,261,276,285,255,270,279]
const THEMES := ["CANYON","CLOUD CITY","ORBIT","SKYWAY","SPACE STATION","MOUNTAIN PASS","CRATER LAKE","DEEP SEA","DESERT","ICE CLIFFS","VOLCANO","PYRAMIDS","RUINS","POLAR CITY","JUNGLE"]
const HINTS := [
	"Use NitroX for a long jump. The fire wheel on the right opens a shortcut.",
	"Hold a direction to spin. Release just before you complete a full turn.",
	"Ride the left wall and grab the fire wheel to open the inside lane.",
	"Drive over the arrows on the speed pads in the central area.",
	"Hit the ramp at speed. You’ll have time for two tricks in the air.",
	"Follow the guardrail in the fog. Watch for jumps just around the bend.",
	"Take a different route each lap to reach more rings.",
	"Hold NitroX on the straights. Speed pads preserve your supply.",
	"Get the fire wheel before the finish to open the right wall after the start.",
	"Start a roll early, then switch to a flip for your next trick.",
	"The glowing arrows give you a boost without using NitroX.",
	"Steer and tap the handbrake. Keep steering and accelerating to hold the drift.",
	"Look for forks between the ruins as you dive underwater.",
	"Finish on the podium to bank gold rings. Silver rings are already in your collection.",
	"There are three routes ahead. Pick your lane before the fork."
]
const Tour = preload("res://core/world_tour.gd")
const ALL_NAMES := NAMES + Tour.NAMES
const ALL_KEYS := KEYS + Tour.KEYS
const ALL_HINTS := HINTS + Tour.HINTS
const Dynamics = preload("res://race/dynamics.gd")
const WALL_RADIUS := 8.2
const WALL_TRAVEL := 34.4
const WALL_BASE := 3.3
const STRIDE := 15
# Launch types in the measured graph. The indexes are the approaches,
# independent of the order in which the lap encounters a fork or a ramp.
const AUTOMATIC := [[],[],[],[5],[],[1,24],[2,16],[],[27],[2],[11,28],[],[26,36],[],[]]
const LOW_FLIGHT := [[],[],[],[0,5],[],[24],[],[14,24],[16],[9,28],[23],[7,22],[22],[22,37],[1,7,18,32,34]]

# Only classic gates that measured slower than the through road. Components
# are horizontal take-off rates for the lower and upper arc (0 = original)
# and the speed limit of the strip behind the red panel. The car's own jet
# limit still applies. Never modify the approach before the choice.
const LAUNCH_STRIPS := {
	"vc1":{5:Vector3(0,0,84)},
	"om1":{15:Vector3(80,87,87.6)},
	"vj2":{16:Vector3(0,87,85)},
	"sc2":{24:Vector3(0,0,80.5)},
	"ed1":{16:Vector3(47,0,87.6)},
	"ed2":{7:Vector3(84,85,87),22:Vector3(72,70,83)},
	"sc1":{22:Vector3(47,84,87.6)},
	"ic1":{2:Vector3(83,89,84),22:Vector3(77,77,86)},
	"vj1":{1:Vector3(46,0,82.5),18:Vector3(60,0,84)}
}
# Only the disconnected landing decks. No panels on the adjacent routes.
# Road, local metres, lateral offset. The visible fields use the usual
# contact patch and never add fuel to the tank.
const EXIT_PADS := {
	"om1":[[20,10,0],[20,52,0]],
	"ed2":[[16,28,0],[17,28,0]],
	"sc1":[[28,18,0],[29,8,0],[33,36,0],[33,135,0],[34,36,0],[34,135,0]]
}
const RIBBED_DECK := {
	"ed2":{16:1.52,17:1.52},
	"sc1":{28:1.40,29:1.40,33:1.67,34:1.67},
	"ic1":{22:1.40},
	"vj1":{25:1.13}
}

# Profile heights and recess measured from the inside face of RoadMesh.
const GUARD_HEIGHT := .757
const SILL_HEIGHT := .13
const GUARD_DROP := 1.49
const GUARD_CONTACT := .074
const SHIELD_HEIGHT := 4.96

class Relay:
	var origin: int
	var station: float
	var lane: float
	var duration: float
	var targets: PackedInt32Array
	var released := -100.
	var expiry := -100.
	var occupied := false
	var protected_last_step := false
	var free := true
	var collected_at := PackedFloat64Array()

	func _init(row: Array) -> void:
		origin = row[0]
		station = row[1]
		lane = row[2]
		duration = row[3]
		targets = PackedInt32Array(row[4])

	func closed(time: float) -> bool:
		return not free and not occupied and time>=expiry

	func available(time: float,seat: int) -> bool:
		if collected_at.is_empty(): return time>=expiry
		return time>=collected_at[seat]+duration

	func take(time: float,seat: int) -> void:
		if collected_at.is_empty():
			released = time
			expiry = time+duration
		else:
			collected_at[seat] = time

	func height() -> float:
		return 2.67 if absf(lane)<12. else 2.35


# A neighbouring ribbon can meet this one several times. Use short
# projection hints rather than a lap percentage or an XZ distance.
class Opening:
	var side: int
	var road: int
	var begin: float
	var end: float
	var spacing: float
	var hints: PackedFloat32Array

	func _init(row: Array,step: float) -> void:
		side = row[0]
		road = row[1]
		begin = row[2]*step
		end = row[3]*step
		spacing = step*8.
		hints = PackedFloat32Array(row[4])

	func station(s: float) -> float:
		var j := clampi(floori((s-begin)/spacing),0,hints.size()-2)
		var a := begin+j*spacing
		return lerpf(hints[j],hints[j+1],clampf((s-a)/minf(spacing,end-a),0.,1.))


# A single metre-based distance field for both the tyres and the surface.
# Two bridges can share their world position or their lap coordinate but
# only the marked link receives the ice. Texel centres are half a cell in.
class FrozenSurface:
	var width: int
	var height: int
	var span: float
	var rate: float
	var bytes: PackedByteArray

	func _init(data: Dictionary) -> void:
		width = data.width
		height = data.height
		span = data.span
		rate = data.rate
		bytes = Marshalls.base64_to_raw(data.deflate).decompress(width*height,FileAccess.COMPRESSION_DEFLATE)
		assert(bytes.size()==width*height and rate>0. and span>0.)

	func contact(row: float, across: float) -> float:
		var x := (.5+across/span)*width-.5
		var y := row-.5
		if x<0. or x>=width-1: return 0.
		var a := int(x)
		var b := int(y)
		var i := b*width+a
		var low := lerpf(bytes[i],bytes[i+1],x-a)
		i+=width
		var high := lerpf(bytes[i],bytes[i+1],x-a)
		# The colour edge is at 127.5. Let the tyre straddle it over
		# about one tread width instead of switching grip in one tick.
		return smoothstep(102.,153.,lerpf(low,high,y-b))


class Road:
	var id: int
	var length: float
	var start: float
	var end: float
	var rate: float
	var height: float
	var automatic := false
	var takeoff := Vector2.ZERO
	var induction := 0.
	var adhesion := 1.
	var pad_extension := 0.
	var low_flight := false
	var wall: int
	var action: String
	var preferred: int
	# Metres from the exit of this link to an optional ramp fork.
	# At the fork itself compare both paths to their common merge.
	var to_ramp_fork := INF
	var ramp_lane := -1
	var ramp_saving := 0.
	var exits: PackedInt32Array
	var entries: PackedInt32Array
	var frames: Array[Transform3D] = []
	var widths := PackedFloat32Array()
	var trim := PackedVector2Array()
	var lifts := PackedFloat32Array()
	var openings: Array[Opening] = []
	# Only the cross-section with the tall glass can block the lane.
	var field_m := -1.
	var field_sources := PackedInt32Array()
	var entrance: Relay
	var sill := Vector2(-1.,-1.)
	var rails := PackedVector2Array()
	var bias := PackedFloat32Array()
	var apron := PackedFloat32Array()
	var shared := PackedByteArray()
	var nearby := Vector2i(-1,-1)
	var common := Vector2.ZERO
	# Station, lane and index of a neighbour's object on the shared deck.
	# Never copy its game state. Both lanes hit the same physical object.
	var shared_rings := PackedVector3Array()
	var shared_markers := PackedVector3Array()
	var ramp := PackedFloat32Array()
	var curvature := PackedVector2Array()
	var pads: Array[Vector3] = []
	var ring_line: Array[Vector3] = []
	var wheels: Array[Relay] = []
	var gate: Relay
	var markers: Array[Vector3] = []
	var first_marker := 0
	var paving: Array = []
	var ice := Vector2.ZERO
	var frost: FrozenSurface
	var frost_row := 0
	var count: int

	func _init(index: int, config: Dictionary, raw: PackedFloat32Array) -> void:
		id = index
		length = config.length
		start = config.begin
		end = config.end
		rate = (end-start)/length
		height = config.air
		if height==0.: paving = config.paving
		wall = config.wall
		action = config.action
		preferred = config.preferred
		exits = PackedInt32Array(config.after)
		entries = PackedInt32Array(config.before)
		count = config.count
		frames.resize(count)
		widths.resize(count)
		lifts.resize(count)
		rails.resize(count)
		bias.resize(count)
		ramp.resize(count)
		if config.has("apron"):
			shared.resize(count)
			apron.resize(count*11)
			for row in config.apron:
				var i := int(row[0])
				shared[i] = 1
				for j in 11: apron[i*11+j] = row[j+1]
		if config.has("trim") or config.has("infill"):
			trim.resize(count)
			for row in config.get("trim",[]):
				trim[int(row[0])] = Vector2(row[1],row[2])
		for j in count:
			var i := j*STRIDE
			var pos := Vector3(raw[i],raw[i+1],raw[i+2])
			var forward := Vector3(raw[i+3],raw[i+4],raw[i+5])
			var up := Vector3(raw[i+6],raw[i+7],raw[i+8])
			frames[j] = Transform3D(Basis.looking_at(forward,up),pos)
			widths[j] = raw[i+9]
			lifts[j] = raw[i+10]
			rails[j] = Vector2(raw[i+11],raw[i+12])
			bias[j] = raw[i+13]
			ramp[j] = raw[i+14]
		for patch in config.get("infill",[]):
			trim[int(patch[0])][int(patch[1])] -= float(patch[2])
		# A wider shoulder increases the envelope. Keep both insets
		# nonnegative, leaving the opposite edge exactly where it was.
		if not trim.is_empty():
			for i in count:
				var extra := -minf(0.,minf(trim[i].x,trim[i].y))
				widths[i] += extra
				trim[i] += Vector2.ONE*extra
		for patch in config.get("lips",[]):
			var first := int(patch[1])
			for j in patch[2].size():
				rails[first+j][int(patch[0])] = patch[2][j]
		for row in config.get("overlaps",[]):
			openings.append(Opening.new(row,length/(count-1)))
		# Project the tangent change onto the local normal and across the
		# road. A bank is not a crest. Sample over both axles so tiny seams
		# in the survey cannot launch the car.
		if not height:
			curvature.resize(count)
			var spacing := length/(count-1)
			var reach := maxi(1,roundi(3.2/spacing))
			for j in range(reach,count-reach):
				var change := (frames[j+reach].basis.z-frames[j-reach].basis.z)/(2.*spacing*reach)
				var axes := frames[j].basis
				curvature[j] = Vector2(change.dot(axes.y),change.dot(axes.x))

	func shape(s: float) -> Vector2:
		if curvature.is_empty(): return Vector2.ZERO
		var f := clampf(s/length,0.,1.)*(count-1)
		var i := mini(count-2,int(f))
		return curvature[i].lerp(curvature[i+1],f-i)

	func guard(s: float,side: float) -> float:
		var f := clampf(s/length,0.,1.)*(count-1)
		var i := mini(count-2,int(f))
		var j := int(side>0.)
		var fade := lerpf(rails[i][j],rails[i+1][j],f-i)
		var top := SILL_HEIGHT if s>=sill.x and s<=sill.y else GUARD_HEIGHT
		return maxf(0.,top-GUARD_DROP*(1.-fade)-lerpf(bias[i],bias[i+1],f-i))

	func fraction(progress: float) -> float:
		return clampf((progress-start)/(end-start),0.,1.)

	func local_m(progress: float) -> float:
		return clampf((progress-start)/rate,0.,length)

	func at(s: float) -> float:
		return start+s*rate

	func frost_v(s: float) -> float:
		return (frost_row+clampf(s-ice.x,0.,ice.y-ice.x)*frost.rate)/frost.height

	func ice_coverage(s: float,across: float) -> float:
		if s<=ice.x or s>=ice.y: return 0.
		return frost.contact(frost_row+(s-ice.x)*frost.rate,across)

	# Keep axle positions in the local road plane. Positive yaw points
	# to the right. When sliding, the tyres do not follow the velocity.
	func frozen_axles(s: float,across: float,angle: float,front: float,rear: float,tyres: Vector4) -> Vector2:
		if s<ice.x-4. or s>ice.y+4. or ice.y<=0.: return Vector2.ZERO
		var cs := cos(angle)
		var sn := sin(angle)
		var nose := s+front*cs
		var tail := s-rear*cs
		var lane_front := across+front*sn
		var lane_rear := across-rear*sn
		return .5*Vector2(
			ice_coverage(nose+sn*tyres.x,lane_front-cs*tyres.x)+ice_coverage(nose-sn*tyres.x,lane_front+cs*tyres.x),
			ice_coverage(tail+sn*tyres.y,lane_rear-cs*tyres.y)+ice_coverage(tail-sn*tyres.y,lane_rear+cs*tyres.y))

	func width(s: float) -> float:
		var f := clampf(s/length,0.,1.)*(count-1)
		var i := mini(count-2,int(f))
		return lerpf(widths[i],widths[i+1],f-i)

	func side_width(s: float, side: float) -> float:
		if trim.is_empty(): return width(s)
		var f := clampf(s/length,0.,1.)*(count-1)
		var i := mini(count-2,int(f))
		var inset := trim[i].lerp(trim[i+1],f-i)
		return lerpf(widths[i],widths[i+1],f-i)-(inset.x if side<0. else inset.y)

	func lift(s: float) -> float:
		if not wall: return 0.
		var f := clampf(s/length,0.,1.)*(count-1)
		var i := mini(count-2,int(f))
		return lerpf(lifts[i],lifts[i+1],f-i)

	# Arc-length coordinates also used for the wall mesh and its gate.
	func wall_foot(s: float) -> float:
		return width(s)-WALL_BASE*absf(lift(s))

	func wall_gate_height(s: float) -> float:
		# The tall face sits on the first usable part of the curved bank.
		var front := smoothstep(.0,.12,absf(lift(s)))*(1.-smoothstep(23.,63.,s))
		return lerpf(.78+.54*smoothstep(.0,.13,absf(lift(s))),SHIELD_HEIGHT,front)

	func wall_top(s: float) -> float:
		return side_width(s,wall)+WALL_TRAVEL*absf(lift(s))

	func on_ramp(s: float) -> float:
		var f := clampf(s/length,0.,1.)*(count-1)
		var i := mini(count-2,int(f))
		return lerpf(ramp[i],ramp[i+1],f-i)

	func sample(s: float, lane := 0.) -> Transform3D:
		var f := clampf(s/length,0.,1.)*(count-1)
		var i := mini(count-2,int(f))
		var t := f-i
		var m := frames[i].interpolate_with(frames[i+1], t)
		if not apron.is_empty():
			m.origin += m.basis.x*lane
			return joint(m,i,lane,t)
		if lane==0.: return m
		if not wall or signf(lane)!=wall:
			m.origin += m.basis.x*lane
			return m
		return section(m,lane,lerpf(widths[i],widths[i+1],t),lerpf(lifts[i],lifts[i+1],t))

	# Two outgoing curves can describe the same surface until their inner
	# shoulders split. Sample the shared paving profile without changing
	# station, lane, survey coordinates or progress along the course.
	func joint(frame: Transform3D,index: int,lane: float,f := 0.) -> Transform3D:
		if apron.is_empty(): return frame
		var j := mini(index+1,count-1)
		if not shared[index] and not shared[j]: return frame
		var a := paving_profile(index,lane)
		var b := a if f==0. else paving_profile(j,lane)
		var level := a.lerp(b,f)
		frame.origin += frame.basis.y*level.x
		frame.basis *= Basis(Vector3.BACK,atan(level.y))
		return frame

	func paving_profile(index: int, lane: float) -> Vector2:
		var inset := Vector2.ZERO if trim.is_empty() else trim[index]
		var w := widths[index]
		var step := (w*2.-inset.x-inset.y)/10.
		var u := clampf((lane+w-inset.x)/step,0.,10.)
		var i := mini(9,int(u))
		var k := index*11+i
		var y := lerpf(apron[k],apron[k+1],u-i)
		# Centre differences at vertices keep the roll continuous across seams.
		var a := (apron[k+1]-apron[k-1])*.5 if i else apron[k+1]-apron[k]
		var b := (apron[k+2]-apron[k])*.5 if i<9 else apron[k+1]-apron[k]
		return Vector2(y,lerpf(a,b,u-i)/step)

	# A twisting ribbon pitches one shoulder up while the other descends.
	# In a bank transition the centreline's forward axis alone would leave
	# an outer front axle hanging in the air. Fit a plane to the local lane
	# over the vehicle's actual wheelbase and keep the original steering axis.
	func axle_frame(s: float,lane: float,front: float,rear: float) -> Transform3D:
		var pose := sample(s,lane)
		if height!=0.: return pose
		var a := sample(maxf(0.,s-rear),lane).origin
		var b := sample(minf(length,s+front),lane).origin
		var side := pose.basis.x
		var along := a-b
		var run := along.dot(pose.basis.z)
		if run<=.02: return pose
		var grade := clampf(along.dot(pose.basis.y)/run,-.622,.622)
		var aft := (pose.basis.z+grade*pose.basis.y).normalized()
		pose.basis = Basis(side,aft.cross(side),aft)
		return pose

	# Same cross-section function for the vehicle, camera, mesh and collectibles.
	static func section(m: Transform3D,lane: float,width_m: float,bank: float) -> Transform3D:
		var flat := width_m-WALL_BASE*absf(bank)
		if bank==0 or signf(lane)!=signf(bank) or absf(lane)<=flat:
			m.origin += m.basis.x*lane
			return m
		var r := absf(lane)-flat
		var angle := minf(PI*.5,r/WALL_RADIUS)
		var x := (flat+WALL_RADIUS*sin(angle))*signf(bank)
		var y := WALL_RADIUS*(1.-cos(angle))+maxf(0.,r-WALL_RADIUS*PI*.5)
		m.origin += m.basis.x*x + m.basis.y*y
		m.basis = m.basis.rotated(m.basis.z,angle*signf(bank))
		return m

	# Adjacent route indices, never strong references between roads.
	# Only the paved portion preceding a median or gate is traversable.
	func join(other: Road, side: int) -> void:
		if wall or height or other.wall or other.height: return
		if absf(start-other.start)>.05 or frames[0].origin.distance_to(other.frames[0].origin)>.25: return
		for mouth in openings:
			if mouth.side!=side or mouth.road!=other.id or mouth.begin>.01: continue
			nearby[side] = other.id
			common[side] = mouth.end
			return

	func neighbours(index: int) -> bool:
		return index>=0 and (nearby.x==index or nearby.y==index)

	func open_to(other: Road,s: float,time: float) -> bool:
		if s<0. or not neighbours(other.id): return false
		var side := int(nearby.y==other.id)
		if s>common[side]: return false
		# Pickups on shared pavement stay reachable in front of the gate.
		return field_m<0. or s<field_m or not entrance.closed(time)

	# Return the station and lane for a point on the overlapping road.
	# Project onto cross sections rather than the centreline. On a
	# 20-degree split, matching lap percentages can miss by 15 metres.
	func local_point(point: Vector3, hint: float) -> Vector2:
		var s := clampf(hint,0.,length)
		var frame := sample(s)
		for n in 6:
			var along := (frame.origin-point).dot(frame.basis.z)
			if absf(along)<.001: break
			s = clampf(s+along,0.,length)
			frame = sample(s)
		return Vector2(s,(point-frame.origin).dot(frame.basis.x))

	func choice(lane: float,long_jump := true) -> int:
		if action=="ramp": return exits[0 if long_jump else 1]
		if action!="fork": return exits[0]
		if exits.size()==3:
			return exits[0 if lane< -2.35 else (2 if lane>2.35 else 1)]
		return exits[preferred] if absf(lane)<.65 else exits[0 if lane<0 else 1]

# The art & audio palette is shared by many routes. Never use id for a
# player's records, replays or route files. track_id is unique per course.
var id: int
var track_id: int
var tour: Dictionary = {}
var roads: Array[Road] = []
var splices: Array = []
var main: Array[Road] = []
var jumps: Array[Road] = []
var forks: Array[Road] = []
var pads: Array[Vector3] = []
var rings: Array[Vector3] = []
var cleared_markers := PackedByteArray()
var switches: Array[Relay] = []
var wall_relays: Array[Relay] = []
var fronts: Array[Road] = []
var first: int
var last: int
var length_m: float
var bounds := AABB()
# Populated by RoadMesh with exactly the same top faces it sends to the GPU.
# Kept independent of route selection and the 120 Hz progress calculation.
var running_surface: TriangleMesh
var frost: FrozenSurface


func _init(track := 0) -> void:
	track_id = track
	id = Tour.world(track)
	var f := FileAccess.open("res://assets/roads/%s.road"%ALL_KEYS[track],FileAccess.READ)
	assert(f and f.get_buffer(4).get_string_from_ascii()=="WRG2")
	f.seek(4)
	var size := f.get_32()
	var head: Dictionary = JSON.parse_string(f.get_buffer(size).get_string_from_utf8())
	assert(head.wall_profile==[WALL_RADIUS,WALL_TRAVEL,WALL_BASE], "Run Art/roads.py to refresh the bank profile")
	tour = head.get("tour",{})
	assert(track<Tour.FIRST or (int(tour.id)==track and int(tour.style)==id))
	splices = head.get("splices",[])
	length_m = head.length
	first = head.first
	last = head.last
	for config in head.links:
		var buf := f.get_buffer(int(config.count)*STRIDE*4).to_float32_array()
		var e := Road.new(roads.size(),config,buf)
		if roads.is_empty(): bounds = AABB(e.frames[0].origin,Vector3.ZERO)
		roads.append(e)
		if e.height>0: jumps.append(e)
		if e.action=="fork": forks.append(e)
		for t in e.frames: bounds = bounds.expand(t.origin)
	f.close()
	if tour.has("frost"):
		frost = FrozenSurface.new(tour.frost)
		tour.frost.erase("deflate")
		for strip in tour.frost.links:
			var deck := roads[int(strip[0])]
			deck.ice = Vector2(strip[1],strip[2])
			deck.frost_row = int(strip[3])
			deck.frost = frost
	for lane in tour.get("half",[]): _plan_ramp_fork(lane)
	for r in roads:
		if r.action!="ramp": continue
		r.automatic = tour.is_empty() and r.id in AUTOMATIC[id]
		for link in r.exits:
			roads[link].automatic = r.automatic
			roads[link].low_flight = tour.is_empty() and r.id in LOW_FLIGHT[id]
		if r.automatic:
			var pending := r.entries.duplicate()
			while not pending.is_empty():
				var k := pending[-1]
				pending.resize(pending.size()-1)
				if not roads[k].height and roads[k].ramp[-1]>0. and not roads[k].automatic:
					roads[k].automatic = true
					pending.append_array(roads[k].entries)
	for turn in forks:
		for i in turn.exits.size()-1:
			var left := roads[turn.exits[i]]
			var right := roads[turn.exits[i+1]]
			left.join(right,1)
			right.join(left,0)
	for i in head.path: main.append(roads[int(i)])
	for row in head.switches:
		var wheel := Relay.new(row)
		switches.append(wheel)
		roads[wheel.origin].wheels.append(wheel)
		for index in wheel.targets:
			roads[index].gate = wheel
			if roads[index].wall and not wall_relays.has(wheel): wall_relays.append(wheel)
	for e in roads:
		if e.gate and not e.wall:
			e.entrance=e.gate
			field_road(e).entrance=e.gate
		if track_id==5 and e.id==2:
			for i in e.paving.size():
				if e.paving[i][1]!=2: continue
				var step := e.length/(e.count-1)
				e.sill = Vector2(roundf(e.paving[i][0]/step)*step,roundf(e.paving[i+1][0]/step)*step if i+1<e.paving.size() else e.length)
	for e in roads:
		if not e.gate or e.wall: continue
		var field := field_road(e)
		if field.field_m>=0.: continue
		field.field_m = field_station(field)
		fronts.append(field)
		field.field_sources = field.entries.duplicate()
		for mouth in field.openings:
			if mouth.begin<field.field_m and not field.field_sources.has(mouth.road):
				field.field_sources.append(mouth.road)
		# Two feeder roads can share a ramp. Their neighbouring lanes
		# are still physically connected several metres before the panel.
		if field.field_m<32.:
			for parent in field.entries:
				for mouth in roads[parent].openings:
					if mouth.end>roads[parent].length-32. and not field.field_sources.has(mouth.road):
						field.field_sources.append(mouth.road)
	var number := 0
	cleared_markers.resize(head.markers.size())
	for p in head.markers:
		var road := roads[int(p[0])]
		if road.markers.is_empty(): road.first_marker = number
		var lane := _marker_lane(road,p,head.markers)
		road.markers.append(Vector3(p[1],lane,p[3]))
		_share(road,p[1],lane,number,false)
		number+=1
	for p in head.rings:
		var r := roads[int(p[2])]
		_share(r,p[0],p[1],rings.size(),true)
		if not r.height: r.ring_line.append(Vector3(p[0],p[1],rings.size()))
		rings.append(Vector3(r.at(p[0]),p[1],p[2]))
	for p in head.pads: _add_pad(int(p[2]),p[0],p[1])
	if track<Tour.FIRST: _launch_strips(ALL_KEYS[track])


func _add_pad(index: int,station: float,lane: float) -> void:
	var r := roads[index]
	r.pads.append(Vector3(station,lane,pads.size()))
	pads.append(Vector3(r.at(station),lane,index))


func _launch_strips(key: String) -> void:
	var settings: Dictionary = LAUNCH_STRIPS.get(key,{})
	for index in settings:
		var lip := roads[index]
		assert(lip.action=="ramp" and lip.entrance and lip.field_m>=0.)
		var strip: Vector3 = settings[index]
		lip.takeoff = Vector2(strip.x,strip.y)
		lip.induction = strip.z
	# Mistfall Pass. Keep the existing marker before the next approach.
	# Adding panels beyond it would also accelerate the next through road.
	if key=="om1":
		assert(roads[21].pads.size()==1)
		roads[21].pad_extension = 2.60
	var inserts: Dictionary = RIBBED_DECK.get(key,{})
	for index in inserts: roads[index].adhesion = inserts[index]
	for p in EXIT_PADS.get(key,[]):
		var r := roads[p[0]]
		assert(p[1]>5.4 and p[1]<r.length-5.4 and not r.height)
		_add_pad(p[0],p[1],p[2])


func _plan_ramp_fork(row: Array) -> void:
	var lip := roads[int(row[0])]
	var high := roads[int(row[1])]
	var deck := roads[int(row[4])]
	var fork := roads[lip.entries[0]]
	assert(fork.action=="fork" and fork.exits.size()==2)
	var through := roads[fork.exits[1-fork.exits.find(lip.id)]]
	# Compare the two complete routes up to the common exit. Both roads
	# can have a jump, and a landing can have its own inner divide.
	var direct := through.length
	var shortcut := lip.length+high.length+deck.length
	for span in tour.get("series",[]):
		if int(span[0])!=through.id: continue
		through=roads[int(span[4])]
		direct+=roads[int(span[1])].length+through.length
	for span in tour.get("nested",[]):
		if int(span[0])!=deck.id: continue
		deck=roads[int(span[3])]
		shortcut+=roads[int(span[1])].length+deck.length
	assert(through.exits==deck.exits)
	fork.ramp_lane = lip.id
	fork.ramp_saving = direct-shortcut
	fork.to_ramp_fork = 0.
	# Stop at an earlier launch. Each approach can then plan its own tank.
	var queue: Array[Road] = [fork]
	while not queue.is_empty():
		var next: Road = queue.pop_back()
		var gap := next.to_ramp_fork+next.length
		if gap>530.: continue
		for i in next.entries:
			var road := roads[i]
			if road.height or road.action=="ramp" or gap>=road.to_ramp_fork: continue
			road.to_ramp_fork=gap
			queue.append(road)


# Reposition the physical marker once so AI, mesh, shadows and hit tests
# see the same object. Treat side-by-side barricades as a single row.
func _marker_lane(road: Road,p: Array,markers: Array) -> float:
	var lane := float(p[2])
	var heavy: bool = p[3]>.5
	if road.wall and road.gate:
		var half_length := .80 if heavy else .58
		var half_width := 1.41 if heavy else .58
		var foot := minf(road.wall_foot(p[1]-half_length),road.wall_foot(p[1]+half_length))
		var limit := foot-half_width-.38
		if heavy and lane*road.wall>0.:
			for other in markers:
				if other[0]!=road.id or other[3]<.5 or absf(other[1]-p[1])>1.65: continue
				if (other[2]-lane)*road.wall>0.: limit-=3.11
		lane = road.wall*minf(road.wall*lane,limit)
	elif not heavy:
		# A cone on the free side of a fork may touch the very end
		# of the transverse panel on the adjoining road.
		for front in fronts:
			if not front.field_sources.has(road.id): continue
			var at := front.sample(front.field_m).affine_inverse()*road.sample(p[1],lane).origin
			if absf(at.z)>1.2 or absf(at.y)>2.: continue
			var gap := absf(at.x)-front.side_width(front.field_m,at.x)
			if gap<1.40: lane = move_toward(lane,0.,1.40-gap)
	return lane


# Fork lengths and rates diverge at the split. Project only once, while
# loading, to keep the 120 Hz broad phase cheap even for a full grid.
func _share(owner: Road,s: float,lane: float,index: int,ring: bool) -> void:
	for side in 2:
		if owner.nearby[side]<0 or s>owner.common[side]: continue
		var other := roads[owner.nearby[side]]
		if other.nearby[1-side]!=owner.id: continue
		var at := owner.sample(s,lane)
		var xy := other.local_point(at.origin,s)
		if xy.x<0. or xy.x>other.common[1-side]: continue
		if absf(xy.y)>other.side_width(xy.x,xy.y)+2.19: continue
		var ground := other.sample(xy.x,xy.y)
		if at.basis.y.dot(ground.basis.y)<.985 or at.origin.distance_squared_to(ground.origin)>.025: continue
		var ref := Vector3(xy.x,xy.y,index)
		if ring: other.shared_rings.append(ref)
		else: other.shared_markers.append(ref)


# Snapshot all active cars after the physics step. The next step uses one
# decision for the entire grid, even when the timer expires mid-pack.
func update_wall_occupancy(drivers: Array) -> void:
	if wall_relays.is_empty(): return
	for relay in wall_relays: relay.occupied = false
	for car in drivers:
		if not car.wall_permit or car.missed_time>0. or car.finish>0.: continue
		var edge := roads[car.road_id]
		if edge.wall and edge.gate: edge.gate.occupied = true


# Proximity may hold an open entrance, never unlock a closed one.
# Evaluate once per tick for the whole field, including AI. A stationary
# car needs space too. Protect a short distance on the shared deck.
# Once on the launch lane, leave time to react to the end of the timer
# before the last opportunity to steer clear. Stay bounded at jet speed.
func update_gate_occupancy(drivers: Array,time: float) -> void:
	# One wheel may hold a wall and an entrance, or a pair of entrances.
	# Snapshot once per relay. A second unoccupied gate must not erase the
	# protection of an earlier one on the same circuit.
	for wheel in switches:
		wheel.protected_last_step=wheel.occupied
		wheel.occupied=false
	update_wall_occupancy(drivers)
	for front in fronts:
		var lock := front.entrance
		if lock.free or lock.occupied or (time>=lock.expiry and not lock.protected_last_step): continue
		for car in drivers:
			if car.missed_time>0. or car.finish>0.: continue
			if car.road_id!=front.id and not front.field_sources.has(car.road_id): continue
			var road := roads[car.road_id]
			var s := road.local_m(fposmod(car.distance,length_m))
			var pace: float = car.speed*Dynamics.ROAD_RATE
			var reach := clampf(pace*.36,12.,30.)
			var radius: float = car.bound+.32
			if road==front:
				if front.action=="ramp": reach=clampf(pace*.88,12.,55.)
				var gap := front.field_m-s
				if gap< -radius or gap>reach+radius: continue
			elif front.entries.has(road.id):
				if front.field_m+road.length-s>reach+radius: continue
			else:
				# The free branch can still describe the same pavement.
				# Reject parallel lanes and flyovers outside the opening.
				var at := road.sample(s,car.lane)
				var local := front.sample(front.field_m).affine_inverse()*at.origin
				if local.z< -radius or local.z>reach+radius or absf(local.y)>3.: continue
				if absf(local.x)>front.side_width(front.field_m,local.x)+radius: continue
			lock.occupied = true
			break


# A race shares its shortcuts across the field. Time trials keep every
# branch accessible on every lap, including the first lap of a ghost.
func start_switches(free: bool,individuals := 0) -> void:
	for wheel in switches:
		wheel.free = free
		wheel.occupied = false
		wheel.protected_last_step = false
		wheel.released = -100.
		wheel.expiry = -100.
		wheel.collected_at.resize(individuals)
		wheel.collected_at.fill(-100.)


# Some paired approaches feed the same ramp. Put one field across the
# ramp after the merge. Both approaches retain their individual gate checks.
func field_road(approach: Road) -> Road:
	if approach.gate and approach.gate.targets.size()>1 and approach.exits.size()==1:
		var ramp := roads[approach.exits[0]]
		if ramp.action=="ramp" and ramp.entries.size()==approach.gate.targets.size():
			for i in ramp.entries:
				if roads[i].gate!=approach.gate: return approach
			return ramp
	return approach


# Match the point where the new divider actually rises through the deck.
# This includes a single panel after two approaches merge. Their station
# origins differ, so use the guard on the final road, in its own metres.
func field_station(road: Road) -> float:
	if road.wall: return minf(54.,road.length*.225)
	var step := road.length/(road.count-1)
	var station := INF
	for side in 2:
		var low := GUARD_HEIGHT-GUARD_DROP*(1.-road.rails[0][side])-road.bias[0]
		if low>0.: continue
		for i in range(1,road.count):
			var high := GUARD_HEIGHT-GUARD_DROP*(1.-road.rails[i][side])-road.bias[i]
			if high>0.:
				station = minf(station,(i-1-low/(high-low))*step)
				break
			low = high
	if is_finite(station): return station
	# A standalone ramp with no shared edge is sealed at its own foot.
	for i in road.count:
		if road.ramp[i]>.001: return i*step
	return 0.


func permitted(from: Road,index: int,time: float) -> int:
	var gate := roads[index].gate
	if not gate or gate.free or roads[index].wall or not gate.closed(time): return index
	for via in from.exits:
		if not roads[via].gate or roads[via].wall or not roads[via].gate.closed(time):
			return via
	return index


func resolve(progress: float, hint := -1) -> Road:
	var d := fposmod(progress,length_m)
	if hint>=0 and hint<roads.size():
		var e := roads[hint]
		if d>=e.start and d<e.end: return e
		# Carry the active route across neighbouring sectors when the lookahead
		# crosses a seam. A shared merge can have more than two entrances.
		for index in e.exits:
			var n := roads[index]
			if d>=n.start and d<n.end and (e.exits.size()==1 or index==e.exits[e.preferred]): return n
		for index in e.entries:
			var n := roads[index]
			if d>=n.start and d<n.end: return n
	for e in main:
		if d>=e.start and d<e.end: return e
	return roads[first]


func frame_at(progress: float, lane := 0.0, hint := -1) -> Transform3D:
	var e := resolve(progress,hint)
	return e.sample(e.local_m(fposmod(progress,length_m)),lane)


func base_frame(progress: float, hint := -1) -> Transform3D:
	return frame_at(progress,0.,hint)


func width_at(progress: float, hint := -1) -> float:
	var e := resolve(progress,hint)
	return e.width(e.local_m(fposmod(progress,length_m)))


func flight(progress: float, hint := -1) -> float:
	var e := resolve(progress,hint)
	if not e.height: return -1.0
	return e.fraction(fposmod(progress,length_m))


func ahead(e: Road, s: float, delta: float, lane := 0., long_jump := true, race_time := -1.) -> Transform3D:
	s += delta
	while s>e.length:
		s -= e.length
		var target := e.choice(lane,long_jump)
		if race_time>=0. and e.action=="fork": target = permitted(e,target,race_time)
		e = roads[target]
	while s<0.:
		e = roads[e.entries[0]]
		s += e.length
	return e.sample(s,lane)


func curvature(e: Road,s: float,step: float) -> float:
	var a := e.sample(s).basis
	var b := ahead(e,s,step).basis.z
	return atan2(a.x.dot(b),a.z.dot(b))


func turn(progress: float,step: float,hint := -1) -> float:
	var e := resolve(progress,hint)
	return curvature(e,e.local_m(fposmod(progress,length_m)),step)


func polylines() -> Array[PackedVector2Array]:
	var lines: Array[PackedVector2Array] = []
	for road in roads:
		var line := PackedVector2Array()
		for i in range(0,road.count,6):
			var p := road.frames[i].origin
			line.append(Vector2(p.x,p.z))
		var end := road.frames[-1].origin
		line.append(Vector2(end.x,end.z))
		lines.append(line)
	return lines
