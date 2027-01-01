extends RefCounted
## Samples of the best complete time trial, recorded at 15 Hz. Packed numeric
## values only (no object deserialization). The ghost never enters race order.
const Profile = preload("res://core/profile.gd")
const Driver = preload("res://race/driver.gd")
const Vehicle = preload("res://race/vehicle.gd")
const STEP := 1.0/15
# New recordings retain the full sprung pose. Keep the original route
# fields first so earlier six-float ghosts use the same timing index.
const WIDTH := 11
const LEGACY := 6
const POSE_FORMAT := 0x47530000
var stride := WIDTH
var data := PackedFloat32Array()
var progress := PackedFloat32Array()
var wheel_path := PackedFloat32Array()
var recording := PackedFloat32Array()
var rig: Vehicle
var state: Driver
var previous := 0.0
var comparison := 0.0
var file: String


func setup(parent: Node3D, driver: Driver) -> void:
	file = Profile.ghost_name(driver.course.track_id)
	if Profile.testing or not FileAccess.file_exists(file): return
	var stream := FileAccess.open(file,FileAccess.READ)
	if not stream or stream.get_length()<52 or stream.get_length()>2000000: return
	var car := stream.get_32()
	if car>=POSE_FORMAT:
		car -= POSE_FORMAT
		stride = WIDTH
	else: stride = LEGACY
	if not Profile.licensed(car): return
	data = stream.get_buffer(stream.get_length()-4).to_float32_array()
	if data.size()%stride or data.size()<stride*2: return
	for val in data:
		if not is_finite(val): return
	for i in range(0,data.size(),stride):
		if data[i+3]<0 or data[i+3]>=driver.course.roads.size() or absf(data[i+1])>128.: return
		# The first grid crossing can be against traffic. Negative stations
		# refer to the end of the circuit and are resolved modulo lap length.
		if absf(data[i])>driver.course.length_m*6.: return
		if stride==LEGACY:
			if absf(data[i+4])>TAU+.02: return
		else:
			var axis := Quaternion(data[i+7],data[i+8],data[i+9],data[i+10])
			if absf(axis.length_squared()-1.)>.001: return
			var pos := Vector3(data[i+4],data[i+5],data[i+6])
			if pos.length_squared()>1.0e11: return
	build_index(driver)
	rig = Vehicle.new()
	parent.add_child(rig)
	rig.build(car,-1,false,true)
	rig.visible = false
	state = Driver.new(driver.course,0,car,false,true)


# A route change can move the station coordinate backwards without
# moving the car back. Reconstruct the same continuous timing reference
# from existing six-float recordings and retain the original pose data.
func build_index(driver: Driver) -> void:
	progress.resize(data.size()/stride)
	wheel_path.resize(progress.size())
	var offset := 0.
	var length := driver.course.length_m
	for n in progress.size():
		var k := n*stride
		var travelled := data[k]-data[k-stride] if n else 0.
		var road := driver.course.roads[int(data[k+3])]
		if n and road.neighbours(int(data[k-stride+3])):
			var old := driver.course.roads[int(data[k-stride+3])]
			var s := road.local_m(fposmod(data[k],length))
			var p := road.sample(s,data[k+1]).origin
			var delta := road.at(s)-old.at(old.local_point(p,s).x)
			offset -= delta
			travelled -= delta
		offset = move_toward(offset,0.,absf(travelled)*.32/road.rate)
		progress[n] = maxf(progress[n-1] if n else 0.,data[k]+offset)
		# The timing index stores first passage. Wheel travel, on the other
		# hand, continues through U-turns and changes sign in reverse gear.
		if not n:continue
		var step := travelled/road.rate
		if stride==WIDTH:
			var delta:=Vector3(data[k+4]-data[k-stride+4],data[k+5]-data[k-stride+5],data[k+6]-data[k-stride+6])
			step=delta.length()
			if step>14.:step=0. # Respawn cut, as in update().
			elif not road.height:
				var q:=Quaternion(data[k+7],data[k+8],data[k+9],data[k+10]).normalized()
				if delta.dot(q*Vector3.BACK)>.15*step:step=-step
		wheel_path[n]=wheel_path[n-1]+step


func pose_at(k: int) -> Transform3D:
	if stride==WIDTH:
		var q := Quaternion(data[k+7],data[k+8],data[k+9],data[k+10]).normalized()
		return Transform3D(Basis(q),Vector3(data[k+4],data[k+5],data[k+6]))
	# Reconstruct the camera-independent pose stored by the original build.
	state.distance = data[k]
	state.lane = data[k+1]
	state.heading = data[k+2]
	state.road_id = int(data[k+3])
	state.flight = state.course.flight(state.distance,state.road_id)
	if state.flight<0.: return state.body_frame()
	var road := state.road()
	state.air_time = road.length/77.
	state.air.launch(road.frames[0].basis,state.mass,88.,73.,0.,0.,road.height>0.)
	state.air.rotation = Quaternion(Vector3.RIGHT if absf(data[k+5])==2. else Vector3.FORWARD,data[k+4])
	return state.body_frame()


func update(time: float, driver: Driver) -> void:
	while time>=recording.size()/WIDTH*STEP and recording.size()<490000:
		var frame := driver.body_frame()
		var q := frame.basis.get_rotation_quaternion().normalized()
		var p := frame.origin
		recording.append_array(PackedFloat32Array([driver.distance,driver.lane,driver.yaw,float(driver.road_id),p.x,p.y,p.z,q.x,q.y,q.z,q.w]))
	if not rig: return
	compare_at(driver.ranked_distance,driver.finish if driver.finish>0 else time)
	var tick := time/STEP
	var start := floori(tick)*stride
	if start+2*stride>data.size():
		rig.visible = false
		return
	var next := start+stride
	var frac := fposmod(tick,1.)
	var first := pose_at(start)
	var second := pose_at(next)
	# A respawn is a cut. Interpolating it would sweep the ghost through
	# other cars, rails and the underside of the deck.
	if first.origin.distance_squared_to(second.origin)>196.:
		rig.transform = first if frac<.5 else second
	else: rig.transform = first.interpolate_with(second,frac)
	state.distance = lerpf(data[start],data[next],frac)
	state.lane = lerpf(data[start+1],data[next+1],frac)
	state.heading = lerp_angle(data[start+2],data[next+2],frac)
	state.road_id = state.course.resolve(state.distance,int(data[start+3] if frac<.5 else data[next+3])).id
	state.flight = state.course.flight(state.distance,state.road_id)
	rig.visible = driver.pose().origin.distance_squared_to(rig.position)>8.
	var path := lerpf(wheel_path[start/stride],wheel_path[start/stride+1],frac)
	Vehicle.roll(rig.body,path-previous,0)
	previous = path


func compare_at(distance: float, time: float) -> void:
	# Compare at equal distance even after the recorded car has finished.
	var lo := 0
	var hi := progress.size()-1
	while lo<hi:
		var mid := (lo+hi)/2
		if progress[mid]<distance: lo = mid+1
		else: hi = mid
	var index := float(lo)
	if lo>0 and progress[lo]>progress[lo-1]:
		index = float(lo-1)+clampf(inverse_lerp(progress[lo-1],progress[lo],distance),0.,1.)
	comparison = time-index*STEP


func save(car: int) -> void:
	if Profile.testing or recording.size()>=490000: return
	var temp := file+".new"
	var stream := FileAccess.open(temp,FileAccess.WRITE)
	if not stream:
		push_warning("Could not save the time trial ghost.")
		return
	stream.store_32(POSE_FORMAT+car)
	stream.store_buffer(recording.to_byte_array())
	stream.flush()
	var valid := stream.get_error()==OK and stream.get_position()==4+recording.size()*4
	stream.close()
	if not valid or DirAccess.rename_absolute(temp,file)!=OK:
		push_warning("Could not update the time trial ghost.")
