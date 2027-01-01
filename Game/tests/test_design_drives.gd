extends "res://tests/test_licence_drive.gd"
## Physical completion check for each design. Fixture grants the underlying
## car and venues only. Every print is acquired via the regular result code.
## Optional --part i n distributes full three-lap drives between QA runs.
const Fleet := Profile.Fleet
const Prizes := preload("res://core/prizes.gd")


func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var offset:=0
	var parts:=1
	if "--part" in args:
		offset=int(args[args.find("--part")+1])
		parts=int(args[args.find("--part")+2])
	var only:PackedStringArray=[]
	if "--cases" in args:
		only=args.slice(args.find("--cases")+1)
	# The QA pilot takes the safer branch on these chassis/courses.
	# Nothing here changes the simulated vehicle, rivals or award rules.
	var alternate:PackedStringArray="3-4 4-4 5-4 6-4 14-4 15-4 16-4 18-4 19-4 21-4 23-4 25-4 26-4 27-4 27-3 28-4 30-3 32-4 35-4".split(" ")
	Profile.restore_progress(ConfigFile.new())
	for id in Course.Tour.ACTIVE:Profile.TourProgress.stamp(Profile.records,id,1)
	Profile.TourProgress.stamp(Profile.records,44,Profile.TourProgress.FINISH,410.)
	for source in [1,5]:Profile.records.set_value("series",Profile.cup(source).score_key(0)+"_rank",1)
	for id in Unlocks.TASKS:Profile.records.set_value("unlocks","car%d"%id,true)
	var started:=Time.get_ticks_msec()
	for model in Fleet.NAMES.size():
		for n in Profile.Designs.EXTRA:
			var code:="%d-%d"%[model,n+1]
			if (model*Profile.Designs.EXTRA+n)%parts!=offset or (only.size() and code not in only):continue
			var job:Dictionary=Unlocks.DESIGN_TASKS[model][n]
			Profile.mode=Profile.TRIAL if job.kind==Unlocks.CLOCK else Profile.QUICK
			Profile.settings.laps=3
			Profile.cars[0]=model
			Profile.track=job.track
			Profile.difficulty=job.get("level",0)
			Profile.prepare()
			var metric:String=job.get("skill","")
			var before:=Prizes.new()
			var label:="%s %s / %s"%[code,Fleet.NAMES[model],Course.ALL_NAMES[job.track]]
			var conservative:=("--coast" in args or (code in alternate and "--pace" not in args))
			championship=(n==3 and "--pace" not in args) or "--line" in args or conservative
			ocean=job.track==7
			jump_push=championship and not conservative
			seek_tricks=metric in ["tricks","combos"]
			pace=not championship and (metric not in ["rings","drift_seconds"] or "--pace" in args)
			take_cut=conservative
			var grid:=event(job.track,job)
			var p:Driver
			for driver in grid:
				if driver.human:p=driver
			count+=1
			var ok:=Profile.award_paint(p) and before.changes()==[{kind="paint",model=model,id=n+1}]
			if ok:wins+=1
			var metric_value:=Unlocks.points(job,p) if not metric.is_empty() else 0.
			print("DESIGN %s %s t%.2f place %d/%d %s %.2f/%d"%[("PASS" if ok else "SHORT"),label,p.finish,p.rank,job.get("place",6),metric,metric_value,job.get("value",0)])
			await process_frame
	print("EARNED ",wins,"/",count," individual designs in ",runs," races, ",incomplete," incomplete finishes, ",Time.get_ticks_msec()-started,"ms.")
	var missed:=maxi(1,count)-wins+incomplete
	print("Design drives ",missed," failures")
	quit(int(missed>0))
