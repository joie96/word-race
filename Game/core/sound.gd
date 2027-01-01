extends Node
## One dry output for score and cues, with an acoustic submix for the
## engines, tyres and nearby vehicles. Each race owns and retires its buses.
const Profile = preload("res://core/profile.gd")
const Gearbox = preload("res://core/gearbox.gd")
const Driver = preload("res://race/driver.gd")
const Space = preload("res://core/acoustic_space.gd")
const Predator = preload("res://world/predator.gd")
const Playlist = preload("res://core/playlist.gd")
const TRIM := {
	"move":-14.7,"ok":-12.4,"back":-12.8,"adjust":-16.2,"section":-13.1,"locked":-13.6,
	"count":-8.8,"go":-8.1,"finish":-8.6,"lap":-11.3,
	"ring":-11.4,"chain":-11.8,"chain_alt":-11.8,"rush":-12.1,"rush_alt":-12.1,
	"wheel":-10.7,"trick":-10.6,"link":-12.2,"surge":-8.2,
	"boost":-11.4,"pulse":-14.1,"fall":-9.8,"strip":-10.7,"release":-16.,"launch":-12.3,"dive":-9.5,
	"shift":-21.8,"quickshift":-22.6,"clutch":-21.4,"down":-22.,"crackle":-17.7,"bypass":-15.9,"pass":-10.2,
	"brush":-9.1,"bump":-8.2,"crumple":-8.4,"brush_side":-9.4,"bump_side":-8.5,"crumple_side":-8.6,
	"barrier":-9.3,"tap":-11.7,"pylon":-10.8,"thud":-9.6,
	"field":-9.3,"land":-7.7,"settle":-10.2,"crash":-6.1
}
const INTERFACE := ["move","ok","adjust","section","back","locked"]
const PICKUPS := ["ring","chain","chain_alt","rush","rush_alt"]
const CUES := PICKUPS+["wheel","trick","link","surge","count","go","finish","lap"]+INTERFACE
const RING_WINDOW := .50
# Klarspur alternates attacks after five gates without changing pitch.
const RING_RUN := 5
const PCM_CYCLE := 4.
const QUIET := -80.
# Extra presence for the powertrain only, including the garage preview.
const ENGINE_GAIN := 1.8
const RIVAL_TRIM := -4.7

# One spatial voice per computer car. Its position on the stereo stage is
# independent of the camera boom. The same car stays one source even when
# two adjacent players can both hear it.
class TrafficVoice:
	var idle: AudioStreamPlayer
	var motor: AudioStreamPlayer
	var wake: AudioStreamPlayer
	var pan := AudioEffectPanner.new()
	var listener := -1
	var level := 0.
	var doppler := 1.

var music: Playlist
var effects: Array[AudioStreamPlayer] = []
var navigation: Array[AudioStreamPlayer] = []
var nav_index := 0
var nav_stamp := -1000
var nav_key := ""
var demo: Tween
var motors: Array[AudioStreamPlayer] = []
var idles: Array[AudioStreamPlayer] = []
var intakes: Array[AudioStreamPlayer] = []
var slides: Array[AudioStreamPlayer] = []
var scrubs: Array[AudioStreamPlayer] = []
var gears: Array[AudioStreamPlayer] = []
var rails: Array[AudioStreamPlayer] = []
var spools: Array[AudioStreamPlayer] = []
var gearboxes: Array[Gearbox] = []
var rivals: Array[TrafficVoice] = []
var seat_pan := PackedFloat32Array()
var group_trim := 0.
var field: Array = []
var wind: AudioStreamPlayer
var road: AudioStreamPlayer
var tread: AudioStreamPlayer
var voltage: AudioStreamPlayer
var habitat: AudioStreamPlayer
var landmark: AudioStreamPlayer
var fx_index := 0
var muted := false
var stopped := false
var acoustics: AudioEffectReverb
var muffler: AudioEffectLowPassFilter
var output := "Master"
var bus := "Master"
var channels: Array[String] = []
var signal_channels: Array[String] = []
var impact_sides: Array[String] = []
var direction: AudioEffectPanner
var scenery := "Master"
var buses: Array[String] = []
var space := Space.new()
var wetness := 0.
var terrain := 0.
var bellow: AudioStreamPlayer
var jaws: AudioStreamPlayer
var dino_bearing: AudioEffectPanner
var call_tick:=0
var bite_tick:=0
var split_trim := 0.
var light_time := 0.
var light_cut := 0.
var stems := {}
var rng := RandomNumberGenerator.new()
var preview: AudioStreamPlayer
var preview_tween: Tween
var preview_idle: AudioStreamPlayer
var preview_intake: AudioStreamPlayer
var preview_model := -1
var ring_preview_stamp := -1000
var release_voices: Array[AudioStreamPlayer] = []
var release_tween: Tween


func stop_audio() -> void:
	muted = true
	cancel_preview()
	if release_tween: release_tween.kill()
	if music: music.shutdown()
	for source in get_children():
		if source is AudioStreamPlayer or source is AudioStreamPlayer3D:
			source.stop()
			source.stream = null
	stems.clear()
	field.clear()
	for i in range(buses.size()-1,-1,-1):
		var slot := AudioServer.get_bus_index(buses[i])
		if slot>0: AudioServer.remove_bus(slot)
	buses.clear()
	acoustics = null
	muffler = null
	direction = null
	bus = "Master"
	output = "Master"


func _exit_tree() -> void:
	stop_audio()


func sample(key: String) -> AudioStream:
	if stems.has(key): return stems[key]
	var ext := ".ogg" if key.begins_with("site") or key.begins_with("habitat") else ".wav"
	var stream := load("res://assets/audio/"+key+ext) as AudioStream
	stems[key] = stream
	return stream


static func level(key: String) -> float:
	var master: int = Profile.settings.sound
	if not master: return QUIET
	if key=="sound": return linear_to_db(master*.1)
	var amount: int = Profile.settings[key]
	if not amount: return QUIET
	return linear_to_db(float(master*amount)/80.)


static func gain(value: float) -> float:
	return linear_to_db(maxf(.0001,value))


func looped_stream(key: String) -> AudioStream:
	var stream := sample(key)
	if stream is AudioStreamOggVorbis and not stream.loop:
		stream.loop = true
	elif stream is AudioStreamWAV and stream.loop_mode==AudioStreamWAV.LOOP_DISABLED:
		# The 4.8 WAV mixer can sample the frame at loop_end while wrapping.
		# Give it a copy of frame zero just outside the active cycle. Keep
		# all 176400 frames and the exact rate, including in the stereo pair.
		assert(stream.format==AudioStreamWAV.FORMAT_16_BITS)
		var stride := 4 if stream.stereo else 2
		var pcm: PackedByteArray = stream.data
		var end := pcm.size()/stride
		pcm.append_array(pcm.slice(0,stride))
		stream.data = pcm
		stream.loop_begin = 0
		stream.loop_end = end
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream


func new_bus(label: String,send: String,effects_list: Array) -> String:
	var name_tag := "WR %d %s"%[get_instance_id(),label]
	var slot := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(slot,name_tag)
	AudioServer.set_bus_send(slot,send)
	for effect in effects_list:
		AudioServer.add_bus_effect(slot,effect)
	buses.append(name_tag)
	return name_tag


func routing(track: int,seats: int) -> void:
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.6
	limiter.release = .073
	output = new_bus("Mix","Master",[limiter])
	if track<0: return
	acoustics = AudioEffectReverb.new()
	acoustics.room_size = .41 if track in [0,2,4] else .626
	acoustics.predelay_msec = 24.
	acoustics.predelay_feedback = .182
	acoustics.damping = .561
	acoustics.dry = 1.
	acoustics.wet = .028
	muffler = AudioEffectLowPassFilter.new()
	muffler.cutoff_hz = 18400.
	muffler.resonance = .5
	bus = new_bus("Road",output,[muffler,acoustics])
	direction = AudioEffectPanner.new()
	scenery = new_bus("Scenery",output,[direction])
	# Use the actual contact side. Dedicated sends keep an overlapping hit
	# from moving the engine, rails or a previous impact across the mix.
	if seats==1 and Profile.settings.vehicle_sound:
		for side in [-1,1]:
			var bearing := AudioEffectPanner.new()
			bearing.pan = .39*side
			impact_sides.append(new_bus("Body %d"%side,bus,[bearing]))
	for i in seats:
		if seats==1:
			channels.append(bus)
			signal_channels.append(output)
			continue
		var place := Profile.screen_rect(seats,i)
		var pan := AudioEffectPanner.new()
		# Gentle separation follows the displayed seat. The full-width
		# third viewport stays central. Stacked seats get a small bias.
		pan.pan = (place.get_center().x-.5)*1.44
		if seats==2 and not Profile.settings.vertical: pan.pan = -.15 if i==0 else .15
		seat_pan.append(pan.pan)
		channels.append(new_bus("Seat %d"%(i+1),bus,[pan]))
		# Let a collected ring follow its owner without inheriting the
		# vehicle reverb or low pass. Global countdown cues stay centered.
		var signal_pan := AudioEffectPanner.new()
		signal_pan.pan = pan.pan
		signal_channels.append(new_bus("Cues %d"%(i+1),output,[signal_pan]))


func player(send: String) -> AudioStreamPlayer:
	var source := AudioStreamPlayer.new()
	add_child(source)
	source.bus = send
	source.volume_db = QUIET
	return source


func loop(key: String,db: float,pitch := 1.,offset := 0.,send := "") -> AudioStreamPlayer:
	var source := player(bus if send=="" else send)
	# Race volume controls are read when entering a circuit. Disabled
	# groups never start a decoder, regardless of split-screen seat count.
	var ambient := key=="wind" or key.begins_with("site") or key.begins_with("habitat")
	if level("ambience" if ambient else "vehicle_sound")<=QUIET: return source
	source.stream = looped_stream(key)
	source.pitch_scale = pitch
	source.volume_db = db
	source.play(fposmod(offset,PCM_CYCLE if source.stream is AudioStreamWAV else source.stream.get_length()))
	return source


func exhaust_stream(bank: int) -> AudioStreamSynchronized:
	# Two separately started players drift when a quiet layer is skipped or
	# a shift falls on a mixer boundary. One transport keeps both collectors
	# sample-aligned. Each car owns its gains, only the PCM is shared.
	var pair := AudioStreamSynchronized.new()
	pair.stream_count = 2
	pair.set_sync_stream(0,looped_stream("motor%d"%bank))
	pair.set_sync_stream(1,looped_stream("header%d"%bank))
	pair.set_sync_stream_volume(1,QUIET)
	return pair


func start(track := -1,drivers := [],cover := PackedVector3Array(),points := PackedVector3Array(),water := 0.,site := -1) -> void:
	muted = OS.get_cmdline_user_args().has("--silent") or (DisplayServer.get_name()=="headless" and not OS.get_cmdline_user_args().has("--mix"))
	if muted: return
	rng.seed = 183704 if Profile.testing else Time.get_ticks_usec()
	field.assign(drivers)
	var seats := 0
	for d: Driver in drivers:
		if d.human: seats += 1
	var score_only: bool = track>=0 and Profile.settings.sound==0
	routing(-1 if score_only else track,seats)
	music = Playlist.new()
	add_child(music)
	var physical := track
	if track>=0 and not drivers.is_empty(): physical=drivers[0].course.track_id
	var championship := Profile.cup().series if track>=0 and Profile.is_cup() else -1
	music.setup(physical,output,championship)
	if score_only: return
	# Navigation remains available while all race voices are paused.
	for i in 3: navigation.append(player(output))
	for i in (18 if track>=0 else 4): effects.append(player(output))
	if track<0:
		for key in INTERFACE: sample(key)
		preview = player(output)
		preview_idle = player(output)
		preview_intake = player(output)
		return
	if site<0: site=track
	space.setup(track,cover,points,water,site)
	if not drivers.is_empty() and Profile.settings.ambience:space.regions=Space.District.zones(drivers[0].course)
	split_trim = -gain(sqrt(float(seats)))-.43*(seats-1)
	for key in TRIM:
		if key in INTERFACE:
			if Profile.settings.menu_sound: sample(key)
		elif key in CUES:
			if Profile.settings.signals: sample(key)
		elif key=="dive":
			if space.marine and Profile.settings.ambience: sample(key)
		elif Profile.settings.vehicle_sound: sample(key)
	wind = loop("wind",QUIET)
	road = loop("road",QUIET)
	tread = loop("tread",QUIET)
	voltage = loop("voltage",QUIET)
	habitat = loop("habitat%02d"%track,level("ambience")-9.5,1.,0.,output)
	landmark = loop("site%d"%Space.LAYER[site],QUIET,1.,track*.73,scenery)
	for driver: Driver in field:
		var box := Gearbox.new(driver.model)
		var offset := driver.slot*.543
		gearboxes.append(box)
		var rate := box.engine_rate()
		if driver.human:
			var send := channels[driver.slot]
			idles.append(loop("idle%d"%box.bank,level("vehicle_sound")+split_trim+ENGINE_GAIN-27.,rate/.45,offset,send))
			var engine := player(send)
			if Profile.settings.vehicle_sound:
				engine.stream = exhaust_stream(box.bank)
				engine.pitch_scale = rate
				engine.play(fposmod(offset,PCM_CYCLE))
			motors.append(engine)
			intakes.append(loop("intake%d"%box.bank,QUIET,rate,offset,send))
			slides.append(loop("slide",QUIET,1.,offset,send))
			scrubs.append(loop("scrub",QUIET,1.,offset,send))
			gears.append(loop("mesh",QUIET,1.,offset,send))
			rails.append(loop("rail",QUIET,1.,offset,send))
			spools.append(loop("spool",QUIET,1.,offset,send))
		elif Profile.settings.vehicle_sound:
			var voice := TrafficVoice.new()
			var send := new_bus("Rival %d"%driver.slot,bus,[voice.pan])
			voice.idle = loop("idle%d"%box.bank,QUIET,rate/.45,offset,send)
			voice.motor = player(send)
			voice.motor.stream = exhaust_stream(box.bank)
			voice.motor.pitch_scale = rate
			voice.motor.play(fposmod(offset,PCM_CYCLE))
			voice.wake = player(send)
			voice.wake.stream = sample("pass")
			rivals.append(voice)


func adjust() -> void:
	if music: music.adjust()


func cancel_preview() -> void:
	if demo: demo.kill()
	demo = null
	if not preview: return
	if preview_tween: preview_tween.kill()
	preview_tween = null
	var channel := "vehicle_sound" if preview_model>=0 else "ambience"
	preview_model = -1
	if muted or level(channel)<=QUIET:
		if release_tween: release_tween.kill()
		for voice in release_voices: voice.stop()
		end_preview()
		return
	if not preview.playing: return
	# Hand an audible tail to a second, bounded set of players. Browsing a
	# model must immediately select the next one without clipping a rev.
	if release_tween: release_tween.kill()
	if release_voices.is_empty():
		for i in 3: release_voices.append(player(output))
	for voice in release_voices: voice.stop()
	var old: Array[AudioStreamPlayer] = [preview,preview_idle,preview_intake]
	preview = release_voices[0]
	preview_idle = release_voices[1]
	preview_intake = release_voices[2]
	release_voices = old
	release_tween = create_tween().set_parallel(true)
	for voice in release_voices:
		if voice.playing:
			release_tween.tween_property(voice,"volume_linear",0.,.084).set_trans(Tween.TRANS_SINE)
	release_tween.chain().tween_callback(end_release)
	music.duck_left = minf(music.duck_left,.085)


func end_release() -> void:
	for voice in release_voices:
		voice.stop()
		voice.stream = null


func rev_phase(t: float,box: Gearbox) -> void:
	var response := lerpf(.61,.85,box.mass_class)
	var fall := lerpf(.72,1.08,box.mass_class)
	var rising := smoothstep(.21,.21+response,t)
	var drop := smoothstep(1.13,1.13+fall,t)
	var top := .875+.009*sin(18.*t)+.005*sin(35.*t)
	box.pitch = lerpf(box.idle,box.redline,top*rising*(1.-drop))
	box.load = smoothstep(.14,.35,t)*(1.-smoothstep(1.03,1.31,t))
	box.tip_in = smoothstep(.13,.21,t)*(1.-smoothstep(.21,.56,t))
	var fade := smoothstep(0.,.062,t)*(1.-smoothstep(2.07,2.52,t))
	exhaust(box,level("vehicle_sound")+box.peak+gain(fade),0.,preview_idle,preview,preview_intake)


func rev_engine(model: int,short_demo := false) -> void:
	if muted or not preview: return
	cancel_preview()
	var amount := level("vehicle_sound")
	if amount<=QUIET or not Profile.licensed(model): return
	preview_model = model
	var box := Gearbox.new(model)
	# Reuse the exhaust crossfade and the selected car's actual rev range.
	# There are no virtual drivers or inputs connected to the race.
	preview.stream = exhaust_stream(box.bank)
	preview_idle.stream = looped_stream("idle%d"%box.bank)
	preview_intake.stream = looped_stream("intake%d"%box.bank)
	for voice in [preview,preview_idle,preview_intake]:
		voice.volume_db = QUIET
		voice.play()
	var duration := 1.42 if short_demo else 2.52
	music.accent(4.5,duration*.75)
	preview_tween = create_tween()
	preview_tween.tween_method(rev_phase.bind(box),0.,2.52,duration)
	preview_tween.tween_callback(end_preview)


func end_preview() -> void:
	preview_model = -1
	preview.stop()
	preview_idle.stop()
	preview_intake.stop()


func audio_preview(key: String,sequence := false) -> void:
	if muted or not preview: return
	# Keep the playhead when a slider moves. Only a deliberate audition
	# restarts the take. Changing rows cancels it in Menu.highlight().
	if not sequence and preview.playing and key in ["vehicle_sound","ambience"] and level(key)>QUIET:
		if key=="vehicle_sound" and preview_model==Profile.cars[0]: return
		if key=="ambience" and preview_model<0:
			ambient_envelope()
			return
	cancel_preview()
	if key=="" or key=="track_song":
		music.preview(key!="")
		return
	if key=="music": return
	if key=="vehicle_sound":
		rev_engine(Profile.cars[0],true)
		return
	if level(key)<=QUIET: return
	if key=="signals":
		# An isolated pickup, then the same five gates a car would collect.
		# Previewing never changes a racer's ring count, combo or NitroX.
		var now := Time.get_ticks_msec()
		var gap := now-ring_preview_stamp
		if not sequence and gap<62: return
		ring_preview_stamp = now
		pickup(-1,RING_WINDOW if sequence else gap*.001)
		if sequence:
			demo = create_tween()
			for i in RING_RUN:
				var interval := .56 if i==0 else (.151 if i<3 else .09)
				demo.tween_interval(interval)
				demo.tween_callback(pickup.bind(-1,interval))
		return
	if key=="menu_sound":
		if sequence:
			feedback("move",-1)
			demo = create_tween()
			for action in ["move","ok","back"]:
				demo.tween_interval(.34 if action=="back" else .195)
				demo.tween_callback(feedback.bind(action))
		else: feedback("adjust")
		return
	if key=="sound":
		if Profile.settings.menu_sound:
			play("adjust")
			return
		if Profile.settings.signals:
			play("ring")
			return
		if Profile.settings.vehicle_sound:
			rev_engine(Profile.cars[0],true)
			return
		if not Profile.settings.ambience: return
	var course := Space.site_world(Profile.track)
	preview.stream = looped_stream("site%d"%Space.LAYER[course])
	preview.volume_db = QUIET
	preview.pitch_scale = 1.
	preview.play(1.7)
	ambient_envelope()


func ambient_envelope() -> void:
	if preview_tween: preview_tween.kill()
	preview_tween = create_tween()
	preview_tween.tween_property(preview,"volume_db",level("ambience")-11.,.073)
	preview_tween.tween_interval(.83)
	preview_tween.tween_property(preview,"volume_db",QUIET,.36)
	preview_tween.tween_callback(end_preview)


func feedback(key: String,delta := 0) -> void:
	if muted or navigation.is_empty(): return
	var amount := level("menu_sound")
	if amount<=QUIET: return
	var now := Time.get_ticks_msec()
	# Moving the pointer across several rows or clicking on an unfocused
	# control should never produce a stack of full-volume clicks.
	var gap := now-nav_stamp
	if key==nav_key:
		if key=="locked" and gap<155: return
		if key in ["move","adjust"]:
			var reversal := delta and (navigation[nav_index-1].pitch_scale-1.)*delta<0.
			if gap<43 and not (key=="adjust" and reversal): return
			# Rapid steps recede behind deliberate selections.
			amount -= 3.1*(1.-smoothstep(74.,212.,float(gap)))
	if nav_key=="move" and key!="move" and gap<72:
		navigation[nav_index-1].volume_db -= 14.
	var p := navigation[nav_index]
	nav_index = (nav_index+1)%navigation.size()
	nav_stamp = now
	nav_key = key
	p.stop()
	p.stream = sample(key)
	p.pitch_scale = 1.+(-.037 if key=="move" else .055)*signi(delta)
	p.volume_db = amount+float(TRIM[key])
	p.play()


func confirm_race() -> void:
	# Loading frees the menu or results mixer almost immediately. Let just
	# this one short confirmation play to its end without delaying the load.
	if muted or level("menu_sound")<=QUIET: return
	var response := AudioStreamPlayer.new()
	response.name = "RaceConfirmation"
	response.stream = sample("ok")
	response.volume_db = level("menu_sound")+float(TRIM.ok)
	response.finished.connect(response.queue_free)
	get_tree().root.add_child(response)
	response.play()


func pickup(slot: int,gap: float,alternate := false) -> void:
	# Only the envelope and attack vary. A stunt bonus doubles the reward
	# without shifting the two fixed tones of the selected pickup.
	var key := "ring"
	if gap<.105: key = "rush_alt" if alternate else "rush"
	elif gap<.30: key = "chain_alt" if alternate else "chain"
	var level_delta := -1.6 if gap<.105 else (-1.1 if gap<.24 else 0.)
	emit_effect(key,slot,1.,level_delta)


func play(key: String,slot := -1) -> void:
	if key in INTERFACE:
		feedback(key)
		return
	if muted or effects.is_empty() or not Profile.settings.sound: return
	var pitch := 1.
	var add := 0.
	var send := ""
	var seat := slot>=0 and slot<motors.size()
	if seat:
		var d: Driver = field[slot]
		var box := gearboxes[slot]
		match key:
			"ring":
				# The trick code also emits a light cue for the first correct
				# rotation. Do not accidentally advance a gold-ring sequence.
				if d.rings==box.heard_rings and d.flight>=0.:
					key = "link"
				else:
					box.heard_rings = d.rings
					var last := RING_RUN-1
					var gap := RING_WINDOW-box.ring_timer
					box.ring_alternate = box.ring_timer>0. and box.ring_step==last and not box.ring_alternate
					box.ring_step = mini(box.ring_step+1,last) if box.ring_timer>0. else 0
					box.ring_timer = RING_WINDOW
					pickup(slot,gap,box.ring_alternate)
					return
			"bump":
				if d.landed>0. and not d.air.safe:
					key = "crash"
					add = clampf((d.landing_force-1.)*3.,-2.,1.4)
				else:
					# Both human seats hear the same impact once. A contact with
					# a third car or a simultaneous rail strike is a separate hit.
					var other := d.contact_slot
					add = lerpf(-5.4,1.3,d.impact_strength)
					if other<0:
						key = "tap" if d.impact_strength<.39 else "barrier"
					else:
						var partner := gearboxes[other]
						if partner.bump_partner==slot and partner.bump_time>0.: return
						box.bump_time = .045
						box.bump_partner = other
						if d.impact_strength<.39: key = "brush"
						elif d.impact_strength>=.76: key = "crumple"
						# Hull.local_hit maps the outside edge of each vehicle to
						# unit coordinates. A corner has both a forward and a
						# lateral component, so reserve the scrape for a flank.
						var contact := d.contact_point
						if absf(contact.x)>.83 and absf(contact.y)<.82: key += "_side"
						if other<motors.size():
							send = bus  # two local seats share a centred impact
						elif not impact_sides.is_empty() and absf(contact.x)>.46:
							send = impact_sides[0 if contact.x<0. else 1]
						var mass := .5*(box.mass_class+partner.mass_class)
						pitch = lerpf(1.026,.876,mass)*lerpf(1.036,.946,d.impact_strength)
						add = lerpf(-4.3,.76,d.impact_strength)+.64*(mass-.5)
				if key in ["tap","barrier","crash"]:
					pitch = lerpf(1.117,.832,box.mass_class)
				pitch *= rng.randf_range(.961,1.046)
			"land":
				add = clampf((d.landing_force-.87)*5.,-2.9,2.4)
				pitch = lerpf(1.12,.86,box.mass_class)*rng.randf_range(.975,1.025)
			"boost":
				if d.pad_time>0.:
					key = "strip"
				elif box.pulse_time>.485: return
				elif box.pulse_time>0. or box.jet>.24:
					key = "pulse"
				box.pulse_time = .705
				pitch = .973+.049*(d.boost_factor-1.)+box.inlet*.055
			"release":
				# A short tap vents less pressure and carries less bass.
				var residual := smoothstep(.34,.91,box.jet)
				add = lerpf(-7.,0.,residual)
				pitch = lerpf(1.19,.93,residual)
			"shift","down","crackle","bypass","settle":
				pitch = box.tire_pitch*rng.randf_range(.965,1.047)
				if key=="settle": add = lerpf(-2.8,2.7,smoothstep(.08,.38,box.last_suspension))
				if key=="bypass" and d.missed_time>0.: key = "fall"
				if key=="shift":
					if box.bank in [Gearbox.TURBO,Gearbox.V10,Gearbox.TURBINE]: key = "quickshift"
					elif box.bank in [Gearbox.DIESEL,Gearbox.TWIN]: key = "clutch"
					add = -2.55*box.jet-2.1*(1.-box.load)
					pitch *= .901
				elif key=="down":
					add = -5.*(1.-smoothstep(11.,52.,d.speed))
					pitch *= .87+.047*box.gear
			"trick":
				pitch = 1.09 if d.sequence.ready() else .943
	emit_effect(key,slot,pitch,add,send)


func emit_effect(key: String,slot: int,pitch: float,add: float,send := "") -> void:
	var seat := slot>=0 and slot<motors.size()
	var message := key in CUES
	var channel := "signals" if message else ("ambience" if key=="dive" else "vehicle_sound")
	var amount := level(channel)
	if amount<=QUIET: return
	var p := effects[fx_index]
	fx_index = (fx_index+1)%effects.size()
	p.stop()
	p.stream = sample(key)
	if message:
		p.bus = signal_channels[slot] if seat else output
	elif send!="": p.bus = send
	elif key=="dive": p.bus = output
	else: p.bus = channels[slot] if seat else bus
	p.pitch_scale = pitch
	var trim := split_trim*.54 if seat else 0.
	p.volume_db = amount+float(TRIM[key])+add+trim
	p.play()
	match key:
		"count","go":
			var green := key=="go"
			music.accent(3.35 if green else 2.85,.236 if green else .12)
			# The launch and boost may already be playing in this physics
			# frame. Briefly dim our own road bus, leaving the signals dry.
			if bus in buses:
				light_time = .178 if green else .093
				light_cut = 4.3 if green else 2.37
				AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus),-light_cut)
		"boost","crash","wheel","surge": music.accent(2.4,.15)
		"finish": music.accent(4.5,.51)
		"land","barrier","bump","bump_side": music.accent(1.65,.094)
		"crumple","crumple_side": music.accent(2.2,.132)


func pause(value: bool,hold_effects := true) -> void:
	stopped = value
	for source in get_children():
		if source==music or (source is AudioStreamPlayer and source in navigation): continue
		# Let the final cue ring out after the chequered flag.
		if not hold_effects and source is AudioStreamPlayer and source in effects: continue
		if source is AudioStreamPlayer or source is AudioStreamPlayer3D:
			source.stream_paused = value
	if music: music.hold = value


# Follow the head, not the stationary landmark emitter on the riverbank.
# Two voices on one bus allow the teeth to cut through the tail of the roar
# without playing either sound twice for split-screen listeners.
func bind_hunt(animal: Predator) -> void:
	if not animal or muted or not habitat: return
	dino_bearing=AudioEffectPanner.new()
	var send:=new_bus("Canopy",output,[dino_bearing])
	bellow=player(send)
	bellow.stream=sample("tyrant%d"%animal.voice)
	jaws=player(send)
	jaws.stream=sample("jaws")


func hunt(animal: Predator,views: Array,dt: float) -> void:
	if not bellow or muted or stopped:return
	var growl:=call_tick!=animal.calls
	var bite:=bite_tick!=animal.bites
	call_tick=animal.calls
	bite_tick=animal.bites
	if not growl and not bite and not jaws.playing and not bellow.playing:return
	var weight:=0.
	var bearing:=0.
	var nearest:=INF
	for i in mini(views.size(),motors.size()):
		var cam: Camera3D=views[i]
		var rel:=animal.snout-cam.global_position
		var distance:=rel.length()
		if distance>=227.:continue
		nearest=minf(nearest,distance)
		var presence:=(1.-smoothstep(127.,227.,distance))/(16.+distance)
		var side:=cam.global_basis.x.dot(rel)/maxf(2.,distance)
		if views.size()>1 and i<seat_pan.size():
			side=clampf(seat_pan[i]+side*.65,-1.,1.)
		bearing+=presence*side
		weight+=presence
	var gain_db:=level("ambience")
	if gain_db<=QUIET or not weight:
		bellow.volume_db=QUIET
		jaws.volume_db=QUIET
		return
	var pan:=.74*bearing/weight
	dino_bearing.pan=pan if growl else lerpf(dino_bearing.pan,pan,1.-exp(-dt*22.))
	# Approach and departure, independent of engine and soundtrack sliders.
	# Near the pass reduce throat energy so the single impact stays clear.
	var distance_db:=-7.4*smoothstep(18.,142.,nearest)+gain(1.-smoothstep(129.,227.,nearest))
	# The fullest part of the call happens during the boost run-up.
	# Pull it back only when the actual strike arrives.
	bellow.volume_db=maxf(QUIET,gain_db-2.4+distance_db-6.2*animal.lunge)
	jaws.volume_db=maxf(QUIET,gain_db-4.1+distance_db)
	bellow.pitch_scale=1.023-.081*smoothstep(.55,1.,animal.lunge)
	if growl:
		bellow.play()
		if nearest<152.:music.accent(1.25,.25)
	if bite:
		jaws.pitch_scale=[1.,.921,1.057][animal.voice]
		jaws.play()


func environment(dt: float,pace: float,camera: Camera3D = null) -> void:
	if muted or stopped: return
	music.introduction = camera!=null
	if not habitat: return
	space.update(field,motors.size(),dt,camera)
	wetness = space.roof
	terrain = space.terrain
	if absf(direction.pan-space.pan)>.002: direction.pan = space.pan
	acoustics.wet = .028+.233*wetness+.034*space.pressure+space.district.w
	muffler.cutoff_hz = lerpf(18400.,7400.,space.pressure)-1030.*wetness
	var ambience := level("ambience")
	var moving := smoothstep(0.,74.,pace)
	var opening := 2.5 if camera else 0.
	var outside := 1.-.98*space.pressure
	habitat.volume_db = maxf(QUIET,ambience-10.6+space.district.y-3.1*moving-6.1*wetness+opening+gain(outside))
	landmark.volume_db = maxf(QUIET,ambience-9.2-2.4*moving+opening+gain(maxf(space.landmark_weight(),space.district.z)))
	if space.crossing: play("dive")


static func modulate_layer(source: AudioStreamPlayer,db: float,pitch: float) -> void:
	if db<=QUIET:
		if source.volume_db>QUIET: source.volume_db = QUIET
		return
	if absf(source.pitch_scale-pitch)>.00025: source.pitch_scale = pitch
	if absf(source.volume_db-db)>.029: source.volume_db = db


static func exhaust(box: Gearbox,mix: float,cut: float,idle: AudioStreamPlayer,motor: AudioStreamPlayer,intake: AudioStreamPlayer,doppler := 1.) -> void:
	var rpm := box.audible_rpm()
	var rate := box.engine_rate()*doppler
	var power := box.load
	# Keep the local car distinct from the bed and the field of rivals,
	# especially when accelerating. Coasting leaves room for the track.
	mix += ENGINE_GAIN+.29+1.74*smoothstep(0.,.92,power)
	# Two steady-state exhaust recordings meet across a wide RPM overlap.
	# Intake is independent: lifting the pedal changes timbre before RPM falls.
	var run := smoothstep(box.idle+.018,.93,rpm)
	var running := gain(sqrt(run))
	var idle_db := gain(sqrt(1.-run))
	var loss := cut+box.voltage*2.7+box.jet*.55
	var hot := -16.7+5.25*power+box.tip_in*.85
	# Lower exhaust orders hit on throttle pickup. They release faster than
	# the crank rpm while the main exhaust stays audible on the overrun.
	var pull := .17*box.tip_in+.91*power+.094*maxf(0.,box.torque)
	var pressure := smoothstep(box.idle+.014,.81,rpm)*pull
	modulate_layer(idle,mix-13.7+idle_db+2.55*power-loss,clampf(rate/.45,.59,1.96))
	modulate_layer(motor,mix+hot+running-loss,rate)
	var pair := motor.stream as AudioStreamSynchronized
	if pair:
		# Preserve low-end weight at cruising speed. At wide-open throttle
		# ease the extra header layer back as the main exhaust gets louder.
		var low := -17.16+gain(pressure)-hot-1.4*smoothstep(.64,.98,power)
		if box.bank in [Gearbox.TURBO,Gearbox.V10,Gearbox.TURBINE]: low += 1.22
		pair.set_sync_stream_volume(1,maxf(QUIET,low))
	if intake==null: return
	# Only the crank and headers track full RPM. Airflow opens with
	# throttle and moves in a much narrower register than combustion.
	var airflow := .864+.199*smoothstep(box.idle,box.redline,rpm)+.011*box.tip_in
	modulate_layer(intake,mix-35.2+15.46*power+1.55*box.tip_in-loss+running,airflow)


func local_voice(i: int,d: Driver,box: Gearbox,amount: float,speed: float) -> void:
	var live := d.rig.visible and not d.finish and d.missed_time<=0.
	if live:
		if box.changed:
			play("down" if box.shifted_down else "shift",i)
		elif box.released and box.jet<.16:
			play("bypass" if box.inlet>=.63 else "crackle",i)
		if box.suspension: play("settle",i)
		if box.fuel==0. and box.jet>.395 and box.purge<=0.:
			play("release",i)
			box.purge = .35
	var mix := amount+split_trim+box.peak if d.rig.visible and amount>QUIET else QUIET
	if d.finish or d.missed_time>0.: mix -= 23.
	var cut := box.unloading_db()
	exhaust(box,mix,cut,idles[i],motors[i],intakes[i])
	var reverse := smoothstep(.1,10.5,d.reverse_speed)
	var pitch := lerpf(.53+speed*.0087,.41+d.reverse_speed*.085,reverse)
	modulate_layer(gears[i],mix-26.8+gain(box.whine)+12.1*reverse,pitch*lerpf(.84,1.,reverse))
	# Scrubbing precedes a full squeal. Handbrake drift, a stationary burnout
	# and a hard stop no longer sound like the same locked tyre at full gain.
	var rough := maxf(box.spinout,maxf(box.brake*.83,box.skid))
	var sustained := smoothstep(.035,.67,d.slide)
	var slide := smoothstep(.138,.815,box.skid)*(.426+.574*sustained)
	slide = maxf(slide,sustained*.88*box.skid)
	var scrub_pitch := box.tire_pitch*(.79+.003*speed+.09*box.spinout)
	modulate_layer(scrubs[i],mix-18.8+gain(rough)+terrain*1.1-2.8*box.spinout,scrub_pitch)
	modulate_layer(slides[i],mix-15.6+gain(slide)-2.4*box.spinout,box.tire_pitch*(.66+.0021*speed+.166*box.skid+.014*sin(25.*box.clock)))
	modulate_layer(rails[i],mix-14.9+gain(box.drag),.67+.0056*speed)
	modulate_layer(spools[i],mix-14.6+gain(box.jet),(.64+.0049*speed+.399*box.jet+.131*box.voltage)*(.95+.06*box.inlet))


func locate(voice: TrafficVoice,d: Driver,box: Gearbox,views: Array,dt: float) -> float:
	var nearest := -1
	var distance := INF
	var blend := 0.
	var direction_sum := 0.
	var seats := motors.size()
	if d.rig.visible and not d.finish and d.missed_time<=0.:
		for i in seats:
			var ear: Driver = field[i]
			if ear.finish or ear.missed_time>0. or not ear.rig.visible: continue
			var offset := d.rig.position-ear.rig.position
			var gap := offset.length()
			if gap>=86.: continue
			if gap<distance:
				distance = gap
				nearest = i
			# The camera gives us the screen's right axis for rear view,
			# banking and stunts. Measure distance from the chassis.
			var right: Vector3 = views[i].global_basis.x if i<views.size() else ear.rig.basis.x
			var bearing := clampf(right.dot(offset)/maxf(3.6,gap),-1.,1.)
			var side := .42*bearing if seats==1 else seat_pan[i]*.81+.26*bearing
			var w := 1./(1.+.015625*gap*gap)
			w *= w*(1.-smoothstep(54.,86.,gap))
			direction_sum += w*side
			blend += w
	if nearest!=voice.listener:
		# Switching the nearest player is not a high-speed fly-by.
		box.last_gap = -1.
		voice.listener = nearest
	if nearest<0:
		voice.level = 0.
		voice.doppler = 1.
		box.passing = false
		box.closing = 0.
		box.pass_time = maxf(0.,box.pass_time-dt)
		return 0.
	voice.doppler = box.pass_by(dt,distance)
	var target := direction_sum/maxf(.0000001,blend)
	var pan := lerpf(voice.pan.pan,target,1.-exp(-dt*29.))
	if absf(pan-voice.pan.pan)>.0009: voice.pan.pan = pan
	# A broad near field leaves the adjacent lane audible. Beyond it,
	# ordinary falloff blends into silence well before retiring the voice.
	var weight := (1.-smoothstep(20.,86.,distance))/sqrt(1.+.015625*distance*distance)
	voice.level = lerpf(voice.level,weight,1.-exp(-dt*22.))
	return voice.level*voice.level


func mix_traffic(amount: float,dt: float,views: Array) -> void:
	var energy := 0.
	var seats := motors.size()
	for j in rivals.size():
		var i := seats+j
		energy += locate(rivals[j],field[i],gearboxes[i],views,dt)
	# Scale a tight pack as one group, so five cars at the grid cannot
	# drown out the player or countdown. No ranking or hard voice switches.
	var crowd := -gain(sqrt(1.+.72*maxf(0.,energy-.83)))
	group_trim = lerpf(group_trim,crowd,1.-exp(-dt*(19. if crowd<group_trim else 6.)))
	for j in rivals.size():
		var voice := rivals[j]
		var box := gearboxes[seats+j]
		if voice.level<.0003 or amount<=QUIET:
			modulate_layer(voice.idle,QUIET,1.)
			modulate_layer(voice.motor,QUIET,1.)
			if voice.wake.playing: voice.wake.stop()
			continue
		var distance_db := gain(voice.level)
		var stage := amount+split_trim+group_trim
		var approach := smoothstep(5.,29.,box.closing)*smoothstep(28.,50.,absf(box.previous_speed))
		var mix := stage+box.peak+RIVAL_TRIM+distance_db+approach*1.25
		exhaust(box,mix,box.unloading_db(),voice.idle,voice.motor,null,voice.doppler)
		if box.passing and maxf(field[voice.listener].speed,box.previous_speed)>22.:
			voice.wake.pitch_scale = box.tire_pitch
			voice.wake.volume_db = stage+float(TRIM.pass)+distance_db
			voice.wake.play()
		elif voice.wake.playing:
			voice.wake.volume_db = stage+float(TRIM.pass)+distance_db


func drive(drivers: Array,dt: float,views: Array = []) -> void:
	if muted or stopped: return
	if not wind:
		music.introduction = false
		return
	if light_cut>0.:
		light_time -= dt
		if light_time<=0.:
			light_cut = move_toward(light_cut,0.,dt*24.)
			AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus),-light_cut)
	var amount := level("vehicle_sound")
	var pace := 0.
	var contact := 0.
	var airborne := 0.
	var pulse := 0.
	var boost := 0.
	for i in drivers.size():
		var d: Driver = drivers[i]
		var box := gearboxes[i]
		box.step(d,dt)
		if d.human:
			var speed := maxf(d.speed,d.reverse_speed) if d.rig.visible and not d.finish else 0.
			pace = maxf(pace,speed)
			if not d.finish and d.rig.visible:
				boost = maxf(boost,box.jet)
				airborne = maxf(airborne,box.voltage)
				pulse = maxf(pulse,d.stunt_pulse)
				if not d.crest.active and d.missed_time<=0.:
					contact = maxf(contact,(1.-box.voltage)*speed)
			local_voice(i,d,box,amount,speed)
	if not rivals.is_empty(): mix_traffic(amount,dt,views)
	environment(dt,pace)
	var gust := level("ambience")-34.9+minf(19.2,pace*.209)-8.1*wetness-9.2*space.pressure
	modulate_layer(wind,gust+3.1*airborne+3.4*boost+1.23*space.altitude+space.district.x*4.86,.626+pace*.0063+space.district.x*.106)
	var rubber := amount-37.1+minf(13.6,contact*.159)
	var detail := amount-42.1+minf(10.3,contact*.145)+terrain*6.71
	if contact<1. or amount<=QUIET:
		rubber = QUIET
		detail = QUIET
	modulate_layer(road,move_toward(road.volume_db,rubber,dt*254.),.41+contact*.011)
	modulate_layer(tread,move_toward(tread.volume_db,detail,dt*254.),.54+contact*.0085)
	modulate_layer(voltage,amount-17.8+pulse*5.2+gain(airborne),.72+.0043*pace+pulse*.44)
