extends RefCounted
## Existing landscape and detail transforms are the sole source of positions.
## One mesh per material, shared by every viewport. Native index-buffer LODs
## select a mesh separately for each viewer, including in split screen.
const LeafLevels = preload("res://world/leaf_levels.gd")
const Quality = preload("res://core/quality.gd")
const PATH := "res://assets/Specimens/"
const FLEET = preload("res://world/fleet.gdshader")
const SWIM = preload("res://world/swim.gdshader")
const BELL = preload("res://world/bell.gdshader")
const TIMBER = preload("res://world/timber.gdshader")
const FROST = preload("res://world/frost.gdshader")
const SPRIGS = preload("res://world/sprigs.gdshader")
const NEEDLES = preload("res://world/needles.gdshader")
const WALL_FERN = preload("res://world/wall_fern.gdshader")
const AGAVE = preload("res://world/agave.gdshader")
const BERRIES = preload("res://world/berries.gdshader")
const CORAL = preload("res://world/coral.gdshader")
const SEABED = preload("res://world/seabed.gdshader")
const MINERAL = preload("res://world/mineral.gdshader")
# Only the original placements of these formations are remapped.
# One unit of the source envelopes corresponds to ten model units.
const SANDSTONE := {"Boulder":"SandTable","Tor":"SandSpire","Scree":"SandSlabs"}
const MINERALS := {
	"clng":SANDSTONE, "ed1":SANDSTONE, "ed2":SANDSTONE,
	"om1":{"Scree":"GneissBank"}
}
# Asset, material slots, cell width, original range, palette, amplitude,
# and leaf/skin multiplier in linear light.
const TYPES := {
	"Meteor0":["rubble-pile-asteroid",["meteor"],326.,2110.,41,0.,Vector3.ONE],
	"Meteor1":["cratered-stony-asteroid",["meteor"],326.,2110.,42,0.,Vector3.ONE],
	"Meteor2":["two-lobed-asteroid",["meteor"],326.,2110.,43,0.,Vector3.ONE],
	"Lifeboat":["speedboat",["hull"],102.,1630.,30,0.,Vector3.ONE],
	"Nautilus":["submersible",["hull"],92.,1630.,27,0.,Vector3.ONE],
	"Orbiter":["comms-satellite",["hull"],163.,2110.,28,0.,Vector3.ONE],
	"Shuttle":["scifi-fighter",["hull"],118.,2110.,29,0.,Vector3.ONE],
	"SnowCrest":["snowy-boulder",["stone"],46.,435.,25,0.,Vector3(1.,1.072,1.176)],
	"CoolColumns":["basalt-columns",["stone"],63.,435.,26,0.,Vector3(1.37,1.372,1.556)],
	"SandTable":["red-sandstone-mesa",["stone"],74.,541.,21,0.,Vector3(1.124,1.846,2.104)],
	"SandSpire":["red-sandstone-hoodoo",["stone"],104.,1700.,22,0.,Vector3(1.043,1.741,1.973)],
	"SandSlabs":["red-sandstone-fallen-slabs",["stone"],46.,318.,23,0.,Vector3(1.08,1.76,2.08)],
	"GneissBank":["rock-outcrop",["stone"],43.,318.,24,0.,Vector3(1.61,1.693,1.809)],
	"Agave":["agave-rosette",["leaves"],41.,218.,19,0.,Vector3(.456,1.281,.911)],
	"IslandMaple":["sugar-maple",["trunk","leaves"],78.,1160.,17,.16,Vector3(1.09,1.86,.94)],
	"IslandBorder":["heliconia-clump",["leaves"],78.,1160.,18,.09,Vector3(1.33,1.71,1.21)],
	"FlameLily":["heliconia-clump",["leaves"],53.,435.,13,.13,Vector3(1.24,1.71,1.18)],
	"FlameGinger":["bird-of-paradise-plant",["leaves"],43.,218.,14,.085,Vector3(1.09,1.46,1.29)],
	"ShellGinger":["bird-of-paradise-plant",["leaves"],43.,218.,15,.078,Vector3(1.16,1.76,1.33)],
	"SilverReeds":["reed",["fronds"],46.,218.,16,.149,Vector3(.961,1.17,.927)],
	"GreenTurtle":["sea-turtle",["body"],62.,435.,20,0.,Vector3.ONE],
	"BannerFish":["reef-fish",["body"],53.,435.,1,0.,Vector3.ONE],
	"MoonRay":["manta-ray",["body"],62.,435.,2,0.,Vector3.ONE],
	"NightBells":["jellyfish",["body"],32.,435.,3,0.,Vector3.ONE],
	"StonePine":["pruned-garden-pine",["trunk","leaves"],46.,435.,0,.18,Vector3(1.43,2.38,1.08)],
	"RedMaple":["sugar-maple",["trunk","leaves"],64.,435.,4,.24,Vector3(1.22,1.23,1.04)],
	"CloudShrub":["juniper-shrub",["trunk","leaves"],58.,435.,1,.11,Vector3(1.16,2.38,.85)],
	# The spruce belt repeats three materials per cell. Group adjacent
	# trees, keeping the per-instance geometry, LODs and range intact.
	"Fir":["norway-spruce",["trunk","leaves"],75.,318.,5,.22,Vector3(1.82,2.28,2.83)],
	"AlpineFir":["snowy-spruce",["trunk","leaves","snow"],82.,435.,6,.14,Vector3(1.45,2.04,2.46)],
	"Winterberry":["bilberry-bush",["leaves"],76.,218.,7,.082,Vector3(1.21,1.56,1.07)],
	"WallFern":["harts-tongue-fern",["leaves"],44.,435.,31,.098,Vector3(.874,1.239,.943)],
	"TreeFern":["tree-fern",["leaves"],49.,435.,8,.21,Vector3(.94,1.65,.91)],
	"SplitLeaf":["split-leaf-monstera",["leaves"],39.,218.,8,.16,Vector3(.89,1.89,1.39)],
	"Reef":["kelp-seaweed",["fronds"],48.,311.,9,.857,Vector3(1.35,1.69,1.39)],
	"FanCoral":["coral-fan-purple",["fronds"],71.,435.,10,.347,Vector3(1.28,1.04,1.15)],
	"Tangles":["staghorn-coral",["body"],68.,435.,10,0.,Vector3(1.43,1.23,1.61)]
}
const ATTACHMENTS := {"GardenIsland":["IslandMaple","IslandBorder"],"NileAgave":["Agave"]}
# Original tree sockets on the floating porcelain bowl, in engine axes.
const MAPLES := [Vector4(-6.,.23,3.,.79),Vector4(2.,.23,-6.,.94),Vector4(6.,.23,2.,.68)]
# Radius in model metres, cycle time, phase and inward bank. Each of the
# three sites follows one continuous current shared by every viewport.
const MARINE := ["MoonRay","NightBells","GreenTurtle","BannerFish"]
const ROUTES := {
	"MoonRay": Vector4(16.3,25.4,1.08,.264),
	"GreenTurtle": Vector4(15.6,31.8,2.1,.19),
	"BannerFish": Vector4(12.4,19.1,3.56,.107)
}

class Swimmer extends MultiMeshInstance3D:
	var centre: Transform3D
	var route: Vector4

	func frame(seconds: float) -> Transform3D:
		# The model's nose points down local -Z. Differentiate the
		# horizontal orbit and the vertical swell so the body pitches
		# and rolls with the turn instead of sliding sideways.
		var a := route.z+seconds*TAU/route.y
		var along := Vector3(cos(a),0.,sin(a))
		var rise := 2.*a+.32
		var slope := 1.84*cos(rise)/route.x
		var nose := Vector3(-along.z,slope,along.x).normalized()
		var inward := -along
		var up := inward.cross(nose)
		var bank := route.w*(1.+.357*cos(3.*a-.7))
		var right := inward*cos(bank)-up*sin(bank)
		up=right.cross(nose)
		return centre*Transform3D(Basis(right,up,-nose),along*route.x+Vector3.UP*.92*sin(rise))

	func follow_current(seconds: float) -> void:
		transform=frame(seconds)


# One compact school on the sunlit ascent out of Abyss Run. The three
# body rhythms are independent, their direction of travel stays coherent.
const BANNERS := [Vector4(0.,.54,-4.,1.24),Vector4(-4.,.11,1.,.97),Vector4(4.4,1.44,3.21,.84)]


static func members(kind: String) -> Array[Transform3D]:
	var family: Array[Transform3D] = []
	if kind=="BannerFish":
		for child: Vector4 in BANNERS:
			var size := Basis.IDENTITY.scaled(Vector3.ONE*2.83*child.w)
			family.append(Transform3D(size,Vector3(child.x,child.y,child.z)))
	elif kind=="IslandMaple":
		for j in MAPLES.size():
			var socket: Vector4 = MAPLES[j]
			var axes := Basis(Vector3.UP,2.38*j).scaled(Vector3.ONE*socket.w)
			family.append(Transform3D(axes,Vector3(socket.x,socket.y,socket.z)))
	elif kind=="IslandBorder":
		for j in 10:
			var angle := TAU*j/10.
			var axes := Basis(Vector3.UP,angle)
			# The top of the original lawn is at .68. Bury each root in it.
			family.append(Transform3D(axes.scaled(Vector3.ONE*.339),axes*Vector3(12.01,.60,0.)))
	else:
		family.append(Transform3D.IDENTITY)
	return family


# At the same anchors keep the deep-rooted rock on steep cliffs and the
# glowing joint material close to magma. Other ledges can carry the snow
# cap or the cool, weathered columns without a change of footprint.
const CRESTS := {"Moraine":"SnowCrest","BasaltOrgan":"CoolColumns"}


static func crest_rows(kind: String,data: PackedFloat32Array) -> Array[PackedFloat32Array]:
	var native := PackedFloat32Array()
	var deep := PackedFloat32Array()
	for i in range(0,data.size(),12):
		var up := Vector3(data[i+3],data[i+4],data[i+5]).normalized()
		var p := Vector3(data[i+9],data[i+10],data[i+11])
		# Flat snow pockets catch a thick cap. On warmer slopes the
		# lower, jagged shapes show through. Use the same mix in all views.
		var sample_id := posmod(floori(p.x)*31+floori(p.z)*17,13)
		var usable := up.y>.856 and sample_id<9
		if kind=="BasaltOrgan":
			var vent := Vector2(p.x+4.,p.z-467.).length()
			var caldera := Vector2(p.x-444.,(p.z+175.)*.37).length()
			usable=up.y>.89 and sample_id<10 and p.y> -10. and caldera>65. and vent>80.
		if usable: native.append_array(data.slice(i,i+12))
		else: deep.append_array(data.slice(i,i+12))
	return [native,deep]


# Match close scenery to the shape of the exposed rock. A broad mesa
# stretched to the height of a hoodoo would smear the sediment layers.
static func mineral_batches(code: String,kind: String,data: PackedFloat32Array,batches: Dictionary) -> void:
	var type: String = MINERALS[code][kind]
	if kind=="Scree":
		batches[type]=data
		return
	for i in range(0,data.size(),12):
		var r := Vector3(data[i],data[i+1],data[i+2]).length()
		var z := Vector3(data[i+6],data[i+7],data[i+8]).length()
		var h := Vector3(data[i+3],data[i+4],data[i+5]).length()
		type="SandSpire" if sqrt(r*z)<h*.624 else "SandTable"
		if not batches.has(type): batches[type]=PackedFloat32Array()
		var selected: PackedFloat32Array = batches[type]
		selected.append_array(data.slice(i,i+12))


static func stone_seat(world: Node3D,origin: Vector3,axes: Basis) -> Transform3D:
	# Two cross sections of the same heightfield that Godot renders.
	# Bed the debris into the slope instead of tilting whole cliffs.
	var span := axes.y.length()
	var dx := axes.x*.48
	var dz := axes.z*.45
	var y: float = world.ground_at(origin)
	var u: float = world.ground_at(origin+dx)-world.ground_at(origin-dx)
	var v: float = world.ground_at(origin+dz)-world.ground_at(origin-dz)
	if not is_finite(y+u+v): return Transform3D(axes,origin)
	var slope := dx.normalized()*u/(2.*dx.length())+dz.normalized()*v/(2.*dz.length())
	var up := (Vector3.UP-slope.limit_length(.84)).normalized()
	origin.y=y-.116*span
	return Transform3D(Basis(Quaternion(Vector3.UP,up))*axes,origin)


static func finish(world: Node3D,shape: ArrayMesh,entry: Array) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var info: Dictionary = shape.get_meta("specimen")
	var role: String = info.slot
	var species: int = entry[4]
	var live := DisplayServer.get_name()!="headless"
	if role=="hull":
		mat.shader=FLEET
		if species==27: mat.set_shader_parameter("water_pattern",world.ICE)
		if species==30: mat.set_shader_parameter("sea_grid",world.water_grid())
	elif info.has("animation"):
		mat.shader=BELL if species==3 else SWIM
		mat.set_shader_parameter("period",info.lods[0].duration)
		mat.set_shader_parameter("water_pattern",world.ICE)
		mat.set_shader_parameter("frame_count",info.animation.frames)
		if live:
			# One immutable clip per species. All cameras share the phase.
			if not world.swimming.has(info.name):
				world.swimming[info.name]=ImageTexture.create_from_image(shape.get_meta("motion_sheet"))
			mat.set_shader_parameter("motion_sheet",world.swimming[info.name])
	else:
		mat.shader=TIMBER
		if role=="leaves":
			match species:
				0,1: mat.shader=NEEDLES
				7: mat.shader=BERRIES
				_: mat.shader=SPRIGS
		if species in [6,17,18]:
			mat.shader=preload("res://world/island_crown.gdshader") if role=="leaves" else preload("res://world/island_bark.gdshader")
			var first:=int(info.lods[0].vertices)
			var last:=first+int(info.lods[1].vertices)
			if species==6 and role!="snow":last=-1
			mat.set_shader_parameter("garden_first",Vector2i(first,last))
		if role=="body": mat.shader=CORAL
		if role=="fronds":
			mat.shader=SEABED
			if species!=16: mat.set_shader_parameter("water_pattern",world.ICE)
		if role in ["stone","meteor"]:
			mat.shader=MINERAL
			var mineral: String="rock_face_03" if role=="meteor" else world.surfaces.RELIEF[world.course.id][0]
			world.surfaces.bind_to(mat,"detail",mineral)
		if role=="snow": mat.shader=FROST
		elif species==19: mat.shader=AGAVE
		elif species==31:
			mat.shader=WALL_FERN
			if live: world.surfaces.blade(mat,"vein","anthurium_botany_01")
		mat.set_shader_parameter("sway",entry[5])
		mat.set_shader_parameter("height",shape.custom_aabb.end.y)
		var colour: Vector3 = entry[6] if role in ["leaves","body","stone","fronds"] else Vector3.ONE
		if role=="stone" and world.course.id==0:
			# The canyon is lit by a red sun, with blue reflected sky light.
			colour*=Vector3(.94,.599,.783)
		mat.set_shader_parameter("tint",colour)
	mat.set_shader_parameter("species",species)
	if live:
		var maps: Dictionary = info.spring if species==17 and info.has("spring") else info.maps
		for key: String in maps:
			mat.set_shader_parameter(key,Quality.texture(PATH+maps[key],world.quality))
	world.shader_list.append(mat)
	return mat


static func place(world: Node3D,kind: String,data: PackedFloat32Array,shadow: bool,elevated := 0) -> void:
	var entry: Array = TYPES[kind]
	var columns: float = entry[2]
	var floating := kind in ATTACHMENTS.GardenIsland
	var winter := kind=="AlpineFir"
	var mineral: bool = entry[1][0]=="stone"
	var meteor: bool = entry[1][0]=="meteor"
	var base_stone := mineral and kind not in CRESTS.values()
	var sockets := {}
	var reach := Quality.landscape_range(world.quality,entry[3],floating or meteor or kind in ["SandSpire","Orbiter","Shuttle"])
	var moving := ROUTES.has(kind)
	var anchor := Transform3D.IDENTITY
	columns=clampf(columns*.78,30.,192.)
	var family := members(kind)
	if moving:
		assert(data.size()==12,kind+" must have one encounter per course")
	var cells := {}
	for i in range(0,data.size(),12):
		var basis := Basis(Vector3(data[i],data[i+1],data[i+2]),Vector3(data[i+3],data[i+4],data[i+5]),Vector3(data[i+6],data[i+7],data[i+8]))
		var p := Vector3(data[i+9],data[i+10],data[i+11])
		# Two original ring placements inherit a roll past vertical.
		# Keep the heading and centre but align the canopy with the sky.
		if kind=="Shuttle" and basis.y.y<0.:
			basis=Basis(-basis.x,-basis.y,basis.z)
		if base_stone or meteor:
			if kind in ["SandSlabs","GneissBank"] and i<data.size()-12*elevated:
				var seat := stone_seat(world,p,basis)
				p=seat.origin
				basis=seat.basis
			basis=basis.scaled(Vector3.ONE*.1)
		if kind=="Fir" and not world.heights.is_empty():
			var soil: float = world.ground_at(p)
			if is_finite(soil): p.y=minf(p.y,soil-minf(1.48,basis.y.length()))
		var root := Transform3D(basis,p)
		if moving:
			anchor=root
			root=Transform3D.IDENTITY
		var cell := Vector2i(floori(p.x/columns),floori(p.z/columns))
		if not cells.has(cell): cells[cell]=[]
		var group: Array = cells[cell]
		if floating and not sockets.has(cell): sockets[cell]=PackedColorArray()
		for part in family:
			group.append(root*part)
			if floating:
				# Per-child inverse scale and yaw convert the shared parent
				# displacement to local space in the vertex shader.
				var axes := part.basis
				var list: PackedColorArray = sockets[cell]
				list.append(Color(p.x,p.z,1./axes.y.length(),atan2(-axes.x.z,axes.x.x)))
	var shapes: Array[ArrayMesh] = []
	var finishes: Array[ShaderMaterial] = []
	for role: String in entry[1]:
		var form := load(PATH+entry[0]+"-"+role+".res") as ArrayMesh
		if not form:
			push_error("Missing mesh for "+kind+" "+role)
			return
		if floating or winter: form=LeafLevels.overlap(form,winter)
		elif not moving: form=LeafLevels.pair_forms(form,kind,true) as ArrayMesh
		shapes.append(form)
		finishes.append(finish(world,form,entry))
		finishes[-1].set_meta("kind",kind)
	var box := shapes[0].custom_aabb
	var movement: float = {"Lifeboat":2.4,"Shuttle":12.6,"Nautilus":5.2,"Orbiter":6.2,"IslandMaple":1.54,"IslandBorder":2.64,"NightBells":1.72,"MoonRay":.72,"BannerFish":.95,"GreenTurtle":.46}.get(kind,entry[5]*1.7)
	for cell: Vector2i in cells:
		var list: Array = cells[cell]
		var bounds: AABB = (list[0] as Transform3D)*box
		var largest := .0
		for pose: Transform3D in list:
			bounds=bounds.merge(pose*box)
			var extent := pose.basis.get_scale()
			largest=maxf(largest,extent[extent.max_axis_index()])
		bounds=bounds.grow(movement*largest)
		var distance := minf(Quality.horizon(world.quality)*.987,reach+bounds.size.length()*.5*(anchor.basis.y.length() if moving else 1.))
		for j in shapes.size():
			var batch: MultiMeshInstance3D
			if moving:
				var guest := Swimmer.new()
				guest.centre=anchor
				guest.route=ROUTES[kind]
				guest.follow_current(world.clock)
				world.visitors.append(guest)
				batch=guest
			else:
				batch=MultiMeshInstance3D.new()
			batch.name=kind
			batch.multimesh=world.make_batch(kind,shapes[j],list,sockets.get(cell,PackedColorArray()))
			batch.material_override=finishes[j]
			batch.custom_aabb=bounds
			batch.lod_bias=largest*[.83,.94,1.][world.far_detail]
			if floating or winter:
				batch.multimesh.custom_aabb=bounds
				if floating:
					batch.lod_bias*=[1.68,2.21,2.82,3.04][Quality.option("lod",world.quality)-1]
				else:
					batch.lod_bias*=[.89,1.,1.21,1.52][Quality.option("lod",world.quality)-1]
				LeafLevels.bind(batch,kind)
			elif not moving:
				batch.multimesh.custom_aabb=bounds
				LeafLevels.transitions(batch)
			Quality.visibility(batch,distance,clampf(distance*.286,93.,537.))
			if not shadow: batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mineral or meteor: world.sightline.register(batch,list,world.shader_list)
			world.add_child(batch)
