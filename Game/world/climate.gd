extends RefCounted
## Physical neighbourhoods. Pick independently in each camera, including a
## free preview or the second deck of a split. The base ocean depth is kept.
const Plan=preload("res://world/district_plan.gd")
const Course=preload("res://race/course.gd")
const Roads=preload("res://world/road_mesh.gd")
const Weather=preload("res://world/weather.gd")
const Passages=preload("res://world/arcades.gd")
# Fog colour and density, horizon coverage, exposure and sky multipliers,
# ambient light tint, local particle pass. Peaks leave the driving line clear.
const AIR := {
	"squall":   ["405780",.0084,.77,.83,.50,"89a7fa",6],
	"tempest":  ["2b3866",.0104,.84,.71,.36,"8895e2",6],
	"wisps":    ["cae5fe",.0060,.58,1.04,1.04,"c1e3ff",0],
	"rays":     ["ffdfa2",.00197,.15,1.014,1.031,"ffdead",0],
	"sunbreak": ["ffc396",.00194,.16,1.045,1.095,"ffbc99",0],
	"thermal":  ["243f55",.0102,.91,.89,.68,"58789b",11],
	"caustic":  ["298895",.0051,.98,1.04,1.00,"affff8",0],
	"shoal":    ["5d4997",.0070,.95,.94,.94,"b4abea",11],
	"lagoon":   ["19837e",.0059,.99,1.01,1.03,"67d5bf",0],
	"abyss":    ["101d48",.0092,1.0,.73,.32,"5478e8",11],
	"snow":     ["b2c8e3",.0121,.86,.97,.89,"c1e4ff",7],
	"crystal":  ["6bbacf",.0040,.41,1.03,.86,"6ee6ff",0],
	"aurora":   ["313d75",.0038,.68,.85,.41,"79b9fb",0],
	"sand":     ["d68e4a",.0105,.89,.95,.62,"ffb67b",9],
	"oasis":    ["6ababb",.0027,.32,1.02,1.16,"9df4d0",0],
	"vortex":   ["bb7146",.0048,.57,.92,.73,"f6b988",9],
	"eclipse":  ["493b60",.0032,.76,.62,.18,"a286d2",0],
	"blossom":  ["efa3a6",.0037,.36,1.02,.91,"ffd1c2",8],
	"falls":    ["6aaca1",.0066,.41,.98,.89,"95f8d3",6],
	"night":    ["184353",.0057,.64,.72,.44,"7adab7",11],
	"hunt":     ["796746",.00187,.29,1.05,.94,"ace386",0],
	"comet":    ["5b4573",.0015,.08,.92,.83,"ffb0ac",0],
	"corona":   ["bb6c3a",.0021,.21,1.01,1.20,"ffb282",0],
	"twin":     ["a65432",.0017,.12,1.04,.98,"ffc174",0],
	"plasma":   ["18668a",.0026,.22,.85,.83,"81c6fa",11],
	"rift":     ["332655",.0021,.19,.76,.66,"ba88ff",11],
	"fog":      ["9bbbb8",.0114,.73,.94,.82,"caf3ff",0],
	"magma":    ["9d4426",.0060,.72,.98,.73,"ff8d51",10],
	"embers":   ["692f2d",.0085,.84,.84,.59,"ff8151",10],
	"arc":      ["3f4388",.0041,.37,.87,.75,"8a9fff",11],
	"induction":["0d626f",.0037,.32,.94,.76,"6af3ec",11]
}
var events: Array=[]
var watchers: Array[Camera3D]=[]
var veils: Dictionary={}
var in_air: Dictionary={}
# Slanting sunlight in the canyon must not wash out the lower landing.
const SHAFT_CANYON:=["ffc489",.00152,.09,1.008,1.028,"ffc288",0]
var sandstone:=false
var airways:=false
var at_sea:=false
var passages:Passages
var sea:=0.


func build(course: Course,water: float) -> void:
	sandstone=course.id==0
	airways=course.id in [1,3]
	at_sea=course.id in [7,12]
	sea=water
	events=zones(course)


static func zones(course: Course) -> Array:
	var key:String=Course.ALL_KEYS[course.track_id]
	var found: Array=Plan.EVENTS.get(key,[])
	if course.tour.is_empty() and course.id in [1,3]:
		found=[]
		for row:Array in Roads.passages(course):
			var a:Vector3=row[0]
			var b:Vector3=row[1]
			var name:="wisps" if row[3].is_empty() else ("squall" if course.id==1 else "tempest")
			found.append([name,(a+b)*.5,a.direction_to(b),a.distance_to(b)*.5+54.,0.,-1])
	return found


static func weight(event:Array,p:Vector3) -> float:
	var r:float=event[3]
	var offset:Vector3=p-event[1]
	var radial:=offset.length_squared()
	if radial>=r*r:return 0.
	var distance:=sqrt(radial)/r
	if event[0] in Roads.WEATHER:
		# Do not wet an adjacent return leg at the same progress.
		var transverse:=offset.slide(event[2])
		distance=maxf(distance,transverse.length()/(72. if event[0]=="tempest" else 58.))
	elif event.size()>7:
		# Use an ellipsoid on the selected deck. The axis follows the
		# climb, so an upper exit can stay sunny above the misty lower one.
		var local:=offset.slide(event[2])
		var height:float=event[7]
		var widths:=Vector3(height*1.72,height,height*1.72)
		distance=maxf(distance,(local/widths).length())
	return 1.-smoothstep(.38,1.,distance)


static func sea_weight(event: Array,p: Vector3,level: float) -> float:
	# Two roads can be within a single radius but on opposite sides of
	# the sea. Fade each candidate before choosing an atmosphere or sound.
	var depth:=p.y-level if event[0] in ["rays","sunbreak"] else level-p.y
	return weight(event,p)*smoothstep(3.,22.,depth)


func observe(stage: Node3D,cam: Camera3D,budget: float) -> void:
	if events.is_empty() or cam in watchers:return
	watchers.append(cam)
	if not stage.course.tour.is_empty():passages=stage.scenery.arcades
	cam.tree_exiting.connect(forget.bind(cam),CONNECT_ONE_SHOT)
	if not at_sea:cam.environment=stage.env.duplicate()
	in_air[cam]=false
	if stage.quality>0 and (cam.cull_mask & 30) in [2,4,8,16]:
		var veil:=Weather.new()
		stage.add_child(veil)
		veil.build(cam,stage.course.id,sea,stage.scenery.roofs,budget,stage.quality,true)
		veils[cam]=veil
	update(cam,stage.env,0.)


func forget(cam: Camera3D) -> void:
	watchers.erase(cam)
	if veils.has(cam):
		var veil: Weather=veils[cam]
		if is_instance_valid(veil): veil.queue_free()
		veils.erase(cam)
	in_air.erase(cam)


func advance(dt: float,base: Environment) -> void:
	for i in range(watchers.size()-1,-1,-1):
		var viewer:=watchers[i]
		if not is_instance_valid(viewer):
			watchers.remove_at(i)
		else:update(viewer,base,dt)


func update(cam: Camera3D,base: Environment,dt: float) -> void:
	var p:=cam.global_position
	var amount:=0.
	var key:=""
	var fog:=Color(0,0,0,0)
	var bounce:=Color(0,0,0,0)
	var terms:=Vector4.ZERO
	var total:=0.
	var other:=0.
	var layer:=0
	for event:Array in events:
		var strength:=sea_weight(event,p,sea) if at_sea else weight(event,p)
		if strength<=0.:continue
		var place:String=event[0]
		var state:Array=SHAFT_CANYON if sandstone and place=="rays" else AIR[place]
		# The decks can approach each other at the edge of two weather
		# volumes. Interpolate the actual colour, density and exposure
		# even in a slow pan back through that overlap.
		var influence:=strength*strength
		total+=influence
		var mist:=Color(state[0])
		var density:float=state[1]
		# The shafts and diffuse light can be warm without filling the open
		# ocean with gold. On the high bridges keep the cooler horizon behind
		# the return road. Weight each shaft independently in overlapping zones.
		if (airways or at_sea) and place in ["sunbreak","rays"]:
			if at_sea:
				var haze:=base.fog_light_color.lerp(Color("287486"),.62)
				mist=haze.lerp(mist,.12)
				density=.00152
			else:
				mist=base.fog_light_color.lerp(mist,.27)
				density=.00126
		fog+=mist*influence
		bounce+=Color(state[5])*influence
		terms+=Vector4(density,state[2],state[3],state[4])*influence
		if strength>amount:
			other=amount
			amount=strength
			key=place
			layer=state[6]
		else:
			other=maxf(other,strength)
	var view:=cam.environment
	if veils.has(cam):
		var veil:Weather=veils[cam]
		var gain:=(amount-other)*(.47 if key=="falls" else 1.)
		veil.local_weather(layer,gain,key)
		veil.advance(dt,dt<=0.)
	var shelter:=passages.cover(p) if passages!=null else Color(0,0,0,0)
	var shade:=shelter.a
	var active:=amount>.0001 or shade>.0001
	if not active and not in_air[cam]:return
	in_air[cam]=active
	amount*=1.-shade*.56
	# For marine views dive() has just restored the base at this depth.
	var source:=view if at_sea else base
	if total>0.:
		fog/=total
		bounce/=total
		terms/=total
	var opaque:=source.fog_sky_affect
	view.fog_light_color=source.fog_light_color.lerp(fog,amount)
	view.fog_density=lerpf(source.fog_density,terms.x,amount)
	view.fog_sky_affect=lerpf(opaque,terms.y,amount)
	view.ambient_light_color=source.ambient_light_color.lerp(bounce,.74*amount)
	view.background_energy_multiplier=source.background_energy_multiplier*lerpf(1.,terms.w,amount)
	view.tonemap_exposure=source.tonemap_exposure*lerpf(1.,terms.z,amount)
	if shade>.0001:
		# Keep the far end of a gallery clear of outdoor haze. Ambient
		# bounce is local to this camera, including both split layouts.
		shelter.a=1.
		view.ambient_light_color=view.ambient_light_color.lerp(shelter,.31*shade)
		view.fog_light_color=view.fog_light_color.lerp(shelter,.14*shade)
		view.fog_density*=1.-shade*.32
		view.tonemap_exposure*=1.+shade*.041
	if not at_sea:
		view.volumetric_fog_albedo=base.volumetric_fog_albedo.lerp(bounce,amount*.71)
		view.volumetric_fog_density=base.volumetric_fog_density+amount*maxf(0.,terms.x-.002)*.085
