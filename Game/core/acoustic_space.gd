extends RefCounted
## The acoustic source follows the real prop transform from the scenery file.
## Every list is deliberately short. No per-object audio nodes, even in split.
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const District = preload("res://world/climate.gd")
# Local changes affect only existing environmental voices. A player on
# the far side of the circuit must not get a whole viewport of wind.
# Wind intensity, open-air bed trim, nearby site lift, extra reflections.
const AREAS := {
	"squall":Vector4(.71,-2.1,0.,.04), "tempest":Vector4(1.,-3.1,0.,.066),
	"wisps":Vector4(.31,1.,0.,.018), "sunbreak":Vector4(-.18,1.9,0.,0.),
	"falls":Vector4(.36,1.67,.37,.09), "rays":Vector4(-.14,1.55,0.,.013),
	"blossom":Vector4(-.15,1.32,.34,.016), "night":Vector4(-.4,-2.67,.34,.11),
	"snow":Vector4(.87,-1.62,0.,.031), "aurora":Vector4(-.23,-1.,.28,.116),
	"sand":Vector4(.86,1.92,0.,.031), "vortex":Vector4(.96,.43,0.,.039),
	"eclipse":Vector4(-.45,-1.72,.38,.16), "fog":Vector4(-.32,1.55,.18,.093),
	"crystal":Vector4(-.06,.35,.27,.12), "oasis":Vector4(-.15,.88,0.,.067),
	"rift":Vector4(-.71,-2.11,.61,.24), "comet":Vector4(.5,1.43,.27,.08),
	"plasma":Vector4(.28,-1.62,.36,.15), "arc":Vector4(.1,-1.17,.54,.11),
	"induction":Vector4(.2,-1.68,.56,.14), "magma":Vector4(.37,.45,.6,.096),
	"embers":Vector4(.29,1.14,.42,.063), "abyss":Vector4(-.53,-2.4,.15,.25),
	"shoal":Vector4(-.17,1.24,.26,.07), "thermal":Vector4(.18,1.17,.19,.15),
	"lagoon":Vector4(-.11,1.42,.09,.04)
}
var regions: Array=[]
var district:=Vector4.ZERO
var district_target:=Vector4.ZERO
const SITES := [
	["LabHall","LabPressure","LabIntake","Exchanger"],
	["Blades","Vent"], ["Dish","LockRing","SkyDock","Wheel"],
	["Marina","Vent","Blades"], ["Dynamo","BeamColumn","PowerBeam","LockRing"],
	["Cataract","Sluice","BlueDivide"], ["FigArch","Strangler"],
	["Pressure","NightBells","Breakwater"], ["SunGate","RoyalVault","Sphinx"],
	["Shiver","IceArcade","SnowTruss"],
	["Furnace","KilnArc","LavaJet","Crucible","Throat"],
	["SunGate","CrimsonSpan","SphinxPass","Hypostyle"],
	["Pressure","TideHall","TideWorks"], ["GearBlock","CuttingHead","Auger","DriveHouse","Piston"],
	["Sawmill","Ripsaw","SawMotor","LogRollers"]
]
const LAYER := [0,1,0,1,2,9,3,4,5,7,6,5,4,8,8]
const REACH := [123.,128.,92.,111.,142.,196.,87.,109.,142.,96.,112.,122.,124.,105.,148.]
const ROAD := [.18,.28,.46,.337,.07,.39,.721,.37,.45,.158]
var track := 0
var site_range := 0.
var sea := 0.
var marine := false
var site := PackedVector3Array()
var roofs := PackedVector3Array()
var pressure := 0.
var roof := 0.
var edge := 0.
var pan := 0.
var target_pan := 0.
var offset := Vector3.ZERO
var terrain := 0.
var altitude := 0.
var target := Vector4.ZERO
var surface := 0.
var probe_in := 0.
var submerged := false
var crossing := false
var wake := 0.


# The new canopy routes have old trees and observation towers, no sawmill.
# Retain the course's ambient bed but use the forest call at these landmarks.
static func site_world(track_id: int) -> int:
	var style := Course.Tour.world(track_id)
	return 6 if style==14 and track_id>=Course.Tour.FIRST else style


static func anchors(c: Course) -> Array:
	if c.id==14 and not c.tour.is_empty(): return ["Strangler","CanopyTower"]
	return SITES[c.id]


func setup(index: int,cover: PackedVector3Array,points: PackedVector3Array,water: float,source := -1) -> void:
	track = index
	site_range = REACH[source if source>=0 else index]
	roofs = cover
	site = points
	marine = track in [7,12]
	sea = water


func sample_zones(p: Vector3) -> Vector4:
	var local:=Vector4.ZERO
	var strongest:=0.
	var total:=0.
	for e: Array in regions:
		var w:=District.sea_weight(e,p,sea) if marine else District.weight(e,p)
		if w<=0.:continue
		strongest=maxf(strongest,w)
		total+=w*w
		local+=AREAS.get(e[0],Vector4.ZERO)*(w*w)
	return local*(strongest/total) if total>0. else Vector4.ZERO


func sense(p: Vector3,course: Course) -> Vector4:
	var near := 1.e15
	var shelter := 1.e15
	offset = Vector3.ZERO
	for anchor in site:
		var distance := p.distance_squared_to(anchor)
		if distance<near:
			near = distance
			offset = anchor-p
	for center in roofs:
		shelter = minf(shelter,p.distance_squared_to(center))
		if shelter<180.: break
	var reach := site_range
	var shade := 1.-smoothstep(13.6,24.,sqrt(shelter))
	# Same vertical blend as Stage.dive. Surface wind turns into hydrophone
	# sound during the actual plunge, at the same place in both directions.
	var depth := smoothstep(-8.,21.,sea-p.y) if marine else 0.
	var focus := 1.-smoothstep(.19*reach,reach,sqrt(near))
	var high := clampf((p.y-course.bounds.position.y)/maxf(1.,course.bounds.size.y),0.,1.)
	return Vector4(shade,depth,focus,high)


func update(field: Array,seats: int,dt: float,flyover: Camera3D = null) -> void:
	probe_in -= dt
	if probe_in<=0.:
		probe_in = .047
		target = Vector4.ZERO
		district_target=Vector4.ZERO
		surface = 0.
		target_pan = 0.
		var strength := 0.
		var listeners := 1 if flyover else seats
		for i in listeners:
			var d: Driver = field[i]
			var xyz := flyover.global_position if flyover else d.rig.position
			var response := sense(xyz,d.course)
			target += response
			if regions:district_target+=sample_zones(xyz)
			if not marine and response.z>0.:
				var right := flyover.global_basis.x if flyover else d.rig.basis.x
				# Soften changes between neighbouring sources and avoid a
				# discontinuity when passing directly over a point source.
				var lateral := right.dot(offset)/maxf(14.,offset.length())
				target_pan += lateral*response.z
				strength += response.z
			if flyover: continue
			var road := d.road()
			var s := road.local_m(fposmod(d.distance,d.course.length_m))
			var kind := 0
			for change in road.paving:
				if change[0]>s: break
				kind = int(change[1])
			surface += ROAD[kind]
		target_pan *= .63/maxf(.25,strength)
		target /= float(listeners)
		district_target/=float(listeners)
		surface /= float(listeners)
	district=district.lerp(district_target,1.-exp(-dt*5.2))
	roof = lerpf(roof,target.x,1.-exp(-dt*12.))
	terrain = lerpf(terrain,surface,1.-exp(-dt*10.))
	pressure = lerpf(pressure,target.y,1.-exp(-dt*8.))
	edge = lerpf(edge,target.z,1.-exp(-dt*6.4))
	pan = lerpf(pan,target_pan,1.-exp(-dt*7.8))
	altitude = lerpf(altitude,target.w,1.-exp(-dt*3.1))
	wake = maxf(0.,wake-dt)
	crossing = false
	if marine:
		if not submerged and pressure>.59:
			submerged = true
			crossing = wake<=0. and not flyover
			wake = 1.15
		elif submerged and pressure<.24:
			submerged = false


func landmark_weight() -> float:
	if marine: return pressure*(.79+.21*edge)
	# Keep industrial or bird sounds tied to the prop as it goes past.
	return edge
