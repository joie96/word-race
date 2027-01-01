extends RefCounted
## Compiled from Art/Liveries/Bodyshop.blend.
const INSERTS := [
	[4, 1, 7], # Reefline GT
	[6, 0, 4], # Snapfire
	[7, 2, 1], # Double Barrel
	[0, 5, 1], # Ton Breaker
	[6, 4, 5], # Cutback
	[2, 0, 1], # Undertow
	[0, 5, 4], # Far Strider
	[2, 1, 6], # Pipe Dream
	[0, 7, 2], # Forty Below
	[0, 3, 6], # Sunlance
	[1, 6, 3], # Crossdraft
	[7, 1, 4], # Vector X12
	[2, 0, 6], # Afterhours
	[4, 3, 0], # Street Comet
	[6, 1, 7], # Airstrike
	[7, 2, 6], # Wild Colt
	[3, 6, 1], # Boltfang
	[1, 4, 7], # Xyron
	[7, 3, 2], # Flashpoint
	[1, 4, 3], # Kitehawk
	[3, 6, 1], # Starburn
	[6, 2, 4], # Piston Riot
	[0, 5, 3], # Octane Eight
	[1, 0, 4], # Kaze RS
	[2, 1, 7], # Torchline
	[6, 5, 0], # Overcrank
	[2, 7, 3], # Sixteen Red
	[6, 2, 4], # Trickster
	[6, 0, 2], # Big Bore 460
	[7, 3, 6], # Dragstrip GT
	[3, 2, 7], # Mach Rush
	[6, 1, 4], # Vortex V8
	[0, 2, 7], # Daredevil
	[7, 6, 3], # Nightform
	[0, 7, 6], # Torque Beat
	[3, 4, 1], # Ghost 36
	[5, 6, 7], # Jawbreaker
]
const PARTS := [
	["Side exhaust", "Side skirts & Front splitter", "Auxiliary lights & Bull bar & Running boards"],
	["Tail fins", "Front splitter & Side skirts", "Rear wing & Side vents & Hood vents & Front splitter"],
	["Rear spoiler", "Rear wing", "Tail fins & Front splitter & Side exhaust"],
	["Hood scoop", "Bull bar", "Auxiliary lights & Side exhaust & Roll bar"],
	["Running boards", "Front splitter", "Auxiliary lights & Bull bar & Roll bar"],
	["Hood vents", "Hood scoop & Side skirts", "Rear diffuser & Front splitter & Side vents"],
	["Front splitter", "Auxiliary lights & Bull bar", "Rear wing & Running boards & Hood vents"],
	["Front splitter", "Side skirts", "Tail fins & Front splitter & Side vents"],
	["Rear spoiler", "Bull bar", "Rear wing & Hood vents & Front splitter"],
	["Side vents", "Tail fins", "Rear wing & Front splitter & Side skirts"],
	["Side exhaust", "Side skirts & Front splitter", "Rear diffuser & Tail fins & Side vents"],
	["Side vents", "Hood scoop & Front splitter", "Side skirts & Rear diffuser & Wing endplates & Front splitter"],
	["Side exhaust", "Side skirts & Front splitter", "Hood scoop & Rear diffuser & Hood vents & Side vents"],
	["Side vents", "Front splitter", "Rear wing & Side exhaust & Side skirts"],
	["Front splitter", "Tail fins", "Rear wing & Front splitter & Side vents"],
	["Hood vents", "Side skirts & Side exhaust", "Rear spoiler & Front splitter & Side vents"],
	["Side exhaust", "Front splitter", "Rear wing & Side skirts & Side vents"],
	["Side skirts", "Tail fins", "Rear wing & Front splitter & Side vents"],
	["Side exhaust", "Front splitter", "Rear wing & Side vents & Front splitter"],
	["Side exhaust", "Side skirts", "Rear wing & Side vents & Front splitter"],
	["Side vents", "Front splitter", "Side skirts & Rear diffuser & Side exhaust"],
	["Side skirts", "Front splitter", "Tail fins & Side vents & Front splitter"],
	["Wing endplates", "Front splitter", "Rear diffuser & Side skirts & Intake housing"],
	["Hood vents", "Side skirts & Front splitter", "Hood scoop & Rear diffuser & Side vents"],
	["Side exhaust", "Hood scoop & Side skirts", "Front splitter & Rear diffuser & Hood vents & Side vents"],
	["Side exhaust", "Auxiliary lights", "Side skirts & Bull bar & Roll bar"],
	["Side vents", "Front splitter", "Tail fins & Side exhaust & Intake housing"],
	["Front splitter", "Side exhaust", "Rear wing & Side skirts & Side vents"],
	["Side vents", "Side exhaust & Front splitter", "Rear spoiler & Side skirts & Front splitter"],
	["Side vents", "Front splitter", "Rear wing & Side exhaust & Front splitter"],
	["Side exhaust", "Bull bar", "Hood scoop & Tail fins & Front splitter"],
	["Side vents", "Front splitter", "Side skirts & Rear diffuser & Side exhaust"],
	["Side vents", "Side exhaust", "Rear spoiler & Side skirts & Front splitter"],
	["Side skirts", "Front splitter", "Tail fins & Side vents & Front splitter"],
	["Rear spoiler", "Side exhaust", "Rear wing & Front splitter & Hood vents"],
	["Side vents", "Tail fins", "Rear wing & Front splitter & Side exhaust"],
	["Running boards", "Bull bar", "Auxiliary lights & Side skirts & Roll bar"],
]
const VIEWS := [
	[1.317, 2.22, 2.353],
	[0.99, 2.22, 2.263],
	[0.99, 0.99, 0.99],
	[2.22, 2.411, 0.96],
	[2.025, 2.22, 0.96],
	[2.22, 2.22, 0.838],
	[2.22, 2.353, 2.263],
	[2.22, 2.22, 0.99],
	[0.99, 2.411, 2.263],
	[2.025, 0.99, 0.99],
	[1.317, 2.22, 0.838],
	[2.025, 2.22, 0.838],
	[1.317, 2.22, 0.838],
	[2.025, 2.22, 0.99],
	[2.22, 0.99, 0.99],
	[2.22, 1.317, 0.99],
	[1.317, 2.22, 0.99],
	[2.22, 0.99, 0.99],
	[1.317, 2.22, 0.99],
	[1.317, 2.22, 0.99],
	[2.025, 2.22, 0.838],
	[2.22, 2.22, 0.99],
	[0.99, 2.22, 2.284],
	[2.22, 2.22, 0.838],
	[1.317, 2.22, 0.838],
	[1.317, 2.411, 0.96],
	[2.025, 2.22, 2.284],
	[2.22, 1.317, 0.99],
	[2.025, 1.317, 0.99],
	[2.025, 2.22, 0.99],
	[1.317, 2.411, 0.99],
	[2.025, 2.22, 0.838],
	[2.025, 1.317, 0.99],
	[2.22, 2.22, 0.99],
	[0.99, 1.317, 2.263],
	[2.025, 0.99, 0.99],
	[2.025, 2.411, 0.96],
]
const FRAMES := [
	Vector3(7.81144, 0.79081, 1.85226), # Reefline GT
	Vector3(7.1406, 0.57226, 1.65757), # Snapfire
	Vector3(7.1406, 0.55073, 1.67985), # Double Barrel
	Vector3(9.28618, 0.96965, 2.25194), # Ton Breaker
	Vector3(8.42784, 0.77685, 1.98678), # Cutback
	Vector3(7.19955, 0.51738, 1.67779), # Undertow
	Vector3(7.96845, 0.6539, 1.83759), # Far Strider
	Vector3(7.52279, 0.52229, 1.78386), # Pipe Dream
	Vector3(7.20604, 0.49701, 1.63627), # Forty Below
	Vector3(7.73619, 0.5372, 1.83665), # Sunlance
	Vector3(7.1406, 0.40493, 1.64669), # Crossdraft
	Vector3(7.57883, 0.49783, 1.71968), # Vector X12
	Vector3(7.25998, 0.50448, 1.72332), # Afterhours
	Vector3(7.67371, 0.59665, 1.7536), # Street Comet
	Vector3(7.56904, 0.4382, 1.71961), # Airstrike
	Vector3(7.1406, 0.41229, 1.66436), # Wild Colt
	Vector3(7.21567, 0.53022, 1.68264), # Boltfang
	Vector3(7.1406, 0.42471, 1.64985), # Xyron
	Vector3(9.0124, 0.69179, 2.09889), # Flashpoint
	Vector3(7.34541, 0.50969, 1.69121), # Kitehawk
	Vector3(8.63921, 0.62874, 1.99337), # Starburn
	Vector3(7.29613, 0.47202, 1.67311), # Piston Riot
	Vector3(7.88726, 0.5565, 1.7891), # Octane Eight
	Vector3(7.70457, 0.5622, 1.83552), # Kaze RS
	Vector3(7.32562, 0.60483, 1.72879), # Torchline
	Vector3(8.97479, 0.82839, 2.12168), # Overcrank
	Vector3(7.34937, 0.58059, 1.72589), # Sixteen Red
	Vector3(7.68452, 0.68634, 1.76893), # Trickster
	Vector3(7.1406, 0.50564, 1.67582), # Big Bore 460
	Vector3(7.1406, 0.53343, 1.65438), # Dragstrip GT
	Vector3(7.46156, 0.67197, 1.79072), # Mach Rush
	Vector3(7.59871, 0.46582, 1.78849), # Vortex V8
	Vector3(7.1406, 0.61486, 1.64069), # Daredevil
	Vector3(7.2139, 0.52301, 1.70378), # Nightform
	Vector3(7.1406, 0.51847, 1.63141), # Torque Beat
	Vector3(7.1406, 0.61966, 1.66283), # Ghost 36
	Vector3(8.82759, 0.8008, 2.08076), # Jawbreaker
]
