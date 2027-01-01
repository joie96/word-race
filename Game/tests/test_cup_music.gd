extends SceneTree
## Each playable cup slot gets exactly one distinct printed native loop.
## Check racing mode changes, the sample clock across a loop and the mix
## actually requested by Sound rather than a list of files on disk.
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Sound = preload("res://core/sound.gd")
const Playlist = preload("res://core/playlist.gd")
const Profile = preload("res://core/profile.gd")
const THEMES := [5,2,6,7,3,1,4,8]


static func venue_theme(id: int) -> int:
	return THEMES[Course.Tour.FAMILY[Course.Tour.world(id)]]

var bad := 0
var checks := 0
var paths := {}
var native := 0


func expect(ok: bool,reason: String) -> void:
	checks+=1
	if ok: return
	if bad<15: push_error(reason)
	bad+=1


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.settings.music=6
	Profile.settings.sound=0
	Profile.settings.track_song=0
	Engine.max_fps=160
	run.call_deferred()


func run() -> void:
	for i in Course.Tour.FINALS.size():
		Profile.mode=Profile.CUP if i%2==0 else Profile.MULTI_CUP
		Profile.players=1 if i%2==0 else 2
		Profile.select_cup(i)
		var cup := Profile.cup()
		for event in cup.length:
			var id := cup.event(event)
			var expected := 9 if i==0 else venue_theme(id)
			Profile.track=id
			var road := Course.new(id)
			var sound := Sound.new()
			root.add_child(sound)
			sound.start(road.id,[Driver.new(road,0,1,true,true)])
			var setlist := sound.music
			if not setlist:
				push_error("Run with -- --test --mix")
				quit(2)
				return
			var deck := setlist.decks[0]
			var stream := deck.stream as AudioStreamOggVorbis
			var path := stream.resource_path
			var duration := stream.get_length()
			expect(setlist.circuit==id and setlist.current==expected,path+" correct physical route and family")
			expect(path==Playlist.ROOT+"cups/"+Playlist.FAMILY[expected]+Course.ALL_KEYS[id]+".ogg",path+" recording")
			expect(not paths.has(path),path+" duplicate")
			paths[path]=true
			expect(stream.loop and stream.loop_offset==0. and duration>78. and duration<120.,path+" continuous loop")
			setlist.preview(true)
			setlist.segue(4)
			setlist.advance(duration*4.)
			expect(setlist.current==expected and setlist.next<0 and setlist.decks.size()==1 and deck.stream==stream,path+" one recording")
			if event==0 or "--native" in OS.get_cmdline_user_args():
				deck.seek(duration-.21)
				var saw_end := false
				var wrapped := false
				var deadline := Time.get_ticks_msec()+2600
				while Time.get_ticks_msec()<deadline:
					await process_frame
					var t := deck.get_playback_position()
					if t>duration-.45: saw_end=true
					if saw_end and t>.025 and t<1.:
						wrapped=true
						break
				expect(wrapped and deck.stream==stream and deck.playing,path+" native loop point")
				if wrapped: native+=1
			sound.free()
			if event%3==1: await process_frame
	expect(paths.size()==71,"calendar")
	for id in Course.Tour.CLASSIC+Course.Tour.EXTRAS:
		var theme := Playlist.auto_theme(id,-1)
		expect(theme==venue_theme(id) and paths.has(Playlist.ROOT+Playlist.session(id,theme)+".ogg"),"free race %d"%id)
	# Manual selections use one of the masters already checked above.
	# Re-enter a race to catch an accidental fallback to the current world.
	var manual: Dictionary={}
	expect(Playlist.FIXED.size()==10 and Playlist.NOTES.size()==Playlist.TITLES.size(),"nine fixed songs")
	for slot in range(1,Playlist.FIXED.size()):
		Profile.settings.track_song=slot
		var player:=Playlist.new()
		root.add_child(player)
		player.setup(2 if slot!=1 else 3,"Master")
		var deck: AudioStreamPlayer=player.decks[0]
		var file:=deck.stream.resource_path
		expect(file==Playlist.ROOT+Playlist.FIXED[slot]+".ogg" and player.current==slot,"manual slot %d"%slot)
		expect(paths.has(file) and not manual.has(file) and deck.playing,"manual source "+file)
		expect(Playlist.FIXED[slot].begins_with("cups/"+Playlist.FAMILY[slot]),"manual family %d"%slot)
		manual[file]=true
		player.free()
	Profile.settings.track_song=0
	# Manual and automatic previews may share a family while the audio differs.
	Profile.mode=Profile.QUICK
	Profile.track=Course.ALL_KEYS.find("s04")
	var menu:=Playlist.new()
	root.add_child(menu)
	menu.setup(-1,"Master")
	menu.preview(true)
	menu.advance(.35)
	var original: AudioStream=menu.decks[menu.index].stream
	expect(original.resource_path==Playlist.ROOT+"cups/ss04.ogg","listen to Nile Skyline")
	Profile.settings.track_song=7
	menu.preview(true)
	menu.advance(.35)
	expect(menu.decks[menu.index].stream.resource_path==Playlist.ROOT+"cups/sed1.ogg","manual desert track")
	Profile.settings.track_song=0
	menu.preview(true)
	menu.advance(.35)
	expect(menu.decks[menu.index].stream==original,"restore automatic preview")
	Profile.track=Course.ALL_KEYS.find("vc2")
	Profile.mode=Profile.CUP
	Profile.select_cup(0)
	menu.preview(true)
	menu.advance(.35)
	expect(menu.decks[menu.index].stream.resource_path==Playlist.ROOT+"cups/hvc2.ogg","Highway 35 preview")
	menu.preview(false)
	menu.advance(.35)
	expect(menu.decks[menu.index].stream.resource_path==Playlist.ROOT+"score0.ogg","restore garage music")
	menu.free()
	# The dummy mixer also retires held Ogg decoders on its own thread.
	await create_timer(.23).timeout
	print("MUSIC %d unique cup loops, %d native wraps, %d checks, %d failures"%[paths.size(),native,checks,bad])
	Profile.close_game(self,int(bad>0))
