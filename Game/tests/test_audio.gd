extends SceneTree
## Functional and content checks, including the menu and the final Windows pack.
## godot --headless --path Game --script res://tests/test_audio.gd -- --test --mix
const Menu = preload("res://menu/menu.gd")
const Profile = preload("res://core/profile.gd")
const Playlist = preload("res://core/playlist.gd")
const Sound = preload("res://core/sound.gd")
const Gearbox = preload("res://core/gearbox.gd")
const Space = preload("res://core/acoustic_space.gd")
const Vehicle = preload("res://race/vehicle.gd")
const Driver = preload("res://race/driver.gd")
const Course = preload("res://race/course.gd")
const Seating = preload("res://race/seating.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	if not OS.get_cmdline_user_args().has("--mix"):
		printerr("Please run with -- --test --mix.")
		quit(2)
		return
	run.call_deferred()


func expect(condition: bool,label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func content() -> void:
	var sound := Sound.new()
	root.add_child(sound)
	var actual := {}
	for i in Vehicle.NAMES.size():
		var box := Gearbox.new(i)
		expect(box.bank in range(7) and box.idle<box.redline*.35,"Engine "+Vehicle.NAMES[i])
		if i<35: actual[Vector4(box.bank,box.idle,box.redline,box.peak)] = i
		var previous := 0.
		var valid := true
		for j in 121:
			box.pitch = lerpf(box.idle,box.redline*1.084,j/120.)
			var rate := box.engine_rate()
			if rate>=box.pitch or rate<=previous: valid = false
			previous = rate
		expect(valid and previous<box.redline*.95,"Continuous lower register for "+Vehicle.NAMES[i])
	expect(actual.size()==35,"Base car tunings must be unique")
	expect(Vehicle.BANK[35]==Vehicle.BANK[1] and Vehicle.TUNING[36]==Vehicle.TUNING[25],"Shared chassis variants")
	for bank in 7:
		for prefix in ["idle","motor","intake","header"]:
			var key: String = prefix+str(bank)
			var clip := sound.looped_stream(key) as AudioStreamWAV
			expect(clip!=null and clip.format==AudioStreamWAV.FORMAT_16_BITS and clip.mix_rate==44100,key+" PCM import")
			expect(clip.loop_end==176400 and clip.loop_begin==0 and clip.stereo==(prefix!="motor"),key+" loop and channel count")
	# Additional compression of attacks can change the very short clips.
	var selected := Sound.PICKUPS+Sound.INTERFACE+["brush","bump","crumple","brush_side","bump_side","crumple_side",
		"count","go","lap","finish","link","trick","surge","wheel","scrub","slide"]
	for key in selected:
		var clip := sound.sample(key) as AudioStreamWAV
		expect(clip!=null and clip.stereo and clip.mix_rate==44100 and clip.format==AudioStreamWAV.FORMAT_16_BITS,"Uncompressed favourite "+key)
	for key in Sound.TRIM:
		var file := sound.sample(key)
		expect(file!=null and file.get_length()>.04 and file.get_length()<3.,key+" effect length")
	for id in 10:
		var layer := sound.looped_stream("site%d"%id)
		expect(layer.get_length()>18. and id in Space.LAYER,"Missing or unused landmark %d"%id)
	var unique := {}
	for id in Course.NAMES.size():
		var path := "res://assets/Scenery/%s.scape"%Course.KEYS[id]
		var f := FileAccess.open(path,FileAccess.READ)
		expect(f!=null and f.get_buffer(4).get_string_from_ascii()=="WRS2",path)
		var scenery: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
		var sites := 0
		for tag in Space.SITES[id]: sites += int(scenery.table.get(tag,0))
		expect(sites>0,Course.NAMES[id]+" missing acoustic anchors")
		var points := PackedVector3Array()
		for tag in scenery.table:
			var count := int(scenery.table[tag])
			if tag not in Space.SITES[id]:
				f.seek(f.get_position()+count*48)
				continue
			var data := f.get_buffer(count*48).to_float32_array()
			for k in range(9,data.size(),12):
				points.append(Vector3(data[k],data[k+1],data[k+2]))
		var space := Space.new()
		space.setup(id,PackedVector3Array(),points,-11. if id==7 else -28.)
		var course := Course.new(id)
		var maximum := 0.
		var minimum := 1.
		var samples := 0
		var active := 0
		for road in course.roads:
			for k in range(0,road.frames.size(),4):
				var s := space.sense(road.frames[k].origin,course)
				var value := s.y if space.marine else s.z
				maximum = maxf(maximum,value)
				minimum = minf(minimum,value)
				samples += 1
				active += int(value>.3)
		expect(maximum>.3 and minimum<.24,"Landmark dynamic range "+Course.NAMES[id])
		print("%s  sources %d / coverage %.0f%% / peak %.2f / ring %.0f m / jump %.0f m"%[Course.NAMES[id],sites,100.*active/samples,maximum,course.rings[0].x,course.jumps[0].start if not course.jumps.is_empty() else 0.])
		var habitat := sound.looped_stream("habitat%02d"%id) as AudioStreamOggVorbis
		expect(habitat.loop and habitat.get_length()>=29.9,"Short bed %d"%id)
		unique[habitat.resource_path] = id
		expect(Playlist.BY_COURSE[id] in range(1,Playlist.TITLES.size()),"Missing score %d"%id)
	expect(unique.size()==Course.NAMES.size(),"Repeated ambience")
	sound.free()


func score() -> void:
	# Expect explicit musical families even if the course list is reordered.
	var themes := {"clng":8,"vc2":5,"sp2":1,"vc1":5,"sp1":1,"om1":4,"vj2":3,"sc2":2,
		"ed1":7,"ic2":6,"om2":4,"ed2":7,"sc1":2,"ic1":6,"vj1":3}
	const BPM := [96.,152.,140.,144.,148.,136.,154.,128.,130.,148.]
	for id in Course.NAMES.size()+Playlist.TITLES.size()-1:
		var list := Playlist.new()
		root.add_child(list)
		var track := id%Course.NAMES.size()
		var manual := maxi(0,id-Course.NAMES.size()+1)
		Profile.settings.track_song = manual
		list.setup(track,"Master")
		list.set_process(false)
		var cue: int = manual if manual else themes[Course.KEYS[track]]
		var label: String = Course.NAMES[track]+" music "+str(cue)
		expect(list.current==cue and list.next<0 and list.decks.size()==1,label)
		var source := list.decks[0]
		var clip := source.stream as AudioStreamOggVorbis
		var length := clip.get_length()
		var bar: float = 240./BPM[cue]
		expect(length>78. and (not manual or absf(length/bar-roundf(length/bar))<.002),label+" loop length")
		expect(clip.loop and clip.loop_offset==0. and source.playing,label+" full native loop")
		list.preview(true)
		list.segue(1+cue%4)
		list.advance(length*3.1)
		expect(list.current==cue and list.next<0 and source.stream==clip and list.tracks.size()==1,label+" no other deck")
		var normal := source.volume_db
		expect(is_equal_approx(normal,linear_to_db(list.volume)-2.6),label+" unchanged race level")
		list.accent(3.,.15)
		list.advance(.02)
		expect(source.volume_db<normal-2.9,label+" room for signals")
		list.advance(.7)
		expect(is_equal_approx(source.volume_db,normal),label+" music recovery")
		list.hold = true
		list.advance(.2)
		expect(source.volume_db<normal-5.,label+" pause volume")
		list.shutdown()
		list.free()
	Profile.settings.track_song = 0


func garage_music() -> void:
	var list := Playlist.new()
	root.add_child(list)
	list.set_process(false)
	list.setup(-1,"Master")
	list.advance(1.)
	var deck := list.decks[0]
	var other := list.decks[1]
	var base := linear_to_db(list.volume)
	var garage := deck.volume_db
	expect(list.current==0 and is_equal_approx(garage,base-10.6),"Quiet menu theme")
	expect(absf(deck.stream.get_length()-32.*240./96.)<.003,"32 whole bars in garage")
	list.preview(true)
	list.advance(.145)
	var a := deck.volume_db
	var b := other.volume_db
	expect(absf(a-garage+3.01)<.03 and absf(b-base+2.6+3.01)<.03,"Both decks keep their own gain in a blend")
	var head := deck.get_stream_playback()
	list.preview(false)
	list.advance(0.)
	expect(is_equal_approx(deck.volume_db,a) and is_equal_approx(other.volume_db,b),"Immediate Back has no gain jump")
	list.advance(.17)
	expect(deck.get_stream_playback()==head and not other.playing and list.current==0,"Back preserves garage playback")
	list.preview(true)
	list.advance(.29)
	var audition := other.volume_db
	expect(list.current>0 and is_equal_approx(audition,base-2.6),"Audition reaches race level")
	list.advance(.01)
	expect(is_equal_approx(other.volume_db,audition),"No level jump after audition fade")
	list.preview(false)
	list.advance(.29)
	expect(list.current==0 and is_equal_approx(deck.volume_db,garage),"Returns to quiet menu")
	list.advance(.01)
	expect(is_equal_approx(deck.volume_db,garage),"No volume jump on return")
	list.free()


func pcm_loops() -> void:
	# Compare the actual mixer boundary to the identical PCM laid out twice
	# in a non-looping stream. Checking the exported samples alone misses a
	# short click that only occurs when a fractional-rate voice wraps.
	var sound := Sound.new()
	root.add_child(sound)
	var names := ["mesh","rail","road","scrub","slide","spool","tread","voltage","wind"]
	for bank in 7:
		for prefix in ["motor","header","intake","idle"]: names.append(prefix+str(bank))
	for key: String in names:
		var clip := sound.looped_stream(key) as AudioStreamWAV
		var bytes := 4 if clip.stereo else 2
		var body := clip.data.slice(0,clip.loop_end*bytes)
		expect(clip.loop_end==176400 and clip.loop_begin==0 and clip.mix_rate==44100,key+" exact cycle")
		expect(clip.data.size()==body.size()+bytes and clip.data.slice(-bytes)==body.slice(0,bytes),key+" interpolation frame")
		var reference := clip.duplicate() as AudioStreamWAV
		reference.loop_mode = AudioStreamWAV.LOOP_DISABLED
		reference.data = body+body
		# Exercise an accelerating car as well as steady pitches. Unequal
		# blocks move the wrap relative to the start of the mix buffer.
		var blocks := [512,223,256,105]
		var count := maxi(48,48*ceili(AudioServer.get_mix_rate()/96000.))
		for pitch: float in [.351,.918,1.,1.137,1.81,0.]:
			var test := clip.instantiate_playback()
			var linear := reference.instantiate_playback()
			test.start(3.973)
			linear.start(3.973)
			var exact := true
			for i in count:
				var rate := pitch if pitch>0. else lerpf(.55,1.53,float(i)/(count-1))
				var frames: int = blocks[i%blocks.size()]
				var rendered := test.mix_audio(rate,frames)
				var expected := linear.mix_audio(rate,frames)
				if rendered.size()!=frames or rendered!=expected: exact = false
			var wrapped := linear.get_playback_position()>4.001 and test.get_playback_position()<4.
			var label := "%.3f"%pitch if pitch>0. else "acceleration"
			expect(exact and wrapped,"%s at %s through WAV loop"%[key,label])
			test.stop()
			linear.stop()
	sound.free()


func native_loops() -> void:
	# A native Vorbis loop must wrap on the mixer even while paused and
	# without a title change or a game-frame callback restarting the file.
	var limit := Engine.max_fps
	Engine.max_fps = 120
	for track in [-1,1,7,14,10,9,8,4,0]:
		var list := Playlist.new()
		root.add_child(list)
		list.setup(track,"Master")
		var deck := list.decks[0]
		var clip := deck.stream
		var title := list.current
		var seconds := clip.get_length()
		list.hold = track==7
		deck.seek(seconds-.38)
		var saw_end := false
		var wrapped := false
		var until := Time.get_ticks_msec()+1800
		while Time.get_ticks_msec()<until:
			await process_frame
			var position := deck.get_playback_position()
			if position>seconds-1.: saw_end = true
			if saw_end and position>.056 and position<1.:
				wrapped = true
				break
		expect(wrapped and deck.playing and deck.stream==clip,"Vorbis loop "+Playlist.TITLES[title])
		expect(list.current==title and list.next<0 and list.tracks.size()==1,"No title change on repeat")
		list.free()
	Engine.max_fps = limit


func navigation() -> void:
	var menu: Menu = preload("res://menu/menu.tscn").instantiate()
	root.add_child(menu)
	var sound := menu.sound
	menu.choose("Start")
	expect(sound.nav_key=="ok","Entry confirmation")
	# Deliberate stick deflection, threshold jitter, then a held direction.
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_Y
	stick.device = 6
	sound.nav_stamp = -1000
	for value in [.68,.51,.75,.49,.79]:
		stick.axis_value = value
		menu._input(stick)
	expect(menu.cursor==1 and sound.nav_key=="move","Stick crosses threshold once")
	menu._process(.27)
	expect(menu.cursor==1,"Initial repeat delay")
	menu._process(.13)
	expect(menu.cursor==2,"Repeat after holding")
	stick.axis_value = .12
	menu._input(stick)
	menu._process(.71)
	expect(menu.cursor==2 and not menu.held_direction,"Repeat stops at rest")
	var motion := InputEventMouseMotion.new()
	menu.buttons[0].gui_input.emit(motion)
	expect(menu.cursor==2,"Stationary pointer retains selection")
	motion.relative = Vector2(4,0)
	menu.buttons[0].gui_input.emit(motion)
	expect(menu.cursor==0,"Real mouse motion can change the selection")
	menu.focus_index(2)
	menu.choose("Options")
	menu.focus_index(2)
	menu.adjust(-1)
	expect(sound.nav_key=="adjust" and sound.navigation[sound.nav_index-1].pitch_scale<1.,"Setting decrease")
	menu.adjust(1)
	expect(sound.nav_key=="adjust" and sound.navigation[sound.nav_index-1].pitch_scale>1.,"Setting increase")
	menu.back()
	expect(menu.page=="Main Menu" and menu.cursor==2 and sound.nav_key=="back","Back restores focus")
	var pad := InputEventJoypadButton.new()
	pad.device = 6
	pad.pressed = true
	pad.button_index = JOY_BUTTON_DPAD_UP
	menu._input(pad)
	menu._process(.39)
	expect(menu.cursor==0,"D-pad repeat")
	menu.choose("Single Player")
	menu._process(.62)
	expect(menu.page=="Single Player" and menu.cursor==0 and not menu.held_direction,"No repeat across pages")
	menu.choose("Time Trial")
	var paint: int = Profile.paints[menu.slot]
	stick.axis_value = .89
	menu._input(stick)
	stick.axis = JOY_AXIS_LEFT_X
	menu._input(stick)
	expect(Profile.paints[menu.slot]==paint,"Vertical stick does not change paint")
	menu.choose(menu.items[menu.cursor])
	expect(menu.page=="Car" and sound.nav_key=="locked","Locked selection has its own sound")
	menu.change_group(1)
	expect(sound.nav_key=="section" and not menu.held_direction,"Section switch stops repeat")
	var before := sound.nav_index
	var level: int = Profile.settings.menu_sound
	Profile.settings.menu_sound = 0
	for key in Sound.INTERFACE: sound.play(key)
	expect(before==sound.nav_index,"Navigation obeys the menu volume")
	Profile.settings.menu_sound = level
	menu.free()


func menu_controls() -> void:
	var menu: Menu = preload("res://menu/menu.tscn").instantiate()
	root.add_child(menu)
	var sound := menu.sound
	var playlist := sound.music
	menu.choose("Start")
	menu.choose("Options")
	menu.choose("Audio")
	expect(menu.page=="Audio" and menu.items.size()==8,"Options/Audio")
	menu.focus_index(1)
	for i in [1,2,3,4,5,6,7,8,9,0]:
		menu.adjust(1)
		playlist.advance(.31)
		expect(Profile.settings.track_song==i and playlist.current==(i if i else Playlist.auto_theme(Profile.track,Profile.cup().series if Profile.is_cup() else -1)),"Preview "+str(i))
		expect(menu.row(1).contains(Playlist.TITLES[i]),"Title "+str(i))
	menu.adjust(1)
	playlist.advance(.145)
	expect(playlist.next==1 and absf(playlist.decks[0].volume_db-playlist.decks[1].volume_db)<.1,"Preview equal power")
	menu.adjust(-1)
	playlist.advance(.36)
	for i in 12:
		menu.adjust(-1)
		playlist.advance(.027)
	playlist.advance(.42)
	expect(playlist.current==Profile.settings.track_song and playlist.next<0,"Fast track selection")
	menu.focus_index(0)
	menu.adjust(-10)
	expect(playlist.current<0 and playlist.tracks.is_empty(),"Mute playlist")
	menu.adjust(4)
	expect(playlist.current==Profile.settings.track_song,"Restore track")
	for i in [2,3,4,5,6]:
		menu.focus_index(i)
		var key: String = menu.AUDIO_KEYS[i]
		var normal: int = Profile.settings[key]
		menu.adjust(-10)
		expect(Sound.level(key)==Sound.QUIET and menu.row(i).contains("Off"),"Mute "+key)
		var old := sound.fx_index
		if i==5: sound.play("ring")
		if i==2: sound.play("ok")
		expect(sound.fx_index==old and not sound.preview.playing,"No muted preview "+key)
		menu.adjust(10)
		expect(Sound.level(key)>-3. and menu.row(i).contains("100 %"),"Max "+key)
		if i in [3,4]: expect(sound.preview.playing,"Audible "+key)
		menu.adjust(normal-10)
	menu.back()
	playlist.advance(.32)
	expect(menu.page=="Options" and playlist.current==0 and not sound.preview.playing,"Back to garage edit")
	menu.back()
	menu.choose("Single Player")
	menu.choose("Quick Race")
	menu.choose("Easy")
	expect(menu.page=="Car","Garage")
	var key := InputEventKey.new()
	key.keycode = KEY_V
	key.pressed = true
	menu._input(key)
	expect(sound.preview_model==0 and sound.preview_idle.playing and sound.preview_intake.playing and sound.preview.stream is AudioStreamSynchronized,"V previews car motor")
	var old_voice := sound.preview
	menu.highlight(1)
	expect(sound.release_voices.size()==3 and old_voice in sound.release_voices and old_voice.playing,"Motor handed to release fade")
	sound.release_tween.custom_step(.11)
	sound.release_tween.custom_step(.01)
	expect(not old_voice.playing,"Retired motor stops after fade")
	expect(not sound.preview.playing and not sound.preview_idle.playing and sound.preview_model<0,"Cancel when browsing")
	menu._input(key)
	expect(not sound.preview.playing,"Locked model excluded")
	menu.highlight(0)
	var rt := InputEventJoypadMotion.new()
	rt.axis = JOY_AXIS_TRIGGER_RIGHT
	rt.axis_value = .82
	menu._input(rt)
	var start := sound.preview_tween
	rt.axis_value = .98
	menu._input(rt)
	expect(sound.preview_model==0 and sound.preview_tween==start,"Gamepad press once")
	rt.axis_value = .01
	menu._input(rt)
	rt.axis_value = .88
	menu._input(rt)
	expect(sound.preview_tween!=start,"RT release resets")
	menu.change_group(1)
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = menu.engine_zone().get_center()
	mouse.pressed = true
	menu._input(mouse)
	expect(sound.preview_model==1 and not menu.showroom.drag,"Click previews selected car")
	menu.back()
	expect(sound.preview_model<0 and not sound.preview.playing,"Cancel on exit")
	Seating.begin(Seating.KEYBOARD,[7,9])
	Seating.join(7)
	Profile.players = 2
	menu.slot = 1
	menu.show_page("Car",1)
	rt.device = 9
	menu._input(rt)
	menu._input(key)
	expect(not sound.preview.playing,"Only the choosing player may trigger the garage sound")
	rt.device = 7
	menu._input(rt)
	expect(sound.preview_model==1,"RT from the choosing player")
	sound.cancel_preview()
	menu._input(mouse)
	expect(sound.preview_model==1,"Mouse can audition any occupied seat")
	Seating.clear()
	Profile.players = 1
	menu.free()
	Profile.settings.track_song = 0


func auditions() -> void:
	var menu: Menu = preload("res://menu/menu.tscn").instantiate()
	root.add_child(menu)
	var sound := menu.sound
	menu.choose("Start")
	menu.choose("Options")
	menu.choose("Audio")
	menu.focus_index(5)
	var original := Profile.settings.duplicate()
	await process_frame
	for i in [3,4]:
		menu.focus_index(i)
		menu.adjust(-1)
		var playing := sound.preview.get_stream_playback()
		menu.adjust(1)
		expect(playing!=null and playing==sound.preview.get_stream_playback(),"Dragging keeps the same playback "+menu.AUDIO[i])
		sound.audio_preview(menu.audio_key(),true)
		expect(playing!=sound.preview.get_stream_playback(),"A deliberate preview starts a new take "+menu.AUDIO[i])
	var button := menu.buttons[5] as Button
	var area := button.get_global_rect()
	var arrow := InputEventMouseButton.new()
	arrow.button_index = MOUSE_BUTTON_LEFT
	arrow.pressed = true
	arrow.position = area.position+Vector2(45.,area.size.y*.5)
	menu._input(arrow)
	expect(menu.cursor==5 and Profile.settings==original,"Audio label selects without changing the level")
	arrow.position.x = area.position.x+Menu.AUDIO_LEFT
	menu._input(arrow)
	expect(Profile.settings.signals==original.signals-1,"Left arrow lowers ring volume")
	arrow.position.x = area.end.x-25.
	menu._input(arrow)
	expect(Profile.settings==original and button.accessibility_name==menu.row(5),"Right arrow restores volume and accessible label")
	var v := InputEventKey.new()
	v.pressed = true
	v.keycode = KEY_V
	var first := sound.fx_index
	menu._input(v)
	expect(sound.demo!=null and sound.effects[first].stream==sound.sample("ring"),"Audition starts with one pickup")
	v.echo = true
	menu._input(v)
	expect(sound.fx_index==(first+1)%sound.effects.size(),"Preview ignores keyboard repeat")
	var running := sound.demo
	sound.demo.custom_step(.573)
	expect(sound.effects[sound.fx_index-1].stream==sound.sample("ring"),"Second sample starts a fresh line")
	sound.demo.custom_step(.151)
	expect(sound.effects[sound.fx_index-1].stream==sound.sample("chain"),"Preview uses actual chain sample")
	expect(is_equal_approx(sound.effects[sound.fx_index-1].pitch_scale,1.),"Preview and race pitch agree")
	menu.navigate(1)
	expect(not running.is_valid() and sound.demo==null,"Changing row cancels outstanding ring sequence")
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = .77
	menu._input(trigger)
	var start := sound.demo
	trigger.axis_value = .93
	menu._input(trigger)
	expect(start!=null and start==sound.demo,"Holding RT starts menu audition once")
	trigger.axis_value = 0.
	menu._input(trigger)
	expect(not menu.rev_held and original==Profile.settings,"Auditions leave levels alone")
	menu.focus_index(5)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = menu.audition_zone().get_center()
	click.pressed = true
	menu._input(click)
	expect(sound.demo!=null and sound.effects[sound.fx_index-1].stream==sound.sample("ring"),"Click to audition")
	menu.focus_index(6)
	click.position = menu.audio_meter().get_center()
	menu._input(click)
	expect(menu.volume_drag and Profile.settings.menu_sound==5,"Click on volume scale")
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.position = menu.audio_meter().position-Vector2(45.,0.)
	menu._input(drag)
	expect(Profile.settings.menu_sound==0 and Profile.settings.signals==original.signals,"Volume drag clamps at zero, no crosstalk")
	click.pressed = false
	menu._input(click)
	expect(not menu.volume_drag,"Mouse up outside the scale")
	first = sound.fx_index
	sound.play("ring")
	expect(sound.fx_index!=first,"Silent interface still allows pickups")
	var next := sound.nav_index
	sound.confirm_race()
	sound.play("ok")
	expect(sound.nav_index==next and not root.has_node("RaceConfirmation"),"Muted navigation and load confirmation")
	Profile.settings.menu_sound = 4
	Profile.settings.signals = 0
	first = sound.fx_index
	sound.play("ring")
	sound.play("back")
	expect(sound.fx_index==first and sound.nav_index!=next,"Silent pickups still allow navigation")
	Profile.settings.signals = original.signals
	var pad := InputEventJoypadButton.new()
	pad.device = 5
	pad.pressed = true
	pad.button_index = JOY_BUTTON_DPAD_RIGHT
	menu._input(pad)
	expect(Profile.settings.menu_sound==5,"Volume responds on press")
	menu._process(.27)
	expect(Profile.settings.menu_sound==5,"Delay before repeating")
	menu._process(.09)
	expect(Profile.settings.menu_sound==6,"Hold D-pad to raise volume")
	for i in 12: menu._process(.13)
	expect(Profile.settings.menu_sound==10 and menu.volume_direction==0 and sound.nav_key!="locked","Hold stops at 100 percent")
	pad.pressed = false
	menu._input(pad)
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = -.87
	menu._input(stick)
	menu._process(.42)
	expect(Profile.settings.menu_sound==8,"Hold stick to lower volume")
	stick.axis_value = 0.
	menu._input(stick)
	menu._process(.55)
	expect(Profile.settings.menu_sound==8 and not menu.volume_direction,"Release stops volume changes")
	menu.focus_index(1)
	var song: int = Profile.settings.track_song
	pad.pressed = true
	menu._input(pad)
	menu._process(.8)
	expect(Profile.settings.track_song==wrapi(song+1,0,Playlist.TITLES.size()) and not menu.volume_direction,"Song selection takes one step")
	var arrow_key := InputEventKey.new()
	arrow_key.keycode = KEY_RIGHT
	arrow_key.pressed = true
	arrow_key.echo = true
	menu._input(arrow_key)
	expect(Profile.settings.track_song==wrapi(song+1,0,Playlist.TITLES.size()),"Holding right does not scan all songs")
	menu.focus_index(6)
	Profile.settings.menu_sound = 10
	menu._input(arrow_key)
	expect(sound.nav_key!="locked","Keyboard repeat is quiet at the end of the slider")
	Profile.settings.merge(original,true)
	menu.back()
	sound.confirm_race()
	menu.free()
	var transition := root.get_node_or_null("RaceConfirmation") as AudioStreamPlayer
	expect(transition!=null and transition.playing,"Loading confirmation survives menu removal")
	var until := Time.get_ticks_msec()+1500
	while is_instance_valid(transition) and Time.get_ticks_msec()<until:
		await create_timer(.025).timeout
	expect(not is_instance_valid(transition),"One-shot confirmation cleans itself up")


func dynamics() -> void:
	var sound := Sound.new()
	root.add_child(sound)
	var d := Driver.new(Course.new(7),0,0,true,true)
	d.rig = Vehicle.new()
	root.add_child(d.rig)
	d.rig.build(0,-1,false)
	d.cue.connect(sound.play.bind(0))
	d.rig.position = Vector3(0.,25.,0.)
	var entries := [d]
	sound.start(7,entries,PackedVector3Array(),PackedVector3Array([Vector3.ZERO]),-11.)
	var box := sound.gearboxes[0]
	const DT := 1./120.
	for i in 36: sound.drive(entries,DT)
	var exhaust := sound.motors[0].stream as AudioStreamSynchronized
	expect(exhaust.get_sync_stream_volume(1)<= -70.,"No throttle layer at rest")
	expect(sound.idles[0].volume_db> -25. and sound.motors[0].volume_db< -60.,"Rest on grid")
	for k in 6:
		d.collect(k)
		var last := sound.effects[sound.fx_index-1]
		var clip := "ring" if k==0 else ("chain_alt" if k==5 else "chain")
		expect(is_equal_approx(last.pitch_scale,1.),"Klarspur keeps a stable pitch at ring %d"%k)
		expect(last.stream==sound.sample(clip),"Chain attack "+str(k))
		for i in 15: sound.drive(entries,DT)
	d.flight = .3
	d.cue.emit("ring")
	expect(sound.effects[sound.fx_index-1].stream==sound.sample("link") and box.ring_step==4,"Rotation cue is not a ring")
	d.flight = -1.
	for i in 68: sound.drive(entries,DT)
	d.collect(7)
	expect(box.ring_step==0 and not box.ring_alternate,"Reset ring counter and attack")
	for k in 7:
		for i in 9: sound.drive(entries,DT)
		d.surge = 1. if k in [1,2,4] else 0.
		var prev := sound.fx_index
		d.collect(k+8)
		var cue := sound.effects[sound.fx_index-1]
		var short := "rush_alt" if k in [4,6] else "rush"
		expect(cue.stream==sound.sample(short) and cue.bus==sound.signal_channels[0],"Boost line timbre "+str(k))
		expect(is_equal_approx(cue.pitch_scale,1.) and cue.stream.get_length()<.1,"Fast line stays short and in tune, including bonus rings")
		d.collect(k+8)
		expect(sound.fx_index==(prev+1)%sound.effects.size(),"Each physical ring gives a single cue")
	for i in 65: sound.drive(entries,DT)
	d.collect(15)
	expect(sound.effects[sound.fx_index-1].stream==sound.sample("ring") and box.ring_step==0,"New line restarts at single pickup")
	d.speed = 63.
	d.input.gas = 1.
	for i in 86: sound.drive(entries,DT)
	expect(sound.idles[0].volume_db<= -70. and sound.motors[0].volume_db> -25.,"Weight transfers to engine")
	expect(exhaust.get_sync_stream_volume(1)> -9. and is_equal_approx(sound.motors[0].pitch_scale,box.engine_rate()),"Low exhaust under load")
	var intake_on := sound.intakes[0].volume_db
	var air_rate := sound.intakes[0].pitch_scale
	expect(air_rate>.92 and air_rate<1.075 and air_rate<sound.motors[0].pitch_scale,"Intake in a narrower register")
	d.input.gas = 0.
	for i in 48: sound.drive(entries,DT)
	var intake_off := sound.intakes[0].volume_db
	print("Intake at 63 m/s, dB, loaded / overrun: %.2f / %.2f"%[intake_on,intake_off])
	expect(intake_off<intake_on-8. and intake_on<sound.motors[0].volume_db,"Airflow follows the pedal")
	expect(exhaust.get_sync_stream_volume(1)< -36. and sound.motors[0].volume_db> -28.,"Lift off with crank still turning")
	d.input.gas = 1.
	d.drift = true
	d.slide = .93
	for i in 36: sound.drive(entries,DT)
	expect(sound.slides[0].volume_db> -23. and sound.scrubs[0].volume_db> -27.,"Skid layers")
	d.cue.emit("boost")
	var first := sound.fx_index
	d.cue.emit("boost")
	expect(first==sound.fx_index and sound.effects[first-1].stream==sound.sample("boost"),"No duplicate valve")
	for i in 31: sound.drive(entries,DT)
	d.cue.emit("boost")
	expect(sound.effects[sound.fx_index-1].stream==sound.sample("pulse"),"Feathered ignition")
	d.pad_time = .56
	d.cue.emit("boost")
	expect(sound.effects[sound.fx_index-1].stream==sound.sample("strip"),"Separate pad sound")
	d.pad_time = 0.
	d.boosting = true
	d.boost_ratio = .7
	for i in 32: sound.drive(entries,DT)
	expect(sound.spools[0].volume_db> -23.,"Metered boost")
	d.boosting = false
	d.boost_ratio = 0.
	sound.drive(entries,DT)
	expect(sound.effects[sound.fx_index-1].stream==sound.sample("release"),"Boost release")
	d.speed = 0.
	d.slide = 0.
	d.drift = false
	d.reverse_speed = 11.
	d.input.gas = 0.
	d.input.brake = 1.
	for i in 132: sound.drive(entries,DT)
	expect(sound.gears[0].volume_db> -20. and sound.slides[0].volume_db< -72.,"Reverse gear, no drift")
	d.reverse_speed = 0.
	d.input.brake = 0.
	d.rig.position.y = -62.
	var transitions := 0
	for i in 121:
		sound.drive(entries,DT)
		if sound.space.crossing: transitions += 1
	expect(transitions==1 and sound.muffler.cutoff_hz<8200. and sound.landmark.volume_db>sound.habitat.volume_db+15.,"Water entry")
	d.rig.position.y = 56.
	for i in 125: sound.drive(entries,DT)
	expect(not sound.space.submerged and sound.muffler.cutoff_hz>17800. and sound.habitat.volume_db>sound.landmark.volume_db+21.,"Surface")
	var place := Space.new()
	place.setup(5,PackedVector3Array(),PackedVector3Array([Vector3(32.,0.,0.)]),0.)
	d.rig.position = Vector3.ZERO
	for i in 97: place.update(entries,1,DT)
	expect(place.pan>.54,"Waterfall right")
	d.rig.position.x = 64.
	for i in 97: place.update(entries,1,DT)
	expect(place.pan<-.54,"Waterfall left")
	sound.free()
	d.rig.free()


func contacts_and_lights() -> void:
	var sound := Sound.new()
	root.add_child(sound)
	var course := Course.new(3)
	var drivers := [Driver.new(course,0,1,true,true),Driver.new(course,1,3,true,true)]
	for d: Driver in drivers:
		d.rig = Vehicle.new()
		root.add_child(d.rig)
		d.rig.build(d.model,-1,false)
		d.cue.connect(sound.play.bind(d.slot))
	sound.start(3,drivers)
	var road := AudioServer.get_bus_index(sound.bus)
	var master := AudioServer.get_bus_volume_db(0)
	for key in ["count","go"]:
		sound.play(key)
		var pulse := sound.effects[sound.fx_index-1]
		expect(pulse.bus==sound.output and pulse.stream==sound.sample(key),"Dry global start "+key)
		expect(is_equal_approx(pulse.pitch_scale,1.),"Countdown cue at original pitch "+key)
		var db := AudioServer.get_bus_volume_db(road)
		expect(db< -2. and is_equal_approx(AudioServer.get_bus_volume_db(0),master),"Room for "+key)
		for i in 72: sound.drive(drivers,1./120.)
		expect(is_zero_approx(AudioServer.get_bus_volume_db(road)),"Recovered after "+key)
	var saved: int = Profile.settings.signals
	Profile.settings.signals = 0
	sound.play("go")
	expect(is_zero_approx(AudioServer.get_bus_volume_db(road)),"Muted lamp does not duck engines")
	Profile.settings.signals = saved
	for k in 5:
		var key: String = ["brush","bump","crumple","tap","barrier"][k]
		var closing: float = [3.,10.,17.,3.,15.][k]
		var first := k%2
		var other := 1-first
		var before := sound.fx_index
		for d: Driver in drivers: d.collision = 0.
		drivers[first].hit(0.,1.,other if k<3 else -1,Vector2(.6,.7),closing)
		if k<3: drivers[other].hit(0.,-1.,first,Vector2(-.6,-.7),closing)
		expect(sound.fx_index==before+1,"One local effect, "+key)
		var hit := sound.effects[sound.fx_index-1]
		var outlet: String = sound.bus if k<3 else sound.channels[first]
		expect(hit.stream==sound.sample(key) and hit.bus==outlet,"Collision routing "+key)
		if k<3: expect(hit.pitch_scale<1.035,"Shared body weight "+key)
		for i in 38: sound.drive(drivers,1./120.)
	sound.free()
	for d: Driver in drivers: d.rig.free()


func impact_sides() -> void:
	var course := Course.new(3)
	var drivers := [Driver.new(course,0,1,true,true),Driver.new(course,1,3,false,true)]
	var sound := Sound.new()
	root.add_child(sound)
	for d: Driver in drivers:
		d.rig = Vehicle.new()
		root.add_child(d.rig)
		d.rig.build(d.model,-1,false)
	drivers[0].cue.connect(sound.play.bind(0))
	sound.start(3,drivers)
	var own: Driver = drivers[0]
	var left := sound.impact_sides[0]
	var right := sound.impact_sides[1]
	expect(left!=right and sound.channels[0]==sound.bus,"Side contacts have their own sends")
	for side in [-1,1]:
		var side_bus := left if side<0 else right
		var idx := AudioServer.get_bus_index(side_bus)
		var pan := AudioServer.get_bus_effect(idx,0) as AudioEffectPanner
		expect(pan.pan*side>.32 and AudioServer.get_bus_send(idx)==sound.bus,"Contact direction "+str(side))
		var last_gain := -80.
		for i in 3:
			var key: String = ["brush_side","bump_side","crumple_side"][i]
			var next := sound.fx_index
			own.collision = 0.
			own.hit(0.,0.,1,Vector2(side,.23),[3.,10.,17.][i])
			var effect := sound.effects[next]
			expect(effect.stream==sound.sample(key) and effect.bus==side_bus,"Flank hit "+key)
			expect(effect.volume_db>last_gain and sound.motors[0].bus==sound.bus,"Increasing force, centred engine "+key)
			last_gain = effect.volume_db
			own.hit(0.,0.,1,Vector2(side,.14),15.)
			expect(sound.fx_index==next+1,"Do not retrigger one contact")
	own.collision = 0.
	own.hit(0.,0.,1,Vector2(.08,-1.),10.)
	var head_on := sound.effects[sound.fx_index-1]
	expect(head_on.bus==sound.bus and head_on.stream==sound.sample("bump"),"Central bumper hit")
	own.collision = 0.
	own.hit(0.,0.,1,Vector2(-.83,1.),17.)
	var corner := sound.effects[sound.fx_index-1]
	expect(corner.bus==left and corner.stream==sound.sample("crumple"),"Corner stays directional without side scrape")
	sound.free()
	for d in drivers: d.rig.free()


func canopy() -> void:
	var animal:=Sound.Predator.new()
	var cam:=Camera3D.new()
	root.add_child(cam)
	var d:=Driver.new(Course.new(57),0,16,true,true)
	var memory:=[]
	for i in 3:
		var s:=Sound.new()
		root.add_child(s)
		s.start(d.course.id,[d])
		animal.voice=i
		animal.calls=0
		animal.bites=0
		s.bind_hunt(animal)
		expect(not s.bellow.stream in memory,"Individual animal per jump")
		memory.append(s.bellow.stream)
		expect(s.bellow.stream.get_length()>1.8 and s.bellow.stream.loop_mode==AudioStreamWAV.LOOP_DISABLED,"Natural bellow tail")
		expect(s.jaws.stream.get_length()<.61 and s.jaws.stream.loop_mode==AudioStreamWAV.LOOP_DISABLED,"One tooth strike")
		animal.snout=Vector3(40.,1.,-82.)
		animal.calls+=1
		s.hunt(animal,[cam],.01)
		expect(s.bellow.playing and s.dino_bearing.pan>.17 and not s.jaws.playing,"One nearby call to the right")
		var level:=s.bellow.volume_db
		animal.snout=Vector3(-6.,2.,-3.)
		animal.bites+=1
		s.hunt(animal,[cam],.24)
		expect(s.dino_bearing.pan<-.35 and s.jaws.playing and s.bellow.volume_db>level,"Approach and left bite")
		s.pause(true)
		expect(s.bellow.stream_paused and s.jaws.stream_paused,"Pauses on both voices")
		s.pause(false)
		s.jaws.stop()
		s.hunt(animal,[cam],.12)
		expect(not s.jaws.playing,"No second bite")
		s.bellow.stop()
		animal.calls+=1
		animal.snout=Vector3(0.,0.,-333.)
		s.hunt(animal,[cam],.25)
		expect(not s.bellow.playing,"No calls across the map")
		var saved:int=Profile.settings.ambience
		Profile.settings.ambience=0
		animal.snout=Vector3(0.,0.,-18.)
		animal.calls+=1
		animal.bites+=1
		s.hunt(animal,[cam],.25)
		expect(not s.bellow.playing and not s.jaws.playing,"Obey ambient volume")
		Profile.settings.ambience=saved
		s.free()
	cam.free()


func silence() -> Array[WeakRef]:
	var final_loops: Array[WeakRef] = []
	var d := Driver.new(Course.new(4),0,1,true,true)
	d.rig = Vehicle.new()
	root.add_child(d.rig)
	d.rig.build(1,-1,false)
	for option in ["ambience","vehicle_sound","sound"]:
		Profile.settings[option] = 0
		var sound := Sound.new()
		root.add_child(sound)
		sound.start(4,[d])
		sound.drive([d],.04)
		if option=="sound":
			expect(sound.effects.is_empty() and not sound.wind,"No SFX sources when muted")
		elif option=="ambience":
			expect(not sound.habitat.playing and not sound.landmark.playing and not sound.wind.playing and sound.idles[0].playing,"Muted scenery")
		else:
			expect(sound.impact_sides.is_empty(),"No panners for silent cars")
			expect(not sound.motors[0].playing and sound.motors[0].stream==null and not sound.road.playing and not sound.idles[0].playing and sound.habitat.playing,"Muted vehicle loops")
		expect(sound.music.current>0,"Independent score")
		# Include the score decks, which are nested under the playlist.
		for player in sound.find_children("*","AudioStreamPlayer",true,false):
			if player.playing and player.stream:
				final_loops.append(weakref(player.stream))
		Profile.settings[option] = 8
		sound.free()
	d.rig.free()
	return final_loops


func run() -> void:
	var channels := AudioServer.bus_count
	content()
	pcm_loops()
	score()
	garage_music()
	await native_loops()
	dynamics()
	contacts_and_lights()
	impact_sides()
	navigation()
	menu_controls()
	await auditions()
	canopy()
	var final_loops := silence()
	# Stopping a player queues its retirement on the audio thread. A frame
	# timer can inherit time from the expensive work before silence(). Wait
	# for the actual streams to go away, even under a busy release build.
	var until := Time.get_ticks_msec()+1500
	expect(not final_loops.is_empty(),"Monitored live streams before shutdown")
	while final_loops.any(func(ref: WeakRef) -> bool: return ref.get_ref()!=null):
		if Time.get_ticks_msec()>=until: break
		OS.delay_msec(3)
		await process_frame
	expect(final_loops.all(func(ref: WeakRef) -> bool: return ref.get_ref()==null),"Audio mixer released every final loop")
	expect(channels==AudioServer.bus_count,"No extra mixer buses")
	print(checks," audio content and routing checks, ",failures," failures")
	Profile.close_game(self,int(failures>0))
