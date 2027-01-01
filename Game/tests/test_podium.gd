extends SceneTree
const Profile = preload("res://core/profile.gd")
const Cup = Profile.Cup
const Board = preload("res://ui/board.gd")
var checks:=0
var failures:=0


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	run.call_deferred()


func expect(condition: bool,reason: String) -> void:
	checks+=1
	if condition: return
	if failures<10: push_error(reason)
	failures+=1


func sample(count: int,series: int,rank: int) -> Array:
	var entries: Array=[]
	for seat in 6:
		entries.append({"slot":seat,"rank":seat+1,"finish":112.+seat,"human":seat<count,"label":"PLAYER %d"%(seat+1) if seat<count else "CHRISTOPH",
			"model":(series+seat*3)%29,"best_lap":36.+seat,"rings":10,"tricks":3})
	# Highest-ranked local player is not necessarily P1.
	var local:=entries.slice(0,count)
	local.reverse()
	var remote:=entries.slice(count)
	return remote.slice(0,rank-1)+local+remote.slice(rank-1)


func coverage() -> void:
	for series in Cup.NAMES.size():
		for count in range(1,5):
			var grid:=Cup.new(count,series)
			var cfg:=ConfigFile.new()
			for level in 3:
				var key:=grid.score_key(level)
				cfg.set_value("series",key,80)
				expect(grid.medal(cfg,level)==0,"a score is not a medal")
				grid.stage=grid.length-1
				grid.finish(cfg,0,1)
				expect(grid.medal(cfg,level)==0,"no incomplete series")
				for rank: int in [mini(4,7-count),3,2,3,1,2]:
					grid.difficulty=level
					var order:=sample(count,series,rank)
					for i in grid.length:
						grid.award(order)
						if i==5:
							var before:=grid.placings.duplicate()
							grid.write(cfg)
							grid= Cup.new(count,series)
							grid.read(cfg,Profile.valid_paint)
							expect(grid.placings==before,"resume preserves placings")
					expect(grid.placings.size()==6*grid.length,"final number of placings")
					expect(Board.Podium.stats(grid.placings,order[0].slot)=="%d WINS   /   %d PODIUMS"%[grid.length,grid.length],"wins")
					var previous:=grid.medal(cfg,level)
					grid.finish(cfg,order[0].slot,rank)
					var best:=mini(rank,previous) if previous else rank
					expect(grid.medal(cfg,level)==(best if best<=3 else 0),"podium "+str([series,count,level,rank]))
					expect(not grid.stage and grid.placings.is_empty(),"end series")
			expect(grid.medal(cfg)==1,"overall best")
			expect(Cup.new(count%4+1,series).medal(cfg)==0,"different seats")
			expect(Cup.new(count,(series+1)%Cup.NAMES.size()).medal(cfg)==0,"different series")
			var old:=ConfigFile.new()
			old.set_value("series",grid.score_key(1)+"_won",true)
			expect(grid.medal(old)==1,"previous victory")


func finish_line() -> void:
	# Use the actual race result handler. The overall victor finishes
	# fourth in the finale. Show all the calculated records and names.
	Profile.players=1
	Profile.mode=Profile.CUP
	Profile.settings.quality=2
	Profile.select_cup(1)
	Profile.cars[0]=16
	Profile.difficulty=1
	for id in Profile.CAPTAINS:Profile.records.set_value("unlocks","car"+str(id),true)
	Profile.records.set_value("unlocks","car7",true)
	Profile.records.set_value("unlocks","car9",true)
	Profile.start_cup()
	var season:=Profile.cup()
	var heats := [[0,2,1,3,4,5],[0,2,4,1,5,3],[2,1,0,3,5,4],
			[0,4,3,2,1,5],[1,0,2,5,4,3],[0,3,2,4,1,5]]
	if season.length!=heats.size()+1:
		expect(false,"one result per round before the final race")
		return
	for slots: Array in heats:
		season.award(slots.map(func(seat):return {"slot":seat}))
	Profile.track=season.track_id()
	var scene:=preload("res://race/race.tscn").instantiate()
	root.add_child(scene)
	scene.input_enabled=false
	scene.set_physics_process(false)
	scene.skip_intro()
	scene.countdown=-2.
	for i in 12:
		scene._physics_process(1./120.)
		await process_frame
	for i in 6:
		var driver=scene.drivers[[2,1,3,0,5,4][i]]
		driver.finish=306.84+float(i)*.83
		driver.best_lap=99.38+float(i)*.41
	scene._rank()
	scene._result()
	var board=scene.overlay
	expect(not board.ceremony and not board.totals and board.board[0].slot==2 and board.board[3].slot==0,"final heat first")
	scene.action("Continue")
	expect(board.cup_pages.overall and board.cup_pages.event.changes.size()==6,"final positions and trends")
	expect(board.ceremony.get("count",0)==7,"ceremony on the seventh round")
	expect(board.ceremony.get("rank",0)==1 and board.board[0].rank==4,"champion and last race differ")
	expect(board.totals.reduce(func(a,b):return a+b)==196,"seven races scored")
	expect(Board.Podium.stats(board.ceremony.get("positions",PackedInt32Array()),0)=="4 WINS   /   6 PODIUMS","individual season record")
	expect(season.medal(Profile.records)==1,"overall winner saved")
	if "--photos" in OS.get_cmdline_user_args():
		for i in 8:await process_frame
		await RenderingServer.frame_post_draw
		var file:=ProjectSettings.globalize_path("res://../Build/Review320/cup-result.jpg")
		expect(root.get_texture().get_image().save_jpg(file,.986)==OK,"final photo")
	scene.queue_free()
	await process_frame


func run() -> void:
	coverage()
	if "--finish" in OS.get_cmdline_user_args():await finish_line()
	var board:=Board.new()
	root.add_child(board)
	for count in range(1,5):
		Profile.players=count
		Profile.mode=Profile.MULTI_CUP if count>1 else Profile.CUP
		var grid:=Cup.new(count,[0,0,3,8,6][count])
		var rank:=mini(3,count)
		var order:=sample(count,grid.series,rank)
		for i in order.size():order[i].rank=i+1
		for i in grid.length-1:grid.award(order)
		if count==3:grid.points[order[2].slot]=grid.points[order[1].slot]+Cup.AWARDS[1]-Cup.AWARDS[2]
		var event:=grid.award(order)
		var data:={"cup":grid.series,"name":grid.name_text(),"level":1,"count":grid.length,"positions":grid.placings.duplicate(),"rank":rank}
		board.show_cup(event,order,"CUP WIN","",["Replay Cup","Back to Menu"],data,[])
		expect(not board.ceremony and board.advance(),"show heat before final standings")
		expect(board.cup_pages.tied==(count==3),"show final tiebreak only for tied points")
		expect(board.ceremony==data and board.buttons.size()==2,"scoreboard for "+str(count))
		for i in 3: await process_frame
		if "--photos" in OS.get_cmdline_user_args():
			await RenderingServer.frame_post_draw
			var file:=ProjectSettings.globalize_path("res://../Build/Review320/podium%d.jpg"%count)
			expect(root.get_texture().get_image().save_jpg(file,.986)==OK,"capture")
		board.show_board("PAUSED","",[],["Continue"])
		expect(not board.ceremony and not board.cup_pages and board.totals.is_empty(),"clear ceremony")
	print("Cup medals and victory ceremony: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
