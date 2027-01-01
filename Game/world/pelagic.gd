extends RefCounted
## A single large animal replaces the smaller swimmer for this route.
## Shared transforms and the same simulation clock for every seat and replay.
const Course = preload("res://race/course.gd")
const Quality = preload("res://core/quality.gd")
const WATER = preload("res://world/pelagic.gdshader")
const PATH := "res://assets/Specimens/"
var feature: MeshInstance3D
var arms: MeshInstance3D
var home: Transform3D
var road: Course.Road
var opening: float
var metres: float
var name: String


func build(world: Node3D, config: Dictionary) -> void:
	road=world.course.roads[int(config.road)]
	opening=float(config.metre)
	metres=float(config.scale)
	name=config.model
	home=road.sample(opening)
	if name=="Coils":
		coil(world)
		return
	var model: PackedScene=load(PATH+name+".glb")
	var root:=model.instantiate()
	world.add_child(root)
	feature=root as MeshInstance3D
	if not feature: feature=root.find_children("*","MeshInstance3D").front()
	var whale := name=="Humpback"
	var mat:=ShaderMaterial.new()
	mat.shader=WATER
	mat.set_shader_parameter("creature",0 if whale else 1)
	for pair in [["skin","scales"],["relief","normal"],["shell","material"]]:
		mat.set_shader_parameter(pair[0],Quality.texture(PATH+name+"-"+pair[1]+".jpg",world.quality))
	feature.material_override=mat
	feature.name=name
	feature.lod_bias=[.64,.95,1.22,1.45][Quality.option("lod",world.quality)-1]
	feature.custom_aabb=AABB(Vector3(-1.16,-1.16,-1.23),Vector3(2.32,2.32,2.46))
	world.shader_list.append(mat)
	home.basis=Basis.looking_at((-home.basis.z).slide(Vector3.UP).normalized(),Vector3.UP)
	# Clear both shoulders of the new rising tube, including the low
	# stroke on the outside of the bend, without surfacing at the crest.
	home.origin+=Vector3.UP*45.3 if whale else (Vector3.UP*19.-home.basis.x*54.)
	advance(world.clock)


func advance(clock: float) -> void:
	if name=="Coils": return
	if name=="Kraken":
		var tide:=sin(clock*.52)
		var point:=Vector3(1.47*tide,2.4*sin(clock*.81),3.12*cos(clock*.52))
		var rest:=Basis(Vector3.UP,.44+.116*tide)*Basis(Vector3.BACK,.19+.078*sin(clock*.77))
		feature.transform=home*Transform3D(rest.scaled(Vector3.ONE*metres),point)
		return
	# Face the actual tangent to the rising elliptical current, even on
	# the far side of the loop. The stroke itself is in the skin shader.
	var phase:=clock*TAU/24.2-1.6
	var point:=Vector3(33.*sin(phase),1.96*sin(2.*phase),24.5*cos(phase))
	var aim:=Vector3(33.*cos(phase),3.92*cos(2.*phase),-24.5*sin(phase)).normalized()
	var cross_axis:=Vector3.UP.cross(aim).normalized()
	var tilt:=Basis(Vector3.BACK,.08+.048*sin(phase*2.))
	var orient:=Basis(cross_axis,aim.cross(cross_axis),aim)*tilt
	feature.transform=home*Transform3D(orient.scaled(Vector3.ONE*metres),point)


# A separate scene. The roots disappear below the seabed. Follow the
# glass shell along -Z through every bank and corner, never a chord through it.
const SIDES := 28
const BEDS := 42
const COIL := 148
const STRANDS := [Vector4(9.,44.,-5.7,4.35), Vector4(53.,97.,6.57,5.15),
	Vector4(106.,130.,-4.21,3.8), Vector4(141.,196.,-7.12,4.82)]


func path_at(plan: Vector4, i: int, inverse: Transform3D) -> Array:
	var u:=maxf(0.,float(i-BEDS)/COIL)
	var root:=maxf(0.,float(BEDS-i)/BEDS)
	var turn:=u-.26*sin(TAU*u)/TAU-.109*root
	var theta:=PI+plan.z*turn
	var spread:=smoothstep(.0,.45,root)
	var station:=lerpf(plan.x,plan.y,u)
	var frame:=inverse*road.sample(station)
	var outward:=frame.basis.x*sin(theta)+frame.basis.y*cos(theta)
	var sway:=frame.basis.x*cos(theta)-frame.basis.y*sin(theta)
	var size:=plan.w*(1.-pow(u,1.81))*(1.+.081*sin(theta*1.62+plan.x))+.103
	size+=1.2*spread
	var span:=16.009+size+.7*smoothstep(.87,1.,u)+3.6*root
	var base:=frame.origin+frame.basis.y*1.35+outward*span
	base+=frame.basis.x*signf(plan.z)*(25.*spread+3.*sin(root*10.)*spread)
	base-=inverse.basis.y.normalized()*298.*pow(root,1.72)
	return [base,outward,size,sway*(.38+.51*u)]


func shift(axis: Vector3) -> Color:
	return Color(.5+.5*axis.x,.5+.5*axis.y,.5+.5*axis.z,1.)


func quad(st: SurfaceTool,i: int,columns: int) -> void:
	var a:=i-columns-1
	for id: int in [a,i,a+1,a,i-1,i]: st.add_index(id)


# Raised, rolled rims with a recessed centre. Each pair faces the glass
# and tapers with its arm. All four arms and hundreds of cups share a draw.
func suction(st: SurfaceTool,index: int,centre: Vector3,normal: Vector3,tangent: Vector3,
		size: float,axis: Vector3,section: float) -> int:
	const PROFILE := [Vector2(1.,-.16),Vector2(.94,.104),Vector2(.77,.208),Vector2(.51,.19),
		Vector2(.37,.067),Vector2(.018,.014)]
	const STEPS := 14
	var side:=normal.cross(tangent)
	for i in PROFILE.size():
		var pair: Vector2=PROFILE[i]
		var slope: Vector2=(PROFILE[mini(i+1,PROFILE.size()-1)]-PROFILE[maxi(i-1,0)]).normalized()
		for j in STEPS+1:
			var a:=TAU*j/STEPS
			var out:=side*sin(a)+tangent*cos(a)
			st.set_normal((out*slope.y-normal*slope.x).normalized())
			st.set_color(shift(axis))
			st.set_uv(Vector2(float(j)/STEPS,float(i)/float(PROFILE.size()-1)))
			st.set_uv2(Vector2(section,1.))
			st.add_vertex(centre+size*(out*pair.x+normal*pair.y))
			if i and j: quad(st,index,STEPS+1)
			index+=1
	return index


func coil(world: Node3D) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var index:=0
	var inverse:=home.affine_inverse()
	var sockets: Array=[]
	for plan: Vector4 in STRANDS:
		var route: Array=[]
		for i in BEDS+COIL+1:
			route.append(path_at(plan,i,inverse))
		var dist:=0.
		var next:=0.
		for i in route.size():
			var centre: Vector3=route[i][0]
			var radial: Vector3=route[i][1]
			var size: float=route[i][2]
			var axis: Vector3=route[i][3]
			var tangent: Vector3=(route[mini(route.size()-1,i+1)][0]-route[maxi(0,i-1)][0]).normalized()
			var normal:=-radial.slide(tangent).normalized()
			var cross_axis:=tangent.cross(normal)
			if i: dist+=centre.distance_to(route[i-1][0])
			for j in SIDES+1:
				var u:=float(j)/SIDES
				var angle:=(u-.5)*TAU
				var facing:=normal*cos(angle)+cross_axis*sin(angle)
				var v:=centre+facing*size
				st.set_normal(facing)
				st.set_uv(Vector2(u,dist*.154))
				st.set_uv2(Vector2(dist,0.))
				st.set_color(shift(axis))
				st.add_vertex(v)
				if i>0 and j>0: quad(st,index,SIDES+1)
				index+=1
			if i>=BEDS-3 and dist>=next and size>.44:
				for sign_side: int in [-1,1]:
					var attach:=(normal*cos(.52)+cross_axis*(sin(.52)*sign_side))
					sockets.append([centre+attach*size,attach,tangent,size*.323,axis,dist])
				next=dist+size*.825
	for p: Array in sockets:
		index=suction(st,index,p[0],p[1],p[2],p[3],p[4],p[5])
	st.generate_tangents()
	arms=MeshInstance3D.new()
	arms.mesh=st.commit()
	arms.name="Pressure hull coils"
	arms.transform=home
	var mat:=ShaderMaterial.new()
	mat.shader=WATER
	mat.set_shader_parameter("creature",2)
	arms.material_override=mat
	arms.extra_cull_margin=1.5
	world.shader_list.append(mat)
	world.add_child(arms)
