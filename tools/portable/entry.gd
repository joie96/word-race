extends Control

# This loading screen is part of the exported game. Once mounted, the
# original menu and all races run in this same Godot process.
const DataStream := preload("res://data_stream.gd")
const ART := preload("res://art.jpg")
const GOLD := Color("ffce32")
const AQUA := Color("65e9ff")
const NIGHT := Color("061329")
const WHITE := Color("f5faff")
const MUTED := Color("acc7df")
const GIB := 1073741824.0

var plan: Dictionary
var data: DataStream
var task: Thread
var state := "initial"
var german := OS.get_locale_language() == "de"
var prepare_only := OS.get_cmdline_user_args().has("--prepare-data")
var headless := DisplayServer.get_name() == "headless"
var quit_requested := false
var previous_fps := 0
var previous_quit := true
var strong: Font
var normal: Font
var title: Font
var action: Button
var leave: Button
var view := ["initial",0,0]
var _last_log := -1


func _ready() -> void:
	plan = JSON.parse_string(FileAccess.get_file_as_string("res://data.plan"))
	print("World Race portable ", plan.platform," ",plan.version)
	previous_quit = get_tree().auto_accept_quit
	previous_fps = Engine.max_fps
	get_tree().auto_accept_quit = false
	Engine.max_fps = 60
	if not headless:
		normal = face(500)
		strong = face(800)
		var variation := FontVariation.new()
		variation.base_font = strong
		variation.variation_transform = Transform2D(Vector2(1.0,0.16),Vector2.DOWN,Vector2.ZERO)
		title = variation
		action = button(continue_download)
		leave = button(exit_game)
		resized.connect(layout)
		layout()
	start(prepare_only)


func face(weight: int) -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Bahnschrift","Segoe UI","DejaVu Sans"])
	font.font_weight = weight
	return font


func button(callback: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(286,52)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font",title)
	btn.add_theme_font_size_override("font_size",19)
	for style in ["normal","focus","pressed","hover","disabled"]:
		var active: bool = style in ["focus","pressed","hover"]
		var box := StyleBoxFlat.new()
		box.bg_color = GOLD if active else Color("123455")
		box.skew.x = -0.15
		box.border_width_left = 5
		box.border_color = Color("ff602c") if active else Color("256491")
		btn.add_theme_stylebox_override(style,box)
		btn.add_theme_color_override("font_"+style+"_color",NIGHT if active else WHITE)
	btn.add_theme_color_override("font_color",WHITE)
	btn.pressed.connect(callback)
	btn.hide()
	add_child(btn)
	return btn


func layout() -> void:
	var edge := (size.x-minf(1180.0,size.x-96.0))*0.5
	action.position = Vector2(size.x-edge-286,size.y-157)
	leave.position = Vector2(action.position.x,size.y-95 if action.visible else size.y-126)
	queue_redraw()


func localize(en: String, de: String) -> String:
	return de if german else en


func amount(bytes: int) -> String:
	var value := "%.2f" % (bytes/GIB)
	return (value.replace(".",",") if german else value)+" GiB"


func start(confirmed: bool) -> void:
	state = "initial"
	view = ["initial",0,0]
	data = DataStream.new(plan,OS.get_executable_path().get_base_dir())
	if not headless:
		action.hide()
		leave.text = localize("SAVE AND QUIT","PAUSIEREN UND BEENDEN")
		leave.visible = confirmed
		if confirmed:
			leave.release_focus()
		layout()
	task = Thread.new()
	if task.start(data.run.bind(confirmed)) != OK:
		task = null
		finish("thread")


func continue_download() -> void:
	if not task:
		start(true)


func exit_game() -> void:
	if task:
		quit_requested = true
		data.cancel()
	else:
		get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		exit_game()


func _exit_tree() -> void:
	if task:
		data.cancel()
		task.wait_to_finish()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		exit_game()


func _process(_delta: float) -> void:
	if not task:
		return
	if task.is_alive():
		var status := data.status()
		if view != status:
			view = status
			state = view[0]
			if headless and int(view[2]) > 0:
				var percent := int(float(view[1])*100.0/int(view[2]))
				if floori(percent*0.1) != _last_log:
					print("Portable ",state," ",percent,"%")
					_last_log = floori(percent*0.1)
			queue_redraw()
		return
	var result: String = task.wait_to_finish()
	task = null
	if quit_requested or result == "cancel":
		get_tree().quit()
		return
	finish(result)


func finish(result: String) -> void:
	if result == "ready":
		print("Portable data ready: ", data.pack)
		if prepare_only:
			get_tree().quit()
			return
		if ProjectSettings.load_resource_pack(data.pack):
			Engine.max_fps = previous_fps
			get_tree().auto_accept_quit = previous_quit
			if get_tree().change_scene_to_file("res://menu/menu.tscn") == OK:
				return
		result = "mount"
	state = result
	if headless or prepare_only:
		print("Portable data unavailable: ",state)
		get_tree().quit(2)
		return
	var resume := FileAccess.file_exists(data.pack+".part")
	action.text = localize("RETRY","ERNEUT VERSUCHEN")
	if result == "ask":
		action.text = localize("RESUME","FORTSETZEN") if resume else localize("DOWNLOAD","HERUNTERLADEN")
	action.show()
	leave.text = localize("QUIT","BEENDEN")
	leave.show()
	action.grab_focus()
	layout()


func message() -> Array:
	match state:
		"ask":
			return [localize("GAME DATA","SPIELDATEN") + "    /    " + amount(data.total),
				localize("Save the game data beside this file once, then play offline.",
					"Einmal herunterladen, danach offline spielen. Die Daten bleiben im Spielordner.")]
		"verify","resume":
			return [localize("CHECKING DATA","DATEN WERDEN GEPRÜFT"),
				localize("Checking the files already on this device.","Vorhandene Dateien werden geprüft.")]
		"download","retry":
			return [localize("LOADING GAME DATA","SPIELDATEN WERDEN GELADEN") if state == "download" else localize("RECONNECTING","NEUER VERBINDUNGSVERSUCH"),
					amount(view[1])+"   /   "+amount(view[2])]
		"busy":
			return [localize("GAME ALREADY OPEN","SPIEL BEREITS GEÖFFNET"),
				localize("Finish the current download in the other window.","Schließe den laufenden Download im anderen Fenster ab.")]
		"network":
			return [localize("CONNECTION LOST","VERBINDUNG UNTERBROCHEN"),
				localize("Check your connection and resume. Verified data is kept.","Prüfe deine Verbindung und setze den Download fort. Geprüfte Daten bleiben erhalten.")]
		"folder","space":
			return [localize("CANNOT SAVE GAME DATA","SPEICHERN NICHT MÖGLICH"),
				localize("Move the game to a writable folder with 7 GiB free.","Verschiebe das Spiel in einen beschreibbaren Ordner mit 7 GiB freiem Speicher.")]
		"checksum","mount","thread":
			return [localize("DATA CHECK FAILED","DATENPRÜFUNG FEHLGESCHLAGEN"),
				localize("Retry to check the data. Remove damaged local .bin files first.",
					"Prüfe die Daten erneut. Entferne vorher beschädigte lokale .bin-Dateien.")]
	return [localize("LOADING","LADEN"),""]


func _draw() -> void:
	if headless or not data:
		return
	var panel := size.y-194.0
	var region := Rect2(0,0,size.x,panel+12)
	var scale_factor := maxf(region.size.x/ART.get_width(),region.size.y/ART.get_height())
	var source := region.size/scale_factor
	var offset := (Vector2(ART.get_size())-source)*Vector2(0.5,0.4)
	offset.y = minf(offset.y,116.0)
	draw_texture_rect_region(ART,region,Rect2(offset,source))
	draw_colored_polygon(PackedVector2Array([Vector2(0,panel+8),Vector2(size.x,panel-8),size,Vector2(0,size.y)]),NIGHT)
	draw_line(Vector2(0,panel+8),Vector2(size.x,panel-8),AQUA,3,true)
	var margin := (size.x-minf(1180.0,size.x-96.0))*0.5
	var width := size.x-2*margin-333
	var text := message()
	draw_string(strong,Vector2(margin,panel+44),"WORLD RACE    /    "+str(plan.version),HORIZONTAL_ALIGNMENT_LEFT,width,16,AQUA)
	draw_string(title,Vector2(margin,panel+84),text[0],HORIZONTAL_ALIGNMENT_LEFT,width,31,WHITE)
	draw_multiline_string(normal,Vector2(margin,panel+117),text[1],HORIZONTAL_ALIGNMENT_LEFT,width,19,2,MUTED)
	if task and int(view[2]) > 0:
		var ratio := clampf(float(view[1])/int(view[2]),0,1)
		draw_rect(Rect2(margin,panel+140,width,7),Color("163d60"))
		draw_rect(Rect2(margin,panel+140,width*ratio,7),GOLD)
		draw_string(strong,Vector2(margin,panel+117),"%d%%" % int(ratio*100),HORIZONTAL_ALIGNMENT_RIGHT,width,20,GOLD)
