extends Resource
## A page in the track picker. Images are external dependencies, so each
## complete menu selection is a single asynchronous resource request.
const Lang = preload("res://i18n/language.gd")
@export var id: int
@export var length_m: float
@export var jumps: int
@export var features := ""
@export var panel_width: float
@export var picture: Texture2D
@export var diagram: Texture2D
@export var journey: Curve2D


static func path(index: int) -> String:
	return "res://assets/Tracks/guides/%d.tres"%index


func feature_text() -> String:
	# Shipped guide resources store a short list of tags. Keep the saved
	# values intact so cached guides work immediately after a language switch.
	var tags := features.split("   •   ",false)
	for i in tags.size():
		tags[i] = Lang.feature(tags[i])
	return "   •   ".join(tags)
