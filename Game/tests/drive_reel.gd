extends SceneTree
## Short, reproducible onboarding clips for the route atlas. The driver
## starts on the normal grid, even if the recorded part is late in the lap.
## Physics runs at 120 Hz, video at 60 fps. Without a display only the
## trajectory is recorded. Nothing here is loaded by the shipped game.
const Profile=preload("res://core/profile.gd")
const Race=preload("res://race/race.gd")
const Course=preload("res://race/course.gd")
const Plan=preload("res://tests/line_plan.gd")
const START=preload("res://race/race.tscn")
const IceLine = preload("res://tests/test_ice_line.gd")
const DT:=1./120.
const SIZE:=Vector2i(1920,1080)
const ROOT:="res://../Build/Review320/Reels/"
var folder:=ProjectSettings.globalize_path(ROOT)
var render:=DisplayServer.get_name()!="headless"
var encoder:Dictionary
var frames:=0


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.players=1
	Profile.settings.quality=2
	Profile.settings.music=0
	Profile.laps=3
	Profile.settings.laps=3
	Profile.steering[0]=1
	root.mode=Window.MODE_WINDOWED
	root.gui_disable_input=true
	root.size=SIZE
	root.content_scale_size=Vector2i(1280,720)
	run.call_deferred()


func begin(label:String) -> bool:
	var bin:=OS.get_environment("WORLD_RACE_FFMPEG")
	if not FileAccess.file_exists(bin):
		push_error("Set WORLD_RACE_FFMPEG to the ffmpeg executable before recording.")
		return false
	var av:=PackedStringArray(["-y","-v","error","-nostdin","-f","rawvideo","-pix_fmt","rgba",
		"-video_size","1920x1080","-framerate","60","-i","pipe:0","-an","-filter_threads","1",
		"-vf","scale=in_range=full:out_range=tv:out_color_matrix=bt709,format=yuv420p",
		"-c:v","libx264","-preset","fast","-threads","6","-crf","18.5","-maxrate","15M",
		"-bufsize","28M","-g","60","-colorspace","bt709","-color_primaries","bt709",
		"-color_trc","bt709","-movflags","+faststart",folder.path_join(label+".mp4")])
	encoder=OS.execute_with_pipe(bin,av,true)
	return not encoder.is_empty()


func end_movie() -> bool:
	if encoder.is_empty():return true
	var id:int=encoder.pid
	encoder.stdio.close()
	var limit:=Time.get_ticks_msec()+30000
	while OS.is_process_running(id) and Time.get_ticks_msec()<limit:OS.delay_msec(40)
	encoder.clear()
	return not OS.is_process_running(id)


func take(vals:PackedStringArray) -> bool:
	if vals.size()<6:return false
	Profile.track=int(vals[0])
	# In a normal race the whole grid shares the timed red barriers.
	# Run through the actual collection and expiry logic for these clips.
	var timed := "race" in vals
	Profile.mode=Profile.QUICK if timed else Profile.TRIAL
	Profile.difficulty=0 if timed else 1
	Profile.cars[0]=int(vals[1])
	var first:=float(vals[3])
	var last:=float(vals[4])
	var label:=vals[5]
	if not label.is_valid_filename() or "." in label or not Profile.track in Course.Tour.EXTRAS:return false
	var race:=START.instantiate() as Race
	root.add_child(race)
	current_scene=race
	race.set_physics_process(false)
	race.set_process_input(false)
	race.set_process_unhandled_input(false)
	race.input_enabled=false
	race.skip_intro()
	race.huds[0].hide()
	if first<0 or last<=first or last>=race.course.length_m:return false
	var plan:=Plan.new(race.course,int(vals[2]))
	var d:=race.drivers[0]
	for span in race.course.roads:
		if span.action=="ramp" and str(span.id) in vals.slice(6):
			var upper:=race.course.roads[span.exits[0]].exits[0]
			plan.decisions[upper]=true
	# Alternative takes through the same ice bend. Both start on
	# the grid. Survey targets go only to the demonstration driver.
	var ice_targets: Array=[]
	var ice_id:=-1
	var on_ice:=0.
	var biggest:=0.
	var ridge:="ridge" in vals
	if ridge or "frozen" in vals:
		var source:=ProjectSettings.globalize_path(ROOT+"../ice-paths.json")
		if not FileAccess.file_exists(source):return false
		ice_id=int(vals[-1])
		var paths:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(source))
		ice_targets=paths[vals[0]][str(ice_id)].line if ridge else [[0.,-.75],[500.,-.75]]
	var tick:=0
	var track:=[]
	var initial:=-1.
	frames=0
	while d.distance<last and not race.finished and tick<30000:
		for i in 2:
			if race.countdown>0.:
				d.input.gas=float(race.countdown<.36)
			elif tick%4==0:
				plan.steer(d,true)
				if d.road_id==ice_id:
					var deck:=d.road()
					var s:=deck.local_m(d.distance)
					if s>=deck.ice.x-123. and s<deck.ice.y+27.:
						IceLine.approach(d,deck,s,ice_targets,49.)
			var wheels:=d.wheels
			var contacts:=d.rail_contacts
			race._physics_process(DT)
			if timed and wheels!=d.wheels:
				print("OPEN ",label," ",frames," ",snappedf(race.elapsed-initial,.01)," ",d.road_id," ",roundi(d.distance))
			if contacts!=d.rail_contacts:
				print("CONTACT ",label," road ",d.road_id," metre ",snappedf(d.distance,.1)," lane ",snappedf(d.lane,.01)," speed ",snappedf(d.speed,.1))
			if d.road_id==ice_id:
				on_ice+=DT*float(d.ice_slip>.02)
				biggest=maxf(biggest,absf(d.tire_slip))
			tick+=1
		if d.distance<first:continue
		if frames==0:
			if render and not begin(label):return false
			initial=race.elapsed
		if track.is_empty() or track[-1][0]!=d.road_id:
			print("MARK ",label," ",frames," ",snappedf(race.elapsed-initial,.01)," ",d.road_id," ",roundi(d.distance))
		if render:
			await process_frame
			await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			if img.get_size()!=SIZE or not OS.is_process_running(encoder.pid):return false
			img.convert(Image.FORMAT_RGBA8)
			encoder.stdio.store_buffer(img.get_data())
		var sample:=[d.road_id,snappedf(d.distance,.01),snappedf(d.speed,.01),snappedf(d.flight,.01)]
		if ice_id>=0:sample.append_array([snappedf(d.lane,.01),snappedf(d.ice_slip,.001),snappedf(rad_to_deg(d.tire_slip),.1)])
		track.append(sample)
		frames+=1
	if not end_movie() or frames==0 or d.distance<last:return false
	var f:=FileAccess.open(folder.path_join(label+".json"),FileAccess.WRITE)
	if not f:return false
	f.store_string(JSON.stringify(track))
	f.close()
	print("END ",label," ",frames," frames rails ",d.rail_contacts," missed ",d.missed_jumps," tricks ",d.tricks," wheels ",d.wheels)
	var clean:=d.rail_contacts==0 and d.missed_jumps==0
	if timed:clean=clean and d.wheels==plan.needed
	if ice_id>=0:
		print("ICE ",label," seconds ",on_ice," max slip ° ",rad_to_deg(biggest))
		# The last spill now crosses the entire road. Even the line
		# avoiding the other puddles must show the brief loss of grip.
		clean=clean and (on_ice>.2 and on_ice<1.4 if ridge else on_ice>1.4)
	current_scene=null
	race.queue_free()
	await process_frame
	await process_frame
	return clean


func run() -> void:
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		quit(1)
		return
	if render:
		root.mode=Window.MODE_WINDOWED
		root.size=SIZE
		root.content_scale_size=Vector2i(1280,720)
		await process_frame
		await RenderingServer.frame_post_draw
	var count:=0
	for spec in OS.get_cmdline_user_args():
		if not spec.contains(","):continue
		if not await take(spec.split(",")):
			end_movie()
			push_error("Failed route or capture "+spec)
			await Profile.close_game(self,1)
			return
		count+=1
	print("Finished ",count," recordings")
	await Profile.close_game(self,int(count==0))
