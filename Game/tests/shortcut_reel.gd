extends "res://tests/drive_reel.gd"
## Re-run a measured branch using only the recorded control inputs.
## Positions are assertions, never animation keyframes. This tool is
## external to the Windows game, as are the temporary input files.

func take(vals: PackedStringArray) -> bool:
	if vals.size()!=2: return false
	var source:=vals[0]
	var label:=vals[1]
	for name in [source,label]:
		if not name.is_valid_filename() or "." in name: return false
	var input:=FileAccess.open(folder.path_join(source+".dat"),FileAccess.READ)
	if not input: return false
	var tape: Array=input.get_var(false)
	input.close()
	if tape.size()!=9: return false
	Profile.test_mode=true
	Profile.track=tape[0]
	Profile.cars[0]=tape[1]
	Profile.mode=Profile.TRIAL
	Profile.steering[0]=0
	var race:=START.instantiate() as Race
	root.add_child(race)
	current_scene=race
	race.set_physics_process(false)
	race.set_process_input(false)
	race.set_process_unhandled_input(false)
	race.input_enabled=false
	race.skip_intro()
	race.countdown=0.
	race.elapsed=0.
	race.huds[0].hide()
	var d:=race.drivers[0]
	if race.drivers.size()!=1 or d.model!=int(tape[1]):
		push_error("Unexpected replay grid or car "+str([race.drivers.size(),d.model,tape[1]]))
		return false
	race.course.cleared_markers.fill(0)
	for wheel in race.course.switches: wheel.take(0.,0)
	d.road_id=int(tape[2])
	d.distance=float(tape[3])
	d.speed=float(tape[4])
	d.nitro=d.tank_capacity
	d.meter=d.nitro
	d.draw_vehicle(0.)
	race.cameras[0].follow(d,0.,true)
	var records: Array=tape[5]
	if records.size()!=ceili(tape[7]/DT) or records.is_empty():
		push_error("Unexpected replay length "+str([records.size(),tape[7]]))
		return false
	frames=0
	if render:
		for i in 4:
			await process_frame
			await RenderingServer.frame_post_draw
		if not begin(label): return false
	var worst:=0.
	for tick in records.size():
		var row: Array=records[tick]
		d.input.gas=row[0]
		d.input.brake=row[1]
		d.input.steer=row[2]
		d.input.drift=row[3]
		d.input.boost=row[4]
		d.input.roll=row[5]
		d.input.flip=row[6]
		race._physics_process(DT)
		var offset:=d.pose().origin.distance_to(row[9])
		worst=maxf(worst,offset)
		if d.road_id!=row[7] or absf(d.distance-row[8])>.001 or offset>.001 or absf(d.speed-row[10])>.001:
			push_error("Replay %s tick %d road %d/%d station %.6f/%.6f speed %.5f/%.5f delta %.6f"%[
				label,tick,d.road_id,row[7],d.distance,row[8],d.speed,row[10],offset])
			return false
		if tick%2==0 and tick+1<records.size(): continue
		if render:
			await process_frame
			await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			if img.get_size()!=SIZE or not OS.is_process_running(encoder.pid): return false
			img.convert(Image.FORMAT_RGBA8)
			encoder.stdio.store_buffer(img.get_data())
		frames+=1
	if not end_movie(): return false
	print("REPLAY ",label," frames ",frames," ticks ",records.size()," maximum drift ",worst,
		" m, merge %.5f s, finish %.5f s, boost %.4f s"%[tape[6],tape[7],tape[8]])
	var ok:=absf(d.boost_seconds-tape[8])<.00001 and not d.missed_jumps
	current_scene=null
	race.queue_free()
	await process_frame
	await process_frame
	return ok
