extends Control
const Lang = preload("res://i18n/language.gd")
const UI = preload("res://ui/style.gd")
const Glyphs = preload("res://ui/glyphs.gd")
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Controls = preload("res://race/controls.gd")
const Vehicle = preload("res://race/vehicle.gd")
signal choice(action: String)
signal moved

const Devices = preload("res://race/devices.gd")
const Seating = preload("res://race/seating.gd")
var seats: Array
var owner_slot := 0
var title := ""
var summary := ""
var board: Array
var totals: Array
const Podium = preload("res://ui/podium.gd")
const CupPages = preload("res://ui/cup_results.gd")
var cup_pages:CupPages
const Unlock = preload("res://ui/unlock.gd")
var reveal: Unlock
var prizes: Array[Dictionary]=[]
var next_prize:=0
var exits: Array=[]
var ceremony := {}
var group := VBoxContainer.new()
var finished := false
var buttons: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(group)
	group.add_theme_constant_override("separation",10)
	resized.connect(layout)
	hide()


func layout() -> void:
	if reveal:
		group.position=Vector2(76.,(size.y-720.)*.5+428.).round()
		return
	var origin := Vector2(185,70) if ceremony or cup_pages else Vector2(122,-64 if finished else -86)
	if prizes and not cup_pages:origin.y+=54.
	group.position = (size*.5+origin).round()


func reset(actions:Array,earned:Array[Dictionary]) -> void:
	cup_pages=null
	if reveal:
		remove_child(reveal)
		reveal.queue_free()
		reveal=null
	prizes=earned
	next_prize=0
	exits=actions


func show_board(head: String, note: String, results: Array, actions: Array, earned: Array[Dictionary]=[]) -> void:
	reset(actions,earned)
	ceremony={}
	board=results
	title=Lang.text(head)
	summary=Lang.text(note)
	totals=[]
	finished=not board.is_empty()
	set_choices(["Continue"] if prizes else exits)


func show_cup(event:Profile.Cup.RoundResult,results:Array,head:String,note:String,
		actions:Array,final_table:Dictionary,earned:Array[Dictionary]) -> void:
	reset(actions,earned)
	finished=true
	cup_pages=CupPages.new(event,results,head,note,final_table)
	set_cup_page(false)


func set_cup_page(overall:bool) -> void:
	cup_pages.overall=overall
	board=cup_pages.table if overall else cup_pages.heat
	ceremony=cup_pages.finale if overall else {}
	title=Lang.text(cup_pages.head if overall else "RACE RESULTS")
	summary=cup_pages.note if overall else Course.ALL_NAMES[cup_pages.event.track]
	totals=cup_pages.event.points if overall else []
	set_choices(exits if overall and not prizes else ["Continue"])


func review_heat() -> bool:
	if not cup_pages or not cup_pages.overall or reveal:return false
	set_cup_page(false)
	return true


func advance() -> bool:
	if cup_pages and not cup_pages.overall:
		set_cup_page(true)
		return true
	if next_prize>=prizes.size():return false
	if not reveal:
		reveal=Unlock.new()
		add_child(reveal)
		move_child(reveal,0)
	var reward:=prizes[next_prize]
	var pending:=0
	for i in range(next_prize+1,prizes.size()):
		if prizes[i].kind!=reward.kind:continue
		if reward.has("model") and prizes[i].get("model",-1)!=reward.model:continue
		pending+=1
	reveal.present(reward,next_prize,prizes.size(),pending)
	next_prize+=1
	set_choices(["Continue"] if next_prize<prizes.size() else exits)
	return true


func set_choices(options: Array) -> void:
	for old in group.get_children():
		group.remove_child(old)
		old.queue_free()
	buttons.clear()
	for text in options:
		var caption:String=text
		if cup_pages and not cup_pages.overall:
			caption="Overall Standings" if cup_pages.finale else "Cup Standings"
		var b := UI.button(caption,325,51,21)
		if reveal:b.accessibility_description=reveal.description()
		elif cup_pages:b.accessibility_description=cup_pages.description()
		group.add_child(b)
		b.pressed.connect(choice.emit.bind(text))
		buttons.append(b)
	UI.loop_focus(buttons)
	layout()
	show()
	buttons[0].grab_focus()
	# Ignore the programmatic selection when first opening the overlay.
	for button in buttons: button.focus_entered.connect(moved.emit)
	queue_redraw()


func binding(x: float,y: float,span: float,text: String,tint: Color) -> void:
	text=Lang.text(text)
	var width := UI.face().get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
	var px := clampi(floori(18.*span/maxf(width,1.)),10,18)
	UI.type(self,Vector2(x,y),text,px,tint)


func actions() -> Array:
	var accept := [Seating.prompt(owner_slot,[Controls.menu_label(5)],[JOY_BUTTON_A]),"CONFIRM"]
	if not finished and Seating.open and not Seating.missing.is_empty(): return [accept]
	var back := Seating.prompt(owner_slot,["Esc"],[JOY_BUTTON_B] if finished else [JOY_BUTTON_B,&"/",JOY_BUTTON_START],[Glyphs.MOUSE_RIGHT])
	var cancel:="MAIN MENU" if finished else "CONTINUE"
	if cup_pages and cup_pages.overall and not reveal:cancel="BACK"
	return [accept,[back,cancel]]


func _draw() -> void:
	if reveal:
		reveal.queue_redraw()
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("010716a4"))
	if ceremony:
		Podium.paint(self)
		return
	if cup_pages:
		cup_pages.paint(self)
		return
	var c := size*.5
	draw_set_transform(c)
	draw_rect(Rect2(-509,-251,1018,505),Color("04132bf7"))
	draw_rect(Rect2(-509,-251,1018,4),UI.AQUA)
	UI.stripes(self,Vector2(-462,-211),19,UI.GOLD)
	UI.type(self,Vector2(-411,-194),Course.ALL_NAMES[Profile.track].to_upper()+"   /   "+Lang.text(Profile.MODES[Profile.mode]).to_upper(),19,UI.MUTED,true)
	var heading := clampi(floori(62.*905./maxf(1.,UI.face(true).get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,62).x)),35,62)
	UI.type(self,Vector2(-462,-119),title,heading,UI.WHITE,true)
	var px := clampi(floori(21.*900./maxf(1.,UI.face().get_string_size(summary,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x)),13,21)
	UI.type(self,Vector2(-458,-81),summary,px,UI.GOLD)
	if finished and Seating.open and not Seating.missing.is_empty():
		var seat := Seating.places.find(Seating.MISSING)
		UI.type(self,Vector2(122,99),Lang.text("Connect the gamepad for P%d.")%(seat+1),18,UI.GOLD)
	if not Profile.save_error:
		Glyphs.legend(self,Vector2(443.,208.),actions(),361.,23.)
	if not finished:
		if Profile.players>1:
			if owner_slot>0:
				UI.type(self,Vector2(122,8),Lang.text("P%d or P1 can resume.")%(owner_slot+1),17,UI.PLAYERS[owner_slot])
			UI.type(self,Vector2(-454,-32),"DRIVE    /    DRIFT    /    NITROX",16,UI.AQUA)
			UI.type(self,Vector2(-48,-32),"STEERING ASSIST",16,UI.AQUA)
			for i in Profile.players:
				var controls: Array
				if i<seats.size() and seats[i].input.using_pad:
					var b: Array = Controls.pads[i]
					controls=[b[0],b[1],Glyphs.DIRECTION_X,&"/",b[4],&"/",b[5]]
				else:
					controls=Glyphs.guide(i,0,false)+Glyphs.guide(i,1,false)+[&"/",Controls.key_name(i,4),&"/",Controls.key_name(i,5)]
				var y:=7+i*47
				UI.type(self,Vector2(-454,y),"P%d"%(i+1),22,UI.PLAYERS[i],true)
				if Seating.open and Seating.gamepad(i)==Seating.MISSING:
					UI.type(self,Vector2(-396.,y),"GAMEPAD DISCONNECTED",17,UI.ORANGE,true)
				else: Glyphs.strip(self,Vector2(-396.,y-7.),controls,26.,0.,325.)
				binding(-48,y,134,Profile.STEERING_LEVELS[Profile.steering[i]],UI.GOLD)
			UI.type(self,Vector2(-454,191),"Use the driving keys or left stick to rotate in the air.",17,UI.WHITE)
		else:
			for i in Glyphs.NAMES.size():
				var y := -43.+i*25.8
				var tint:=UI.GOLD if i in [2,3,4] else UI.MUTED
				UI.type(self,Vector2(-454,y),Glyphs.NAMES[i],17,tint)
				var gamepad := Devices.source==Devices.PAD
				Glyphs.strip(self,Vector2(56.,y-6.),Glyphs.guide(0,i,gamepad),22.,1.,291.)
			UI.type(self,Vector2(-454,226),Lang.text("Steering assist   •   ")+Lang.text(Profile.STEERING_LEVELS[Profile.steering[0]]),17,UI.GOLD)
		return
	if Profile.mode==Profile.MULTI_TRIAL:
		time_table()
		if Profile.save_error: UI.type(self,Vector2(123,218),"Save failed",16,UI.ORANGE)
		return
	UI.type(self,Vector2(-455,-37),"POS",16,UI.MUTED)
	UI.type(self,Vector2(-394,-37),"DRIVER",16,UI.MUTED)
	UI.type(self,Vector2(-250,-37),"CARS",16,UI.MUTED)
	UI.type(self,Vector2(49,-37),"TIME",15,UI.MUTED,false,1.)
	for i in board.size():
		var entry = board[i]
		var y := -3+i*37
		var text: Color = UI.PLAYERS[entry.slot] if entry.human else UI.WHITE
		if entry.human: UI.slab(self,-460,y-25,527,33,Color("224263"))
		UI.type(self,Vector2(-451,y),"%02d"%(i+1),19,text,true)
		UI.type(self,Vector2(-394,y),entry.label,19,text,true)
		binding(-250,y,158,Vehicle.NAMES[entry.model].to_upper(),text)
		var value := Profile.format_time(entry.finish) if entry.finish else ("+%d m"%maxi(0,roundi(entry.course.length_m*Profile.laps-entry.distance)))
		if Profile.mode==Profile.SCHOOL: value = "✓" if Profile.lesson_done(entry) else "–"
		UI.type(self,Vector2(49,y),value,19,text,true,1.)
	if Profile.save_error: UI.type(self,Vector2(123,218),"Save failed",16,UI.ORANGE)


func time_table() -> void:
	UI.type(self,Vector2(-455,-39),"POS",15,UI.MUTED)
	UI.type(self,Vector2(-400,-39),"DRIVER",15,UI.MUTED)
	UI.type(self,Vector2(-275,-39),"CARS",15,UI.MUTED)
	UI.type(self,Vector2(-65,-39),"GAP",15,UI.MUTED,false,1.)
	UI.type(self,Vector2(49,-39),"TOTAL",15,UI.MUTED,false,1.)
	for i in board.size():
		var entry = board[i]
		var y := -6.+i*59.
		var tint: Color = UI.PLAYERS[entry.slot]
		UI.slab(self,-460,y-22.,527.,54.,Color("193858"),.12)
		UI.slab(self,-460,y-22.,4.,54.,tint,.12)
		UI.type(self,Vector2(-443,y),"%02d"%entry.rank,18,tint,true)
		UI.type(self,Vector2(-400,y),entry.label,18,tint,true)
		binding(-275,y,126.,Vehicle.NAMES[entry.model].to_upper(),UI.WHITE)
		# Compare exactly what is visible on the clock, including photo finishes.
		var gap := roundi(entry.finish*1000.)-roundi(board[0].finish*1000.)
		var delay := "–" if not gap else "+%.3f"%(gap*.001)
		var px := 14 if gap>99999 else 17
		UI.type(self,Vector2(-65,y),delay,px,UI.WHITE,true,1.)
		UI.type(self,Vector2(49,y),Profile.format_time(entry.finish),19,tint,true,1.)
		for lap in mini(3,entry.lap_times.size()):
			var x := -400.+lap*159.
			var time: float = entry.lap_times[lap]
			var best := roundi(time*1000.)==roundi(entry.best_lap*1000.)
			UI.type(self,Vector2(x,y+21.),Lang.text("L%d")%(lap+1),14,UI.MUTED)
			UI.type(self,Vector2(x+29.,y+21.),Profile.format_time(time),16,UI.GOLD if best else UI.MUTED,true)
