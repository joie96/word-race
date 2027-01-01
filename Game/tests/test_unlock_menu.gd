extends SceneTree
## Full page flow and race transitions. Timed runs are tested separately.
const Profile=preload("res://core/profile.gd")
const League=Profile.Unlocks
const Fleet=Profile.Fleet
const Menu=preload("res://menu/menu.gd")
const Hints=preload("res://menu/unlock_hints.gd")
const Tour=Profile.Course.Tour
const Devices=preload("res://race/devices.gd")
var menu:Menu
var photos:=false
var checks:=0
var failures:=0


func expect(ok:bool,what:String) -> void:
	checks+=1
	if ok:return
	if failures<20:push_error(what)
	failures+=1


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.settings.laps=3
	photos=OS.get_cmdline_user_args().has("--photos")
	Profile.settings.quality=2 if photos else 0
	run.call_deferred()


func capture(tag:String) -> void:
	if not photos:return
	for i in 16:await process_frame
	await RenderingServer.frame_post_draw
	var pic:=root.get_texture().get_image()
	var path:=ProjectSettings.globalize_path("user://ui-%s.jpg"%tag)
	expect(pic.save_jpg(path,.98)==OK,"save "+tag)


func sentence(value:String) -> void:
	expect(value.ends_with(".") and RegEx.create_from_string("[0-9][.][0-9]").sub(value,"",true).count(".")==1 and value==value.strip_edges(),"single sentence "+value)
	for separator in ["•"," / ","\n","  "," | "," · "]:
		expect(not value.contains(separator),"no extra label "+value)


func verify_panel(value:String,width:float) -> void:
	sentence(value)
	var layout:=Hints.layout(value,width)
	expect(layout.lines.size()<=4 and layout.px>=16,"fits at reading size "+value)
	expect(" ".join(layout.lines)==value,"no clipped words "+value)
	for line in layout.lines:
		var actual:=Hints.UI.face().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,layout.px).x
		expect(actual<=width,"no overflow "+line)


func instructions() -> void:
	# A requirement must remain available without selecting the right
	# event first. Omit only the settings already in effect.
	for mode in [Profile.QUICK,Profile.TRIAL,Profile.MULTI,Profile.CUP,Profile.SCHOOL]:
		Profile.mode=mode
		for laps in [3,5]:
			Profile.settings.laps=laps
			var quick:bool=mode in [Profile.QUICK,Profile.MULTI]
			for id in League.TASKS:
				var job:Dictionary=League.TASKS[id]
				var note:=Profile.license_note(id)
				verify_panel(note,366.)
				expect(note.contains(League.venue(id)),"venue "+note)
				if job.has("driver"):expect(note.contains("in the %s (%s)"%[Fleet.NAMES[job.driver],Fleet.TEAMS[job.driver]]),"driver and its own team "+note)
				if job.has("limit"):expect(note.contains(League.clock(job.limit)),"deadline "+note)
				if job.has("track"):expect(note.contains(League.venue(id)+" track"),"explicit track "+note)
				if job.has("series"):expect(note.contains(League.venue(id)+" cup"),"explicit cup "+note)
				if job.kind==League.RUN:
					expect(note.contains("3 laps")==(laps!=3),"rounds "+note)
					expect(note.contains("Quick Race")!=quick,"mode "+note)
					expect(not note.contains(Profile.Cup.NAMES[League.required_cup(id)]),"no cup label "+note)
				if job.get("level",0)>0:expect(note.contains(League.LEVELS[job.level]),"difficulty "+note)
				if not League.school(id):sentence(League.goal(id,League.View.DRIVING,false))
			for model in Fleet.NAMES.size():
				for i in Profile.Designs.EXTRA:
					var note:=Profile.paint_note(model,i+1)
					var job:Dictionary=League.DESIGN_TASKS[model][i]
					sentence(note)
					var layout:=Hints.layout(note,396.,3)
					expect(layout.lines.size()<=3 and layout.px>=14 and " ".join(layout.lines)==note,"design fits "+note)
					for line in layout.lines:
						expect(Hints.UI.face().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,layout.px).x<=396.,"design overflow "+line)
					expect(note.contains(Profile.Course.ALL_NAMES[job.track]+" track") and note.contains("with this car"),"design conditions "+note)
					expect(note.contains("3 laps")==(job.kind==League.RUN and laps!=3) and note.contains(League.KINDS[job.kind]),"event setup "+note)
	Profile.settings.laps=3
	Profile.mode=Profile.QUICK
	expect(Profile.license_note(2)=="Win on the Twisted Vines track in the Forty Below (Tidebreak) on Hard and land 3 combos in a row.","Double Barrel in English")
	Profile.Lang.set_language("de")
	expect(Profile.license_note(2)=="Gewinne auf der Strecke Twisted Vines mit dem Auto Forty Below (Tidebreak) auf „Schwer“ und lande 3 Kombos in Folge.","Double Barrel")
	for prize in League.TASKS:
		verify_panel(Profile.license_note(prize),366.)
	Profile.Lang.set_language("en")
	expect(Profile.license_note(19).contains("in the Daredevil (Cinder Crew)"),"required team is not the prize team")
	expect(Profile.license_note(36).contains("a short jump and a long jump"),"required jump types")
	for series in Profile.TourProgress.QUALIFIERS:
		var rule:Dictionary=Profile.TourProgress.QUALIFIERS[series]
		var text:=Profile.TourProgress.qualifier_goal(series)
		verify_panel(text,350.)
		if rule.has("track"):expect(text.contains(Profile.Course.ALL_NAMES[rule.track]+" track"),"track in cup goal")
		if rule.has("series"):expect(text.contains(Profile.Cup.NAMES[rule.series]+" cup"),"cup in cup goal")


func verify_event(row:Dictionary,width:float) -> void:
	var box:=Hints.event_layout(row,width)
	if box.column==0.:return
	expect(box.lines.size()<=2 and box.px>=15,"event fits "+row.title+" "+row.goal)
	expect(" ".join(box.lines)==row.goal,"event wording "+row.title)
	for line in box.lines:
		var line_width:=Hints.UI.face().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,box.px).x
		expect(line_width<=width-box.column,"event overflow "+row.title)


func verify_rows() -> void:
	var progress:=Profile.tour_progress()
	for mode in [Profile.QUICK,Profile.TRIAL,Profile.MULTI,Profile.MULTI_TRIAL]:
		Profile.mode=mode
		var trial:bool=mode in [Profile.TRIAL,Profile.MULTI_TRIAL]
		for id in Tour.ACTIVE:
			var rows:=Hints.route_rows(id,progress)
			for row in rows:
				verify_event(row,684.)
				sentence(row.goal)
				expect(not row.has("terms") and not row.title.contains(" / "),"no separate conditions in "+row.title)
			var prize:=Profile.reward_at(id)
			expect(rows.size()<=2,"only two rows per route")
			if prize>=0:
				expect(rows.size()>0 and rows[0].title=="Car "+Fleet.NAMES[prize] and rows[0].goal==League.goal(prize,League.View.ROUTE,false),"contextual goal "+str(id))
				var job:Dictionary=League.TASKS[prize]
				if job.has("driver"):expect(rows[0].goal.contains("in the "+League.car_name(job.driver)),"required model")
			var model:int=Profile.cars[0]
			var design:=League.design_at(model,id,League.CLOCK if trial else League.RUN)
			if design and not Profile.paint_open(model,design):
				expect(not rows.is_empty() and rows[-1].title.begins_with("Design ") and rows[-1].goal==League.paint_hint(model,design,League.View.ROUTE,false),"design explained")
	Profile.settings.laps=5
	Profile.mode=Profile.QUICK
	for route in Tour.ACTIVE:
		for row in Hints.route_rows(route,progress):verify_event(row,684.)
	for id in League.TASKS:
		if League.TASKS[id].kind==League.SERIES:verify_event(Hints.vehicle_row(id),448.)
	for row in Hints.route_rows(14,progress):expect(row.goal.contains("3 laps") and not row.has("terms") and row.blocked,"wrong lap count signposted")
	Profile.settings.laps=3
	Profile.difficulty=1
	Profile.cars[0]=1
	var wrong:=Hints.route_rows(14,progress)
	expect(wrong[0].blocked and not wrong[1].blocked,"only the car requires Torchline")
	Profile.cars[0]=24
	var valid:=Hints.route_rows(14,progress)
	expect(valid.size()==1 and not valid[0].blocked,"matching car, no design for other car")
	Profile.cars[0]=1
	Profile.difficulty=0
	expect(Hints.route_rows(7,progress)[0].blocked,"difficulty too low")


func run() -> void:
	if photos:
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(1920,1080) if "--hd" in OS.get_cmdline_user_args() else Vector2i(1280,720)
		root.gui_disable_input=true
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	menu=current_scene
	menu.set_process_input(false)
	await process_frame
	menu.choose("Start")
	expect(menu.items==["Single Player","Multiplayer","Options","Quit"] and menu.cursor==0,"main menu")
	await capture("start")
	menu.choose("Single Player")
	expect(menu.items==["Quick Race","Time Trial","Cups","Driving School"],"standard modes")
	menu.choose("Driving School")
	expect(menu.items.size()==5,"five lessons")
	await capture("school")
	menu.choose(Profile.LESSONS[2])
	expect(Profile.lesson==2 and menu.page=="Car","select school model")
	menu.back()
	menu.back()
	menu.choose("Quick Race")
	menu.choose("Hard")
	expect(menu.page=="Car" and Profile.difficulty==2,"normal garage")
	var show:={19:"cinder-crew",2:"target",31:"rings",11:"time",30:"cup-goal",6:"beginner",35:"spins"}
	for model in League.TASKS:
		menu.show_page("Car",model)
		expect(menu.team_cars[menu.cursor]==model and menu.showroom.locked,"preview "+str(model))
		expect(menu.car_note==League.goal(model,League.View.QUICK_GARAGE,false),"requirement "+str(model))
		var current:int=Profile.cars[0]
		menu.choose(Fleet.NAMES[model])
		expect(Profile.cars[0]==current and menu.page=="Car" and not menu.loading,"no forced entry")
		if show.has(model):await capture(show[model])
	Profile.settings.laps=5
	menu.show_page("Car",36)
	expect(menu.car_note.contains("3 laps") and menu.car_note.contains("Overcrank"),"all missing conditions in one sentence")
	await capture("laps")
	Profile.mode=Profile.TRIAL
	menu.show_page("Car",36)
	await capture("long")
	Profile.mode=Profile.QUICK
	Profile.settings.laps=3
	menu.show_page("Car",1)
	expect(not menu.showroom.locked,"valid player car")
	for id in range(1,5):
		menu.select_paint()
		expect(menu.inspect_paint==id and menu.paint_hint==Profile.paint_note(1,id) and menu.showroom.current.design_id==id and Profile.paints[0]==0,"preview, no equip")
		if id==2:await capture("design2")
		if id==3:await capture("design3")
	menu.select_paint()
	expect(menu.inspect_paint<0 and menu.paint_hint.is_empty() and menu.showroom.current.design_id==0,"wraps back to original")
	Profile.records.set_value("designs","car1",2)
	menu.select_paint(2)
	expect(menu.inspect_paint<0 and menu.paint_hint.is_empty() and Profile.garage_paint(0,1)==2,"equip this car only")
	Profile.records.erase_section_key("designs","car1")
	menu.select_paint(4)
	menu.focus_index(0)
	expect(menu.inspect_paint<0 and menu.paint_hint.is_empty(),"hide on car change")
	menu.show_page("Car",1)
	menu.choose(Fleet.NAMES[1])
	expect(menu.page=="Select Cup" and Profile.cars[0]==1,"free selection")
	menu.choose(Profile.Cup.NAMES[0])
	expect(menu.page=="Track" and menu.items.size()==15,"all classics")
	for track in [14,7,1,11,13,12]:
		Profile.settings.laps=5 if track in [11,12] else 3
		var position:=Profile.Cup.CALENDAR.find(track)
		menu.show_page("Track",position)
		await capture("track"+str(track))
	Profile.settings.laps=3
	menu.back()
	menu.back()
	menu.back()
	menu.back()
	expect(menu.page=="Single Player","standard Back chain")
	menu.choose("Cups")
	expect(menu.page=="Cups","championship")
	for series in [0,5,8]:
		menu.show_page("Cups",series)
		await capture("series"+str(series))
	menu.show_page("Cups",5)
	menu.choose(Profile.Cup.NAMES[5])
	expect(menu.page=="Cups" and not menu.picker.progress.can_enter(5),"cannot select locked calendar")
	menu.back()
	instructions()
	verify_rows()
	for track in [0,1,2]:Profile.TourProgress.stamp(Profile.records,track,1)
	Profile.TourProgress.stamp(Profile.records,44,Profile.TourProgress.FINISH,421.)
	Profile.mode=Profile.CUP
	menu.show_page("Cups",5)
	expect(menu.picker.progress.can_enter(5) and Hints.vehicle_row(17).goal.contains(Fleet.NAMES[23]),"cup target with specified car")
	await capture("cup-car")
	Profile.records.set_value("unlocks","car35",true)
	Profile.records.set_value("designs","car1",4)
	expect(Hints.route_rows(14,Profile.tour_progress()).is_empty(),"no completed goals")
	Profile.records.set_value("unlocks","car24",true)
	Profile.mode=Profile.QUICK
	menu.slot=0
	menu.show_page("Car",35)
	expect(not menu.showroom.locked and menu.car_note.is_empty(),"unlocked without extra page")
	Profile.records.erase_section_key("unlocks","car35")
	menu.show_page("Car",35)
	expect(menu.showroom.locked and League.reason(Profile.records,35).is_empty(),"ready with earlier car")
	await capture("ready")
	print("GARAGE GOALS 32 cars, 148 designs and 9 cups, ",checks," checks, ",failures," failures")
	quit(int(failures>0))
