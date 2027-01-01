extends SceneTree
## Carry four independent designs on the same chassis through the real menu,
## race and restored cup. Also check a two-seat time trial and a stale choice.
const P = preload("res://core/profile.gd")
const Race = preload("res://race/race.gd")
const Menu = preload("res://menu/menu.gd")
const Seating = preload("res://race/seating.gd")
const PLAN := [-1,7,2,5]
const SELECTED := [0,2,3,4]
var checks := 0
var failures := 0


func _initialize() -> void:
	P.loaded = true
	P.testing = true
	P.settings.quality = 0 if DisplayServer.get_name()=="headless" else 2
	run.call_deferred()


func expect(ok:bool,label:String) -> void:
	checks+=1
	if ok:return
	if failures<12:push_error(label)
	failures+=1


func input_for(seat:int,confirm:=false) -> void:
	for down in [true,false]:
		if seat==0:
			var key:=InputEventKey.new()
			key.keycode=KEY_ENTER if confirm else KEY_RIGHT
			key.pressed=down
			root.push_input(key,true)
		else:
			var pad:=InputEventJoypadButton.new()
			pad.device=PLAN[seat]
			pad.button_index=JOY_BUTTON_A if confirm else JOY_BUTTON_DPAD_RIGHT
			pad.pressed=down
			root.push_input(pad,true)


func garage() -> void:
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	var menu:=current_scene as Menu
	P.mode=P.MULTI
	P.players=4
	P.cars.fill(0)
	P.paints.fill(0)
	# All Reefline GT kits are open. Only Snapfire has its alternate factory colour.
	P.records.set_value("designs","car0",14)
	P.records.set_value("designs","car1",1)
	Seating.begin(-1,PLAN.slice(1))
	for id in PLAN.slice(1):expect(Seating.join(id),"join assigned seat")
	menu.show_page("Car",0)
	for seat in 4:
		expect(menu.slot==seat and menu.showroom.selected==0,"same chassis in every seat")
		expect(menu.showroom.current.design_id==0,"default before browsing")
		for i in SELECTED[seat]:
			input_for(seat)
			expect(menu.showroom.current.design_id==i+1,"step through all designs")
			if i==0:
				expect(P.paints[seat]==0 and not menu.paint_hint.is_empty(),"locked preview only")
				input_for(seat,true)
				expect(menu.slot==seat and menu.page=="Car","reject locked design")
		input_for(seat,true)
		expect(P.paints[seat]==SELECTED[seat],"remember paint for this seat")
	expect(P.paints==SELECTED and menu.page=="Select Cup","host can choose the course")
	unload_current_scene()
	await process_frame


func grid(expected:Array) -> void:
	var race:=preload("res://race/race.tscn").instantiate() as Race
	root.add_child(race)
	race.input_enabled=false
	race.set_physics_process(false)
	race.skip_intro()
	expect(race.drivers.size()==(P.players if P.mode==P.MULTI_TRIAL else 6),"grid size")
	for d in race.drivers:
		var rig:=d.rig
		expect(P.paint_open(d.model,rig.design_id),"only unlocked looks can race")
		if not d.human:continue
		var edition:int=expected[d.slot]
		expect(d.model==0 and rig.design_id==edition,"correct model and design")
		expect(rig.kit!=null if edition>=2 else rig.kit==null,"correct silhouette")
		if rig.kit:
			expect(rig.kit.body_part.visible and rig.kit.rims.size()==4,"body and rotating wheels")
			expect(rig.kit.finish.get_shader_parameter("lacquer")==P.Designs.primary(0,edition),"individual coating")
	if P.players==4 and expected==SELECTED:
		var bodies:={}
		var wheels:={}
		var finishes:={}
		for i in range(1,4):
			var kit:=race.drivers[i].rig.kit
			bodies[kit.body_part.mesh]=true
			wheels[kit.rims[0].mesh]=true
			finishes[kit.finish]=true
		expect(bodies.size()==3 and wheels.size()==3 and finishes.size()==3,"all three modifications independent in split-screen")
	for d in race.drivers:
		if d.human:d.input.gas=1.
	for tick in 750:race._physics_process(1./120.)
	await process_frame
	for i in P.players:
		expect(race.drivers[i].speed>10. and race.elapsed>1.,"past the countdown")
		expect(race.drivers[i].rig.design_id==expected[i],"keep look under load")
	race.queue_free()
	await process_frame


func run() -> void:
	P.restore_progress(ConfigFile.new())
	await garage()
	await grid(SELECTED)
	P.mode=P.MULTI_CUP
	P.select_cup(0)
	P.start_cup()
	P.cup().award([{slot=2},{slot=3},{slot=0},{slot=1},{slot=4},{slot=5}])
	expect(P.set_test_mode(true),"separate test profile")
	P.cars.fill(0)
	P.paints.fill(1)
	expect(P.set_test_mode(false),"restore regular grid")
	expect(not P.paint_open(0,1) and P.paint_open(1,1),"no cross-car or test unlock")
	P.mode=P.MULTI_CUP
	P.players=4
	P.paints.fill(0)
	expect(P.cup().stage==1 and P.cup().paints==SELECTED,"restored second race")
	await grid(SELECTED)
	P.mode=P.MULTI_TRIAL
	P.players=2
	Seating.leave(3)
	Seating.leave(2)
	P.paints[0]=4
	P.paints[1]=1
	await grid([4,0])
	Seating.clear()
	print("Design grid 4P race, restored cup, 2P trial, ",checks," checks, ",failures," failures")
	quit(int(failures>0))
