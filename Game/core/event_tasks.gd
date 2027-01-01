extends RefCounted
## Read-only previews. A cup setup has a difficulty but no chosen driver
## yet. At the start line the actual driver, laps and event are binding.
const Lang = preload("res://i18n/language.gd")
const P = preload("res://core/profile.gd")
const Rules = P.Unlocks
const Progress = P.TourProgress
const CAR := 0
const DESIGN := 1
const CUP := 2

class Task:
	var kind: int
	var id: int
	var name: String
	var goal: String
	var seats: int
	var model: int

	func _init(type: int,reward: int,title: String,text: String,owners := 0,car := -1) -> void:
		kind = type
		id = reward
		name = title
		goal = Lang.text(text)
		seats = owners
		model = car

	func owners() -> String:
		if P.players==1 or not seats: return ""
		var labels := PackedStringArray()
		for i in P.players:
			if seats & (1<<i): labels.append("P%d"%(i+1))
		return " / ".join(labels)


static func car(prize: int,view: Rules.View) -> Task:
	return Task.new(CAR,prize,P.Fleet.NAMES[prize],Rules.goal(prize,view,false),1)


# A rival that can no longer be caught even with a perfect finish must
# count against the target. A tie is winnable via the last race.
static func reachable(grid: P.Cup,place: int,seat: int) -> bool:
	var races := grid.length-grid.stage
	if grid.length!=grid.full_length() or races<=0: return false
	var ceiling: int = grid.points[seat]+races*P.Cup.AWARDS[0]
	var ahead := 0
	for points: int in grid.points:
		if points+races*P.Cup.AWARDS[-1]>ceiling: ahead+=1
	return ahead<place


static func add_cups(rows: Array[Task],progress: Progress,calendar: Array,grid: P.Cup,preview: bool) -> void:
	var trial := P.mode in [P.TRIAL,P.MULTI_TRIAL]
	if trial and P.laps!=3: return
	for id: int in Progress.QUALIFIERS:
		if progress.can_enter(id): continue
		var rule: Dictionary = Progress.QUALIFIERS[id]
		var goal := ""
		match rule.kind:
			"tracks":
				var missing: int = rule.count-progress.finished.size()
				var new_tracks := 0
				for route in calendar:
					if not progress.finished.has(route): new_tracks+=1
				if new_tracks==0 or (preview and new_tracks<missing): continue
				if missing==rule.count:
					goal = Progress.qualifier_goal(id)
				elif missing==1:
					goal = "Finish a new track." if preview else "Finish this track."
				else:
					goal = Lang.text("Finish %d more new tracks.")%missing
			"cup":
				if not grid or grid.series!=rule.series: continue
				if not preview:
					var possible := false
					for i in grid.humans:
						if reachable(grid,rule.place,i): possible = true
					if not possible: continue
				goal = Progress.qualifier_goal(id)
			"race","trial":
				if trial!=(rule.kind=="trial") or rule.track not in calendar: continue
				goal = Progress.qualifier_goal(id,not preview)
		if not goal.is_empty(): rows.append(Task.new(CUP,id,P.Cup.NAMES[id],goal))


static func cup_setup(grid: P.Cup,level: int) -> Array[Task]:
	var rows: Array[Task] = []
	if P.test_mode: return rows
	var progress := P.tour_progress()
	if not progress.can_enter(grid.series): return rows
	var prize := Rules.event_for(grid.series,Rules.SERIES)
	if prize>=0 and not P.licensed(prize) and P.can_attempt(prize):
		var job: Dictionary = Rules.TASKS[prize]
		# The garage follows this screen. Name any required car instead
		# of filtering on a car from the preceding event.
		if level>=job.level: rows.append(car(prize,Rules.View.ROUTE))
	var calendar := []
	for i in grid.full_length(): calendar.append(grid.event(i))
	add_cups(rows,progress,calendar,grid,true)
	return rows


static func intro() -> Array[Task]:
	var rows: Array[Task] = []
	if P.test_mode: return rows
	if P.mode==P.SCHOOL:
		var lesson := 1<<P.lesson
		if P.certificates & lesson: return rows
		for prize: int in Rules.TASKS:
			if not Rules.school(prize) or P.licensed(prize): continue
			var mask := (1<<int(Rules.TASKS[prize].lessons))-1
			if (mask & ~P.certificates)==lesson: rows.append(car(prize,Rules.View.DRIVING))
		return rows
	var progress := P.tour_progress()
	if not progress.can_visit(P.track): return rows
	var grid := P.cup() if P.is_cup() else null
	var prize := P.active_prize()
	if prize>=0 and (not grid or reachable(grid,Rules.TASKS[prize].place,0)):
		rows.append(car(prize,Rules.View.DRIVING))
	if not grid:
		var kind := Rules.CLOCK if P.mode in [P.TRIAL,P.MULTI_TRIAL] else Rules.RUN
		var by_car := {}
		for seat in P.players:
			var model: int = P.cars[seat]
			if by_car.has(model):
				by_car[model].seats |= 1<<seat
				continue
			var design := Rules.design_at(model,P.track,kind)
			if not P.licensed(model) or not design or P.paint_open(model,design): continue
			if not Rules.paint_ready(model,design,P.difficulty,P.laps): continue
			var task := Task.new(DESIGN,design,P.Designs.title(model,design),
				Rules.paint_hint(model,design,Rules.View.DRIVING,false),1<<seat,model)
			by_car[model] = task
			rows.append(task)
	add_cups(rows,progress,[P.track],grid,false)
	return rows
