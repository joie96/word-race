extends RefCounted
## Offline ink for the two map projections. A crossing in the angled menu
## drawing need not be a crossing on the top-down radar. Use each drawing's
## actual projected lines and interpolate both heights at the intersection.
const UI=preload("res://ui/style.gd")
const CELL:=6.
const HEIGHT:=18.
const MIN_SINE:=.48


static func follow(points: PackedVector2Array,hit: Vector2,index: int,step: int,reach: float) -> PackedVector2Array:
	var out:=PackedVector2Array()
	while index>=0 and index<points.size():
		var p:=points[index]
		if hit.distance_to(p)>=reach:
			out.append(hit.move_toward(p,reach))
			return out
		reach-=hit.distance_to(p)
		out.append(p)
		hit=p
		index+=step
	# Avoid clipping the mouth of a real junction.
	return PackedVector2Array()


static func spans(lines: Array[PackedVector2Array],height: Array[PackedFloat32Array],main: PackedByteArray,radar: bool) -> Array:
	var bins:={}
	var visible:=[]
	var gap:=3.45 if radar else 4.85
	for road in lines.size():
		var path:=lines[road]
		assert(path.size()==height[road].size())
		for j in range(1,path.size()):
			var p:=path[j-1]
			var q:=path[j]
			var v:=q-p
			var first:=(p.min(q)/CELL).floor()
			var last:=(p.max(q)/CELL).floor()
			for x in range(int(first.x),int(last.x)+1):
				for y in range(int(first.y),int(last.y)+1):
					var cell:=Vector2i(x,y)
					var bucket:Array=bins.get_or_add(cell,[])
					for ref:Vector2i in bucket:
						var r:=ref.x
						var i:=ref.y
						if r==road and j-i<2:continue
						var a:=lines[r][i-1]
						var u:=lines[r][i]-a
						var denom:=u.cross(v)
						if absf(denom)<.000001 or absf(denom)<MIN_SINE*u.length()*v.length():continue
						var t:=(p-a).cross(v)/denom
						var w:=(p-a).cross(u)/denom
						if t<0. or t>=1. or w<0. or w>=1.:continue
						var point:=a+t*u
						if Vector2i((point/CELL).floor())!=cell:continue
						var h1:=lerpf(height[r][i-1],height[r][i],t)
						var h2:=lerpf(height[road][j-1],height[road][j],w)
						if absf(h1-h2)<HEIGHT:continue
						var over:=r if h1>h2 else road
						var end:=i if h1>h2 else j
						var reach:=gap*u.length()*v.length()/absf(denom)
						var front:=follow(lines[over],point,end-1,-1,reach)
						var back:=follow(lines[over],point,end,1,reach)
						if front.is_empty() or back.is_empty():continue
						front.reverse()
						front.append_array(back)
						visible.append([point,maxf(h1,h2),front,main[over]])
					bucket.append(Vector2i(road,j))
	# Ignore overlapping tiny cuts where several roads project to a single
	# pixel cluster. Leave the topmost silhouette intact.
	visible.sort_custom(func(a,b):return a[1]>b[1])
	var kept:=[]
	for row in visible:
		var close:=false
		for other in kept:
			if row[0].distance_to(other[0])<gap*1.65:close=true;break
		if not close:kept.append(row)
	kept.reverse()
	return kept


static func ink(items:Array,radar:bool) -> String:
	var out:=PackedStringArray()
	for row in items:
		var size:float=(3.2 if row[3] else 2.7) if radar else (4.6 if row[3] else 3.2)
		var tint:String=("bbe6f7" if row[3] else "79badc") if radar else (UI.AQUA.to_html(false) if row[3] else "94acd3")
		var points:=PackedStringArray()
		for p:Vector2 in row[2]:points.append("%.3f,%.3f"%[p.x,p.y])
		var line:="M"+" ".join(points)
		out.append('<g stroke-linecap="butt"><path stroke="#%s" stroke-width="%.1f" d="%s"/><path stroke="#%s" stroke-width="%.1f" d="%s"/></g>'%[UI.NIGHT.to_html(false),size+(2.6 if radar else 3.3),line,tint,size,line])
	return "\n".join(out)