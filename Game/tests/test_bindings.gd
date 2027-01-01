extends SceneTree
## For each local slot, swap each binding against all other defaults and
## some unassigned keys. Test the guide, saved profile and actual signals.
## Axis movement is covered by test_airinput and cannot be rebound.
const Controls = preload("res://race/controls.gd")
const Glyphs = preload("res://ui/glyphs.gd")
var checks:=0
var failures:=0
var remaps:=[0,0]
var events:=[0,0]


func expect(ok:bool,why:String) -> void:
	checks+=1
	if ok: return
	failures+=1
	if failures<12: print("Fail ",why)


func press(code:int,pad:bool,id:int,on:bool) -> void:
	var msg: InputEvent
	if not pad:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=on
		msg=e
	elif code==Controls.RT or code==Controls.LT:
		var e:=InputEventJoypadMotion.new()
		e.axis=JOY_AXIS_TRIGGER_RIGHT if code==Controls.RT else JOY_AXIS_TRIGGER_LEFT
		e.axis_value=1. if on else 0.
		e.device=id
		msg=e
	else:
		var e:=InputEventJoypadButton.new()
		e.button_index=code
		e.pressed=on
		e.device=id
		msg=e
	Input.parse_input_event(msg)
	Input.flush_buffered_events()
	events[int(pad)]+=1


func active(p:Controls) -> Array:
	return [p.gas>.5,p.brake>.5,p.steer<-.5,p.steer>.5,p.drift,p.boost,p.camera_tap,p.look_back,p.flip>.5,p.flip<-.5,p.recover_tap,p.roll<-.5,p.roll>.5]


func check_one(slot:int,action:int,code:int,pad:bool) -> void:
	Controls.load_controls(ConfigFile.new())
	var row:Array=Controls.pads[slot] if pad else Controls.keys
	if row[action]==code: return
	Controls.rebind(slot,action,code,pad)
	var id:=slot+9 if pad else -1
	var index:=int(pad)
	var ctx:="P%d %s action %d code %d "%[slot+1,"pad" if pad else "key",action,code]
	remaps[index]+=1
	var b:=ConfigFile.new()
	Controls.save_controls(b)
	var previous:=Controls.pads.duplicate(true) if pad else Controls.keys.duplicate(true)
	var disk:=ConfigFile.new()
	expect(disk.parse(b.encode_to_text())==OK,ctx+"serialized profile")
	Controls.load_controls(disk)
	expect(Controls.pads==previous if pad else Controls.keys==previous,ctx+"round trip")
	expect(Glyphs.binding(slot,action,pad)==[code if pad else Controls.key_name(slot,action)],ctx+"binding")
	var p:=Controls.new()
	p.poll(slot,4,id,false)
	press(code,pad,id,true)
	p.poll(slot,4,id,false)
	var responses:=active(p)
	expect(responses[action] and responses.count(true)==1 and p.using_pad==pad,ctx+"drive "+str(responses))
	press(code,pad,id,false)
	p.poll(slot,4,id,false)
	expect(not active(p).has(true),ctx+"drive reset")
	if not pad and action in [0,1,2,3]:
		press(code,false,id,true)
		p.poll(slot,4,id,true)
		var vals:=[p.flip,-p.flip,-p.roll,p.roll]
		expect(vals[action]==1. and p.steer==0.,ctx+"flight")
		press(code,false,id,false)
		p.poll(slot,4,id,true)
	var symbols:=Glyphs.guide(slot,4,pad)
	expect(symbols==([Glyphs.TILT_UP_LEFT,&"diagonal"] if pad else [&"Roll and flip together"]),ctx+"stunt guide")
	for j in 4:
		var ac:int=[5,6,4,10][j]
		var keycode:int=Controls.pads[slot][ac] if pad else Controls.keys[ac]
		var shown:=Glyphs.guide(slot,[6,7,5,8][j],pad)
		expect(shown[0]==(keycode if pad else Controls.key_name(slot,ac)),ctx+"symbol "+str(j))
		press(keycode,pad,id,true)
		p.poll(slot,4,id,true)
		var flags:=[p.boost,p.camera_tap,p.drift,p.recover_tap]
		expect(flags[j] and flags.count(true)==1 and p.steer==0. and p.roll==0. and p.flip==0.,ctx+"command "+str(ac)+" "+str(flags))
		press(keycode,pad,id,false)
		p.poll(slot,4,id,true)
		expect(not active(p).has(true),ctx+"release")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var keys:=Controls.KEYS.duplicate()
	for code in Controls.SHORT_KEYS.keys()+range(KEY_A,KEY_Z+1)+range(KEY_0,KEY_9+1)+range(KEY_F1,KEY_F12+1)+[KEY_TAB]:
		if code not in keys and Controls.valid_binding(code,false): keys.append(code)
	for slot in 4:
		for action in Controls.ACTIONS.size():
			for code in keys: check_one(slot,action,code,false)
			await process_frame
			if action in Controls.AXES: continue
			for code in Controls.BUTTON_LABELS:
				if Controls.valid_binding(code,true): check_one(slot,action,code,true)
		print("P",slot+1," done. ",checks," checks, ",failures," failures")
	expect(remaps[0]>=2860 and remaps[1]>=280,"Button coverage")
	print("Remaps ",remaps," keyboard / Xbox. Press and release events ",events)
	print("Prompts ",checks," checks, ",failures," failures")
	quit(int(failures>0))
