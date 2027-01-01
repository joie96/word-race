extends SceneTree
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Profile = preload("res://core/profile.gd")
var bad := 0
var checks := 0
var count := 0
var least := Vector2(INF,INF)

func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		if bad<15: push_error(what)


func jump(c: Course, edge: Course.Road, long_jump: bool,model: int) -> Vector4:
	var d := Driver.new(c,0,model,true,true)
	var msg := "%s %d "%[Course.KEYS[c.id],edge.id]+str(long_jump)+" model "+str(model)+" "
	c.start_switches(true)
	d.distance = edge.at(maxf(0.,edge.length-37.))
	d.road_id = edge.id
	d.speed = 76.
	d.nitro = d.tank_capacity
	d.input.gas = 1.
	d.steering_help = 0
	var prev := d.pose()
	var fired := false
	var smooth := true
	var apex := -INF
	var initial := 0.
	var before := 0.
	var after := 0.
	var peak := 0.
	for i in 750:
		if d.flight<0.:
			d.input.steer = d.aim_at(edge,edge.local_m(d.distance),0.)
		else:
			d.input.steer = 0.
			var timer:=d.jump.elapsed
			d.input.roll = -float(timer>.114 and timer<.114+TAU/d.air.ROLL_RATE)
			if not fired:
				fired = true
				initial = d.lip_speed
				expect(d.speed==initial and absf(initial-76.)<12.,msg+"no gate speed snap")
				expect(d.sequence.active>=0,msg+"prompt through lip")
			apex=maxf(apex,d.jump.altitude)
			if d.jump.vertical>0.: before+=1./120.
			if d.jump.vertical<0.: after+=1./120.
		# Give both cars the same approach and launch. Only the time
		# spent on NitroX after leaving the lip can change the range.
		d.input.boost = fired and long_jump
		d.step(1./120.,(i+1)/120.)
		var t := d.pose()
		peak=maxf(peak,t.origin.distance_to(prev.origin))
		smooth = smooth and t.origin.distance_to(prev.origin)<2. and prev.basis.y.dot(t.basis.y)>.94 and t.is_finite()
		prev = t
		if fired and d.flight<0: break
	var duration := d.air_time
	expect(fired and d.flight==-1 and d.landed>0.,msg+"touchdown")
	expect(apex>0. and before>.1 and after>.1 and d.speed>45.,msg+"ballistic motion")
	expect(smooth,msg+"smooth step "+str(peak))
	expect(d.tricks==1 and d.air.safe and d.air.impact_angle<.4,msg+"roll "+str(duration))
	expect(d.road_id==c.roads[edge.choice(0.,long_jump)].exits[0] and d.launch_long==long_jump,msg+"target")
	least[int(long_jump)]=minf(least[int(long_jump)],duration)
	expect(duration>1.2 and duration<3.,msg+"stunt window")
	if c.id==0 and edge.exits[0]==2:
		expect(absf(duration-(2.36 if long_jump else 2.17))<.13,msg+"reference timing")
	if c.id==1 and long_jump: expect(absf(duration-2.55)<.15,msg+"high drop")
	count+=1
	return Vector4(initial,d.jump.travelled,d.speed,d.boost_seconds)


func charge(c: Course) -> void:
	var pilot := preload("res://tests/pilot.gd")
	var streak := Driver.new(c,0,1,true,true)
	var r:=c.roads[c.first]
	# Repeat a clean run down the same ramp on one driver's scorecard.
	for j in 3:
		streak.distance = r.at(r.length-86.)
		streak.road_id = r.id
		streak.speed=74.
		streak.lane=0.
		streak.heading=0.
		streak.lateral_speed=0.
		streak.input.gas=1.
		streak.input.roll=0.
		streak.input.flip=0.
		for tick in 610:
			if streak.flight>=0.:
				streak.input.steer=0.
				pilot.perform(streak)
			else: streak.input.steer=streak.aim_at(r,r.local_m(streak.distance),0.)
			streak.step(1./120.,(j*610+tick)/120.)
			if streak.combos>j: break
		expect(streak.combos==j+1 and streak.sequence.qualified,"physical rotation "+str(j))
		expect(streak.surge>0. if j==2 else streak.cells==j+1,"Clean landing "+str(j))
	streak.nitro = 0.
	streak.collect(0)
	expect(is_equal_approx(streak.nitro,4.75*streak.charge_rate),"Double charge")


func tour(c: Course,level: int) -> void:
	Profile.difficulty = level
	var d := Driver.new(c,1,(level+c.id)%4,false,true)
	var contacts := 0
	var longest := 0.
	var before := d.pose()
	for i in 18000:
		d.think(1./120.,i/120.,[d])
		var prev := d.collision
		d.step(1./120.,(i+1)/120.)
		if d.collision>prev: contacts += 1
		var m := d.pose()
		longest = maxf(longest,before.origin.distance_to(m.origin))
		before = m
		if d.finish: break
	print("%s %d  %.2f sec  %d rails  %.2f step  %d tricks  %d pads"%[Course.KEYS[c.id],level,d.finish,contacts,longest,d.tricks,d.pad_count])
	expect(d.finish>0 and d.finish<150. and longest<3.,Course.KEYS[c.id]+" lap")
	expect(contacts<15,Course.KEYS[c.id]+" contacts")


func both(c:Course,edge:Course.Road,model:int) -> void:
	var high:=jump(c,edge,true,model)
	var low:=jump(c,edge,false,model)
	expect(is_equal_approx(high.x,low.x) and high.y>low.y and high.z>low.z+8. and high.w>low.w,
		"thrust separation %d:%d model %d"%[c.id,edge.id,model])


func _initialize() -> void:
	Profile.loaded = true
	Profile.laps = 1
	Profile.testing = true
	var strips := "--strips" in OS.get_cmdline_user_args()
	for i in Course.NAMES.size():
		var c := Course.new(i)
		if i==0 and not strips: charge(c)
		for edge in c.roads:
			if edge.action!="ramp": continue
			if not strips: both(c,edge,(count/2)%37)
			elif edge.induction>0.:
				for model in Driver.Vehicle.NAMES.size(): both(c,edge,model)
		if not strips:
			for level in [0,2]: tour(c,level)
	if strips:
		expect(count==12*37*2,"all launch strips")
		print("Shortest low/high ",least)
	print("MOTION ",count," jump exits, ",checks," checks, ",bad," failures")
	quit(1 if bad else 0)
