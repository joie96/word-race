extends SceneTree
## Start on the common road with the same car, pose, velocity, tank and
## already opened relay. No opponents. The clock keeps running past the
## merge, including real launch, air time, landing, pads and collisions.
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Pilot = preload("res://tests/pilot.gd")
const Objects = preload("res://race/objects.gd")
const Combo = preload("res://race/combo.gd")
const DT := 1./120.
var args := OS.get_cmdline_user_args()
var compared := 0
var failures := 0
var openings := 0
var original := false
var reference := false
var paths := "--paths" in OS.get_cmdline_user_args()
var sweep: Dictionary={}
var speeds: PackedStringArray
var record_inputs := "--record-inputs" in OS.get_cmdline_user_args()
var slower := 0
var gates := {}
var pairs := 0
var minimum := Vector2(INF,INF)
var maximum := Vector2(-INF,-INF)


# Measure the same race on the original surfaces for comparison. Leave
# the road file, pilot, pickup layout and car setup exactly as surveyed.
class ReferenceCourse extends Course:
	func _launch_strips(_key: String) -> void:
		pass


func opt(flag: String,fallback: String) -> String:
	return args[args.find(flag)+1] if flag in args else fallback


func expect(ok: bool,reason: String) -> void:
	if not ok:
		failures+=1
		printerr("SHORTCUT FAILED ",reason)


# Same tyre model and input cadence on both roads. A matched burst starts
# the same number of metres after the fork. The car decides where it lands.
func steer(d: Driver, s: float, plan: Dictionary, fork: Course.Road) -> void:
	var road:=d.road()
	var c:=d.input
	c.steer=0.
	c.gas=1.
	c.brake=0.
	c.drift=false
	c.boost=false
	c.flip=0.
	c.roll=0.
	if road.height or d.flight>=0.:
		Pilot.perform(d)
		return
	var lane:=0.
	var hairpin: bool=original and d.course.track_id==11 and road.id==19 and plan.get(19)==22
	if road.action=="fork" and road.length-s<=(130. if hairpin else 100.) and plan.has(road.id):
		var branch:=road.exits.find(plan[road.id])
		lane=lerpf(-2.85 if hairpin else -3.85,3.85,float(branch)/(road.exits.size()-1))
	elif not original and road.exits.size()==1 and road.exits[0]==fork.id and road.length-s+fork.length<=100.:
		lane=-3.85 if fork.exits[0]==plan[fork.id] else 3.85
	elif road.id==plan[fork.id] and s<47.:
		var side:=1. if fork.exits[-1]==road.id else -1.
		lane=side*2.35*(1.-smoothstep(4.,47.,s))
	if original and d.course.track_id==7 and road.id==21 and fork.id==22:
		# The choice is three metres long. Line up before leaving the wall.
		lane=-4.85 if plan[fork.id]==24 else 3.8
	if original and d.course.track_id==9 and road.id==plan[fork.id] and road.length<80. and fork.id in [19,21]:
		lane=-2.7 if plan[fork.id] in [24,26] else 2.7
	Pilot.brake_for_bend(d,s,lane)
	c.steer=d.aim_at(road,s,lane,.038)


func drive(track: Course, model: int,v: float,charge: int,lip: Course.Road,
		fork: Course.Road,goal: Course.Road,plan: Dictionary,follow:=-1) -> Dictionary:
	var props:=Objects.new()
	props.build(track,1)
	track.cleared_markers.fill(0)
	for wheel in track.switches:wheel.take(0.,0)
	var d:=Driver.new(track,0,model,true,true)
	# Give the pilot a full approach even when a short fork begins
	# halfway through a curve. This includes the preceding wall exit.
	var feed:=fork
	var reach:=114.
	if original and track.track_id==11 and fork.id==19:
		# Enter before the S, not at full speed halfway around its first bend.
		reach=232.
	if original and track.track_id==7 and lip.id==24:
		feed=track.roads[21]
	elif not original and fork.length<reach:
		var parent:=track.roads[fork.entries[0]]
		if not parent.height and parent.exits.size()==1:
			feed=parent
			reach-=fork.length
	d.distance=feed.at(maxf(0.,feed.length-reach))
	d.road_id=feed.id
	d.speed=v
	d.nitro=d.tank_capacity
	d.meter=d.nitro
	var boost_time:=1.17/d.thrust_rate()
	var run:=lip.length
	if original and lip.id not in fork.exits:
		for i in fork.exits:
			if lip.id in track.roads[i].exits: run+=track.roads[i].length
	var start_charge:=maxf(6.,run-v*Driver.Dynamics.ROAD_RATE*(boost_time+.097))
	var past:=minf(goal.length*.50,90.)
	var finish_at:=goal.at(past)
	var active:=false
	var launched:=false
	var route:Array[int]=[]
	var split:=-1.
	var finish:=-1.
	var metres:=0.
	var points: Array = []
	var markers: Array = []
	var samples: Array=[]
	var start_at:=d.distance
	var long_arc:=-1
	var second:=false
	var grade:=-1
	for tick in 6100:
		var t:=(tick+1)*DT
		var road:=d.road()
		var s:=road.local_m(fposmod(d.distance,track.length_m))
		if paths and tick%5==0:
			var p:=d.pose().origin
			points.append([p.x,p.y,p.z])
		if tick%4==0:steer(d,s,plan,fork)
		if charge and active and split<0. and metres>=start_charge and d.input.brake==0.:
			d.input.boost=charge==2 or d.boost_seconds<boost_time
		if follow>=0 and (road.id==24 or second):
			# The second burst is independent of the first launch.
			d.input.boost = follow==1 and (not second or d.jump.thrust<1.17)
		props.traffic.advance(DT)
		var prev:=d.distance
		if record_inputs:
			var c:=d.input
			samples.append([c.gas,c.brake,c.steer,c.drift,c.boost,c.roll,c.flip])
		d.step(DT,t)
		track.update_gate_occupancy([d],t)
		if d.missed_time<=0.: props.collect(d,d.previous_distance)
		if record_inputs:
			samples.back().append_array([d.road_id,d.distance,d.pose().origin,d.speed])
		if active:metres+=d.travel
		var step:=maxf(.001,d.distance-prev)
		if road.id!=d.road_id:
			if road.id==fork.id:
				active=true
				if paths:markers.append(["fork",points.size()-1])
			if road==lip and d.flight>=0.:
				launched=true
				if paths:markers.append(["jump",points.size()-1])
				expect(not lip.entrance or not lip.entrance.closed(t),"closed relay at launch")
			if follow>=0 and road.id==24 and d.flight>=0.:
				second=true
				expect(d.pad_time<=0.,"carry into second take-off")
			if d.road_id==goal.id and split<0.:
				if paths:markers.append(["merge",points.size()-1])
				split=t-clampf((d.distance-goal.start)/step,0.,1.)*DT
			elif active and split<0.:route.append(d.road_id)
		if launched and d.flight<0. and long_arc<0:
			if paths:markers.append(["landing",points.size()-1])
			long_arc=int(d.launch_long)
			grade=d.sequence.grade
		if second and d.flight<0.:
			expect(int(d.launch_long)==follow and d.sequence.grade>=Combo.GOOD,
				"second arc car %d, speed %d, bursts %d/%d"%[model,v,charge,follow])
			break
		if split>0. and d.distance>=finish_at:
			finish=t-clampf((d.distance-finish_at)/step,0.,1.)*DT
			break
		if d.missed_time>0. or d.finish>0.:break
	if follow>=0:
		expect(second and d.flight<0. and not d.missed_jumps and long_arc==charge and grade>=Combo.GOOD,
			"both take-offs car %d, speed %d, bursts %d/%d"%[model,v,charge,follow])
		props.free()
		return {}
	var valid:=active and split>0. and finish>split and not d.missed_jumps
	# On a shared nose the driver can change road ID twice. Check the
	# actual takeoff and the real second fork after the landing.
	var side: bool=plan[fork.id]==lip.id or lip.id in track.roads[plan[fork.id]].exits
	valid=valid and (side==(long_arc>=0))
	for from in plan:
		if from!=fork.id:
			valid=valid and route.has(from) and route.has(plan[from])
	expect(valid,"%s %d car %d route %s expected %s"%[track.track_id,lip.id,model,route,plan])
	props.free()
	return {"time":Vector2(split,finish),"hits":d.rail_contacts,"long":long_arc,
		"spent":d.boost_seconds,"grade":grade,"path":[points,markers],
		"tape":[track.track_id,model,feed.id,start_at,v,samples,split,finish,d.boost_seconds]}


func compare(track: Course,row: Array,cars: Array) -> void:
	var lip:=track.roads[int(row[0])]
	var fork:=track.roads[lip.entries[0]]
	var through:=fork.exits[1-fork.exits.find(lip.id)]
	var deck:=track.roads[int(row[4])]
	var plans: Array[Dictionary]=[{fork.id:lip.id}]
	for span in track.tour.get("nested",[]):
		if int(span[0])!=deck.id:continue
		plans[0][deck.id]=int(span[1])
		plans.append({fork.id:lip.id,deck.id:int(span[2][0])})
		deck=track.roads[int(span[3])]
	var goal:=track.roads[deck.exits[0]]
	openings+=1
	pairs+=plans.size()*opt("--mode","0,1").split(",").size()
	for model in cars:
		Profile.cars[0]=int(model)
		for speed in speeds:
			for boost in opt("--mode","0,1").split(","):
				timed(track,lip,fork,goal,{fork.id:through},plans,int(model),speed,boost)


func timed(track: Course,lip: Course.Road,fork: Course.Road,goal: Course.Road,main: Dictionary,
		plans: Array[Dictionary],model: int,speed: String,boost: String,offset:=0) -> void:
	var key:String=Course.ALL_KEYS[track.track_id]
	var base:=drive(track,int(model),float(speed),int(boost),lip,fork,goal,main)
	for plan in plans:
		var taken:=drive(track,int(model),float(speed),int(boost),lip,fork,goal,plan)
		var gain:Vector2=base.time-taken.time
		compared+=1
		minimum=minimum.min(gain)
		maximum=maximum.max(gain)
		var report:="SPLIT %s %d %d %d %s %s %.5f %.5f %.5f %.5f %d %d %d %.4f %.4f %d"%[
			key,lip.id,offset+plans.find(plan),int(model),speed,boost,gain.x,gain.y,
			base.time.y,taken.time.y,base.hits,taken.hits,taken.long,
			base.spent,taken.spent,taken.grade]
		if "--trace" in args:print(report)
		if record_inputs:
			var location:=ProjectSettings.globalize_path("res://../Build/Review320/Reels")
			DirAccess.make_dir_recursive_absolute(location)
			for side in ["main","jump"]:
				var name:="%s-%d-%d-%d-%s-%s-%s.dat"%[key,lip.id,offset+plans.find(plan),model,speed,boost,side]
				var file:=FileAccess.open(location.path_join(name),FileAccess.WRITE)
				if file:
					file.store_var(base.tape if side=="main" else taken.tape)
					file.close()
				expect(file!=null,"write control trace "+name)
		if paths:
			print("PATH ",JSON.stringify([key,lip.id,offset+plans.find(plan),int(boost),model,int(speed),
				base.path,taken.path], "",false,false))
		if gain.x<0. or gain.y<0.:slower+=1
		if not reference:expect(gain.x>DT and gain.y>DT,report)
		if int(boost)<2:
			expect(absf(taken.spent-base.spent)<DT,report+" uneven burst")
		expect(taken.grade>=Combo.GOOD,report+" rough landing")


# Each row follows one real approach. A few measured roads pass a second
# junction or a second ramp before the two decks meet again. Compare at the
# first shared section the car can reach with the chosen burst.
# fork, lip, main entrance, ramp entrance, short merge, long merge.
const CLASSIC := {
	"vc1":[[3,5,6,5,9,9]],
	"om1":[[0,1,2,1,5,5],[13,15,14,15,16,16],[21,24,25,24,19,19]],
	"vj2":[[0,2,1,2,3,3],[12,16,15,16,22,22]],
	"sc2":[[22,24,23,24,25,28]],
	"ed1":[[15,16,17,16,20,20],[23,27,26,27,28,28]],
	"ic2":[[0,2,1,2,3,3],[21,28,25,26,29,29],[19,28,23,24,29,29]],
	"om2":[[10,11,12,11,15,15],[26,28,29,28,37,37]],
	"ed2":[[5,7,6,7,8,18],[27,22,21,22,24,28],[19,22,21,22,24,28]],
	"sc1":[[16,22,19,20,23,23],[14,22,17,18,23,23],[23,26,27,26,32,32]],
	"ic1":[[0,2,1,2,3,6],[21,22,23,22,26,28]],
	"vj1":[[0,1,2,1,5,5],[17,18,19,18,29,29]]
}


func classic(track: Course,row: Array,cars: Array,offset: int) -> void:
	var key: String=Course.ALL_KEYS[track.track_id]
	var fork:=track.roads[row[0]]
	var lip:=track.roads[row[1]]
	expect(lip.entrance!=null and lip.action=="ramp",key+" locked half")
	gates[[key,lip.id]]=true
	openings+=1
	for boost in opt("--mode","0,1").split(","):
		var high:=int(boost)>0
		var goal:=track.roads[row[5 if high else 4]]
		var plans: Array[Dictionary]=[{fork.id:row[3]}]
		var main: Array[Dictionary]=[{fork.id:row[2]}]
		var split:=-1
		match key:
			"vc1": split=11
			"om1":
				if lip.id==15:plans[0][21]=25
			"sc1":
				if lip.id==22: split=29
			"ed2":
				if lip.id==7 and high: split=13
			"ic1":
				if lip.id==22 and high: split=27
			"vj1":
				if lip.id==18: main=[{17:19,19:22},{17:19,19:23}]
		if split>=0:
			plans.clear()
			for exit in track.roads[split].exits:
				plans.append({fork.id:row[3],split:exit})
		pairs+=plans.size()*main.size()
		for model in cars:
			Profile.cars[0]=int(model)
			for speed in speeds:
				for direct in main:
					timed(track,lip,fork,goal,direct,plans,int(model),speed,boost,offset+main.find(direct)*plans.size())


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.mode=Profile.QUICK
	Profile.players=1
	Profile.laps=3
	Profile.settings.laps=3
	Profile.steering[0]=0
	var cars:Array=range(Driver.Vehicle.NAMES.size()) if "--fleet" in args else Array(opt("--model","0,3,13").split(","))
	if "--successive" in args:
		original=true
		Profile.track=Course.ALL_KEYS.find("om1")
		var track:=Course.new(Profile.track)
		# Take both half ramps, each with a separate decision. A field
		# after the first jump must never force the second high landing.
		for model in cars:
			Profile.cars[0]=int(model)
			for speed in opt("--speed","62,85,96").split(","):
				for first in 2:
					for next in 2:
						drive(track,int(model),float(speed),first,track.roads[15],track.roads[13],
							track.roads[19],{13:15,21:24},next)
						compared+=1
		print("SUCCESSIVE ",compared," paired jumps, ",failures," failures")
		quit(int(failures!=0))
		return
	# A second pass targets the closest cars on each measured fork. The
	# parent test checks coverage, including each nested choice and burst.
	if "--sweep" in args:
		var subset: Variant=JSON.parse_string(FileAccess.get_file_as_string(opt("--sweep","")))
		if not subset is Dictionary or subset.is_empty():
			push_error("Missing or empty shortcut sweep")
			quit(1)
			return
		sweep=subset
	speeds=opt("--speed","85" if sweep.is_empty() else "67,71,75,79,82,88,92,94").split(",")
	original="--classic" in args
	reference="--reference" in args
	expect(not reference or original,"--reference measures classic tracks only")
	for id in (range(Course.NAMES.size()) if original else Course.Tour.EXTRAS):
		var key:String=Course.ALL_KEYS[id]
		if "--track" in args and key not in opt("--track","").split(","):continue
		Profile.track=id
		var track:Course=ReferenceCourse.new(id) if reference else Course.new(id)
		if reference:
			for edge in track.roads:
				expect(edge.induction==0. and edge.takeoff==Vector2.ZERO and edge.adhesion==1. and edge.pad_extension==0.,
					key+" expected the original surface")
		if original:
			var aimed:={}
			for row in CLASSIC.get(key,[]):
				if "--lip" in args and int(row[1])!=int(opt("--lip","")):continue
				var picked: Array=cars if sweep.is_empty() else sweep.get("%s_%d"%[key,int(row[1])],[])
				if picked.is_empty():continue
				classic(track,row,picked,2 if aimed.has(row[1]) else 0)
				aimed[row[1]]=true
			continue
		for row in track.tour.get("half",[]):
			if "--lip" in args and int(row[0])!=int(opt("--lip","")):continue
			var picked: Array=cars if sweep.is_empty() else sweep.get("%s_%d"%[key,int(row[0])],[])
			if not picked.is_empty():compare(track,row,picked)
	if sweep.is_empty() and "--track" not in args and "--lip" not in args:
		if original:expect(openings==24 and gates.size()==21,"all gated classic ramps and double approaches")
		else:expect(openings==56 and pairs==61*opt("--mode","0,1").split(",").size(),"all half ramps and secondary exits")
	expect(compared>0,"no measurements")
	if reference:print("REFERENCE ",slower," slower out of ",compared)
	print("SHORTCUTS %d approaches, %d route pairs, %d comparisons, merge %.4f to %.4f s, after %.4f to %.4f s, %d failures"%[
		openings,pairs,compared,minimum.x,maximum.x,minimum.y,maximum.y,failures])
	quit(int(failures!=0))
