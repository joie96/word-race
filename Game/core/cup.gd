extends RefCounted
## Each grid size has a separate championship. Persist the drivers by seat
## and the AI by model, never by OS controller identifier.
const Fleet = preload("res://race/fleet.gd")
const Tour = preload("res://core/world_tour.gd")
const NAMES := Tour.CUPS
const CALENDAR := Tour.CLASSIC
const AWARDS := [10,7,5,3,2,1]
var series: int
var humans: int
var section: String
var points := [0,0,0,0,0,0]
# One row per completed event in seat order.
var placings := PackedByteArray()
var cars := [0,1,16,22]
var opponents := PackedInt32Array()
var paints := [0,0,0,0]
var difficulty := 0
var stage := 0
var length := CALENDAR.size()


func _init(count: int,championship := 0) -> void:
	series = championship
	length = full_length()
	humans = count
	section = "cup" if count==1 else "local_cup%d"%count
	if series: section += "_"+Tour.CODES[series-1]


func full_length() -> int:
	return Tour.COUNT if series else CALENDAR.size()


func event(index: int) -> int:
	return Tour.ACTIVE[(series-1)*Tour.COUNT+index] if series else CALENDAR[index]


func score_key(level: int) -> String:
	return "%s%d_%d"%["classic" if not series else "tour_%d_"%series,humans,level]


func begin(models: Array,colors: Array,level: int) -> void:
	stage = 0
	points.fill(0)
	placings.clear()
	opponents.clear()
	difficulty = level
	length = full_length()
	for i in humans:
		cars[i] = models[i]
		paints[i] = colors[i]


func name_text() -> String:
	return NAMES[series]


func track_id() -> int:
	return event(stage)


# Everything displayed after the finish is a snapshot. It also survives
# finish(), which resets the live cup before the first result is drawn.
class RoundResult:
	var series:int
	var stage:int
	var length:int
	var track:int
	var next_track:=-1
	var points:Array
	var places:PackedInt32Array
	var changes:PackedInt32Array


# One-based overall position by seat. On equal points, the better finisher
# in the most recent event wins the tie. Only recorded results count, so
# the exact same order is restored after leaving and resuming a cup.
func rankings() -> PackedInt32Array:
	var start:=(stage-1)*AWARDS.size()
	if start<0 or placings.size()<start+AWARDS.size() or not placings[start]:
		return PackedInt32Array()
	var seats:=range(AWARDS.size())
	seats.sort_custom(func(a:int,b:int)->bool:
		if points[a]==points[b]:return placings[start+a]<placings[start+b]
		return points[a]>points[b])
	var ranks:=PackedInt32Array()
	ranks.resize(seats.size())
	for i in seats.size():ranks[seats[i]]=i+1
	return ranks


func award(finish_order: Array) -> RoundResult:
	var previous:=rankings()
	var result:=RoundResult.new()
	result.series=series
	result.length=length
	result.track=track_id()
	placings.resize((stage+1)*AWARDS.size())
	for i in finish_order.size():
		var seat: int = finish_order[i].slot
		points[seat]+=AWARDS[i]
		placings[stage*AWARDS.size()+seat]=i+1
	stage+=1
	result.stage=stage
	if stage<length:result.next_track=track_id()
	result.points=points.duplicate()
	result.places=rankings()
	if not previous.is_empty():
		for seat in previous.size():
			result.changes.append(previous[seat]-result.places[seat])
	return result


func best(records: ConfigFile,level: int) -> int:
	var key := score_key(level)
	return int(records.get_value("series",key,0))


func medal(records: ConfigFile,level := -1) -> int:
	# Best podium by grid size. Never guess a rank from a points record.
	var result := 0
	for d in 3:
		if level>=0 and d!=level: continue
		var key := score_key(d)
		if records.get_value("series",key+"_won",false): return 1
		var rank := int(records.get_value("series",key+"_rank",0))
		if rank in [1,2,3] and (not result or result>rank): result=rank
	return result


func finish(records: ConfigFile,winner: int,local_rank := 0) -> void:
	if length==full_length() and stage==length:
		var key := score_key(difficulty)
		var score: int = points.slice(0,humans).max()
		records.set_value("series",key,maxi(best(records,difficulty),score))
		var rank := 1 if winner<humans else local_rank
		if rank==1: records.set_value("series",key+"_won",true)
		if rank in [1,2,3,4,5,6]:
			var previous:=int(records.get_value("series",key+"_rank",7))
			records.set_value("series",key+"_rank",mini(previous,rank) if previous in [1,2,3,4,5,6] else rank)
	length = full_length()
	stage = 0
	points.fill(0)
	placings.clear()


func read(records: ConfigFile,valid_paint: Callable) -> void:
	difficulty = clampi(int(records.get_value(section,"difficulty",0)),0,2)
	stage = int(records.get_value(section,"stage",0))
	length = full_length()
	stage = clampi(stage,0,length-1)
	var rows: Variant=records.get_value(section,"placings",PackedByteArray())
	placings=PackedByteArray()
	placings.resize(stage*AWARDS.size())
	if rows is PackedByteArray and rows.size()==placings.size():
		for i in stage:
			var row: PackedByteArray=rows.slice(i*AWARDS.size(),(i+1)*AWARDS.size())
			row.sort()
			if row==PackedByteArray([1,2,3,4,5,6]):
				for j in AWARDS.size(): placings[i*AWARDS.size()+j]=rows[i*AWARDS.size()+j]
	var saved_grid: Variant = records.get_value(section,"opponents",PackedInt32Array())
	opponents = saved_grid.duplicate() if saved_grid is PackedInt32Array and saved_grid.size()==AWARDS.size()-humans else PackedInt32Array()
	for i in humans:
		var suffix := "" if i==0 else str(i)
		cars[i] = clampi(int(records.get_value(section,"car"+suffix,i)),0,Fleet.NAMES.size()-1)
		var paint := int(records.get_value(section,"paint"+suffix,0))
		paints[i] = valid_paint.call(cars[i],paint)
	for i in AWARDS.size():
		points[i] = clampi(int(records.get_value(section,"points%d"%i,0)),0,length*10) if stage else 0


func write(records: ConfigFile) -> void:
	if series and stage==0 and not records.has_section(section): return
	records.set_value(section,"length",length)
	# ConfigFile retains packed arrays by reference. Starting a new
	# event or switching profiles must leave this snapshot intact.
	records.set_value(section,"opponents",opponents.duplicate())
	records.set_value(section,"stage",stage)
	records.set_value(section,"placings",placings.duplicate())
	records.set_value(section,"difficulty",difficulty)
	for i in humans:
		var suffix := "" if i==0 else str(i)
		records.set_value(section,"car"+suffix,cars[i])
		records.set_value(section,"paint"+suffix,paints[i])
	for i in AWARDS.size(): records.set_value(section,"points%d"%i,points[i])
