extends SceneTree
## Quick-race integration, per-car design goals and five rivals. Only the player's
## controls are scripted. Runs at the same fixed tick rate as the build.
const Race = preload("res://race/race.gd")
const Course = preload("res://race/course.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Pilot = preload("res://tests/pilot.gd")
const Profile = preload("res://core/profile.gd")
const DT := 1.0/120.0
var checks := 0
var failures := 0


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	run.call_deferred()


func expect(test: bool, what: String) -> void:
	checks += 1
	if not test:
		failures += 1
		push_error(what)


func start_race() -> Race:
	var race := preload("res://race/race.tscn").instantiate() as Race
	root.add_child(race)
	race.set_physics_process(false)
	race.input_enabled = false
	return race


func lesson(n: int) -> void:
	Profile.mode = Profile.SCHOOL
	Profile.lesson = n
	Profile.cars[0] = Profile.CAPTAINS[n]
	var race := start_race()
	var d := race.drivers[0]
	expect(race.drivers.size()==1 and Profile.track==0 and Profile.laps==1,"Lesson setup")
	for tick in 15000:
		if tick%8==0:
			Pilot.command(d,race.props,0)
			if n==1: d.input.boost = d.distance>452
			if n==4 and d.speed>31.:
				d.input.drift = true
				d.input.steer = .36
		race._physics_process(DT)
		if race.finished: break
	print("Lesson ",n," ",Profile.format_time(race.elapsed)," ",race.overlay.title)
	expect(race.success and (Profile.certificates & (1<<n))!=0,"Lesson completion %d"%n)
	expect(Profile.best("lap",0)==0 and Profile.medals[0]==0,"Training records kept separate")
	race.queue_free()
	await process_frame


func paint_drive(model:int,slot:int) -> void:
	var job:Dictionary=Profile.Unlocks.DESIGN_TASKS[model][slot-1]
	var n:int = job.track
	Profile.track=n
	Profile.cars[0]=model
	Profile.mode=Profile.TRIAL if job.kind==Profile.Unlocks.CLOCK else Profile.QUICK
	Profile.difficulty=job.get("level",0)
	Profile.settings.laps=3
	var initial:=Profile.paint_count(model)
	var race:=start_race()
	var p := race.drivers[0]
	var impacts := 0
	var clips := 0
	var peak := 0.
	var debug_hits := OS.get_cmdline_user_args().has("--trace")
	var max_ticks:=maxi(54000,ceili(race.course.length_m*Profile.laps/(34.*DT)))
	for tick in max_ticks:
		if tick%8==0:
			var goal:=7 if job.skill=="rings" else (11 if job.skill=="drift_seconds" else 3)
			Pilot.command(p,race.props,goal,n in [7,14,62])
		var air := p.flight>=0.
		var link := p.road_id
		var pickups := p.wheels
		var prev := p.collision
		var m := p.rig.position
		race._physics_process(DT)
		var step := m.distance_to(p.rig.position)
		if p.collision>prev:
			impacts+=1
			if debug_hits:
				print("%5.1f s   %5.0f m  link %d   other %d   lane %.2f   angle %.2f   speed %.2f"%[race.elapsed,p.distance,p.road_id,p.contact_slot,p.lane,p.heading,p.speed])
		if debug_hits and (link!=p.road_id or pickups!=p.wheels):
			print("  Link %d at %.2f sec x%.1f keys%d wall%.2f fuel%.1f"%[p.road_id,race.elapsed,p.lane,p.wheels,p.wall_time,p.nitro])
		if debug_hits and air!=(p.flight>=0.):
			print("  Jump %.2fs %s id%d x%.1f side%.1f head%.1f speed%.1f %s"%[race.elapsed,"land" if air else "lift",p.road_id,p.lane,p.lateral_speed,rad_to_deg(p.heading),p.speed,str(p.sequence.grade)])
		if step>4.:
			clips+=1
			if debug_hits: print("  Step %.2f t%.2f missed%d falls%d"%[step,race.elapsed,p.missed_jumps,p.reentry])
		peak = maxf(step,peak)
		if race.finished: break
	var report := "%02d %s / %s  %s  P%d  rings %d  moves %d   %s   %d hits  max step %.2f"%[n,Course.ALL_NAMES[n],Vehicle.NAMES[p.model],Profile.format_time(p.finish),p.rank,p.rings,p.tricks,Profile.Unlocks.paint_hint(model,slot),impacts,peak]
	print(report,"   rails ",p.rail_contacts,"  cars ",p.car_contacts)
	if debug_hits:
		for d in race.order:
			print(d.rank," ",Vehicle.NAMES[d.model]," ",Profile.format_time(d.finish),"  metres ",roundi(d.distance),"   boosts ",snappedf(d.boost_seconds,.1),"  jumps ",d.air_count)
	expect(race.finished and p.finish>0. and p.finish<max_ticks*DT,"Complete "+report)
	expect(Profile.paint_open(model,slot) and Profile.paint_count(model)==initial+1,"Gain exactly one paint %s"%Course.ALL_NAMES[n])
	expect(race.overlay.visible and not race.overlay.summary.contains(Profile.Designs.title(model,slot)) and race.overlay.reveal==null,"Show results before paint %s"%Course.ALL_NAMES[n])
	expect(race.overlay.prizes.has({kind="paint",model=model,id=slot}),"Award paint %s"%Course.ALL_NAMES[n])
	for i in race.overlay.prizes.size():
		expect(race.overlay.buttons.size()==1 and race.overlay.buttons[0].text=="CONTINUE","One explicit action before award")
		race.action("Continue")
		expect(race.overlay.next_prize==i+1 and race.overlay.reveal.visible,"Show prize in order")
	expect(race.order.size()==(1 if Profile.mode==Profile.TRIAL else 6) and race.cameras[0].transform.is_finite() and clips==0,"Continuity "+report)
	expect(race.overlay.buttons.size()==3 and race.overlay.buttons[1].text=="SELECT TRACK","Debrief actions %s"%Course.ALL_NAMES[n])
	race.queue_free()
	await process_frame


func run() -> void:
	var start := Time.get_ticks_msec()
	var args := OS.get_cmdline_user_args()
	var single:=args.has("--car")
	if not single or "--graduate" in args:
		for i in Profile.LESSONS.size():await lesson(i)
		expect(Profile.certificates==31,"All five lessons")
		expect(Profile.licensed(32) and Profile.licensed(3) and Profile.Unlocks.count(Profile.records)==2,"Only the two school cars")
	var models:=Profile.CAPTAINS.duplicate()
	if args.has("--reverse"):models.reverse()
	for model in models:
		if single and model!=int(args[args.find("--car")+1]):continue
		expect(Profile.licensed(model),"Starting car available")
		await paint_drive(model,1)
	if not single:
		for model in Profile.Fleet.NAMES.size():
			expect(Profile.paint_count(model)==int(model in Profile.CAPTAINS),"Independent collection")
		await paint_drive(28,2)
		expect(Profile.paint_count(28)==2 and not Profile.licensed(35),"Trial unlock is local")
		if args.has("--checkpoint") and failures==0:
			expect(Profile.save_progress() and Profile.records.save("user://qa-paint-start.cfg")==OK,"Save a real quick race profile")
	print(checks," training and race checks, ",failures," failures in ",Time.get_ticks_msec()-start," ms")
	quit(1 if failures>0 else 0)
