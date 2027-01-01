extends SceneTree
## Time both paths at eight long splits. Start at the grid with the normal
## gates, wheel pickups, landing decisions, collisions and steering assist.
## Log split time, elapsed time at the merge, route length, contacts and exit
## speed. Option 0 stays on the main road, 1 takes the long landing if a jump
## is needed, and 2 uses the same ramp but lands short. No forced gate states.
const Plan=preload("res://tests/line_plan.gd")
const Driver=preload("res://race/driver.gd")
const Course=preload("res://race/course.gd")
const Profile=preload("res://core/profile.gd")
const Objects=preload("res://race/objects.gd")
const DT:=1./120.
# First solid link on the main path, last solid link of the alternative.
const ROUTES:={"w06":[12,24],"u06":[7,8],"e06":[5,6],"s04":[6,18],
	"j04":[11,17],"o06":[6,27],"v05":[5,6],"c08":[13,14]}
var wide_entry:=false
var checks:=0
var failures:=0


func run_route(id: int, model: int, main: int, path: Array, option: int) -> void:
	var key: String=Course.ALL_KEYS[id]
	var track:=Course.new(id)
	var first: int=main if option==0 else int(path[0])
	var last: int=main if option==0 else int(path[-1])
	var divide:=track.roads[main].entries[0]
	var join:=track.roads[main].exits[0]
	# Target the physical fork. A previous nested choice has three possible
	# routes, so a binary mask can select a different fork on this lap.
	var plan:=Plan.new(track,0)
	plan.decisions[main]=option==0
	plan.decisions[int(path[0])]=option>0
	if option>0 and path.size()>1:
		# The choice at the fork identifies the ramp, not its landing.
		plan.decisions[last]=option==1
	var props:=Objects.new()
	props.build(track,1)
	var d:=Driver.new(track,0,model,true,false)
	for tick in 359:
		d.input.gas=float(tick>315)
		d.grid_step(DT,3.-(tick+1)*DT)
	d.release_grid()
	var start:=-1
	var arrival:=-1
	var contacts:=0
	var gate_opened:=-1.
	var route: Array[int]=[]
	var length:=0.
	var launched:=false
	var landed:=false
	var touched:=false
	var ready:=false
	var max_ticks:=ceili((track.roads[join].start+1200.)/(39.*DT))
	for tick in max_ticks:
		var t:=(tick+1)*DT
		props.traffic.advance(DT)
		if tick%4==0:
			plan.steer(d,true)
			if wide_entry and d.road_id==first:
				# Follow the outer half of the ramp while the roads diverge.
				# Centre the wheel again well before the jump, without changing
				# the pedals, gate, brake, speed or physics of the earlier run.
				var s:=d.road().local_m(d.distance)
				var side:=1. if track.roads[divide].exits[-1]==first else -1.
				if s<55.:
					var lane:=side*1.45*(1.-smoothstep(14.,55.,s))
					d.input.steer=d.aim_at(d.road(),s,lane,.038)
		var prev:=d.road_id
		d.step(DT,t)
		track.update_gate_occupancy([d],t)
		if d.missed_time<=0.: props.collect(d,d.previous_distance)
		# The active road can change before wheel contact. Measure the
		# landing only after the actual flight has finished.
		if launched and d.flight<0. and not touched:
			touched=true
			landed=d.launch_long==(option==1)
		if prev==d.road_id: continue
		if prev==first and d.flight>=0.: launched=true
		if prev==divide:
			start=tick
			contacts=d.rail_contacts
			var gate:=track.roads[first].gate
			ready=not gate or (not gate.free and gate.released>=0. and not gate.closed(t))
			if gate: gate_opened=gate.released
		if start<0: continue
		if d.road_id==join:
			arrival=tick
			break
		route.append(d.road_id)
		if d.road().height==0.: length+=d.road().length
	var success:=start>=0 and arrival>start and ready and d.missed_jumps==0
	success=success and route.size()>0 and route[0]==first and route[-1]==last
	if option>0 and path.size()>1:
		success=success and launched and landed
		length+=track.roads[track.roads[first].exits[option-1]].length
	checks+=1
	if not success:
		failures+=1
		print("PAIR ERROR ",key," car ",model," option ",option," travelled ",route," gate ",gate_opened," missed ",d.missed_jumps," launched ",launched," touched ",touched," long ",d.launch_long," ready ",ready)
	else:
		print("PAIR %s %d %d %.3f %.3f %.2f %d %.3f"%[key,model,option,(arrival-start)*DT,(arrival+1)*DT,length,d.rail_contacts-contacts,d.speed])
	props.free()


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.mode=Profile.QUICK
	Profile.players=1
	Profile.settings.laps=1
	Profile.laps=1
	Profile.steering[0]=1
	var args:=OS.get_cmdline_user_args()
	wide_entry="--wide-entry" in args
	var cars: Array=range(Profile.Fleet.NAMES.size()) if "--fleet" in args or "--model" in args else Profile.CAPTAINS
	for key: String in ROUTES:
		if "--track" in args and key!=args[args.find("--track")+1]: continue
		var id:=Course.ALL_KEYS.find(key)
		Profile.track=id
		var course:=Course.new(id)
		var main:=int(ROUTES[key][0])
		var paths: Array=course.tour.alt
		var choice:=-1
		for i in paths.size():
			if int(paths[i][-1])==int(ROUTES[key][1]): choice=i
		if choice<0 or course.tour.get("thirds",[]).size()>0:
			push_error("Missing or non-binary choice "+key)
			quit(1)
			return
		var path: Array=paths[choice]
		for car: int in cars:
			if "--model" in args and car!=int(args[args.find("--model")+1]): continue
			Profile.cars[0]=car
			for option in (3 if path.size()>1 else 2):
				if wide_entry and (option==0 or path.size()==1):continue
				run_route(id,car,main,path,option)
	print("Branch tests ",checks,", ",failures," failures")
	quit(int(failures!=0 or checks==0))