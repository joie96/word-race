extends SceneTree
## Use --design=0..4 to compare stock, vinyl and bodywork on the same grid.
## The override is local to this benchmark process.
const Profile = preload("res://core/profile.gd")


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--design="):continue
		var text:=arg.trim_prefix("--design=")
		if not text.is_valid_int() or int(text)<0 or int(text)>=Profile.Designs.COUNT:
			push_error("Expected --design=0..4")
			quit(1)
			return
		Profile.loaded=true
		Profile.testing=true
		for seat in Profile.cars.size():
			var model:int=Profile.cars[seat]
			Profile.records.set_value("designs","car%d"%model,(1<<Profile.Designs.EXTRA)-1)
			Profile.choose_paint(seat,model,int(text))
		print("Fleet ",Profile.cars," designs ",Profile.paints)
	root.add_child.call_deferred(preload("res://core/benchmark.gd").new())
