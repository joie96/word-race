extends RefCounted
const Lang = preload("res://i18n/language.gd")
const Devices = preload("res://race/devices.gd")
const WHITE := Color("f5faff")
const GOLD := Color("ffce32")
const ORANGE := Color("ff602c")
const AQUA := Color("65e9ff")
const MUTED := Color("acc7df")
const NIGHT := Color("061329")
const INK := Color("051127eb")
const PLAYERS := [Color("ffd337"),Color("45e8ff"),Color("ff5285"),Color("90ff6b")]
static var faces := {}


static func face(italic := false, bold := true) -> Font:
	var index := int(italic)*2+int(bold)
	if not faces.has(index):
		var system := SystemFont.new()
		system.font_names = PackedStringArray(["Bahnschrift", "Segoe UI","Arial","DejaVu Sans"])
		system.font_weight = 800 if bold else 500
		var variation := FontVariation.new()
		variation.base_font = system
		if italic: variation.variation_transform = Transform2D(Vector2(1,.16),Vector2.DOWN,Vector2.ZERO)
		faces[index] = variation
	return faces[index]


static func type(c: CanvasItem, at: Vector2, value: String, size: int, color := WHITE, italic := false, anchor := 0.0, bold := true, outline := 0) -> void:
	value = Lang.text(value)
	var font := face(italic,bold)
	var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x if anchor!=0. else 0.
	var pos := (at-Vector2(width*anchor,0)).round()
	if outline>0: c.draw_string_outline(font,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,outline,Color("020919cb"))
	c.draw_string(font,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)


static func slab(c: CanvasItem, x: float,y: float,w: float,h: float, color: Color, lean := .2) -> void:
	var k := h*lean
	# All four corners are already in perimeter order. Submit one quad
	# instead of triangulating and allocating a polygon buffer every time.
	c.draw_primitive(PackedVector2Array([Vector2(x+k,y),Vector2(x+w+k,y),Vector2(x+w,y+h),Vector2(x,y+h)]),
			PackedColorArray([color]),PackedVector2Array())


static func stripes(c: CanvasItem, origin: Vector2, height: float, color: Color) -> void:
	for i in 3:
		slab(c,origin.x+i*height*.38,origin.y,height*.236,height,color,.45)


static func button(text: String, width: int, height: int, size := 23, locked := false) -> Button:
	var b := Button.new()
	b.text = Lang.text(text).to_upper()
	b.custom_minimum_size = Vector2(width,height)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",face(true))
	b.add_theme_font_size_override("font_size",size)
	for state in ["normal","focus","pressed","hover","disabled","hover_pressed"]:
		var shape := StyleBoxFlat.new()
		var selected: bool = state in ["focus","pressed","hover_pressed"]
		shape.bg_color = GOLD if selected else (Color("17466bf9") if state=="hover" else Color("0d2341ed"))
		shape.border_width_left = 6 if selected else 3
		shape.border_color = ORANGE if selected else Color("30719b")
		if locked:
			# Remain focusable to inspect the model and its requirements.
			shape.bg_color = Color("4a535f") if selected else (Color("343e4a") if state=="hover" else Color("1e2834f2"))
			shape.border_color = GOLD if selected else Color("636f7b")
		shape.content_margin_left = 24
		shape.skew.x = -.168
		b.add_theme_stylebox_override(state,shape)
	for state in ["focus","pressed","hover_pressed"]:
		b.add_theme_color_override("font_"+state+"_color",WHITE if locked else NIGHT)
	b.add_theme_color_override("font_hover_color",WHITE)
	b.add_theme_color_override("font_color",Color("a7b0bb") if locked else WHITE)
	# A new screen may appear below a stationary, even hidden pointer.
	# Let only a real motion take focus away from keyboard and gamepad.
	b.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseMotion and not event.relative.is_zero_approx() and not b.disabled and not b.has_focus():
			if Devices.pointer_visible or event.relative.length_squared()>=6.25: b.grab_focus())
	return b


static func axis_step(value: float,previous: int) -> int:
	if absf(value)<.32: return 0
	if absf(value)>.56: return 1 if value>0. else -1
	return previous


static func loop_focus(list: Array) -> void:
	for i in list.size():
		var b := list[i] as Button
		b.focus_neighbor_top = b.get_path_to(list[i-1])
		b.focus_neighbor_bottom = b.get_path_to(list[(i+1)%list.size()])
		b.focus_neighbor_left = b.get_path_to(b)
		b.focus_neighbor_right = b.get_path_to(b)
