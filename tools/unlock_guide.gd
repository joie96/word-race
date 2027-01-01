extends SceneTree
## Local reference for the Windows test build. Export the rules independently
## of the user profile. Map artwork comes from the editable project.
const P=preload("res://core/profile.gd")
const L=P.Unlocks
const V=preload("res://race/vehicle.gd")
const T=P.TourProgress
const Course=P.Course


static func catalogue() -> Dictionary:
	var result:Dictionary={cars=[],designs=[],cups=[],version=P.VERSION,roads=[]}
	for id in Course.Tour.ACTIVE:
		result.roads.append({id=id,name=Course.ALL_NAMES[id],key=Course.ALL_KEYS[id]})
	for car in P.Fleet.ORDER:
		var obj:Dictionary={id=car,stock="%02d-0"%V.NUMBER[car],name=V.NAMES[car],group=V.TEAMS[car],team=P.Fleet.DIVISION[car]}
		if L.TASKS.has(car):
			var job:Dictionary=L.TASKS[car]
			var home:=L.required_cup(car)
			obj.merge({venue=L.venue(car),goal=L.goal(car),event=job,mode=L.KINDS[job.kind],home=home,source=P.Cup.NAMES[home],driver=V.NAMES[job.driver] if job.has("driver") else ""})
		result.cars.append(obj)
		for slot in range(1,P.Designs.COUNT):
			var job:Dictionary=L.DESIGN_TASKS[car][slot-1]
			var home:=0 if job.track in P.Cup.CALENDAR else T.home(job.track)
			var key:="%02d-%d"%[V.NUMBER[car],slot]
			result.designs.append({id=key,slot=slot,model=car,driver=V.NAMES[car],group=V.TEAMS[car],
				name=P.Designs.title(car,slot),type=P.Designs.TYPES[slot],venue=Course.ALL_NAMES[job.track],mode=L.KINDS[job.kind],
				goal=L.paint_hint(car,slot),event=job,home=home,source=P.Cup.NAMES[home],
				detail=P.Designs.specification(car,slot),hex=P.Designs.primary(car,slot).to_html(false),
				accent=P.Designs.accent(car,slot).to_html(false)})
	for cup in P.Cup.NAMES.size():
		var obj:Dictionary={id=cup,name=P.Cup.NAMES[cup],count=T.length(cup),style=Course.Tour.PROFILES[cup],color=Course.Tour.ACCENTS[cup]}
		obj["roads"]=[]
		for i in T.length(cup):obj.roads.append(T.course(cup,i))
		if T.QUALIFIERS.has(cup):
			obj.merge({event=T.QUALIFIERS[cup],goal=T.qualifier_goal(cup),source=P.Cup.NAMES[T.source_cup(cup)]})
		result.cups.append(obj)
	return result


func _initialize() -> void:
	var doc:=catalogue()
	if doc.cars.size()!=V.NAMES.size() or doc.cups.size()!=P.Cup.NAMES.size() or doc.designs.size()!=V.NAMES.size()*P.Designs.EXTRA:
		push_error("Missing rules")
		quit(1)
		return
	var root_path:=ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir()
	var args:=OS.get_cmdline_user_args()
	var dir:=args[args.find("--output")+1] if "--output" in args else root_path.path_join("Build")
	var images:Dictionary={}
	if "--photos" in args:
		var folder:=args[args.find("--photos")+1]
		for car in P.Fleet.ORDER:
			for slot in P.Designs.COUNT:
				var key:="%02d-%d"%[V.NUMBER[car],slot]
				var bytes:=FileAccess.get_file_as_bytes(folder.path_join(key+".webp"))
				if bytes.size()<10000:
					push_error("Missing car view "+key)
					quit(1)
					return
				images[key]="data:image/webp;base64,"+Marshalls.raw_to_base64(bytes)
	var html:=FileAccess.get_file_as_string(root_path.path_join("tools/unlock_guide.html.in"))
	if html.is_empty() or not html.contains("%%CATALOG%%") or not html.contains("%%MAPS%%"):
		push_error("Missing guide template")
		quit(1)
		return
	var maps:Dictionary={}
	for road in doc.roads:
		var file:="res://assets/Tracks/guides/%s.svg"%road.key
		var bytes:=FileAccess.get_file_as_bytes(file)
		if bytes.is_empty():
			push_error("Missing road map "+file)
			quit(1)
			return
		maps[road.id]="data:image/svg+xml;base64,"+Marshalls.raw_to_base64(bytes)
	var version:=P.VERSION.get_slice("-",0)
	var path:=dir.path_join("Unlocks-"+version+".html")
	var target:=FileAccess.open(path,FileAccess.WRITE)
	if not target:
		push_error("Cannot write "+path)
		quit(1)
		return
	html=html.replace("%%VERSION%%",version).replace("%%CATALOG%%",JSON.stringify(doc).replace("</","<\\/")).replace("%%MAPS%%",JSON.stringify(maps))
	target.store_string(html.replace("%%STUDIO%%",JSON.stringify(images)))
	target.close()
	print(path," / ",L.TASKS.size()," vehicles, ",T.QUALIFIERS.size()," cups, ",doc.designs.size()," designs, ",maps.size()," map sheets, ",images.size()," studio views.")
	quit()
