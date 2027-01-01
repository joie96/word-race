extends RefCounted
## Physical set pieces for turns, jumps, side paths and long sight lines.
## Coordinates below are local to the approach. +Z points along the race.
const Quality=preload("res://core/quality.gd")
const Roads=preload("res://world/road_mesh.gd")
const Districts=preload("res://world/district_plan.gd")
const Course=preload("res://race/course.gd")
const LIGHT=preload("res://world/race_light.gdshader")
const DRIFT=preload("res://world/dust_bank.gdshader")
const STAR=preload("res://world/orbital.gdshader")
const VOLLEY=preload("res://world/ballistic.gdshader")
const CURTAIN := {"aurora":1,"shoal":2,"abyss":2,"plasma":3,"induction":3}
const BANK := {"snow":1,"sand":2,"vortex":3,"thermal":4,"fog":5,"falls":6,"embers":7}
const ORBIT := {"eclipse":1,"twin":2,"rift":3,"corona":4}
const SHAFT := {
	"rays":"ffe3aa","sunbreak":"ffbf79","crystal":"8dedff","lagoon":"60ffdc",
	"oasis":"d0ffd8","caustic":"83f4ff","blossom":"ffaab0","night":"63ffc9"
}

var here:Transform3D
var label:String
var radius:float
var detail:bool
var scene:Node3D
var rng:=RandomNumberGenerator.new()


func build(land: Node3D) -> void:
	scene=land
	var path:Course=scene.course
	detail=scene.near_detail
	var key:String=Course.ALL_KEYS[path.track_id]
	for e:Array in Districts.EVENTS.get(key,[]):
		var direction:Vector3=e[2]
		# Use a horizontal datum even on a wall or in a roll.
		var ahead:=Vector3(direction.x,0.,direction.z).normalized()
		here=Transform3D(Basis(Vector3.UP.cross(ahead),Vector3.UP,ahead),e[1])
		radius=e[3]
		rng.seed=roundi(e[4]*10.)+2327*path.track_id
		label=e[0]
		if SHAFT.has(label):shafts()
		if CURTAIN.has(label):ribbons()
		if BANK.has(label):drift()
		if ORBIT.has(label):orbital()
		if label in ["comet","magma","embers"]:shower()
		if label in ["induction","arc"]:discharges()
	scene=null


func install(shape: Mesh,shader: Shader,variant: int,slack: float,priority: int) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	mat.render_priority=priority
	mat.set_shader_parameter("pattern",variant)
	mat.set_shader_parameter("fields",scene.FIELDS)
	mat.set_shader_parameter("wind",scene.clock)
	mat.set_shader_parameter("reach",radius)
	var piece:=MeshInstance3D.new()
	piece.name="District_"+label
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.mesh=shape
	piece.transform=here
	piece.material_override=mat
	piece.extra_cull_margin=slack
	# Per-pixel falloff is zero at 2.61 radii or less. Keep Godot's own
	# transition beyond that edge, including the shape's offset and motion.
	var horizon:=radius*3.4+shape.get_aabb().size.length()+slack
	Quality.visibility(piece,horizon,radius*.54)
	scene.shader_list.append(mat)
	scene.add_child(piece)
	return mat


func finish(b: Roads.Buffer,shader: Shader,mode: int,margin: float,priority: int) -> ShaderMaterial:
	var mesh:=ArrayMesh.new()
	b.apply(mesh,null)
	return install(mesh,shader,mode,margin,priority)


func paint(b: Roads.Buffer,p: Vector3,u: float,v: float,number: int,scale:=1.) -> void:
	b.point(p,Vector3.UP,Vector3.RIGHT,Vector2(u,v),Vector2(number,scale),Color.WHITE)


func shafts() -> void:
	var buffer:=Roads.Buffer.new()
	var count:=12 if detail else 8
	var side:=1. if rng.randi()%2==0 else -1.
	for j in count:
		var offset:=buffer.v.size()
		var base:=Vector3(rng.randf_range(-32.,32.),-12.,radius*(-.62+1.24*j/(count-1.))+rng.randf_range(-5.,5.))
		var size:=rng.randf_range(3.,13.)
		var top:=base+Vector3(45.*side,86.,18.)
		for k in 2:
			for i in 2:
				var p:=base if k==0 else top
				p.x+=(2.*i-1.)*size*(1. if k else 1.63)
				paint(buffer,p,i,k,j,size)
		buffer.strip(offset,2,2)
	var kind:=1 if label in ["lagoon","caustic"] else 0
	var mat:=finish(buffer,LIGHT,kind,3.,-4)
	mat.set_shader_parameter("tone",Color(SHAFT[label]))
	mat.set_shader_parameter("submerged",kind==1)
	mat.set_shader_parameter("waterline",-11. if scene.course.id==7 else -28.)


func ribbons() -> void:
	var buffer:=Roads.Buffer.new()
	var style:int=CURTAIN[label]
	var steps:=80 if detail else 54
	var count:=4 if style==3 else 3
	var low:=style==2
	for row in count:
		var offset:=buffer.v.size()
		var side:=1. if row%2==0 else -1.
		for i in steps+1:
			var u:=float(i)/steps
			var x:=u*2.-1.
			var p:=Vector3.ZERO
			var high:=0.
			if style==1:
				p=Vector3(x*283.,36.+row*21.+15.*cos(4.*u+row),38.+93.*row+47.*sin(13.1*u+row*2.7))
				high=105.
			elif low:
				p=Vector3(side*(34.+18.*row+8.*sin(17.*u+row)),8.+15.*sin(9.7*u+row),x*144.)
				high=14.5+5.*cos(u*20.)
			else:
				var theta:=u*TAU*(1.87 if label=="plasma" else .85)+row*TAU/count
				p=Vector3(cos(theta)*52.,sin(theta)*46.,x*153.)
				high=12.
			for j in 2:
				var q:=p+Vector3.UP*j*high
				if style==3:q=p+Vector3(p.x,p.y,0.).normalized()*j*high
				paint(buffer,q,u,j,row)
		buffer.strip(offset,2,steps+1)
	var mat:=finish(buffer,LIGHT,style+1,19.,-6)
	mat.set_shader_parameter("tone",Color("58ffd2" if label in ["aurora","induction","shoal"] else "5896ff"))
	mat.set_shader_parameter("submerged",low)
	mat.set_shader_parameter("waterline",-11. if scene.course.id==7 else -28.)


func local_floor(x: float,z: float) -> float:
	var p:=here*Vector3(x,0.,z)
	var y:float=scene.ground_at(p)
	return y-here.origin.y if is_finite(y) else -53.


func drift() -> void:
	var buffer:=Roads.Buffer.new()
	var kind:int=BANK[label]
	var count:=5 if detail else 3
	var steps:=38 if detail else 21
	# Rolling veils behind and beside the rail. Near surfaces are soft
	# against a bank and always clear the driver's eye.
	for row in count:
		var offset:=buffer.v.size()
		var side:=1. if row%2==0 else -1.
		var advance:=(float(row)/count-.47)*radius*1.17
		var billow:=rng.randf_range(.62,1.43)
		for i in steps+1:
			var u:=float(i)/steps
			var x:=(u-.5)*223.
			var z:=advance+sin(u*8.6+row)*14.+x*side*.17
			var y:=cos(u*10.4+row)*5.-20.
			if label=="falls" or label=="thermal":
				x=side*(39.+row*2.+6.*sin(u*7.+row))
				z=advance+(u-.5)*73.
			for j in 2:
				var p:=Vector3(x,y+j*billow*48.,z)
				paint(buffer,p,u,j,row,billow)
		buffer.strip(offset,2,steps+1)
	finish(buffer,DRIFT,kind,9.,-9)
	if label in ["vortex","thermal","fog","falls"]:columns(kind)


func columns(kind: int) -> void:
	var buffer:=Roads.Buffer.new()
	var trunk:=label=="vortex"
	var count:=2 if trunk else 5
	var steps:=61 if detail else 39
	for j in count:
		var x:=(1. if j%2==0 else -1.)*(87. if trunk else 37.)*rng.randf_range(.86,1.69)
		var z:=radius*(.875-j*1.43/count)
		var y:=clampf(local_floor(x,z)-8.,-142.,-28.)
		var height:=(174. if trunk else 46.)-y
		var scale:=1. if trunk else rng.randf_range(.24,.56)
		for piece in (3 if detail else 2):
			var offset:=buffer.v.size()
			for i in steps+1:
				var u:=float(i)/steps
				var angle:=u*(9.6 if trunk else 3.2)+piece*2.094+j
				var across:=Vector3(cos(angle),0.,sin(angle))
				var p:=Vector3(x+scale*(21.*u*u+6.*sin(8.*u)),y+u*height,z+scale*8.*cos(7.*u+j))
				for k in 2:
					var v:=p+scale*across*(2.*k-1.)*(8.+27.*u*u)
					paint(buffer,v,k,u,j,scale)
			buffer.strip(offset,2,steps+1)
	finish(buffer,DRIFT,kind+10,23.,-8)


func orbital() -> void:
	var buffer:=Roads.Buffer.new()
	# The event lies beyond the road, so it remains occluded by skylines.
	var count:=2 if label=="twin" else 1
	for j in count:
		var signed_side:=1. if j==0 else -1.
		var p:=Vector3((67. if count==2 else 25.)*signed_side,89.-j*25.,373.+j*23.)
		var size:=142. if label=="rift" else (104. if count==1 else 68.-j*21.)
		var offset:=buffer.v.size()
		for y in 2:
			for x in 2:
				paint(buffer,p+Vector3((x*2.-1.)*size,(y*2.-1.)*size,0.),x,y,j)
		buffer.strip(offset,2,2)
	finish(buffer,STAR,ORBIT[label],radius*2.7,-13)


func erupt(land:Node3D,centre:Vector3,strength:float) -> void:
	scene=land
	here=Transform3D(Basis.IDENTITY,centre)
	label="caldera"
	radius=411.
	detail=land.near_detail
	rng.seed=17731+land.course.track_id
	var buffer:=Roads.Buffer.new()
	for j in (104 if detail else 62):
		var p:=Vector3(rng.randf_range(-4.3,4.3),-3.,rng.randf_range(-4.3,4.3))
		var size:=rng.randf_range(.27,1.12)*strength
		var offset:=buffer.v.size()
		for i in 7:
			for k in 2:
				paint(buffer,p+Vector3(.1*k,0.,i*.08),k,i/6.,j,size)
		buffer.strip(offset,2,7)
	var burst:=finish(buffer,VOLLEY,2,145.,-5)
	burst.set_shader_parameter("intensity",strength)
	# Heated ash rises at the mouth, then bends downwind. Crossed curtains
	# keep their volume from the approach and the overhanging branch.
	var smoke:=Roads.Buffer.new()
	var layers:=5 if detail else 3
	var breeze:=Vector3(cos(land.course.track_id),0.,sin(land.course.track_id))
	for j in layers:
		var az:=PI*j/layers
		var axis:=Vector3(cos(az),0.,sin(az))
		var across:=Vector3.UP.cross(axis)
		var offset:=smoke.v.size()
		for row in 25:
			var u:=float(row)/24.
			var drift:=(.36+.44*strength)*94.*u*u
			var h:=-6.+u*(157.+strength*56.)
			var width:=(14.+51.*u+.082*h)*(1.+.093*cos(u*21.+az*6.))
			var p:=breeze*drift+across*(cos(u*7.+az*4.)*(3.+15.*u))+Vector3.UP*h
			for k in 2:
				paint(smoke,p+axis*width*(2*k-1),k,u,j,u)
		smoke.strip(offset,2,25)
	finish(smoke,DRIFT,18,8.,-10)
	scene=null


func shower() -> void:
	var buffer:=Roads.Buffer.new()
	var meteors:=label=="comet"
	var count:=(31 if meteors else 93) if detail else (18 if meteors else 54)
	for j in count:
		var p:=Vector3.ZERO
		var size:=1.
		if meteors:
			p=Vector3(rng.randf_range(-177.,158.),rng.randf_range(81.,223.),rng.randf_range(119.,387.))
			size=rng.randf_range(.21,1.42)
		else:
			var side:=1. if j%3 else -1.
			p=Vector3(side*(48.+22.*cos(j*1.7)),0.,54.*sin(j*.37))
			p.y=clampf(local_floor(p.x,p.z),-77.,-16.)
			size=rng.randf_range(.18,.72)
		var offset:=buffer.v.size()
		for i in 5:
			for k in 2:
				paint(buffer,p+Vector3(.1*k,0.,i*.08),k,i*.25,j,size)
		buffer.strip(offset,2,5)
	finish(buffer,VOLLEY,1 if meteors else 0,297. if meteors else 159.,-5)


func discharges() -> void:
	var buffer:=Roads.Buffer.new()
	var spans:=5 if label=="arc" else 3
	for row in spans:
		var z:=(float(row)/(spans-1)-.5)*radius*1.07
		for branch in 3:
			var offset:=buffer.v.size()
			for n in 55:
				var u:=n/54.
				var wave:=sin(u*PI)
				var x:=.0
				var p:=Vector3.ZERO
				if branch:
					x=(-1. if branch==1 else 1.)*(43.-34.*u)
					p=Vector3(x,41.+wave*11.+23.*u,z+wave*23.*(branch*2.-3.))
				else:
					x=-74.+148.*u
					p=Vector3(x,16.+35.*wave,z)
				p+=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.5,1.5),rng.randf_range(-1.3,1.3))
				for k in 2:
					paint(buffer,p+Vector3.UP*(k*2.-1.)*(1. if branch else 2.2),k,u,row,1. if branch else 2.)
			buffer.strip(offset,2,55)
	var mat:=finish(buffer,LIGHT,5,4.,-7)
	mat.set_shader_parameter("tone",Color("61eaff" if label=="induction" else "8178ff"))
