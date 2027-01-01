extends RefCounted
## A snapshot of actual access before a finish. All writes still happen
## in Profile/Cup. Reading the difference after the last write also catches
## two certificates at once, cup titles, and a design plus a car.
const Profile=preload("res://core/profile.gd")
const Unlocks=Profile.Unlocks
const CAR:="car"
const CUP:="cup"
const PAINT:="paint"
var cups:Profile.TourProgress
var locked:Array[int]=[]
var paint_masks:PackedByteArray=[]


func _init() -> void:
	cups=Profile.tour_progress()
	for model in Unlocks.TASKS:
		if not Profile.licensed(model):locked.append(model)
	for model in Profile.Fleet.NAMES.size():
		paint_masks.append(Profile.paint_mask(model))


func changes() -> Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for id in locked:
		if Profile.licensed(id):result.append({kind=CAR,id=id})
	var after:=Profile.tour_progress()
	for series in Profile.TourProgress.QUALIFIERS:
		if not cups.can_enter(series) and after.can_enter(series):
			result.append({kind=CUP,id=series})
	for model in paint_masks.size():
		var new_bits:=Profile.paint_mask(model) & ~paint_masks[model]
		if not new_bits:continue
		for i in Profile.Designs.EXTRA:
			if new_bits & (1<<i):result.append({kind=PAINT,id=i+1,model=model})
	return result
