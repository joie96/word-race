extends SceneTree
## Isolated pace measurement. Same car, seat, difficulty and fixed clock
## on every track. --grid adds a standing start, traffic and six AI cars.
## --three-laps runs a longer sample with persistent pickups and gates.
## --level=0/1/2 selects the stock novice, intermediate or expert roster.
## --compare-levels measures one Reefline GT without traffic on each course.
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Props = preload("res://race/objects.gd")
const Impact = preload("res://race/impact.gd")
const Pilot = preload("res://tests/pilot.gd")
var with_player := false
var ramp_report := false
const DT := 1./120.
const ENDURANCE := [0,1,7,10,12,14]


func lap_ticks(track: Course) -> int:
	# Keep the original 150 seconds on short circuits. The longest new
	# layouts need over 150 s even for clean, unimpeded laps.
	var minimum: float = [32.,40.,48.][Profile.difficulty]
	return maxi(18000,ceili(track.length_m/(minimum*DT)))


func run_grid(track: Course,props: Props) -> float:
	var grid: Array[Driver] = []
	var ramps := {}
	var jumps := {}
	var flying := {}
	if ramp_report:
		for row in track.tour.get("half",[]): ramps[int(row[0])]=[0,0,0,0]
	Profile.track = track.track_id
	if with_player:
		Profile.cars[0]=Profile.CAPTAINS[track.track_id%Profile.CAPTAINS.size()]
		Profile.steering[0]=0
	var models := Profile.starting_grid()
	for i in models.size():
		var model: int = models[i]
		grid.append(Driver.new(track,i,model,with_player and i==0,false))
	var impacts := Impact.new()
	for tick in 359:
		if with_player: grid[0].input.gas=float(tick>315)
		for d in grid: d.grid_step(DT,3.-(tick+1)*DT)
	for d in grid: d.release_grid()
	for tick in lap_ticks(track)*Profile.laps:
		var t := (tick+1)*DT
		var done := 0
		props.traffic.advance(DT)
		for d in grid:
			if d.finish:
				done += 1
				continue
			if d.human:
				if tick%8==0:
					# 15 Hz steering, gas, brake, boost and rotation inputs.
					# Change lines and leave the tank alone on the middle lap.
					Pilot.command(d,props,7 if d.lap<3 else 9)
					if d.lap==2: d.input.boost=false
			else:
				d.think(DT,t,grid)
			var source := d.road_id
			var misses := d.missed_jumps
			var airborne := d.flight>=0.
			d.step(DT,t)
			if ramp_report and not d.human:
				# A flight may keep going over the receiving deck after
				# changing road ID. Only the touchdown ends that flight.
				if not airborne and d.flight>=0.:
					if not jumps.has(source): jumps[source]=[0,0]
					jumps[source][0]+=1
					flying[d.slot]=source
					if ramps.has(source): ramps[source][0]+=1
				elif airborne and d.flight<0. and flying.has(d.slot):
					var lip: int = flying[d.slot]
					var missed := int(d.missed_jumps>misses)
					jumps[lip][1]+=missed
					if ramps.has(lip):
						ramps[lip][1+int(d.launch_long)]+=1
						ramps[lip][3]+=missed
					flying.erase(d.slot)
		if done==grid.size(): break
		impacts.collide(grid)
		track.update_gate_occupancy(grid,t)
		for d in grid:
			if not d.finish and d.missed_time<=0.: props.collect(d,d.previous_distance)
	var fastest := INF
	var total := 0.
	for d in grid:
		if d.finish<=0. or not is_finite(d.finish): return 0.
		fastest = minf(fastest,d.finish)
		total += d.finish
		print("CAR %d %d %.3f %d %d %d %d %d %.2f %.2f %.2f %d %d %d"%[
			track.track_id,d.slot,d.finish,d.rail_contacts,d.missed_jumps,d.pad_count,d.rings,
			d.combos,d.boost_seconds,d.drift_seconds,d.nitro,d.knocked,d.wheels,d.shortcuts])
	print("GRID %d winner %.3f mean %.3f"%[track.track_id,fastest,total/grid.size()])
	for id in ramps:
		# Course, launch road, AI entries, short, long and off-deck landings.
		if ramps[id][0]!=ramps[id][1]+ramps[id][2]:
			push_error("Missing touchdown at "+str([track.track_id,id]))
			return 0.
		print("HALF %d %d %d %d %d %d"%([track.track_id,id]+ramps[id]))
	for id in jumps:
		print("JUMP %d %d %d %d"%([track.track_id,id]+jumps[id]))
	return fastest


# One model, one seat, no other drivers. Give each run its own state for
# pickups and gates. Difficulty can only make a difference through inputs.
func measure_solo(id: int) -> float:
	var track := Course.new(id)
	var props := Props.new()
	props.build(track,1)
	var d := Driver.new(track,1,0,false,true)
	var grid := [d]
	for tick in lap_ticks(track):
		var t := (tick+1)*DT
		d.think(DT,t,grid)
		d.step(DT,t)
		if d.missed_time<=0.: props.collect(d,d.previous_distance)
		if d.finish>0.: break
	print("PACE %d %.2f s, rails %d, missed %d, pads %d, rings %d, combos %d"%[
		id,d.finish,d.rail_contacts,d.missed_jumps,d.pad_count,d.rings,d.combos])
	props.free()
	return d.finish


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.mode = Profile.QUICK
	Profile.players = 1
	var endurance := OS.get_cmdline_user_args().has("--three-laps")
	with_player=OS.get_cmdline_user_args().has("--pilot")
	ramp_report=OS.get_cmdline_user_args().has("--ramp-report")
	var field := with_player or endurance or OS.get_cmdline_user_args().has("--grid")
	Profile.laps = 3 if endurance else 1
	Profile.settings.laps = Profile.laps
	Profile.difficulty = 2
	for level in 3:
		if "--level=%d"%level in OS.get_cmdline_user_args(): Profile.difficulty = level
	var failures := 0
	var total := 0.
	var tracks := ENDURANCE if endurance else range(Course.NAMES.size())
	if "--tour" in OS.get_cmdline_user_args(): tracks=Course.Tour.ACTIVE
	for flag in OS.get_cmdline_user_args():
		if not flag.begins_with("--only="): continue
		tracks=[]
		for key in flag.trim_prefix("--only=").split(",",false):
			if not key.is_valid_int() or not Course.Tour.ACTIVE.has(int(key)):
				push_error("Inactive course "+key)
				quit(1)
				return
			tracks.append(int(key))
		if tracks.is_empty():
			quit(1)
			return
	var compare := OS.get_cmdline_user_args().has("--compare-levels")
	if compare and field:
		push_error("A same-car comparison requires solo laps.")
		quit(1)
		return
	var totals := [0.,0.,0.]
	for id in tracks:
		if field:
			var track := Course.new(id)
			var props := Props.new()
			props.build(track,1)
			var first := run_grid(track,props)
			if first<=0.:
				failures += 1
				push_error("Incomplete grid on "+Course.ALL_NAMES[id])
			total += first
			props.free()
			continue
		var previous := INF
		var levels := [0,1,2] if compare else [Profile.difficulty]
		for level: int in levels:
			Profile.difficulty = level
			var seconds := measure_solo(id)
			if seconds<=0. or not is_finite(seconds):
				failures += 1
				push_error("No finish on "+Course.ALL_NAMES[id])
			elif previous<=seconds:
				failures += 1
				push_error("Same-car pace on %s at level %d: %.3f vs %.3f"%[Course.ALL_NAMES[id],level,seconds,previous])
			totals[level] += seconds
			previous = seconds
			total += seconds
	if compare:
		print("Reefline GT on %d tracks: %.2f / %.2f / %.2f s per lap, %d failures"%[
			tracks.size(),totals[0]/tracks.size(),totals[1]/tracks.size(),totals[2]/tracks.size(),failures])
	else:
		print(("Pilot + five rivals" if with_player else ["Easy AI","Medium AI","Hard AI"][Profile.difficulty])+", %d tracks, %.2f s, %d failures"%[tracks.size(),total,failures])
	quit(int(failures>0))
