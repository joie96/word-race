extends Node3D
## Separate reference frames for the nose corona, ion streamers and wake.
const PLASMA := preload("res://race/plasma.gdshader")
const COLORS := {
	"Neon Circuit":Color("8c10ff"), "Tidebreak":Color("306eff"),
	"Iron Fangs":Color("07f191"),
	"Cinder Crew":Color("ff8910"), "Sand Reapers":Color("ff830c")
}
var cap := MeshInstance3D.new()
var bolt := ImmediateMesh.new()
var plasma := ShaderMaterial.new()
var energy := Color.WHITE
var wake: Array[Transform3D] = []
var ages: Array[float] = []
var clock := 0.
var muzzle := -1.6
var tip := -2.6
var halo_origin := Vector3.ZERO
var flare: OmniLight3D
var last_flight := -1.
var last_pulse := 0.
const WAVE_LIFE := .395
var waves: Array[float] = []
var stream := MeshInstance3D.new()
var detail := false
var opponent := false
var ions := ShaderMaterial.new()
var wake_alpha := 0.
var footprint := Vector3(1.,2.,2.)
var fire := ShaderMaterial.new()
var crown := MeshInstance3D.new()


func build(team: String,nose: float,dimensions: Vector4,premium: bool,bounds: Vector3) -> void:
	footprint = bounds
	detail = premium
	energy = COLORS.get(team,Color("2478ff"))
	tip = -nose-dimensions.y
	halo_origin = Vector3(0,dimensions.x,tip)
	muzzle = tip+dimensions.z*.731
	var shape := SphereMesh.new()
	shape.radius = 1.
	shape.height = 2.
	shape.radial_segments = 48
	shape.rings = 24
	cap.mesh = shape
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plasma.shader = PLASMA
	plasma.set_shader_parameter("spectrum",energy)
	plasma.render_priority = 4
	cap.material_override = plasma
	cap.position = Vector3(0.,dimensions.x,muzzle)
	cap.scale = Vector3(dimensions.w,1.097,dimensions.z*.84)
	add_child(cap)
	var plane := QuadMesh.new()
	plane.size = Vector2(6.51,3.83)
	crown.mesh = plane
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crown.position = Vector3(0.,dimensions.x+.43,tip+.42)
	fire.shader = preload("res://world/fire.gdshader")
	fire.set_shader_parameter("hood",true)
	fire.set_shader_parameter("burst",1.)
	fire.render_priority = 4
	plane.material = fire
	crown.visible = false
	add_child(crown)
	add_child(stream)
	stream.mesh = bolt
	stream.top_level = true
	stream.transform = Transform3D.IDENTITY
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ions.shader = preload("res://race/ion.gdshader")
	ions.render_priority = 5
	stream.material_override = ions
	if detail:
		flare = OmniLight3D.new()
		flare.light_color = energy
		flare.position = halo_origin+Vector3.UP*.38
		flare.omni_range = 6.7
		flare.light_specular = .31
		add_child(flare)
	visible = false
	stream.visible = false


func ribbon(points: PackedVector3Array,axes: PackedVector3Array,colors: PackedColorArray,scale_w: float,profile := 0.) -> void:
	bolt.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in points.size():
		var v := axes[i]*scale_w
		bolt.surface_set_color(colors[i])
		bolt.surface_set_uv(Vector2(-1.,profile))
		bolt.surface_add_vertex(points[i]-v)
		bolt.surface_set_uv(Vector2(1.,profile))
		bolt.surface_add_vertex(points[i]+v)
	bolt.surface_end()


# A pair of contracting ellipses follows the body through both pitch
# and roll. The wake samples are stored in world space so the history
# does not rotate with the rest of the car.
func corona(body: Transform3D,amount: float,pulse: float) -> void:
	var count := 64 if detail else 32
	for j in (2 if detail else 1):
		var p := PackedVector3Array()
		var w := PackedVector3Array()
		var c := PackedColorArray()
		for i in count+1:
			var a := TAU*i/count
			var wave := sin(3.*a+clock*12.)*.031+.018*cos(7.*a-clock*18.)
			var radius := 1.+wave+.067*pulse-.18*j
			var dir := Vector3(cos(a),sin(a),0.)
			var centre := halo_origin+Vector3.BACK*(.214+.21*j+.13*sin(2.*a-clock*2.7))
			p.append(body*(centre+Vector3(1.645,1.197,0.)*dir*radius))
			w.append(body.basis*(dir*(.107+.038*wave)+Vector3.BACK*.14))
			var light := .59+.395*cos(a*3.+clock*6.7+j*3.)
			c.append(Color(energy.srgb_to_linear(),amount*light*(.63 if j==0 else .32)))
		ribbon(p,w,c,1.)


func lightning(body: Transform3D,road: Transform3D,amount: float) -> void:
	var tick := floorf(clock*27.)
	var lines := 4 if detail else 2
	var segments := 18 if detail else 11
	for j in lines:
		var outer := j<2
		var side := 1. if j%2==0 else -1.
		var p := PackedVector3Array()
		var w := PackedVector3Array()
		var c := PackedColorArray()
		var root := body*halo_origin
		var horizontal := body.basis.x*side
		var radial := (horizontal+body.basis.y*(.23 if outer else .89)).normalized()
		var depth := 6.73 if outer else 8.19
		var start := root+body.basis.z*.12+radial*(.71 if outer else .81)
		for i in segments+1:
			var u := float(i)/segments
			var wobble := float(j)*9.67+float(i)*7.57
			var noise := sin(tick*19.07+wobble)*cos(wobble*.51+tick*2.41)
			var ripple := .18*sin(12.1*u+clock*7.9+float(j))+.18*noise
			var outward := (1.-pow(1.-u,5.))*(1.68 if outer else .92)
			var along := body.basis.z.lerp(road.basis.z,.26+.61*smoothstep(.02,.73,u))
			var bow := road.basis.y*(3.74*u-1.6*u*(1.-u))
			var xyz := start+radial*(outward+ripple)+along*depth*u-bow
			xyz += body.basis.y*(.21*noise+.15*sin(u*6.8+clock*5.7))
			p.append(xyz)
			w.append((road.basis.x*.147+body.basis.y*.038)*(1.24-.62*u))
			var power := amount*minf(1.,.51+u*5.)*(1.-u*.98)
			c.append(Color(energy.srgb_to_linear(),power*(.86 if outer else .65)))
		ribbon(p,w,c,1.,5.)


# The attachment points rotate with the casting. A roll therefore braids
# the pair, a flip hands it to the trailing end at the half turn.
func stream_origin(road: Transform3D,car: Transform3D) -> Transform3D:
	var along := car.basis.z.dot(road.basis.z)
	var back := footprint.y if along>=0. else footprint.z
	var reach := (back-.279)*clampf(along*2.32,-1.,1.)
	return Transform3D(car.basis,car*Vector3(0.,.70,reach))


static func stream_power(seconds: float,long_jump: bool) -> float:
	# Propulsion burns for a fixed time even over a deep drop. The tail
	# decays a little later on the charged and automatic trajectories.
	var cutoff := 1.18 if long_jump else .938
	return smoothstep(0.,.068,seconds)*(1.-smoothstep(cutoff-.211,cutoff,seconds))


func trails(road: Transform3D) -> void:
	if wake.size()<2 or wake_alpha<.001: return
	# Expand across the path, independently of the rotating sockets. This
	# keeps each flame visible while the wheels are pointing at the camera.
	var broadside := road.basis.x+road.basis.y*.072
	for side in [-1,1]:
		var p := PackedVector3Array()
		var w := PackedVector3Array()
		var col := PackedColorArray()
		for i in wake.size():
			var m := wake[i]
			var t := clampf(1.-(clock-ages[i])/.39,0.,1.)
			p.append(m.origin+m.basis.x*(footprint.x*.681*side))
			w.append(broadside*(.316*t+.149))
			col.append(Color(1.,1.,1.,t*wake_alpha))
		ribbon(p,w,col,1.,1.)


var landing_weight := 1.


func shock(m: Transform3D,t: float,on_ground := false) -> void:
	var p := PackedVector3Array()
	var w := PackedVector3Array()
	var c := PackedColorArray()
	var size_factor := .694 if opponent and on_ground else 1.
	var center := m*Vector3(0,.183,(.64+t*t*5.2)*size_factor)
	if on_ground: size_factor *= .98+.21*landing_weight
	var cross := m.basis.z
	var side := m.basis.x
	var tint := energy.srgb_to_linear().lerp(Color(.72,.86,1.),.084 if on_ground else .011)
	var alpha := (1.-smoothstep(.16,.97,t))*.96 if on_ground else 1.-smoothstep(.21,.981,t)
	alpha *= .96 if detail else .59
	if opponent and on_ground: alpha *= .39*(1.-smoothstep(.18,.84,t))
	if not on_ground:
		# The outer halo closes in towards the nose while separate jets
		# fly out. Its plane stays steady through the wheel rotation.
		alpha *= smoothstep(.0,.123,t)*(.279+.461*sin(PI*t))
		if opponent: alpha *= .69
		var sky := Vector3.UP
		side = side.slide(sky).normalized()
		if side.length_squared()<.1: side = Vector3.RIGHT
		var aft := side.cross(sky)
		cross = (aft-sky*(.414-.079*t)).normalized()
		center = global_transform*halo_origin+(sky*(2.29-.76*t)-aft*.69)
	var segments := 192 if on_ground else 72
	for j in segments+1:
		var angle := j*TAU/segments
		var dir := side*cos(angle)+cross*sin(angle)
		if on_ground:
			# Widen the outer lip in short tongues as the rear tyres bite.
			var tooth := .5+.5*cos(angle*24.)
			var edge := pow(tooth,4.)*(.36+.13*cos(angle*5.))
			var radius := 1.28+3.99*(1.-pow(1.-t,2.4))+.053*sin(7.*angle+19.*t)
			var radial := dir+m.basis.z*(sin(angle)*.34)
			p.append(center+radial*(radius+edge*.49)*size_factor)
			w.append(radial*(.29+edge*.53+.32*t)*size_factor)
		else:
			var front := 5.27-1.933*pow(t,1.31)
			p.append(center+dir*(front+.042*sin(angle*11.+t*13.)))
			w.append(dir*(1.96-.95*t))
		var fade := 1. if on_ground else 1.-.887*smoothstep(.57,.99,sin(angle))
		c.append(Color(tint,alpha*fade))
	ribbon(p,w,c,1.,2. if on_ground else 3.)
	if on_ground and detail and not opponent:
		# A second thinner compression front overtakes the tyre flash.
		for i in p.size():
			p[i] = center+(p[i]-center)*(.81+.38*t)
			c[i] = Color(Color.WHITE,alpha*.67*(1.-t))
		ribbon(p,w,c,.34,2.)
	if not detail: return
	# All the sparks share one draw call.
	bolt.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 17:
		var angle := k*2.399963
		var dir := side*cos(angle)+cross*sin(angle)
		var radius := 1.17+t*(7.8+3.1*cos(float(k)*4.7)) if on_ground else 2.92+t*(7.11+1.21*cos(float(k)*4.7))
		var axis := dir.cross(m.basis.y if on_ground else Vector3.UP)
		if on_ground: dir += m.basis.y*(.41+.38*sin(float(k)*.76))*(1.-t)
		else: dir += m.basis.z*(.21+.53*sin(float(k)*.73))
		var spark := center+dir*radius*size_factor
		for i: int in [0,-1,1,1,-1,2]:
			var vertex := spark+axis*i*(.095 if on_ground else .142)
			var x := float(i)
			var colour := Color(tint,alpha if on_ground else alpha*(1.-smoothstep(.19,.62,t)))
			if i==0:
				vertex = spark-dir*(.77 if on_ground else 1.343)
				colour.a = 0.
			elif i==2:
				vertex = spark+dir*.18
				colour = Color(Color.WHITE,colour.a*(.67 if on_ground else .19))
				x = 0.
			bolt.surface_set_color(colour)
			bolt.surface_set_uv(Vector2(x,0. if on_ground else 4.))
			bolt.surface_add_vertex(vertex)
	bolt.surface_end()


# Amber streamers hug the nose and split at the front wheels. These are
# attached to the sprung body rather than the flight-path trail.
func combustion(body: Transform3D,strength: float) -> void:
	for j in (4 if detail else 2):
		var side := 1. if j%2==0 else -1.
		var arc := PackedVector3Array()
		var width := PackedVector3Array()
		var color := PackedColorArray()
		var freq := clock*9.+j*3.4
		for i in 19:
			var u := i/18.
			var jitter := .067*sin(i*7.31+floorf(clock*27.3)+j)
			var radius := 1.32+u*.36+.17*sin(freq+u*5.)+jitter
			var x := radius*side*(.4+.68*sin(u*2.52))
			var y := 1.52-1.11*u+.12*sin(7.*u+freq)+jitter
			if j>=2: y -= .32+.22*sin(u*5.2+freq)
			arc.append(body*Vector3(x,maxf(.16,y),muzzle-.75+u*3.97))
			width.append((body.basis.y*.19+body.basis.x*side*(u*.14-.08))*(1.15-.58*u))
			color.append(Color(1.,.112+.6*pow(sin(u*5.4-freq),4.),.01,strength*(1.-smoothstep(.75,1.,u))))
		ribbon(arc,width,color,1.)


func advance(dt: float,road: Transform3D,phase: float,pulse: float,landed: float,long_jump: bool,surge := 0.,duration := 2.) -> void:
	if phase<0 and last_flight<0 and not visible and surge<=0.: return
	clock += dt
	var active := phase>=0.
	if active and (last_flight<0. or phase<last_flight-.01):
		wake.clear()
		ages.clear()
		waves.clear()
	if pulse>last_pulse: waves.append(clock)
	if last_flight>=0 and not active:
		waves.clear()
		wake.clear()
		ages.clear()
	last_flight = phase
	last_pulse = pulse
	while ages and clock-ages[0]>.39:
		ages.pop_front()
		wake.pop_front()
	while waves and clock-waves[0]>WAVE_LIFE: waves.pop_front()
	wake_alpha = stream_power(phase*duration,long_jump) if active else 0.
	if not detail: wake_alpha *= .776
	if opponent: wake_alpha *= .454
	if wake_alpha>.0 and (ages.is_empty() or clock-ages[-1]>.012):
		var emitter := stream_origin(road,global_transform)
		# Don't bridge discontinuities when a vehicle is placed further
		# along a jump. Leave clearance for the socket to swing on flips.
		if not wake.is_empty():
			var reach := 5.4+184.*(clock-float(ages[-1]))
			if emitter.origin.distance_squared_to(wake[-1].origin)>reach*reach:
				wake.clear()
				ages.clear()
		wake.append(emitter)
		ages.append(clock)
	var hot := smoothstep(.0,.68,surge)*(1.-smoothstep(24.71,25.,surge)) if not active else 0.
	visible = active or not wake.is_empty() or landed>.005 or hot>.0
	crown.visible = hot>.0
	stream.visible = visible
	cap.visible = active
	bolt.clear_surfaces()
	if not visible: return
	ions.set_shader_parameter("age",clock)
	var intensity := smoothstep(.0,.063,phase)*(1.-smoothstep(.851,.988,phase)) if active else 0.
	if not long_jump: intensity *= .91
	# Staggered take-offs can put several opposing coronas over the
	# landing. Keep the driver's own arc and the landing visible.
	if opponent: intensity *= .438
	if flare:
		flare.light_color = energy if active else Color("ff6416")
		flare.light_energy = (1.84+pulse*4.5)*intensity+hot*2.59+landing_weight*4.8*smoothstep(.18,.34,landed)
	if hot>.0:
		fire.set_shader_parameter("age",clock)
		fire.set_shader_parameter("charge",hot*(.84 if detail else .54)*(.89+.11*sin(clock*34.)))
		combustion(global_transform,hot)
	if active:
		plasma.set_shader_parameter("force",intensity)
		plasma.set_shader_parameter("age",clock)
		plasma.set_shader_parameter("pulse",pulse)
		if intensity>.005:
			corona(global_transform,intensity,pulse)
			lightning(global_transform,road,intensity)
		for start in waves: shock(road,(clock-start)/WAVE_LIFE)
	elif landed>0.:
		shock(road,1.-landed/.34,true)
	trails(road)
