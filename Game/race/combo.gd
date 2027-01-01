extends RefCounted
## Each token describes a completed physical rotation. X and Y are
## successive turns. A zero second token means one full rotation.
const Lang = preload("res://i18n/language.gd")
const Air = preload("res://race/freeflight.gd")
const LEFT := -1
const RIGHT := 1
const FORWARD := -2
const BACK := 2
const FRONT_LEFT := -3
const FRONT_RIGHT := 3
const BACK_LEFT := -4
const BACK_RIGHT := 4
const SINGLE := 16
const TARGET := 3
const BONUS_SECONDS := 25.
const SERIES := [
	Vector2i(FORWARD,LEFT),Vector2i(RIGHT,BACK),Vector2i(BACK,RIGHT),Vector2i(LEFT,FORWARD),
	Vector2i(FORWARD,RIGHT),Vector2i(RIGHT,FORWARD),Vector2i(LEFT,BACK),Vector2i(BACK,LEFT),
	Vector2i(LEFT,LEFT),Vector2i(FORWARD,FORWARD),Vector2i(RIGHT,RIGHT),Vector2i(BACK,BACK),
	Vector2i(FRONT_LEFT,FRONT_RIGHT),Vector2i(BACK_RIGHT,BACK_LEFT),
	Vector2i(FRONT_RIGHT,BACK_RIGHT),Vector2i(BACK_LEFT,FRONT_LEFT),
	Vector2i(FRONT_LEFT,0),Vector2i(RIGHT,0),Vector2i(FORWARD,0),Vector2i(BACK_RIGHT,0),
	Vector2i(FRONT_RIGHT,0),Vector2i(LEFT,0),Vector2i(BACK,0),Vector2i(BACK_LEFT,0)]
const LABELS := {
	LEFT:"LEFT",RIGHT:"RIGHT",FORWARD:"FORWARD",BACK:"BACKWARD",
	FRONT_LEFT:"FORWARD LEFT",FRONT_RIGHT:"FORWARD RIGHT",BACK_LEFT:"BACK LEFT",BACK_RIGHT:"BACK RIGHT"
}
enum { MISSED, HARD, CLOSE, GOOD, PERFECT }
# Quality of the current attempt. The physical landing is rated separately.
const GRADES := ["MISSED","CLOSE","OKAY","GOOD","PERFECT"]
const RESULT_SECONDS := 2.67
var pattern: Vector2i = SERIES[0]
var active := -1
var entered := 0
var completed := 0
var streak := 0
var best_steps := 0
var retried := false
var error := 0.
var hit := 0.
var used := 0
var last := -1
var result_time := 0.
var result_pattern := Vector2i.ZERO
var result_steps := 0
var grade := -1
var landing := -1
var gained := 0.
var earned := 0
var qualified := false
var turns := 0
var tier := 0
var full := false


func start(index: int,sector: int,slot: int,school := false,double := true) -> void:
	var seed_index := index-1+sector*3+slot*7
	var single := not double
	var first := SINGLE if single else 0
	var size := SERIES.size()-SINGLE if single else SINGLE
	var order := first+posmod(seed_index*5,size)
	if school:
		order = SINGLE
	else:
		while used & (1<<order) or order==last:
			order = first+(order-first+1)%size
	pattern = SERIES[order]
	active = order
	entered = 0
	best_steps = 0
	retried = false
	hit = 0.
	error = 0.


static func caption(turn: int,amount := 1,brief := false) -> String:
	var name: String = LABELS[turn]
	if brief and turn==FORWARD: name="FWD"
	if brief and turn==BACK: name="BACK"
	return "%d× %s"%[amount,Lang.text(name)]


func repeated() -> bool:
	return pattern.x==pattern.y


func result_count() -> int:
	return 2 if result_pattern.y else 1


func result_task() -> String:
	# Keep the previous landing visible even if the next ramp is close.
	var pair := result_pattern
	if not pair.y: return caption(pair.x)
	if pair.x==pair.y: return caption(pair.x,2)
	return caption(pair.x,1,true)+"  ›  "+caption(pair.y,1,true)


func result_detail() -> String:
	if qualified: return "COMPLETE"
	if result_steps<result_count():
		if result_steps==0 and result_count()==2: return "COMBO INCOMPLETE"
		return caption(result_pattern[result_steps],1,true)+Lang.text(" MISSING")
	return "MISSED LANDING" if grade==MISSED else "LAND MORE CLEANLY"


func count() -> int:
	return 2 if pattern.y else 1


func ready() -> bool:
	return active>=0 and entered==count()


func expected() -> int:
	return 0 if active<0 or ready() else pattern[entered]


func cells() -> int:
	var v := used
	var n := 0
	while v>0:
		v &= v-1
		n+=1
	return n


func tick(dt: float) -> void:
	error = maxf(0.,error-dt)
	hit = maxf(0.,hit-dt)
	result_time = maxf(0.,result_time-dt)


# A wrong turn cannot stand in for the requested one. A player with
# time in hand may restart a sequence or add a free trick afterwards.
func record(turn: int) -> bool:
	if not turn or active<0 or ready(): return false
	if turn==pattern[entered]:
		entered+=1
		best_steps = maxi(best_steps,entered)
		hit = .235
		error = 0.
		return true
	retried = true
	entered = int(turn==pattern.x)
	best_steps = maxi(best_steps,entered)
	hit = 0.
	error = .29
	return false


static func assess(air: Air) -> int:
	if air.out: return MISSED
	if not air.safe: return HARD
	# Residual spin loads the first tyre. Grade contact before the
	# springs bring the car upright and the rear tyres straighten it.
	var severity := maxf(air.impact_angle,absf(air.skid_angle)*.76)
	severity += smoothstep(2.4,8.,air.omega.length())*.148
	if severity<=.253: return PERFECT
	if severity<=.498: return GOOD
	return CLOSE


# A partial pair can score well, but cannot fill a combo cell. Extra
# spins are free tricks. The history of previous jumps never affects this grade.
func jump_grade(air: Air,complete: bool) -> int:
	if air.out or turns==0 or air.impact_angle>=1.12 or absf(air.skid_angle)>=1.34:
		return MISSED
	if complete:
		if landing<=CLOSE: return CLOSE
		return mini(landing,GOOD) if retried else landing
	if result_steps>0:
		if landing==PERFECT: return GOOD
		if landing==GOOD: return CLOSE
	return HARD


func land(air: Air,tricks: int,mixed: bool,tank: float,capacity := 100.) -> float:
	# Consume the request once. A second contact with the same deck must
	# neither pay twice nor overwrite the result of the actual touchdown.
	if active<0: return 0.
	landing = assess(air)
	turns = tricks
	result_pattern = pattern
	result_steps = mini(best_steps,turns)
	var complete := ready() and turns>=count()
	grade = jump_grade(air,complete)
	# One decision for NX, landing goals, streak and the three rings.
	# A well-landed partial pair may still be rated GOOD for execution.
	qualified = complete and grade>=GOOD
	earned = 0
	if qualified:
		streak += 1
		completed += 1
		used |= 1<<active
		var base := 17*turns+11+6*int(turns>1 and mixed)
		earned = roundi(base*(1. if grade==PERFECT else .85))
	else:
		streak = 0
	tier = cells()
	last = active
	active = -1
	entered = 0
	gained = clampf(capacity-tank,0.,earned)
	full = earned>gained+.001
	result_time = RESULT_SECONDS
	return gained


func redeem() -> bool:
	if cells()<TARGET: return false
	used = 0
	return true
