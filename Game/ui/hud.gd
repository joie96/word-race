extends Control
const Lang = preload("res://i18n/language.gd")
const UI = preload("res://ui/style.gd")
const Glyphs = preload("res://ui/glyphs.gd")
const Course = preload("res://race/course.gd")
const Radar = preload("res://ui/radar.gd")
const Chain = preload("res://race/combo.gd")
const Driver = preload("res://race/driver.gd")
const Profile = preload("res://core/profile.gd")
const SIGNAL := [preload("res://assets/data/signal_go.svg"),preload("res://assets/data/signal_1.svg"),
		preload("res://assets/data/signal_2.svg"),preload("res://assets/data/signal_3.svg")]
var driver: Driver
var watching: Driver
var drivers: Array
var map_base := Radar.new()
var countdown := 3.0
var elapsed := 0.0
var remaining := -1.0
var ghost_delta := 0.0
var prize := -1


func setup(target: Driver, field: Array) -> void:
	driver = target
	prize=Profile.active_prize() if Profile.players==1 and not Profile.is_cup() else -1
	drivers = field
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	map_base.setup(driver.course)
	add_child(map_base)
	prepare_pins()


func readout(x: float, y: float, msg: String, px: int, color := UI.WHITE, alignment := 0., slant := true) -> void:
	UI.type(self,Vector2(x,y),msg,px,color,slant,alignment,true,3)


class Pin extends Node2D:
	var accent: Color
	var local_car := false

	func _draw() -> void:
		draw_circle(Vector2.ZERO,8. if local_car else 4.7,UI.NIGHT,true,-1.,true)
		draw_circle(Vector2.ZERO,6. if local_car else 3.4,accent,true,-1.,true)


var markers: Array[Pin] = []


func prepare_pins() -> void:
	markers.resize(drivers.size())
	# Layer the player's marker last. The radar and the markers share
	# the same parent so they scale and disappear together on recovery.
	for i in range(drivers.size()-1,-1,-1):
		var car := drivers[i] as Driver
		var dot := Pin.new()
		dot.local_car = car==driver
		dot.accent = UI.PLAYERS[car.slot] if car.human else UI.WHITE
		dot.scale = Vector2.ONE*Radar.DENSITY
		markers[i] = dot
		map_base.add_child(dot)
	map_base.move_child(markers[drivers.find(driver)],-1)


func minimap(offset: Vector2, zoom: float) -> void:
	map_base.position = offset
	map_base.scale = Vector2.ONE*(zoom/Radar.DENSITY)
	for i in drivers.size():
		var car := drivers[i] as Driver
		var marker := markers[i]
		marker.visible = car.finish<=0.
		marker.position = map_base.point(car.rig.position)*Radar.DENSITY


func turn_icon(at: Vector2,axis: Vector2,r: float,tone: Color,portion: float,done: bool) -> void:
	draw_circle(at,r,UI.NIGHT,true,-1.,true)
	draw_arc(at,r,-PI*.5,PI*1.5,36,Color("3b5679"),2.4,true)
	if portion>.003:
		draw_arc(at,r,-PI*.5,TAU*minf(1.,portion)-PI*.5,36,UI.AQUA,3.8,true)
	var line := maxf(2.35,r*.18)
	if done:
		draw_polyline(PackedVector2Array([at+Vector2(-.52,.04)*r,at+Vector2(-.14,.36)*r,at+Vector2(.54,-.42)*r]),tone,line,true)
		return
	var end := at+axis*r*.574
	var tip := axis*r*.449
	var wing := tip.orthogonal()
	draw_line(at-axis*r*.57,end,tone,line,true)
	draw_polyline(PackedVector2Array([end-tip+wing,end,end-tip-wing]),tone,line,true)


func flight_hud(d: Driver,center: float,h: float,compact: bool) -> void:
	var chain := d.sequence
	var groups := 1 if chain.repeated() else chain.count()
	var count := 2 if chain.repeated() else 1
	var radius := 16. if compact else 23.
	var height := 51. if compact else 72.
	# Keep the prompt just below the compact score strip (bottom at 73).
	# Centre it in each player's view, leaving the road and car visible.
	var w := minf(center*2.-512.,(362. if compact else 505.) if groups==2 else (295. if compact else 394.))
	var left := center-w*.5-height*.065
	var y := clampf(h*.212,86.+height*.5,168.)
	var span := w/groups
	var hot := UI.ORANGE if chain.error>0. else UI.GOLD
	var icons := count*(radius*2.+5.)
	var room := span-icons-(21. if compact else 27.)
	var px := (21 if compact else 29) if groups==1 else (19 if compact else 26)
	var face := UI.face(true)
	var labels := PackedStringArray()
	for j in groups:
		var caption := chain.caption(chain.pattern[j],count,groups>1)
		labels.append(caption)
		while px>12 and face.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>room: px-=1
	UI.slab(self,left,y-height*.5,w,height,Color("061332ee"),.13)
	for j in groups:
		var current := j<=chain.entered and chain.entered<j+count
		var done := j+count<=chain.entered
		var x := left+j*span
		var tone := UI.AQUA if done else (hot if current else UI.WHITE)
		if current or done:
			UI.slab(self,x+4.,y-height*.5+4.,span-8.,height-8.,Color(tone,.16 if current else .095),.13)
		var axis := chain.Air.vector_for(chain.pattern[j])
		var text_width := face.get_string_size(labels[j],HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		var pad := (span-icons-text_width)*.5
		for index in count:
			var step := j+index
			var checked := step<chain.entered
			var tint := UI.AQUA if checked else (hot if step==chain.entered else UI.WHITE)
			if checked and chain.hit>0.: tint = tint.lerp(UI.WHITE,chain.hit*3.)
			var part := 1. if checked else 0.
			if step==chain.entered and d.flight>=0.: part=clampf(d.air.travel.dot(axis)/d.air.TURN,0.,.99)
			turn_icon(Vector2(x+pad+radius+index*(radius*2.+5.),y),axis,radius,tint,part,checked)
		readout(x+pad+icons+1.,y+px*.35,labels[j],px,tone)
		if j>0:
			var at := Vector2(x,y)
			draw_polyline(PackedVector2Array([at+Vector2(-3,-6),at+Vector2(2,0),at+Vector2(-3,6)]),UI.WHITE,2.4,true)


func verdict(center: float,y: float,age: float,label: String,tint: Color,compact: bool) -> void:
	if age<0. or age>=1.12: return
	label=Lang.text(label)
	var scale := .72+.42*smoothstep(0.,.095,age)-.14*smoothstep(.095,.219,age)
	var opacity := smoothstep(0.,.055,age)*(1.-smoothstep(.72,1.12,age))
	var px := roundi((31. if compact else 46.)*scale)
	var width := UI.face(true).get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	y -= 16.*smoothstep(.52,1.12,age)
	var ink := Color("04122d")
	ink.a = opacity*.84
	tint.a = opacity
	UI.slab(self,center-width*.5-18.,y-px*.94,width+36.,px*1.21,ink,.2)
	var origin := Vector2(center-width*.5,y).round()
	var font := UI.face(true)
	draw_string_outline(font,origin,label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,3,Color(UI.NIGHT,.8*opacity))
	draw_string(font,origin,label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)


# A hollow hoop and a solid, ticked disc have different silhouettes even
# in greyscale. Only the newly earned point moves, once on touchdown.
func bonus_rings(at: Vector2,filled: int,r: float,age := -1.) -> void:
	var pulse := 0.
	if age>=0. and age<.35:
		pulse = smoothstep(0.,.09,age)*(1.-smoothstep(.09,.35,age))
	for i in Chain.TARGET:
		var p := at+Vector2((i-1)*r*2.7,0.)
		if i>=filled:
			draw_circle(p,r,Color("26344b"),true,-1.,true)
			draw_arc(p,r-.8,0.,TAU,24,Color("a7b5ca"),maxf(1.45,r*.19),true)
			continue
		var flash := pulse if i==filled-1 else 0.
		var size_r := r*(1.+flash*.18)
		var gold := UI.GOLD.lerp(Color("fff3b5"),flash)
		draw_circle(p,size_r,gold,true,-1.,true)
		if r>=7.:
			draw_polyline(PackedVector2Array([p+Vector2(-.56,-.01)*size_r,p+Vector2(-.14,.4)*size_r,p+Vector2(.58,-.41)*size_r]),UI.NIGHT,size_r*.26,true)


func combo_summary(d: Driver,center: float,compact: bool,show_result: bool) -> void:
	var chain := d.sequence
	var tier := chain.tier if show_result else chain.cells()
	var complete := show_result and tier==chain.TARGET
	var success := show_result and chain.qualified
	var info := "COMBO"
	if complete: info = "2× NX/RING" if compact else "2× NX PER RING"
	elif show_result and not success: info = chain.result_detail()
	info = Lang.text(info)
	var gain := Driver.nx_award(chain.gained,chain.full) if success else ""
	var font := UI.face(true)
	var px := 17 if compact else 21
	var radius := 8.6 if compact else 10.7
	var rings_width := 7.4*radius
	var gap := 10. if compact else 14.
	var width := minf(center*2.-570.,488.)
	var content := 0.
	var title_width := 0.
	while px>=12:
		title_width = font.get_string_size(info,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		content = title_width+gap+rings_width
		if gain: content += gap*2.+font.get_string_size(gain,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		if content+28.<=width or px==12: break
		px-=1
	var x := center-content*.5
	var ink := UI.GOLD if complete else (Color("ffcca5") if show_result and not success else UI.WHITE)
	UI.slab(self,x-17.,34.,content+28.,39.,UI.INK,.16)
	readout(x,54.+px*.35,info,px,ink)
	x += title_width+gap
	bonus_rings(Vector2(x+rings_width*.5,53.5),tier,radius,chain.RESULT_SECONDS-chain.result_time if success else -1.)
	if gain:
		x += rings_width+gap
		draw_line(Vector2(x+2.,43.),Vector2(x-2.,64.),Color("6281a5"),1.7,true)
		readout(center+content*.5,54.+px*.35,gain,px,UI.AQUA if chain.gained else UI.GOLD,1.)

func wrong_direction(center: float,h: float,compact: bool) -> void:
	var font := 20 if compact else 26
	var label := Lang.text("WRONG WAY")
	var size_x := UI.face(true).get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font).x
	var u := .79 if compact else 1.
	var y := clampf(h*.182,105.,159.)
	var left := center-size_x*.5-39.*u
	UI.slab(self,left,y-23.*u,size_x+78.*u,46.*u,UI.INK)
	UI.slab(self,left,y-23.*u,48.*u,46.*u,UI.GOLD)
	var at := Vector2(left+24.*u,y-2.*u)
	draw_arc(at,9.*u,PI,TAU,19,UI.NIGHT,4.*u,true)
	draw_line(at+Vector2(9.,-1.)*u,at+Vector2(9.,14.)*u,UI.NIGHT,4.*u,true)
	draw_line(at+Vector2(-9.,-1.)*u,at+Vector2(-9.,7.)*u,UI.NIGHT,4.*u,true)
	draw_colored_polygon(PackedVector2Array([at+Vector2(-16.,5.)*u,at+Vector2(-2.,5.)*u,at+Vector2(-9.,14.)*u]),UI.NIGHT)
	readout(center+22.*u,y+font*.36,label,font,UI.GOLD,.5)


func _draw() -> void:
	if not driver: return
	var d := driver
	var compact := size.y<560 or size.x<925
	var factor := minf(size.x/855.,size.y/465.) if compact else minf(size.x/1160.,size.y/680.)
	var w := size.x/factor
	var h := size.y/factor
	var x := w-26
	var y := h-22
	var center := w/2
	var color: Color = UI.PLAYERS[d.slot]
	# Cut only this driving view when the car has missed the landing.
	# Timing and feedback stay visible, even during a split-screen recovery.
	var fade := d.recovery_alpha()
	if fade>0.: draw_rect(Rect2(Vector2.ZERO,size),Color(UI.NIGHT,fade))
	map_base.visible = d.finish<=0. and fade<.02
	if d.finish>0:
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE*factor)
		UI.slab(self,center-283,h-101,548,80,UI.INK)
		UI.slab(self,center-269,h-101,548,4,color)
		readout(center,h-65,Lang.text("%s   /   PLACE %d   •   %s")%[d.label,d.rank,Profile.format_time(d.finish)],25,color,.5)
		if watching:
			var live := Lang.text("LIVE    %s    /    PLACE %d")%[watching.label,watching.rank]
			if remaining>=0.: live+=Lang.text("    •    %d S LEFT")%ceili(remaining)
			readout(center,h-36,live,18,UI.PLAYERS[watching.slot],.5)
		else:
			readout(center,h-36,Lang.text("FINISH    •    %d RINGS    /    %d TRICKS")%[d.rings,d.tricks],18,UI.WHITE,.5)
		draw_set_transform(Vector2.ZERO)
		return
	if map_base.visible:
		minimap(Vector2(90 if compact else 114,h-(85 if compact else 111))*factor,factor*(.79 if compact else 1.))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*factor)
	# Speed streaks respect the local camera rectangle.
	if Profile.settings.blur and (d.boosting or d.flight>=0):
		for i in 28:
			var angle := i*TAU/28.
			var edge := Vector2(cos(angle)*w,sin(angle)*h)
			var radius := .39+fposmod(elapsed*1.76+i*.388,.4)
			draw_line(Vector2(w,h)*.5+edge*radius,Vector2(w,h)*.5+edge*(radius+.135),Color(.6,.9,1.,.32),1.8,true)
	if d.collision>0:
		draw_rect(Rect2(0,0,w,h),Color(1,.21,.03,d.collision*.86),false,12)
	var solo := Profile.mode in [Profile.TRIAL,Profile.SCHOOL]
	var rank_width := 241 if solo else (278 if compact else 303)
	UI.slab(self,-18,18,rank_width,72,UI.INK)
	UI.slab(self,-16,18,rank_width+15,4,color)
	if solo:
		readout(25,49,"DRIVING SCHOOL" if Profile.mode==Profile.SCHOOL else "TIME TRIAL",23,color)
		readout(25,76,Lang.text("LAP   %d / %d")%[d.lap,Profile.laps],22)
	else:
		readout(22,76,"%d"%d.rank,60,color)
		readout(64,73,"/ %d"%drivers.size(),27)
		draw_line(Vector2(132,32),Vector2(121,80),Color("507396"),2,true)
		readout(152,50,"LAP",16,UI.AQUA,0,false)
		readout(149,79,"%02d / %02d"%[d.lap,Profile.laps],29)
	if Profile.players>1:
		UI.slab(self,-12,93,144,26,color)
		UI.type(self,Vector2(16,113),d.label,17,UI.NIGHT,true)
	UI.slab(self,x-218,18,267,72,UI.INK)
	readout(x-195,48,"TIME",15,UI.AQUA,0,false)
	readout(x,50,Profile.format_time(d.finish if d.finish>0 else elapsed) if elapsed else "00:00.000",25,UI.WHITE,1)
	readout(x-195,76,"LAP",15,UI.MUTED,0,false)
	var lap_time := elapsed-d.lap_start if not d.finish else d.last_lap
	readout(x,77,Profile.format_time(lap_time) if lap_time>.0001 else "00:00.000",21,UI.WHITE,1)
	if solo and ghost_delta!=0:
		readout(x,119,"%+.2f s"%ghost_delta,22,UI.ORANGE if ghost_delta>0 else UI.AQUA,1)
	if prize>=0:
		var text := Profile.Unlocks.progress(prize,d)
		var width := UI.face(true).get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
		var px := mini(17,floori(17.*430./maxf(1.,width)))
		UI.slab(self,-18,99,minf(width,430.)+63.,35,UI.INK)
		readout(22,123,text,px,UI.GOLD)
	if Profile.mode==Profile.SCHOOL:
		var tasks := [Lang.text("RINGS     %d / 10")%d.rings,"NITROX ON THE RAMP","ROLL OR FLIP","DIAGONAL FORWARD LEFT","DRIFT     %.2f / 0.45 S"%d.clean_drift]
		UI.slab(self,-18,99,303,36,UI.INK)
		readout(23,124,tasks[Profile.lesson],18,UI.GOLD)
	UI.slab(self,x-263,y-110,298,111,UI.INK)
	UI.slab(self,x-251,y-107,7,56,color)
	var mph: bool = Profile.settings.unit==1
	var pace := d.reverse_speed if d.reverse_speed>0. else d.speed
	readout(x-63,y-51,"%03d"%roundi(pace*(2.237 if mph else 3.6)),56,UI.WHITE,1)
	readout(x-4,y-53,"MPH" if mph else "KM/H",17,UI.MUTED,1,false)
	draw_arc(Vector2(x-218,y-75),9,0,TAU,32,UI.GOLD,4,true)
	if d.ring_pulse>0:
		var pulse := d.ring_pulse/.205
		draw_arc(Vector2(x-218,y-75),9+15*(1.-pulse),0,TAU,36,Color(UI.GOLD,pulse*.8),3,true)
		for i in 7:
			var ray := Vector2.RIGHT.rotated(i*TAU/7.)
			var origin := Vector2(x-218,y-75)+ray*(11.+(1.-pulse)*22.)
			draw_line(origin,origin+ray*6.,Color(UI.GOLD,pulse),2.,true)
	readout(x-203,y-68,"%d"%d.rings,20,UI.GOLD)
	var full_charge := d.meter>=d.tank_capacity-.02
	var gleam := .5+.5*cos(elapsed*5.9)
	readout(x-236,y-13,"NX²",23,UI.GOLD if full_charge else UI.AQUA)
	for j in 17:
		var fill := Color("284467")
		var amount := clampf(d.meter/d.tank_capacity*17.-j,0.,1.)
		if amount>0.:
			var hot := UI.ORANGE.lerp(UI.GOLD,smoothstep(0.,16.,j))
			if full_charge: hot=hot.lerp(UI.WHITE,.19+.37*gleam)
			if d.boosting and d.pad_time<=0.: hot=UI.AQUA.lerp(UI.WHITE,.9)
			fill=fill.lerp(hot,amount)
		UI.slab(self,x-189+j*10.86,y-31,8.75,18,fill,.32)
	var tier := d.sequence.tier if d.sequence.result_time>0. and d.flight<0. else d.cells
	bonus_rings(Vector2(x-219.,y-43.),tier,4.7)
	if d.reverse_speed>.01:
		readout(x,y-125,"R   REVERSE",21,UI.GOLD,1)
	elif d.boosting and d.launch_time<=0. and countdown<0.:
		readout(x,y-125,"TURBO" if d.pad_time>0. else "NITROX",22,UI.AQUA,1)
	elif d.regeneration>0. and not d.air_controls() and countdown<0. and not (d.drift or d.wall_ride):
		UI.slab(self,x-249,y-148,267,32,UI.INK)
		UI.slab(self,x-233,y-138,5.,14.,UI.AQUA)
		readout(x-8,y-125,"BRAKE  +NX",19,UI.AQUA,1)
	elif d.surge>0.:
		readout(x,y-125,Lang.text("2× NX PER RING    %d s")%ceili(d.surge),19,UI.GOLD,1)
	elif d.drift or d.wall_ride:
		readout(x,y-125,"WALLRIDE" if d.wall_ride else "DRIFT  +NX",23,UI.AQUA,1)
	elif not d.wrong_way and not d.on_approach and not d.air_controls() and d.can_boost() and countdown<0. and (d.message_ready>0. or elapsed<5.):
		UI.slab(self,x-249,y-148,267,32,UI.INK)
		Glyphs.strip(self,Vector2(x-162.,y-132.),Glyphs.binding(d.slot,5,d.input.using_pad),24.,1.,84.)
		readout(x-8.,y-124,"HOLD NITROX",18,UI.GOLD.lerp(UI.WHITE,d.message_ready),1)
	if d.last_wheel and not d.last_wheel.free and d.last_wheel.expiry>elapsed:
		var remain := d.last_wheel.expiry-elapsed
		UI.slab(self,x-207,94.,255.,31.,UI.INK)
		readout(x-5,116,Lang.text("GATE OPEN    %02d s")%ceili(remain),18,UI.AQUA if remain>=3. else UI.ORANGE,1)
	var alert := d.wrong_way and countdown<=0. and not d.finish and d.missed_time<=0.
	var show_combo := not alert and d.sequence.active>=0 and countdown<0. and (d.flight>=0. or d.on_approach)
	var show_result := not alert and d.sequence.result_time>0. and countdown<0. and d.flight<0.
	if show_combo or show_result: combo_summary(d,center,compact,show_result)
	if alert: wrong_direction(center,h,compact)
	elif d.message_time>0 and not d.finish and not show_combo and not (show_result and d.sequence.result_time>1.55):
		var y_msg := maxf(h*.234,131. if show_result else 117.)
		readout(center,y_msg,d.message,21 if compact else 27,UI.GOLD,.5)
	if show_result:
		var result := d.sequence
		var tint: Color = [Color("ff655b"),Color("ff9344"),Color("ffd19a"),Color("64f9b9"),Color("ffe451")][result.grade]
		verdict(center,maxf(h*.365,180.),result.RESULT_SECONDS-result.result_time,result.GRADES[result.grade],tint,compact)
	if show_combo: flight_hud(d,center,h,compact)
	if remaining>0 and not d.finish and not (show_combo or show_result):
		readout(center,55,Lang.text("FINISH CLOSES IN %d S")%ceili(remaining),20,UI.GOLD,.5)
	if d.perfect_start and countdown<0.:
		verdict(center,h*.704,-countdown,"PERFECT START",UI.GOLD,compact)
	if countdown>-.73:
		var digit := clampi(ceili(countdown),0,3)
		var art: Texture2D = SIGNAL[digit]
		var age := float(digit)-countdown
		var scale_y := (.222 if digit else .233)*h*(1.+.117*(1.-smoothstep(0.,.228,age)))
		var dims := art.get_size()*(scale_y/art.get_height())
		var opacity := 1.-smoothstep(.38,.724,age) if not digit else 1.-.69*smoothstep(.87,1.,age)
		var pos := Vector2(center,h*(.493 if digit else .481))
		if digit==0: pos.y -= smoothstep(.34,.72,age)*h*.049
		draw_texture_rect(art,Rect2(pos-dims*.5,dims),false,Color(1.,1.,1.,opacity*.934))
		if countdown>0.:
			var aid := Lang.text("P%d    STEERING ASSIST   %s")%[d.slot+1,Lang.text(Profile.STEERING_LEVELS[d.steering_help]).to_upper()]
			var bar_y := h-68. if compact else h-107.
			UI.slab(self,center-126,bar_y,252,31,UI.INK)
			readout(center,bar_y+22,aid,17,UI.AQUA,.5)
		if countdown>0 and not compact:
			UI.slab(self,center-197,h-73,394,38,UI.INK)
			readout(center,h-46,Course.ALL_NAMES[Profile.track].to_upper()+"   /   "+Lang.text(Profile.MODES[Profile.mode]).to_upper(),19,UI.WHITE,.5)
	draw_set_transform(Vector2.ZERO)
