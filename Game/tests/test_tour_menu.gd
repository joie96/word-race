extends SceneTree
## Exercise the standalone cup grid, cup-local tracks and shared previews.
## --photos is an optional isolated D3D12 run for UI composition checks.
const Menu = preload("res://menu/menu.gd")
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Seating = preload("res://race/seating.gd")
const Devices = preload("res://race/devices.gd")
var menu: Menu
var photos := false
var failures := 0
var checks := 0


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.settings.quality=0
	photos="--photos" in OS.get_cmdline_user_args()
	run.call_deferred()


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if failures<18: push_error(reason)
	failures+=1


func capture(label: String) -> void:
	if not photos: return
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	var photo := root.get_texture().get_image()
	var file := ProjectSettings.globalize_path("res://../Build/Review320/ui-%s.jpg"%label)
	expect(photo.save_jpg(file,.976)==OK,"save "+label)


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.pressed=true
	expect(menu.browse(event),"key on catalog")


func check_emblems() -> void:
	var labels:=["Rookie","Pro","Elite","Wildcard"]
	var inks:={}
	expect(Menu.MenuCards.EMBLEMS.size()==labels.size(),"one symbol per division")
	for tier: String in labels:
		var texture:=Menu.MenuCards.EMBLEMS.get(tier) as Texture2D
		expect(texture!=null and texture.resource_path.ends_with("/"+tier.to_lower()+".svg"),"vector source for "+tier)
		expect(texture!=null and texture.get_size()==Vector2(96,80),"high resolution emblem for "+tier)
		var details:Dictionary=Course.Tour.CUP_PROFILES[tier]
		var ink:=Color(details.ink)
		expect(not inks.has(ink) and details.hint!="","distinct tint and spoken description for "+tier)
		inks[ink]=true
	var colors:={}
	for n in 5:
		var color:=Menu.MenuCards.course_ink(n+1)
		expect(not colors.has(color) and color.get_luminance()>.28,"one visible ink per course level")
		colors[color]=true
		expect(is_equal_approx(Menu.MenuCards.mark_width(16.,n+1),12.+9.*n),"group grows by one chevron")


func run() -> void:
	check_emblems()
	if photos:
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(1280,720)
		root.gui_disable_input=true
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	menu=current_scene
	menu.set_process_input(false)
	await process_frame
	menu.show_page("Single Player")
	menu.choose("Quick Race")
	menu.choose("Medium")
	menu.choose(menu.items[0])
	expect(menu.page=="Select Cup" and menu.items==Profile.Cup.NAMES,"cup selection before the route")
	expect(menu.picker.visible and not menu.choices.visible and menu.picker.columns==3,"grid, not a simultaneous calendar")
	expect(menu.picker.covers.size()==9,"all covers")
	expect(menu.buttons.size()==9 and menu.cursor==0,"default cup")
	key(KEY_DOWN)
	expect(menu.cursor==3,"row 2")
	key(KEY_RIGHT)
	expect(menu.cursor==4,"column 2")
	key(KEY_HOME)
	key(KEY_UP)
	key(KEY_LEFT)
	expect(menu.cursor==8,"wrap grid")
	key(KEY_END)
	key(KEY_RIGHT)
	key(KEY_DOWN)
	expect(menu.cursor==0,"wrap in the other direction")
	await capture("grid")
	var profiles:={}
	var physical:={}
	for i in 9:
		menu.focus_index(i)
		var stage_levels:Array=Course.Tour.DEMAND[i]
		var tier:String=Course.Tour.PROFILES[i]
		expect(tier in Menu.MenuCards.EMBLEMS and (i>0 or tier=="Wildcard"),"cup class "+str(i))
		expect(Menu.MenuCards.profile_ink(i)==Color(Course.Tour.CUP_PROFILES[tier].ink),"colour matches "+tier)
		var spoken:String=menu.buttons[i].accessibility_name
		expect(spoken.begins_with("Cup "+Course.Tour.CUPS[i]+". Cup class "+tier+". "+Course.Tour.CUP_PROFILES[tier].hint+"."),"announce course demand")
		expect(not spoken.contains("out of 5") and not spoken.contains("Track difficulty"),"no course grade before selecting a cup")
		expect(spoken.contains("Locked")==(not menu.picker.progress.can_enter(i)),"announce lock")
		if i>0: profiles[tier]=true
		expect(stage_levels.size()==Profile.cup(i).full_length(),"one rating per race")
		for n in stage_levels.size():
			var physical_id:=Profile.cup(i).event(n)
			expect(stage_levels[n] in [1,2,3,4,5],"five levels")
			expect(physical.get(physical_id,stage_levels[n])==stage_levels[n],"rating independent of cup")
			physical[physical_id]=stage_levels[n]
		if photos and i in [1,2,3,4]:
			await capture("grid-%d"%i)
		var cover:=menu.picker.covers[i].picture as PortableCompressedTexture2D
		expect(cover and cover.get_size()==Vector2(Menu.WorldPicker.COVER_SIZE),"shared photo "+str(i))
		expect(cover.resource_name=="race-%d"%Course.Tour.FINALS[i],"original race cover from the correct finale "+str(i))
		expect(cover.get_format()==Image.FORMAT_BPTC_RGBA and cover.get_image().has_mipmaps(),"compressed mip chain "+str(i))
		expect(menu.background.texture==cover and not menu.route_guide.active and menu.route_guide.wanted.is_empty(),"no course prefetch on cup focus")
		expect(menu.course.id==Menu.WorldPicker.HERO[i],"hero "+str(i))
		expect(menu.course.id in Course.Tour.CATALOG.slice(Course.Tour.offset(i),Course.Tour.offset(i)+Profile.TourProgress.length(i)),"representative photo")
		menu.choose(menu.items[i])
		if i in [0,1,3]:
			expect(menu.page=="Track" and menu.series_id==i,"enter selected cup")
			expect(not menu.picker.visible and menu.choices.visible,"one level at a time")
			expect(menu.items.size()==(15 if not i else 7),"one calendar")
			for pos in menu.items.size():
				menu.focus_index(pos)
				expect(menu.picker.progress.can_pick(i,pos) and not menu.buttons[pos].disabled,"every course in open cup")
			menu.back()
		else:
			expect(menu.page=="Select Cup" and not menu.loading,"cannot enter locked cup")
			expect(menu.has_qualifier()==(i!=7),"direct shortcut in correct race mode")
			if i==6: await capture("locked-cup")
			var source:=Profile.TourProgress.source_cup(i)
			if i!=7:key(KEY_V)
			if i in [2,6]:
				expect(menu.page=="Track" and menu.series_id==source and menu.course.id==menu.picker.progress.best_qualifier(i),"route to qualifier")
				menu.back()
			elif i!=7:
				expect(menu.page=="Select Cup" and menu.cursor==source,"link to required calendar")
				menu.focus_index(i)
		expect(menu.page=="Select Cup" and menu.cursor==i,"selection retained")
	expect(physical.size()==56 and profiles.size()==4,"all profiles visible without unlocking a cup")
	menu.back()
	expect(menu.page=="Car","back to car")
	menu.show_page("Single Player")
	menu.choose("Time Trial")
	menu.choose(menu.items[0])
	menu.focus_index(6)
	expect(not menu.has_qualifier(),"no podium via the clock")
	menu.choose(menu.items[6])
	expect(menu.page=="Select Cup","trial lock")
	menu.show_page("Single Player")
	menu.choose("Cups")
	expect(menu.items==Profile.Cup.NAMES,"every cup visible")
	for i in 9:
		menu.focus_index(i)
		expect(menu.buttons[i].accessibility_name.contains("Cup class "+str(Course.Tour.PROFILES[i])),"cup profile consistent across race modes")
		if photos and i in [1,3,4,7]: await capture("season-%d"%i)
		menu.choose(menu.items[i])
		if i in [0,1,3]:
			expect(menu.cup_setup() and Profile.cup().series==i and menu.course.id==Profile.cup().event(0),"season start "+str(i))
			if i==0: await capture("calendar")
			menu.back()
		else:
			expect(not menu.loading and menu.has_qualifier()==(i in [4,5,7,8]),"season lock and source cup")
		expect(menu.page=="Cups" and menu.cursor==i,"back "+str(i))
	for id in Course.Tour.ACTIVE: Profile.TourProgress.stamp(Profile.records,id,1)
	Profile.TourProgress.stamp(Profile.records,44,Profile.TourProgress.FINISH,411.)
	Profile.records.set_value("series",Profile.cup(5).score_key(0)+"_rank",3)
	var league := Profile.cup(6)
	league.stage=6
	league.points[0]=58
	league.difficulty=2
	Profile.cup(3).stage=3
	Profile.select_cup(6)
	Profile.records.set_value("series",league.score_key(1)+"_won",true)
	Profile.records.set_value("series",Profile.cup(1).score_key(0)+"_rank",2)
	Profile.records.set_value("series",Profile.cup(3).score_key(2)+"_rank",3)
	menu.show_page("Cups")
	expect(menu.items.size()==9 and menu.cursor==6,"resume slot is the tile")
	expect(menu.course.id==24 and league.track_id()==24,"resume correct track")
	expect(menu.buttons[6].accessibility_name.contains("Resume at race 7"),"saved start announced")
	await capture("resume")
	menu.choose(menu.items[3])
	expect(menu.page=="Replace Cup" and Profile.cup().series==3 and menu.course.id==Course.Tour.ACTIVE[2*Course.Tour.COUNT+3],"other active cup")
	menu.choose("Cancel")
	expect(menu.page=="Cups" and Profile.cup(3).stage==3 and league.stage==6,"cancel preserves both series")
	if photos:
		root.size=Vector2i(960,720)
		menu.focus_index(5)
		await capture("narrow")
		menu.focus_index(0)
		await capture("narrow-original")
		root.size=Vector2i(1280,720)
	Profile.mode=Profile.QUICK
	menu.show_page("Select Cup")
	if photos:
		menu.focus_index(3)
		await capture("medal-and-stamps")
	var here := {}
	for cup in 9:
		menu.choose(Profile.Cup.NAMES[cup])
		expect(menu.page=="Track" and menu.series_id==cup,"choose cup first")
		for pos in menu.items.size():
			var i:=Course.Tour.offset(cup)+pos
			var id:int=Course.Tour.CATALOG[i]
			expect(id==Profile.cup(cup).event(pos),"cup and selector agree")
			expect(menu.buttons[pos].accessibility_name.ends_with("Track difficulty %d out of 5."%Course.Tour.DEMAND[cup][pos]),"course level matches the chevrons "+str(i))
			here[id]=here.get(id,0)+1
			menu.focus_index(pos)
			if id==64: await capture("jungle")
			if id==41: await capture("aurora")
			if id in Course.Tour.EXTRAS:
				expect(("ICE PATCHES" in menu.course.feature_text())==(Course.Tour.world(id) in [9,13]),"show ice on all five affected cards "+str(id))
			expect(menu.items[pos]==Course.ALL_NAMES[id] and Course.Tour.row_for(id,i)==i,"name and remembered occurrence")
			expect(menu.cursor==pos and menu.buttons[pos].is_visible_in_tree(),"focus "+str(i))
			expect(menu.course.id==id and menu.course.picture!=null and menu.course.diagram!=null and menu.route_guide.active.id==id,"map and photo "+str(i))
			expect(menu.route_guide.cards.size()<=7 and menu.route_guide.wanted.size()<=7,"bounded menu resources")
			for wanted in menu.route_guide.wanted:
				expect(wanted in Course.Tour.CATALOG.slice(Course.Tour.offset(cup),Course.Tour.offset(cup)+menu.items.size()),"local art only")
		key(KEY_DOWN)
		expect(menu.cursor==0 and menu.series_id==cup,"end wraps within the cup")
		key(KEY_UP)
		expect(menu.cursor==menu.items.size()-1,"reverse wrap")
		key(KEY_HOME)
		key(KEY_PAGEDOWN)
		expect(menu.cursor==5,"page keys skip five")
		var press:=InputEventJoypadButton.new()
		press.pressed=true
		press.button_index=JOY_BUTTON_LEFT_SHOULDER
		expect(menu.browse(press) and menu.cursor==0,"LB back five")
		press.button_index=JOY_BUTTON_RIGHT_SHOULDER
		expect(menu.browse(press) and menu.cursor==5,"RB forward five")
		menu.back()
		expect(menu.cursor==cup,"original cup retained")
	expect(here.size()==56,"56 unique routes")
	for id in Course.Tour.ACTIVE: expect(here[id]==(2 if id<15 else 1),"one theme for each original")
	menu.show_page("Main Menu")
	Seating.begin(-1,[1,5,8])
	for pad in [1,5,8]: expect(Seating.join(pad),"join")
	Profile.players=4
	menu.show_page("Race Mode")
	menu.choose("Cups")
	expect(menu.items.size()==9 and menu.page=="Cups","new local calendar")
	menu.focus_index(8)
	await capture("four")
	menu.choose(menu.items[8])
	expect(Profile.cup().humans==4 and Profile.cup().series==8 and Profile.cup().track_id()==0,"local selection")
	expect(league.stage==6 and Profile.cup(3).stage==0,"local and solo independent")
	unload_current_scene()
	await process_frame
	print("Tour menu ",checks," checks, ",failures," failures")
	await Profile.close_game(self,int(failures>0))
