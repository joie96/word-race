extends SceneTree
## Exercise steering and throttle via the same Driver.step used by the game.
## Also check junctions, head-on contacts and both sides of the lap trigger.
const Profile=preload("res://core/profile.gd")
const Course=preload("res://race/course.gd")
const Driver=preload("res://race/driver.gd")
const Impact=preload("res://race/impact.gd")
const Cam=preload("res://race/chase.gd")
var checks:=0
var bad:=0
var turns:=0
var keys_done:=0
var seams:=0
var gaps:=0
var camera_peak:=0.
var panels:=0
const DT:=1./120.


func check(ok: bool, label: String) -> void:
	checks+=1
	if ok: return
	bad+=1
	if bad<40: push_error(label)


func wheel(c: Course, model: int, side: float, help: int, gear: bool, hz: int, view: Cam=null) -> void:
	var d:=Driver.new(c,0,model,true,true)
	d.steering_help=help
	d.distance=40.
	d.lane=-side*3.4
	var note:=str([c.track_id,model,side,help,gear,hz])+" "
	var turning:=true
	var saw:=false
	var peak:=-1.
	var dt:=1./hz
	var before:=d.pose().origin
	# The two branches can have different local axes at the same vertex.
	# Measure the physical chassis in world space, just as Chase does.
	var last:=d.pose().basis.z
	var swing:=0.
	var jump:=0.
	var max_heading:=0.
	for i in 5*hz:
		d.input.gas=0. if turning and gear else (.52 if turning else .42)
		d.input.steer=side if turning else 0.
		d.input.brake=1. if turning and gear else 0.
		d.step(dt,dt*(i+1))
		if absf(d.heading)>2.98: turning=false
		max_heading=maxf(max_heading,absf(d.heading))
		saw=saw or d.wrong_way
		var axis:=(d.pose().basis*Basis(Vector3.UP,-d.heading)).z
		swing=maxf(swing,last.angle_to(axis))
		last=axis
		var point:=d.pose().origin
		jump=maxf(jump,point.distance_to(before)*hz)
		before=point
		peak=maxf(peak,d.distance)
		if view:
			var old:=view.transform.basis
			view.follow(d,dt,i==0)
			if i>0:camera_peak=maxf(camera_peak,rad_to_deg(old.get_rotation_quaternion().angle_to(view.transform.basis.get_rotation_quaternion()))*hz)
			if view.arm.z.dot((d.pose().basis*Basis(Vector3.UP,-d.heading)).z)<.999:
				check(false,note+"camera not on chassis")
				break
	check(not turning and saw and d.wrong_way,note+"warning missing "+str([d.distance,d.heading,max_heading]))
	check(d.distance<peak-9. and d.road_velocity()<0. and d.speed>0. and d.reverse_speed==0.,note+"moving against traffic in forward gear")
	check(swing*hz<6. and jump<75. and not d.finish and d.lap==1,note+"discontinuity "+str([swing*hz,jump]))
	d.input.recover_tap=true
	d.step(dt,5.+dt)
	check(not d.wrong_way and absf(d.heading)<.16 and d.reverse_speed==0.,note+"recovery")
	turns+=1


func timing(c: Course) -> void:
	var d:=Driver.new(c,0,1,true,true)
	d.heading=PI
	d.distance=4.
	d.speed=25.
	d.input.gas=.25
	for i in 116:d.step(DT,(i+1)*DT)
	check(d.wrong_way and d.distance< -9. and d.road_id==c.last and d.lap==1 and not d.last_lap,"wrong across grid "+str(c.track_id))
	d.input.recover_tap=true
	d.step(DT,1.)
	d.input.recover_tap=false
	d.input.gas=.8
	for i in 118:d.step(DT,1.+(i+1)*DT)
	check(not d.wrong_way and d.distance>0. and d.lap==1 and d.last_lap==0.,"grid recross "+str(c.track_id))
	d=Driver.new(c,0,0,true,true)
	d.distance=c.length_m-1.
	d.road_id=c.last
	d.speed=20.
	for i in 18:d.step(DT,64.+i*DT)
	var first:=d.last_lap
	check(d.lap==2 and first>64.,"real lap")
	d.heading=PI
	for i in 65:d.step(DT,65.+i*DT)
	d.heading=0.
	d.traversal.reset()
	for i in 114:d.step(DT,66.+i*DT)
	check(d.distance>c.length_m and d.lap==2 and not d.finish and d.last_lap==first,"repeated lap "+str(c.track_id))


func reverse_stop(c: Course,e: Course.Road) -> void:
	if not e.entrance or e.field_m<0. or e.field_m>e.length-9. or not e.entrance.closed(4.):return
	var d:=Driver.new(c,0,1,true,true)
	d.heading=PI
	d.road_id=e.id
	d.distance=e.at(e.field_m+7.)
	d.speed=37.
	d.input.gas=1.
	for i in 45:d.step(DT,4.+i*DT)
	panels+=1
	var note:=str([c.track_id,e.id])+" rear of panel "
	check(d.field_contact==e.entrance and d.road_id==e.id and e.local_m(d.distance)>e.field_m and d.speed<2. and not d.missed_time,note+"cannot pass")
	d.input.steer=1.
	for i in 58:d.step(DT,4.4+i*DT)
	check(d.lane<-.24 and absf(d.heading)<2.78,note+"turn away "+str([d.lane,d.heading,d.speed]))


func boundaries(c: Course) -> void:
	c.start_switches(false)
	for e in c.roads:
		if e.height:continue
		reverse_stop(c,e)
		var d:=Driver.new(c,0,0,true,true)
		d.road_id=e.id
		d.steering_help=0
		d.distance=e.at(.024)
		d.heading=PI
		d.speed=36.
		var old:=d.pose().origin
		var solid:=false
		for k in e.entries:
			var r:=c.roads[k]
			if not r.height and r.sample(r.length).origin.distance_to(e.sample(0.).origin)<.5:solid=true
		d.step(DT,3.)
		var note:=str([c.track_id,e.id,d.road_id])
		if solid:
			check(e.entries.has(d.road_id) and d.missed_time==0. and d.flight<0.,note+" reverse through solid road")
			check(old.distance_to(d.pose().origin)<1. and d.road().id==d.road_id,note+" disconnected backward edge")
			seams+=1
		else:
			check(d.missed_time>0. and d.road_id==e.id and not d.jump.active,note+" wrong-way launch at a drop")
			gaps+=1


func controls(c: Course) -> void:
	var d:=Driver.new(c,0,0,true,true)
	d.input.brake=1.
	for i in 115:d.step(DT,i*DT)
	check(d.reverse_speed>0. and not d.wrong_way,"brief parking manoeuvre")
	for i in 225:d.step(DT,1.+i*DT)
	check(d.wrong_way,"long reverse")
	d.input.brake=0.
	d.input.gas=1.
	for i in 104:d.step(DT,3.+i*DT)
	check(not d.wrong_way,"return to driving")
	for sign_x in [-1.,1.]:
		d=Driver.new(c,0,0,true,true)
		d.distance=63.
		d.heading=PI
		d.input.gas=.28
		d.input.steer=sign_x
		d.speed=7.
		var alerted:=false
		for i in 338:
			if absf(d.heading)<.17:d.input.steer=0.
			d.step(DT,3.+i*DT)
			alerted=alerted or d.wrong_way
		check(alerted and not d.wrong_way and d.road_velocity()>1. and absf(d.heading)<.31,"turn back without reset")
	var a:=Driver.new(c,0,0,true,true)
	var b:=Driver.new(c,1,0,true,true)
	a.distance=40.
	b.distance=56.
	a.speed=45.
	b.speed=45.
	b.heading=PI
	var solver:=Impact.new()
	for i in 65:
		a.step(DT,i*DT)
		b.step(DT,i*DT)
		solver.collide([a,b])
	check(a.car_contacts and b.car_contacts and a.speed<16. and b.speed<16. and b.distance>a.distance,"head-on impact "+str([a.speed,b.speed,a.distance,b.distance]))


# Full key travel at the start of every course. Use the same input a keyboard
# sends. In particular this must work without feathering the throttle.
func keyboard(c: Course,slot: int) -> void:
	for model in [slot%37,(slot*13+1)%37,16]:
		for side in [1.,-1.]:
			for mode in 6:
				var d:=Driver.new(c,0,model,true,true)
				d.steering_help=3 if mode%2==1 else 0
				d.distance=40.
				d.lane=0. if mode<4 else -side*4.2
				d.speed=0. if mode<2 else (4.1 if mode<4 else 9.)
				var end_turn:=-1
				var warned:=false
				var peak:=d.distance
				var valid:=true
				for frame in 540:
					d.input.gas=1.
					d.input.steer=side if end_turn<0 else 0.
					d.step(DT,DT*frame)
					peak=maxf(d.distance,peak)
					if end_turn<0 and absf(d.heading)>2.98:end_turn=frame
					warned=warned or d.wrong_way
					if not d.pose().is_finite() or not is_finite(d.road_velocity()) or d.lap!=1 or d.finish!=0.:
						valid=false
						break
					if end_turn>0 and frame>=end_turn+94:break
				var label:=str([c.track_id,model,side,mode])
				check(valid and end_turn>0 and warned and d.distance<peak-2. and d.road_velocity()<0.,"full lock keyboard turn "+label)
				keys_done+=1


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.settings.shake=0
	Profile.laps=3
	run.call_deferred()


func run() -> void:
	var base:=Course.new(0)
	var view:=Cam.new()
	root.add_child(view)
	controls(base)
	var all:=OS.get_cmdline_user_args().has("--all")
	var models:=range(37) if all else [0,1,16,22,28]
	for model in models:
		for side in [-1.,1.]:
			for hz in [60,120,240]:
				for gear in [false,true]:
					wheel(base,model,side,3 if hz==120 else 0,gear,hz,view if hz==120 else null)
	check(camera_peak<305.,"camera peak "+str(camera_peak))
	view.free()
	var ids: Array=Course.Tour.ACTIVE if all else [0,1,5,7,9,30,57,64,94]
	var with_keys:=OS.get_cmdline_user_args().has("--keyboard")
	for id in ids:
		var course:=Course.new(id)
		if with_keys:keyboard(course,ids.find(id))
		timing(course)
		boundaries(course)
		for side in [-1.,1.]:wheel(course,16,side,0,false,120)
	if with_keys:
		check(keys_done==ids.size()*36,"full keyboard sweep")
		print("Keyboard turns ",keys_done," over ",ids.size()," grids")
	check(panels>0, "missing closed rear panels")
	print("U-TURN ",panels," rear panels, ",turns," turns, ",seams," continuous joins, ",gaps," exposed edges, peak camera degrees/s ",camera_peak,", ",checks," checks, ",bad," failures")
	quit(int(bad>0))
