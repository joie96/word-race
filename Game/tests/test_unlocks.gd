extends SceneTree
## Exercise the same result and input paths used after a race. Photo
## capture uses an explicit output directory in the isolated user profile.
const Race=preload("res://race/race.gd")
const Profile=preload("res://core/profile.gd")
const Prizes=preload("res://core/prizes.gd")
const League=Profile.Unlocks
const Board=preload("res://ui/board.gd")
var failures:=0
var checks:=0
var photos:=false


func _initialize() -> void:
	photos=OS.get_cmdline_user_args().has("--photos") and DisplayServer.get_name()!="headless"
	Profile.testing=true
	Profile.loaded=true
	Profile.settings.quality=2 if photos else 0
	run.call_deferred()


func expect(ok:bool,message:String) -> void:
	checks+=1
	if ok:return
	if failures<12:push_error(message)
	failures+=1


func photo(label:String,board:Board) -> void:
	if not photos:return
	for i in 12:await process_frame
	if board.reveal:
		board.reveal.age=1.2
		board.reveal.queue_redraw()
	for i in 4:await process_frame
	await RenderingServer.frame_post_draw
	var filename:=ProjectSettings.globalize_path("user://"+label+".jpg")
	expect(root.get_texture().get_image().save_jpg(filename,.985)==OK,"save "+label)
	print(filename)


func enter() -> void:
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=KEY_ENTER
		key.pressed=down
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		await process_frame


func click_next(board:Board) -> void:
	# Hit-test the actual button. The rotating car and the cup artwork
	# must never intercept mouse input, even after keyboard navigation.
	await process_frame
	var location:Vector2=board.buttons[0].get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new()
	motion.position=location
	motion.relative=Vector2(12.,8.)
	root.push_input(motion,true)
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.position=location
		root.push_input(event,true)
		await process_frame


func start() -> Race:
	Profile.mode=Profile.QUICK
	Profile.track=19
	Profile.difficulty=0
	Profile.settings.laps=3
	Profile.cars[0]=16
	var scene:=preload("res://race/race.tscn").instantiate() as Race
	root.add_child(scene)
	scene.input_enabled=false
	scene.set_physics_process(false)
	scene.skip_intro()
	scene.countdown=-2.
	for i in 4:scene._physics_process(1./120.)
	for d in scene.drivers:
		d.finish=284.6+float(d.slot)*.84
		d.best_lap=92.38+float(d.slot)*.41
	scene._rank()
	return scene


func reveal(board:Board,kind:String,id:int,number:int) -> void:
	expect(board.next_prize==number and board.reveal!=null,"one step per action")
	if not board.reveal:return
	var view:=board.reveal
	expect(view.kind==kind and view.id==id and view.visible,"correct reveal "+kind)
	expect(board.buttons[0].accessibility_description.contains(view.name_text),"screen reader names prize")
	expect(board.buttons[0].has_focus(),"reward keeps controller focus")
	expect(board.group.position.y+board.group.size.y<board.size.y-50.,"room below buttons")
	if photos:
		expect(view.artwork!=null and (view.kind==Prizes.CUP or view.studio.selected==(id if kind==Prizes.CAR else board.prizes[number-1].model)),"correct 3D model or cover")


func run() -> void:
	if photos and "--windowed-test" in OS.get_cmdline_user_args():
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(1920,1080) if "--hd" in OS.get_cmdline_user_args() else Vector2i(1280,720)
		if "--compact" in OS.get_cmdline_user_args():root.size=Vector2i(1024,768)
		await process_frame
	for car in [32,3,6]:Profile.records.set_value("unlocks","car%d"%car,true)
	for id in [1,2]:Profile.TourProgress.stamp(Profile.records,id,5)
	var race:=start()
	var board:=race.overlay
	race.drivers[0].wall_time=1.21
	expect(not board.visible and not Profile.licensed(25),"no grant during the race")
	race._result()
	var earned:Array[Dictionary]=[{kind="car",id=25},{kind="cup",id=2},{kind="cup",id=6}]
	expect(board.prizes==earned and Profile.earned(25),"a car and two cups from one finish")
	expect(board.visible and not board.reveal and board.buttons.size()==1 and board.buttons[0].text=="CONTINUE","read results first")
	race._result()
	expect(board.prizes==earned,"no duplicate result")
	for i in 6:await process_frame
	await photo("auswertung",board)
	await enter()
	reveal(board,"car",25,1)
	await photo("unlocked-car",board)
	await click_next(board)
	reveal(board,"cup",2,2)
	expect(board.reveal.have==4,"no spoiler in cup counter")
	await photo("unlocked-cup",board)
	await enter()
	reveal(board,"cup",6,3)
	expect(board.reveal.have==5,"second cup advances counter")
	expect(board.buttons.size()==3 and board.buttons[0].text=="RESTART" and not board.advance(),"restore quick race actions on the final prize")
	race.queue_free()
	await process_frame
	race=start()
	race.drivers[0].wall_time=2.
	race._result()
	expect(Profile.earned(25) and race.overlay.prizes.is_empty() and race.overlay.buttons.size()==3 and not race.overlay.reveal,"no repetition when replaying")
	race.queue_free()
	await process_frame

	# A single quick race can pay a car and a paint on the same finish.
	Profile.cars[0]=1
	var before:=Prizes.new()
	Profile.track=0
	Profile.difficulty=1
	var d:=preload("res://race/driver.gd").new(preload("res://race/course.gd").new(0),0,1,true,true)
	d.finish=148.
	d.rank=1
	d.pad_count=3
	d.boost_seconds=6.
	expect(Profile.award_paint(d) and Profile.result_task(d,1)==4,"both targets in the same race")
	var final_rewards:=before.changes()
	expect(final_rewards==[{kind="car",id=4},{kind="paint",id=1,model=1}],"specific design and car are distinct")
	board=Board.new()
	root.add_child(board)
	board.show_board("FINISH","",[{}],["Restart","Select Track","Back to Menu"],final_rewards)
	expect(board.advance() and board.advance(),"skip the car deliberately")
	await process_frame
	reveal(board,"paint",1,2)
	await photo("unlocked-design",board)
	board.show_board("PAUSED","",[],["Continue"])
	expect(not board.reveal and board.prizes.is_empty() and not board.advance(),"no old prize left on another board")
	for kind in [Prizes.CAR,Prizes.CUP,Prizes.PAINT]:
		var ids:Array=League.TASKS.keys() if kind==Prizes.CAR else (Profile.TourProgress.QUALIFIERS.keys() if kind==Prizes.CUP else range(148))
		for index in ids:
			var id:int=1+index%4 if kind==Prizes.PAINT else index
			var reward:Array[Dictionary]=[{kind=kind,id=id}]
			if kind==Prizes.PAINT:reward[0]["model"]=int(index/4)
			board.show_board("FINISH","",[],["Restart","Select Track","Back to Menu"],reward)
			expect(not board.reveal and board.advance() and not board.advance(),"exactly one reveal "+str(id))
			await process_frame
			reveal(board,kind,id,1)
			if kind==Prizes.PAINT:
				expect(board.reveal.name_text==Profile.Designs.title(reward[0].model,id) and board.reveal.total==4,"right vehicle and design count")
			expect(not board.reveal.name_text.is_empty() and not board.reveal.detail.is_empty(),"reward text")
	board.queue_free()
	await process_frame
	await process_frame
	print("REWARD BOARDS 186 single, multi, paint, retry, ",checks," checks, ",failures," failures")
	quit(int(failures!=0))
