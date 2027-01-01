extends RefCounted
## One stamp per physical course, shared by every local seat and every mode.
## A classic listed twice never advances the total twice. Each gate reads
## one piece of evidence: visited roads, a race, a trial or final standings.
const Lang = preload("res://i18n/language.gd")
const Tour = preload("res://core/world_tour.gd")
const Cup = preload("res://core/cup.gd")
const SECTION := "tour"
const FINISH := 99  # Unranked, e.g. a time trial. Never a podium finish.
const QUALIFIERS := Tour.QUALIFIERS
var finished: Dictionary[int,int] = {}
var counts: Array[int] = []
var series_open: Array[bool] = []
var open_cups := 0
var open_tracks := 0


static func length(series: int) -> int:
	return Tour.COUNT if series else Tour.FIRST


static func course(series: int,position: int) -> int:
	return Tour.CATALOG[Tour.offset(series)+position]


static func home(id: int) -> int:
	var i := Tour.ACTIVE.find(id)
	return -1 if i<0 else 1+i/Tour.COUNT


static func stamp(cfg: ConfigFile,id: int,place: int,trial_seconds:=0.) -> void:
	if not id in Tour.ACTIVE or not (place==FINISH or (place>=1 and place<=6)): return
	var old := int(cfg.get_value(SECTION,"place%d"%id,0))
	if old<=0 or old>place: cfg.set_value(SECTION,"place%d"%id,place)
	if place==FINISH and is_finite(trial_seconds) and trial_seconds>0.:
		var ms:=roundi(trial_seconds*1000.)
		var key:="trial%d"%id
		if ms>0 and ms<int(cfg.get_value(SECTION,key,2147483647)): cfg.set_value(SECTION,key,ms)


func qualified(cfg: ConfigFile,series: int) -> bool:
	var rule: Dictionary=QUALIFIERS[series]
	match rule.kind:
		"tracks":
			return finished.size()>=rule.count
		"race":
			var rank:int=finished.get(rule.track,FINISH)
			return rank<=rule.place
		"trial":
			var ms:=int(cfg.get_value(SECTION,"trial%d"%rule.track,0))
			return ms>0 and ms<=rule.seconds*1000
		"cup":
			# Only Cup.finish writes this key. An unfinished calendar, a
			# single stage win or a points record never counts as a title.
			var best:=FINISH
			for seats in range(1,5):
				var grid:=Cup.new(seats,rule.series)
				for level in 3:
					var place:=int(cfg.get_value("series",grid.score_key(level)+"_rank",0))
					if place in [1,2,3,4,5,6]: best=mini(best,place)
			return best<=rule.place
	return false


func _init(cfg: ConfigFile,all_open:=false) -> void:
	for id: int in Tour.ACTIVE:
		var place := int(cfg.get_value(SECTION,"place%d"%id,0))
		if place==FINISH or (place>=1 and place<=6): finished[id]=place
	for series in Tour.CUPS.size():
		var count := 0
		var unique := 0
		for i in length(series):
			var id := course(series,i)
			if finished.has(id): count+=1
			if not series or id>=Tour.FIRST: unique+=1
		counts.append(count)
		var opened := all_open or not QUALIFIERS.has(series) or qualified(cfg,series)
		series_open.append(opened)
		open_cups+=int(opened)
		if opened: open_tracks+=unique


func can_enter(series: int) -> bool:
	return series>=0 and series<series_open.size() and series_open[series]


func can_pick(series: int,position: int) -> bool:
	return can_enter(series) and position>=0 and position<length(series)


func can_visit(id: int) -> bool:
	return id in Tour.CLASSIC or can_enter(home(id))


static func source_cup(series: int) -> int:
	var rule: Dictionary=QUALIFIERS[series]
	if rule.kind=="cup": return rule.series
	if rule.kind=="tracks": return 1
	return 0 if rule.track in Tour.CLASSIC else home(rule.track)


func best_qualifier(series: int) -> int:
	var rule: Dictionary=QUALIFIERS[series]
	if rule.kind=="tracks":
		for i in length(1):
			var id:=course(1,i)
			if not finished.has(id):return id
	return rule.get("track",-1)


static func qualifier_goal(series:int,here:=false) -> String:
	var rule:Dictionary=QUALIFIERS[series]
	if here:
		if rule.kind=="race":
			return Lang.text("Win the race.") if rule.place==1 else Lang.text("Finish in the top %d.")%rule.place
		if rule.kind=="trial":
			return Lang.text("Complete 3 laps in %d:%02d min or less.")%[rule.seconds/60,rule.seconds%60]
	return Lang.text(rule.label)


func rewards(before: RefCounted) -> PackedStringArray:
	var cups := PackedStringArray()
	for series in QUALIFIERS:
		if can_enter(series) and not before.can_enter(series): cups.append(Tour.CUPS[series])
	return cups
