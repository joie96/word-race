extends SceneTree
## A runner can win the event, the cup, neither or both. Position changes
## are measured from the preceding total, including the previous tiebreak.
const P = preload("res://core/profile.gd")
const Race = preload("res://race/race.gd")
const Board = preload("res://ui/board.gd")
const Seating = preload("res://race/seating.gd")
const FIRST := [1,2,3,4,0,5]
const SECOND := [2,0,1,4,5,3]
const THIRD := [0,5,4,1,3,2]
const EARLIER := [FIRST,SECOND,THIRD,[0,3,2,4,1,5],[2,1,0,3,5,4],[0,2,4,1,5,3]]
var checks:=0
var failures:=0
var pictures:=""


func _initialize() -> void:
	P.loaded=true
	P.testing=true
	var args:=OS.get_cmdline_user_args()
	if "--photos" in args:pictures=args[args.find("--photos")+1]
	run.call_deferred()


func expect(ok:bool,what:String) -> void:
	checks+=1
	if ok:return
	if failures<18:push_error(what)
	failures+=1


func sample(ids:Array) -> Array:
	return ids.map(func(s):return {"slot":s})


func rankings() -> void:
	var cup:=P.Cup.new(1,1)
	var old:=cup.award(sample(FIRST))
	expect(old.changes.is_empty() and old.places==PackedInt32Array([5,1,2,3,4,6]),"first heat has no false movements")
	var prior:=cup.award(sample(SECOND))
	expect(prior.points==[9,15,17,6,6,3],"points in seat order")
	expect(prior.places==PackedInt32Array([3,2,1,5,4,6]),"previous tie broken by latest race")
	expect(prior.changes==PackedInt32Array([2,-1,1,-2,0,0]),"gains and losses")
	var cfg:=ConfigFile.new()
	cup.write(cfg)
	var resumed:=P.Cup.new(1,1)
	resumed.read(cfg,P.valid_paint)
	var result:=resumed.award(sample(THIRD))
	expect(result.points==[19,18,18,8,11,10],"totals after resuming")
	expect(result.places==PackedInt32Array([1,2,3,6,4,5]),"new tie broken by latest race")
	expect(result.changes==PackedInt32Array([2,0,-2,-1,0,1]),"uses previous standings after resuming")
	expect(old.points==[2,10,7,5,3,1] and prior.points==[9,15,17,6,6,3],"snapshots are independent")
	cfg.set_value(cup.section,"placings",PackedByteArray())
	resumed.read(cfg,P.valid_paint)
	var missing:=resumed.award(sample(THIRD))
	expect(missing.changes.is_empty() and missing.places==result.places,"never invent previous results")
	# Every ordering of the first five versus the sixth, including changes
	# of five places. Reuse the production save format after each first heat.
	var moves:={}
	for a in 6:
		for b in 6:
			var start:=[1,2,3,4,5]
			start.insert(a,0)
			var end:=[5,4,3,2,1]
			end.insert(b,0)
			cup.begin([0],[0],1)
			cup.award(sample(start))
			cup.write(cfg)
			resumed.read(cfg,P.valid_paint)
			var check:=resumed.award(sample(end))
			var sum:=0
			for i in 6:
				var rank:=1
				for j in 6:
					if check.points[j]>check.points[i] or (check.points[j]==check.points[i] and end.find(j)<end.find(i)):
						rank+=1
				var delta:=start.find(i)+1-rank
				expect(check.places[i]==rank and check.changes[i]==delta,"tie, up, down or steady")
				moves[delta]=true
				sum+=check.changes[i]
			expect(sum==0,"net change across the grid is zero")
	# After six rotating wins all drivers have the same score. Reversing
	# the final order now allows the old leader to fall all five places.
	cup.begin([0],[0],1)
	for i in 6:
		var cycle:=range(6)
		for j in 5-i:cycle.push_back(cycle.pop_front())
		cup.award(sample(cycle))
	var finale:=cup.award(sample([5,4,3,2,1,0]))
	expect(finale.changes==PackedInt32Array([-5,-3,-1,1,3,5]),"final swings")
	for move in finale.changes:moves[move]=true
	cup.finish(cfg,5,6)
	expect(finale.points[0]==29 and finale.points[5]==38 and cup.stage==0,"points survive live reset")
	expect(moves.size()==11,"all shifts between minus and plus five")


func key(code:Key) -> void:
	for down in [true,false]:
		var k:=InputEventKey.new()
		k.keycode=code
		k.pressed=down
		root.push_input(k,true)


func pad(code:JoyButton,device:int) -> void:
	for down in [true,false]:
		var b:=InputEventJoypadButton.new()
		b.button_index=code
		b.device=device
		b.pressed=down
		root.push_input(b,true)


func click(b:Button,button:MouseButton) -> void:
	await process_frame
	await process_frame
	var position:=b.get_global_rect().get_center()
	for down in [true,false]:
		var m:=InputEventMouseButton.new()
		m.button_index=button
		m.pressed=down
		m.position=position
		m.global_position=position
		root.push_input(m,true)


func photo(name:String) -> void:
	if not pictures:return
	for i in 9:await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	expect(img.save_jpg(pictures.path_join(name+".jpg"),.973)==OK,"save "+name)


func roundtrip(series:int,count:int,completed:int,positions:Array,slug:String) -> void:
	P.restore_progress(ConfigFile.new())
	P.test_mode=true
	P.mode=P.CUP if count==1 else P.MULTI_CUP
	P.players=count
	P.select_cup(series)
	P.cars=[1,3,16,24]
	P.paints=[4,2,3,1]
	Seating.clear()
	if count>1:
		Seating.begin(7,[7,3,4,5])
		for i in range(1,count):expect(Seating.join(i+2),"seat ready")
	P.difficulty=1
	P.start_cup()
	var cup:=P.cup()
	for i in completed:cup.award(sample(EARLIER[i%EARLIER.size()]))
	var course:=cup.track_id()
	var race:=preload("res://race/race.tscn").instantiate() as Race
	root.add_child(race)
	race.input_enabled=false
	race.set_physics_process(false)
	if race.intro:expect(not race.intro.tasks.opened,"clean cup intro")
	expect(race.huds[0].prize<0,"no cup prize on screen")
	race.skip_intro()
	race.countdown=-2.
	for i in 6:
		race._physics_process(1./120.)
		await process_frame
	for i in 6:
		var d=race.drivers[positions[i]]
		d.finish=[164.897,165.582,167.158,168.962,170.493,172.679][i]
		d.best_lap=[52.118,51.984,54.389,53.113,54.716,55.291][i]
		d.rings=57-i*4
		d.tricks=9-i
	if not completed:
		var d=race.drivers[positions.back()]
		d.finish=0.
		d.distance=race.course.length_m*3.-417.
	race._rank()
	race._result()
	var b:=race.overlay
	var pages:=b.cup_pages
	var done:=completed+1==cup.length
	expect(b.visible and pages!=null and not pages.overall and not b.ceremony,"heat before standings")
	expect(b.buttons.size()==1 and b.board==race.order and b.totals.is_empty(),"race order, no aggregate spoiler")
	expect(b.board.map(func(d):return d.slot)==positions,"independent heat order")
	expect(b.summary==P.Course.ALL_NAMES[course] and b.title=="RACE RESULTS","actual course on final heat")
	expect(pages.event.changes.is_empty()==(completed==0),"no trends on first heat")
	if not completed:expect(pages.time_text(pages.heat.back())=="417 m left","unclassified distance")
	if pictures:expect(pages.present!=null and (done or pages.upcoming!=null),"correct course photos loaded")
	var points:=pages.event.points.duplicate()
	var recorded:=cup.placings.duplicate()
	await photo(slug+"-heat")
	if count>1:
		pad(JOY_BUTTON_A,3)
		expect(not pages.overall,"guest cannot skip a result")
		pad(JOY_BUTTON_A,7)
	else:key(KEY_ENTER)
	expect(pages.overall and not b.reveal and b.ceremony.is_empty()!=done,"cup table second")
	expect(b.totals==points and b.board==pages.table and b.board.size()==6,"complete standings")
	expect(b.buttons.size()==2 and b.buttons[0].text==("REPLAY CUP" if done else "NEXT RACE"),"normal actions only on second page")
	expect(pages.description().contains("points"),"screen reader describes total")
	for i in b.board.size():
		var d=b.board[i]
		expect(d.rank==positions.find(d.slot)+1 and pages.event.places[d.slot]==i+1,"keeps both ranks")
	if completed==2:
		expect(pages.event.changes==PackedInt32Array([2,0,-2,-1,0,1]),"real race trends by seat")
	await photo(slug+"-table")
	if count>1:
		pad(JOY_BUTTON_B,3)
		expect(pages.overall,"guest cannot exit the ranking")
		pad(JOY_BUTTON_B,7)
	else:key(KEY_ESCAPE)
	expect(not pages.overall and not race.changing_scene and b.board==race.order,"review without leaving")
	await click(b.buttons[0],MOUSE_BUTTON_LEFT)
	expect(pages.overall,"mouse opens cup table")
	await click(b.buttons[0],MOUSE_BUTTON_RIGHT)
	expect(not pages.overall,"right click reviews heat")
	b.buttons[0].pressed.emit()
	race._result()
	expect(not b.advance() and b.totals==points and recorded==cup.placings,"no duplicate points or prizes")
	expect(cup.stage==(0 if done else completed+1),"single stage advance")
	race.queue_free()
	await process_frame


func fastest_tie() -> void:
	var cup:=P.Cup.new(4,1)
	var rows:=[]
	for i in 6:
		rows.append({slot=i,label="DRIVER %d"%(i+1),human=i<4,finish=166.+i,best_lap=51.143+i*.00006})
	var data:=cup.award(rows)
	var pages:=Board.CupPages.new(data,rows,"CUP STANDINGS","",{})
	expect(pages.fastest_label()=="6 DRIVERS","readable fastest time in a six-way tie")
	expect(pages.description().contains("P1, P2, P3, P4, DRIVER 5, DRIVER 6"),"all tied drivers announced")
	for i in range(2,6):rows[i].best_lap+=.002
	pages=Board.CupPages.new(data,rows,"CUP STANDINGS","",{})
	expect(pages.fastest_label()=="P1  /  P2","short player names fit next to time")


func run() -> void:
	P.settings.quality=2 if pictures else 0
	if pictures:
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(1920,1080)
	rankings()
	fastest_tie()
	await roundtrip(0,1,0,FIRST,"first")
	await roundtrip(1,1,2,THIRD,"single")
	await roundtrip(3,4,2,THIRD,"family")
	await roundtrip(1,1,6,[2,1,3,0,5,4],"final")
	await roundtrip(0,4,14,[2,1,3,0,5,4],"classic")
	Seating.clear()
	P.test_mode=false
	print("Cup pages, tie breaks, save/load, review, controls: ",checks," checks, ",failures," failures")
	quit(int(failures>0))
