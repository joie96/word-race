extends RefCounted
## English is the source language. Menu routing, save keys and race logic
## always use their original identifiers, regardless of the displayed text.
const German = preload("res://i18n/german.gd")
const CODES := ["en", "de"]
const NAMES := ["English", "Deutsch"]
const GROUPS := ["in a row", "with this car", "in this car", "top 2", "top 3", "top 4", "on Medium or higher", "on Hard", "Time Trial", "Quick Race"]
const PREFIXES := ["in","on","for","of","and","a","an","at","by","the","your","from","to","within","over","another"]
static var code := "en"
static var _captions := {}


static func set_language(value: String) -> void:
	code = value if value in CODES else "en"
	TranslationServer.set_locale(code)
	if code == "de" and _captions.is_empty():
		# Custom canvas labels sometimes arrive in capitals. Explicit captions
		# take priority over derived upper-case forms.
		_captions = German.TEXT.duplicate()
		for key: String in German.TEXT:
			var upper := key.to_upper()
			if not _captions.has(upper):
				_captions[upper] = German.TEXT[key].to_upper()


static func text(source: String) -> String:
	if code == "en": return source
	return _captions.get(source, source)


static func player_count(count: int) -> String:
	return German.COUNTS[count-2] if code=="de" and count in [2,3,4] else str(count)


static func word_groups() -> Array:
	return German.GROUPS if code == "de" else GROUPS


static func prefixes() -> Array:
	return German.PREFIXES if code == "de" else PREFIXES


static var _feature_keys := {}


static func feature(tag: String) -> String:
	# Existing asset packs use German tags. New guide exports use English.
	if _feature_keys.is_empty():
		for key: String in ["INVERTED FORK", "THREE-WAY FORK", "LOOP", "INVERTED", "VERTICAL HAIRPIN", "LOW HAIRPIN", "DIVE SHAFT", "STEEP CLIMB", "ICE PATCHES", "SPIRAL", "HALF RAMP", "CORKSCREW", "HIGH ROUTE", "SHORTCUT", "NARROWS", "WALL RIDE", "GALLERY", "RAMP", "FIRE WHEEL", "SLICK ICE"]:
			_feature_keys[German.TEXT[key]] = key
	return text(_feature_keys.get(tag, tag))
