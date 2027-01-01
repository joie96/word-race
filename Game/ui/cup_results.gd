extends RefCounted
## A cup result has two views of the same six drivers. Switching pages is
## presentation only. The cup can already have been reset for a rematch.
const Lang = preload("res://i18n/language.gd")
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Card = preload("res://menu/track_card.gd")
const Cards = preload("res://menu/cards.gd")
const Glyphs = preload("res://ui/glyphs.gd")
const UI = preload("res://ui/style.gd")
const Seating = preload("res://race/seating.gd")
const UP := Color("78fcb9")
const DOWN := Color("ff8073")
const QUIET := Color("8ba3c1")

var event:Profile.Cup.RoundResult
var heat:Array
var table:Array=[]
var head:String
var note:String
var finale:Dictionary
var overall:=false
var tied:=false
var quickest:=0.
var leaders:=PackedStringArray()
var present:Card
var upcoming:Card


func _init(data:Profile.Cup.RoundResult,drivers:Array,title:String,summary:String,ceremony:Dictionary) -> void:
	event=data
	head=title
	note=summary
	finale=ceremony
	heat=drivers.duplicate()
	table.resize(heat.size())
	for d in heat:
		table[event.places[d.slot]-1]=d
		if d.best_lap<=0.:continue
		if not quickest or roundi(d.best_lap*1000.)<roundi(quickest*1000.):
			quickest=d.best_lap
			leaders.clear()
		if roundi(d.best_lap*1000.)==roundi(quickest*1000.):
			leaders.append("P%d"%(d.slot+1) if d.human else d.label)
	for i in range(1,table.size()):
		if event.points[table[i].slot]==event.points[table[i-1].slot]:tied=true
	if DisplayServer.get_name()!="headless":
		present=load(Card.path(event.track))
		if event.next_track>=0:upcoming=load(Card.path(event.next_track))


func time_text(entry) -> String:
	if entry.finish>0.:return Profile.format_time(entry.finish)
	var remaining:=maxi(0,roundi(entry.course.length_m*Profile.laps-entry.distance))
	return Lang.text("%d m left")%remaining


func fastest_label() -> String:
	var text:="  /  ".join(leaders)
	if leaders.size()>1 and Cards.fit(text,173.,22)<16:
		return Lang.text("%d DRIVERS")%leaders.size()
	return text


func description() -> String:
	var name_text:String=Profile.Cup.NAMES[event.series]
	var page:=Lang.text("Cup standings" if overall else "Race results")
	var result:=Lang.text("%s. %s. %s. Race %d of %d.")%[page,name_text,Course.ALL_NAMES[event.track],event.stage,event.length]
	var rows:=table if overall else heat
	for i in rows.size():
		var entry=rows[i]
		result+=Lang.text(" Position %d, %s. ")%[i+1,entry.label]
		if not overall:
			result+=Lang.text("%s, %d points.")%[time_text(entry),Profile.Cup.AWARDS[i]]
			continue
		result+=Lang.text("%d points.")%event.points[entry.slot]
		if event.changes.is_empty():continue
		var shift:=event.changes[entry.slot]
		if shift:result+=Lang.text(" From position %d, %s.")%[i+1+shift,Lang.text("moved up" if shift>0 else "moved down")]
		else:result+=" Position unchanged."
	if not overall and quickest>0.:
		result+=Lang.text(" Fastest lap in %s by %s.")%[Profile.format_time(quickest),", ".join(leaders)]
	if overall and tied:result+=" The last race breaks ties."
	return result


# Same symbol, colour and magnitude on the ordinary table and final podium.
# Changes are keyed by seat, never by row or by (possibly shared) vehicle.
static func trend(c:Control,at:Vector2,changes:PackedInt32Array,seat:int) -> void:
	if changes.is_empty():return
	var n:=changes[seat]
	if not n:
		c.draw_line(at-Vector2(7,0),at+Vector2(7,0),QUIET,2.4,true)
		return
	var tint:=UP if n>0 else DOWN
	var dir:=-1. if n>0 else 1.
	# Stack a second chevron for any move of two or more places.
	var count:=mini(absi(n),2)
	for i in count:
		var center:=at+Vector2(0,(i-(count-1)*.5)*9.)
		var points:=PackedVector2Array([center+Vector2(-8,-2.75*dir),center+Vector2(0,2.75*dir),
			center+Vector2(8,-2.75*dir)])
		c.draw_polyline(points,tint,4.5,true)


func heading(c:Control,ink:Color) -> void:
	var title:String=Profile.Cup.NAMES[event.series] if overall else Course.ALL_NAMES[event.track]
	var page:=Lang.text("CUP STANDINGS" if overall else "RACE RESULTS")
	var label:=Lang.text("%s    /    RACE %02d OF %02d")%[page,event.stage,event.length]
	UI.stripes(c,Vector2(-514,-248),17,ink)
	UI.type(c,Vector2(-481,-233),label,17,ink,true)
	UI.type(c,Vector2(-517,-170),title.to_upper(),Cards.fit(title.to_upper(),633,51),UI.WHITE,true)
	# Two segments are a fixed page indicator, not a countdown.
	for i in 2:
		var active:=overall==(i==1)
		UI.slab(c,48.+i*37,-245.,31.,6.,ink if active else Color("344e71"),.52)


func draw_table(c:Control,ink:Color) -> void:
	var motion:=overall and not event.changes.is_empty()
	var x:=-392. if motion else -438.
	UI.type(c,Vector2(-505,-122),"POS.",15,UI.MUTED,true)
	UI.type(c,Vector2(x,-122),"DRIVER",15,UI.MUTED,true)
	UI.type(c,Vector2(-256,-122),"CARS",15,UI.MUTED,true)
	UI.type(c,Vector2(27,-122),"HEAT" if overall else "TIME",15,UI.MUTED,true,1.)
	UI.type(c,Vector2(111,-122),"TOTAL" if overall else "PTS",15,ink,true,1.)
	var rows:=table if overall else heat
	for i in rows.size():
		var d=rows[i]
		var y:=-84.+i*47.
		var tint:Color=UI.PLAYERS[d.slot] if d.human else UI.WHITE
		var bg:=Color("0b213d") if i%2 else Color("102b49")
		if d.human:bg=Color("173355").lerp(tint,.131)
		UI.slab(c,-518.,y-24.,636.,43.,bg,.128)
		if d.human:UI.slab(c,-518.,y-24.,5.,43.,tint,.128)
		UI.type(c,Vector2(-501,y+5),"%02d"%(i+1),23,tint,true)
		if motion:trend(c,Vector2(-432,y-2),event.changes,d.slot)
		UI.type(c,Vector2(x,y+5),d.label,Cards.fit(d.label,-268.-x,20),tint,true)
		var model:String=Profile.Fleet.NAMES[d.model]
		UI.type(c,Vector2(-256,y+5),model,Cards.fit(model,168.,18,false),UI.WHITE)
		var gain:="+%d"%Profile.Cup.AWARDS[d.rank-1]
		var value:String=str(event.points[d.slot]) if overall else gain
		var left_text:=gain if overall else time_text(d)
		UI.type(c,Vector2(27,y+5),left_text,Cards.fit(left_text,106.,18),UI.MUTED if overall else UI.WHITE,true,1.)
		UI.type(c,Vector2(108,y+6),value,24,tint if overall else ink,true,1.)


func footer(c:Control,ink:Color) -> void:
	c.draw_rect(Rect2(-513,192,636,1),Color("345069"))
	if overall:
		var line:="The last race breaks ties." if tied else Lang.text("After %d of %d races")%[event.stage,event.length]
		UI.type(c,Vector2(-512,235),line,17,UI.MUTED)
		var unit:=223./event.length
		for i in event.length:
			UI.slab(c,-101.+i*unit,223.,unit-4.,11.,ink if i<event.stage else Color("304863"),.34)
		return
	var winner:float=heat[0].finish
	if Profile.players==1:
		var me=table[event.places[0]-1]
		UI.type(c,Vector2(-513,235),"BEST LAP",16,UI.GOLD,true)
		UI.type(c,Vector2(-380,235),Profile.format_time(me.best_lap),21,UI.WHITE,true)
		UI.type(c,Vector2(-215,235),"RINGS",16,UI.GOLD,true)
		UI.type(c,Vector2(-143,235),str(me.rings),21,UI.WHITE,true)
		UI.type(c,Vector2(-51,235),"TRICKS",16,UI.GOLD,true)
		UI.type(c,Vector2(29,235),str(me.tricks),21,UI.WHITE,true)
	else:
		var width:=643./Profile.players
		for seat in Profile.players:
			var d=table[event.places[seat]-1]
			var x:=-513.+seat*width
			var result:="WIN" if d.rank==1 else "+%.3f s"%((roundi(d.finish*1000.)-roundi(winner*1000.))*.001)
			if not d.finish:result=Lang.text("POSITION %d")%d.rank
			UI.type(c,Vector2(x,235),"P%d"%(seat+1),19,UI.PLAYERS[seat],true)
			UI.type(c,Vector2(x+36,235),result,Cards.fit(result,width-46.,17),UI.WHITE,true)


func sidebar(c:Control,ink:Color) -> void:
	var card:=upcoming if overall else present
	var eyebrow:String="NEXT TRACK" if overall else Profile.Cup.NAMES[event.series].to_upper()
	UI.type(c,Vector2(185,-232),eyebrow,Cards.fit(eyebrow,326.,19),ink,true)
	if card:
		c.draw_texture_rect(card.picture,Rect2(185,-212,325,183),false)
		c.draw_rect(Rect2(185,-33,325,4),ink)
	if overall:
		var venue:String=Course.ALL_NAMES[event.next_track].to_upper()
		UI.type(c,Vector2(184,9),venue,Cards.fit(venue,326.,29),UI.WHITE,true)
		if card:
			var distance:=("%.2f km"%[card.length_m/1000.]).replace(".",",")
			UI.type(c,Vector2(185,37),Lang.text("3 laps   /   ")+distance+Lang.text(" per lap"),17,UI.MUTED)
	elif quickest>0.:
		UI.type(c,Vector2(185,5),"FASTEST LAP",16,UI.MUTED,true)
		var drivers:=fastest_label()
		UI.type(c,Vector2(185,37),drivers,Cards.fit(drivers,173.,22),UI.WHITE,true)
		UI.type(c,Vector2(509,37),Profile.format_time(quickest),24,ink,true,1.)
	if Seating.open and not Seating.missing.is_empty():
		UI.type(c,Vector2(185,208),Lang.text("Connect the gamepad for P%d.")%(Seating.places.find(Seating.MISSING)+1),17,UI.GOLD)
	if Profile.save_error:UI.type(c,Vector2(185,242),"Save failed",16,UI.ORANGE)
	else:Glyphs.legend(c,Vector2(509,241),c.actions(),343.,22.)


func paint(c:Control) -> void:
	var ink:=Color(Profile.Cup.Tour.ACCENTS[event.series])
	c.draw_set_transform(c.size*.5)
	c.draw_rect(Rect2(-545,-282,1090,564),Color("04132bfa"))
	c.draw_rect(Rect2(153,-277,392,559),Color("0a1e38"))
	c.draw_rect(Rect2(-545,-282,1090,5),ink)
	heading(c,ink)
	draw_table(c,ink)
	footer(c,ink)
	sidebar(c,ink)
