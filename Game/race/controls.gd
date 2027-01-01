extends RefCounted
## The sole keyboard carries its custom layout to whichever seat owns
## it. Gamepad layouts are independent and follow player numbers.
const Lang = preload("res://i18n/language.gd")
const Seating = preload("res://race/seating.gd")
const Devices = preload("res://race/devices.gd")
const KEYS := [KEY_W,KEY_S,KEY_A,KEY_D,KEY_SPACE,KEY_SHIFT,KEY_C,KEY_Y,KEY_F,KEY_V,KEY_R,KEY_Q,KEY_E]
# Virtual buttons use a range outside the Godot JoyButton enumeration.
# Keeping triggers in the binding map allows an actual pedal swap.
const RT := 101
const LT := 102
const R_LEFT := 103
const R_RIGHT := 104
const LEGACY_PAD := [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,
	JOY_BUTTON_X,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_Y,JOY_BUTTON_LEFT_SHOULDER,
	JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_LEFT_STICK]
const BUTTONS := [RT,LT,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,
	JOY_BUTTON_X,JOY_BUTTON_A,JOY_BUTTON_RIGHT_STICK,JOY_BUTTON_LEFT_SHOULDER,
	JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_Y,R_LEFT,R_RIGHT]
const BUTTON_LABELS := {
	RT:"RT",LT:"LT",R_LEFT:"RS ←",R_RIGHT:"RS →",
	JOY_BUTTON_A:"A",JOY_BUTTON_B:"B",JOY_BUTTON_X:"X",JOY_BUTTON_Y:"Y",
	JOY_BUTTON_LEFT_SHOULDER:"LB",JOY_BUTTON_RIGHT_SHOULDER:"RB",
	JOY_BUTTON_LEFT_STICK:"L3",JOY_BUTTON_RIGHT_STICK:"R3",JOY_BUTTON_BACK:"Select",
	JOY_BUTTON_DPAD_LEFT:"←",JOY_BUTTON_DPAD_RIGHT:"→",JOY_BUTTON_DPAD_UP:"↑",JOY_BUTTON_DPAD_DOWN:"↓"
}
const AXES := [2,3,8,9,11,12]
const AXIS_NAMES := {2:"LS ←",3:"LS →",8:"LS ↑",9:"LS ↓",11:"LS ←",12:"LS →"}
const ACTIONS := ["Throttle","Brake / Reverse","Left","Right","Handbrake","NitroX","Camera","Look Back","Front Flip","Back Flip","Reset Car","Roll Left","Roll Right"]
const SHORT_KEYS := {
	KEY_PAGEUP:"PgUp",KEY_PAGEDOWN:"PgDn",KEY_KP_DIVIDE:"Num /",KEY_KP_MULTIPLY:"Num *",
	KEY_SHIFT:"Shift",KEY_CTRL:"Ctrl",KEY_SPACE:"Space",KEY_UP:"↑",KEY_LEFT:"←",KEY_RIGHT:"→",KEY_DOWN:"↓",
	KEY_DELETE:"Del",KEY_INSERT:"Ins",KEY_END:"End",KEY_HOME:"Home",KEY_BACKSPACE:"Backspace",
	KEY_KP_0:"Num 0",KEY_KP_1:"Num 1",KEY_KP_2:"Num 2",KEY_KP_3:"Num 3",KEY_KP_4:"Num 4",KEY_KP_5:"Num 5",
	KEY_KP_6:"Num 6",KEY_KP_7:"Num 7",KEY_KP_8:"Num 8",KEY_KP_9:"Num 9",KEY_KP_ADD:"Num +"
}
static var keys := KEYS.duplicate()
static var pads := [BUTTONS.duplicate(),BUTTONS.duplicate(),BUTTONS.duplicate(),BUTTONS.duplicate()]
var gas := 0.0
var brake := 0.0
var steer := 0.0
var drift := false
var boost := false
var look_back := false
var camera_tap := false
var recover_tap := false
var flip := 0.
var roll := 0.
var camera_held := false
var recover_held := false
var pad := -1
var using_pad := false
var source_event := -1
var forward_held := false
var back_held := false
var pad_mask := 0
var keyboard_mask := 0
var approach_steer := 0.
var carry_time := 0.


static func device(index: int, count: int) -> int:
	if count>1 and Seating.open and Seating.places.size()==count: return Seating.gamepad(index)
	var connected := Input.get_connected_joypads()
	if count==1: return connected[0] if not connected.is_empty() else Seating.KEYBOARD
	var n := index-int(connected.size()<count)
	if n<0: return Seating.KEYBOARD
	return connected[n] if n<connected.size() else Seating.MISSING


static func key_name(index: int, action: int, gamepad := false) -> String:
	if gamepad:
		if action in AXES: return AXIS_NAMES[action]
		return BUTTON_LABELS.get(pads[index][action],"?")
	var code: Key = keys[action]
	return Lang.text(SHORT_KEYS.get(code,OS.get_keycode_string(code)))


# Navigation is identical for the keyboard on any seat.
const MENU_KEYS := [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_H,KEY_ENTER,KEY_F,KEY_NONE,KEY_NONE,KEY_NONE,KEY_ESCAPE,KEY_Q,KEY_E]


static func menu_label(action: int) -> String:
	var k: Key = MENU_KEYS[action]
	return Lang.text(SHORT_KEYS.get(k,OS.get_keycode_string(k)))


static func host_back(event: InputEvent) -> bool:
	if event is InputEventKey:
		return event.pressed and not event.echo and event.keycode==KEY_ESCAPE
	if event is InputEventJoypadButton:
		return event.pressed and event.button_index==JOY_BUTTON_B and Seating.accepts(0,event)
	return event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT


static func guide() -> String:
	if keys==KEYS: return Lang.text("WASD  ·  SPACE  ·  SHIFT")
	return Lang.text("Custom keys  ·  ")+key_name(0,0)+"  /  "+key_name(0,1)


static func valid_binding(code: int, gamepad: bool) -> bool:
	if gamepad:
		return BUTTON_LABELS.has(code) and code not in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN,R_LEFT,R_RIGHT]
	return code>0 and code not in [KEY_ESCAPE,KEY_ALT,KEY_META,KEY_UNKNOWN] and not OS.get_keycode_string(code).is_empty()


static func rebind(index: int, action: int, code: int, gamepad: bool) -> String:
	var row: Array = pads[index] if gamepad else keys
	if not valid_binding(code,gamepad) or (gamepad and action in AXES): return "That key is reserved."
	var conflict := row.find(code)
	var swap := ""
	if conflict>=0 and conflict!=action:
		row[conflict] = row[action]
		swap = Lang.text("Swapped with ")+Lang.text(ACTIONS[conflict])
	row[action] = code
	return swap


static func reset_slot(index: int, gamepad: bool) -> void:
	if gamepad: pads[index] = BUTTONS.duplicate()
	else: keys = KEYS.duplicate()


static func save_controls(file: ConfigFile) -> void:
	file.set_value("bindings","keys0",keys)
	for i in 4:
		file.set_value("bindings","pad%d"%i,pads[i])


static func load_controls(file: ConfigFile) -> void:
	keys = KEYS.duplicate()
	for i in 4:
		pads[i] = BUTTONS.duplicate()
		var buttons = file.get_value("bindings","pad%d"%i,BUTTONS)
		if buttons is Array:
			if buttons==LEGACY_PAD: buttons = BUTTONS
			elif buttons.size()==11: buttons = buttons+[R_LEFT,R_RIGHT]
			if _valid_row(buttons,true,{}): pads[i] = buttons.duplicate()
	# Retain the former P1 keyboard on existing profiles. Other saved
	# keyboard layouts never reserve or steal keys from this one.
	var row = file.get_value("bindings","keys0",KEYS)
	if not row is Array or row.size() not in [11,ACTIONS.size()]: return
	row = row.duplicate()
	if row.size()==11 and row[8]==KEY_Q and row[9]==KEY_E:
		row[8] = 0
		row[9] = 0
	if row.size()==11: row.append_array([0,0])
	var used := {}
	if not _valid_row(row,false,used): return
	for j in ACTIONS.size():
		if row[j]!=0: continue
		var preferred: int = KEYS[j]
		if used.has(preferred):
			for alternative in KEYS:
				if not used.has(alternative):
					preferred = alternative
					break
		row[j] = preferred
		used[preferred] = true
	keys = row


static func _valid_row(row: Array,gamepad: bool,used: Dictionary) -> bool:
	if row.size()!=ACTIONS.size(): return false
	for j in row.size():
		var code = row[j]
		if not code is int: return false
		if not gamepad and code==0 and j in [8,9,11,12]: continue
		if used.has(code): return false
		if gamepad and j in AXES:
			if code!=BUTTONS[j]: return false
		elif not valid_binding(code,gamepad): return false
		used[code] = true
	return true


func button(code: JoyButton) -> bool:
	return pad >= 0 and Input.is_joy_button_pressed(pad,code)


static func axis_response(raw: float,deadzone := .105) -> float:
	var n := clampf((absf(raw)-deadzone)/(1.-deadzone),0.,1.)
	return signf(raw)*lerpf(n,n*n,.32)


func stick(code: JoyAxis) -> float:
	if pad<0: return 0.
	return axis_response(Input.get_joy_axis(pad,code))


# Use a circular dead zone for stunt axes. At the rim of a real
# thumbstick a diagonal is about (0.707,0.707), not (1,1). Applying
# the road steering curve twice would slow down only diagonal tricks.
func stunt_stick(x: JoyAxis,y: JoyAxis) -> Vector2:
	if pad<0: return Vector2.ZERO
	var raw := Vector2(Input.get_joy_axis(pad,x),-Input.get_joy_axis(pad,y))
	var magnitude := raw.length()
	if magnitude<.122: return Vector2.ZERO
	var force := axis_response(magnitude,.122)
	return raw*(force/magnitude)


func pedal(right: bool) -> float:
	if pad<0: return 0.
	var axis := JOY_AXIS_TRIGGER_RIGHT if right else JOY_AXIS_TRIGGER_LEFT
	return clampf((Input.get_joy_axis(pad,axis)-.035)/.965,0.,1.)


func strength(code: int) -> float:
	if code==RT or code==LT: return pedal(code==RT)
	return float(button(code as JoyButton))


func hint(source: int) -> void:
	source_event = source
	using_pad = source==Devices.PAD


func read(index: int, count: int, airborne := false,dt := 1./120.) -> void:
	poll(index,count,device(index,count),airborne,dt)


static func mask(throttle: float,stop: float,horizontal: float,handbrake: bool,nx: bool,cam: bool,rear: bool,
		recover: bool,barrel: float,pitch: float,vertical: float) -> int:
	# Use actuation edges for prompts. A held key or an idle stick cannot
	# steal the HUD back when the driver switches to the other device.
	return int(throttle>.08) | int(stop>.08)<<1 | int(horizontal<-.09)<<2 | int(horizontal>.09)<<3 | \
		int(handbrake)<<4 | int(nx)<<5 | int(cam)<<6 | int(rear)<<7 | int(recover)<<8 | \
		int(barrel<-.09)<<9 | int(barrel>.09)<<10 | int(pitch<-.09)<<11 | int(pitch>.09)<<12 | \
		int(vertical<-.09)<<13 | int(vertical>.09)<<14


func poll(index: int,count: int,gamepad: int,airborne := false,dt := 1./120.) -> void:
	var k: Array = keys
	var use_keys := count==1 or gamepad==Seating.KEYBOARD
	var b: Array = pads[index]
	if pad!=gamepad:
		using_pad = gamepad>=0 and (count>1 or Devices.source==Devices.PAD)
		pad_mask = 0
		keyboard_mask = 0
	pad = gamepad
	var throttle := use_keys and Input.is_key_pressed(k[0])
	var stop := use_keys and Input.is_key_pressed(k[1])
	var direction := float(Input.is_key_pressed(k[3]))-float(Input.is_key_pressed(k[2])) if use_keys else 0.
	var hand := use_keys and Input.is_key_pressed(k[4])
	var nx := use_keys and Input.is_key_pressed(k[5])
	var view := use_keys and Input.is_key_pressed(k[6])
	var rear := use_keys and Input.is_key_pressed(k[7])
	var pitch := float(Input.is_key_pressed(k[8]))-float(Input.is_key_pressed(k[9])) if use_keys else 0.
	var recover := use_keys and Input.is_key_pressed(k[10])
	var barrel := float(Input.is_key_pressed(k[12]))-float(Input.is_key_pressed(k[11])) if use_keys else 0.
	if use_keys and k==KEYS:
		var old_gas := Input.is_key_pressed(KEY_O)
		var old_brake := Input.is_key_pressed(KEY_K)
		throttle = throttle or old_gas or Input.is_key_pressed(KEY_UP)
		stop = stop or old_brake or Input.is_key_pressed(KEY_DOWN)
		if old_gas or old_brake:
			if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_S):
				pitch = float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S))
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_RIGHT):
			direction = float(Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_LEFT))
		nx = nx or Input.is_key_pressed(KEY_P)
		view = view or Input.is_key_pressed(KEY_T)
	var rt := strength(b[0])
	var lt := strength(b[1])
	# Preserve analogue pedals on older, personalised gamepad layouts.
	if not b.has(RT): rt = maxf(rt,pedal(true))
	if not b.has(LT): lt = maxf(lt,pedal(false))
	var horizontal := float(button(JOY_BUTTON_DPAD_RIGHT))-float(button(JOY_BUTTON_DPAD_LEFT))
	var vertical := float(button(JOY_BUTTON_DPAD_UP))-float(button(JOY_BUTTON_DPAD_DOWN))
	var left_y := -stick(JOY_AXIS_LEFT_Y)
	var right_x := stick(JOY_AXIS_RIGHT_X)
	var right_y := -stick(JOY_AXIS_RIGHT_Y)
	if airborne:
		var primary := stunt_stick(JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y)
		var secondary := stunt_stick(JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y)
		left_y = primary.y
		if is_zero_approx(horizontal): horizontal = primary.x
		right_x = secondary.x
		right_y = secondary.y
	elif is_zero_approx(horizontal): horizontal = stick(JOY_AXIS_LEFT_X)
	var pad_hand := strength(b[4])>.45
	var pad_nx := strength(b[5])>.45 or (not b.has(JOY_BUTTON_RIGHT_SHOULDER) and button(JOY_BUTTON_RIGHT_SHOULDER))
	var pad_view := strength(b[6])>.45
	var pad_rear := strength(b[7])>.45
	var pad_recover := strength(b[10])>.45
	var keyboard := mask(float(throttle),float(stop),direction,hand,nx,view,rear,recover,barrel,pitch,0.)
	var controller := mask(rt,lt,horizontal,pad_hand,pad_nx,pad_view,pad_rear,pad_recover,
		right_x,vertical if vertical else right_y,left_y if airborne else 0.)
	if pad<0 or (keyboard & ~keyboard_mask)!=0: using_pad = false
	elif (controller & ~pad_mask)!=0: using_pad = true
	if source_event>=0:
		using_pad = pad>=0 and source_event==Devices.PAD
		source_event = -1
	keyboard_mask = keyboard
	pad_mask = controller
	gas = maxf(float(throttle),rt)
	brake = maxf(float(stop),lt)
	steer = direction if direction else horizontal
	drift = hand or pad_hand
	boost = nx or pad_nx
	look_back = rear or pad_rear
	roll = barrel if barrel else right_x
	flip = pitch if pitch else (vertical if vertical else right_y)
	if airborne:
		# Driving keys and the primary stick now apply torque only. A pedal
		# held on the ramp stays inert until it has first been released.
		forward_held = forward_held and throttle
		back_held = back_held and stop
		var nose := float(throttle and not forward_held)-float(stop and not back_held)
		if not nose: nose = vertical if vertical else left_y
		if nose: flip = nose
		# A last correction on the lip can still be held for a few ticks.
		# Only carry-over gets a short release window. A fresh direction,
		# a stronger stick deflection or a diagonal stunt acts instantly.
		var inherited := steer*approach_steer>0. and absf(steer)<=absf(approach_steer)+.16
		if inherited and carry_time>.0001 and absf(flip)<.05:
			carry_time=maxf(0.,carry_time-dt)
		else:
			carry_time=0.
			if steer: roll = steer
		steer = 0.
	else:
		forward_held = throttle
		back_held = stop
		approach_steer = steer
		carry_time = 1./12.
	var cam := view or pad_view
	camera_tap = cam and not camera_held
	camera_held = cam
	recover = recover or pad_recover
	recover_tap = recover and not recover_held
	recover_held = recover
