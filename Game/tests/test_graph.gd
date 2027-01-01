extends SceneTree
const Course = preload("res://race/course.gd")
var bad := 0
var checks := 0

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		if bad<20: push_error(what)


func inspect(c: Course) -> void:
	var k: String = Course.ALL_KEYS[c.track_id]
	var reached := {}
	var active := [c.first]
	var jump_count := 0
	while active:
		var e := c.roads[active.pop_back()]
		if reached.has(e.id): continue
		var name := "%s %d "%[k,e.id]
		reached[e.id] = true
		expect(e.length>0 and e.rate>.15 and e.rate<2.1,name+"length")
		var last := e.frames[0]
		var ok := true
		for i in e.frames.size():
			var m := e.frames[i]
			ok = ok and m.is_finite() and is_equal_approx(m.basis.determinant(),1.)
			ok = ok and m.basis.z.dot(last.basis.z)>.85 and m.basis.y.dot(last.basis.y)>.85
			ok = ok and e.widths[i]>=5.1 and e.widths[i]<=13.
			if not e.trim.is_empty():
				var inset := e.trim[i]
				var s := e.length*i/(e.count-1.)
				ok = ok and inset.x>=0. and inset.y>=0. and not e.height and not e.wall
				ok = ok and e.widths[i]-maxf(inset.x,inset.y)>=3.75
				ok = ok and absf(e.side_width(s,-1.)+inset.x-e.widths[i])<.001
				ok = ok and absf(e.side_width(s,1.)+inset.y-e.widths[i])<.001
			last = m
		expect(ok,name+"frames")
		if not e.apron.is_empty():
			var fitted := e.apron.size()==11*e.count and not e.wall and e.height==0.
			fitted = fitted and not e.shared[0] and not e.shared[-1]
			for i in e.frames.size():
				if not e.shared[i]: continue
				var d := e.length*i/(e.count-1.)
				for j in 11:
					var lane := lerpf(-e.side_width(d,-1.),e.side_width(d,1.),j*.1)
					var at := e.sample(d,lane)
					var p := e.frames[i]*Vector3(lane,e.apron[11*i+j],0.)
					fitted = fitted and p.distance_to(at.origin)<.002
					fitted = fitted and absf(e.apron[11*i+j])<.56 and at.basis.y.dot(e.frames[i].basis.y)>.98
			expect(fitted,name+"shared paving")
		if e.height>0:
			jump_count += 1
			expect(e.sample(e.length*.5).origin.y>(e.frames[0].origin.y+last.origin.y)/2+7.,name+"arc")
		for index in e.exits:
			var n := c.roads[index]
			expect(n.entries.has(e.id),name+"symmetry")
			expect(absf(n.start-e.end)<.001 or (e.id==c.last and n.id==c.first),name+"progress")
			expect(last.origin.distance_to(n.frames[0].origin)<.025 and last.basis.y.dot(n.frames[0].basis.y)>.999 and last.basis.z.dot(n.frames[0].basis.z)>.999,name+"continuous")
			active.append(index)
		if e.action=="ramp":
			expect(c.roads[e.choice(0.,true)].height>0 and c.roads[e.choice(0.,false)].height<0,name+"landing")
		elif e.action=="fork":
			expect(e.choice(-4.)==e.exits[0] and e.choice(4.)==e.exits[-1],name+"split")
	expect(reached.size()==c.roads.size(),k+" unreachable")
	expect(c.rings.size()==100,k+" collectibles")
	if c.tour.is_empty():
		expect(jump_count==[2,1,0,2,1,6,4,6,5,4,5,4,5,5,8][c.id],k+" jumps")
	else:
		var requested:int = c.tour.get("half",[]).size()
		for row in c.tour.get("half",[]):
			var lip:=c.roads[int(row[0])]
			var fork:=c.roads[lip.entries[0]]
			expect(lip.action=="ramp" and fork.action=="fork" and lip.length<170.,k+" takeoff follows the divide")
			expect(lip.width(lip.length)<6.6 and lip.width(0.)>lip.width(lip.length),k+" partial width")
			expect(lip.exits[0]==int(row[1]) and lip.exits[1]==int(row[2]),k+" flight choices")
			expect(c.roads[int(row[2])].exits[0]==int(row[3]) and c.roads[int(row[3])].exits[0]==int(row[4]),k+" low apron")
			expect(c.roads[int(row[1])].exits[0]==int(row[4]),k+" high landing")
		for row in c.tour.get("series",[]):
			var takeoff:=c.roads[int(row[0])]
			expect(takeoff.action=="ramp" and takeoff.exits[0]==int(row[1]) and takeoff.exits[1]==int(row[2]),k+" extra jump")
			expect(c.roads[int(row[2])].exits[0]==int(row[3]) and c.roads[int(row[3])].exits[0]==int(row[4]),k+" extra landing")
			requested+=1
		for row in c.tour.get("nested",[]):
			var mouth:=c.roads[int(row[0])]
			expect(mouth.action=="fork" and mouth.exits.has(int(row[1])) and mouth.exits.has(int(row[2][0])),k+" inner fork")
			expect(c.roads[int(row[1])].exits[0]==int(row[3]) and c.roads[int(row[2][-1])].exits[0]==int(row[3]),k+" inner join")
		for row in c.tour.features:
			if row[0] in ["h","s"]: requested+=1
		expect(jump_count==requested,k+" jump inventory")
	for obj in c.rings+c.pads:
		var road := c.roads[int(obj.z)]
		var s := road.local_m(obj.x)
		expect(road.sample(s,obj.y).is_finite() and absf(obj.y)<road.side_width(s,obj.y)+absf(road.lift(s))*Course.WALL_TRAVEL,k+" item")
	for row in c.splices:
		var left := c.roads[int(row[0])]
		var right := c.roads[int(row[2])]
		var joined := true
		for i in int(row[4]):
			var a := int(row[1])+i
			var b := int(row[3])+i
			var p := left.sample(a*left.length/(left.count-1.),left.widths[a]-left.trim[a].y)*(Vector3.UP*left.bias[a])
			var q := right.sample(b*right.length/(right.count-1.),-right.widths[b]+right.trim[b].x)*(Vector3.UP*right.bias[b])
			joined = joined and p.distance_to(q)<5. and left.frames[a].basis.z.dot(right.frames[b].basis.z)>.46
		expect(joined,k+" expansion strip")
	print(k,"   ",reached.size()," sectors, ",jump_count," jumps, ",c.pads.size()," pads")

func _init() -> void:
	for i in Course.Tour.ACTIVE: inspect(Course.new(i))
	print("GRAPH ",checks," checks, ",bad," failures")
	quit(1 if bad else 0)
