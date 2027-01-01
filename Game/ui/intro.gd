extends Control
const Lang = preload("res://i18n/language.gd")
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const UI = preload("res://ui/style.gd")
const Glyphs = preload("res://ui/glyphs.gd")
const Controls = preload("res://race/controls.gd")
const Seating = preload("res://race/seating.gd")
const Devices = preload("res://race/devices.gd")
const Flyby = preload("res://race/flyby.gd")
var phase := 0.0
var clip := 0
var ramp_title := "Launch"
var tasks := preload("res://ui/task_panel.gd").new()


func _ready() -> void:
	tasks.show_race()


func start_button() -> Rect2:
	return Rect2(size.x-302.,size.y-65.,251.,51.)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var id := Profile.track
	var dip := 1.-smoothstep(.0,.034,minf(phase,1.-phase))
	if dip>.001: draw_rect(Rect2(Vector2.ZERO,size),Color(.012,.035,.075,dip))
	var x := 68.
	var y := h-247.
	var label: String = ramp_title if clip==Flyby.RAMP else Flyby.TITLES[clip]
	UI.slab(self,w-302.,34.,245.,35.,Color("051529d6"))
	UI.type(self,Vector2(w-70.,58.),label.to_upper(),16,UI.WHITE,true,1.)
	UI.type(self,Vector2(w-288.,58.),"%02d / %02d"%[clip+1,Flyby.CUTS],16,UI.AQUA,true)
	var rect := PackedVector2Array([Vector2(0,h-408),Vector2(w,h-408),Vector2(w,h),Vector2(0,h)])
	draw_polygon(rect,PackedColorArray([Color("02122a00"),Color("02122a00"),Color("02122aff"),Color("02122aff")]))
	UI.slab(self,x,y,324,33,UI.GOLD)
	var number := Profile.lesson+1 if Profile.mode==Profile.SCHOOL else Profile.race_number()
	var heading := "%02d   /   %s"%[number,Lang.text(Profile.MODES[Profile.mode]).to_upper()]
	var heading_px := mini(20,floori(5920./UI.face(true).get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x))
	UI.type(self,Vector2(x+13,y+24),heading,heading_px,UI.NIGHT,true)
	var title: String = Course.ALL_NAMES[id].to_upper()
	var extent := UI.face(true).get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,73).x
	var title_px := clampi(floori(73.*(w-135.)/maxf(1.,extent)),32,73)
	UI.type(self,Vector2(x,y+116),title,title_px,UI.WHITE,true,0,true,3)
	var goal: String = Course.ALL_HINTS[id]
	if id==1: goal = "Aim before takeoff. Use the driving keys or left stick to rotate in the air."
	if Profile.players>1: goal = "The first player to finish starts the countdown for everyone else."
	if Profile.mode==Profile.TRIAL: goal = Lang.text("Three laps     /     Best time  ")+Profile.format_time(Profile.best("trial",id))
	if Profile.mode==Profile.MULTI_TRIAL: goal = "Three laps     /     Simultaneous start, no contact     /     Fastest total time wins."
	if Profile.is_cup():
		var cup := Profile.cup()
		goal = Lang.text("%s     /     Race %d of %d     •     %s")%[cup.name_text(),cup.stage+1,cup.length,Lang.text(Profile.DIFFICULTIES[cup.difficulty])]
		if Profile.players==1: goal+=Lang.text("     •     %d points")%cup.points[0]
		else:
			for i in Profile.players: goal+=Lang.text("     •     P%d   %d pts")%[i+1,cup.points[i]]
	if Profile.mode==Profile.SCHOOL: goal = Profile.LESSON_GOALS[Profile.lesson]
	goal=Lang.text(goal)
	var width := UI.face().get_string_size(goal,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
	var px := clampi(floori(22.*(w-135.)/maxf(1.,width)),13,22)
	UI.type(self,Vector2(x,y+163),goal,px,UI.WHITE,false,0,true,3)
	var lesson := Profile.mode==Profile.SCHOOL
	var tricks := Profile.lesson in [2,3] if lesson else (id==1 and Profile.mode==Profile.QUICK)
	var buttons := Profile.lesson in [0,1] if lesson else (id==0 and Profile.mode==Profile.QUICK)
	if tricks:
		var end:=Glyphs.strip(self,Vector2(x,h-39.),Seating.prompt(0,[Controls.key_name(0,2),Controls.key_name(0,3)],[Glyphs.DIRECTION_X]),25.,0.,149.)
		UI.type(self,Vector2(x+end+11.,h-33.),"ROLL",17,UI.AQUA,true)
		end=Glyphs.strip(self,Vector2(x+245.,h-39.),Seating.prompt(0,[Controls.key_name(0,0),Controls.key_name(0,1)],[Glyphs.DIRECTION_Y]),25.,0.,149.)
		UI.type(self,Vector2(x+end+256.,h-33.),"FLIP",17,UI.AQUA,true)
	elif buttons or (lesson and Profile.lesson==4):
		var action:=5 if buttons else 4
		var end:=Glyphs.strip(self,Vector2(x,h-39.),Glyphs.binding(0,action,Devices.source==Devices.PAD),25.,0.,205.)
		UI.type(self,Vector2(x+end+11.,h-33.),"NITROX" if buttons else "HANDBRAKE",17,UI.AQUA,true)
	var btn := start_button()
	var hover := Devices.source==Devices.MOUSE and btn.has_point(get_local_mouse_position())
	UI.slab(self,btn.position.x,btn.position.y,btn.size.x,btn.size.y,Color("155777") if hover else Color("082643"))
	UI.slab(self,btn.position.x,btn.position.y,6.,btn.size.y,UI.GOLD)
	var action := Seating.prompt(0,["Enter"],[JOY_BUTTON_A],[Glyphs.MOUSE_LEFT])
	Glyphs.legend(self,Vector2(w-72.,h-39.),[[action,"START RACE" if not lesson else "START LESSON"]],216.,28.)
	tasks.draw(self)
