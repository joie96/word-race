extends RefCounted
## Footprints in the road plane. X is lane, Y is distance in the forward
## direction. The front and rear overhangs are measured separately.
const RADIUS := .384


static func right(yaw: float) -> Vector2:
	return Vector2(cos(yaw),-sin(yaw))


static func lateral(hull: Vector3, yaw: float, side: float) -> float:
	var toward := sin(yaw)
	var end := hull.z if side*toward>=0. else hull.y
	return (hull.x-RADIUS)*absf(cos(yaw))+(end-RADIUS)*absf(toward)+RADIUS


static func local_hit(towards: Vector2, hull: Vector3, yaw: float) -> Vector2:
	var local := towards.rotated(yaw)
	var foot := Vector2(local.x/hull.x,-local.y/(hull.z if local.y>0. else hull.y))
	return foot / maxf(.001,maxf(absf(foot.x),absf(foot.y)))


static func extent(hull: Vector3) -> Vector2:
	return Vector2(hull.x,(hull.y+hull.z)*.5)-Vector2.ONE*RADIUS


static func separate(a: Vector3, yaw_a: float, b: Vector3, yaw_b: float, delta: Vector2) -> Vector2:
	# Return the shortest translation of A out of B, with round corners.
	# In the Minkowski sum, a pair of boxes makes up to eight straight
	# segments. Each segment runs between the support points of the other
	# box. The two bevel radii are added only after finding the closest
	# feature, so nearly parallel drifts can graze one another cleanly.
	var ax := right(yaw_a)
	var ay := Vector2(-ax.y,ax.x)
	var bx := right(yaw_b)
	var by := Vector2(-bx.y,bx.x)
	var p := delta+ay*((a.z-a.y)*.5)-by*((b.z-b.y)*.5)
	var ea := extent(a)
	var eb := extent(b)
	var radius := 2.*RADIUS
	var closest := Vector2.ZERO
	var safe := INF
	var inside := -INF
	var escape := Vector2.RIGHT
	for i in 4:
		var nx := ax if i<2 else bx
		var ny := ay if i<2 else by
		var ox := bx if i<2 else ax
		var oy := by if i<2 else ay
		var first := ea if i<2 else eb
		var second := eb if i<2 else ea
		var n := nx if (i%2)==0 else ny
		var s := ny if (i%2)==0 else nx
		if p.dot(n)<0.: n = -n
		var dx := n.dot(ox)
		var dy := n.dot(oy)
		var dist := n.dot(p)-first[i%2]-absf(dx)*second.x-absf(dy)*second.y
		if dist>=radius: return Vector2.ZERO
		if dist>inside:
			inside = dist
			escape = n
		if dist<=0.: continue
		var half := first[1-i%2]
		var along := s.dot(p)
		if absf(dx)<.000001: half += second.x
		else: along -= signf(dx)*s.dot(ox)*second.x
		if absf(dy)<.000001: half += second.y
		else: along -= signf(dy)*s.dot(oy)*second.y
		var gap := n*dist+s*(along-clampf(along,-half,half))
		var squared := gap.length_squared()
		if squared<safe:
			safe = squared
			closest = gap
	if inside<=0.: return escape*(radius-inside)
	if safe>=radius*radius: return Vector2.ZERO
	var length := sqrt(safe)
	return closest*((radius-length)/maxf(.0000001,length))


static func intersects_marker(hull: Vector3, yaw: float, offset: Vector2, heavy: bool) -> bool:
	# The centre of a cone is rounded. The end blocks on a barricade
	# extend one metre either side of the centre.
	if heavy:
		return separate(hull,yaw,Vector3(1.41,.647,.647),0.,-offset)!=Vector2.ZERO
	var local := offset.rotated(yaw)
	local.y -= (hull.z-hull.y)*.5
	var half := extent(hull)
	return local.distance_squared_to(local.clamp(-half,half)) < (RADIUS+.465)*(RADIUS+.465)
