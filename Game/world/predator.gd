extends RefCounted
## One animal and one near miss in the world shared by all cameras.
## The target is a real car on either trajectory. Nothing here changes
## its position, momentum, stunt score or chance of reaching the far lip.
const SCALES = preload("res://world/predator.gdshader")
const Plan = preload("res://world/district_plan.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Quality = preload("res://core/quality.gd")
const DIR := "res://assets/Specimens/"
const SNOUT := Vector3(.044,4.14,6.057)
const REARM := 1.49
var feature: MeshInstance3D
var mat := ShaderMaterial.new()
var centre: Vector3
var ahead: Vector3
var bank: Vector3
var size: float
var stalk: float
var high_id: int
var low_id: int
var ramp_id: int
var voice: int
var stance:=0.
var mouth:=0.
var lunge:=0.
var engaged:=false
var recovery:=0.
var last:=-999.
var snout: Vector3
var target:=-1
var contact:=0.
var calls:=0
var bites:=0
var elapsed:=-10.
var prepared:=false
var snapped:=false
var offset:=Vector3.ZERO
var pan:=0.
var nod:=.12
var margin:=4.85
var plane:=13.


func build(world: Node3D,hunt: Dictionary) -> void:
	var model: PackedScene=load(DIR+"CanopyKing.glb")
	var group:=model.instantiate()
	world.add_child(group)
	feature=group as MeshInstance3D
	if not feature: feature=group.find_children("*","MeshInstance3D").front()
	var direction:=Vector3(hunt.facing[0],hunt.facing[1],hunt.facing[2]).normalized()
	var p:=Vector3(hunt.base[0],hunt.base[1],hunt.base[2])
	var orient:=Basis(Vector3.UP.cross(direction),Vector3.UP,direction)
	size=float(hunt.scale)
	feature.transform=Transform3D(orient.scaled(Vector3.ONE*size),p)
	feature.name="Canopy King"
	feature.custom_aabb=AABB(Vector3(-3.9,-.15,-6.8),Vector3(7.8,6.94,16.3))
	feature.lod_bias=[.85,1.15,1.63,2.1][Quality.option("lod",world.quality)-1]
	feature.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var key: String=Course.ALL_KEYS[world.course.track_id]
	for e: Array in Plan.EVENTS[key]:
		if e[0]!="hunt":continue
		assert(e[5]==int(hunt.air))
		centre=e[1]
		ahead=e[2].slide(Vector3.UP).normalized()
		high_id=e[5]
		ramp_id=world.course.roads[high_id].entries[0]
		low_id=world.course.roads[ramp_id].exits[1]
	voice=["j03","j09","j10"].find(key)
	bank=(p-centre).slide(Vector3.UP).slide(ahead).normalized()
	stalk=signf(orient.x.dot(ahead))
	snout=feature.transform*SNOUT
	mat.shader=SCALES
	for pair in [["scales","scales"],["relief","normal"],["material_map","material"]]:
		mat.set_shader_parameter(pair[0],Quality.texture(DIR+"tyrant-"+pair[1]+".jpg",world.quality))
	feature.material_override=mat


func near_jump(d: Driver) -> bool:
	if d.finish or d.missed_time>0.:return false
	if d.jump.active:return d.jump.high.id==high_id
	return d.road_id==high_id or d.road_id==low_id or (d.road_id==ramp_id and d.speed>14. and absf(d.heading)<1.17)


# Project the actual lip, accumulated thrust and fall. In particular a late
# injection can change the aim while the animal has its jaws open.
func predict(d: Driver,v: Vector3) -> Vector2:
	var speed:=maxf(24.,d.speed)
	var drop:=0.
	var z:=v.dot(ahead)
	var height:=1.4
	if d.jump.active:
		speed=d.jump.rate
		drop=1.-d.jump.power
		var m:=d.jump.travelled+lerpf(13.,-11.,drop)-z
		height=d.jump.lip.origin.y-centre.y+m*(d.jump.slope-d.jump.fall*m)+1.2
	elif d.road_id==low_id:
		drop=1.
		height=v.y+1.25
	elif d.road_id==ramp_id:
		speed=clampf(d.speed*Driver.Dynamics.ROAD_RATE,36.,81.)
	else:
		height=v.y+1.28
	plane=lerpf(13.,-11.,drop)
	# The teeth meet while the car is still visible in front of the nose.
	# Lead the animation by the length of a car at normal racing speed.
	return Vector2((plane-z)/maxf(22.,speed)-.064,height)


func take_target(field: Array) -> void:
	var best:=INF
	for d: Driver in field:
		if not near_jump(d): continue
		var v:=d.pose().origin-centre
		var z:=v.dot(ahead)
		if z< -195. or z> -3. or absf(v.y)>86.:continue
		# Prefer a local driver in the same pack. A lone computer car also
		# gets a complete animation. Never restart a bite between split views.
		var score:=-z+(0. if d.human else 125.)
		if score>=best:continue
		best=score
		target=d.slot
		engaged=true
		elapsed=-3.8
		prepared=false
		snapped=false


# Joint anchors match the mesh in Art/Environment/tyrant.py. The UV2
# hinge rotates the lower jaw only. This point belongs to the upper lip.
func muzzle(pitch: float,turn: float) -> Vector3:
	var t:=Vector2(SNOUT.y-4.03,SNOUT.z-3.05).rotated(pitch)+Vector2(4.03,3.05)
	var s:=Vector2(0.,t.y-3.17).rotated(turn)+Vector2(SNOUT.x,3.17)
	return Vector3(s.x,t.x,s.y)


func track_target(dt: float,d: Driver,field: Array) -> void:
	var v:=d.pose().origin-centre
	last=v.dot(ahead)
	var aim:=predict(d,v)
	var until:=aim.x
	if elapsed< -1. or until>1.25:
		elapsed=-until
	else:
		# Bounded phase locking prevents a mid-air boost from skipping
		# the close of the jaws or playing a second strike in reverse.
		elapsed=clampf(-until,elapsed+dt*.5,elapsed+dt*1.35)
	var height:=clampf(aim.y,-size*1.93,6.)
	contact=last
	var side:=v.dot(bank)
	# Keep space for another car flying abreast on the same height line.
	for other: Driver in field:
		if other==d or not near_jump(other):continue
		var p:=other.pose().origin-centre
		if absf(p.dot(ahead)-plane)<44. and absf(p.y-height)<17.:
			side=maxf(side,p.dot(bank))
	var snatch:=clampf(side+margin,2.85,17.4)
	var target_point:=centre+bank*snatch+ahead*plane+Vector3.UP*height
	var local:=feature.transform.affine_inverse()*target_point
	var desired_pan:=clampf(-atan2(local.x-.044,local.z-3.17),-.51,.51)
	var desired_nod:=clampf(atan2(SNOUT.y-local.y,3.26),-.05,.71)
	pan=move_toward(pan,desired_pan,dt*1.64)
	nod=move_toward(nod,desired_nod,dt*1.85)
	var goal:=local-muzzle(nod,pan)
	goal=goal.clamp(Vector3(-1.43,-1.45,.31),Vector3(1.43,.57,2.81))
	offset=offset.move_toward(goal,dt*5.45)


func animate(clock: float,dt: float) -> void:
	var rise:=smoothstep(-2.01,-.89,elapsed)
	var release:=1.-smoothstep(.2,1.08,elapsed)
	var ready:=rise*release
	var open:=smoothstep(-1.54,-.58,elapsed)*(1.-smoothstep(-.204,.0,elapsed))
	var hit:=smoothstep(-.69,.019,elapsed)*(1.-smoothstep(.12,.99,elapsed))
	var trail:=smoothstep(.0,.32,elapsed)*(1.-smoothstep(.32,.86,elapsed))
	stance=move_toward(stance,ready,dt*3.25)
	mouth=move_toward(mouth,open,dt*8.15)
	lunge=move_toward(lunge,hit,dt*4.25)
	var tilt:=nod*lunge-.165*mouth+.048*trail
	var turn:=stalk*(.23*stance*(1.-lunge)-.163*trail)+pan*lunge
	var shift:=offset*lunge+Vector3(0.,-.145,-.212)*stance*(1.-lunge)
	snout=feature.transform*(muzzle(tilt,turn)+shift)
	mat.set_shader_parameter("time_s",clock)
	mat.set_shader_parameter("strike",lunge)
	mat.set_shader_parameter("gape",mouth)
	mat.set_shader_parameter("reach",shift)
	mat.set_shader_parameter("pitch_angle",tilt)
	mat.set_shader_parameter("look_angle",turn)


func advance(clock: float,dt: float,field: Array=[]) -> void:
	recovery=maxf(0.,recovery-dt)
	if not engaged and recovery<=0.: take_target(field)
	if engaged:
		var aimed:=false
		if elapsed<0.:
			for d: Driver in field:
				if d.slot!=target or not near_jump(d): continue
				track_target(dt,d,field)
				aimed=true
				break
		if not aimed:
			if elapsed<-.49: elapsed=1.1
			else: elapsed+=dt
		if not prepared and elapsed>=-1.68 and elapsed<-.23:
			prepared=true
			calls+=1
		if not snapped and elapsed>=-.036 and elapsed<.15:
			snapped=true
			bites+=1
		if elapsed>=1.1:
			engaged=false
			recovery=REARM-1.1
			target=-1
			elapsed=-10.
			last=-999.
	animate(clock,dt)


# Evaluate a marked still with the exact same aim, jaw and spine transforms.
func survey(clock: float,driver: Driver,field: Array) -> void:
	engaged=false
	elapsed=-10.
	last=-999.
	mouth=0.
	lunge=0.
	stance=0.
	if near_jump(driver):
		track_target(1.,driver,field)
	animate(clock,1.)
