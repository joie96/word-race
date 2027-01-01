extends SceneTree
## Exercise the same keyboard polling and shared race loop used by local players.
const Race = preload("res://race/race.gd")
const Controls = preload("res://race/controls.gd")
const Pilot = preload("res://tests/pilot.gd")
const Driver = preload("res://race/driver.gd")
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const DT := 1./120.
var failures := 0
var checks := 0


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.settings.laps = 1
	run.call_deferred()


func expect(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)


func send_key(code: Key, pressed: bool) -> void:
	if Input.is_key_pressed(code)==pressed: return
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func race_for(track: int, mode: int, count: int, difficulty: int) -> Race:
	Profile.mode = mode
	Profile.players = count
	Profile.track = track
	Profile.difficulty = difficulty
	var race := preload("res://race/race.tscn").instantiate() as Race
	root.add_child(race)
	race.set_physics_process(false)
	race.countdown = -.001
	return race


func keyboard() -> void:
	var all := [Controls.new(),Controls.new(),Controls.new(),Controls.new()]
	for idx in 4:
		var codes: Array = Controls.KEYS
		for code in [codes[0],codes[2],codes[4],codes[5],codes[6],codes[7],codes[8],codes[11]]:
			send_key(code,true)
		for j in 4:
			var c: Controls = all[j]
			c.poll(j,4,Controls.Seating.KEYBOARD if idx==j else 8+j)
			if idx==j:
				expect(c.gas>0 and c.steer<0 and c.drift and c.boost and c.look_back,"Active bindings P%d"%idx)
				expect(c.camera_tap and c.flip==1 and c.roll==-1,"Keyboard impulses P%d"%idx)
				c.poll(j,4,Controls.Seating.KEYBOARD if idx==j else 8+j)
				expect(not c.camera_tap and c.flip==1. and c.roll==-1.,"Continuous two-axis air control P%d"%idx)
			else:
				expect(not c.gas and not c.steer and not c.drift and not c.boost and not c.camera_tap,"Independent P%d"%j)
		for code in codes: send_key(code,false)
	var old := Controls.new()
	for code in [KEY_O,KEY_P,KEY_T,KEY_W]: send_key(code,true)
	old.read(0,1)
	expect(old.gas==1 and old.boost and old.camera_tap and old.flip==1,"Classic PC keys")
	for code in [KEY_O,KEY_P,KEY_T,KEY_W]: send_key(code,false)


func timeout() -> void:
	var race := race_for(0,Profile.MULTI,2,0)
	var second := race.drivers[1]
	second.input.pad = 3
	race.controller_changed(3,false)
	expect(race.overlay.visible and race.overlay.summary.contains("disconnected"),"Pause on controller disconnect")
	race.action("Continue")
	second.distance = race.course.length_m-.03
	second.speed = 74.
	race.elapsed = 45.
	race._physics_process(DT)
	expect(second.rank==1 and second.finish>0 and not race.finished,"P2 first across the line")
	expect(race.remaining>29 and race.remaining<=30,"Countdown starts")
	race.pause_race()
	var before := race.remaining
	for j in 90: race._physics_process(DT)
	expect(before==race.remaining,"Paused timer")
	race.action("Continue")
	var crossing := second.finish
	var meters := second.distance
	var position := second.rig.position
	for j in 120: race._physics_process(DT)
	expect(second.rig.visible and second.rig.position.distance_to(position)>50 and second.speed<74.,"Car coasts beyond finish")
	expect(second.finish==crossing and second.distance==meters and not race.huds[1].watching,"Timing stays locked during rollout")
	for j in 120: race._physics_process(DT)
	expect(not second.rig.visible and race.huds[1].watching==race.drivers[0],"P2 watches P1")
	expect(race.cameras[1].cull_mask==race.cameras[0].cull_mask and race.cameras[1].mode==1,"Correct spectator camera and ring layer")
	for j in 3361: race._physics_process(DT)
	expect(race.finished and race.overlay.title=="PLAYER 2 WINS","P2 wins local race")
	expect(Profile.medals[0]==0 and Profile.best("lap",0)==0,"DNF does not win a medal")
	race.queue_free()
	await process_frame
	race = race_for(1,Profile.QUICK,1,0)
	race.elapsed = Course.LIMITS[1]-.02
	for i in 4: race._physics_process(DT)
	expect(not race.finished and not race.overlay.visible,"Paint time limit cannot interrupt an ordinary race")
	race.queue_free()
	await process_frame


func check_radar(race: Race) -> void:
	# Several simulation steps can arrive before _process on a slow frame.
	# Each HUD should consume the last positions and reuse its original dots.
	expect(race.hud_pending,"More than one physics tick queues a presentation")
	var pins := race.huds[2].markers.duplicate()
	race._process(DT*2.)
	expect(not race.hud_pending,"One presentation consumes all pending updates")
	for hud in race.huds:
		var base := hud.map_base
		var active := race.drivers.find(hud.driver)
		expect(hud.markers.size()==race.drivers.size() and base.get_child_count()==race.drivers.size(),"One marker per car")
		expect(base.get_child(-1)==hud.markers[active] and hud.markers[active].local_car,"Local driver on top")
		for factor: float in [.61,1.,1.76]:
			var offset := Vector2(63.,411.)*factor
			hud.minimap(offset,factor)
			for i in race.drivers.size():
				var car := race.drivers[i]
				var dot := hud.markers[i]
				var expected := offset+base.point(car.rig.position)*factor
				expect((base.transform*dot.position).distance_to(expected)<.001,"Scaled map aligns with car")
				expect(dot.visible==(car.finish<=0.),"Hide only finished drivers on active map")
				expect(dot.local_car==(i==active),"Player-specific marker size")
	expect(pins==race.huds[2].markers,"The same dots survive every update")


func spectators() -> void:
	var race := race_for(2,Profile.MULTI,4,0)
	race.elapsed = 48.
	race.input_enabled = false
	for i in 4:
		race.drivers[i].distance = race.course.length_m-[.1,490.,307.,633.][i]
		race.drivers[i].speed = 64.
		race.drivers[i].input.gas = 1.
	for j in 246: race._physics_process(DT)
	check_radar(race)
	var hud := race.huds[0]
	expect(hud.watching==race.drivers[2] and race.drivers[2].rank==2,"Follows best active local driver")
	expect(race.cameras[0].cull_mask==9 and race.cameras[0].transform.is_finite(),"Watching third player in split view")
	if DisplayServer.get_name()!="headless":
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(ProjectSettings.globalize_path("res://../Build/Previews/spectators.jpg"),.96)
		expect(not hud.map_base.is_visible_in_tree() and race.huds[2].map_base.is_visible_in_tree(),"Spectator map hidden independently")
	race.drivers[1].distance = race.course.length_m-80.
	race.drivers[2].input.camera_tap = true
	race._physics_process(DT)
	expect(hud.watching==race.drivers[2] and race.cameras[0].mode==1,"Stable shot during an overtake and target view switch")
	race.drivers[2].distance = race.course.length_m-.01
	race._physics_process(DT)
	expect(hud.watching==race.drivers[1] and race.cameras[0].cull_mask==5,"Spectator follows next active racer")
	race.drivers[1].distance = race.course.length_m-.01
	race.drivers[3].distance = race.course.length_m-.01
	race._physics_process(DT)
	expect(race.finished and race.overlay.visible,"Simultaneous last finish")
	race.queue_free()
	await process_frame


func local_lap(id: int, level: int, steering: bool) -> void:
	Profile.steering[0] = 1 if steering else 0
	var race := race_for(id,Profile.QUICK,1,level)
	var d := race.drivers[0]
	var impacts := 0
	var guard := false
	var max_command := 0.
	var trace_stops := "--stops" in OS.get_cmdline_user_args()
	var last_report := 0.
	# Press during the last half beat between one and green.
	race.countdown = 3.
	for tick in 360:
		if tick==319: send_key(KEY_W,true)
		race._physics_process(DT)
	var budget := maxi(20400,ceili(race.course.length_m/(34.*DT)))
	for j in range(budget):
		if steering and j%8==0:
			# Short keyboard presses at 15 Hz. No teleportation or use of AI state.
			var aim := 0.
			var pickup := race.props.locations.bsearch(Vector2(d.distance-1.6,-40.))
			while pickup<race.props.locations.size() and (d.rings<16 or d.nitro<40.):
				var ring := race.props.locations[pickup]
				if ring.x>d.distance+68.: break
				if not d.collected[pickup] and race.props.branches[pickup]==d.road_id and absf(ring.y)<8.6:
					aim = ring.y
					break
				pickup+=1
			# Look across a short link to choose an open ramp on forked
			# roads. A locked turn in the first lap needs a legal fallback.
			var road := d.road()
			var left := road.length-road.local_m(fposmod(d.distance,race.course.length_m))
			while left<66. and road.action=="":
				road = race.course.roads[road.exits[0]]
				left += road.length
			if road.action=="fork" and left<66.:
				var choice := road.preferred
				for k in road.exits.size():
					var branch := race.course.roads[road.exits[k]]
					if branch.action=="ramp" and (not branch.gate or not branch.gate.closed(d.race_time)):
						choice=k
				choice = road.exits.find(race.course.permitted(road,road.exits[choice],d.race_time))
				aim = (float(choice)/(road.exits.size()-1)*2.-1.)*5.
			var local := d.road().local_m(fposmod(d.distance,race.course.length_m))
			# Stop chasing off-axis rings before the lip. Once in the air
			# WASD can roll the body but cannot correct a late lane change.
			var runway := d.road().length-local if d.road().action=="ramp" else INF
			if runway<162.: aim=0.
			# After the pack spreads out at the jumps, choose a line with
			# the keyboard instead of aiming straight through the opponent.
			if d.jumped>0 and road.action=="" and d.flight<0. and not d.road().wall:
				for opponent in race.drivers:
					if opponent==d or opponent.flight>=0.: continue
					var gap := d.spacing(opponent)
					if gap< -3.8 or gap>10.: continue
					var side := signf(d.lane-opponent.lane)
					if absf(d.lane-opponent.lane)<.62: side = 1. if opponent.lane<0. else -1.
					if side*(aim-opponent.lane)<3.8: aim = clampf(opponent.lane+side*3.8,-6.8,6.8)
			var steer := 0. if d.flight>=0. else d.aim_at(d.road(),local,aim,.066)
			var launch := runway<56.
			# After a front impact the nose should move towards the open
			# neighbouring lane. Holding a zero target here would keep
			# pushing against the middle of the red shutter forever.
			var blocked := d.field_contact!=null
			if blocked:
				launch=false
				steer=1. if d.road().rails[0].y<.5 else -1.
			if trace_stops and d.road().entrance and j%24==0 and not blocked:
				var gate:=d.road().entrance
				print("GATE %.2f sec road %d gap %.2f left %.2f occupied %s closed %s"%[
					d.race_time,d.road_id,d.road().field_m-local,gate.expiry-d.race_time,gate.occupied,gate.closed(d.race_time)])
			# The digital test driver now takes time to settle on the approach
			# and uses the handbrake in hard bends. These are real Space and S
			# key presses by this driver, never commands from steering assistance.
			var limit := d.corner_speed(d.road(),local,aim,1.08,.075)
			if runway<242. and d.flight<0. and not launch: limit=minf(limit,84.)
			var drifting := absf(steer)>.6 and d.flight<0. and d.speed>44. and not d.on_approach and not launch
			var brake := d.flight<0. and d.speed>limit+.9 and not launch and not drifting
			send_key(KEY_SPACE,drifting and not d.drift)
			# Use the requested sequence instead of an arbitrary right roll.
			# Release inherited throttle first, then use real digital WASD
			# samples to approach the same target as the analogue pilot.
			if d.flight>=0.:
				var turn := Vector2.ZERO
				if d.flight*d.air_time>.07:
					var goal := Vector2.ZERO
					for n in d.sequence.count():
						var axis := d.air.vector_for(d.sequence.pattern[n])
						goal += axis*TAU
						if (goal-d.air.predicted()).dot(axis)>.21:
							turn = axis
							break
				send_key(KEY_W,turn.y<0.)
				send_key(KEY_S,turn.y>0.)
				send_key(KEY_A,turn.x<0.)
				send_key(KEY_D,turn.x>0.)
			else:
				send_key(KEY_W,not brake)
				send_key(KEY_S,brake)
				send_key(KEY_A,steer<-.193)
				send_key(KEY_D,steer>.193)
			# Save one short burst until the next manual ramp, including
			# empty approach roads. Use the test driver’s distance estimate.
			var launch_cost := d.jet_cost()*(1.15/d.thrust_rate()+.1)
			var reserve := false
			for jump in race.course.jumps:
				var gap := jump.at(0.)-d.distance
				if gap>0. and d.nitro<=launch_cost and not jump.automatic: reserve = true
			var clear := not brake and absf(steer)<.57 and absf(d.lane)<6. and d.collision<=0. and d.speed+4.<limit
			var push := d.flight<0. and runway<INF and (Pilot.launch_window(d,runway) or (launch and d.boosting))
			send_key(KEY_SHIFT,not blocked and d.can_boost() and (push or (clear and not reserve and (d.flight<0. or d.jump.thrust<1.1))))
		var prev := d.collision
		var air := d.flight>=0.
		race._physics_process(DT)
		if trace_stops and steering and j%240==239:
			if d.distance-last_report<42.:
				var road:=d.road()
				print("STOP %.2f sec road %d %s at %.2f/%.2f total %.2f speed %.2f lane %.2f steer %.2f contact %s gas %.2f brake %.2f"%[
					d.race_time,road.id,road.action,road.local_m(d.distance),road.length,d.distance,d.speed,d.lane,d.steer,d.field_contact!=null,d.input.gas,d.input.brake])
			last_report=d.distance
		if j==0: expect(d.perfect_start and d.launch_time>0.,"Keyboard launch on the final half beat")
		if air and d.flight<0. and OS.get_cmdline_user_args().has("--trace"):
			print("  Contact ",d.air.integral," incl. %.2f drift %.2f grade %s"%[rad_to_deg(d.air.impact_angle),rad_to_deg(d.air.skid_angle),d.sequence.GRADES[d.sequence.grade]])
		if d.collision>prev:
			impacts+=1
			if OS.get_cmdline_user_args().has("--impacts"): print("Hit ",d.road_id," s ",roundi(d.road().local_m(fposmod(d.distance,race.course.length_m)))," v ",roundi(d.speed)," slot ",d.contact_slot," approach ",snappedf(d.impact_strength,.01))
		if not steering:
			# The bump counter is rate-limited with sound and rumble. A car
			# shoving us against a guard within 260 ms can suppress its second
			# cue. Also check the physics contact and the actual steering torque.
			guard = d.rail_contacts>0 or (d.contact_this_step and d.scrape>0.)
			max_command = maxf(max_command,maxf(absf(d.input.steer),absf(d.steer)))
			max_command = maxf(max_command,maxf(absf(d.steering_rate),absf(d.support.yaw)))
			if guard or d.missed_jumps>0: break
		if race.finished: break
	for k in [KEY_W,KEY_S,KEY_A,KEY_D,KEY_SHIFT,KEY_Q,KEY_E,KEY_SPACE]: send_key(k,false)
	print(Course.ALL_NAMES[id]," / ",Profile.DIFFICULTIES[level]," / ",("driving" if steering else "idle steering")," P",d.rank," time ",snappedf(d.finish,.01)," rings ",d.rings," tricks ",d.tricks," impacts ",impacts)
	if OS.get_cmdline_user_args().has("--trace"):
		print("  Field times or deficits (m): ",race.order.map(func(p): return snappedf(p.finish if p.finish else p.distance-race.course.length_m,.01)))
	if steering:
		expect(d.finish>0 and race.finished and race.overlay.visible,"Keyboard finish")
		expect(d.rank<=3 or level==2,"Keyboard can reach the podium")
		expect(d.rings>10,"Can hit lines of rings")
		if id!=2: expect(d.tricks>=1,"Aerial input reaches car")
	else:
		expect(d.steering_help==0 and max_command<.000001,"No steering input or torque during throttle-only run")
		expect(d.finish==0. and (guard or d.missed_jumps>0),"Throttle alone cannot finish with steering disabled")
		if OS.get_cmdline_user_args().has("--trace"):
			print("  Neutral throttle test, guard ",guard,", rail cues ",d.rail_contacts,", assistance or rack input ",max_command)
	race.queue_free()
	await process_frame


func run() -> void:
	keyboard()
	if failures>0:
		quit(1)
		return
	await timeout()
	await spectators()
	var args := OS.get_cmdline_user_args()
	var routes := range(Course.NAMES.size() if "--all" in args else 3)
	if "--tour" in args: routes.assign(Course.Tour.ACTIVE)
	if "--cup" in args:
		var series := int(args[args.find("--cup")+1])
		routes.clear()
		for id in Course.Tour.EXTRAS:
			if Course.Tour.series(Course.Tour.CATALOG.find(id))==series:routes.append(id)
	if "--track" in args:
		var single := int(args[args.find("--track")+1])
		routes=[single] if single in Course.Tour.ACTIVE else []
	expect(not routes.is_empty(),"Scheduled routes selected for keyboard checks")
	for id in routes:
		if not args.has("--hard-only"):
			await local_lap(id,1,false)
			await local_lap(id,1,true)
		await local_lap(id,2,true)
	print(checks," input and session checks, ",failures," failures")
	quit(failures)
