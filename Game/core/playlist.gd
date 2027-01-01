extends Node
## One looping score per circuit. Only the menu can crossfade while browsing.
const Profile = preload("res://core/profile.gd")
const GARAGE_TRIM := -10.6
const RACE_TRIM := -2.6
const Course = preload("res://race/course.gd")
const TITLES := ["Automatic","Solar Wind","Aurora","Wild Current","Ember Trail","Updraft","Ice Spark","Mirage","Arc Flash","Starting Line"]
const NOTES := [
	["One song per track.","The music matches the scenery."],
	["Progressive Trance   /   152 BPM","Outer Space"],
	["Dubstep and marimba   /   140 BPM","Ocean"],
	["Tropical electro   /   144 BPM","Jungle"],
	["Tribal Techno   /   148 BPM","Volcano"],
	["Speed garage and piano   /   136 BPM","Clouds"],
	["Strings and bells   /   154 BPM","Ice"],
	["Organic house and flute   /   128 BPM","Desert"],
	["Electro funk   /   130 BPM","Canyon"],
	["Brass and rock band   /   148 BPM","Highway 35"]
]
# Music slots are also saved options. World IDs stay distinct from physical
# course IDs so a race never inherits its environment's generic file name.
const BY_COURSE := [8,5,1,5,1,4,3,2,7,6,4,7,2,6,3]
const FAMILY := ["","o","u","j","v","w","e","s","c","h"]
const FIXED := ["score0","cups/osp1","cups/usc2","cups/jvj2","cups/vom2","cups/wvc2","cups/eic2","cups/sed1","cups/cclng","cups/hvc2"]
const ROOT := "res://assets/audio/"
var decks: Array[AudioStreamPlayer] = []
var tracks := {}
var current := -1
var next := -1
var index := 0
var blend := 1.
var duck := 0.
var duck_left := 0.
var ramp := 0.
var hold := false
var circuit := -1
var theme := 0
var recording := ""
var introduction := false
var audition := false
var volume := 0.


static func auto_theme(physical: int,championship: int) -> int:
	if championship==0 and physical in Course.Tour.CLASSIC: return 9
	return BY_COURSE[Course.Tour.world(physical)]


static func session(physical: int,title: int) -> String:
	if physical in Course.Tour.CATALOG:
		return "cups/"+FAMILY[title]+Course.ALL_KEYS[physical]
	return FIXED[title]


func setup(track: int,output: String,championship := -1) -> void:
	circuit = track
	if track>=0:
		# Freeze the mix for this race, even while the next cup round
		# is selected or after the final standings have been committed.
		theme = auto_theme(track,championship)
		recording = session(track,theme)
	for i in (1 if circuit>=0 else 2):
		var player := AudioStreamPlayer.new()
		add_child(player)
		player.bus = output
		player.volume_db = -80.
		decks.append(player)
	adjust()


func fetch(id: int) -> AudioStreamOggVorbis:
	var key: String = FIXED[id]
	if id>0 and not Profile.settings.track_song:
		# Automatic previews play the selected venue. A manual selection
		# in the same family can point to an entirely different recording.
		key = recording if circuit>=0 else session(Profile.track,id)
	if not tracks.has(key):
		var stream := load(ROOT+key+".ogg") as AudioStreamOggVorbis
		stream.loop = true
		tracks[key] = stream
	return tracks[key]


func selection() -> int:
	if circuit<0 and not audition: return 0
	if Profile.settings.track_song: return Profile.settings.track_song
	return theme if circuit>=0 else auto_theme(Profile.track,Profile.cup().series if Profile.is_cup() else -1)


func adjust() -> void:
	volume = Profile.settings.music*.1
	if volume<=0.:
		shutdown()
	elif current<0:
		current = selection()
		decks[index].stream = fetch(current)
		decks[index].volume_db = -80.
		decks[index].play()
		ramp = 0.


func preview(enable: bool) -> void:
	if circuit>=0: return
	audition = enable
	if volume>0.: segue(selection())


func segue(id: int) -> void:
	if circuit>=0: return
	var song:=fetch(id)
	if next==id and decks[1-index].stream==song: return
	var same:=id==current and decks[index].stream==song
	if next<0 and same: return
	# A quick Back reverses the live fade, keeping both playheads.
	if next>=0 and same:
		var old := current
		current = next
		next = old
		index = 1-index
		blend = 1.-blend
		return
	# Keep the louder deck for a third choice. The garage can be quieter
	# than the preview well before the halfway point of the fade.
	if next>=0 and decks[1-index].volume_db>decks[index].volume_db:
		current = next
		index = 1-index
	var player := decks[1-index]
	player.stop()
	player.volume_db = -80.
	player.stream = song
	player.play()
	next = id
	blend = 0.


func accent(amount: float,duration: float) -> void:
	duck_left = maxf(duck_left,duration)
	duck = maxf(duck,amount)


func _process(dt: float) -> void:
	advance(dt)


func advance(dt: float) -> void:
	if current<0: return
	var playing := decks[index]
	ramp = minf(1.,ramp+dt*(1.55 if current==0 and next<0 else 4.4))
	duck_left = maxf(0.,duck_left-dt)
	if duck_left<=0.: duck = move_toward(duck,0.,dt*8.)
	var gain := linear_to_db(maxf(.0001,volume*ramp))-duck
	gain -= 7. if hold else (1.3 if introduction else 0.)
	var from_db := gain+(GARAGE_TRIM if current==0 else RACE_TRIM)
	if next<0:
		playing.volume_db = maxf(-80.,from_db)
		return
	# Follow the source, not the page. A race audition has normal race
	# gain throughout the blend and the garage track stays in the back.
	var to_db := gain+(GARAGE_TRIM if next==0 else RACE_TRIM)
	blend = minf(1.,blend+dt/.29)
	var incoming := decks[1-index]
	var angle := blend*PI*.5
	playing.volume_db = maxf(-80.,from_db+linear_to_db(maxf(.00001,cos(angle))))
	incoming.volume_db = maxf(-80.,to_db+linear_to_db(maxf(.00001,sin(angle))))
	if blend>=1.:
		playing.stop()
		playing.stream = null
		index = 1-index
		current = next
		next = -1


func shutdown() -> void:
	for player in decks:
		player.stop()
		player.stream = null
	tracks.clear()
	current = -1
	next = -1
	blend = 1.
	ramp = 0.
