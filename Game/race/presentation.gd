extends RefCounted
## A render frame can fall between two fixed 120 Hz physics ticks. Present a
## fraction of the last motion, starting at the current pose. Camera and cars
## always use the same time. There is no delayed target or follow spring.
##
## Restore before the next simulation. Never project through a camera cut,
## a teleport or a hidden frame. The guide, steering and collision solver
## see only the exact fixed-step transforms, even on a 240 Hz display.
const Driver = preload("res://race/driver.gd")
const Camera = preload("res://race/chase.gd")

class Motion:
	var subject: Node3D
	var camera: Camera
	var driver: Driver
	var horizon := 1.
	var latest := Transform3D.IDENTITY
	var translation := Vector3.ZERO
	var touchdown_step := Vector3.ZERO
	var angular := Quaternion.IDENTITY
	var ready := false
	var moving := false

	func _init(node: Node3D,car: Driver) -> void:
		subject = node
		camera = node as Camera
		driver = car

	func record(dt: float) -> void:
		var frame := subject.transform
		var car := camera.followed if camera else driver
		horizon = 1.
		touchdown_step = Vector3.ZERO
		translation = frame.origin-latest.origin
		moving = false
		if ready and subject.visible and translation.length_squared()<1.69:
			angular = (frame.basis*latest.basis.transposed()).get_rotation_quaternion()
			# A fast roll moves at about 3.9 degrees per tick. The larger
			# steps on a hard landing and view changes stay unprojected.
			moving = absf(angular.w)>.9984
		latest = frame
		ready = subject.visible
		if not car or not moving: return
		if car.reset_cooldown>=2. or car.reentry>=Driver.REENTRY_TIME:
			moving = false
		elif car.flight>=0.:
			# The current downward component expires at the receiving deck.
			horizon = maxf(0.,(1.-car.flight)*car.air_time/dt)
			# Only the normal component and free rotation end at contact.
			# Freezing the whole view for the rest of the tick can hold
			# it over half a metre behind the car on a fast touchdown.
			if horizon<1. and car.jump.active:
				touchdown_step = car.jump.receiving*Vector3(car.lateral_speed,0.,-car.jump.rate)*dt
		elif car.missed_time>0.:
			# Leaving the deck sideways changes reference frame. Project the
			# common fall instead of repeating the last approach displacement.
			translation = car.fall_offset(dt)-car.fall_offset()
			if camera: angular = Quaternion.IDENTITY
		elif car.air.contact_age==0. or car.contact_this_step:
			# Never repeat an overlap correction or the last downward step
			# after touchdown. Use the actual post-contact tyre velocity.
			var speed := maxf(car.speed,car.reverse_speed)*Driver.Dynamics.ROAD_RATE
			var side := clampf(car.lateral_speed,-speed,speed)
			var forward := car.road_velocity()
			translation = car.pose().basis*Vector3(side,0.,-forward)*dt
			angular = Quaternion.IDENTITY

	func show_at(part: float) -> void:
		if not moving: return
		var runout := touchdown_step*maxf(0.,part-horizon)
		part = minf(horizon,part)
		var extra := Quaternion.IDENTITY.slerp(angular,part)
		subject.transform = Transform3D(Basis(extra)*latest.basis,latest.origin+translation*part+runout)


var tracks: Array[Motion] = []
var submitted := false


func watch(subject: Node3D,car: Driver=null) -> void:
	tracks.append(Motion.new(subject,car))


func record(dt: float) -> void:
	for track in tracks: track.record(dt)


func show_at(part: float) -> void:
	if part<.0001:
		restore()
		return
	var fraction := minf(part,1.)
	for track in tracks: track.show_at(fraction)
	submitted = true


func restore() -> void:
	if not submitted: return
	for track in tracks:
		if track.moving: track.subject.transform = track.latest
	submitted = false
