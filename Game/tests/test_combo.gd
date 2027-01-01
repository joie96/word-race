extends SceneTree
## Actual turns on all ramps, including a full throw on the circular rim
## of a stick. No button or controller events are handed to the judge.
const Chain = preload("res://race/combo.gd")
const Course = preload("res://race/course.gd")
const RampCoverage = preload("res://tests/ramp_coverage.gd")
const Driver = preload("res://race/driver.gd")
const Air = preload("res://race/freeflight.gd")
const Profile = preload("res://core/profile.gd")
const Pilot = preload("res://tests/pilot.gd")
const DT := 1./120.
var checks := 0
var bad := 0
var ramps := 0
var paths := 0
var pairs := 0
var diagonal := 0
var unique := {}
var grades := {}
var min_double := 9.
var min_preview := 9.


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		if bad<20: printerr("FAIL ",reason)
		bad+=1


func order() -> void:
	for i in Chain.SERIES.size():
		var a: Vector2i = Chain.SERIES[i]
		var judge := Chain.new()
		judge.start(1,0,0)
		judge.pattern = a
		expect(judge.expected()==a.x,"start")
		expect(not judge.record(0) and not judge.record(-a.x),"wrong first")
		expect(judge.record(a.x),"first")
		if a.y:
			expect(not judge.ready() and judge.expected()==a.y,"need both turns")
			var unrelated := Chain.LEFT
			while unrelated==a.x or unrelated==a.y: unrelated-=1
			expect(not judge.record(unrelated) and not judge.entered,"restart")
			expect(judge.record(a.x) and judge.record(a.y),"ordered")
		expect(judge.ready() and judge.expected()==0 and not judge.record(a.x),"completed once")
		var air := Air.new()
		expect(judge.land(air,judge.count(),bool(a.y),98.)==2. and judge.earned>2 and judge.full,"tank limit")
		expect(judge.completed==1 and judge.active==-1 and judge.cells()==1,"credit")
		var axis := Air.vector_for(a.x)
		expect(Air.dominant(axis)==a.x and is_equal_approx(axis.length(),1.),"direction")
	for seat in 4:
		var s := Chain.new()
		var before := -1
		for j in 39:
			s.start(j+1,4,seat,false,j%4!=3)
			expect(s.active!=before,"fresh rotation")
			before = s.active
			expect(s.count()==(1 if j%4==3 else 2),"only short ramps may ask for a single")
			for k in s.count(): expect(s.record(s.pattern[k]),"in order")
			s.land(Air.new(),s.count(),s.count()>1,0.)
			expect(s.cells()==j%3+1,"three stages")
			expect(s.redeem()==(j%3==2),"surge")
			expect(s.completed==j+1,"completed")
	var repeat := Chain.new()
	repeat.start(1,0,0)
	repeat.pattern=Vector2i(Chain.FORWARD,Chain.FORWARD)
	expect(repeat.repeated() and repeat.record(Chain.FORWARD) and not repeat.ready(),"two separate 360s")
	var reward_partial := repeat.land(Air.new(),1,false,0.)
	expect(repeat.result_task()=="2× FORWARD" and repeat.result_count()==2 and repeat.result_steps==1,"report exact missing step")
	expect(repeat.result_detail().contains("1× FWD MISSING"),"explain missing turn")
	expect(reward_partial==0. and repeat.grade==Chain.GOOD and not repeat.qualified and not repeat.cells(),"half the combo, clean landing")
	repeat.start(2,2,0)
	expect(repeat.result_task()=="2× FORWARD" and repeat.result_steps==1,"next preview cannot overwrite the result")
	repeat.pattern=Vector2i(Chain.RIGHT,Chain.BACK)
	repeat.record(Chain.RIGHT)
	repeat.record(Chain.BACK)
	repeat.land(Air.new(),2,true,0.)
	expect(repeat.result_task()=="1× RIGHT  ›  1× BACK" and repeat.result_steps==2 and repeat.cells()==1,"sequence credits one ramp")
	expect(repeat.result_detail()=="COMPLETE","success after switching axes")
	for pair in Chain.SERIES:
		var chain := Chain.new()
		chain.start(1,0,0)
		chain.pattern=pair
		chain.record(pair.x)
		chain.land(Air.new(),1,false,0.)
		if pair.y: expect(chain.result_detail().ends_with(chain.caption(pair.y,1,true)+" MISSING"),"explain second direction")
		else: expect(chain.result_detail()=="COMPLETE","single turn fulfils the entire task")
	var school := Chain.new()
	school.start(1,0,0,true)
	expect(school.expected()==Chain.FRONT_LEFT and school.cells()==0,"lesson")
	expect(school.record(Chain.FRONT_LEFT) and school.ready(),"lesson turn")
	var missed := Air.new()
	missed.out = true
	expect(school.land(missed,1,false,0.)==0. and not school.redeem(),"missed landing")
	var tilted := Air.new()
	var gain := 70.
	for grade in [Chain.PERFECT,Chain.GOOD,Chain.CLOSE,Chain.HARD]:
		school.start(1,0,0,true)
		school.record(Chain.FRONT_LEFT)
		tilted.impact_angle = [0.,1.4,.62,.39,.074][grade]
		tilted.safe = grade!=Chain.HARD
		var reward := school.land(tilted,1,false,0.)
		expect(school.landing==grade and school.grade==(Chain.MISSED if grade==Chain.HARD else grade) and (reward<gain if grade>=Chain.GOOD else reward==0.),"landing grade %d"%grade)
		gain=reward
	expect(gain==0.,"no reward for upside-down landing")
	tilted.safe=true
	tilted.impact_angle=.04
	tilted.skid_angle=.83
	expect(Chain.assess(tilted)==Chain.CLOSE,"skid angle")
	tilted.skid_angle=.01
	tilted.impact_angle=.20
	tilted.omega = Vector2(8.,0.)
	expect(Chain.assess(tilted)==Chain.GOOD,"angular velocity")


func jump_results() -> void:
	var judge := Chain.new()
	for row in [[.08,Chain.PERFECT,51],[.39,Chain.GOOD,43],[.62,Chain.CLOSE,0],[.86,Chain.CLOSE,0],[1.4,Chain.MISSED,0]]:
		var air := Air.new()
		air.impact_angle = row[0]
		air.safe = air.impact_angle<.706
		judge.start(1,0,0)
		judge.pattern = Vector2i(Chain.LEFT,Chain.FORWARD)
		judge.record(Chain.LEFT)
		judge.record(Chain.FORWARD)
		expect(judge.land(air,2,true,0.)==row[2] and judge.grade==row[1],"full combo and landing %s"%row[0])
		expect(judge.qualified==(row[1]>=Chain.GOOD) and judge.streak==(judge.completed if judge.qualified else 0),"only good combos count")
		expect(judge.cells()==2 if row[1]<Chain.GOOD else judge.cells()==judge.completed,"bronze landings cannot fill a cell")
		expect(not judge.redeem(),"two qualifying jumps cannot activate the bonus")
	for steps in [[Chain.LEFT,Chain.FORWARD],[Chain.LEFT],[Chain.LEFT,Chain.BACK],[Chain.RIGHT],[]]:
		judge.start(1,0,0)
		judge.pattern = Vector2i(Chain.LEFT,Chain.FORWARD)
		for step in steps: judge.record(step)
		var gain := judge.land(Air.new(),steps.size(),steps.size()==2,0.)
		if judge.qualified:
			expect(judge.streak==1 and judge.grade==Chain.PERFECT,"new streak")
		elif judge.result_steps==1:
			expect(judge.streak==0 and judge.grade==Chain.GOOD and gain==0.,"a good grade alone earns no credit")
		elif steps.size():
			expect(gain==0. and judge.grade==Chain.HARD,"free turn")
		else:
			expect(gain==0. and judge.grade==Chain.MISSED,"no rotation")
	judge.start(1,0,0)
	judge.pattern = Vector2i(Chain.LEFT,Chain.FORWARD)
	for turn in [Chain.BACK,Chain.LEFT,Chain.FORWARD]: judge.record(turn)
	judge.land(Air.new(),3,true,0.)
	expect(judge.grade==Chain.GOOD and judge.qualified,"a corrected sequence is good")


func reward_matrix() -> void:
	# All single, repeated, mixed and diagonal requests. A wrong last
	# rotation may be a valid free trick but cannot complete the request.
	var cases := 0
	for index in Chain.SERIES.size():
		var pair: Vector2i = Chain.SERIES[index]
		var length := 2 if pair.y else 1
		for mode in ["full","short","wrong","idle"]:
			for angle in [.06,.399,.68,1.35]:
				for tank in [0.,100.]:
					var c := Chain.new()
					c.active = index
					c.pattern = pair
					var air := Air.new()
					air.impact_angle = angle
					air.safe = angle<.71
					var n := 0
					if mode!="idle":
						for step in length:
							if step==length-1 and mode=="short": break
							c.record(-pair[step] if mode=="wrong" and step==length-1 else pair[step])
							n+=1
					var pay: bool = mode=="full" and angle<.5
					var value := c.land(air,n,pair.x!=pair.y,tank)
					var label := "%d %s %.2f %.0f"%[index,mode,angle,tank]
					expect(c.qualified==pay and (c.earned>0)==pay,label+" entitlement")
					expect(c.completed==int(pay) and c.streak==int(pay) and c.cells()==int(pay),label+" one point")
					expect(c.full==(pay and tank>=100.) and value==(float(c.earned) if tank==0. else 0.),label+" tank")
					expect(c.land(air,n,false,0.)==0. and c.cells()==int(pay),label+" no second payout")
					cases+=1
	print("Bonus matrix ",cases," cases")


func three_qualifying_jumps() -> void:
	var judge:=Chain.new()
	# Partial plus perfect, full plus okay, full plus good, miss, good, perfect.
	# Count successful jumps, never the number of turns, grades or attempts.
	for i in 6:
		judge.start(i+1,2,0)
		var air:=Air.new()
		air.impact_angle=[.04,.62,.39,.02,.39,.04][i]
		var count: int=[1,2,2,0,2,2][i]
		for step in count:judge.record(judge.pattern[step])
		judge.land(air,count,false,0.)
		expect(judge.cells()==[0,0,1,1,2,3][i],"three clean jumps, attempt "+str(i))
		expect(judge.qualified==(i in [2,4,5]),"complete pair and landing both count")
		expect(judge.redeem()==(i==5),"one surge for three qualified jumps")
	expect(not judge.cells() and not judge.redeem(),"redeem once")
	var lesson:=Chain.new()
	lesson.start(1,0,0,true)
	expect(not lesson.cells() and not lesson.redeem(),"school has no pre-filled bonus")
	lesson.record(lesson.pattern.x)
	lesson.land(Air.new(),1,false,0.)
	expect(lesson.cells()==1 and not lesson.redeem(),"demonstration earns one success")


func recognise() -> void:
	for hz: int in [60,120,240]:
		for code in [-4,-3,-2,-1,1,2,3,4]:
			var dt := 1./hz
			var unit := Air.vector_for(code)
			var speed := (unit*Vector2(Air.ROLL_RATE,Air.PITCH_RATE)).length()
			for mode in ["full","coast","reverse","trim"]:
				var air := Air.new()
				var result: Array[int] = []
				for j in 2*hz:
					var alpha := float(j)*dt*speed/TAU
					var command := 0.
					match mode:
						"full": command = float(alpha<1.)
						"coast": command = float(alpha<.77)
						"reverse": command = float(alpha<.47)-float(alpha>=.47 and alpha<.94)
						"trim": command = .64 if alpha*.64<1. else 0.
					var turn := air.advance(dt,unit.x*command,-unit.y*command)
					if turn: result.append(turn)
				expect(result==([code] if mode in ["full","trim"] else []),"recognition %d %d %s %s"%[code,hz,mode,result])
				if mode=="reverse": expect(air.integral.length()<.17,"opposite impulses")
		var free := Air.new()
		for j in hz*2:
			var side := 1. if j>hz*.4 and j<hz*.8 else 0.
			var nose := 1. if j<=hz*.4 else 0.
			expect(absi(free.advance(1./hz,side,nose)) not in [3,4],"two half turns are not a diagonal")


func launch(c: Course,e: Course.Road,model: int,power: int,round_id := 0) -> void:
	var d := Driver.new(c,0,model,true,true)
	# Begin on the selected deck. test_routes drives the diverging
	# shared sections and earns access keys before entering the ramp.
	var entry := minf(e.length-.5,maxf(maxf(e.common.x,e.common.y)+.07,e.length-47.))
	d.road_id = e.id
	d.distance = e.at(entry)
	d.speed = 77. if power!=2 else 85.
	d.nitro = 82.
	d.input.gas = 1.
	d.steering_help = 0
	d.air_count = round_id
	var first := -1
	var started := -1
	var plan := -1
	var stable := true
	var turns := 0
	var old_nx := 0.
	var seconds := 0.
	var dturn := 0.
	var q := Quaternion.IDENTITY
	for j in 970:
		if d.flight>=0.:
			if started<0:
				started = j
				expect(first>=0 and plan==d.sequence.active,"visible before takeoff")
			if (j-started)%8==0: Pilot.perform(d)
			d.input.steer = 0.
			d.input.boost = power==2 and j-started<63
			old_nx = d.nitro
			if plan!=d.sequence.active: stable=false
		else:
			d.input.steer = d.aim_at(e,e.local_m(d.distance),0.)
			d.input.boost = power==1 or (power==2 and e.length-e.local_m(d.distance)<12.)
		d.step(DT,(j+1)*DT)
		if d.flight<0. and started<0:
			if d.sequence.active>=0 and first<0:
				first=j
				plan=d.sequence.active
			var on_lip := e.on_ramp(e.local_m(fposmod(d.previous_distance,c.length_m)))>.001
			if (first>=0 and plan!=d.sequence.active) or on_lip!=(first>=0): stable=false
		if d.flight>=0.:
			dturn=maxf(dturn,q.angle_to(d.air.rotation))
			q=d.air.rotation
			turns = maxi(turns,d.combo)
		if d.flight<0. and started>=0:
			seconds=(j+1-started)*DT
			break
	var s := d.sequence
	var info := "%d:%d c%d nx%d p%d %s t%.3f ang%.1f skid%.1f x%.2f tricks%d/%d match%s"%[c.track_id,e.id,model,power,plan,s.pattern,seconds,rad_to_deg(d.air.impact_angle),rad_to_deg(d.air.skid_angle),d.lane,turns,d.tricks,s.qualified]
	expect(stable and started>first and d.air_count==round_id+1,"prompt "+info)
	expect(d.flight<0. and d.landed>0. and d.air.safe,"landing "+info)
	expect(s.qualified and d.combos==1 and s.tier==1 and s.completed==1,"recognised "+info)
	expect(d.tricks==s.count() and turns>=s.count()-1 and dturn<.083,"continuous physical turns "+info)
	expect(s.earned>0 and s.grade>=Chain.GOOD and s.result_time>1.5,"result "+info)
	expect(is_equal_approx(d.nitro,old_nx+s.gained) and d.nitro<=d.tank_capacity,"actual reward "+info)
	if OS.get_cmdline_user_args().has("--trace"): print(info)
	if s.count()==2:
		pairs+=1
		min_double=minf(min_double,seconds)
	if absi(s.pattern.x)>=3: diagonal+=1
	min_preview = minf(min_preview,(started-first)*DT)
	unique[plan]=true
	grades[s.grade] = grades.get(s.grade,0)+1
	paths+=1


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.laps = 3
	Profile.mode = Profile.QUICK
	order()
	jump_results()
	reward_matrix()
	three_qualifying_jumps()
	recognise()
	var tour := OS.get_cmdline_user_args().has("--all")
	for i in (Course.Tour.CLASSIC+Course.Tour.EXTRAS if tour else Course.Tour.CLASSIC):
		var c:=Course.new(i)
		if OS.get_cmdline_user_args().has("--picked") and not str(i) in OS.get_cmdline_user_args(): continue
		var previous:=ramps
		for e in c.roads:
			if e.action!="ramp": continue
			for power in 3:
				launch(c,e,[1,3,28][power],power)
			ramps+=1
		expect(RampCoverage.complete(c,ramps-previous),"Physical ramps on track %d"%i)
		if i==0:
			for n in range(1,17):
				launch(c,c.roads[0],n,0,n)
	if "--picked" not in OS.get_cmdline_user_args(): expect(ramps==(RampCoverage.CLASSIC+RampCoverage.EXTRA if tour else RampCoverage.CLASSIC) and pairs>paths*.72 and diagonal>10,"all courses")
	print("Physical combos %d ramps, %d paths, %d doubles, %d diagonal, %d patterns, grades %s, min pair %.3f s, preview %.3f s"%[ramps,paths,pairs,diagonal,unique.size(),grades,min_double,min_preview])
	print("Stunts ",checks," checks, ",bad," failures")
	quit(1 if bad else 0)
