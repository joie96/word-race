extends SceneTree
## Drive full laps using only two triggers and the left stick.
## Assess braking and turning ten times per second. Take each stunt
## from the displayed physical directions and release the stick.
## Run with --coast to exercise the exact same circuits without stunts.
const Profile=preload("res://core/profile.gd")
const Course=preload("res://race/course.gd")
const Driver=preload("res://race/driver.gd")
const DT:=1./120.
var decisions:=0
var failures:=0
var counters:=[0,0,0,0,0,0]
var rates:=[0,0,0,0]
var total:=0
var pad:=10
var period:=12


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.mode=Profile.TRIAL
	Profile.laps=1
	run.call_deferred()


func set_axis(code:JoyAxis,value:float) -> void:
	var e:=InputEventJoypadMotion.new()
	e.axis=code
	e.axis_value=value
	e.device=pad
	Input.parse_input_event(e)


func rotate(d:Driver,tick:int) -> void:
	var start:=15
	for j in d.sequence.count():
		var code:=d.sequence.pattern[j]
		var axis:=d.air.vector_for(code)
		var rate:=(axis*Vector2(d.air.ROLL_RATE,d.air.PITCH_RATE)).length()
		var end:=start+roundi(TAU/rate/DT)
		if tick==start or tick==end:
			set_axis(JOY_AXIS_LEFT_X,axis.x if tick==start else 0.)
			set_axis(JOY_AXIS_LEFT_Y,axis.y if tick==start else 0.)
		start=end+11


func drive(c:Course,car:int,level:int,do_tricks:bool) -> void:
	var seat:=(level+c.id)%4
	pad=8+seat
	Profile.steering[seat]=level
	c.start_switches(false)
	var d:=Driver.new(c,seat,car,true,true)
	var airborne:=0
	var jumps:=0
	var planned:=0
	var bad:=false
	set_axis(JOY_AXIS_TRIGGER_RIGHT,1.)
	for tick in range(120*210):
		if d.flight>=0.:
			if airborne==0:
				planned+=d.sequence.count()
				rates[absi(d.sequence.pattern.x)-1]+=1
				jumps+=1
				set_axis(JOY_AXIS_LEFT_X,0.)
				set_axis(JOY_AXIS_LEFT_Y,0.)
				set_axis(JOY_AXIS_TRIGGER_LEFT,0.)
			if do_tricks: rotate(d,airborne)
			airborne+=1
		elif tick%period==0 or airborne>0:
			var road:=d.road()
			var s:=road.local_m(fposmod(d.distance,c.length_m))
			var desired:=d.aim_at(road,s,0.,period*DT)
			var safe:=d.corner_speed(road,s,0.,.85,period*DT)
			set_axis(JOY_AXIS_TRIGGER_LEFT,clampf((d.speed-safe)*.31,0.,1.))
			# Invert the response curve, then quantise the virtual stick
			# before sending a real InputEventJoypadMotion through Godot.
			var magnitude:=(sqrt(.68*.68+1.28*absf(desired))-.68)/.64
			var raw:=signf(desired)*(.105+.895*magnitude)
			set_axis(JOY_AXIS_LEFT_X,roundf(raw*127.)/127.)
			set_axis(JOY_AXIS_LEFT_Y,.038*sin(.004*tick))
			airborne=0
			decisions+=1
		Input.flush_buffered_events()
		d.input.poll(seat,4,pad,d.air_controls())
		if not d.input.using_pad or d.input.gas!=1. or (d.air_controls() and d.input.steer!=0.):
			bad=true
			break
		d.step(DT,(tick+1)*DT)
		if d.finish>0.: break
	for code in [JOY_AXIS_TRIGGER_RIGHT,JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:set_axis(code,0.)
	Input.flush_buffered_events()
	total+=1
	var stats:=[jumps,d.tricks,d.combos,d.missed_jumps,d.failed_landings,d.rail_contacts]
	for i in stats.size(): counters[i]+=stats[i]
	var ok:=not bad and d.finish>0. and d.steering_help==level and d.reset_cooldown<=0.
	ok=ok and d.missed_jumps==0 and d.failed_landings==0 and d.air_count==jumps
	ok=ok and d.tricks==(planned if do_tricks else 0) and d.combos==(jumps if do_tricks else 0)
	print(c.KEYS[c.id]," P",seat+1," model ",car," level ",level," time %.1f"%d.finish," jumps,turns,combos,falls,angles,rail ",stats," OK ",ok)
	if not ok: failures+=1


func run() -> void:
	var flags:=OS.get_cmdline_user_args()
	var tricks:=not flags.has("--coast")
	if flags.has("--period"):period=clampi(int(flags[flags.find("--period")+1]),4,20)
	for track in Course.NAMES.size():
		Profile.track=track
		var c:=Course.new(track)
		for level in 4: drive(c,(track*4+level)%37,level,tricks)
		await process_frame
	if total!=60 or rates.min()<1: failures+=1
	print("Controller choices ",decisions,", jumps,turns,combos,falls,angles,rail ",counters," intended directions ",rates)
	print(total," controller laps, ",failures," failures")
	quit(int(failures>0))
