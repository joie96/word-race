extends "res://tests/showcase.gd"
## Short continuous drives past existing landmarks on the 15 circuits.
## Simulate the lead-in from the actual grid to keep traffic, wildlife,
## the camera and moving machinery on the race clock.
const STOPS := [
	[6,20,2810,10,"Bark and flowers"],
	[14,19,3,8,"Roots and ferns"],
	[14,19,2040,8,"Closed wall entrance","hud"],
	[5,34,1560,8,"Maple at the mountain pass"],
	[5,34,1895,9,"Guardrail and cone","hud"],
	[9,11,586,7,"Snow-covered spruces"],
	[13,12,711,8,"Glacier and ice spires"],
	[1,2,169,7,"Rotor at the gate"],
	[3,15,2225,8,"Floating gardens"],
	[4,17,273,7,"Flowers outside the bend"],
	[2,3,1279,8,"Flowers in orbit"],
	[2,3,172,10,"Two players, stacked view","horizontal"],
	[12,9,736,10,"Sea turtle at the reef"],
	[7,8,508,9,"Glowing jellyfish"],
	[7,8,3108,8,"Manta ray by the tower"],
	[8,23,3150,8,"Jump across the gorge"],
	[11,24,4190,8,"Sandstone at the pyramid"],
	[0,1,1,7,"Canyon heat exchanger"],
	[0,1,1530,8,"Duel at the fork","hud"],
	[10,32,267,13,"Tunnel exit and lava flow"],
	[6,20,915,10,"Canopy in the crater"],
	[6,20,1650,13,"Two players side by side · NitroX and landing","vertical"],
]

var prompted := false

func drive_pair(race: Race) -> void:
	# Two independent drivers using just the regular input channels.
	# The first driver saves NitroX until close to the takeoff.
	for i in 2:
		var player := race.drivers[0]
		if tick%4==0 and i==0:
			for slot in 2: Pilot.command(race.drivers[slot],race.props,0,true)
		if player.on_approach and player.flight<0. and not prompted:
			var ramp := player.road()
			var gap := ramp.length-ramp.local_m(fposmod(player.distance,race.course.length_m))
			prompted = Pilot.launch_window(player,gap)
			player.input.boost = false
		race._physics_process(DT)
	tick+=1


func pair_race(id: int,car: int,vertical: bool) -> Race:
	Profile.settings.vertical = int(vertical)
	Profile.cars[1] = 1
	Profile.steering[0] = 3
	var race := new_race(id,car,false,2)
	race.skip_intro()
	race.countdown = 2.1
	race._physics_process(DT)
	race.countdown = -.1
	race.drivers[1].input.using_pad = true
	prompted = false
	return race


func run() -> void:
	var args := OS.get_cmdline_user_args()
	root.mode = Window.MODE_WINDOWED
	root.gui_disable_input = true
	root.size = Vector2i(3840,2160) if "--4k" in args else Vector2i(1920,1080)
	root.content_scale_size = Vector2i(1280,720)
	Profile.settings.quality = 2
	if not audit: await process_frame
	var seen := {}
	for stop in STOPS:
		var id := int(stop[0])
		seen[id] = true
		if "--preview" in args and recorded>0: break
		if "--only" in args and id!=int(args[args.find("--only")+1]): continue
		# The dive at the first split in Sunken Grid is locked until
		# a fire wheel from the preceding lap opens it. Use the regular
		# time trial here so every branch is available on lap one.
		var view := str(stop[5]) if stop.size()>5 else ""
		var pair := view in ["vertical","horizontal"]
		Profile.steering[0] = 1
		var race := pair_race(id,stop[1],view=="vertical") if pair else new_race(id,stop[1],id==12)
		var car := race.drivers[0]
		var flags := PackedStringArray()
		if view.is_empty(): race.huds[0].hide()
		while car.distance<stop[2] and not race.finished and tick<16000:
			if pair: drive_pair(race)
			else: drive(race,flags)
		if absf(car.distance-stop[2])>2. or race.finished:
			push_error("Missing approach to %s at %s m" % [Course.NAMES[id],stop[2]])
			failures += 1
		var first := recorded
		var title := str(Course.NAMES[id]," / ",stop[4])
		var duration := take(1 if "--preview" in args else int(stop[3]),title)
		race.sound.muted = audit
		var hits := car.rail_contacts
		var previous := PackedVector3Array()
		for j in Profile.players: previous.append(race.drivers[j].rig.global_position)
		var path := -1
		for i in duration:
			if pair: drive_pair(race)
			else: drive(race,flags)
			if car.road_id!=path or i%60==0:
				path = car.road_id
				print("MARK ",first+i," ",id," ",snappedf(car.distance,.01)," road ",path," at ",snappedf(race.stage.scenery.clock,.01)," s")
			for j in Profile.players:
				var peer := race.drivers[j]
				var pos := peer.rig.global_position
				if previous[j].distance_to(pos)>3.75 or peer.reentry>0.:
					failures += 1
					push_error("Interrupted drive at %s / %s (P%d)" % [title,first+i,j+1])
					break
				previous[j]=pos
			if failures>0: break
			if not audit: await process_frame
		print("Drive ",title," ends ",roundi(car.distance)," m, contacts ",car.rail_contacts-hits)
		current_scene=null
		race.free()
		if audit: await process_frame
	if not ("--preview" in args or "--only" in args) and seen.size()!=Course.NAMES.size():
		failures += 1
	print("Recorded ",recorded," frames, ",beats," beats, ",failures," failures.")
	await Profile.close_game(self,int(failures>0))
