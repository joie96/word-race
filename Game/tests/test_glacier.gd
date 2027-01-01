extends SceneTree
## Compare the same car and controls on the same road, with the frozen
## pools enabled and disabled. Also survey each separate dry line and
## compare the physical contacts to the texels sent to the road shader.
const Profile = preload("res://core/profile.gd")
const Course = preload("res://race/course.gd")
const Driver = preload("res://race/driver.gd")
const Fleet = preload("res://race/fleet.gd")
const DT := 1./120.
const LINKS := {37:[0,11],38:[2,13],40:[4,6,13],41:[9,23],44:[4,12,19]}
const FLOODED := {40:[4,6],41:[9,23],44:[4,12,19]}
var angles := Vector2.ZERO
var distances := Vector2.ZERO
var rolling := 0
var min_slip := INF
var min_early_slip := INF
var checks := 0
var failed := 0
var measures := 0
var stopping := 0.
var power := 0.
var steering := 0.
var coast := Vector2.ZERO
var changed := 0
var total := 0
var frozen := 0
var widest := 0.
var narrow := INF


func expect(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		if failed<15: printerr("FAIL ",label)
		failed+=1


func car(c: Course,e: Course.Road,s: float,x: float,id: int) -> Driver:
	var d := Driver.new(c,0,id,true,true)
	d.road_id = e.id
	d.distance = e.at(s)
	d.speed = 76.
	d.lane = x
	return d


# Find a solid patch in which the full wheelbase fits. Adjoining
# contacts can have very different friction on a ragged edge.
func footprint(e: Course.Road) -> Vector2:
	for s in range(int(e.ice.x)+4,int(e.ice.y)-5,2):
		for x in range(-5,6):
			if e.ice_coverage(s,x)<.99:continue
			var clear := true
			for i in range(-3,4):
				for j in range(-2,3):
					if e.ice_coverage(s+i,x+j*.62)<.99:
						clear=false
						break
				if not clear:break
			if clear:return Vector2(s,x)
	return Vector2.ZERO


func run_axles(c: Course,e: Course.Road,at: Vector2,id: int,label: String) -> void:
	var pair := e.ice
	var s := at.x
	var x := at.y
	var dry := car(c,e,s,x,id)
	var ice := car(c,e,s,x,id)
	var normal := car(c,e,s,x,id)
	var slide := car(c,e,s,x,id)
	var ground := car(c,e,s,x,id)
	var loose := car(c,e,s,x,id)
	var engine := car(c,e,s,x,id)
	var spin := car(c,e,s,x,id)
	var contacts := e.frozen_axles(s,x,.0,Fleet.FRONT_AXLE[id],Fleet.REAR_AXLE[id],Fleet.TYRES[id])
	expect(contacts.is_equal_approx(Vector2.ONE),label+"four tyres")
	# Resolve the local tyre forces with the same initial conditions,
	# fixed station and bank. Test complete moving laps separately.
	for d in [ice,slide,loose,spin]:
		d.cold_axles=contacts
		d.ice_slip=1.
	engine.speed=35.
	spin.speed=35.
	engine.input.gas=1.
	spin.input.gas=1.
	dry.input.brake = 1.
	ice.input.brake = 1.
	normal.input.steer = 1.
	slide.input.steer = 1.
	ground.lateral_speed=7.
	loose.lateral_speed=7.
	for tick in 12:
		e.ice=Vector2.ZERO
		dry._drive(DT,e,s)
		normal._drive(DT,e,s)
		ground._drive(DT,e,s)
		engine._drive(DT,e,s)
		e.ice=pair
		ice._drive(DT,e,s)
		slide._drive(DT,e,s)
		loose._drive(DT,e,s)
		spin._drive(DT,e,s)
	expect(ice.speed-dry.speed>1.,label+"longer braking")
	expect(engine.speed>spin.speed and spin.speed>35.,label+"reduced tyre drive")
	power+=(spin.speed-35.)/(engine.speed-35.)
	expect(is_equal_approx(normal.steer,slide.steer) and absf(slide.steering_rate/normal.steering_rate-1.)<.003,label+"unchanged turn-in")
	min_early_slip=minf(min_early_slip,slide.tire_slip-normal.tire_slip)
	expect(slide.tire_slip-normal.tire_slip>.001,label+"early slip")
	# Let the rack travel past the first half of its range before
	# comparing the heading with the actual direction of motion.
	for tick in 12:
		e.ice=Vector2.ZERO
		normal._drive(DT,e,s)
		e.ice=pair
		slide._drive(DT,e,s)
	min_slip=minf(min_slip,slide.tire_slip-normal.tire_slip)
	expect(slide.tire_slip-normal.tire_slip>.014,label+"body leads velocity")
	expect(loose.lateral_speed-ground.lateral_speed>1.8,label+"carries momentum")
	expect(not loose.drift and not slide.drift and not ice.drift,label+"no automatic drift")
	expect(ice.nitro<=dry.nitro+.01 and loose.nitro<=ground.nitro+.01,label+"no free boost")
	stopping+=(76.-ice.speed)/(76.-dry.speed)
	steering+=slide.steering_rate/normal.steering_rate
	coast+=Vector2(ground.lateral_speed,loose.lateral_speed)/7.
	measures+=1
	slide.input.steer=-1.
	for tick in 26:slide._drive(DT,e,s)
	expect(slide.steering_rate<0. and slide.steer<0.,label+"countersteer")
	for tick in 62:loose._drive(DT,e,pair.y+6.)
	expect(loose.ice_slip==0. and loose.cold_axles==Vector2.ZERO,label+"grip recovers")

# Match dry and icy runs from the same world pose. Each pair gets the
# same steering pulse without assistance. Use both signs and take half
# the difference so any camber and intrinsic turn cancel out.
func rolling_test(c: Course,e: Course.Road,p: Vector2,id: int,label: String) -> void:
	var pair := e.ice
	var response := Vector2.ZERO
	var rack := Vector2.ZERO
	var offset := Vector2.ZERO
	var valid := true
	for surface in 2:
		if surface==0:e.ice=Vector2.ZERO
		for side in [-1.,1.]:
			var d:=car(c,e,p.x,p.y,id)
			d.speed=61.
			d.input.steer=side
			d.input.gas=.28
			for i in 30:
				d.step(DT,(i+1)*DT)
			valid=valid and d.road_id==e.id and d.rail_contacts==0 and not d.drift and not d.jump.active
			if surface:valid=valid and d.ice_slip>.75
			else:valid=valid and d.ice_slip==0.
			response[surface]+=d.tire_slip*side*.5
			rack[surface]+=d.steer*side*.5
			offset[surface]+=d.lane*side*.5
		e.ice=pair
	expect(valid,label+"moving pair on the same road")
	expect(absf(rack.x-rack.y)<.003,label+"rolling rack")
	expect(response.y>response.x+.015 and offset.y<offset.x-.02,label+"rolling sideslip "+str([response,offset]))
	rolling+=1
	angles+=response
	distances+=offset


# A corridor long enough for the four tyres during the quarter-second
# test. The next verification also checks every wheel while in motion.
func rolling_start(e: Course.Road) -> Vector2:
	for s in range(int(e.ice.x)+4,int(e.ice.y)-22,2):
		for x in range(-5,6):
			var clear:=true
			for j in range(-2,17):
				for y in [-1.6,0.,1.6]:
					if e.ice_coverage(s+j,x+y)<.99:
						clear=false
						break
				if not clear:break
			if clear:return Vector2(s,x)
	return Vector2.ZERO

func check_band(c: Course,e: Course.Road) -> void:
	var pair := e.ice
	var label := "%s road %d "%[Course.ALL_KEYS[c.track_id],e.id]
	expect(e.height==0. and e.wall==0 and e.action!="wall",label+"driving surface")
	expect(pair.x>=119. and e.length-pair.y>115.,label+"free entrance and exit")
	expect(e.action!="ramp" or e.length-pair.y>205.,label+"dry take-off")
	expect(e.frost==c.frost and e.frost_row>0,label+"physical data")
	expect(e.ice_coverage(pair.x-1.,0.)==0. and e.ice_coverage(pair.y+1.,0.)==0.,label+"dry limits")
	var field := c.frost
	var area := Vector2i.ZERO
	var mixed := 0
	var different := 0
	var ref := 0
	var open := 0
	var crossing := 0
	var joined := 0
	var splits := 0
	var flooded := false
	var expected: bool = e.id in FLOODED.get(c.track_id,[])
	for s in range(int(pair.x),int(pair.y),1):
		var inside := 0
		var samples := 0
		var prev := 0
		var run := 0
		var free := 0
		for ix in range(-48,49):
			var x := ix*.25
			if absf(x)>e.width(s)-1.:continue
			var coverage := e.ice_coverage(s,x)
			samples+=1
			if coverage>.01:
				run=0
				inside+=1
				if coverage<.99: mixed+=1
			else:
				run+=1
				free=maxi(free,run)
			var behind := e.ice_coverage(s-1.,x)
			if absf(coverage-behind)>.65:different+=1
			if ix%8==0:
				var pix := int((.5+x/field.span)*field.width)
				var row := int(e.frost_v(s)*field.height+.5)
				var test_s := pair.x+(row+.5-e.frost_row)/field.rate
				var test_x := ((pix+.5)/field.width-.5)*field.span
				if test_s<pair.y:
					var v := field.bytes[row*field.width+pix]
					ref+=1
					if absf(e.ice_coverage(test_s,test_x)-smoothstep(102.,153.,v))>.0001:prev+=1
		expect(prev==0,label+"texel agreement")
		if free<13:
			crossing+=1
			expect(expected and s>pair.x+8. and s<pair.y-8.,label+"expected spill "+str(s))
		else:
			narrow=minf(narrow,free*.25)
		var full := free==0 and e.ice_coverage(s,e.width(s))>.99 and e.ice_coverage(s,-e.width(s))>.99
		if full:
			if not flooded:splits+=1
			joined+=1
		flooded=full
		if inside==0:open+=1
		widest=maxf(widest,float(inside)/samples)
		area+=Vector2i(inside,samples)
	if expected:
		expect(splits==1 and joined>=10 and joined<=24 and crossing<=48,label+"short, continuous full-width crossing")
	else:
		expect(not joined and not crossing,label+"dry bypass")
	expect(ref>800 and mixed>120 and different>180,label+"broken shores")
	expect(open>=5 and area.x>.15*area.y and area.x<.55*area.y,label+"isolated pools")
	for pad in e.pads:
		for i in range(-5,6):
			for j in range(-3,4):
				expect(e.ice_coverage(pad.x+i,pad.y+j)==0.,label+"dry pad")
	frozen+=area.x
	total+=area.y
	var point := footprint(e)
	expect(point!=Vector2.ZERO,label+"approachable")
	if point==Vector2.ZERO:return
	for id in Fleet.NAMES.size():
		run_axles(c,e,point,id,label+str(id)+" ")
	var start := rolling_start(e)
	expect(start!=Vector2.ZERO,label+"rolling patch")
	if start!=Vector2.ZERO:
		for id in Fleet.NAMES.size():
			rolling_test(c,e,start,id,label+str(id)+" ")
	# Rotate the actual wheel positions across each mapped shoreline.
	var split := false
	var other := false
	for offset in range(-28,29):
		var axles := e.frozen_axles(point.x,offset*.25,.15,Fleet.FRONT_AXLE[0],Fleet.REAR_AXLE[0],Fleet.TYRES[0])
		if axles==Vector2.ZERO:other=true
		if axles.x>.2 and axles.x<.8:split=true
	if split and other:changed+=1
	print(label,"frozen %.1f%% full-width dry %d m ice %d m comparison at %.1f / %.1f"%[100.*area.x/area.y,open,joined,point.x,point.y])


func _initialize() -> void:
	Profile.loaded=true
	Profile.testing=true
	Profile.players=1
	Profile.mode=Profile.TRIAL
	Profile.steering[0]=0
	var bands := 0
	for track in Course.Tour.CLASSIC+Course.Tour.EXTRAS:
		var c := Course.new(track)
		var present := []
		for e in c.roads:
			if e.ice.y==0.: continue
			check_band(c,e)
			bands+=1
			present.append(e.id)
		expect(present==LINKS.get(track,[]),"frozen roads "+str(track))
		expect((c.frost!=null)==LINKS.has(track),"field allocation "+str(track))
	expect(bands==12 and measures==444 and changed==bands,"all bands, all cars, split grip")
	expect(stopping>.28*measures and stopping<.48*measures,"brakes still bite but take markedly longer")
	expect(power>.5*measures and power<.8*measures,"wheel traction across fleet")
	expect(coast.y>.85*measures and coast.y<.96*measures,"ice keeps lateral momentum")
	expect(coast.x<.3*measures and distances.y<distances.x*.23,"controlled response on dry asphalt")
	print("Ice ",bands," fields, ",measures," same-location tests, braking ",stopping/maxi(1,measures)," steering ",steering/maxi(1,measures))
	print("Drive gain at 35 m/s (ice/dry) ",power/maxi(1,measures))
	print("Lateral velocity at 100ms dry/ice ",coast/maxi(1,measures)," dry strip ",narrow,"m occupied ",100.*frozen/maxi(1,total),"%, maximum ",100.*widest,"%")
	print("Measured radians 0.1s, 0.2s ",min_early_slip," ",min_slip," split ",changed," of 12")
	expect(rolling==measures,"rolling runs for every car and location")
	print("After 250 ms, dry/ice left-right mean, sideslip (deg) ",angles*(180./PI/maxi(rolling,1))," lateral displacement (m) ",distances/maxi(rolling,1))
	print("Glaciers ",checks," checks, ",failed," failures")
	quit(1 if failed else 0)
