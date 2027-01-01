extends SceneTree
## Exercise the same keyboard and gamepad polling as the race. Paired
## launches have no contacts. Their positions must agree on every tick.
const Driver = preload("res://race/driver.gd")
const Controls = preload("res://race/controls.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Chain = preload("res://race/combo.gd")
const DT := 1./120.
const PAD := 12
var checks := 0
var failures := 0
var pairs := 0
var samples := 0
var max_delta := 0.
var combos := 0
var ramps := 0


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=15: push_error(reason)


func key(code: Key,on: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = on
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func axis(code: JoyAxis,value: float,id := PAD) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = code
	event.axis_value = value
	event.device = id
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func button(code: JoyButton,down: bool,id := PAD) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = down
	event.device = id
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func keyboard(slot: int,count: int) -> void:
	var p:=Controls.new()
	var k:=Controls.keys
	var label:="P%d "%(slot+1)
	key(k[0],true)
	p.poll(slot,count,-1)
	expect(p.gas==1. and p.flip==0. and p.roll==0. and not p.using_pad,label+"drive")
	for t in 24:
		p.poll(slot,count,-1,true)
		expect(p.gas==1. and p.flip==0. and p.roll==0.,label+"takeoff with pedal held")
	key(k[2],true)
	p.poll(slot,count,-1,true)
	expect(p.roll==-1. and p.flip==0. and p.steer==0.,label+"left roll with gas held")
	key(k[1],true)
	p.poll(slot,count,-1,true)
	expect(p.roll==-1. and p.flip==-1.,label+"reverse pitch against latched gas")
	key(k[2],false)
	key(k[1],false)
	key(k[0],false)
	p.poll(slot,count,-1,true)
	key(k[3],true)
	key(k[0],true)
	p.poll(slot,count,-1,true)
	expect(p.roll==1. and p.flip==1. and p.steer==0.,label+"diagonal roll and forward pitch")
	key(k[0],false)
	p.poll(slot,count,-1)
	expect(p.steer==1. and p.roll==0. and p.flip==0.,label+"return to steering")
	key(k[3],false)
	key(k[1],true)
	p.poll(slot,count,-1)
	p.poll(slot,count,-1,true)
	expect(p.brake==1. and p.flip==0.,label+"takeoff with brake held")
	key(k[1],false)
	p.poll(slot,count,-1,true)
	for j in [8,9,11,12]:
		key(k[j],true)
		p.poll(slot,count,-1,true)
		expect(p.roll==float(j==12)-float(j==11) and p.flip==float(j==8)-float(j==9),label+"alternate flight keys")
		key(k[j],false)


func controller() -> void:
	var p:=Controls.new()
	axis(JOY_AXIS_LEFT_X,.74)
	axis(JOY_AXIS_LEFT_Y,-.83)
	axis(JOY_AXIS_TRIGGER_RIGHT,1.)
	p.poll(0,1,PAD)
	expect(p.using_pad and p.steer>.59 and p.flip==0. and p.roll==0.,"Drive with left stick")
	p.poll(0,1,PAD,true)
	expect(p.steer==0. and p.gas==1. and Vector2(p.roll,p.flip).is_equal_approx(Vector2(.74,.83).normalized()),"Left stick applies both torques")
	axis(JOY_AXIS_LEFT_X,-.72)
	axis(JOY_AXIS_LEFT_Y,.79)
	p.poll(0,1,PAD,true)
	expect(p.roll<-.53 and p.flip<-.64,"Reverse torque")
	axis(JOY_AXIS_LEFT_X,.062)
	axis(JOY_AXIS_LEFT_Y,-.073)
	p.poll(0,1,PAD,true)
	expect(p.flip==0. and p.roll==0.,"At rest")
	axis(JOY_AXIS_RIGHT_X,1.)
	axis(JOY_AXIS_RIGHT_Y,1.)
	p.poll(0,1,PAD,true)
	expect(Vector2(p.roll,p.flip).is_equal_approx(Vector2(1.,-1.).normalized()),"Right stick shortcut")
	axis(JOY_AXIS_RIGHT_X,0.)
	axis(JOY_AXIS_RIGHT_Y,0.)
	for code in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:
		button(code,true)
		p.poll(0,1,PAD,true)
		expect(p.roll==float(code==JOY_BUTTON_DPAD_RIGHT)-float(code==JOY_BUTTON_DPAD_LEFT) and p.flip==float(code==JOY_BUTTON_DPAD_UP)-float(code==JOY_BUTTON_DPAD_DOWN),"D-pad")
		button(code,false)
	p.poll(0,1,PAD,true)
	key(KEY_A,true)
	p.poll(0,1,PAD,true)
	expect(not p.using_pad and p.roll==-1.,"Switch to keyboard with pad connected")
	key(KEY_A,false)
	for i in 12:
		p.poll(0,1,PAD,true)
		expect(not p.using_pad,"Idle trigger cannot steal prompts")
	button(JOY_BUTTON_B,true)
	p.poll(0,1,PAD,true)
	expect(not p.camera_tap and not p.recover_tap,"B gives no extra stunt command")
	p.poll(0,1,PAD,true)
	expect(not p.camera_tap,"No repeat while holding B")
	button(JOY_BUTTON_B,false)
	p.poll(0,1,PAD,false)
	button(JOY_BUTTON_B,true)
	p.poll(0,1,PAD,false)
	expect(not p.camera_tap,"No B camera shortcut on road")
	button(JOY_BUTTON_B,false)
	axis(JOY_AXIS_LEFT_X,0.)
	axis(JOY_AXIS_LEFT_Y,0.)
	axis(JOY_AXIS_TRIGGER_RIGHT,0.)
	p.poll(0,1,-1)
	expect(not p.using_pad,"Disconnected controller")
	Controls.rebind(0,4,JOY_BUTTON_B,true)
	button(JOY_BUTTON_B,true)
	p.poll(0,1,PAD,true)
	expect(p.drift and not p.camera_tap,"Mapped handbrake only")
	button(JOY_BUTTON_B,false)
	Controls.reset_slot(0,true)


func launch(c: Course,r: Course.Road,long_jump: bool,offset: float,level: int,seat := 0) -> Driver:
	var d:=Driver.new(c,seat,1,true,true)
	d.steering_help = level
	d.distance = r.at(r.length-6.)
	d.road_id = r.id
	d.lane = offset
	d.heading = -.014*offset
	d.lateral_speed = -.4*offset
	d.speed = 74.
	d.nitro = d.tank_capacity
	# Paired controls must start with the same stored take-off impulse
	# and receive the same thrust. Test live thrust in test_nitrox.
	d.launch_reserve = 1.38 if long_jump else 0.
	d.input.gas = 1.
	d.input.boost = long_jump
	d.input.brake = float(not long_jump)
	for t in 55:
		d.step(DT,(t+1)*DT)
		if d.flight>=0.: break
	expect(d.flight>=0. and d.launch_long==long_jump,"Correct ramp exit")
	d.input.boost = false
	d.input.brake = 0.
	return d

func compare(c: Course,r: Course.Road,long_jump: bool,level: int) -> void:
	var offset := 2.4 if level%2 else -1.65
	c.start_switches(true,2)
	var coast := launch(c,r,long_jump,offset,level,1)
	var spin := launch(c,r,long_jump,offset,level)
	var different := false
	var use_pad := (long_jump != (level>=2))
	var ok := true
	var t:=0
	var max_d:=0.
	var code: Key = KEY_D if level%2 else KEY_A
	if use_pad:
		axis(JOY_AXIS_LEFT_X,-.81)
		axis(JOY_AXIS_LEFT_Y,.63)
	else:
		key(code,true)
		key(KEY_W,true)
	while coast.flight>=0. and spin.flight>=0. and t<750:
		if t==71:
			if use_pad:
				axis(JOY_AXIS_LEFT_X,.54)
				axis(JOY_AXIS_LEFT_Y,-.96)
			else:
				key(code,false)
				key(KEY_W,false)
				key(KEY_S,true)
		spin.input.poll(0,1,PAD if use_pad else -1,true)
		coast.step(DT,1.+t*DT)
		spin.step(DT,1.+t*DT)
		var dist:=spin.pose().origin.distance_to(coast.pose().origin)
		max_d=maxf(max_d,dist)
		ok = ok and dist==0. and spin.flight==coast.flight and spin.distance==coast.distance and spin.lane==coast.lane
		if spin.flight>=0.:
			ok = ok and spin.speed==coast.speed and spin.lateral_speed==coast.lateral_speed
		different=different or (spin.air.rotation*Vector3.UP).y<-.51
		samples+=1
		t+=1
	if use_pad:
		axis(JOY_AXIS_LEFT_X,0.)
		axis(JOY_AXIS_LEFT_Y,0.)
	else:
		key(code,false)
		key(KEY_W,false)
		key(KEY_S,false)
	var reason:="%s #%d %s %d "%[c.KEYS[c.id],r.id,long_jump,level]
	max_delta=maxf(max_delta,max_d)
	expect(t<750 and coast.flight<0. and spin.flight<0.,reason+"complete")
	expect(different and not coast.tricks,reason+"visible attitude change")
	expect(ok,reason+"trajectory difference %.6f m"%max_d)
	pairs+=1


func turn_event(code: int,on: bool,id: int) -> void:
	var direction:=Chain.Air.vector_for(code)
	if id>=0:
		axis(JOY_AXIS_LEFT_X,direction.x if on else 0.,id)
		axis(JOY_AXIS_LEFT_Y,direction.y if on else 0.,id)
	else:
		if direction.x: key(Controls.keys[2 if direction.x<0. else 3],on)
		if direction.y: key(Controls.keys[0 if direction.y<0. else 1],on)


func follow(chain: Chain,tick: int,pad: int) -> void:
	# Two independent full-throw movements separated by 100 ms.
	var start:=9
	for i in chain.count():
		var turn:=chain.pattern[i]
		var unit:=Chain.Air.vector_for(turn)
		var rate:=(unit*Vector2(Chain.Air.ROLL_RATE,Chain.Air.PITCH_RATE)).length()
		var end:=start+roundi(TAU/rate/DT)
		if tick==start: turn_event(turn,true,pad)
		elif tick==end: turn_event(turn,false,pad)
		start=end+12


func combination(c: Course,use_pad: bool,order: int) -> void:
	var d:=launch(c,c.roads[0],true,0.,0)
	var pad:=PAD if use_pad else -1
	d.sequence.pattern = Chain.SERIES[order]
	for j in 470:
		if d.flight<0.: break
		follow(d.sequence,j,pad)
		d.input.poll(0,1,pad,true)
		d.step(DT,1.+j*DT)
		if d.input.camera_tap or d.input.recover_tap or d.input.steer!=0.:
			expect(false,"Direction triggered a menu action or changed lane")
			break
	expect(d.air.safe and d.tricks==d.sequence.count() and d.combos==1 and d.landed>0. and d.reset_cooldown<=0.,"Combo %s %d %s"%[use_pad,order,d.sequence.pattern])
	if d.combos==1: combos+=1


func buttons_only(c: Course,use_pad: bool) -> void:
	var d:=launch(c,c.roads[0],true,0.,0)
	var pad:=PAD if use_pad else -1
	var changed_view:=false
	var fuel:=d.nitro
	for tick in 460:
		if d.flight<0.: break
		if tick%24==4 or tick%24==16:
			var action: int = [4,5,6,10][(tick/24)%4]
			var on:=tick%24==4
			if pad<0: key(Controls.keys[action],on)
			else: button(Controls.pads[0][action],on,pad)
		d.input.poll(0,1,pad,true)
		d.step(DT,1.+tick*DT)
		changed_view = changed_view or d.input.camera_tap
		expect(d.combo==0 and not d.sequence.entered and d.air.rotation==Quaternion.IDENTITY,"buttons cannot turn")
	for action in [4,5,6,10]:
		if pad<0: key(Controls.keys[action],false)
		else: button(Controls.pads[0][action],false,pad)
	expect(changed_view and d.nitro<fuel and not d.combos and not d.tricks and d.landed>0. and d.reset_cooldown<=0.,"camera and thrust remain available")


func transition() -> void:
	for rate:float in [60.,120.,240.]:
		var dt:=1./rate
		var p := Controls.new()
		key(KEY_D,true)
		p.poll(0,1,-1,false,dt)
		for j in roundi(rate/12.):
			p.poll(0,1,-1,true,dt)
			expect(p.roll==0. and p.steer==0.,"Release window at %d Hz"%rate)
		p.poll(0,1,-1,true,dt)
		expect(p.roll==1. and p.steer==0.,"Intentional hold turns into a roll")
		p.poll(0,1,-1,false,dt)
		key(KEY_D,false)
		key(KEY_A,true)
		p.poll(0,1,-1,true,dt)
		expect(p.roll==-1.,"Direction change acts on first airborne tick")
		p.poll(0,1,-1,false,dt)
		key(KEY_A,false)
		p.poll(0,1,-1,true,dt)
		key(KEY_A,true)
		p.poll(0,1,-1,true,dt)
		expect(p.roll==-1.,"New press acts in the same tick")
		key(KEY_A,false)
		axis(JOY_AXIS_LEFT_X,.54)
		p.poll(0,1,PAD,false,dt)
		axis(JOY_AXIS_LEFT_X,.42)
		p.poll(0,1,PAD,true,dt)
		expect(p.roll==0.,"Unwinding stick cannot trigger a stunt")
		axis(JOY_AXIS_LEFT_X,.91)
		p.poll(0,1,PAD,true,dt)
		expect(p.roll>.81,"New deflection acts immediately")
		axis(JOY_AXIS_LEFT_X,0.)


func party(c: Course,mask: int) -> void:
	# Four known inputs share the same process. Send all events before
	# polling any one slot, including reassignments and held triggers.
	var active: Array[Driver]=[]
	var pads: Array[int]=[]
	Profile.steering.assign([0,1,2,3])
	for i in 4:
		var pad:=8+i if mask & (1<<i) else -1
		pads.append(pad)
		var d:=Driver.new(c,i,1,true,true)
		active.append(d)
		d.distance=c.roads[0].at(c.roads[0].length-64.)
		d.road_id=0
		d.speed=78.
		d.nitro = d.tank_capacity
		if pad>=0:
			axis(JOY_AXIS_TRIGGER_RIGHT,1.,pad)
			button(JOY_BUTTON_A,true,pad)
		else:
			key(Controls.keys[0],true)
			key(Controls.keys[5],true)
	for i in 4:
		var d:=active[i]
		for tick in 155:
			d.input.poll(i,4,pads[i],false)
			d.step(DT,tick*DT)
			if d.flight>=0.: break
		expect(d.steering_help==i and d.flight>=0. and d.launch_long,"P%d takeoff"%(i+1))
		if pads[i]>=0:
			button(JOY_BUTTON_A,false,pads[i])
			axis(JOY_AXIS_TRIGGER_RIGHT,0.,pads[i])
		else:
			key(Controls.keys[0],false)
			key(Controls.keys[5],false)
	for tick in 450:
		for i in 4:
			var d:=active[i]
			if d.flight<0.: continue
			follow(d.sequence,tick,pads[i])
		for i in 4:
			var d:=active[i]
			if d.flight<0.: continue
			d.input.poll(i,4,pads[i],true)
			if tick in [20,85]:
				var vec:=Vector2(d.input.roll,-d.input.flip).normalized()
				var aim:=d.air.vector_for(d.sequence.pattern.x)
				expect(vec.is_equal_approx(aim) and d.input.using_pad==(pads[i]>=0),"P%d prompt and axis"%(i+1))
			d.step(DT,1.+tick*DT)
	for i in 4:
		var d:=active[i]
		expect(d.air.safe and d.landed>0. and d.combos==1 and d.tricks==d.sequence.count() and d.reset_cooldown<=0.,"P%d mixed field %d"%[i+1,mask])


func trigger_threshold(c: Course) -> void:
	var d:=Driver.new(c,0,0,true,true)
	d.steering_help=0
	d.steer=.23
	d.input.steer=.23
	d.input.gas=1.
	d.speed=67.
	var road:=c.roads[c.first]
	d.distance=road.at(3.)
	for tick in 103:
		d.input.brake=.41 if tick%2 else .425
		d.step(DT,1.+tick*DT)
		expect(not d.drift and d.slide==0.,"Pedal cannot initiate a drift")
	expect(d.drift_catch==0.,"Constant analogue braking does not rearm the drift")
	d.input.brake=.08
	d.step(DT,2.)
	d.input.brake=.42
	d.step(DT,2.+DT)
	expect(not d.drift and d.drift_catch==0.,"Second brake tap still only brakes")


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.mode=Profile.TRIAL
	Profile.laps=3
	run.call_deferred()


func run() -> void:
	for slot in 4: keyboard(slot,4)
	keyboard(0,1)
	Controls.rebind(0,0,KEY_Z,false)
	Controls.rebind(0,2,KEY_UP,false)
	keyboard(0,4)
	keyboard(1,4)
	for slot in 4: Controls.reset_slot(slot,false)
	controller()
	transition()
	var c:=Course.new()
	trigger_threshold(c)
	for mask in [7,11,13,14,15]: party(c,mask)
	print("Four slots with all pads or one keyboard at each possible seat")
	for pad in [false,true]:
		buttons_only(c,pad)
		for i in Chain.SERIES.size(): combination(c,pad,i)
	print("Input checks ",checks,". Successful combos ",combos,"/",2*Chain.SERIES.size(),", failures ",failures)
	for track in Course.NAMES.size():
		c=Course.new(track)
		Profile.track=track
		for road in c.roads:
			if road.action!="ramp": continue
			ramps+=1
			for high in [false,true]:
				for level in 4: compare(c,road,high,level)
		await process_frame
	expect(ramps==58 and pairs==464 and samples>70000,"Complete coverage")
	print(ramps," ramps, ",pairs," paired launches, ",samples," positions, max delta ",max_delta," m")
	print("Air controls ",checks," checks, ",failures," failures")
	quit(int(failures>0))
