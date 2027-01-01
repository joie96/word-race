extends SceneTree
## The chosen difficulty governs computer seats even on a fresh save.
const P = preload("res://core/profile.gd")
const Fleet = preload("res://race/fleet.gd")
const Tour = preload("res://core/world_tour.gd")
const Cup = preload("res://core/cup.gd")
var failures := 0
var grids := 0


func expect(ok: bool, label: String) -> void:
	if ok: return
	if failures<8: push_error(label)
	failures += 1


func check(models: Array) -> void:
	grids += 1
	expect(models.size()==Cup.AWARDS.size(),"full field")
	var used := {}
	for i in models.size():
		var car: int = models[i]
		var mesh: String = Fleet.FILES[car]
		if i<P.players:
			expect(car==P.cars[i] and P.licensed(car),"player choice")
		else:
			expect(car in P.RIVAL_POOLS[P.difficulty],"wrong class")
			expect(not used.has(mesh),"duplicate or shared body "+mesh)
		used[mesh] = true


func _initialize() -> void:
	P.loaded = true
	P.testing = true
	P.records = ConfigFile.new()
	var deck := []
	for pool in P.RIVAL_POOLS: deck.append_array(pool)
	deck.sort()
	expect(deck==range(Fleet.NAMES.size()),"every car in exactly one class")
	for n in range(1,5):
		P.players = n
		for level in 3:
			P.difficulty = level
			P.mode = P.QUICK if n==1 else P.MULTI
			P.test_mode = false
			P.cars = [0,1,16,22]
			P.prepare()
			var locked := false
			var seen := {}
			for id in Tour.ACTIVE:
				P.track = id
				var models := P.starting_grid()
				check(models)
				for car in models.slice(n):
					seen[car] = true
					if not P.licensed(car): locked = true
			expect(locked and seen.size()>6-n,"unearned cars and varied opponents")
			expect(P.records.get_sections().is_empty(),"no new player awards")
			P.test_mode = true
			for car in Fleet.NAMES.size():
				P.cars = [car,(car+1)%37,(car+2)%37,(car+3)%37]
				for id in Tour.ACTIVE:
					P.track = id
					check(P.starting_grid())
			# Shared human choices are legal. Never reuse their body in AI seats.
			P.cars = [35,1,36,25]
			check(P.starting_grid())
			P.mode = P.CUP if n==1 else P.MULTI_CUP
			for series in Cup.NAMES.size():
				P.select_cup(series)
				var cup := P.cup()
				cup.begin(P.cars,P.paints,level)
				var start := P.starting_grid()
				check(start)
				cup.stage = 1
				var row := PackedByteArray([3,5,4,2,1,6])
				cup.placings = row.duplicate()
				var copy := ConfigFile.new()
				cup.write(copy)
				var saved := cup.opponents.duplicate()
				cup.begin(P.cars,P.paints,level)
				expect(copy.get_value(cup.section,"opponents")==saved,"independent grid snapshot")
				expect(copy.get_value(cup.section,"placings")==row,"independent results snapshot")
				cup.read(copy,P.valid_paint)
				# Check the actual saved roster before a deterministic
				# test seed can hide an unintended redraw.
				expect(cup.opponents==saved and cup.placings==row,"restore without redrawing")
				P.prepare()
				expect(start==P.starting_grid(),"same field after cup resume")
				var last := cup.opponents[-1]
				for bad in [-7,999,1,P.RIVAL_POOLS[(level+1)%3][0]]:
					cup.opponents[0] = bad
					check(P.starting_grid())
					expect(cup.opponents[-1]==last,"repair preserves legal seats")
				cup.opponents.fill(last)
				expect(copy.get_value(cup.section,"opponents")==saved,"active grid cannot edit save")
				check(P.starting_grid())
		P.mode = P.TRIAL if n==1 else P.MULTI_TRIAL
		expect(P.starting_grid().size()==n,"no computer drivers in time trial")
	P.players = 1
	P.mode = P.SCHOOL
	expect(P.starting_grid().size()==1,"no rivals at school")
	print("Rival fields ",grids,", 37 cars, ",Tour.ACTIVE.size()," tracks, ",failures," failures")
	quit(int(failures>0))
