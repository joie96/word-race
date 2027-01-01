extends SceneTree
## Measure the real car using only pedals, steering and standard pickups.
## Compare stopping distance and corner radius within groups of equal mass.
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Fleet = preload("res://race/fleet.gd")
const Profile = preload("res://core/profile.gd")
const Lab = preload("res://tests/lab.gd")
const DT := 1./120.
const ENTRY := 200./3.6
var checks := 0
var failures := 0
var pairs := PackedInt32Array([0,0,0,0,0])


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if failures<12: push_error(reason)
	failures+=1


func car(c: Course,n: int) -> Driver:
	var d := Driver.new(c,0,n,true,true)
	d.steering_help = 0
	return d


func measure(c: Course,n: int) -> Array:
	var d := car(c,n)
	var label: String = Fleet.NAMES[n]
	var accel := -1.
	d.input.gas=1.
	for i in 3600:
		d.step(DT,(i+1)*DT)
		if accel<0. and d.speed>=ENTRY: accel=(i+1)*DT
		if d.speed==d.vmax: break
	var top := d.speed
	expect(top==d.vmax and accel>0.,label+" reaches top speed")
	d=car(c,n)
	d.speed=ENTRY
	d.input.brake=1.
	for i in 320:
		d.step(DT,(i+1)*DT)
		if d.speed==0.: break
	var stop := d.distance
	expect(d.speed==0. and stop>25. and stop<45.,label+" full stop")
	d=car(c,n)
	d.speed=74.
	d.input.gas=1.
	d.input.steer=1.
	for i in 60: d.step(DT,(i+1)*DT)
	var radius := d.speed*Driver.Dynamics.ROAD_RATE/d.steering_rate
	expect(radius>35. and radius<89. and not d.drift,label+" corner radius")
	d=car(c,n)
	d.nitro=0.
	d.collect(0)
	var ring := d.nitro
	d.surge=1.
	d.collect(1)
	expect(is_equal_approx(d.nitro,3.*ring),label+" double ring")
	d.surge=0.
	for j in range(2,100): d.collect(j)
	var capacity := d.nitro
	expect(capacity==d.tank_capacity,label+" tank capacity")
	d.speed=top
	d.input.gas=1.
	d.input.boost=true
	var peak := top
	for i in 960:
		d.step(DT,(i+1)*DT)
		peak=maxf(peak,d.speed)
		if d.nitro==0.: break
	expect(d.nitro==0. and d.boost_seconds>2. and peak>top+18.,label+" full-tank boost")
	return [top*3.6,stop,accel,radius,capacity,ring,d.boost_seconds,peak*3.6]


func compare(i: int,j: int,a: Array,b: Array) -> void:
	var x: Dictionary=Fleet.RATINGS[i]
	var y: Dictionary=Fleet.RATINGS[j]
	var label := "%d and %d "%[i,j]
	if x.speed>y.speed:
		pairs[0]+=1
		expect(a[0]>b[0]+4.,label+"quicker on the straight")
	if x.acceleration>y.acceleration:
		pairs[2]+=1
		expect(a[2]<b[2]-.1,label+"reaches 200 km/h earlier")
	if Fleet.WEIGHT[i]==Fleet.WEIGHT[j]:
		if x.braking>y.braking:
			pairs[1]+=1
			expect(a[1]<b[1]-.97,label+"shorter braking distance at the same mass")
		if x.handling>y.handling and absf(wheelbase(i)-wheelbase(j))<.32:
			pairs[3]+=1
			expect(a[3]<b[3],label+"tighter line at equal weight and similar wheelbase")
	if x.boost>y.boost:
		pairs[4]+=1
		expect(a[4]>b[4] and a[5]>b[5] and a[5]/a[4]>b[5]/b[4],label+"bigger tank, faster recharge")
		expect(a[6]>b[6] and a[7]-a[0]>b[7]-b[0]+1.,label+"longer jet, more extra speed")


func wheelbase(i: int) -> float:
	return Fleet.FRONT_AXLE[i]+Fleet.REAR_AXLE[i]


func _initialize() -> void:
	Profile.testing=true
	Profile.loaded=true
	Profile.laps=1
	Profile.mode=Profile.TRIAL
	var c:=Lab.straight()
	var rows := []
	for i in Fleet.NAMES.size():
		var fields: Dictionary=Fleet.RATINGS[i]
		expect(fields.size()==5 and fields.has_all(["speed","braking","acceleration","handling","boost"]), "five ratings")
		for v in fields.values(): expect(v is int and v in range(1,7),"1..6")
		var values := measure(c,i)
		rows.append(values)
		print("BENCH %d "%i,("%.2f %.3f %.4f %.3f %.2f %.4f %.4f %.2f"%values))
	for i in rows.size():
		for j in rows.size(): compare(i,j,rows[i],rows[j])
	expect(rows[35]==rows[1] and rows[36]==rows[25],"team liveries drive identically")
	for count in pairs: expect(count>=30,"enough comparative runs")
	print("Attribute pairs ",pairs)
	print("Ratings ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
