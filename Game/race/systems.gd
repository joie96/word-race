extends RefCounted
## World-space bearings protect the view through every roll. First body,
## ring tilt, moon, type of companion, palette and fracture temperature.
const Course=preload("res://race/course.gd")
const Quality=preload("res://core/quality.gd")
const SYSTEMS := {
	"o01":[Vector3(-76.,7.,.21),Vector2(-13.,-11.),Vector3(24.,14.,.136),1,"fbb480","605fa9","8199d6",.0],
	"o03":[Vector3(157.,8.,.253),Vector2(32.,29.),Vector3(-132.,23.,.122),1,"eac7ff","65388c","4ec4a5",.24],
	"o05":[Vector3(97.,-22.,.515),Vector2.ZERO,Vector3(19.,2.,.294),2,"85ebff","212f57","86a9ff",1.14],
	"o06":[Vector3(-108.,2.,.342),Vector2(8.,-23.),Vector3(-167.,27.,.102),2,"ff934c","842034","e82556",.44],
	"o07":[Vector3(-26.,12.,.395),Vector2(-33.,19.),Vector3(135.,-26.,.191),0,"d3e6ff","413a8d","4897e9",.0],
	"o08":[Vector3(-127.,20.,.258),Vector2(48.,-9.),Vector3(84.,-9.,.415),0,"fb92ad","501e48","c24ba5",1.21],
	"o09":[Vector3(81.,5.,.341),Vector2(41.,24.),Vector3(-74.,-18.,.247),3,"deedff","5944a1","594ad7",.34],
	"o10":[Vector3(-135.,-27.,.395),Vector2.ZERO,Vector3(36.,9.,.298),0,"6ef9e3","1a2c65","a444e1",1.02],
}


static func bearing(v:Vector3) -> Vector4:
	var a:=deg_to_rad(v.x)
	var b:=deg_to_rad(v.y)
	return Vector4(cos(a)*cos(b),sin(b),sin(a)*cos(b),v.z)


static func install(c:Course,mat:ShaderMaterial,level:int) -> void:
	var key:String=Course.ALL_KEYS[c.track_id]
	if not SYSTEMS.has(key):return
	var entry:Array=SYSTEMS[key]
	var globe:=bearing(entry[0])
	var tilt:Vector2=entry[1]
	var roll:=deg_to_rad(tilt.x)
	var lean:=deg_to_rad(tilt.y)
	var axis:=Vector3(globe.x,globe.y,globe.z)
	var left:=axis.cross(Vector3.UP).normalized()
	var normal:=left.cross(axis).rotated(axis,roll)*cos(lean)+axis*sin(lean)
	mat.set_shader_parameter("galaxy",true)
	mat.set_shader_parameter("globe",globe)
	mat.set_shader_parameter("globe_axis",normal.normalized())
	mat.set_shader_parameter("bands",tilt!=Vector2.ZERO)
	mat.set_shader_parameter("luna",bearing(entry[2]))
	mat.set_shader_parameter("remote",entry[3])
	mat.set_shader_parameter("mist",Color(entry[4]))
	mat.set_shader_parameter("trough",Color(entry[5]))
	mat.set_shader_parameter("ion",Color(entry[6]))
	mat.set_shader_parameter("fissure",entry[7])
	if DisplayServer.get_name()!="headless":
		var path:="res://assets/surfaces/moon_01/"
		mat.set_shader_parameter("dust_map",Quality.texture(path+"albedo.jpg",level))
		mat.set_shader_parameter("rock_map",Quality.texture(path+"normal.jpg",level))
