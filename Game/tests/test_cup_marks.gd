extends SceneTree
## Check the cup overview, the calendar and the standalone course list.
## Reads the framebuffer at five scales. No external input or screenshots.
## Run with --test --silent on D3D12 through tools/render_windows.py.
const Menu=preload("res://menu/menu.gd")
const Profile=preload("res://core/profile.gd")
const Tour=preload("res://core/world_tour.gd")
const Cards=preload("res://menu/cards.gd")
var menu:Menu
var checks:=0
var failures:=0
var groups:=0
var emblems:=0
var narrowest_gap:=100
var min_badge:=1.0
var tested:=PackedInt32Array([0,0,0,0,0])
var screen:Image
var factor:=1.
var series:=0

func _initialize() -> void:
	if not "--test" in OS.get_cmdline_user_args() or DisplayServer.get_name()=="headless":
		push_error("Cup marks require a rendering device and --test")
		quit(1)
		return
	Profile.loaded=true
	Profile.testing=true
	Profile.settings.quality=2
	Profile.records=ConfigFile.new()
	run.call_deferred()

func verify(ok:bool,reason:String) -> void:
	checks+=1
	if ok:return
	if failures<12:print("Off target ",root.size," / ",Tour.CUPS[series]," / ",reason)
	failures+=1

func color_distance(a:Color,b:Color)->float:
	return maxf(maxf(absf(a.r-b.r),absf(a.g-b.g)),absf(a.b-b.b))

# Count separate arrows across three scan lines. The tips need to lie to
# the right of both wings. A single block or parallel bars must fail.
func marks(right:Vector2,height:float,level:int,order:int) -> void:
	var ink:=Color(Tour.COURSE_INKS[level-1])
	var end:=right*factor
	var h:=height*factor
	var counts:=PackedInt32Array()
	var tips:=PackedInt32Array()
	var best_match:=1.
	for line in [-.35,0.,.35]:
		var y:=floori(end.y+float(line)*h)
		var last:=-100
		var count:=0
		# Allow some horizontal padding without sampling the course name
		# on long rows of the three-column calendar.
		var left:=end.x-h*(.75+.5625*(level-1)) -2.*factor
		for x in range(floori(left),ceili(end.x+factor)):
			var diff:=color_distance(ink,screen.get_pixel(x,y))
			best_match=minf(best_match,diff)
			if diff>.34:continue
			if x>last+1:
				if count>0:narrowest_gap=mini(narrowest_gap,x-last-1)
				count+=1
			last=x
		counts.append(count)
		tips.append(last)
	var reason:="race %02d level %d: "%[order+1,level]
	verify(best_match<.12,reason+"difficulty colour "+str(best_match))
	verify(counts==PackedInt32Array([level,level,level]),reason+"separate marks "+str(counts))
	verify(tips[1]>maxi(tips[0],tips[2]) and absf(tips[1]-end.x)<2.5,reason+"tip "+str(tips))
	groups+=1
	tested[level-1]+=1

# Measure the visible ink in the emblem slot, outside the label and trophy.
func emblem(i:int)->void:
	var b:Button=menu.buttons[i]
	var ink:=Cards.profile_ink(i)
	var box:=b.get_global_rect()
	var corner:=(box.position+Vector2(6,5))*factor
	var rect:=Rect2i(Vector2i(corner.ceil()),Vector2i((Vector2(26,20)*factor).floor()))
	var solid:=0
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			if color_distance(screen.get_pixel(x,y),ink)<.155:solid+=1
	var area:=solid/float(rect.get_area())
	min_badge=minf(min_badge,area)
	verify(area>.06 and area<.75,"emblem %d ink area %.3f"%[i,area])
	var w:=Cards.UI.face(true).get_string_size(Tour.PROFILES[i].to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
	verify(w+51.<b.size.x-51.,"badge and trophy "+str(i))
	emblems+=1

func read_frame() -> void:
	# The menu fades the active list up from 35% on entry. Sample the
	# settled artwork and report a stuck transition as its own failure.
	var list:Control=menu.picker if menu.picker.visible else menu.choices
	for t in 90:
		await process_frame
		if t>=3 and list.modulate.a>.999:break
	verify(list.modulate.a>.999,"list finished fading in")
	await RenderingServer.frame_post_draw
	screen=root.get_texture().get_image()
	verify(screen!=null and screen.get_size()==root.size,"frame size")

func calendar(view:Vector2,top:float) -> void:
	var levels:Array=Tour.DEMAND[series]
	var cols:=3 if series==0 else 2
	var rows:=5 if series==0 else 4
	var width:=(652.-25.)/cols
	for slot in levels.size():
		var x:=view.x-719.+24.+(floorf(float(slot)/rows)+1.)*width-20.
		var y:=top+430.+(slot%rows+.5)*170./rows
		var level:int=levels[slot]
		marks(Vector2(x,y),14. if cols==3 else 16.,level,slot)

func track_list() -> void:
	for slot in menu.buttons.size():
		var rect:Rect2=menu.buttons[slot].get_global_rect()
		var level:int=Tour.DEMAND[series][slot]
		marks(Vector2(rect.end.x-38.,rect.get_center().y),18. if series else 16.,level,slot)

func run() -> void:
	root.mode=Window.MODE_WINDOWED
	root.gui_disable_input=true
	change_scene_to_file("res://menu/menu.tscn")
	await scene_changed
	menu=current_scene
	menu.set_process_input(false)
	await process_frame
	verify(Profile.set_test_mode(true),"separate profile")
	var sizes:=[Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2560,1080),Vector2i(960,720),Vector2i(3840,2160)]
	for dims in sizes:
		root.size=dims
		for t in 9:await process_frame
		var view:=menu.canvas.size
		factor=float(root.size.x)/view.x
		var top:=(view.y-720.)*.5
		print("Render ",dims," canvas ",view," zoom ",factor)
		for championship in [true,false]:
			menu.show_page("Single Player")
			if championship:
				menu.choose("Cups")
			else:
				menu.choose("Quick Race")
				menu.choose("Medium")
				menu.choose(menu.items[0])
			for i in Tour.CUPS.size():
				series=i
				menu.focus_index(i)
				if i==0 and championship:
					await read_frame()
					for id in Tour.CUPS.size():emblem(id)
				verify(menu.cursor==i and menu.buttons[i].has_focus(),"focus")
				var text:String=menu.buttons[i].accessibility_name
				verify(text.contains(Tour.PROFILES[i]) and not text.contains("out of 5"),"cup class only")
				menu.choose(menu.items[i])
				if not championship: menu.focus_index(Tour.DEMAND[i].size()-1)
				await read_frame()
				if championship:
					verify(menu.cup_setup(),"calendar")
					calendar(view,top)
				else:
					verify(menu.page=="Track","race list")
					track_list()
				screen=null
				menu.back()
			print("Readback ",groups," ",tested," failures ",failures)
	verify(groups==2*sizes.size()*Tour.CATALOG.size() and emblems==sizes.size()*Tour.CUPS.size(),"totals")
	print("CUP PIXELS ",groups," groups, ",emblems," emblems, ",checks," checks, ",failures," failures. Min gap in pixels ",narrowest_gap,". Min emblem share ",min_badge)
	unload_current_scene()
	await process_frame
	await Profile.close_game(self,int(failures>0))
