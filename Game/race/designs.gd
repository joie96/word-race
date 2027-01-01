extends RefCounted
## The slot is local to one car. Zero always means the original casting.
const Lang = preload("res://i18n/language.gd")
const Fleet := preload("res://race/fleet.gd")
const Art := preload("res://race/design_art.gd")
const Hardware := preload("res://race/design_parts.gd")
const RIMS := ["Cross spokes", "Turbine wheels", "Five-spoke wheels", "Disc wheels",
	"Y-spokes", "Beadlock wheels", "Three-spoke wheels", "Star wheels"]
const EXTRA := 4
const COUNT := EXTRA+1
const FIRST_KIT := 2
const TYPES := ["Design","Paint","Modified","Modified","Body Kit"]


static func title(model: int, slot: int) -> String:
	return "Original" if slot==0 else Art.PRINTS[model][slot-1][0]


static func primary(model: int, slot: int) -> Color:
	if slot==0:return Fleet.COLORS[model]
	# On the dark Afterhours and Ghost 36 the second paint in the palette
	# reads better against the factory graphics than another near-black.
	if slot==1 and Fleet.NUMBER[model] in [11,36]:return Art.PRINTS[model][0][2]
	return Art.PRINTS[model][slot-1][1]


static func accent(model: int, slot: int) -> Color:
	return Fleet.ACCENTS[model] if slot==0 else Art.PRINTS[model][slot-1][3]


static func pattern(model: int, slot: int) -> String:
	return "res://assets/data/designs/%02d-%d.svg"%[Fleet.NUMBER[model],slot]


static func modified(slot:int) -> bool:
	return slot>=FIRST_KIT and slot<COUNT


static func parts(model:int,slot:int) -> String:
	if not modified(slot): return ""
	var labels: String = Hardware.PARTS[model][slot-FIRST_KIT]
	if Lang.code=="en": return labels
	var parts_list := labels.split(" & ")
	for i in parts_list.size():
		parts_list[i] = Lang.text(parts_list[i])
	return " & ".join(parts_list)


static func specification(model:int,slot:int) -> String:
	if not modified(slot):return ""
	return parts(model,slot)+"  ·  "+Lang.text(RIMS[Hardware.INSERTS[model][slot-FIRST_KIT]])


# Split longer parts lists only at a part boundary. Use the same layout
# during the garage preview and when awarding the new design.
static func equipment(model:int,slot:int) -> PackedStringArray:
	var lines:=PackedStringArray()
	if not modified(slot):return lines
	var fitted:=parts(model,slot).split(" & ")
	if fitted.size()==1:lines.append(specification(model,slot))
	else:
		var cut:=mini(fitted.size(),2)
		lines.append("  ·  ".join(fitted.slice(0,cut)))
		var bottom:=fitted.slice(cut)
		bottom.append(Lang.text(RIMS[Hardware.INSERTS[model][slot-FIRST_KIT]]))
		lines.append("  ·  ".join(bottom))
	return lines


static func view_angle(model:int,slot:int) -> float:
	return Hardware.VIEWS[model][slot-FIRST_KIT] if modified(slot) else 2.25
