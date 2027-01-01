extends RefCounted
## A local race owns one seating plan from the join screen through
## the results screen. The keyboard is one device. A disconnected pad
## leaves a reserved seat and never turns into a second keyboard.
const Devices = preload("res://race/devices.gd")
const KEYBOARD := -1
const MISSING := -2
static var open := false
static var host := KEYBOARD
static var available: Array[int] = []
static var places: Array[int] = []
static var missing := {}
static var last := [0,0,0,0]


static func clear() -> void:
	open = false
	host = KEYBOARD
	available.clear()
	places.clear()
	missing.clear()
	last.fill(Devices.KEYBOARD)


static func begin(controller: int,connected: Array) -> void:
	clear()
	open = true
	host = controller
	last[0] = Devices.PAD if controller>=0 else Devices.source
	for id: int in connected:
		if id>=0 and id not in available: available.append(id)
	if host>=0 and host not in available: available.append(host)
	places.append(host)


# A connected device is only a candidate. The order of explicit joins is
# the split-screen order and the order in which drivers use the garage.
static func join(id: int) -> bool:
	if not open or places.size()>=4 or id in places or not missing.is_empty(): return false
	if id!=KEYBOARD and id not in available: return false
	last[places.size()] = Devices.KEYBOARD if id==KEYBOARD else Devices.PAD
	places.append(id)
	return true


static func leave(slot: int) -> bool:
	if slot<=0 or slot>=places.size(): return false
	places.remove_at(slot)
	last.remove_at(slot)
	last.append(Devices.KEYBOARD)
	for id in missing.keys():
		if missing[id]==slot: missing.erase(id)
		elif missing[id]>slot: missing[id]-=1
	return true


static func ready() -> bool:
	return open and places.size() in [2,3,4] and missing.is_empty()


static func changed(id: int,present: bool) -> int:
	if not present: Devices.forget(id)
	if not open: return -1
	if not present:
		available.erase(id)
		var vacant := places.find(id)
		if vacant>=0:
			places[vacant] = MISSING
			missing[id] = vacant
			last[vacant] = Devices.MOUSE
		return vacant
	if id in available: return -1
	available.append(id)
	if places.is_empty() or missing.is_empty(): return -1
	# A known controller reclaims its seat even if several were removed.
	# A replacement with a new ID gets the oldest vacant controller seat.
	var old: int = id if missing.has(id) else missing.keys()[0]
	var vacant: int = missing[old]
	missing.erase(old)
	places[vacant] = id
	last[vacant] = Devices.PAD
	if vacant==0: host = id
	return vacant


static func gamepad(slot: int) -> int:
	if slot>=0 and slot<places.size(): return places[slot]
	return host if slot==0 else MISSING


static func keyboard_slot() -> int:
	return places.find(KEYBOARD) if open and not places.is_empty() else 0


static func accepts(slot: int,event: InputEvent) -> bool:
	if not open or event is InputEventMouse: return true
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return gamepad(slot)>=0 and gamepad(slot)==event.device
	if event is InputEventKey: return event.keycode==KEY_ESCAPE or gamepad(slot)==KEYBOARD
	return false


static func select(slot: int) -> void:
	if not open: return
	var id := gamepad(slot)
	Devices.source = last[slot]
	if id>=0 and Devices.source!=Devices.MOUSE: Devices.source = Devices.PAD
	if id==KEYBOARD and Devices.source==Devices.PAD: Devices.source = Devices.KEYBOARD
	if id==MISSING: Devices.source = Devices.MOUSE
	if Devices.source==Devices.PAD: Devices.controller = id
	Devices.motion = Vector2.ZERO


# Mouse gestures are shared. If there is no corresponding gesture, show
# the binding that this seat can actually use, even just after a click.
static func prompt(slot: int,keyboard: Array,pad: Array,mouse: Array = []) -> Array:
	if not open: return Devices.select(keyboard,pad,mouse)
	if Devices.source==Devices.MOUSE and not mouse.is_empty(): return mouse
	var id := gamepad(slot)
	if id==MISSING: return mouse
	return pad if id>=0 else keyboard


static func remember(slot: int) -> void:
	if open and slot>=0 and slot<last.size(): last[slot] = Devices.source


static func seat_label(slot: int) -> String:
	var id := gamepad(slot)
	if id==KEYBOARD: return "KEYBOARD"
	if id==MISSING: return "DISCONNECTED"
	return "GAMEPAD %d"%(id+1)
