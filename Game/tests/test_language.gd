extends SceneTree
## Exercise the same rows and save files that the exported game uses.
const P = preload("res://core/profile.gd")
const Lang = P.Lang
const Menu = preload("res://menu/menu.gd")
const Hints = preload("res://menu/unlock_hints.gd")
const Card = preload("res://menu/track_card.gd")
const Chain = preload("res://race/combo.gd")
const Driver = preload("res://race/driver.gd")
var checks := 0
var failures := 0


func expect(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	if failures < 12: push_error(label)
	failures += 1


func _initialize() -> void:
	P.storage = "user://qa-language-%d-%d/"%[OS.get_process_id(),Time.get_ticks_msec()]
	if DirAccess.make_dir_absolute(P.storage)!=OK:
		quit(1)
		return
	run.call_deferred()


func tokens(pattern: RegEx, phrase: String) -> Array:
	var result := []
	for hit in pattern.search_all(phrase): result.append(hit.get_string())
	# Named slots can move, positional slots cannot.
	if phrase.contains("{"): result.sort()
	return result


func catalog() -> void:
	var pattern := RegEx.create_from_string("[%][0-9.+-]*[dfs%]|[{][a-z]+[}]")
	for key: String in Lang.German.TEXT:
		var localized: String = Lang.German.TEXT[key]
		expect(not localized.is_empty() and Lang.text(key)==localized,"Missing translation for "+key)
		expect(tokens(pattern,key)==tokens(pattern,localized),"Formatting tokens in "+key)
		expect(Lang.text(localized)==localized,"Already translated caption changed for "+key)
	expect(Lang.text("WORLD")=="WORLD" and Lang.text("RACE")=="RACE","Keep the title in both languages")
	expect(Menu.first_track_note("Windows","vulkan").is_empty(),"No Linux hint on Windows")
	expect(Menu.first_track_note("Linux","opengl3").is_empty(),"No Vulkan hint on OpenGL")
	var note := Menu.first_track_note("Linux","vulkan")
	expect(note.contains("shaders") and Lang.text(note).contains("Grafiktreiber"),"Localized first-track note")
	expect(Menu.first_track_note("Linux","vulkan").is_empty(),"Do not repeat the shader hint")
	for id in P.Course.Tour.CATALOG:
		var name: String = P.Course.ALL_NAMES[id]
		expect(Lang.text(name)==name and Lang.text(name.to_upper())==name.to_upper(),"Keep track name "+name)
	for tip in P.Course.ALL_HINTS:
		if not tip.is_empty(): expect(Lang.text(tip)!=tip,"Track hint "+str(tip))
	expect(Chain.caption(Chain.FORWARD,2)=="2× VORWÄRTS","German stunt")
	expect(Driver.nx_award(0.,true)=="TANK VOLL","German NitroX")
	expect(P.Unlocks.number(1.5,true)=="1,5","German decimal")
	for series in P.TourProgress.QUALIFIERS:
		expect(P.TourProgress.qualifier_goal(series)!=P.TourProgress.QUALIFIERS[series].label,"Cup goal "+str(series))
	for car in P.Fleet.NAMES.size():
		for design in range(1,P.Designs.COUNT):
			var goal := P.paint_note(car,design)
			expect(goal.contains("mit diesem Auto") and goal.contains("Strecke "),"German design goal "+goal)
			var box := Hints.layout(goal,396.,3)
			expect(box.lines.size()<=3 and box.px>=14 and " ".join(box.lines)==goal,"Design fits "+goal)


func track_cards() -> void:
	# The pinned data pack and newly generated cards may have different
	# source languages. Both must update while the card stays in memory.
	var tags := {}
	for id: int in P.Course.Tour.ACTIVE:
		var card := load(Card.path(id)) as Card
		if not card:
			expect(false,"Missing track card "+str(id))
			continue
		var raw := card.features
		Lang.set_language("en")
		var english := card.feature_text().split("   •   ",false)
		Lang.set_language("de")
		var german := card.feature_text().split("   •   ",false)
		# Classic cards have a driving tip in place of printed feature tags.
		if id<P.Course.Tour.FIRST and raw.is_empty():
			var tip: String=P.Course.ALL_HINTS[id]
			expect(not tip.is_empty() and Lang.text(tip)!=tip,"Classic advice "+str(id))
			expect(english.is_empty() and german.is_empty(),"Use the tip in both languages "+str(id))
		else:
			expect(not english.is_empty() and english.size()==german.size(),"Track features "+str(id))
		for i in mini(english.size(),german.size()):
			var key := english[i]
			tags[key]=true
			expect(Lang.German.TEXT.get(key,"")==german[i],"Track tag "+key)
			expect(Lang.feature(key)==german[i],"English source "+key)
		expect(card.features==raw,"Keep imported card intact "+str(id))
	Lang.set_language("en")
	for key: String in tags:
		expect(Lang.feature(Lang.German.TEXT.get(key,""))==key,"Restore English "+key)


func disk() -> void:
	P.read_profile()
	expect(Lang.code=="en" and not P.testing,"New English profile")
	P.settings.music=3
	P.records.set_value("unlocks","car3",true)
	expect(P.save_progress(),"Isolated profile")
	var payload := FileAccess.get_file_as_bytes(P.storage.path_join(P.FILE))
	expect(P.set_language("de") and Lang.code=="de","Write German")
	expect(FileAccess.get_file_as_bytes(P.storage.path_join(P.FILE))==payload,"Language keeps the save byte-for-byte")
	expect(not P.set_language("unknown") and Lang.code=="de","Invalid selection")
	Lang.set_language("en")
	P.loaded=false
	P.read_profile()
	expect(Lang.code=="de" and P.settings.music==3 and P.licensed(3),"Restore German, options and progress")
	catalog()
	expect(P.set_language("en"),"Write English")
	Lang.set_language("de")
	P.loaded=false
	P.read_profile()
	expect(Lang.code=="en" and P.licensed(3),"Restore English")
	P.read_preferences(ConfigFile.new())
	expect(Lang.code=="de","Preserve language on previous installations")
	var cfg:=ConfigFile.new()
	cfg.set_value("options","language","?")
	P.read_preferences(cfg)
	expect(Lang.code=="en","Invalid saved locale falls back to English")
	for name in [P.OPTIONS,P.FILE]:
		expect(DirAccess.remove_absolute(P.storage.path_join(name))==OK,"Remove isolated "+name)
	expect(DirAccess.remove_absolute(P.storage)==OK,"Remove isolated profile")
	P.storage="user://"
	P.loaded=false
	P.read_profile()


func run() -> void:
	disk()
	track_cards()
	var card := load(Card.path(19)) as Card
	var first := card.feature_text()
	expect(not first.is_empty() and Lang.text("Options")=="Options","English resource")
	expect(P.Unlocks.number(1.5,true)=="1.5" and Chain.caption(Chain.FORWARD,2)=="2× FORWARD","English counters")
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	var menu := current_scene as Menu
	menu.set_process_input(false)
	await process_frame
	menu.choose("Start")
	menu.focus_index(2)
	menu.choose("Options")
	var row := menu.items.find("Language")
	expect(row>=0 and menu.buttons[row].text.contains("ENGLISH"),"Visible English option")
	expect(menu.row(row)=="Language     ‹  English  ›","English label only")
	menu.focus_index(row)
	await process_frame
	var key := InputEventKey.new()
	key.keycode=KEY_RIGHT
	key.pressed=true
	menu._input(key)
	expect(Lang.code=="de" and menu.cursor==row and menu.buttons[row].text.contains("DEUTSCH"),"Keyboard language switch")
	expect(menu.buttons[0].text.contains("GRAFIK") and menu.back_button.text.contains("ZURÜCK"),"Refresh without leaving Options")
	expect(menu.row(row)=="Sprache     ‹  Deutsch  ›","German label only")
	expect(menu.buttons[row].accessibility_name==menu.row(row),"Accessible current language")
	expect(card.feature_text()!=first,"Translate cached guide")
	key.echo=true
	menu._input(key)
	expect(Lang.code=="de","Ignore repeat")
	var pad := InputEventJoypadButton.new()
	pad.device=0
	pad.pressed=true
	pad.button_index=JOY_BUTTON_DPAD_LEFT
	menu._input(pad)
	pad.pressed=false
	menu._input(pad)
	expect(Lang.code=="en" and menu.cursor==row and card.feature_text()==first,"Gamepad language switch")
	var mouse := InputEventMouseButton.new()
	mouse.pressed=true
	mouse.button_index=MOUSE_BUTTON_LEFT
	mouse.position=menu.buttons[row].get_global_rect().get_center()
	expect(menu.preference_click(mouse) and Lang.code=="de","Mouse language switch")
	menu.back()
	expect(menu.page=="Main Menu" and menu.buttons[0].text=="EINZELSPIELER","German menu, stable routing")
	menu.choose("Single Player")
	menu.choose("Quick Race")
	expect(menu.buttons[2].text=="SCHWER","Difficulty")
	menu.choose("Hard")
	expect(menu.page=="Car" and P.difficulty==2,"German actions keep the correct difficulty")
	menu.queue_free()
	await process_frame
	print("Language: %d captions, %d checks, %d failures"%[Lang.German.TEXT.size(),checks,failures])
	quit(1 if failures else 0)
