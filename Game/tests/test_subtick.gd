extends "res://tests/showcase.gd"
## Render-only projection must not feed back into the next input, overlap
## correction, landing, camera switch or time trial sample.
const Motion = preload("res://race/presentation.gd")
var checks := 0
var trace := false
var repeated := 0


func verify(ok: bool,caption: String) -> void:
	checks+=1
	if ok: return
	if failures<8: push_error(caption)
	failures+=1


func boundaries() -> void:
	var subject := Node3D.new()
	var m := Motion.new()
	m.watch(subject)
	var p := Transform3D(Basis(Vector3.RIGHT,.025), Vector3(.42,.07,.17))
	subject.transform=p
	m.record(DT)
	m.show_at(.8)
	verify(subject.transform==p,"First frame")
	var q := p*p
	subject.transform=q
	m.record(DT)
	m.show_at(.5)
	var half := subject.transform
	verify(half.origin.is_equal_approx(q.origin+(q.origin-p.origin)*.5),"Starts at current pose")
	m.show_at(.5)
	verify(subject.transform==half,"No drift on duplicate display frames")
	m.show_at(1.)
	verify(subject.basis.is_equal_approx((p*q).basis),"Extrapolated orientation")
	m.restore()
	verify(subject.transform==q,"Restore exact fixed-step transform")
	subject.position = Vector3(571.,300.,711.)
	var cut := subject.transform
	m.record(DT)
	m.show_at(.5)
	verify(subject.transform==cut,"No sweep from old camera or previous position")
	m.restore()
	subject.hide()
	m.record(DT)
	subject.show()
	subject.position += Vector3.RIGHT*.5
	cut=subject.transform
	m.record(DT)
	m.show_at(.75)
	verify(subject.transform==cut,"No hidden motion")
	m.restore()
	subject.free()


func pass_race(car_id: int,mode: int,flags: PackedStringArray) -> void:
	# Isolate this one edge landing from the changing opponent grid.
	# In traffic the same steering input lands several metres inside the rail.
	var graze := "grazing" in flags
	var race := new_race(0,car_id,graze)
	var d:=race.drivers[0]
	var cam:=race.cameras[0]
	var motion:=race.presentation
	cam.mode=mode
	var last := Transform3D()
	var next := Transform3D()
	var last_step := Vector3.ZERO
	var compared := 0
	var actual_loss := 0.
	var before_loss := 0.
	var peak := 0.
	var worst := 0
	var largest := 0.
	var turns := 0
	var on_rail := false
	for i in 2300:
		if i%8==0:
			Pilot.replay(d,race.props,flags)
			if graze and d.flight>=0.: d.input.roll=0.
		if "cuts" in flags:
			d.input.look_back=i>=366 and i<576
			d.input.camera_tap=i in [304,628,717]
			d.input.recover_tap=i in [1922]
		var lane_before := d.lane
		race._physics_process(DT)
		if graze and d.air.contact_age<.18 and d.scrape>0.:
			on_rail=true
			verify(absf(lane_before-d.lane)<.17,"Glide off the landing guard without snapping across the lane")
		var real := cam.transform
		var body := d.rig.transform
		var step:=real.origin-last.origin
		var change:=step.length()
		if i>3 and change<1.3 and last_step.length()<1.3 and d.reset_cooldown<2.:
			var error:=real.origin.distance_to(next.origin)
			actual_loss+=error
			before_loss+=change
			compared+=1
			if error>peak:
				worst=i
				peak=error
				if trace and error>.07: print("worst ",mode," ",i," vel ",step," prev ",last_step," offset ",error," speed ",d.speed," collision ",d.collision," flight ",d.flight," land ",d.landed," lip ",d.road_id)
		motion.record(DT)
		motion.show_at(.75)
		if change>1.3 or d.reset_cooldown>=2.:
			verify(cam.transform==real,"No motion at camera cut or respawn")
			turns+=1
		motion.show_at(.21)
		var screen := cam.transform
		motion.show_at(.21)
		verify(cam.transform==screen,"Never integrate rendered pose")
		motion.show_at(1.)
		next = cam.transform
		var delta := (d.rig.position-body.origin)-(cam.position-real.origin)
		if d.contact_this_step and d.collision<.26 and d.flight<0. and d.missed_time<=0. and change<1.3:
			# The second impulse may be acoustically silent but the rendered
			# body and view must both leave the contact at the new velocity.
			verify(delta.length()<.001,"A second impact updates both render velocities")
			repeated+=1
		if d.air.contact_age==0. and d.missed_time<=0.:
			verify(delta.length()<.001,"Body and camera leave the contact patch together")
			verify(absf((d.rig.position-body.origin).dot(d.pose().basis.y))<.001,"Never project under the landing surface")
		if d.flight>=0. and d.air_time*(1.-d.flight)<DT:
			var last_air := d.rig.transform
			motion.show_at((1.-d.flight)*d.air_time/DT)
			var slide := last_air.origin-d.rig.position
			var tangent := d.jump.receiving
			var reach := 1.-(1.-d.flight)*d.air_time/DT
			verify(d.rig.basis.is_equal_approx(last_air.basis),"Stop airborne rotation at the deck")
			verify(absf(slide.dot(tangent.y))<.00028,"Stop falling at the deck")
			verify(absf(-slide.dot(tangent.z)-d.jump.rate*DT*reach)<.00028,"Keep advancing along the deck")
		largest=maxf(largest,delta.length())
		verify(cam.transform.is_finite() and d.rig.transform.is_finite(),"Invalid placement")
		motion.restore()
		verify(d.rig.transform==body and cam.transform==real,"Rendering changed physical state")
		last_step=step
		last=real
	var report := "%s, view %d, cuts %d, mean %.5f vs %.5f m, peak %.3f at %d, relative %.3f"%[flags,mode,turns,actual_loss/compared,before_loss/compared,peak,worst,largest]
	print(report)
	verify(actual_loss<before_loss*.15 and peak<.5,"Camera phase "+report)
	if "cuts" in flags: verify(turns>=5,"Rear view and camera cycle")
	if "bank" in flags: verify(d.tricks>0 and d.failed_landings==0,"Angled landing")
	if "crash" in flags: verify(d.failed_landings>0,"Overturned landing")
	if "miss" in flags: verify(d.missed_jumps>0,"Missed jump")
	if graze: verify(on_rail and d.missed_jumps==0 and d.failed_landings==0,"Touch the rail on an upright landing")
	current_scene=null
	race.free()


func successive_contacts() -> void:
	# Don't depend on two opponents choosing the right racing line on
	# the same tick. Feed two impacts to the real contact handler.
	var race := new_race(0,1,true)
	var d := race.drivers[0]
	var cam := race.cameras[0]
	var motion := race.presentation
	d.input.gas = 1.
	for i in 224:
		race._physics_process(DT)
		var impact := i in [220,223]
		if impact:
			var side := 1. if i==220 else -1.
			var timer := d.collision
			d.hit(.16,side,2,Vector2(side,0.),13.)
			verify(d.contact_this_step,"Each impact changes the current step")
			if i==223:
				verify(timer>0. and timer<.26 and d.collision==timer,"Second hit during effect cooldown")
				repeated+=1
		motion.record(DT)
		if impact:
			var body := d.rig.position
			var eye := cam.position
			motion.show_at(1.)
			var shift := d.rig.position-body
			verify(shift.distance_to(cam.position-eye)<.001,"Both projections use the same second impulse")
			verify(absf(shift.length()-d.speed*d.Dynamics.ROAD_RATE*DT)<.001,"Project the reduced speed after each impact")
			motion.restore()
	current_scene=null
	race.free()


func run() -> void:
	trace=OS.get_cmdline_user_args().has("--trace")
	boundaries()
	Profile.steering[0]=0
	successive_contacts()
	for i in 4:
		pass_race(1,i%3,PackedStringArray([["bank","crash","miss","cuts"][i]]))
		await process_frame
	pass_race(1,2,PackedStringArray(["grazing"]))
	await process_frame
	verify(repeated>0,"successive contacts within a single effect")
	print("Repeated contacts ",repeated)
	print(checks," presentation checks, ",failures," failures")
	await Profile.close_game(self,int(failures>0))
