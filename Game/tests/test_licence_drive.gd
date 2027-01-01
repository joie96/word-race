extends SceneTree
## Measure challenge targets with normal controller inputs and the actual
## required car. Do not equate this pilot with a skilled human competitor.
const Driver=preload("res://race/driver.gd")
const Course=preload("res://race/course.gd")
const Profile=preload("res://core/profile.gd")
const Props=preload("res://race/objects.gd")
const Unlocks=Profile.Unlocks
const Impact=preload("res://race/impact.gd")
const Pilot=preload("res://tests/pilot.gd")
const DT := 1./120.
var runs := 0
var incomplete := 0
var wins := 0
var count := 0
var championship := false
var ocean := false
var attack := false
var pace := false
var seek_tricks := false
var jump_push := false
var take_cut := false


func _initialize() -> void:
	Profile.testing=true
	Profile.loaded=true
	Profile.steering[0]=0
	var args:=OS.get_cmdline_user_args()
	attack="--attack" in args
	take_cut="--cuts" in args
	run.call_deferred()


# A second input policy for re-timing the licences. Take a line towards
# open ramps and use the stick for the required tricks. It may ask for a
# drift at turn-in, but uses the same pedals and physics as any player.
func speed_line(d: Driver) -> void:
	var e:=d.road()
	var pad:=d.input
	if d.flight>=0. or e.height:
		Pilot.perform(d)
		pad.boost=d.can_boost() and d.jump.active and d.jump.thrust<1.17 and d.flight<.64
		return
	if d.steer_from_field(e):return
	var s:=e.local_m(fposmod(d.distance,d.course.length_m))
	var ahead:=e.length-s
	var bend:=d.course.curvature(e,s,42.)
	var target:=clampf(-bend*6.7,-3.6,3.6)
	var ramp:=e.action=="ramp"
	for strip in e.pads:
		var gap:float=strip.x-s
		if gap>98. or gap< -2. or absf(strip.y-d.lane)>maxf(2.5,gap*.18):continue
		target=strip.y
		break
	for wheel in e.wheels:
		if wheel.station>s and wheel.station-s<125. and wheel.available(d.race_time,0):
			target=wheel.lane
			break
	if e.action=="fork" and ahead<89.:
		var choice:=d._race_line(e,s,d.race_time,e.preferred)
		if seek_tricks:
			# Take the ramp or a timed shortcut earned by a fire wheel.
			# A second split can follow the same wheel on its own branch.
			for i in e.exits.size():
				var branch:=d.course.roads[e.exits[i]]
				if branch.wall:continue
				if branch.gate and branch.gate.closed(d.race_time):continue
				if branch.action=="ramp":
					choice=i
					break
				if branch.gate and not branch.gate.free:choice=i
		target=lerpf(-4.8,4.8,float(choice)/(e.exits.size()-1))
	if ramp and ahead<84.:target=clampf(-.1*d.lateral_speed,-1.34,1.34)
	var cap:=d.corner_speed(e,s,target,1.31,.073,7)
	var ready:=ramp and Pilot.launch_window(d,ahead)
	pad.gas=1.
	pad.brake=0. if ready else clampf((d.speed-cap-1.6)*.24,0.,1.)
	pad.steer=d.aim_at(e,s,target,.033)
	pad.drift=absf(bend)>.172 and absf(pad.steer)>.5 and d.speed>45. and not e.wall and not ramp
	var reserve:=27. if ramp and ahead<370. else 7.
	pad.boost=d.can_boost() and d.pad_time<.01 and (ready or (d.nitro>reserve and cap>d.speed+5.))
	pad.flip=0.
	pad.roll=0.


func command(d:Driver,props:Props,job:Dictionary) -> void:
	var metric: String = job.get("skill","")
	# Save the wall or shortcut for the stretch that actually offers it.
	# Use the racing line between attempts, including on the long returns.
	if metric=="wall_time" and (d.wall_time>=job.value or not d.road().wall):
		speed_line(d)
		return
	if metric=="shortcuts" and (d.shortcuts>=job.value or (d.road().wheels.is_empty() and d.road().action!="fork")):
		speed_line(d)
		return
	var goal := 9
	if metric=="drift_seconds" and d.drift_seconds<job.value:goal=11
	if metric=="rings":goal=7
	if metric=="ranges":goal=12
	if metric=="pad_count":goal=3
	if job.get("track",-1)==14:goal=14
	Pilot.command(d,props,goal,job.get("track",-1)==14 or job.get("track",-1) in [7,62])
	if d.flight>=0.:return
	var road := d.road()
	var s := road.local_m(fposmod(d.distance,d.course.length_m))
	var target := 0.
	var chase := false
	if metric=="wall_time" and d.wall_time<job.value and road.wall and road.length-s>62.:
		target=road.wall*(21. if absf(road.lift(s))>.1 else 8.)
		chase=true
	if metric in ["shortcuts","wheels"]:
		for wheel in road.wheels:
			if s<wheel.station and wheel.station-s<125.:
				target=wheel.lane
				chase=true
				break
		if metric=="shortcuts" and road.action=="fork" and road.length-s<97.:
			for j in road.exits.size():
				var gate=d.course.roads[road.exits[j]].gate
				if gate and not gate.closed(d.race_time):
					target=-5.4 if j==0 else 5.4
					chase=true
	if chase:
		d.input.steer=d.aim_at(road,s,target,.053)
		Pilot.brake_for_bend(d,s,target,65.)
	if metric=="drift_seconds" and d.drift_seconds>=3.2 and d.drift_seconds<job.value and d.speed>51. and road.length-s>112. and not road.wall:
		d.input.steer=.27 if d.lane<0. else -.27
		d.input.drift=true


func ocean_line(d:Driver) -> void:
	var road := d.road()
	var s := road.local_m(fposmod(d.distance,d.course.length_m))
	var gap := road.length-s
	if road.action=="fork" and gap<64.:
		var prefer := (2+d.lap+road.id)%road.exits.size()
		var choice := d._race_line(road,s,d.race_time,prefer)
		for j in road.exits.size():
			var branch:=d.course.roads[road.exits[j]]
			if branch.gate and not branch.gate.closed(d.race_time) and not branch.wall:
				choice=j
		var lane:=lerpf(-4.4,4.4,float(choice)/(road.exits.size()-1))
		d.input.steer=d.aim_at(road,s,lane)
	if road.action=="ramp" and gap<48.:
		d.input.boost=d.can_boost()
		d.input.gas=1.
		d.input.brake=0.


# The combo-chain challenge requires Forty Below. Use the wall pad
# and bank the charge from earlier drifts for the optional jumps.
# All decisions here are ordinary inputs to the player's car.
func wall_sprint(d: Driver) -> void:
	var edge := d.road()
	var s := edge.local_m(fposmod(d.distance,d.course.length_m))
	var gap := edge.length-s
	var pad := d.input
	var lining_up := edge.action in ["ramp","fork"] and gap<95.
	if not lining_up and not edge.wall and d.speed>40. and pad.brake==0. and absf(pad.steer)>.27:
		pad.drift=true
	if not (edge.action=="ramp" and gap<95.) and d.speed>34. and pad.brake==0.:
		var room := d.ai_brake_limit>d.speed+8.
		var target := d.vmax+21.-absf(pad.steer)*5.
		var save := (edge.action=="ramp" and gap<300.) or gap+edge.to_ramp_fork<310.
		var reserve := 17. if save else 0.
		pad.boost=room and d.speed<target and d.nitro>reserve and d.pad_time<=0. and d.can_boost()
	if edge.exits.size()==1 and gap<56.:
		var side := float(d.course.roads[edge.exits[0]].wall)
		if side!=0.: pad.steer=d.aim_at(edge,s,side*6.4-clampf(d.lateral_speed*.085,-1.7,1.7))
	if not edge.wall or (edge.gate and edge.gate.closed(d.race_time)): return
	var climb := smoothstep(2.,41.,s)*smoothstep(41.,162.,gap)
	var goal := float(edge.wall)*lerpf(6.6,24.5,climb)
	pad.steer=d.aim_at(edge,s,goal-clampf(d.lateral_speed*.15,-3.1,3.1))
	pad.drift=false
	pad.gas=1.
	pad.brake=0.
	pad.boost=d.can_boost() and d.pad_time<=0. and d.speed<d.jet_limit()-2. and gap>59.


func event(id:int,job:Dictionary) -> Array:
	var track := Course.new(id)
	var chase_chain: bool = job.get("skill","")=="combo_chain"
	var props := Props.new()
	props.build(track,1)
	var grid: Array[Driver]=[]
	var roster:=Profile.starting_grid()
	for i in roster.size(): grid.append(Driver.new(track,i,roster[i],i==0,job.kind==Unlocks.CLOCK))
	var impacts := Impact.new()
	for tick in 359:
		grid[0].input.gas=float(tick>315)
		for d in grid:d.grid_step(DT,3.-(tick+1)*DT)
	for d in grid:d.release_grid()
	# Allow the entire field, including the novice ranks, to complete
	# the two 8–10 km finals. No extension of the player's time limit.
	var max_ticks:=maxi(54000,ceili(track.length_m*Profile.laps/(34.*DT)))
	for tick in max_ticks:
		var t:float=(tick+1)*DT
		var finished := true
		props.traffic.advance(DT)
		for d in grid:
			if d.finish:continue
			finished=false
			if d.human:
				if pace:
					if tick%8==0:speed_line(d)
				elif championship:
					# Use the game's racing line, but fly the displayed rotation
					# sequence using the player's input axes and braking rules.
					if d.flight>=0. or d.road().height:
						if tick%8==0:
							Pilot.perform(d)
							if ocean or jump_push: d.input.boost=d.can_boost() and d.jump.thrust<1.17 and d.flight<.64
					else:
						d.think(DT,t,grid)
						if ocean or take_cut: ocean_line(d)
						if chase_chain: wall_sprint(d)
				elif tick%8==0:command(d,props,job)
			else:d.think(DT,t,grid)
			d.step(DT,t)
		if finished:break
		impacts.collide(grid)
		track.update_gate_occupancy(grid,t)
		for d in grid:
			if not d.finish and d.missed_time<=0.: props.collect(d,d.previous_distance)
	for d in grid:
		if d.finish<=0. or not is_finite(d.finish):incomplete+=1
	grid.sort_custom(func(a,b):
		if a.finish and b.finish:return a.finish<b.finish
		if a.finish or b.finish:return a.finish>0.
		return a.ranked_distance>b.ranked_distance)
	for i in grid.size():grid[i].rank=i+1
	props.free()
	runs+=1
	if "--verbose" in OS.get_cmdline_user_args():
		for d in grid:
			print("TIME %d %d %d %.3f rail %d pads %d boost %.2f drift %.2f gates %d"%[id,d.slot,d.model,d.finish,d.rail_contacts,d.pad_count,d.boost_seconds,d.drift_seconds,d.shortcuts])
	return grid


func school() -> void:
	Profile.mode=Profile.SCHOOL
	for index in Profile.LESSONS.size():
		Profile.lesson=index
		Profile.prepare()
		var track:=Course.new(Profile.track)
		var props:=Props.new()
		props.build(track,1)
		var d:=Driver.new(track,0,Profile.CAPTAINS[index],true,true)
		for i in 359:
			d.grid_step(DT,3.-(i+1)*DT)
		d.release_grid()
		for tick in 14400:
			var t:float=(tick+1)*DT
			if tick%8==0:
				Pilot.command(d,props,0)
				if index==1:d.input.boost=d.distance>452
				if index==4 and d.speed>31.:
					d.input.drift=true
					d.input.steer=.36
			props.traffic.advance(DT)
			d.step(DT,t)
			track.update_gate_occupancy([d],t)
			if d.missed_time<=0.: props.collect(d,d.previous_distance)
			if Profile.lesson_done(d) or d.finish or tick==14399:
				print("LESSON ",index+1," ",Profile.complete_lesson(d,t)," ",t)
				break
		props.free()


# The pilot chooses its own car in open events. None of these test
# preferences affect entry or award logic in the game.
const CHOICES:={
	6:0,29:22,27:1,4:28,25:16,14:1,5:29,21:6,34:4,23:27,15:14,
	26:19,18:36,8:5,9:21,12:34,31:13,7:13,13:35,33:13,30:13,20:30
}


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var all_tasks := "--all" in args
	var resumed:="--after-paints" in args
	var no_school:="--skip-school" in args
	Profile.restore_progress(ConfigFile.new())
	if resumed:
		var seed_data:=ConfigFile.new()
		if not all_tasks or no_school or seed_data.load("user://qa-paint-start.cfg")!=OK or seed_data.get_value("profile","build","")!=Profile.VERSION:
			push_error("Run test_paint_drive.gd --checkpoint first")
			quit(1)
			return
		Profile.restore_progress(seed_data)
		if not Profile.paint_open(0,1) or Profile.certificates!=31:
			push_error("Expected High Tide for Reefline GT and five certificates")
			quit(1)
			return
	elif not all_tasks:
		# Isolated pace probes may use other cars and calendars. Full
		# playthroughs below always earn them through actual results.
		for id in Course.Tour.ACTIVE:Profile.TourProgress.stamp(Profile.records,id,1)
		Profile.TourProgress.stamp(Profile.records,44,Profile.TourProgress.FINISH,410.)
		for source in [1,5]:Profile.records.set_value("series",Profile.cup(source).score_key(0)+"_rank",1)
	elif not no_school:school()
	var only:Array=[]
	if "--only" in args:
		for i in range(args.find("--only")+1,args.size()):
			if not args[i].is_valid_int():break
			only.append(args[i].to_int())
	var lineup:Array=[]
	for group in Unlocks.PATHS:
		var entries:Array=group.duplicate()
		# Earn Street Comet in its time trial before tackling the top
		# racing class. This changes only the order of the test drives.
		if 13 in entries:
			entries.erase(13)
			entries.push_front(13)
		if "--reverse" in args:entries.reverse()
		lineup.append_array(entries)
	for car in lineup:
		var job:Dictionary=Unlocks.TASKS[car]
		var cups:bool=job.kind==Unlocks.SERIES
		if not all_tasks and (Unlocks.school(car) or cups!=("--cups" in args) or (not only.is_empty() and car not in only)):
			Profile.records.set_value("unlocks","car%d"%car,true)
			continue
		if Unlocks.school(car) or Profile.earned(car):continue
		if no_school and job.has("driver") and not Profile.earned(job.driver):continue
		if not Profile.can_attempt(car):
			push_error("Blocked %d: %s"%[car,Unlocks.reason(Profile.records,car)])
			quit(1)
			return
		var preferred:int=13 if no_school and car==20 else CHOICES.get(car,1)
		var chosen:int=job.get("driver",preferred)
		if "--car" in args and not job.has("driver"):chosen=int(args[args.find("--car")+1])
		if not Profile.earned(chosen):chosen=1
		Profile.cars[0]=chosen
		Profile.steering[0]=1 if car in [31,7] else 0
		Profile.difficulty=job.get("level",0)
		Profile.mode=[Profile.QUICK,Profile.TRIAL,Profile.CUP][job.kind]
		if cups:
			Profile.select_cup(job.series)
			Profile.start_cup()
		else:
			var sr:=Unlocks.required_cup(car)
			var position:=-1
			for i in Profile.TourProgress.length(sr):
				if Profile.TourProgress.course(sr,i)==job.track:position=i
			if not Profile.select_route(sr,position):
				push_error("Cannot pick "+str(car))
				quit(1)
				return
		championship=Profile.difficulty==2
		ocean=job.get("track",-1)==7
		jump_push=((cups or car in [2,33]) and "--coast" not in args) or "--jet" in args
		take_cut=car in [2,33] or "--cuts" in args
		var skill:String=job.get("skill","")
		seek_tricks=skill=="clean_jumps"
		pace=attack or (not championship and (
			(cups and Profile.difficulty>0) or
			(job.kind==Unlocks.CLOCK and skill!="wall_time") or
			(job.kind==Unlocks.RUN and Profile.difficulty>0 and skill not in ["shortcuts","tricks"])))
		var series: int=job.get("series",-1)
		var table=Profile.cup() if cups else null
		var stages:int=table.length if cups else 1
		var standing:=0
		var p:Driver
		for stage in stages:
			Profile.prepare()
			if Profile.active_prize()!=car:
				push_error("Wrong prize at %d"%car)
				quit(1)
				return
			var grid:=event(Profile.track,job)
			p=grid.filter(func(d):return d.slot==0)[0]
			if p.model!=chosen:
				push_error("Wrong car at "+str(car))
				quit(1)
				return
			standing=p.rank
			Profile.tour_result(Profile.track,grid)
			if cups:
				table.award(grid)
				grid.sort_custom(func(a,b):return table.points[a.slot]>table.points[b.slot] if table.points[a.slot]!=table.points[b.slot] else a.rank<b.rank)
				standing=grid.find(p)+1
				print("STAGE ",car," ",stage+1," P",p.rank," total ",table.points[0]," P",standing)
				if stage==stages-1:table.finish(Profile.records,grid[0].slot,standing)
			else:Profile.award_paint(p)
		var result:=Profile.result_task(p,standing,series)
		if result==car:wins+=1
		count+=1
		print("METRICS ",car," ",p.rings," ",p.drift_seconds," ",p.wall_time," ",p.wheels," ",p.shortcuts," ",p.safe_ranges," ",p.pad_count," ",p.boost_seconds)
		print("TEST %d %s %.2f P%d / %s / tricks %d combos %d perfect %d chain %d falls %d"%[car,"PASS" if result==car else "SHORT",p.finish,standing,Unlocks.progress(car,p,standing),p.tricks,p.combos,p.perfect_jumps,p.combo_chain,p.failed_landings])
	var progress:=Profile.tour_progress()
	var failed:=not count or incomplete>0 or count!=wins
	if all_tasks:
		failed=failed or progress.open_cups!=9 or not Profile.earned(20)
		if no_school:failed=failed or Profile.certificates!=0 or Unlocks.count(Profile.records)!=27
		else:failed=failed or Unlocks.count(Profile.records)!=32
		if resumed:failed=failed or not Profile.paint_open(0,1)
	print("LICENCE PACE ",wins,"/",count," targets reached, ",runs," races, ",incomplete," incomplete finishes, ",Unlocks.count(Profile.records)," licences, ",progress.open_cups," cups, ",int(failed)," failures")
	quit(int(failed))
