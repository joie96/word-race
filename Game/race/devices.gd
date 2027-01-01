extends RefCounted
## UI navigation follows the last deliberate input, even while the game
## is paused. Driver HUDs additionally route inputs to their own seat.
enum { KEYBOARD, MOUSE, PAD }
static var source := KEYBOARD
static var controller := -1
static var axes := {}
static var motion := Vector2.ZERO
# A seat change may select a different glyph set without moving a real
# pointer. Only deliberate device events change the cursor itself.
static var pointer_visible := false


static func sync_pointer() -> void:
	var mode := Input.MOUSE_MODE_VISIBLE if pointer_visible else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode!=mode: Input.mouse_mode = mode


static func forget(id: int) -> void:
	for key: Vector2i in axes.keys():
		if key.x==id: axes.erase(key)
	if id==controller:
		controller = -1
		source = KEYBOARD


static func observe(event: InputEvent) -> bool:
	var next := -1
	if event is InputEventKey:
		if event.pressed and not event.echo: next = KEYBOARD
	elif event is InputEventMouseButton:
		if event.pressed: next = MOUSE
	elif event is InputEventMouseMotion:
		# Subpixel drift and window-manager warps are not a device switch.
		if event.relative.is_zero_approx(): return false
		motion += event.relative
		if motion.length_squared()>=6.25: next = MOUSE
	elif event is InputEventJoypadButton:
		if event.pressed: next = PAD
	elif event is InputEventJoypadMotion:
		var key := Vector2i(event.device,event.axis)
		var trigger: bool = event.axis in [JOY_AXIS_TRIGGER_LEFT,JOY_AXIS_TRIGGER_RIGHT]
		var threshold := .097 if trigger else .185
		var amount: float = event.axis_value
		if absf(amount)<threshold*.78:
			axes.erase(key)
			return false
		var previous: float = axes.get(key,0.)
		# Compare with the last recognised movement, so slow stick sweeps
		# still switch prompts and a held trigger never takes them back.
		if absf(amount)<threshold or absf(amount-previous)<.082: return false
		axes[key] = amount
		if absf(amount)>absf(previous) or previous*amount<0.: next = PAD
	if next<0: return false
	source = next
	if pointer_visible!=(next==MOUSE):
		pointer_visible = next==MOUSE
		sync_pointer()
	if next==PAD: controller = event.device
	motion = Vector2.ZERO
	return true


static func select(keyboard: Array,pad: Array,mouse: Array = []) -> Array:
	if source==PAD: return pad
	if source==MOUSE and not mouse.is_empty(): return mouse
	return keyboard
