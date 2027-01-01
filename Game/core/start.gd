extends Node

# Source builds already contain the assets. The two desktop release binaries
# carry the game code and a small directory fingerprint for each shared PCK.
const INDEX := "res://shared_packs.json"
const MENU := "res://menu/menu.tscn"


func _ready() -> void:
	_start.call_deferred()


func _start() -> void:
	if FileAccess.file_exists(INDEX):
		var packs: Array = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
		var folder := OS.get_executable_path().get_base_dir()
		for i in range(4):
			var filename := "WorldRace-Data-%02d.pck" % (i + 1)
			var path := folder.path_join(filename)
			if not _matches(path, packs[i]) or not ProjectSettings.load_resource_pack(path, false):
				_missing(filename)
				return
		print_verbose("World Race: four local game packs ready.")
	if get_tree().change_scene_to_file(MENU) != OK:
		_missing("World Race")


# Check the table of contents, including its resource hashes, without
# scanning several gigabytes on every start. Repair verifies every byte.
func _matches(path: String, expected: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() != int(expected.size_bytes):
		return false
	var index := int(expected.index)
	file.seek(index)
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(file.get_buffer(file.get_length() - index))
	return hash.finish().hex_encode() == expected.sha256


func _missing(filename: String) -> void:
	var message := "Could not load %s. Put all four .pck files from the same release next to the game." % filename
	if OS.get_locale_language() == "de":
		message = "%s konnte nicht geladen werden. Lege alle vier .pck-Dateien derselben Version neben das Spiel." % filename
	printerr(message)
	if DisplayServer.get_name() != "headless":
		OS.alert(message, "World Race")
	get_tree().quit(2)
