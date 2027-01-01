extends Node3D
## Lightweight breakaways. Their flight and rebound are shared by all
## cameras, with the road acting as the first contact plane after impact.
const Quality = preload("res://core/quality.gd")
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const SAFETY = preload("res://assets/Scenery/Safety.glb")
const WEAR = preload("res://assets/data/polymer.png")
const PAINT = preload("res://world/traffic.gdshader")

class Piece:
	var frame: Transform3D
	var part: MeshInstance3D
	var stamp: MeshInstance3D
	var location: Vector3
	var heavy := false
	var velocity := Vector3.ZERO
	var axis := Vector3.ZERO
	var spin := 0.
	var age := -1.
	var center := Vector3.ZERO
	var offset := Vector3.ZERO
	var floor_level := 0.
	var touching := false

	# Small contact volumes inside the coloured bar, its base and the
	# tapered cone. All follow the actual, spinning instance as it shrinks.
	const RAIL := [
		Vector4(0.,1.30,0.,.49), Vector4(-.85,1.30,0.,.46), Vector4(.85,1.30,0.,.46),
		Vector4(0.,.41,0.,.43), Vector4(-.82,.41,0.,.43), Vector4(.82,.41,0.,.43)]
	const CONE := [Vector4(0.,.39,0.,.434),Vector4(0.,1.01,0.,.32),Vector4(0.,1.64,0.,.21)]
	var hit_slots := 0

	func loose_contact(d: Driver,road: Transform3D) -> void:
		# Only solid pieces that have already struck the ground. A driver
		# cannot be charged twice for one prop, even on overlapping roads.
		if not touching or age>=1.54 or hit_slots & (1<<d.slot): return
		if center.distance_squared_to(road.origin)>36.: return
		var body := d.body_frame()
		var local := body.inverse()*part.transform
		var radius := d.hull.x*.897
		var size := local.basis.x.length()
		var pace := d.speed*Driver.Dynamics.ROAD_RATE
		var lateral := d.lateral_speed+d.side_kick
		var forward := sqrt(maxf(0.,pace*pace-lateral*lateral))
		var travel := road.basis*Vector3(lateral,0.,-forward)
		var closing := travel-velocity
		var towards := center-body*Vector3(0.,.675,0.)
		# Do not catch a back face when two volumes already overlap
		# but the obstacle is travelling away or the car has passed.
		if towards.dot(travel)<=0. or towards.dot(closing)<=0.: return
		var approach := 0.
		var normal := Vector3.ZERO
		for sphere: Vector4 in (RAIL if heavy else CONE):
			# Same capsule along the wheelbase as car-to-car air contact.
			var p := local*Vector3(sphere.x,sphere.y,sphere.z)
			var near := Vector3(0.,.675,clampf(p.z,radius-d.hull.z,d.hull.y-radius))
			var diff := p-near
			var reach := radius+size*sphere.w
			if diff.length_squared()>=reach*reach: continue
			var axis := body.basis*diff.normalized()
			var into := closing.dot(axis)
			if into>approach:
				approach=into
				normal=axis
		if approach<.22: return
		hit_slots |= 1<<d.slot
		touching=false
		var side := normal.dot(road.basis.x)
		var up := road.basis.y
		var weight := size*size*minf(1.,approach/maxf(1.,pace))
		var strength := (.52 if heavy else .45)*weight
		slow(d,side,strength)
		# Deflect the rolling obstacle at its current position and angle.
		# Its lifetime continues, and it remains one entry in moving[].
		velocity += normal*minf(49.,approach*(.54 if heavy else .67))
		velocity += up*maxf(0.,minf(7.,approach*.16)-velocity.dot(up))
		spin += minf(6.,approach*.092)

	func reachable(d: Driver) -> bool:
		return age<0. and d.crest.height<=(1.77 if heavy else 2.04)

	func reset() -> void:
		age = -1.
		hit_slots = 0
		touching = false
		part.transform = frame
		stamp.show()
		part.show()

	func kick(d: Driver,offset_2d: Vector2,road_angle := 0.) -> void:
		# Off-centre hits throw the obstacle away from the contact and the
		# car the other way. A centred hit has no arbitrary left/right kick.
		var yaw := d.yaw+road_angle
		var point := offset_2d.rotated(yaw)
		var width := 1.41*absf(cos(yaw))+.647*absf(sin(yaw)) if heavy else .465
		var side := clampf(point.x/(d.hull.x+width),-1.,1.)
		var direct := 1.-smoothstep(.24,1.,absf(side))
		var strength := lerpf(.38,1.,direct)
		var punch := clampf(d.speed,2.,110.)
		var pace := d.speed*Driver.Dynamics.ROAD_RATE
		var angle := road_angle+asin(clampf(d.lateral_speed/maxf(.1,pace),-1.,1.))
		var forward := punch*(.43 if heavy else .52)*lerpf(.58,1.,direct)
		var scatter := minf(16.,punch*.29)*side
		var away := Vector2(scatter,forward).rotated(-angle)
		age = 0.
		stamp.hide()
		floor_level = .8 if heavy else .92
		offset = Vector3(0.,floor_level,0.)
		center = frame*offset
		axis = (frame.basis*Vector3(-1.,side*.46,side*.65)).normalized()
		spin = (.88 if heavy else 1.39)*(.093*punch+4.)
		var bounce := (1.5+.142*punch)*lerpf(.71,1.,direct)
		velocity = frame.basis*Vector3(away.x,bounce,-away.y)
		# Every obstacle takes momentum, including during boost and combo
		# bonuses. A row of cones should not stop the car in one tick.
		hit_slots = 1<<d.slot
		slow(d,side,strength)

	func slow(d: Driver,side: float,strength: float) -> void:
		var first := d.impact_time<=0.
		var load := pow(1.09/d.mass,.62)
		var resistance := (.147 if heavy else .046)*strength*load
		var loss := resistance*(1. if first else .52)
		var punch := clampf(d.speed,2.,110.)
		d.speed *= 1.-loss
		d.lateral_speed *= 1.-loss
		d.impact_slip *= 1.-loss
		d.side_kick -= side*minf(4.2,d.speed*loss*.53)
		d.contact_this_step = true
		d.knocked += 1
		if first:
			d.impact_time = .185
			d.heave_velocity += (.51 if heavy else .16)*strength*smoothstep(0.,20.,punch)
			d.cue.emit("thud" if heavy else "pylon")

	func motion(dt: float,road: Course.Road) -> void:
		age += dt
		var local_up := frame.basis.y
		var down := (-local_up).lerp(Vector3.DOWN,smoothstep(.22,.62,age))
		velocity += down*(dt*30.6)
		velocity *= exp(-dt*.59)
		center += velocity*dt
		# Bounce against the road itself, then allow an object that has
		# cleared the guardrail to fall away into the scenery.
		var rel := frame.affine_inverse()*center
		var s := location.x-rel.z
		var x := location.y+rel.x
		if s<road.length and s>0. and absf(x)<road.side_width(s,x):
			var base := road.sample(s,x)
			var n := base.basis.y
			var h := (center-base.origin).dot(n)
			if h<floor_level and velocity.dot(n)<0.:
				center += n*(floor_level-h)
				velocity -= n*(velocity.dot(n)*1.44)
				velocity *= .78
				spin *= .78
				touching = true
		var size := 1.-smoothstep(1.16,1.72,age)
		if size<.01:
			part.hide()
			return
		var b := part.basis.orthonormalized().rotated(axis,spin*dt)
		part.transform = Transform3D(b.scaled(Vector3.ONE*size),center-b*offset*size)

var finish := ShaderMaterial.new()
var pieces: Array[Piece] = []
var moving: Array[Piece] = []
var course: Course
var elapsed := 0.


func build(c: Course) -> void:
	course = c
	course.cleared_markers.fill(0)
	finish.shader = PAINT
	finish.set_shader_parameter("wear",WEAR)
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://world/stamp.gdshader")
	var tray := PlaneMesh.new()
	tray.size = Vector2(5.62,3.8)
	tray.material = ground
	var foot := PlaneMesh.new()
	foot.size = Vector2(2.43,2.4)
	foot.material = ground
	var assembly := SAFETY.instantiate()
	var shapes := {}
	for node in assembly.find_children("*","MeshInstance3D",true,false):
		shapes[String(node.name)] = node.mesh
	assembly.free()
	for road in course.roads:
		for marker in road.markers:
			var prop := Piece.new()
			prop.heavy = marker.z>.5
			prop.frame = road.sample(marker.x,marker.y).translated_local(Vector3(0.,.009,0.))
			prop.stamp = MeshInstance3D.new()
			prop.stamp.mesh = tray if prop.heavy else foot
			prop.stamp.transform = prop.frame.translated_local(Vector3(0.,.041,0.))
			prop.stamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			Quality.visibility(prop.stamp,Quality.object_range(Profile.settings.quality,120.),64.)
			add_child(prop.stamp)
			prop.location = Vector3(marker.x,marker.y,road.id)
			prop.part = MeshInstance3D.new()
			prop.part.mesh = shapes["Barrier" if prop.heavy else "Pylon"]
			prop.part.material_override = finish
			var limit := Quality.object_range(Profile.settings.quality,237. if prop.heavy else 169.)
			Quality.visibility(prop.part,limit,.24*limit)
			add_child(prop.part)
			prop.reset()
			pieces.append(prop)


func contact(d: Driver) -> void:
	if d.speed<.5 or d.flight>=0.: return
	if not moving.is_empty():
		var frame := d.pose()
		for loose in moving:
			loose.loose_contact(d,frame)
	var road := course.roads[d.road_id]
	if road.markers.is_empty() and road.shared_markers.is_empty(): return
	var s := road.local_m(fposmod(d.distance,course.length_m))
	var start := road.first_marker
	for i in range(start,start+road.markers.size()):
		var prop := pieces[i]
		var ahead := prop.location.x-s
		if ahead>d.bound+1.6: break
		if not prop.reachable(d) or ahead< -d.bound-1.6: continue
		var side := prop.location.y-d.lane
		if absf(side)>=d.bound+1.6: continue
		if not Driver.Hull.intersects_marker(d.hull,d.yaw,Vector2(side,ahead),prop.heavy): continue
		prop.kick(d,Vector2(side,ahead))
		course.cleared_markers[i] = 1
		moving.append(prop)
	if road.shared_markers.is_empty() or s>maxf(road.common.x,road.common.y): return
	for ref in road.shared_markers:
		if absf(ref.x-s)>d.bound+2.6 or absf(ref.y-d.lane)>d.bound+2.: continue
		var prop := pieces[int(ref.z)]
		if not prop.reachable(d): continue
		var owner := course.roads[int(prop.location.z)]
		if not road.open_to(owner,s,d.race_time): continue
		# Test in the marker's frame. On an angled turnout the car and
		# the obstacle can have different forward axes even at zero yaw.
		var here := road.sample(s,d.lane)
		var rel := prop.frame.inverse()*here
		if absf(rel.origin.y)>.48: continue
		var offset := Vector2(-rel.origin.x,rel.origin.z)
		var forward := rel.basis*Vector3(sin(d.yaw),0.,-cos(d.yaw))
		var yaw := atan2(forward.x,-forward.z)
		if not Driver.Hull.intersects_marker(d.hull,yaw,offset,prop.heavy): continue
		prop.kick(d,offset,yaw-d.yaw)
		course.cleared_markers[int(ref.z)] = 1
		moving.append(prop)


func advance(dt: float) -> void:
	elapsed += dt
	finish.set_shader_parameter("time",elapsed)
	for i in range(moving.size()-1,-1,-1):
		var prop := moving[i]
		prop.motion(dt,course.roads[int(prop.location.z)])
		if not prop.part.visible: moving.remove_at(i)


func reset() -> void:
	moving.clear()
	if course: course.cleared_markers.fill(0)
	for p in pieces: p.reset()
