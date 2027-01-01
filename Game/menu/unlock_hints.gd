extends RefCounted
## Compact, contextual goals in the existing garage and race selectors.
const Lang = preload("res://i18n/language.gd")
const Profile=preload("res://core/profile.gd")
const Rules=Profile.Unlocks
const Vehicle=preload("res://race/vehicle.gd")
const Course=Profile.Course
const UI=preload("res://ui/style.gd")


static func fit(c:Control,x:float,y:float,width:float,text:String,px:int,color:Color,slant:=false,align:=0.) -> void:
	text=Lang.text(text)
	var extent:=UI.face(slant).get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	UI.type(c,Vector2(x,y),text,mini(px,floori(px*width/maxf(1.,extent))),color,slant,align)


static func school_rewards(c:Control,w:float,y:float) -> void:
	var x:=w-508.
	UI.slab(c,x,y+58,438,113,Color("071731ec"),.09)
	fit(c,x+25,y+87,385,"DRIVING SCHOOL CARS",17,UI.AQUA,true)
	var row:=0
	for prize in Rules.TASKS:
		if not Rules.school(prize):continue
		var line:=y+121+row*32
		var got:=Profile.licensed(prize)
		var goal:="Unlocked" if got else Rules.goal(prize,Rules.View.ROUTE)
		fit(c,x+24,line,158,Vehicle.NAMES[prize].to_upper(),18,UI.WHITE,true)
		fit(c,x+419,line,225,goal,17,Color("89ffc5") if got else UI.GOLD,false,1.)
		row+=1


static func padlock(c:Control,at:Vector2,ink:Color) -> void:
	c.draw_arc(at,5.,PI,TAU,16,ink,2.4,true)
	c.draw_rect(Rect2(at-Vector2(7.5,0.),Vector2(15.,10.)),ink)
	c.draw_circle(at+Vector2(0.,4.5),1.8,UI.NIGHT)


# Balance short paragraphs at word boundaries. Cache only the small set of
# static instructions, never live counters. Keep names and numbers together.
static var layouts:Dictionary={}


static func groups(text:String) -> PackedStringArray:
	for names in [Vehicle.NAMES,Course.ALL_NAMES,Profile.Cup.NAMES,Vehicle.CLUBS]:
		for name in names:
			if " " in name and name in text:text=text.replace(name,name.replace(" ","\u00a0"))
	for phrase in Lang.word_groups():
		text=text.replace(phrase,phrase.replace(" ","\u00a0"))
	var words:=PackedStringArray()
	var prefix:=""
	for part in text.split(" ",false):
		var word:=part.replace("\u00a0"," ")
		if word in Lang.prefixes() or word.replace(",",".").is_valid_float() or ":" in word:
			prefix+=word+" "
		else:
			words.append(prefix+word)
			prefix=""
	if not prefix.is_empty():words.append(prefix.strip_edges())
	return words


static func wrap_words(words:PackedStringArray,width:float,px:int) -> PackedStringArray:
	var lines:=PackedStringArray()
	var line:=""
	var font:=UI.face()
	for word in words:
		var next:=word if line.is_empty() else line+" "+word
		if not line.is_empty() and font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
			lines.append(line)
			line=word
		else:line=next
	if not line.is_empty():lines.append(line)
	return lines


static func layout(text:String,width:float,rows:=4) -> Dictionary:
	var key:="%d-%d-%s"%[rows,int(width),text]
	if layouts.has(key):return layouts[key]
	var words:=groups(text)
	# Prefer two readable lines. Use a third for compound objectives.
	for px in range(20 if rows>2 else 18,12,-1):
		var lines:=wrap_words(words,width,px)
		if lines.size()>rows or (lines.size()>2 and px==20) or (lines.size()==4 and px>16):continue
		var longest:=0.
		for line in lines:longest=maxf(longest,UI.face().get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)
		if longest>width:continue
		var limit:=width
		while lines.size()>1 and limit>width*.62:
			limit-=12.
			var shorter:=wrap_words(words,limit,px)
			if shorter.size()>lines.size():break
			lines=shorter
		layouts[key]={lines=lines,px=px}
		return layouts[key]
	return {lines=wrap_words(words,width,12),px=12}


static func panel(c:Control,box:Rect2,text:String,accent:Color,arrow:=false) -> void:
	var center:=box.get_center()
	UI.slab(c,box.position.x,box.position.y,box.size.x,box.size.y,Color("071a33f8"),.09)
	UI.slab(c,box.position.x,box.position.y,5.,box.size.y,accent,.09)
	padlock(c,Vector2(box.position.x+25.,center.y-2.),UI.GOLD)
	var label:=layout(text,box.size.x-(78. if arrow else 56.))
	var px:int=label.px
	var lines:PackedStringArray=label.lines
	var gap:=px+(2 if lines.size()==4 else 4)
	var baseline:=center.y+px*.34-(lines.size()-1)*gap*.5
	for line in lines:
		UI.type(c,Vector2(box.position.x+44.,baseline),line,px,UI.WHITE)
		baseline+=gap
	if arrow:UI.type(c,Vector2(box.end.x-17.,center.y+9.),"›",29,UI.GOLD,true,.5)


static func locked_car(c:Control,y:float,text:String) -> void:
	var width:=clampf(c.size.x-768.,422.,510.)
	panel(c,Rect2(70.,y+522.,width,81.),text,UI.GOLD)


static func locked_paint(c:Control,y:float,text:String) -> void:
	# The entire objective stays below the five prints, inside the left
	# column. Never draw a card over the turntable or the engine control.
	var box:=Rect2(70.,y+535.,422.,68.)
	UI.slab(c,box.position.x,box.position.y,box.size.x,box.size.y,Color("071a33f8"),.06)
	UI.slab(c,box.position.x,box.position.y,4.,box.size.y,UI.GOLD,.06)
	var note:=layout(text,396.,3)
	var lines:PackedStringArray=note.lines
	var gap:=int(note.px)+2
	var baseline:float=box.get_center().y+note.px*.34-(lines.size()-1)*gap*.5
	for line in lines:
		UI.type(c,Vector2(85.,baseline),line,note.px,UI.WHITE)
		baseline+=gap


# Only the reward name sits above the instruction. A lock marks a setup
# that doesn't match. The route and mode are already shown by the picker.
static func vehicle_row(prize:int) -> Dictionary:
	var job:Dictionary=Rules.TASKS[prize]
	var laps:int=Profile.settings.laps if job.kind==Rules.RUN else 3
	var blocked:bool=job.kind!=Rules.SERIES and not Rules.matches(prize,Profile.cars[0],Profile.difficulty,laps)
	return {title=Lang.text("Car ")+Vehicle.NAMES[prize],goal=Rules.goal(prize,Rules.View.ROUTE,laps!=3),ink=UI.GOLD,blocked=blocked}


static func route_rows(id:int,progress:Profile.TourProgress) -> Array[Dictionary]:
	var rows:Array[Dictionary]=[]
	var trial:=Profile.mode in [Profile.TRIAL,Profile.MULTI_TRIAL]
	var prize:=Rules.event_for(id,Rules.CLOCK if trial else Rules.RUN)
	if prize>=0 and not Profile.licensed(prize):
		rows.append(vehicle_row(prize))
	for n in Profile.TourProgress.QUALIFIERS:
		var rule:Dictionary=Profile.TourProgress.QUALIFIERS[n]
		if not progress.can_enter(n) and rule.get("track",-1)==id and trial==(rule.kind=="trial"):
			rows.append({title="Cup "+Profile.Cup.NAMES[n],goal=Profile.TourProgress.qualifier_goal(n,true),ink=UI.AQUA,blocked=false})
	# At most two rows fit here. The garage shows every objective.
	# In a split screen, only show challenges for cars actually in play.
	var seen:={}
	for seat in Profile.players:
		if rows.size()==2: break
		var model:int=Profile.cars[seat]
		if seen.has(model) or not Profile.licensed(model):continue
		seen[model]=true
		var design:=Rules.design_at(model,id,Rules.CLOCK if trial else Rules.RUN)
		if design==0 or Profile.paint_open(model,design):continue
		var laps:int=3 if trial else Profile.settings.laps
		var blocked:=not Rules.paint_ready(model,design,Profile.difficulty,laps)
		var who:="P%d   "%(seat+1) if Profile.players>1 else ""
		rows.append({title=who+Lang.text("Design “%s”")%Profile.Designs.title(model,design),
			goal=Rules.paint_hint(model,design,Rules.View.ROUTE,laps!=3),ink=UI.AQUA,blocked=blocked})
	return rows


# Adjacent rewards share a text column, even if only one of them is
# locked. In the narrower cup overview a short instruction can sit below
# the car name, leaving space for the opening and closing courses.
static func event_layout(row:Dictionary,width:float) -> Dictionary:
	var title:String=row.title.to_upper()
	var inset:=25. if row.blocked else 0.
	if width<600. and UI.face().get_string_size(row.goal,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<=width-inset:
		return {inset=inset,column=0.,title=title}
	var column:=minf(width*.30,205.)
	if width<600.:column=minf(column,UI.face(true).get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+18.)
	var label:=layout(row.goal,width-column,2)
	return {inset=inset,column=column,title=title,lines=label.lines,px=label.px}


static func event_goal(c:Control,x:float,y:float,width:float,row:Dictionary) -> void:
	var box:=event_layout(row,width)
	var column:float=box.column
	var inset:float=box.inset
	var top:=y+(10. if column else 0.)
	if row.blocked:padlock(c,Vector2(x+8.,top-9.),row.ink)
	if column==0.:
		fit(c,x+inset,top,width-inset,box.title,17,row.ink,true)
		fit(c,x+inset,top+22.,width-inset,row.goal,18,UI.WHITE)
		return
	fit(c,x+inset,top,column-inset-15.,box.title,17,row.ink,true)
	var baseline:=top if box.lines.size()==1 else y
	for line in box.lines:
		UI.type(c,Vector2(x+column,baseline),line,box.px,UI.WHITE)
		baseline+=22.
