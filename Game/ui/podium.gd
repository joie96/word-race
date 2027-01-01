extends RefCounted
## Championship table. All seats keep the same index, even after sorting.
const Lang = preload("res://i18n/language.gd")
const UI = preload("res://ui/style.gd")
const CupPages = preload("res://ui/cup_results.gd")
const Cards = preload("res://menu/cards.gd")
const Glyphs = preload("res://ui/glyphs.gd")
const Profile = preload("res://core/profile.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Seating = preload("res://race/seating.gd")


static func fit(text: String,span: float,px: int) -> int:
	return mini(px,floori(px*span/maxf(UI.face(true).get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x,1.)))


static func stats(results: PackedByteArray,seat: int) -> String:
	var victories:=0
	var podiums:=0
	for i in range(seat,results.size(),6):
		if not results[i]: return ""
		if results[i]==1: victories+=1
		if results[i]<=3: podiums+=1
	return "%d %s   /   %d %s"%[victories,Lang.text("WIN" if victories==1 else "WINS"),podiums,Lang.text("PODIUM" if podiums==1 else "PODIUMS")]


static func paint(c: Control) -> void:
	var event: Dictionary=c.ceremony
	var accent := Color(Profile.Cup.Tour.ACCENTS[event.cup])
	var center := c.size*.5
	var rows: PackedByteArray=event.positions
	var changes:PackedInt32Array=c.cup_pages.event.changes
	var motion:=not changes.is_empty()
	var name_text: String=event.name.to_upper()
	c.draw_set_transform(center)
	c.draw_rect(Rect2(-545,-282,1090,564),Color("04132bfa"))
	c.draw_rect(Rect2(-545,-282,1090,5),accent)
	c.draw_rect(Rect2(153,-277,392,559),Color("0a1e38"))
	UI.stripes(c,Vector2(-514,-248),17,accent)
	UI.type(c,Vector2(-484,-233),Lang.text("PODIUM    /    %d RACES    /    %s")%[event.count,Lang.text(Profile.DIFFICULTIES[event.level]).to_upper()],17,accent,true)
	UI.type(c,Vector2(-516,-177),name_text,fit(name_text,636.,49),UI.WHITE,true)
	# The winner takes the higher central step. Labels include final points,
	# rather than the result of the last race or any unclaimed prizes.
	for place: int in [2,3,1]:
		var entry=c.board[place-1]
		var main:=place==1
		var tint:Color=UI.PLAYERS[entry.slot] if entry.human else UI.WHITE
		var metal:Color=Cards.METALS[place]
		var x:float=[0.,-196.,-412.,20.][place]
		var top:float=[0.,-48.,-20.,-6.][place]
		var w:=220. if main else 200.
		var left:=x-w*.5
		var shade:=Color("102d4c") if not main else Color("173961")
		c.draw_rect(Rect2(left,top,w,166.-top),shade)
		c.draw_rect(Rect2(left,top,w,4),metal)
		c.draw_rect(Rect2(left,top+4,w,51),Color(metal,.08))
		c.draw_circle(Vector2(x,top-52),51. if main else 39.,Color(metal,.065),true,-1.,true)
		Cards.trophy(c,center+Vector2(x,top-51),.98 if main else .73,event.cup,place)
		c.draw_set_transform(center)
		if motion:CupPages.trend(c,Vector2(x+65,top+27),changes,entry.slot)
		UI.type(c,Vector2(x-18. if motion else x,top+35),Lang.text("PLACE %d")%place,24 if main else 20,metal,true,.5)
		UI.type(c,Vector2(x,top+77),entry.label,fit(entry.label,w-22.,29 if main else 24),tint,true,.5)
		var model: String=Vehicle.NAMES[entry.model].to_upper()
		UI.type(c,Vector2(x,top+101),model,fit(model,w-17.,16),UI.MUTED,true,.5)
		UI.type(c,Vector2(x,126),Lang.text("%d PTS")%c.totals[entry.slot],30 if main else 23,UI.WHITE,true,.5)
		var record:=stats(rows,entry.slot)
		UI.type(c,Vector2(x,152),record,fit(record,w-15.,14),metal,true,.5)
	UI.type(c,Vector2(185,-232),"OVERALL STANDINGS",21,UI.WHITE,true)
	UI.type(c,Vector2(510,-232),"PTS",15,UI.MUTED,true,1.)
	for i in range(3,6):
		var entry=c.board[i]
		var tint:Color=UI.PLAYERS[entry.slot] if entry.human else UI.WHITE
		var y:=-179.+(i-3)*72.
		c.draw_rect(Rect2(185,y-35,325,1),Color("324e6a"))
		UI.type(c,Vector2(185,y+6),"%d."%(i+1),26,tint,true)
		var start:=263. if motion else 233.
		if motion:CupPages.trend(c,Vector2(234,y-3),changes,entry.slot)
		UI.type(c,Vector2(start,y-3),entry.label,fit(entry.label,446.-start,21),tint,true)
		var model: String=Vehicle.NAMES[entry.model].to_upper()
		UI.type(c,Vector2(start,y+18),model,fit(model,446.-start,15),UI.MUTED,true)
		UI.type(c,Vector2(510,y+6),str(c.totals[entry.slot]),24,tint,true,1.)
	if c.cup_pages.tied: UI.type(c,Vector2(185,15),"Ties are decided by the last race.",14,UI.MUTED)
	var y:=213.
	var col:=641./Profile.players
	for i in c.board.size():
		var entry=c.board[i]
		if not entry.human: continue
		var x:float=-512.+entry.slot*col
		var tint:Color=UI.PLAYERS[entry.slot]
		c.draw_rect(Rect2(x,193,4,53),tint)
		var label:String=entry.label if Profile.players>1 else "YOUR RESULT"
		UI.type(c,Vector2(x+13,y),label,fit(label,col-24.,18),tint,true)
		var line:=Lang.text("POSITION %d")%(i+1)
		if i==0: line="CUP WIN"
		if i>0 and Profile.players<3:
			var gap:int=c.totals[c.board[0].slot]-c.totals[entry.slot]
			if gap: line+=Lang.text("    /    –%d PTS")%gap
		UI.type(c,Vector2(x+13,y+32),line,fit(line,col-18.,24),UI.WHITE,true)
	if Seating.open and not Seating.missing.is_empty():
		UI.type(c,Vector2(185,47),Lang.text("Connect the gamepad for P%d.")%(Seating.places.find(Seating.MISSING)+1),17,UI.GOLD)
	if Profile.save_error: UI.type(c,Vector2(186,239),"Save failed",16,UI.ORANGE)
	else: Glyphs.legend(c,Vector2(509,241),c.actions(),343.,22.)
