@tool
extends EditorScenePostImport
## Fold the artist's alternate meshes into Godot's ordinary index-buffer
## LOD system. The renderer chooses a level separately for each viewport,
## including different views of the same tree or lamp. No per-frame script changes.
const LeafLevels = preload("res://world/leaf_levels.gd")
const LEVELS := {
	"Marina":[.021,.057,.142],
	"Sawmill":[.031,.083,.176],
	"Lumber":[.016,.052,.109],
	"LogRollers":[.013,.044,.118],
	"Ripsaw":[.016,.042,.127],
	"SawMotor":[.019,.051,.137],
	"Terminal":[.021,.061,.163],
	"Lotus":[.017,.051,.131],
	"SpruceB":[.0092,.023,.081],
	"StonePine":[.032,.081,.197],
	"AlpineFir":[.019,.042,.127],
	"LightMast":[.012,.037,.087],
	"RedMaple":[.032,.081,.197],
	"Palm":LeafLevels.CUTS.Palm,
	"Sisal":[.009,.028,.076],
	"Calathea":[.008,.024,.069],
	"Banana":[.014,.042,.118],
	"Starvine":[.018,.047,.12],
	"Trumpet":[.018,.047,.12],
	"Orchid":[.014,.042,.109],
	"OrchidSpray":[.015,.046,.114],
	"CometLily":[.011,.036,.101],
	"SolarLily":[.011,.036,.101],
	"ChimneySponge":[.011,.032,.069],
	"Serac":[.013,.038,.102],
	"BasaltOrgan":[.014,.042,.127],
	"PortalIntake":[.011,.033,.086],
	"HeatExchanger":[.011,.033,.086],
	"VortexCap":[.011,.033,.086],
	"Moraine":[.012,.037,.106],
	"ReefPlinth":[.018,.063,.133],
	"NileAgave":[.009,.028,.072],
	"FigGarden":[.02,.054,.14],
	"Bromeliad":[.013,.036,.092],
	"RockLily":[.013,.036,.092],
	"Bush":LeafLevels.CUTS.Bush,
	"Kapok":LeafLevels.CUTS.Kapok,
	"RainTree":LeafLevels.CUTS.RainTree,
	"HighAlbizia":LeafLevels.CUTS.HighAlbizia,
	"HighKapok":LeafLevels.CUTS.HighKapok,
	"Canopy":LeafLevels.CUTS.Canopy,
	"Raincrown":LeafLevels.CUTS.Raincrown,
	"Strangler":[.026,.061,.161],
	"FigArch":[.034,.093,.233],
	"RootArch":[.033,.088,.212],
	"Acacia":LeafLevels.CUTS.Acacia,
	"WingRoot":[.013,.044,.118],
	"ForkRoot":[.013,.044,.118],
	"LoopRoot":[.013,.044,.118],
	"BracketFungus":[.012,.035,.086],
	"Liana":[.009,.022,.054],
	"Loam":[.014,.042,.113],
	"Buttress":[.021,.067,.173],
	"Fir":[.013,.051,.172]
}


func _post_import(scene: Node) -> Object:
	var parts := {}
	for item: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
		parts[String(item.name)]=item
	for name: String in LEVELS:
		if not parts.has(name): continue
		var main: MeshInstance3D = parts[name]
		var geometry := main.mesh.surface_get_arrays(0)
		var count: int = geometry[Mesh.ARRAY_VERTEX].size()
		var lods := {}
		for i in LEVELS[name].size():
			var alt: MeshInstance3D = parts[name+"_Form"+str(i+1)]
			var layer := alt.mesh.surface_get_arrays(0)
			var indices: PackedInt32Array = layer[Mesh.ARRAY_INDEX]
			assert(indices.size()>0 and alt.transform==main.transform)
			for k in indices.size(): indices[k]+=count
			# The direction of the grain lives in UV2. Every attribute must
			# use the same vertex offsets as the new triangle indices.
			for stream in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TANGENT,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
				if geometry[stream] == null:
					assert(layer[stream] == null)
					continue
				assert(layer[stream] != null)
				geometry[stream].append_array(layer[stream])
			count += layer[Mesh.ARRAY_VERTEX].size()
			lods[LEVELS[name][i]]=indices
			alt.free()
		var result := ArrayMesh.new()
		result.resource_name = name
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,geometry,[],lods,Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		assert(result.surface_get_array_len(0)==count)
		main.mesh=result
	return scene
