extends SceneTree
## Verify the route topology, not just the presence of lighting data.
## --layout can run before the light bake on a headless build machine.
const Course = preload("res://race/course.gd")
const Field = preload("res://world/radiance.gd")
var failures := 0
var checks := 0
var total := 0
var endpoints := 0


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		if failures<=10: push_error(message)


func verify_file(course: Course, field: Field) -> void:
	var key: String = Course.KEYS[course.id]
	var src := FileAccess.open(Field.PATH%key,FileAccess.READ)
	expect(src!=null,key+" missing bake")
	if not src:return
	expect(src.get_buffer(4).get_string_from_ascii()==Field.SIGNATURE,key+" signature")
	expect(src.get_32()==Field.SIZE,key+" resolution")
	expect(src.get_32()==field.points.size(),key+" samples")
	expect(src.get_32()==field.stamp(),key+" outdated lighting")
	var bytes := Field.BYTES
	expect(Field.SIZE==128 and Field.STEP<=18. and field.points.size()<=2048,key+" bake spec")
	var sample := Image.create_empty(Field.SIZE, Field.SIZE, true, Image.FORMAT_RGB8)
	expect(sample.get_data_size()==bytes and sample.get_mipmap_count()==7,key+" radiance layout")
	expect(src.get_length()==16+bytes*field.points.size(),key+" size")
	for n in field.points.size():
		var tile := src.get_buffer(bytes)
		var total_energy := 0
		var variation := 0
		for i in range(0,Field.SIZE*Field.SIZE*3-3,17):
			total_energy += tile[i]
			variation += absi(tile[i]-tile[i+3])
		expect(total_energy>512 and variation>10,key+" empty sample "+str(n))
		for mip in range(1,8):
			var first := sample.get_mipmap_offset(mip)
			var last := bytes if mip==7 else sample.get_mipmap_offset(mip+1)
			var light := 0
			for i in range(first,last,maxi(1,(last-first)/113)):
				light+=tile[i]
			expect(light>0,key+" dark mip %d in probe %d"%[mip,n])
	src.close()


func _initialize() -> void:
	var check_files := not OS.get_cmdline_user_args().has("--layout")
	for id in Course.NAMES.size():
		var course := Course.new(id)
		var field := Field.new()
		field.locate(course)
		total += field.points.size()
		expect(field.route.size()==course.roads.size(),"Missing links")
		var jumps := 0
		var delta := 0.
		var gap := 0.
		for e in course.roads:
			var label := "%s section %d"%[Course.NAMES[id],e.id]
			var chain := field.route[e.id]
			expect(chain.size()>=2 and e.length/(chain.size()-1)<=Field.STEP+.001,label+" density")
			expect(e.end>e.start and e.fraction(e.start)==0. and e.fraction(e.end)==1.,label+" progress range")
			for i in chain.size():
				var p := e.sample(e.length*float(i)/(chain.size()-1))
				var measured := field.points[chain[i]]
				delta = maxf(delta,measured.distance_to(p.origin+p.basis.y*1.63))
				expect(measured.is_finite(),label+" invalid position")
			for exit_id in e.exits:
				var peer := field.route[exit_id][0]
				endpoints+=1
				if chain[-1]!=peer:
					jumps+=1
					gap=maxf(gap,field.points[peer].distance_to(field.points[chain[-1]]))
					expect(false,label+" light discontinuity to "+str(exit_id))
		print(Course.KEYS[id]," ",field.points.size()," seams ",jumps," maximum seam ",snappedf(gap,.001)," offset ",snappedf(delta,.001))
		expect(delta<1.,"Sample offset above one metre "+Course.KEYS[id])
		if check_files: verify_file(course,field)
	print("%d light checks, %d failures. Positions %d, transitions %d"%[checks,failures,total,endpoints])
	quit(1 if failures else 0)
