extends RefCounted
## Accelerations in metres per second squared on an unbanked straight. The
## changes of slope follow the four visible steps in the reference launches.
## Linear interpolation in speed keeps the delivery continuous at each shift.
# The timing between the measured pads and gates corresponds to 74.1
# road metres per second at 199 mph. Convert the longitudinal drivetrain
# velocity to track coordinates once. Tyre rotation uses actual travel.
const ROAD_RATE := 5./6.
# Losses at the contact patch. The steering rack and the jet stay free.
# Four wheels on ice carry nearly nine tenths of their lateral momentum
# into the next 100 ms. Two dry wheels still provide useful traction.
const ICE_BRAKE := .685
const ICE_DRIVE := .36
const ICE_RELAX := .914

static func ice_grip(frozen: float) -> float:
	# A split contact loads the remaining dry tyres disproportionately.
	return 1.-ICE_RELAX*frozen*(1.+.32*(1.-frozen))
const GATE_SPEED := 88.85
const SPEED := [0.,10.,14.,17.,20.,25.,30.,35.,39.,43.,47.,51.,55.,60.,65.,70.,75.,80.,85.,90.,110.]
const PULL := [50.,50.,32.,20.2,18.1,13.8,12.72,10.8,8.1,8.01,7.8,7.35,6.5,5.24,4.41,3.6,2.71,2.17,1.55,1.,.38]
const TORQUE := [.8,.88,.95,1.03,1.1,1.18]
# Relative curb mass for each class. 1.09 is the centre of the field.
const MASS := [.79,.88,.98,1.09,1.21,1.34,1.48]
const TRACTION := [46.5,48.9,51.3,53.7,56.1,58.5]


# Body-specific response, independent of engine and boost ratings.
# x: rear breakaway, y: recovery of grip, z: spring rebound, w: roll.
# Coefficients multiply continuous forces. No drift is triggered by a class.
const Chassis = preload("res://race/fleet.gd").Chassis
const HANDLING := {
	Chassis.TOURING: Vector4(1.,1.,1.,1.),
	Chassis.LIGHT: Vector4(1.02,1.10,1.085,.97),
	Chassis.AERO: Vector4(.89,1.16,.85,.82),
	Chassis.DRIFT: Vector4(1.16,.91,.98,1.04),
	Chassis.MUSCLE: Vector4(1.08,.96,1.025,1.07),
	Chassis.TRUCK: Vector4(.86,1.06,.83,1.16),
	Chassis.SPEED: Vector4(.97,1.,.93,.89)
}


static func top_speed(speed: int) -> float:
	return 75.1+speed*1.4


# Absolute NX capacity and charge per second both increase with the
# rating. A higher rating also fills a larger share of the tank each
# second at equal drift and gives more thrust at speed.
static func capacity(boost: int) -> float:
	return 84.+boost*4.


static func charging(boost: int) -> float:
	return 1.+(boost-4)*.057


static func jet_factor(boost: int) -> float:
	return .974+boost*.024


static func grip(rating: int) -> float:
	return TRACTION[rating-1]/52.5


static func slide_demand(steer: float,speed: float,balance: float) -> float:
	# A slight movement at the rack should never request full rear slip.
	# Bias the middle of the curve per chassis, keeping both endpoints.
	var angle := inverse_lerp(.09,1.,clampf(absf(steer),.09,1.))
	var pressure := lerpf(angle,smoothstep(.0,1.,angle),.64)
	pressure += (balance-1.)*3.*pressure*(1.-pressure)
	return pressure*smoothstep(20.,34.,speed)


static func brake_force(braking: int,mass: float) -> float:
	return (30.6+1.8*braking)*(1.+(1.09-mass)*.14)


# The heavier bodies can recover some braking energy into the NX tank.
# Limit credit to speed lost to the pedal itself: a climb, barrier,
# ordinary coasting or speed cap must never be able to recharge it.
static func recovery(mass: float,truck: bool,before: float,after: float,brake: float,force: float,dt: float) -> float:
	if mass<=1.09 or brake<=.08 or after>=before: return 0.
	var speed_lost := minf(before-after,force*brake*dt)
	var rate := .0046*(mass-1.09)+(.00072 if truck else 0.)
	return (before+after)*speed_lost*rate*smoothstep(29.,53.,.5*(before+after))


static func pull(speed: float) -> float:
	var j := clampi(SPEED.bsearch(speed),1,SPEED.size()-1)
	return lerpf(PULL[j-1],PULL[j],clampf(inverse_lerp(SPEED[j-1],SPEED[j],speed),0.,1.))


static func acceleration(speed: float, torque: float, gas: float, brake: float, grade: float, bonus: float, force := 36.) -> float:
	var throttle := gas*(1.-brake)
	var drive := pull(speed)*torque*(1.+.45*bonus)+bonus*2.7
	var resistance := 1.84+.00058*speed*speed
	var slope := clampf(grade*8.15,-7.,7.)
	return drive*throttle-resistance*(1.-throttle)-force*brake+slope


# Body inertia controls how quickly a steering force builds up. A long
# chassis and a heavy motor also take longer to reverse on countersteer.
static func steering_inertia(mass: float,wheelbase: float,grip_factor: float) -> float:
	var length := clampf(wheelbase/2.84,.85,1.29)
	return clampf(pow(mass/1.09,.72)*sqrt(length)/sqrt(grip_factor),.76,1.34)


static func rack_rate(speed: float,inertia: float,reversing: bool,unwind: bool) -> float:
	if reversing: return 10.1/sqrt(inertia)
	if unwind: return 8.67/sqrt(inertia)
	return lerpf(6.36,5.08,smoothstep(22.,88.,speed))/sqrt(inertia)


static func lateral_grip(speed: float,load: float,drift: float,traction: float,mass := 1.09) -> float:
	# Gradual breakaway and recovery at the tyre patch. A heavy body
	# carries more lateral momentum after releasing the steering.
	var slip := smoothstep(4.,22.,absf(load))*smoothstep(5.,33.,speed)
	# The rear slides, but the front wheels retain lateral authority
	# while the driver countersteers through a change in direction.
	var front := lerpf(13.6,9.42,drift)*(1.-slip*lerpf(.24,.157,drift))
	return front*traction*sqrt(1.09/mass)


static func lateral_limit(grip_factor: float,wheelbase: float,mass: float) -> float:
	# Gameplay units of lateral acceleration, calibrated to the radii
	# of the toy tracks. More grip helps both braking and turn-in.
	var stance := clampf(1.-(wheelbase-2.84)*.073,.94,1.04)
	return 69.8*grip_factor*stance*pow(1.09/mass,.41)


# For a wheel held at full lock the required lateral force grows with
# v²/r. A drift rotates the tail and allows a smaller radius, at the
# expense of slip, speed and a finite time to recover grip on exit.
static func lock_rate(speed: float,grip_factor: float,wheelbase: float,slide: float,mass := 1.09,load := 0.) -> float:
	var velocity := speed*ROAD_RATE
	var geometric := velocity*.518/maxf(1.43,wheelbase)
	var lateral := lateral_limit(grip_factor,wheelbase,mass)/maxf(velocity,1.)
	var pivot := lerpf(2.42,2.06,smoothstep(18.,69.,speed))*(.45+.55*grip_factor)
	var bite := 1.+.087*load*(1.-slide)
	var drift_gain := 1.+slide*lerpf(.31,.67,smoothstep(28.,78.,speed))
	return minf(geometric,minf(pivot,lateral*bite)*drift_gain)


# Road curvature and cross-track error affect the steering rack only
# when an assist has explicitly been selected. Input always wins over a
# correction towards the same side of the road.
static func correction(level: int,turn: float,heading: float,manual: float,slip: float,lock: float) -> float:
	if level<=0 or lock<.01: return 0.
	var feed: float = [.0,.221,.485,.876][level]
	var damping: float = [.0,1.087,2.48,4.561][level]
	var release := 1.-.73*smoothstep(.22,.96,absf(manual)/lock)
	var angle := feed*turn-damping*heading*release
	return clampf(angle,-lock*feed,lock*feed)*(1.-slip*.57)


# Signed change in the local road axes, after parallel transport over a
# crest or bank. Adding it to a local bearing preserves its world heading.
static func transport(before: Basis,after: Basis) -> float:
	var z := Quaternion(before.y,after.y)*before.z
	return atan2(-after.x.dot(z),after.z.dot(z))

static func airborne_velocity(seconds: float,charged: bool,gravity: Vector2,pace: float) -> float:
	# Two acceleration phases meet at the apex. A higher landing truncates
	# the descent. Use seconds since departure so the arc retains the same
	# launch impulse on a tall drop. The road solver handles spatial range.
	var rise := 59.8 if charged else 43.9
	var peak := rise/(37.27*gravity.x)
	var vertical := (seconds-peak)*37.27*(gravity.x if seconds<peak else gravity.y)
	return minf(153.,sqrt(pace*pace+vertical*vertical))
