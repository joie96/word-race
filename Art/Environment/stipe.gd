extends SceneTree
## Straighten three separate regions of the 8K Gazania stalks at near
## native density. Keep the colour, longitudinal grain and real ridges.
## The cylinder belongs to the mesh, so remove the large roundness in
## the normal scan. Wrap the bundle around the stem without a seam.
const SRC:="res://../Art/Environment/Leaves/flower_gazania_"
const OUT:="res://assets/Scenery/Detail/"
const WIDTH:=2048
const STRIP:=128
const START:=[2772.,4488.,7870.,5676.]
const STEP:=[132.,132.,-170.,-132.]
const AXIS:=[
	[1337.,1435.,1526.,1628.,1709.,1782.,1877.,1956.,2036.,2112.,2186.,2275.,2356.,2438.],
	[2438.,2512.,2594.,2676.,2747.,2827.,2899.,2974.,3057.,3142.,3230.,3321.,3417.,3517.],
	[6310.,6422.,6573.,6692.,6827.,6956.,7076.,7205.,7324.,7428.,7528.],
	[3142.,3057.,2974.,2899.,2827.,2747.,2676.,2594.,2512.,2438.,2356.,2275.,2186.,2112.]]
const GIRTH:=[79.,66.,70.,71.]


func path_at(j: int,x: float) -> Vector2:
	var n: int=AXIS[j].size()-1
	var t:=clampf(x,0.,1.)*float(n)
	var i:=mini(n-1,floori(t))
	var y:=lerpf(AXIS[j][i],AXIS[j][i+1],t-float(i))
	return Vector2(START[j]+STEP[j]*t,y)


func sample(image: Image,p: Vector2) -> Color:
	var i:=floori(p.x)
	var j:=floori(p.y)
	var a:=image.get_pixel(i,j).lerp(image.get_pixel(i+1,j),p.x-i)
	var b:=image.get_pixel(i,j+1).lerp(image.get_pixel(i+1,j+1),p.x-i)
	return a.lerp(b,p.y-j)


func straighten(image: Image,normal: bool) -> Image:
	var sheet:=Image.create_empty(WIDTH,STRIP*4,false,Image.FORMAT_RGB8)
	for j in 4:
		for i in WIDTH:
			var u:=(float(i)+.5)/WIDTH
			var centre:=path_at(j,u)
			var tangent:=(path_at(j,u+.017)-path_at(j,u-.017)).normalized()
			var cross_axis:=Vector2(-tangent.y,tangent.x)
			for k in range(-16,STRIP+16):
				var s:=(k+.5)*2./STRIP-1.
				var p:Vector2=centre+cross_axis*(s*GIRTH[j]*.935)
				var c:=sample(image,p)
				if normal:
					var v:=Vector2(c.r-.5,.5-c.g)
					c=Color(.5+v.dot(tangent),.5-v.dot(cross_axis),c.b)
				var y:=posmod(j*STRIP+k,4*STRIP)
				var gain:=1.-smoothstep(.75,1.25,absf(s))
				if gain<1.:
					# Adjacent contributions sum to one, including the seam.
					var b:=sheet.get_pixel(i,y)
					c=Color(b.r+gain*c.r,b.g+gain*c.g,b.b+gain*c.b)
				sheet.set_pixel(i,y,c)
	if normal:
		var low:=sheet.duplicate() as Image
		low.resize(58,26,Image.INTERPOLATE_LANCZOS)
		low.resize(WIDTH,4*STRIP,Image.INTERPOLATE_CUBIC)
		for y in 4*STRIP:
			for x in WIDTH:
				var p:=sheet.get_pixel(x,y)-low.get_pixel(x,y)
				var v:=(Vector2(p.r,p.g)*1.46).limit_length(.43)
				sheet.set_pixel(x,y,Color(.5+v.x,.5+v.y,.5+sqrt(.25-v.length_squared())))
	return sheet


func _initialize() -> void:
	for role in ["diff","nor_gl"]:
		var file:=ProjectSettings.globalize_path(SRC+role+"_8k.jpg")
		var image:=Image.load_from_file(file)
		if not image or image.get_size()!=Vector2i(8192,8192):
			push_error("Missing or incomplete source "+file)
			quit(1)
			return
		var sheet:=straighten(image,role=="nor_gl")
		var dest:=ProjectSettings.globalize_path(OUT+("Stipe.png" if role=="diff" else "StipeGrain.png"))
		if sheet.save_png(dest)!=OK:
			push_error("Cannot write "+dest)
			quit(1)
			return
		print("Stalk ",role," ",sheet.get_size()," ",Time.get_ticks_msec()," ms")
	quit()
