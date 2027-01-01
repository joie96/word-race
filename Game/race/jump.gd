extends RefCounted
## The two surveyed arcs calibrate the take-off strip. Thrust is integrated
## in metres, not latched at the edge. A wheel can reach any point on the
## receiving road. A stacked road must be cleared at its actual leading edge.
const Course = preload("res://race/course.gd")
var low: Course.Road
var high: Course.Road
var lower: Course.Road
var upper: Course.Road
var surface: Course.Road
var address: Course.Road
var active := false
var split := false
var cleared := false
var crossed := false
var grounded := false
var contact := 0.
var station := 0.
var frame := Transform3D.IDENTITY
var lip := Transform3D.IDENTITY
var receiving := Basis.IDENTITY
var short_m := 0.
var long_m := 0.
var short_y := 0.
var long_y := 0.
var peak_low := 0.
var peak_high := 0.
var slope := 0.
var fall := 0.
var remaining := 0.
var rate_low := 0.
var rate_high := 0.
var power := 0.
var thrust := 0.
var impulse := 0.
var effort := 0.
var elapsed := 0.
var travelled := 0.
var altitude := 0.
var vertical := 0.
var rate := 0.
var kick := 0.
var phase := 0.
var margin := 0.
var launch_base := 0.
var gap := 0.


func configure(c: Course,ramp: Course.Road) -> void:
	high = c.roads[ramp.exits[0]]
	low = c.roads[ramp.exits[1]]
	upper = c.roads[high.exits[0]]
	lower = c.roads[low.exits[0]]
	split = not lower.exits.has(upper.id)
	lip = high.frames[0]
	var long_end := high.frames[-1].origin-lip.origin
	var short_end := low.frames[-1].origin-lip.origin
	long_y = long_end.y
	short_y = short_end.y
	long_end.y = 0.
	short_end.y = 0.
	long_m = long_end.length()
	short_m = short_end.length()
	gap = long_m-short_m


func launch(energy: float,entry: float,speed: float,lift: float,duration_low: float,duration_high: float) -> void:
	active = true
	grounded = false
	crossed = false
	cleared = false
	kick = 0.
	elapsed = 0.
	phase = 0.
	travelled = 0.
	altitude = 0.
	contact = 0.
	station = 0.
	margin = clampf(.95+.019*(speed-76.)+.012*(entry-72.),.34,1.94)
	# Keep both height profiles exact at their endpoints, also for a
	# downhill launch. A small margin accommodates the vehicle wheelbase.
	peak_low = maxf(3.,absf(low.height)+lift)
	peak_high = maxf(3.,absf(high.height)+lift)
	var velocity := clampf((speed-81.)*.133+(entry-72.)*.059,-5.,5.2)
	rate_high = long_m/duration_high+velocity
	# On a few steep launches a short arc has a faster average pace.
	# Keep the measured long duration and give the jet positive thrust
	# even there, instead of braking when the player opens the valve.
	rate_low = minf(short_m/duration_low+velocity,rate_high-4.25)
	thrust = clampf(energy,0.,1.38)
	impulse = 0.
	effort = 0.
	power = smoothstep(0.,1.,thrust)
	rate = lerpf(rate_low,rate_high,minf(1.,thrust))
	vertical = rate*lerpf((short_y+4.*peak_low)/short_m,(long_y+4.*peak_high)/long_m,power)
	surface = lower
	address = high if power>.5 else low
	receiving = upper.frames[0].basis if power>.5 else lower.frames[0].basis
	frame = lip


func estimate() -> float:
	return lerpf(short_m,long_m,power)/maxf(1.,rate)


func impact_distance(y: float) -> float:
	# Positive root of the current ballistic curve on the way down.
	return (slope+sqrt(maxf(0.,slope*slope-4.*fall*y)))/maxf(2.*fall,.00001)


func progress(dt: float,seconds: float,force: float,lane: float,contact_height: float) -> void:
	var start := thrust
	var previous := travelled
	var before := altitude
	thrust = minf(1.38,thrust+seconds*force)
	effort += seconds
	var avg := .5*(start+thrust)
	kick *= exp(-dt*.34)
	rate = maxf(24.,lerpf(rate_low,rate_high,minf(1.,avg))+kick+maxf(0.,avg-1.)*7.)
	var dx := rate*dt
	elapsed += dt
	travelled += dx
	# A force changes speed first. Integrating its contribution over the
	# distance flown gives an early pulse more reach than a late one.
	impulse += dx*avg
	power = smoothstep(0.,1.,impulse/maxf(.0001,travelled))
	# Recompute the parabola with the current range and elevation.
	# Interpolating two unrelated heights at the same x can run the
	# short arc underground before the long one reaches its apex.
	var span := lerpf(short_m,long_m,power)
	var peak := lerpf(peak_low,peak_high,power)
	slope = (lerpf(short_y,long_y,power)+margin+4.*peak)/span
	fall = 4.*peak/(span*span)
	altitude = travelled*(slope-fall*travelled)+contact_height
	if dt>.00001: vertical = (altitude-before)/dt
	if not crossed and travelled>=long_m:
		crossed = true
		var t := clampf((long_m-previous)/maxf(.00001,dx),0.,1.)
		var plane := upper.sample(0.,lane).origin.y-lip.origin.y
		var bottom := lerpf(before,altitude,t)+upper.frames[0].basis.x.y*lane
		cleared = not split or bottom>=plane
		# A late impulse below the bridge never teleports a car through it.
	surface = upper if cleared else lower
	contact = travelled-long_m if cleared else travelled-short_m
	if not split and not cleared: contact *= lower.length/gap
	contact = clampf(contact,0.,surface.length-.001)
	var deck := surface.sample(contact)
	var above := lip.origin.y+altitude-deck.origin.y
	grounded = travelled>=short_m and above<=.0 and vertical<=0.
	# Maintain longitudinal order while flying over a stretch of pavement.
	# On a shared landing both links have the same finish line.
	var long_path := cleared or (not crossed and power>.5)
	address = high if long_path else low
	var runway := long_m if long_path else short_m
	station = minf(1.,travelled/runway)*address.length
	if grounded or travelled>=runway:
		address = surface
		station = contact
	# Estimate time to actual contact, including the longer fall under
	# a raised road. Integrate the remaining fraction monotonically when
	# another burst changes range halfway through a roll.
	var touch := impact_distance(deck.origin.y-lip.origin.y-contact_height)
	var expect_upper := 0.
	if split and not cleared:
		var headroom := long_m*(slope-fall*long_m)+contact_height-long_y
		expect_upper = smoothstep(-5.3,.0,headroom)*(1.-smoothstep(.0,8.,travelled-long_m))
		touch = lerpf(touch,maxf(long_m,impact_distance(long_y-contact_height)),expect_upper)
	remaining = maxf(0.,touch-travelled)
	if grounded: phase = 1.
	elif dx>0.:
		phase = minf(.99998,phase+(1.-phase)*dx/(dx+maxf(.013,remaining)))
	receiving = deck.basis.slerp(upper.frames[0].basis,expect_upper) if expect_upper>0. else deck.basis
	# Use the surveyed centres and banks. Only vertical clearance and
	# forward impulse decide which ground is reachable, never a turn input.
	if travelled<short_m:
		var close := low.sample(low.length*travelled/short_m)
		var far := high.sample(high.length*travelled/long_m)
		frame = close.interpolate_with(far,power)
	elif not crossed:
		var far := high.sample(high.length*travelled/long_m)
		var fade := smoothstep(.0,7.,above)
		if split: fade *= 1.-(1.-expect_upper)*smoothstep(long_m-9.,long_m,travelled)
		frame = deck.interpolate_with(far,power*fade)
	else:
		frame = deck
	frame.origin.y = lip.origin.y+altitude
	if grounded: frame = deck


func pose(lane: float) -> Transform3D:
	return Transform3D(frame.basis,frame.origin+frame.basis.x*lane)


func reset() -> void:
	active = false
	grounded = false
