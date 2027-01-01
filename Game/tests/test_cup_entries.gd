extends SceneTree
## Open every entry through the real menu and race scene. Reordering the
## calendar can move a shared race onto any row.
const Course = preload("res://race/course.gd")
const Profile = preload("res://core/profile.gd")
const Menu = preload("res://menu/menu.gd")
const Race = preload("res://race/race.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.settings.quality=0
	run.call_deferred()


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if failures<12: push_error(reason)
	failures+=1


func run() -> void:
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	var runs := 0
	var visits:={}
	var routes:={}
	for id in Course.Tour.ACTIVE: Profile.TourProgress.stamp(Profile.records,id,1)
	Profile.TourProgress.stamp(Profile.records,44,Profile.TourProgress.FINISH,421.)
	for series in [1,5]:Profile.records.set_value("series",Profile.cup(series).score_key(0)+"_rank",2)
	for row in Course.Tour.CATALOG.size():
		var id: int = Course.Tour.CATALOG[row]
		var series := Course.Tour.series(row)
		Profile.mode=Profile.QUICK if (id+int(series>0))%2 else Profile.TRIAL
		var menu := current_scene as Menu
		menu.show_page("Select Cup")
		menu.choose(Profile.Cup.NAMES[series])
		var pos:=row-Course.Tour.offset(series)
		menu.focus_index(pos)
		var title: String = menu.items[pos]
		var stage := row-Course.Tour.offset(series)+1
		expect(menu.course.id==id and title==Course.ALL_NAMES[id],"preview "+title)
		if runs%2:
			menu.choose(title)
		else:
			menu.buttons[pos].pressed.emit()
		expect(menu.loading and Profile.track==id and Profile.track_row==row,"commit "+title)
		await scene_changed
		var race := current_scene as Race
		expect(race.course.track_id==id and race.course.id==Course.Tour.world(id),"actual road "+title)
		expect(Profile.race_number()==stage,"stage number "+title)
		expect(race.drivers.size()==(1 if Profile.mode==Profile.TRIAL else 6),"grid "+title)
		visits[id]=visits.get(id,0)+1
		routes[row]=true
		runs+=1
		print("SELECT ",row," ",title," / ",Profile.race_number())
		race.action("Back to Menu")
		await scene_changed
		menu=current_scene
		menu.show_page("Select Cup")
		expect(menu.cursor==series,"remember cup")
		menu.choose(menu.items[menu.cursor])
		expect(menu.cursor==pos and menu.course.id==id,"return to correct occurrence "+title)
	expect(runs==71 and routes.size()==runs,"all menu entries covered")
	expect(visits.size()==56,"physical courses covered")
	for id in Course.Tour.ACTIVE:
		expect(visits.get(id,0)==(2 if id in Course.Tour.CLASSIC else 1),"correct visit count for "+Course.ALL_NAMES[id])
	unload_current_scene()
	await process_frame
	print("ENTRIES ",runs," races, ",checks," checks, ",failures," failures")
	await Profile.close_game(self,int(failures>0))
