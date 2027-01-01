extends RefCounted
## A result always refers to the car that actually ran the event, never
## to a cursor, skin or menu slot.
const Lang = preload("res://i18n/language.gd")
const Fleet = preload("res://race/fleet.gd")
const Course = preload("res://race/course.gd")
const Cup = preload("res://core/cup.gd")
const Progress = preload("res://core/tour_progress.gd")
const STARTERS := [0,1,16,22,28]
# Shared by every race and local profile. List order has no effect on access.
const PATHS := [
	[32,3,6,29,27,4,25,14],
	[19,36,5,21,24,34,23,15],
	[26,18,8,9,35,12,17,10],
	[11,31,2,7,13,33,30,20]
]
const RUN := 0
const CLOCK := 1
const SERIES := 2
const SCHOOL := 3
const KINDS := ["Quick Race","Time Trial","Cup","Driving School"]
const LEVELS := ["Easy","Medium","Hard"]
const COLORS := ["59e4fa","7ce79e","ffbb58","ff8264"]
# The two school rules use certificate masks. Every other entry names
# one event (mode, physical track or series) and one qualifying result.
const TASKS := {
	32:{kind=SCHOOL,lessons=2},
	3:{kind=SCHOOL,lessons=5},
	6:{kind=RUN,track=1,level=0,place=6,skill="rings",value=25},
	29:{kind=RUN,track=47,level=0,place=3,skill="pad_count",value=5},
	27:{kind=CLOCK,track=27,limit=245},
	4:{kind=RUN,track=0,level=0,place=4,skill="boost_seconds",value=5},
	25:{kind=RUN,track=19,level=0,place=3,skill="wall_time",value=1.2},
	14:{kind=RUN,track=4,level=0,place=3,skill="combos",value=1},

	19:{kind=RUN,track=11,driver=32,level=1,place=3,skill="drift_seconds",value=3},
	36:{kind=RUN,track=29,driver=25,level=1,place=3,skill="ranges",value=2},
	5:{kind=SERIES,series=1,level=0,place=3},
	21:{kind=CLOCK,track=38,limit=290},
	24:{kind=RUN,track=58,driver=3,level=1,place=3,skill="combos",value=2},
	34:{kind=RUN,track=78,level=1,place=3,skill="shortcuts",value=1},
	23:{kind=RUN,track=79,level=1,place=3,skill="wheels",value=2},
	15:{kind=CLOCK,track=44,limit=430,skill="clean_jumps",value=0},

	26:{kind=RUN,track=70,level=1,place=3,skill="perfect_jumps",value=2},
	18:{kind=RUN,track=57,level=1,place=2,skill="rings",value=45},
	8:{kind=RUN,track=63,level=1,place=1,skill="rings",value=40},
	9:{kind=SERIES,series=2,level=1,place=2},
	35:{kind=RUN,track=14,driver=24,level=1,place=1,skill="tricks",value=14},
	12:{kind=CLOCK,track=30,limit=317,skill="combos",value=3},
	17:{kind=SERIES,series=5,driver=23,level=1,place=3},
	10:{kind=RUN,track=41,driver=23,level=1,place=2,skill="drift_seconds",value=8},

	11:{kind=CLOCK,track=23,driver=26,limit=343,skill="combos",value=5},
	31:{kind=RUN,track=92,level=2,place=2,skill="rings",value=55},
	2:{kind=RUN,track=62,driver=8,level=2,place=1,skill="combo_chain",value=3},
	7:{kind=RUN,track=7,level=2,place=2,skill="combos",value=6},
	13:{kind=CLOCK,track=81,limit=301,skill="wall_time",value=1.5},
	33:{kind=RUN,track=84,level=2,place=1,skill="perfect_jumps",value=4},
	30:{kind=SERIES,series=0,level=2,place=1},
	20:{kind=SERIES,series=8,level=2,place=1}
}
# Each entry belongs to a specific casting and a single edition of its
# artwork. Different venues within one row prevent a single drive from
# granting two designs. No slot unlocks a slot on any other car.
const Designs = preload("res://race/designs.gd")
const DESIGN_TASKS := [
	[ # Reefline GT
		{track=27,kind=RUN,level=0,place=6,skill="rings",value=20},
		{track=24,kind=CLOCK,skill="drift_seconds",value=4},
		{track=33,kind=RUN,level=1,place=3,skill="tricks",value=4},
		{track=7,kind=RUN,level=2,place=2,skill="combos",value=2},
	],
	[ # Snapfire
		{track=0,kind=RUN,level=0,place=6,skill="pad_count",value=3},
		{track=19,kind=CLOCK,skill="rings",value=25},
		{track=14,kind=RUN,level=1,place=3,skill="combos",value=2},
		{track=72,kind=RUN,level=2,place=3,skill="drift_seconds",value=14},
	],
	[ # Double Barrel
		{track=10,kind=RUN,level=0,place=6,skill="pad_count",value=5},
		{track=11,kind=CLOCK,skill="rings",value=27},
		{track=70,kind=RUN,level=1,place=3,skill="combos",value=2},
		{track=64,kind=RUN,level=2,place=1},
	],
	[ # Ton Breaker
		{track=9,kind=RUN,level=0,place=6,skill="boost_seconds",value=5},
		{track=6,kind=CLOCK,skill="rings",value=25},
		{track=77,kind=RUN,level=1,place=3,skill="pad_count",value=9},
		{track=54,kind=RUN,level=2,place=2,skill="combos",value=3},
	],
	[ # Cutback
		{track=13,kind=RUN,level=0,place=6,skill="boost_seconds",value=6},
		{track=47,kind=CLOCK,skill="pad_count",value=6},
		{track=62,kind=RUN,level=1,place=3,skill="rings",value=30},
		{track=30,kind=RUN,level=1,place=1,skill="combos",value=7},
	],
	[ # Undertow
		{track=10,kind=RUN,level=0,place=6,skill="pad_count",value=4},
		{track=29,kind=CLOCK,skill="tricks",value=4},
		{track=20,kind=RUN,level=1,place=3,skill="boost_seconds",value=8},
		{track=53,kind=RUN,level=1,place=1,skill="rings",value=45},
	],
	[ # Far Strider
		{track=27,kind=RUN,level=0,place=6,skill="drift_seconds",value=2},
		{track=58,kind=CLOCK,skill="pad_count",value=6},
		{track=44,kind=RUN,level=1,place=3,skill="combos",value=2},
		{track=41,kind=RUN,level=1,place=1,skill="tricks",value=14},
	],
	[ # Pipe Dream
		{track=7,kind=RUN,level=0,place=6,skill="rings",value=22},
		{track=90,kind=CLOCK,skill="combos",value=2},
		{track=93,kind=RUN,level=1,place=3,skill="pad_count",value=9},
		{track=34,kind=RUN,level=2,place=1},
	],
	[ # Forty Below
		{track=2,kind=RUN,level=0,place=6,skill="drift_seconds",value=3},
		{track=12,kind=CLOCK,skill="rings",value=28},
		{track=24,kind=RUN,level=1,place=3,skill="pad_count",value=8},
		{track=5,kind=RUN,level=2,place=2,skill="combos",value=3},
	],
	[ # Sunlance
		{track=1,kind=RUN,level=0,place=6,skill="boost_seconds",value=5},
		{track=23,kind=CLOCK,skill="drift_seconds",value=5},
		{track=48,kind=RUN,level=1,place=3,skill="rings",value=35},
		{track=74,kind=RUN,level=2,place=1},
	],
	[ # Crossdraft
		{track=58,kind=RUN,level=0,place=6,skill="rings",value=23},
		{track=30,kind=CLOCK,skill="combos",value=2},
		{track=86,kind=RUN,level=1,place=3,skill="drift_seconds",value=5},
		{track=92,kind=RUN,level=2,place=2,skill="pad_count",value=12},
	],
	[ # Vector X12
		{track=2,kind=RUN,level=0,place=6,skill="drift_seconds",value=2},
		{track=40,kind=CLOCK,skill="pad_count",value=8},
		{track=22,kind=RUN,level=1,place=3,skill="boost_seconds",value=10},
		{track=70,kind=RUN,level=2,place=1},
	],
	[ # Afterhours
		{track=3,kind=RUN,level=0,place=6,skill="pad_count",value=5},
		{track=37,kind=CLOCK,skill="tricks",value=4},
		{track=57,kind=RUN,level=1,place=3,skill="rings",value=32},
		{track=94,kind=RUN,level=2,place=2,skill="combos",value=3},
	],
	[ # Street Comet
		{track=1,kind=RUN,level=0,place=6,skill="rings",value=18},
		{track=79,kind=CLOCK,skill="boost_seconds",value=8},
		{track=74,kind=RUN,level=1,place=3,skill="pad_count",value=10},
		{track=23,kind=RUN,level=2,place=1},
	],
	[ # Airstrike
		{track=3,kind=RUN,level=0,place=6,skill="drift_seconds",value=3},
		{track=20,kind=CLOCK,skill="rings",value=28},
		{track=92,kind=RUN,level=1,place=3,skill="combos",value=2},
		{track=71,kind=RUN,level=1,place=1,skill="boost_seconds",value=16},
	],
	[ # Wild Colt
		{track=47,kind=RUN,level=0,place=6,skill="boost_seconds",value=6},
		{track=90,kind=CLOCK,skill="drift_seconds",value=5},
		{track=51,kind=RUN,level=1,place=3,skill="tricks",value=5},
		{track=91,kind=RUN,level=1,place=2,skill="rings",value=41},
	],
	[ # Boltfang
		{track=14,kind=RUN,level=0,place=6,skill="rings",value=20},
		{track=86,kind=CLOCK,skill="tricks",value=4},
		{track=62,kind=RUN,level=1,place=3,skill="pad_count",value=9},
		{track=93,kind=RUN,level=1,place=1,skill="combos",value=9},
	],
	[ # Xyron
		{track=8,kind=RUN,level=0,place=6,skill="boost_seconds",value=5},
		{track=41,kind=CLOCK,skill="combos",value=2},
		{track=57,kind=RUN,level=1,place=3,skill="drift_seconds",value=5},
		{track=94,kind=RUN,level=2,place=2,skill="rings",value=35},
	],
	[ # Flashpoint
		{track=91,kind=RUN,level=0,place=6,skill="drift_seconds",value=2},
		{track=58,kind=CLOCK,skill="combos",value=2},
		{track=73,kind=RUN,level=1,place=3,skill="tricks",value=5},
		{track=53,kind=RUN,level=2,place=2,skill="pad_count",value=10},
	],
	[ # Kitehawk
		{track=5,kind=RUN,level=0,place=6,skill="boost_seconds",value=6},
		{track=48,kind=CLOCK,skill="pad_count",value=8},
		{track=64,kind=RUN,level=1,place=3,skill="rings",value=32},
		{track=6,kind=RUN,level=1,place=1,skill="drift_seconds",value=11},
	],
	[ # Starburn
		{track=4,kind=RUN,level=0,place=6,skill="rings",value=22},
		{track=71,kind=CLOCK,skill="drift_seconds",value=4},
		{track=81,kind=RUN,level=1,place=3,skill="pad_count",value=9},
		{track=74,kind=RUN,level=2,place=2,skill="combos",value=3},
	],
	[ # Piston Riot
		{track=91,kind=RUN,level=0,place=6,skill="pad_count",value=4},
		{track=33,kind=CLOCK,skill="tricks",value=4},
		{track=84,kind=RUN,level=1,place=3,skill="boost_seconds",value=10},
		{track=9,kind=RUN,level=2,place=2,skill="combos",value=5},
	],
	[ # Octane Eight
		{track=38,kind=RUN,level=0,place=6,skill="drift_seconds",value=3},
		{track=72,kind=CLOCK,skill="boost_seconds",value=7},
		{track=11,kind=RUN,level=1,place=3,skill="pad_count",value=8},
		{track=4,kind=RUN,level=2,place=2,skill="rings",value=28},
	],
	[ # Kaze RS
		{track=13,kind=RUN,level=0,place=6,skill="boost_seconds",value=5},
		{track=37,kind=CLOCK,skill="pad_count",value=8},
		{track=30,kind=RUN,level=1,place=3,skill="tricks",value=5},
		{track=48,kind=RUN,level=2,place=2,skill="combos",value=6},
	],
	[ # Torchline
		{track=3,kind=RUN,level=0,place=6,skill="rings",value=23},
		{track=81,kind=CLOCK,skill="drift_seconds",value=5},
		{track=29,kind=RUN,level=1,place=3,skill="boost_seconds",value=9},
		{track=41,kind=RUN,level=2,place=2,skill="tricks",value=6},
	],
	[ # Overcrank
		{track=8,kind=RUN,level=0,place=6,skill="pad_count",value=4},
		{track=22,kind=CLOCK,skill="rings",value=25},
		{track=79,kind=RUN,level=1,place=3,skill="combos",value=2},
		{track=84,kind=RUN,level=2,place=2,skill="tricks",value=12},
	],
	[ # Sixteen Red
		{track=1,kind=RUN,level=0,place=6,skill="drift_seconds",value=2},
		{track=37,kind=CLOCK,skill="combos",value=2},
		{track=24,kind=RUN,level=1,place=3,skill="rings",value=32},
		{track=73,kind=RUN,level=2,place=2,skill="boost_seconds",value=10},
	],
	[ # Trickster
		{track=27,kind=RUN,level=0,place=6,skill="rings",value=21},
		{track=34,kind=CLOCK,skill="pad_count",value=7},
		{track=86,kind=RUN,level=1,place=3,skill="drift_seconds",value=5},
		{track=0,kind=RUN,level=1,place=1,skill="combos",value=4},
	],
	[ # Big Bore 460
		{track=10,kind=RUN,level=0,place=6,skill="drift_seconds",value=3},
		{track=2,kind=CLOCK,skill="pad_count",value=5},
		{track=20,kind=RUN,level=1,place=3,skill="combos",value=2},
		{track=62,kind=RUN,level=1,place=1,skill="rings",value=49},
	],
	[ # Dragstrip GT
		{track=47,kind=RUN,level=0,place=6,skill="rings",value=21},
		{track=63,kind=CLOCK,skill="boost_seconds",value=8},
		{track=40,kind=RUN,level=1,place=3,skill="tricks",value=5},
		{track=23,kind=RUN,level=2,place=3,skill="drift_seconds",value=15},
	],
	[ # Mach Rush
		{track=8,kind=RUN,level=0,place=6,skill="pad_count",value=6},
		{track=78,kind=CLOCK,skill="drift_seconds",value=4},
		{track=12,kind=RUN,level=1,place=3,skill="rings",value=35},
		{track=53,kind=RUN,level=2,place=1},
	],
	[ # Vortex V8
		{track=7,kind=RUN,level=0,place=6,skill="boost_seconds",value=5},
		{track=12,kind=CLOCK,skill="tricks",value=4},
		{track=72,kind=RUN,level=1,place=3,skill="drift_seconds",value=5},
		{track=81,kind=RUN,level=2,place=2,skill="pad_count",value=10},
	],
	[ # Daredevil
		{track=0,kind=RUN,level=0,place=6,skill="rings",value=20},
		{track=92,kind=CLOCK,skill="combos",value=2},
		{track=64,kind=RUN,level=1,place=3,skill="boost_seconds",value=8},
		{track=79,kind=RUN,level=1,place=1,skill="drift_seconds",value=12},
	],
	[ # Nightform
		{track=38,kind=RUN,level=0,place=6,skill="pad_count",value=5},
		{track=40,kind=CLOCK,skill="rings",value=28},
		{track=22,kind=RUN,level=1,place=3,skill="tricks",value=5},
		{track=77,kind=RUN,level=2,place=2,skill="drift_seconds",value=6},
	],
	[ # Torque Beat
		{track=3,kind=RUN,level=0,place=6,skill="drift_seconds",value=3},
		{track=78,kind=CLOCK,skill="pad_count",value=7},
		{track=51,kind=RUN,level=1,place=3,skill="combos",value=2},
		{track=70,kind=RUN,level=2,place=2,skill="tricks",value=11},
	],
	[ # Ghost 36
		{track=14,kind=RUN,level=0,place=6,skill="boost_seconds",value=6},
		{track=93,kind=CLOCK,skill="pad_count",value=8},
		{track=9,kind=RUN,level=1,place=3,skill="rings",value=32},
		{track=74,kind=RUN,level=1,place=1,skill="tricks",value=15},
	],
	[ # Jawbreaker
		{track=58,kind=RUN,level=0,place=6,skill="pad_count",value=5},
		{track=29,kind=CLOCK,skill="boost_seconds",value=7},
		{track=33,kind=RUN,level=1,place=3,skill="tricks",value=5},
		{track=90,kind=RUN,level=2,place=3,skill="drift_seconds",value=14},
	],
]


static func tier(prize: int) -> int:
	for i in PATHS.size():
		if prize in PATHS[i]: return i
	return -1


static func school(prize: int) -> bool:
	return TASKS.has(prize) and TASKS[prize].kind==SCHOOL


static func event_for(location: int,kind: int) -> int:
	if kind==SCHOOL:return -1
	for prize in TASKS:
		var job:Dictionary=TASKS[prize]
		if job.kind==kind and job.get("track",job.get("series",-1))==location:return prize
	return -1


# A race on a shared classic is always available via Highway 35. A whole
# series requires that exact series, even if its first course is shared.
static func required_cup(prize: int) -> int:
	var job:Dictionary=TASKS[prize]
	if job.kind==SERIES:return job.series
	if job.kind==SCHOOL or job.track in Cup.CALENDAR:return 0
	return Progress.home(job.track)


static func obtained(cfg: ConfigFile,car: int) -> bool:
	return car in STARTERS or (TASKS.has(car) and bool(cfg.get_value("unlocks","car%d"%car,false)))


static func count(cfg: ConfigFile) -> int:
	var result := 0
	for model in TASKS:
		if obtained(cfg,model): result+=1
	return result


static func reason(cfg: ConfigFile,prize: int) -> String:
	if not TASKS.has(prize):return ""
	var job:Dictionary=TASKS[prize]
	if job.has("driver") and not obtained(cfg,job.driver):
		return Lang.text("Unlock the %s first.")%car_name(job.driver)
	var required:=required_cup(prize)
	if Progress.QUALIFIERS.has(required) and not Progress.new(cfg).can_enter(required):
		return Lang.text("Unlock the %s cup first.")%Cup.NAMES[required]
	return ""


static func venue(prize: int) -> String:
	var job: Dictionary = TASKS[prize]
	if job.kind==SCHOOL:return Lang.text("Driving School")
	if job.kind==SERIES: return Cup.NAMES[job.series]
	return Course.ALL_NAMES[job.track]


static func clock(seconds: float) -> String:
	var s:=roundi(seconds)
	return "%d:%02d min"%[s/60,s%60]


static func number(n: float,seconds: bool) -> String:
	if not seconds or n==floorf(n): return str(int(n))
	var decimal := "%.1f"%n
	return decimal.replace(".",",") if Lang.code=="de" else decimal


# Place only the facts that aren't already fixed by the current screen in
# the instruction. In particular a shared road doesn't require a specific cup.
enum View { FULL, QUICK_GARAGE, ROUTE, DRIVING, DESIGN_GARAGE }


static func action(job:Dictionary) -> String:
	if not job.has("skill"):return ""
	var n:float=job.value
	match job.skill:
		"rings": return Lang.text("collect %d rings")%int(n)
		"drift_seconds": return Lang.text("drift for a total of ")+number(n,true)+" s"
		"pad_count": return Lang.text("hit %d boost pads")%int(n)
		"tricks": return Lang.text("land %d spins")%int(n)
		"combos": return Lang.text("land a combo") if n==1 else Lang.text("land %d combos")%int(n)
		"boost_seconds": return Lang.text("use NitroX for a total of %d s")%int(n)
		"wall_time": return Lang.text("ride a wall for %s s")%number(n,true)
		"ranges": return Lang.text("land a short jump and a long jump")
		"wheels": return Lang.text("activate a fire wheel") if n==1 else Lang.text("activate %d fire wheels")%int(n)
		"perfect_jumps": return Lang.text("earn a Perfect jump rating") if n==1 else Lang.text("earn %d Perfect jump ratings")%int(n)
		"shortcuts": return Lang.text("take a fire wheel shortcut")
		"combo_chain": return Lang.text("land %d combos in a row")%int(n)
		"clean_jumps": return Lang.text("land every jump safely")
	return ""


static func place(rank: int) -> String:
	if rank==6:return Lang.text("Finish line")
	return Lang.text("Victory") if rank==1 else "Top %d"%rank


static func _level(job:Dictionary) -> String:
	return ["",Lang.text(" on Medium or higher"),Lang.text(" on Hard")][job.get("level",0)]


static func car_name(id:int) -> String:
	# The group belongs to the required car, not to the prize.
	return "%s (%s)"%[Fleet.NAMES[id],Fleet.TEAMS[id]]


static func _car(job:Dictionary) -> String:
	return Lang.text(" in the ")+car_name(job.driver) if job.has("driver") else ""


static func _also(job:Dictionary) -> String:
	return Lang.text(" and ")+action(job) if job.has("skill") else ""


static func _road(track:int) -> String:
	return Lang.text(" on the %s track")%Course.ALL_NAMES[track]


static func _race(job:Dictionary,view:View,show_laps:bool) -> String:
	var podium:bool=job.place in [2,3,4,5]
	var car:="" if view==View.DRIVING else _car(job)
	var level:="" if view==View.DRIVING else _level(job)
	var laps:=Lang.text(" over 3 laps") if show_laps else ""
	var road:=_road(job.track) if view in [View.FULL,View.QUICK_GARAGE] else ""
	var mode:=Lang.text(" in a Quick Race") if view==View.FULL else ""
	if job.place==6:
		return Lang.text("Collect %d rings")%job.value+mode+laps+road+"."
	if view==View.QUICK_GARAGE and job.level==2 and car.is_empty():
		var task:=action(job)
		var finish:=Lang.text("finish in the top {place}{level}") if podium else Lang.text("win{level}")
		return task.left(1).to_upper()+task.substr(1)+road+laps+Lang.text(" and ")+finish.format({"place":job.place,"level":level})+"."
	if podium:
		return Lang.text("Finish in the top {place}{mode}{laps}{road}{car}{level}{extra}.").format({
			"place":job.place,"mode":mode,"laps":laps,"road":road,"car":car,"level":level,"extra":_also(job)})
	var race:=Lang.text(" the Quick Race") if view==View.FULL else Lang.text(" the race")
	if view==View.QUICK_GARAGE:race=""
	return Lang.text("Win")+race+laps+road+car+level+_also(job)+"."


static func goal(prize:int,view:=View.FULL,show_laps:=true) -> String:
	var job:Dictionary=TASKS[prize]
	var here:bool=view in [View.ROUTE,View.DRIVING]
	var car:="" if view==View.DRIVING else _car(job)
	var level:="" if view==View.DRIVING else _level(job)
	match job.kind:
		SCHOOL:
			if job.lessons==2:
				return Lang.text("Pass the first 2 lessons.") if here else Lang.text("Pass the first 2 Driving School lessons.")
			return Lang.text("Pass all 5 lessons.") if here else Lang.text("Pass all 5 Driving School lessons.")
		SERIES:
			var cup:="" if here else venue(prize)
			if not here: cup=" "+cup if Lang.code=="de" else cup+" "
			var phrase:=Lang.text("Win the {cup}cup{level}.") if job.place==1 else Lang.text("Finish in the top {place} in the {cup}cup{car}{level}.")
			return phrase.format({"cup":cup,"car":car,"level":level,"place":job.place})
		CLOCK:
			var phrase:=Lang.text("Complete 3 laps{car} in {time} or less{extra}.") if here else Lang.text("Complete the Time Trial on the {road} track{car} in {time} or less{extra}.")
			return phrase.format({"car":car,"road":venue(prize),"time":clock(job.limit),"extra":_also(job)})
	return _race(job,view,show_laps)


static func design_at(model:int, track:int, kind:int) -> int:
	if model<0 or model>=DESIGN_TASKS.size(): return 0
	for i in Designs.EXTRA:
		var job:Dictionary=DESIGN_TASKS[model][i]
		if job.track==track and job.kind==kind:return i+1
	return 0


static func paint_hint(model:int,id:int,view:=View.FULL,show_laps:=true) -> String:
	# The garage already shows the car and team. On the route card the
	# selected car is known too. A standalone guide needs their full names.
	var job:Dictionary=DESIGN_TASKS[model][id-1]
	var here:=view in [View.ROUTE,View.DRIVING]
	var event:=Lang.text("the Time Trial") if job.kind==CLOCK else Lang.text("a Quick Race")
	var where:="" if here else _road(job.track)
	var laps:=Lang.text(" over 3 laps") if show_laps and job.kind==RUN else ""
	var car:=Lang.text(" in the ")+car_name(model) if view==View.FULL else Lang.text(" with this car")
	if here: car=""
	var result:=""
	var verb:=Lang.text("Finish")
	if job.kind==RUN:
		if job.place==1: verb=Lang.text("Win")
		elif job.place<6: result=Lang.text(" in the top %d")%job.place
		if view!=View.DRIVING:result=_level(job)+result
	if view==View.DESIGN_GARAGE:
		return Lang.text("{verb} {event}{laps}{road} with this car{result}{extra}.").format({
			"verb":verb,"event":event,"laps":laps,"road":where,"result":result,"extra":_also(job)})
	return verb+" "+event+laps+where+car+result+_also(job)+"."


static func points(job: Dictionary,driver: RefCounted) -> float:
	if job.skill=="clean_jumps": return maxf(driver.get("failed_landings"),driver.get("missed_jumps"))
	if job.skill=="ranges":
		var flags: int = driver.get("safe_ranges")
		return 2. if flags==3 else (1. if flags else 0.)
	return float(driver.get(job.skill))


static func reached(job: Dictionary,driver: RefCounted) -> bool:
	if not job.has("skill"): return true
	var v := points(job,driver)
	if job.skill=="clean_jumps": return driver.get("safe_ranges")!=0 and v<=job.value
	return v>=job.value


# Show what remains, not the car, track and mode that the player is already
# using. The award checks keep the best chain, the live counter follows a
# broken streak back to zero until that target has actually been met.
static func _remaining(job:Dictionary,driver:RefCounted) -> String:
	if not job.has("skill"):return ""
	if job.skill=="clean_jumps":return Lang.text("land every jump safely")
	if reached(job,driver):return ""
	if job.skill=="ranges":
		match int(driver.get("safe_ranges")):
			1:return Lang.text("land a short jump")
			2:return Lang.text("land a long jump")
		return action(job)
	var done:=points(job,driver)
	if job.skill=="combo_chain":
		done=driver.get("sequence").streak
		if done==0:return action(job)
		if done==job.value-1:return Lang.text("land the next combo")
		return Lang.text("land the next %d combos")%(job.value-done)
	if done<=0.:return action(job)
	var left:float=job.value-done
	var seconds:=number(maxf(.1,ceilf(left*10.-.00001)*.1),true)
	match job.skill:
		"rings":return Lang.text("collect one more ring") if left==1 else Lang.text("collect %d more rings")%left
		"drift_seconds":return Lang.text("drift for another ")+seconds+" s"
		"pad_count":return Lang.text("hit one more boost pad") if left==1 else Lang.text("hit %d more boost pads")%left
		"tricks":return Lang.text("land one more spin") if left==1 else Lang.text("land %d more spins")%left
		"combos":return Lang.text("land one more combo") if left==1 else Lang.text("land %d more combos")%left
		"boost_seconds":return Lang.text("use NitroX for another %s s")%seconds
		"wall_time":return Lang.text("ride a wall for another %s s")%seconds
		"wheels":return Lang.text("activate one more fire wheel")
		"perfect_jumps":return Lang.text("earn one more Perfect jump rating") if left==1 else Lang.text("earn %d more Perfect jump ratings")%left
	return action(job)


static func progress(prize:int,driver:RefCounted,standing:=0) -> String:
	var job:Dictionary=TASKS[prize]
	if job.kind==SERIES:
		if not standing:return goal(prize,View.DRIVING)
		if job.place==1:
			return Lang.text("Hold the cup lead.") if standing==1 else Lang.text("Come back from position %d to win the cup.")%standing
		return Lang.text("Stay in the top %d in the cup.")%job.place if standing<=job.place else Lang.text("Climb from position %d into the top %d in the cup.")%[standing,job.place]
	var target:=""
	if job.kind==CLOCK:
		if job.get("skill","")=="clean_jumps" and points(job,driver)>0.:
			return Lang.text("Try again without missing a landing.")
		target=Lang.text("Finish by %s")%clock(job.limit)
	elif job.place==1:target=Lang.text("Win")
	elif job.place<6:target=Lang.text("Finish in the top %d")%job.place
	var todo:=_remaining(job,driver)
	if todo.is_empty():
		if target==Lang.text("Win"):return Lang.text("Win the race.")
		return Lang.text("Cross the finish line.") if target.is_empty() else target+"."
	if target.is_empty():return todo.left(1).to_upper()+todo.substr(1)+"."
	return target+Lang.text(" and ")+todo+"."


static func matches(prize:int,model:int,level:int,laps:int) -> bool:
	if not TASKS.has(prize) or school(prize):return false
	var job:Dictionary=TASKS[prize]
	return (not job.has("driver") or model==job.driver) and laps==3 and level>=int(job.get("level",0))


static func finished(driver:RefCounted,limit:float=INF) -> bool:
	if driver.get("slot")!=0 or not driver.get("human"): return false
	var time:float=driver.get("finish")
	return is_finite(time) and time>0. and (is_inf(limit) or roundi(time*1000.)<=roundi(limit*1000.))


static func eligible(prize:int,driver:RefCounted,level:int,laps:int,rank:int) -> bool:
	if not matches(prize,driver.get("model"),level,laps):return false
	var job:Dictionary=TASKS[prize]
	if not finished(driver,job.get("limit",INF)):return false
	if job.kind!=CLOCK and (rank<1 or rank>job.place):return false
	return reached(job,driver)


static func paint_ready(model:int,id:int,level:int,laps:int) -> bool:
	if model<0 or model>=DESIGN_TASKS.size() or id<1 or id>Designs.EXTRA:return false
	var job:Dictionary=DESIGN_TASKS[model][id-1]
	return laps==3 and (job.kind==CLOCK or level>=job.level)


static func paint_earned(model:int,id:int,track:int,kind:int,driver:RefCounted,level:int,laps:int) -> bool:
	if not paint_ready(model,id,level,laps) or driver.get("model")!=model:return false
	var job:Dictionary=DESIGN_TASKS[model][id-1]
	if track!=job.track or kind!=job.kind or not driver.get("human"):return false
	var time:float=driver.get("finish")
	if not is_finite(time) or time<=0.:return false
	if kind==RUN:
		var rank:int=driver.get("rank")
		if rank<1 or rank>job.place:return false
	return reached(job,driver)
