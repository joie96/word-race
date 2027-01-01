extends SceneTree
## Sample the gameplay camera, not an interpolation between road markers.
## Art/sight.py subsequently tests these rays against the actual meshes.
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Flyby = preload("res://race/flyby.gd")
const Chase = preload("res://race/chase.gd")
const Deck = preload("res://world/road_mesh.gd")
const Profile = preload("res://core/profile.gd")
var checks := 0
var bad := 0
var folder := ProjectSettings.globalize_path("res://../Build/Sight/")


func _initialize() -> void:
	Profile.loaded = true
	Profile.testing = true
	Profile.players = 1
	run.call_deferred()


func save_deck(c: Course) -> bool:
	var file := FileAccess.open(folder+Course.KEYS[c.id]+".deck",FileAccess.WRITE)
	if not file: return false
	# An opaque track has a backing plate even under the sections that
	# become transparent at higher settings. Include every bevel and cap.
	var deck := Deck.new()
	deck.build(c,0)
	file.store_buffer("WRD1".to_ascii_buffer())
	var triangles := 0
	for section: MeshInstance3D in deck.get_children():
		var id := int(String(section.name).get_slice("_",1))
		for i in section.mesh.get_surface_count():
			var data := section.mesh.surface_get_arrays(i)
			var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var local: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var points: PackedVector3Array = section.transform*local
			file.store_32(id)
			file.store_32(i)
			file.store_32(points.size())
			file.store_32(index.size())
			file.store_buffer(points.to_byte_array())
			file.store_buffer(index.to_byte_array())
			triangles += index.size()/3
	file.close()
	var good := triangles>0 and triangles==deck.total_triangles
	deck.free()
	return good


func intro_probes(cam: Camera3D, c: Course, rays: PackedFloat32Array) -> void:
	# Check the sightline and the four corners of the foreground throughout
	# the opening move. At 60 Hz each pass lasts 216 frames.
	var previous := Vector3.ZERO
	for frame in 217:
		Flyby.shot(cam,c,float(frame)/216.)
		var pos := cam.position
		if not pos.is_finite() or not cam.basis.is_finite() or (frame>0 and pos.distance_to(previous)>2.):
			bad+=1
			if bad<6: push_error("Jump cut in intro %d at frame %d"%[c.id,frame])
		previous = pos
		var h := tan(deg_to_rad(cam.fov*.5))
		for j in 5:
			var offset := Vector3(0.,0.,-8.)
			if j>0:
				offset=Vector3(h*1.78*(1 if j&1 else -1),h*(1 if j<3 else -1),-1.)*1.37
			var target := cam.transform*offset
			rays.append_array(PackedFloat32Array([-1,frame,3,j,pos.x,pos.y,pos.z,target.x,target.y,target.z]))
			checks+=1
	Flyby.shot(cam,c,Flyby.STILLS[c.id])
	if OS.get_cmdline_user_args().has("--rays"):
		var row := []
		for v in [cam.position,cam.basis.x,cam.basis.y,-cam.basis.z]:
			row.append_array([v.x,v.y,v.z])
		row.append(cam.fov)
		print("RAY ",Course.KEYS[c.id],"-intro ",JSON.stringify(row))


func run() -> void:
	var camera := Chase.new()
	root.add_child(camera)
	var args := OS.get_cmdline_user_args()
	var selection := []
	var steering := args.has("--steering")
	var directions := [-1,1] if steering else [-1,0,1]
	for cmd in args:
		if cmd.is_valid_int(): selection.append(int(cmd))
	var interval := 1.21 if args.has("--fine") else 2.71
	DirAccess.make_dir_recursive_absolute(folder)
	for id in Course.KEYS.size():
		if selection and not selection.has(id): continue
		var c := Course.new(id)
		if not (args.has("--intro-only") and FileAccess.file_exists(folder+Course.KEYS[id]+".deck")) and not save_deck(c):
			push_error("Invalid deck export for "+Course.KEYS[id])
			bad += 1
		if args.has("--deck-only"): continue
		var d := Driver.new(c,0,3,true,true)
		d.speed = 78.
		var rays := PackedFloat32Array()
		if not steering: intro_probes(camera,c,rays)
		for e: Course.Road in c.roads:
			if args.has("--intro-only"): break
			var samples := maxi(2,ceili(e.length/interval))
			d.road_id = e.id
			d.launch_long = e.height>0.
			d.air_time = e.length/d.speed
			for mode in 3:
				camera.mode = mini(mode,1)
				d.input.look_back = mode==2
				for side in directions:
					# Aim the rear of the boom out over the guard rail.
					if steering: d.heading = deg_to_rad(12.)*side*(1. if mode==2 else -1.)
					for j in samples:
						var t := (j+.5)/samples
						var s: float = t*e.length
						var margin := minf(5.61,e.width(s)-2.) if e.height else e.side_width(s,side)-1.65
						d.lane = side*margin
						if e.wall==side: d.lane += e.lift(s)*(Course.WALL_TRAVEL-2.)
						d.flight = t if e.height else -1.
						d.distance = e.at(s)
						camera.follow(d,e.length/(samples*d.speed),j==0)
						var pose := d.pose()
						var aim := pose.origin+pose.basis.y*.81
						var eye := camera.position
						checks+=1
						if not eye.is_finite() or not aim.is_finite() or eye.distance_to(aim)<2.:
							bad+=1
							if bad<6: push_error("Invalid boom %d/%d/%d/%d @ %.3f"%[id,e.id,mode,side,s])
						rays.append_array(PackedFloat32Array([e.id,d.distance,mode,side,aim.x,aim.y,aim.z,eye.x,eye.y,eye.z]))
						if steering:
							var up := camera.basis.y
							var back := camera.basis.z
							rays.append_array(PackedFloat32Array([up.x,up.y,up.z,back.x,back.y,back.z,camera.car_depth,camera.fov]))
		var suffix := ".intro" if args.has("--intro-only") else (".angles" if steering else ".rays")
		var f := FileAccess.open(folder+Course.KEYS[id]+suffix,FileAccess.WRITE)
		if not f:
			push_error("Could not save visibility rays")
			bad += 1
			break
		f.store_buffer(rays.to_byte_array())
		f.close()
		print(Course.KEYS[id]," ",rays.size()/(18 if steering else 10)," probes")
	camera.free()
	print(checks," camera probes, ",bad," invalid")
	Profile.close_game(self,int(bad>0))
