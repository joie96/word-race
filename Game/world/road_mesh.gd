extends Node3D
## Extrude a banked, textured roadway. Render chunks independently so an
## overpass two kilometres away doesn't keep the entire road in the draw list.
const Course = preload("res://race/course.gd")
const Field = preload("res://world/radiance.gd")
const SURFACE = preload("res://world/ribbon.gdshader")
const GLASS = preload("res://world/glazed.gdshader")
const GUARD = preload("res://world/guard.gdshader")
const FIELDS = preload("res://assets/data/fields.png")
const FRACTURE = preload("res://assets/data/fracture.png")
const WEAR = preload("res://assets/data/polymer.png")
# Cloud apertures along the two sky circuits. The radius is horizontal
# at each end. Use these same axes to mask glass behind the vapour.
const STORMS := {
	1:[[Vector3(-574.,53.,-245.),Vector3(-655.,46.,-30.),Vector2(29.,26.5),[17.,59.,102.,146.,191.]]],
	3:[[Vector3(-572.,-73.,338.),Vector3(-219.,-73.,426.),Vector2(42.,32.),[54.,97.,140.,184.,227.,274.,314.]],
		[Vector3(-371.,-26.,696.),Vector3(-461.,-27.,671.),Vector2(31.,26.),[]]]
}
const DistrictPlan=preload("res://world/district_plan.gd")
const WEATHER := {"squall":[1,0],"tempest":[3,0],"wisps":[3,1]}


# Keep the signed distance field intact and rotate it onto its new straight.
# Both the glass mask and the volumetric renderer must use the same poses.
static func passages(c: Course) -> Array:
	if not STORMS.has(c.id):return []
	var list: Array=[]
	if c.tour.is_empty():
		for n in STORMS[c.id].size():
			list.append(STORMS[c.id][n]+[c.id,n])
	else:
		for zone: Array in DistrictPlan.EVENTS.get(Course.ALL_KEYS[c.track_id],[]):
			if not WEATHER.has(zone[0]):continue
			var source:Array=WEATHER[zone[0]]
			var template:Array=STORMS[source[0]][source[1]]
			var centre:Vector3=zone[1]
			var axis:Vector3=zone[2]
			var stretch:=float(zone[6]) if zone.size()>6 else 1.
			var half:Vector3=axis.normalized()*(template[0] as Vector3).distance_to(template[1])*.5*stretch
			var sparks: Array=[]
			for metre in template[3]:sparks.append(float(metre)*stretch)
			list.append([centre-half,centre+half,template[2],sparks,source[0],source[1]])
	assert(list.size()<=2)
	return list


const APRON := 18.4  # Also checked against scenery in Art/clearance.py.
const STYLE := [0,1,2,1,2,5,6,3,5,5,5,5,3,5,6]
const RESIN := ["434651","293f66","103797","2d4d69","172772","555b67","684337","577894","656859","52698d","464653","594537","617d86","5975a1","786344"]
const STRIPE := ["0ed3c9","ffd832","f4f213","ffa936","ffe415","f68430","ee9521","62c9ff","febe31","fc751e","fa791a","f29b28","57e5d1","ff7617","f59c25"]
const RAIL := ["3378ff","42ceff","ffe724","53d2ff","ffe200","a1d7fe","ffd646","00eaff","ffb546","77d8ee","ff7020","ff932e","00e9ff","7ce3fb","98ef78"]
# Offsets from the inside edge in metres, height, bevel normals and light mask.
const PROFILE := [
	Vector4(0.,-.13,-1.,.04),Vector4(.015,.16,-1.,.06),Vector4(.08,.207,-.77,.62),
	Vector4(.065,.245,-1.,0.),Vector4(.065,.486,-1.,0.),Vector4(.017,.512,-.76,-.62),
	Vector4(.017,.637,-1.,0.),Vector4(.055,.719,-.72,.69),Vector4(.146,Course.GUARD_HEIGHT,-.17,.98),
	Vector4(.57,Course.GUARD_HEIGHT,.12,.99),Vector4(.688,.687,.83,.57),Vector4(.715,.554,.998,.08),
	Vector4(.715,-.53,1.,0.),Vector4(.503,-.764,.7,-.71),Vector4(.39,-.818,.96,-.24),
	Vector4(.39,-1.061,.96,-.23),Vector4(.109,-1.25,.25,-.97),Vector4(-.44,-1.25,0.,-1.)
]
# Low skirting under the open truss of the refinery bend.
const SILL := [
	Vector4(0.,-.13,-1.,.04),Vector4(.015,.081,-1.,.13),
	Vector4(.103,Course.SILL_HEIGHT,-.41,.94),Vector4(.606,Course.SILL_HEIGHT,.06,.99),
	Vector4(.702,.041,.72,.72),Vector4(.714,-.47,.997,.08),
	Vector4(.39,-.93,.89,-.42),Vector4(.2,-1.23,.11,-.99),
	Vector4(-.44,-1.25,0.,-1.)
]
var refinery := false
var surface := ShaderMaterial.new()
var glass: ShaderMaterial
var rail := ShaderMaterial.new()
var time := 0.
var total_triangles := 0
var contact_points := PackedVector4Array()
var contact_axles := PackedVector4Array()
var contact_normals := PackedVector4Array()
var contact_wheels := PackedVector4Array()
var contact_widths := PackedVector2Array()
var pavement := PackedVector3Array()

class Buffer:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var tangent := PackedFloat32Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var index := PackedInt32Array()
	var profiles: Array[Vector4i] = []

	func point(p: Vector3,normal: Vector3,t: Vector3,coords: Vector2,second: Vector2,color: Color) -> void:
		v.append(p)
		n.append(normal)
		tangent.append(t.x)
		tangent.append(t.y)
		tangent.append(t.z)
		tangent.append(1.)
		uv.append(coords)
		uv2.append(second)
		col.append(color)

	func strip(origin: int,columns: int,rows: int,invert := false) -> void:
		if columns==18 and rows>2: profiles.append(Vector4i(index.size(),origin,rows,int(invert)))
		for i in range(rows-1):
			for j in range(columns-1):
				var a := origin+i*columns+j
				var b := a+1
				var d := a+columns
				var c := d+1
				if invert: index.append_array(PackedInt32Array([a,b,d,b,c,d]))
				else: index.append_array(PackedInt32Array([a,d,b,b,d,c]))

	# Additional index buffers only simplify the little rail bevels. Every
	# longitudinal sample, lamp, end cap, expansion joint and tyre triangle
	# is retained. At each chunk boundary both resolutions use the exact
	# same vertices to avoid any visible holes in a changing bank.
	func rail_indices(keep: PackedInt32Array) -> PackedInt32Array:
		var result := PackedInt32Array()
		var cursor := 0
		for entry: Vector4i in profiles:
			result.append_array(index.slice(cursor,entry.x))
			for row in entry.z-1:
				var origin := entry.y+row*18
				for col in keep.size()-1:
					var a := origin+keep[col]
					var b := origin+keep[col+1]
					var d := a+18
					var c := b+18
					if entry.w: result.append_array(PackedInt32Array([a,b,d,b,c,d]))
					else: result.append_array(PackedInt32Array([a,d,b,b,d,c]))
					# Restore all points at the two ends of the strip.
					if b==a+1: continue
					if row==0 or row==entry.z-2:
						result.resize(result.size()-6)
						var split_top := row==0
						var first := a if split_top else d
						var last := b if split_top else c
						var tip := d if split_top else b
						for k in range(first,last):
							var reverse := bool(entry.w)==split_top
							if reverse: result.append_array(PackedInt32Array([k,k+1,tip]))
							else: result.append_array(PackedInt32Array([k,tip,k+1]))
						if split_top:
							if entry.w: result.append_array(PackedInt32Array([b,c,d]))
							else: result.append_array(PackedInt32Array([b,d,c]))
						else:
							if entry.w: result.append_array(PackedInt32Array([a,b,d]))
							else: result.append_array(PackedInt32Array([a,d,b]))
			cursor = entry.x+(entry.z-1)*17*6
		result.append_array(index.slice(cursor))
		return result

	func apply(mesh: ArrayMesh,mat: Material) -> void:
		if v.is_empty(): return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TANGENT] = tangent
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_COLOR] = col
		arrays[Mesh.ARRAY_INDEX] = index
		var lods := {}
		if not profiles.is_empty():
			lods[.084] = rail_indices(PackedInt32Array([0,1,3,4,6,7,8,9,10,11,12,14,15,16,17]))
			lods[.221] = rail_indices(PackedInt32Array([0,1,4,6,8,9,11,12,14,16,17]))
			lods[.504] = rail_indices(PackedInt32Array([0,6,8,9,11,12,16,17]))
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
		mesh.surface_set_material(mesh.get_surface_count()-1,mat)


func material(shader: Shader,id: int,rows: Array=[]) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("wear",WEAR)
	mat.set_shader_parameter("style",STYLE[id])
	mat.set_shader_parameter("sector",id)
	mat.set_shader_parameter("resin",Color(RESIN[id]))
	mat.set_shader_parameter("lamp",Color(RAIL[id]))
	if shader==GLASS and not rows.is_empty():
		var entry := PackedVector4Array()
		var axis := PackedVector4Array()
		entry.resize(2)
		axis.resize(2)
		for i in rows.size():
			var p: Vector3 = rows[i][0]
			var delta: Vector3 = rows[i][1]-p
			var radius: Vector2 = rows[i][2]
			entry[i] = Vector4(p.x,p.y,p.z,radius.x)
			axis[i] = Vector4(delta.x,delta.y,delta.z,radius.y)
		mat.set_shader_parameter("gallery_count",rows.size())
		mat.set_shader_parameter("gallery_entry",entry)
		mat.set_shader_parameter("gallery_span",axis)
	if shader!=GUARD:
		mat.set_shader_parameter("fields",FIELDS)
		if id in [2,9,10,13]: mat.set_shader_parameter("frost_lines",FRACTURE)
		mat.set_shader_parameter("stripe",Color(STRIPE[id]))
		mat.set_shader_parameter("wetness",.77 if id in [5,6,7,9,12,13,14] else .26)
	return mat


func build(c: Course,quality: int) -> void:
	contact_points.resize(6)
	contact_axles.resize(6)
	contact_normals.resize(6)
	contact_wheels.resize(6)
	contact_widths.resize(6)
	refinery = c.id==5
	surface = material(SURFACE,c.id)
	if c.frost:
		# Signed distances are physics data. Do not let a texture quality
		# setting or lossy import change the positions of the boundaries.
		var ice := Image.create_from_data(c.frost.width,c.frost.height,false,Image.FORMAT_R8,c.frost.bytes)
		ice.generate_mipmaps()
		surface.set_shader_parameter("ice_pools",ImageTexture.create_from_image(ice))
		surface.set_shader_parameter("ice_scale",1./c.frost.span)
	rail = material(GUARD,c.id)
	if quality>0: glass = material(GLASS,c.id,passages(c))
	for mat: ShaderMaterial in [surface,glass]:
		if mat: mat.set_shader_parameter("grid_line",Vector2(c.length_m,c.roads[c.last].rate))
	for r in c.roads:
		if r.height: continue
		# Band boundaries are shared mesh rows so a change in compound cannot
		# leave a crack, even on a steeply banked or inverted track.
		var line := junctions(c,r)
		# The flight graph specifies the contact point. At a free edge
		# the illuminated lip begins a little before that point. Where a
		# continuous lower road already exists we keep its original deck.
		var landing := not r.entries.is_empty()
		for link in r.entries:
			if not c.roads[link].height: landing = false
		var start := 0
		for k in r.paving.size():
			var kind := int(r.paving[k][1])
			var stop := r.count-1
			if k+1<r.paving.size(): stop = roundi((r.count-1)*float(r.paving[k+1][0])/r.length)
			var n := maxi(1,ceili(r.length*(stop-start)/(r.count-1.)/166.))
			for j in n:
				var first := start+roundi(j*(stop-start)/float(n))
				var last := start+roundi((j+1)*(stop-start)/float(n))
				if last<=first: continue
				var glaze := glass and c.id not in [9,13] and (c.id not in [6,14] or kind!=2 or c.id==6 and r.wall) and (not r.wall or c.id in [2,6]) and (kind in [1,2,3] or (c.id in [2,4,8,11] and kind==8) or (c.id==0 and kind==0))
				chunk(r,first,last,glaze,kind,line,landing and not first)
			start = stop
	for pair in c.splices:
		splice(c.roads[int(pair[0])],int(pair[1]),c.roads[int(pair[2])],int(pair[3]),int(pair[4]))
	c.running_surface = TriangleMesh.new()
	var built := c.running_surface.create_from_faces(pavement)
	pavement.clear()
	if not built:
		push_error("Could not assemble the road surface for "+Course.KEYS[c.id])
		c.running_surface = null


# Preserve the triangle diagonals across compound changes and steep banks.
# Only the top faces receive tyres. Do not include rails, lamps or trestles.
func add_pavement(sheet: Buffer,origin: Vector3) -> void:
	var offset := pavement.size()
	pavement.resize(offset+sheet.index.size())
	for i in sheet.index.size():
		pavement[offset+i] = origin+sheet.v[sheet.index[i]]


# The flat route and the wall fan apart before the barriers rise.
# Use the two actual edge rows to keep this strip closed at both seams.
func splice(lower: Course.Road, first: int, upper: Course.Road, second: int, rows: int) -> void:
	var sheet := Buffer.new()
	var backing := Buffer.new()
	var origin := lower.frames[first+rows/2].origin
	for k in rows:
		var i := first+k
		var j := second+k
		var a := lower.frames[i]
		var b := upper.frames[j]
		var w := lower.widths[i]-lower.trim[i].y
		var h := upper.widths[j]-upper.trim[j].x
		a=lower.joint(a.translated_local(Vector3.RIGHT*w),i,w)
		b=upper.joint(b.translated_local(Vector3.LEFT*h),j,-h)
		var left := a.origin-origin
		var right := b.origin-origin
		var y := lerpf(lower.start,lower.end,i/(lower.count-1.))
		var white := Color(0.,0.,1.,0.)
		sheet.point(left+a.basis.y*lower.bias[i],a.basis.y,a.basis.x,
			Vector2(w,y),Vector2.ZERO,white)
		sheet.point(right+b.basis.y*upper.bias[j],b.basis.y,b.basis.x,
			Vector2(w+left.distance_to(right),y),Vector2.ZERO,white)
		backing.point(left-a.basis.y*1.14,-a.basis.y,a.basis.x,Vector2(-1.12,y),Vector2.ZERO,Color.BLACK)
		backing.point(right-b.basis.y*1.14,-b.basis.y,b.basis.x,Vector2(-1.12,y),Vector2.ZERO,Color.BLACK)
	sheet.strip(0,2,rows)
	backing.strip(0,2,rows,true)
	var mesh := ArrayMesh.new()
	add_pavement(sheet,origin)
	sheet.apply(mesh,surface)
	backing.apply(mesh,rail)
	total_triangles += (rows-1)*4
	var obj := MeshInstance3D.new()
	obj.name = "Expansion_%d_%d"%[lower.id,upper.id]
	obj.position = origin
	obj.mesh = mesh
	obj.set_instance_shader_parameter("photo_line",Field.interval(lower))
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(obj)


func advance(dt: float) -> void:
	time += dt
	surface.set_shader_parameter("time",time)
	if glass: glass.set_shader_parameter("time",time)
	rail.set_shader_parameter("time",time)


func contacts(drivers: Array,pads: ShaderMaterial = null,private_grid := false) -> void:
	# All six footprints in world space. They follow the camber and stay
	# on top of transparent bends without a coplanar shadow quad.
	var count := 0
	var footprints := Vector4i.ZERO if private_grid else -Vector4i.ONE
	for racer in drivers:
		if not racer.rig.visible or racer.missed_time>0.: continue
		var foot: Transform3D = racer.rig.transform
		if racer.flight>=0.:
			if (1.-racer.flight)*racer.air_time>.18: continue
			var end: Transform3D = racer.jump.surface.sample(racer.jump.contact) if racer.jump.active else racer.road().frames[-1]
			var point: Vector3 = racer.pose().origin
			var height := maxf(0.,(point-end.origin).dot(end.basis.y))
			foot = Transform3D(end.basis, point-end.basis.y*height*.902)
		elif racer.crest.active:
			# The tyre marks lose contrast as a car lifts. Keep the
			# shadow parallel to the street during a mid-air roll.
			foot = racer.pose()
			foot.basis *= Basis(Vector3.UP,-racer.yaw)
		elif racer.landed>.27:
			foot = racer.pose()
		var centre := foot.origin
		var axle := foot.basis.x
		var up := foot.basis.y
		var dims: Vector3 = racer.rig.footprint
		contact_points[count] = Vector4(centre.x,centre.y,centre.z,dims.x)
		contact_axles[count] = Vector4(axle.x,axle.y,axle.z,dims.y)
		contact_normals[count] = Vector4(up.x,up.y,up.z,dims.z)
		var id: int = racer.model
		var tire: Vector4 = racer.rig.TYRES[id]
		contact_wheels[count] = Vector4(tire.x,tire.y,racer.rig.FRONT_AXLE[id],racer.rig.REAR_AXLE[id])
		contact_widths[count] = Vector2(tire.z,tire.w)
		if private_grid: footprints[racer.slot]=count+1
		count += 1
	var show_boxes: float = 1.-smoothstep(.51,1.22,drivers[0].race_time) if drivers.size()>1 and not private_grid else 0.
	for mat: ShaderMaterial in [surface,glass,pads]:
		if not mat: continue
		if mat!=pads: mat.set_shader_parameter("grid_power",show_boxes)
		mat.set_shader_parameter("contact_count",count)
		if private_grid: mat.set_shader_parameter("contact_by_seat",footprints)
		mat.set_shader_parameter("positions",contact_points)
		mat.set_shader_parameter("axles",contact_axles)
		mat.set_shader_parameter("normals",contact_normals)
		mat.set_shader_parameter("wheel_centers",contact_wheels)
		mat.set_shader_parameter("widths",contact_widths)


# A merge can have two independent UV fields. Ease lane markings out on
# the common asphalt, including a few metres beyond the actual intersection.
func junctions(c: Course,r: Course.Road) -> PackedFloat32Array:
	var line := PackedFloat32Array()
	line.resize(r.count)
	for i in r.count:
		line[i] = 1.-minf(r.rails[i].x,r.rails[i].y)
	if r.entries.size()>1:
		var links := 0
		for k in r.entries:
			if not c.roads[k].height: links += 1
		if links>1: line[0] = 1.
	if r.action=="fork": line[-1] = 1.
	var delta := r.length/(r.count-1.)/12.
	for i in range(1,r.count): line[i] = maxf(line[i],line[i-1]-delta)
	for i in range(r.count-2,-1,-1): line[i] = maxf(line[i],line[i+1]-delta)
	return line


func cap(framing: Buffer, frame: Transform3D, centre: Vector3, width: float, landing: bool) -> void:
	# Bevels, an illuminated leading edge and the end face of each rail
	# are part of the existing guard surface. No extra light objects.
	var offset := framing.v.size()
	var side := 1. if landing else -1.
	var x := frame.basis.x
	var n := frame.basis.z*side
	var up := frame.basis.y
	var p := frame.origin-centre
	var profile := [Vector2(-1.14,0.),Vector2(-.974,.21),Vector2(-.16,.21),
		Vector2(.0,.13),Vector2(.035,0.),Vector2(.035,-.98),Vector2(-.003,-1.12)]
	for k in profile.size():
		var row: Vector2 = profile[k]
		var d: Vector2 = profile[mini(profile.size()-1,k+1)]-profile[maxi(0,k-1)]
		var face := (n*d.x-up*d.y).normalized()
		for col in [-1,1]:
			var u: float = col*width
			framing.point(p+x*u+up*row.x+n*row.y,face,x,Vector2(row.x,u),
				Vector2(row.y,u/width),Color(1.,1.,1. if landing else 0.,1.))
	framing.strip(offset,2,profile.size(),not landing)
	for s: float in [-1.,1.]:
		offset = framing.v.size()
		for row: Vector2 in [Vector2(-1.22,.095),Vector2(.0,.016),Vector2(.68,.079),Vector2(.751,.144)]:
			for u: float in [width+row.y,width+.57]:
				framing.point(p+x*u*s+up*row.x,n,x,Vector2(row.x,u),Vector2(0.,1.),Color(1.,1.,0.,1.))
		framing.strip(offset,2,4,side*s<0.)


func strut(b: Buffer,a: Vector3,d: Vector3,up: Vector3,r: float,y: float) -> void:
	var axis := (d-a).normalized()
	var x := axis.cross(up).normalized()
	var z := axis.cross(x)
	var offset := b.v.size()
	for p in [a-axis*.024,d+axis*.024]:
		for i in 7:
			var theta := i*TAU/6.
			var n := cos(theta)*x+sin(theta)*z
			b.point(p+n*r,n,axis,Vector2(.6,y+(p-a).length()),Vector2.ZERO,Color(1.,0.,1.))
	b.strip(offset,7,2)


func trellis(b: Buffer,r: Course.Road,first: int,last: int,middle: Vector3,side: float) -> void:
	var i := first
	while i<last:
		var j := mini(i+3,last)
		var start := r.frames[i]
		var end := r.frames[j]
		var p := start.origin-middle+start.basis.x*side*(r.widths[i]+.23)
		var q := end.origin-middle+end.basis.x*side*(r.widths[j]+.23)
		var a := p+start.basis.y*.862
		var d := q+end.basis.y*.862
		var y := lerpf(r.start,r.end,i/(r.count-1.))
		var normal := start.basis.x
		strut(b,a,d,normal,.085,y)
		strut(b,p,a,normal,.093,y)
		strut(b,a,(p+q)*.5,normal,.061,y)
		strut(b,(p+q)*.5,d,normal,.061,y)
		if j==last: strut(b,q,d,normal,.093,y)
		i = j


func chunk(r: Course.Road,first: int,last: int,glaze: bool,compound: int,line: PackedFloat32Array,landing: bool) -> void:
	var road := Buffer.new()
	var framing := Buffer.new()
	var start := -1 if landing else first
	var rows := last-start+1
	const BANK_SEGMENTS := 25
	var columns := 11
	if r.wall: columns += BANK_SEGMENTS
	var middle := r.frames[(first+last)/2].origin
	var row_step := r.length/(r.count-1)
	var frozen := r.ice.y>0. and first*row_step<r.ice.y and last*row_step>r.ice.x
	for row in range(start,last+1):
		var i := maxi(0,row)
		var m := r.frames[i]
		if row<0: m.origin += m.basis.z*APRON
		var w := r.widths[i]
		var lift := r.lifts[i]
		var h := r.bias[i]
		var inset := r.trim[i] if not r.trim.is_empty() else Vector2.ZERO
		var left := -w+inset.x+minf(0.,lift)*Course.WALL_TRAVEL
		var right := w-inset.y+maxf(0.,lift)*Course.WALL_TRAVEL
		var lo := -w+inset.x-minf(0.,lift)*Course.WALL_BASE
		var hi := w-inset.y-maxf(0.,lift)*Course.WALL_BASE
		var y := lerpf(r.start,r.end,i/(r.count-1.))
		if row<0: y -= APRON*r.rate
		var signal_value := -r.ramp[i] if r.automatic else r.ramp[i]
		# Encode per-road materials outside the ordinary [-1,1] ramp
		# interval. Keep the entire triangle in its own band, even
		# where the markings fade. No coplanar decals or extra draws.
		if r.adhesion>1. and r.action=="ramp":
			signal_value -= 12.
		elif r.adhesion>1.:
			assert(signal_value==0. and not frozen)
			var along := row_step*i
			signal_value = -8.-smoothstep(1.,9.,minf(along,r.length-along))
		elif r.induction>0.:
			signal_value -= 4.
		if frozen:
			# Ramp progress stays in [-1,1]. Keep the ice coordinates of
			# every triangle, including its dry half, on the same side of 2.
			assert(signal_value==0.)
			signal_value = 2.+r.frost_v(row_step*i)
		for j in columns:
			var x: float
			if r.wall<0 and j<BANK_SEGMENTS: x = lerpf(left,lo,float(j)/BANK_SEGMENTS)
			elif r.wall>0 and j>10: x = lerpf(hi,right,float(j-10)/BANK_SEGMENTS)
			else: x = lerpf(lo,hi,(j-(BANK_SEGMENTS if r.wall<0 else 0))/10.)
			var t := Course.Road.section(m,x,w,lift)
			if not r.apron.is_empty(): t = r.joint(t,i,x)
			var rail_mask := r.rails[i].x if x<0 else r.rails[i].y
			road.point(t.origin-middle+t.basis.y*h,t.basis.y,t.basis.x,Vector2(x,y),
				Vector2(minf(x-left,right-x),signal_value),Color(rail_mask,clampf(1.-t.basis.y.y,0.,1.),line[i],compound/10.))
			if not glaze:
				framing.point(t.origin-middle-t.basis.y*1.14,-t.basis.y,t.basis.x,
					Vector2(-1.12,y),Vector2.ZERO,Color.BLACK)
	road.strip(0,columns,rows)
	if not glaze: framing.strip(0,columns,rows,true)
	var open := refinery and r.id==2 and compound==2
	var profile := SILL if open else PROFILE
	for side in [-1,1]:
		var origin := framing.v.size()
		for row in range(start,last+1):
			var i := maxi(0,row)
			var lift := r.lifts[i]
			var x: float = r.widths[i]*side
			if not r.trim.is_empty(): x += r.trim[i].x if side<0 else -r.trim[i].y
			if side*lift>0.: x += Course.WALL_TRAVEL*lift
			var t := Course.Road.section(r.frames[i],x,r.widths[i],lift)
			if not r.apron.is_empty(): t = r.joint(t,i,x)
			var y := lerpf(r.start,r.end,i/(r.count-1.))
			if row<0:
				t.origin += r.frames[i].basis.z*APRON
				y -= APRON*r.rate
			var fade := r.rails[i].x if side<0 else r.rails[i].y
			var local := t.basis.x*float(side)
			for p: Vector4 in profile:
				var point := t.origin-middle + local*p.x+t.basis.y*(p.y-Course.GUARD_DROP*(1.-fade))
				var normal := (local*p.z+t.basis.y*p.w).normalized()
				framing.point(point,normal,-t.basis.z,Vector2(p.y,y),Vector2.ZERO,Color(fade,0.,1. if open or (not refinery and r.id==6) else 0.,1.))
		framing.strip(origin,profile.size(),rows,side<0)
		if open: trellis(framing,r,first,last,middle,side)
	if landing:
		cap(framing,r.frames[0].translated_local(Vector3.BACK*APRON),middle,r.widths[0],true)
	if last==r.count-1 and r.action=="ramp":
		cap(framing,r.frames[-1],middle,r.widths[-1],false)
	var mesh := ArrayMesh.new()
	add_pavement(road,middle)
	road.apply(mesh,glass if glaze else surface)
	framing.apply(mesh,rail)
	total_triangles += (road.index.size()+framing.index.size())/3
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.set_instance_shader_parameter("photo_line",Field.interval(r))
	obj.position = middle
	obj.name = "Deck_%s_%s"%[r.id,first]
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(obj)
