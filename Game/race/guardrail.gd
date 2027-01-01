extends RefCounted
## Contact with finite pieces of the rendered guard. Coordinates are
## lateral metres pointing towards the tested side and forward metres.
## A painted road edge is not a collider.
const Course = preload("res://race/course.gd")
const Hull = preload("res://race/hull.gd")
const R := Hull.RADIUS
const CLEAR := Vector4(INF,0.,0.,0.)


# Outermost point of the rounded vehicle at one longitudinal coordinate.
# A finite guard can end at a bumper or start between the two axles.
static func section(hull: Vector3,angle: float,z: float) -> float:
	var across := Hull.right(angle)
	var along := Vector2(-across.y,across.x)
	var reach := -INF
	var extent := hull.x-R
	for i in 4:
		var x := extent if i&1 else -extent
		var y := hull.z-R if i&2 else R-hull.y
		var corner := across*x+along*y
		var h := z-corner.y
		if absf(h)<=R:
			reach=maxf(reach,corner.x+sqrt(maxf(0.,R*R-h*h)))
		if i<2 and absf(along.y)>.00001:
			var at := (z-across.y*(x+signf(x)*R))/along.y
			if at>=R-hull.y and at<=hull.z-R:
				reach=maxf(reach,across.x*(x+signf(x)*R)+along.x*at)
		if not (i&1) and absf(across.y)>.00001:
			var at := (z-along.y*(y+signf(y)*R))/across.y
			if absf(at)<=extent:
				reach=maxf(reach,along.x*(y+signf(y)*R)+across.x*at)
	return reach


# Return the maximum allowed centre position, shoulder slope, guard
# height and contact station relative to the centre of the vehicle.
static func segment(hull: Vector3,angle: float,a: float,b: float,left: float,right: float,
		bottom: float,top: float) -> Vector4:
	var slope := (right-left)/(b-a)
	var out := Vector2(1.,-slope)
	var n := out.rotated(angle)
	var corner := Vector2(signf(n.x)*(hull.x-R),hull.z-R if n.y>0. else R-hull.y)
	var tip := corner.rotated(-angle)+out.normalized()*R
	var t := clampf(tip.y,a,b)
	var reach := tip.x if t==tip.y else section(hull,angle,t)
	if reach==-INF: return CLEAR
	var f := (t-a)/(b-a)
	return Vector4(lerpf(left,right,f)-reach,slope,lerpf(bottom,top,f),t)


static func width_at(road: Course.Road,i: int,side: int) -> float:
	# Same unfolded length and row spacing as RoadMesh. The outer wall
	# guard is a slope, not a moving boundary on a flat rectangle.
	var w := road.widths[i]-(0. if road.trim.is_empty() else road.trim[i][side])
	if road.wall!=0 and (road.wall>0)==(side==1):
		w += absf(road.lifts[i])*Course.WALL_TRAVEL
	return w


static func contact(road: Course.Road,s: float,side: float,hull: Vector3,angle: float,
		_time: float) -> Vector4:
	var j := int(side>0.)
	var span := maxf(hull.y,hull.z)+hull.x
	var ds := road.length/(road.count-1)
	var first := maxi(0,floori((s-span)/ds))
	var last := mini(road.count-1,ceili((s+span)/ds))
	var best := CLEAR
	var previous := width_at(road,first,j)
	var h0 := Course.GUARD_HEIGHT-Course.GUARD_DROP*(1.-road.rails[first][j])-road.bias[first]
	for row in range(first,last):
		var a := row*ds
		var b := a+ds
		var h1 := Course.GUARD_HEIGHT-Course.GUARD_DROP*(1.-road.rails[row+1][j])-road.bias[row+1]
		var start := h0
		var finish := h1
		h0 = h1
		var x := previous
		previous = width_at(road,row+1,j)
		var y := previous
		if a>=road.sill.x and b<=road.sill.y:
			start-=Course.GUARD_HEIGHT-Course.SILL_HEIGHT
			finish-=Course.GUARD_HEIGHT-Course.SILL_HEIGHT
		if maxf(start,finish)<=Course.GUARD_CONTACT: continue
		# Intersect the actual sloping profile with the tyre contact
		# height. A fully recessed segment never participates.
		if start<Course.GUARD_CONTACT:
			var f:=(Course.GUARD_CONTACT-start)/(finish-start)
			a=lerpf(a,b,f)
			x=lerpf(x,y,f)
			start=Course.GUARD_CONTACT
		elif finish<Course.GUARD_CONTACT:
			var f:=(Course.GUARD_CONTACT-finish)/(start-finish)
			b=lerpf(b,a,f)
			y=lerpf(y,x,f)
			finish=Course.GUARD_CONTACT
		if b-a<.00001: continue
		var result:=segment(hull,angle*side,a-s,b-s,x,y,start,finish)
		if result.x<best.x: best=result
	return best
