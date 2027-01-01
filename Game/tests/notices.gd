extends SceneTree

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var edition_folder := "Review320/Windows" if "--stage-tour" in args else "WorldRace"
	if "--linux" in args:
		edition_folder = "Linux"
	var target := ProjectSettings.globalize_path("res://../Build/%s/Licenses.txt"%edition_folder)
	var file := FileAccess.open(target,FileAccess.WRITE)
	if not file:
		quit(1)
		return
	file.store_line("World Race "+str(ProjectSettings.get_setting("application/config/version"))+" – credits and licenses")
	file.store_line("")
	file.store_line("Sound effects and music")
	file.store_line("ElevenLabs Sound Effects v2 – engines, gear shifts, tires, NitroX, rings, impacts, confirmations and menu sounds")
	file.store_line("ElevenLabs Sound Effects v2 – three dinosaur calls and a jaw snap for Jade Delta, Thunder Falls and Jungle Rush")
	file.store_line("These recordings were selected, edited and mixed for the game.")
	file.store_line("")
	file.store_line("Audio generated through Higgsfield and edited for World Race")
	file.store_line("Mirelo SFX 2.0 – vehicle sounds, ambience and effects")
	file.store_line("ElevenLabs Music v2.5 – Solar Wind, Aurora, Wild Current and Ember Trail")
	file.store_line("The menu music is based on the earlier recording of Solar Wind.")
	file.store_line("Sound – earlier recordings of Updraft, Ice Spark, Mirage, Arc Flash and Starting Line")
	file.store_line("")
	file.store_line("ElevenLabs Music v2 – 71 instrumental recordings")
	file.store_line("Each of the 56 special cup races and 15 Highway 35 races has its own recording.")
	file.store_line("The tracks were edited, mixed and looped for World Race.")
	file.store_line("The nine tracks you can select directly are part of this collection.")
	file.store_line("")
	file.store_line("Models and textures from Poly Haven, ambientCG, CC0 Materials, Grab3D, Mint and tevy (CC0 1.0)")
	file.store_line("https://polyhaven.com/license")
	file.store_line("https://docs.ambientcg.com/license/")
	file.store_line("https://cc0materials.com/license")
	file.store_line("https://creativecommons.org/publicdomain/zero/1.0/")
	var folder := ProjectSettings.globalize_path("res://../Art/Environment/")
	var credits := {}
	for table in ["surfaces","models","leaves","specimens","reef","lava","ice","plates","architecture","moss","seabed","encounters","wetland"]:
		var manifest := FileAccess.open(folder.path_join(table+".csv"),FileAccess.READ)
		if not manifest:
			push_error("Missing "+table+" credits")
			quit(1)
			return
		var columns := manifest.get_csv_line()
		var artist := columns.find("artist")
		var source := columns.find("source")
		if artist<0 or source<0:
			push_error("Missing credit fields in "+table)
			quit(1)
			return
		while not manifest.eof_reached():
			var entry := manifest.get_csv_line()
			if entry.size()==columns.size(): credits[entry[source]]=entry[artist]
	var urls := credits.keys()
	urls.sort()
	for url: String in urls: file.store_line(credits[url]+"  "+url)
	file.store_line("")
	file.store_line("Godot Engine "+str(Engine.get_version_info().string))
	file.store_line(Engine.get_license_text())
	var refs := Engine.get_copyright_info()
	for component in refs:
		file.store_line("\n"+component.name)
		for p in component.parts:
			for line in p.copyright: file.store_line(line)
			file.store_line(p.license)
	var licenses := Engine.get_license_info()
	for title in licenses:
		file.store_line("\n"+title+"\n"+licenses[title])
	file.close()
	print("Engine notices: ",refs.size()," components / ",licenses.size()," licenses.")
	quit()
