extends SceneTree

const Course = preload("res://race/course.gd")


func _initialize() -> void:
	for id in 3:
		var course := Course.new(id)
		var samples := []
		var steps := ceili(course.length_m / 2.0)
		var alt := []
		for step in range(steps):
			var d := step * course.length_m / steps
			var sample := cross_section(course, d, false)
			samples.append(sample)
			if id == 2:
				sample.append(course.wall(d))
				if d >= course.split.x - 3 and d <= course.split.y + 3:
					var fork := cross_section(course, d, true)
					fork.append(0)
					fork.append(step)
					alt.append(fork)
		var folder := ProjectSettings.globalize_path("res://../Art/Tracks/")
		var filename := ["route", "cloud", "satellite"][id] as String
		var output := FileAccess.open(folder.path_join(filename+".json"), FileAccess.WRITE)
		if id == 0: output.store_string(JSON.stringify(samples))
		else:
			var jumps := []
			for jump in course.jumps: jumps.append([jump.x,jump.y])
			output.store_string(JSON.stringify({"main":samples, "alt":alt, "length":course.length_m, "gaps":jumps}))
		output.close()
		print(filename, " ", steps, " samples, ", course.length_m, " m, jumps ", course.jumps, " / split ", course.split, " / pads ", course.pads)
		print(Array(course.offsets).map(func(m): return roundi(m)))


func cross_section(course: Course, d: float, branch: bool) -> Array:
	var pose := course.frame_at(d, 0, branch)
	var sample := [course.width_at(d)]
	for axis in [pose.origin, pose.basis.x, pose.basis.y]:
		sample.append_array([axis.x, -axis.z, axis.y])
	return sample


func _process(_delta: float) -> bool:
	return true
