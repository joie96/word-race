extends RefCounted
## Generated from plan.py, routes.txt and lineup.txt. Physical IDs and menu rows are independent.
const FIRST := 15
const COUNT := 7
const CODES := [
	"tide", "polar", "sun", "magma", "core",
	"gravity", "wild", "orbit",
]
const FAMILY := [
	7, 0, 5, 0, 5,
	6, 4, 1, 3, 2,
	6, 3, 1, 2, 4,
]
const FINALS := [
	14, 30, 44, 54, 84,
	94, 24, 63, 74,
]
const CLASSIC := [
	1, 2, 3, 0, 4,
	5, 6, 7, 8, 9,
	10, 11, 12, 13, 14,
]
const ACTIVE := [
	1, 38, 2, 47, 58,
	91, 30, 3, 79, 29,
	86, 57, 8, 44, 13,
	14, 27, 78, 71, 19,
	54, 9, 62, 33, 23,
	73, 93, 84, 77, 51,
	12, 20, 70, 6, 94,
	4, 5, 41, 92, 48,
	34, 24, 10, 11, 37,
	72, 22, 90, 63, 0,
	40, 81, 7, 53, 64,
	74,
]
const EXTRAS := [
	38, 47, 58, 91, 30,
	79, 29, 86, 57, 44,
	27, 78, 71, 19, 54,
	62, 33, 23, 73, 93,
	84, 77, 51, 20, 70,
	94, 41, 92, 48, 34,
	24, 37, 72, 22, 90,
	63, 40, 81, 53, 64,
	74,
]
const CUPS := [
	"Highway 35", "Sky to Sea", "Polar Rush", "Sun Chaser", "Magma Rising",
	"Core Breaker", "Gravity Shift", "Wild Voltage", "Final Orbit",
]
const ACCENTS := [
	"ffc650", "44dfef", "aae3ff", "ffbf53", "ff814b",
	"ff9c88", "bbadff", "8ae677", "e99bff",
]
const PROFILES := [
	"Wildcard", "Rookie", "Pro", "Wildcard", "Elite",
	"Elite", "Wildcard", "Pro", "Elite",
]
const DEMAND := [
	[1, 1, 1, 1, 1, 4, 5, 5, 3, 3, 1, 2, 3, 2, 5],
	[1, 1, 1, 2, 2, 2, 3],
	[1, 2, 2, 2, 3, 3, 3],
	[2, 5, 1, 3, 4, 2, 4],
	[3, 3, 3, 4, 4, 5, 5],
	[3, 3, 3, 3, 4, 5, 5],
	[1, 4, 3, 5, 2, 4, 5],
	[1, 2, 2, 3, 4, 4, 4],
	[1, 3, 4, 5, 5, 5, 5],
]
const NAMES := [
	"Sky High", "Sky Harbor", "Silver Spires", "Skyway 8", "Cloud Crossing",
	"Storm Front", "Jet Stream", "Hurricane Alley", "Terminal Velocity", "Sunset Heights",
	"Splash Down", "Razor Reef", "Surf's Up", "Atlantis Bay", "Rip Current",
	"Neptune's Knot", "Whirlpool", "Midnight Trench", "Tidal Twist", "Crush Depth",
	"Frostbite Bay", "Snow Drift", "Crystal Cut", "Ice Station 7", "Icebreaker",
	"Split Peak", "Aurora City", "Black Ice", "Razor Ridge", "Absolute Zero",
	"Golden Oasis", "Shifting Sands", "Obelisk Alley", "Nile High", "Eye of Ra",
	"Sandstorm", "Guardian Valley", "Jackal Pass", "Solar Eclipse", "Pharaoh's Curse",
	"Orchid Cove", "Wild Bloom", "Jade Delta", "Treetop Run", "Hidden Hollow",
	"Canopy Crossing", "Crater Crown", "Twisted Vines", "Thunder Falls", "Jungle Rush",
	"Orbit City", "Moon Shot", "Solar Gardens", "Starport X", "Zero G",
	"Twin Suns", "Outer Ring", "Gravity Well", "Double Helix", "Event Horizon",
	"Steam Valley", "Fog Bank", "Cinder Ridge", "Devil's Pass", "Magma Works",
	"Knife Edge", "Lava Coil", "Rockslide", "Dragon's Spine", "Mount Mayhem",
	"Ignition Point", "Copper Canyon", "Sector One", "Power Surge", "Force Field",
	"Short Circuit", "Red Rock Run", "Forked Lightning", "Phase Shift", "Tezla's Core",
]
const KEYS := [
	"w01", "w02", "w03", "w04", "w05",
	"w06", "w07", "w08", "w09", "w10",
	"u01", "u02", "u03", "u04", "u05",
	"u06", "u07", "u08", "u09", "u10",
	"e01", "e02", "e03", "e04", "e05",
	"e06", "e07", "e08", "e09", "e10",
	"s01", "s02", "s03", "s04", "s05",
	"s06", "s07", "s08", "s09", "s10",
	"j01", "j02", "j03", "j04", "j05",
	"j06", "j07", "j08", "j09", "j10",
	"o01", "o02", "o03", "o04", "o05",
	"o06", "o07", "o08", "o09", "o10",
	"v01", "v02", "v03", "v04", "v05",
	"v06", "v07", "v08", "v09", "v10",
	"c01", "c02", "c03", "c04", "c05",
	"c06", "c07", "c08", "c09", "c10",
]
const SPIRALS := [
	20, 23, 24, 30, 34,
	41, 44, 51, 53, 62,
	64, 69, 70, 71, 73,
	74, 81, 84, 91, 93,
	94,
]
const WORLDS := [
	1, 3, 1, 3, 3,
	1, 3, 1, 1, 3,
	7, 12, 7, 12, 7,
	12, 7, 7, 12, 7,
	9, 13, 9, 13, 9,
	9, 13, 13, 9, 13,
	8, 8, 11, 8, 11,
	8, 11, 8, 11, 11,
	6, 14, 6, 14, 6,
	14, 6, 14, 6, 14,
	2, 4, 2, 4, 2,
	4, 4, 2, 4, 2,
	5, 5, 10, 5, 10,
	5, 10, 5, 10, 10,
	0, 0, 0, 0, 0,
	0, 0, 0, 0, 0,
]
const HINTS := [
	"Jump from the highest rooftop onto the wide runway below.",
	"Take the short inside line before the long run back.",
	"Follow the rings along the right wall. Look for snowy peaks beyond the fork.",
	"The departure hall splits after the loop. The ramp is on the left at the second fork.",
	"Both ramps are on the right. Look for the second fire wheel as soon as you land.",
	"Go left to the weather station or jump over the freight line to the rail yard on the right.",
	"The long route takes you upside down. The shortcut takes you under your rivals.",
	"The first vertical hairpin drops away. Stay left for both ramps at the storm terminal.",
	"After the drop shaft, the left lane runs under the return track through the loading bridge.",
	"Go right through the night cargo terminal. Stay centered for the double loop.",
	"A turtle circles beyond the fork. Line up early for the ramp.",
	"Follow the jellyfish to the first ramp. The reef shortcut comes later.",
	"The fire wheel beyond the wall opens the left ramp at the coral gate. The right lane stays open.",
	"The fire wheel opens the right ramp. After the diving turn, jump over the return route.",
	"Jump left out of the airlock, then switch to the right. The second ramp stays open.",
	"Surface at the harbor on the left, or stay deep on the right to save about 150 m.",
	"Hold your line through the corkscrew. The shortcut comes after the wall ride.",
	"The climb out of the trench begins under the long bridge.",
	"The track splits upside down after the octopus. Pick your lane before the next twist.",
	"Take the left ramp at the seaplane base. Turn right after the drop shaft to drive upside down.",
	"The frozen lake signals slippery roads. Brake before the surface turns light blue.",
	"Your tires lose grip on the first ice patch. Grip returns before the right wall.",
	"The ramp is left at the glacier gate. The right shortcut has dry lines between the ice patches.",
	"Brake before the ice. Look for a ramp between the wide and tight vertical hairpins.",
	"The half-width ramp is on the right inside the icebreaker station. Straighten up before the frozen lake.",
	"The fire wheel opens the ice cave on the left. The right lane passes the cable car.",
	"Turn in before the ice. Grab the fire wheel on the left for the second ramp at the north gate.",
	"Two fire wheels lead to the upper route. Build up enough boost on the wall.",
	"Move from the high ridge to the left wall and cut across the far hairpin.",
	"Brake before the ice. Follow the arrows through the tight right turn by the ice wall.",
	"Fly over the oasis after the fork. Straighten the car before takeoff.",
	"Two ramps carry you over the long dune ridges.",
	"The lanes switch sides at the gate. Take the right ramp after the loop.",
	"Jump left toward the royal tomb or take the canyon past the oasis on the right.",
	"Pick one of three lanes in the Hall of Three Eyes. The middle one leads to the spring.",
	"Collect the rings on the left wall for the upper route.",
	"The first ramp is on the right in Guardian Gorge. The second is just ahead on the left.",
	"The last shortcut comes after the left wall. Open it with the second fire wheel.",
	"The track climbs vertically after the loop. Cut right through the star chamber.",
	"The upper route runs upside down through the throne room. A fire wheel opens the left ramp before the finish.",
	"After the first landing, follow the shore for the shorter route.",
	"The covered section starts beyond the ramp at the end of the valley.",
	"The ramp is on the right at the Jade Gate. Watch for the T. rex on the last jump.",
	"Head left into the treetops or take the right ramp beneath the hanging roots in the valley.",
	"Open the left wall in the dip and save some boost for the exit.",
	"The track splits in the Dawn Sanctuary. The shortcut on the right runs under the inverted track.",
	"Take the tight hairpin after the covered section and follow the left wall to the jump.",
	"Both early ramps are on the right. The temple splits three ways after the second vertical hairpin.",
	"Choose your level in the Hall of Thunder. A T. rex waits by the jump over the approach.",
	"Jump over the approach on the left by the waterfall. The next ramp is at the vine bridge.",
	"Look right for the first wall ride at the end of the glass tunnel.",
	"The inside lane runs between sections of the station.",
	"Pick up a charge on the wall before jumping over the gardens.",
	"Land on the upper track to cut the next outside bend.",
	"Jump right after the downward spiral. The right lane turns upside down at Zero Point.",
	"Go left across the sun deck or take the right ramp through the shadows to save about 180 m.",
	"Stay right for both ramps. The lanes switch sides at the salvage port.",
	"The middle airlock leads to the supply platform. A double loop closes out the lap.",
	"Downhill first, then uphill. Look up in the mirror airlock to see the second track.",
	"The ramp is on the left after the vertical hairpin. The two lanes cross at the rift.",
	"Coast over the first crest and follow the covered route into the valley.",
	"The inside line leads to the ramp before the long left wall.",
	"The first jump is at the volcano. After the wall, jump right out of the hall.",
	"The fire wheel opens the right ramp at Devil’s Gate. A tight double loop follows.",
	"Go left through the magma chamber or right to the rolling mill. The track climbs vertically after the wall.",
	"The track narrows at the bottleneck. Take the right ramp out of the mine after the wall.",
	"The left lane runs upside down in the twin shafts. Three paths lead from the rotary junction to the spiral.",
	"Split your boost between the jump over the pass and the two descents.",
	"The inside line leads to the second raised bridge and into the corkscrew.",
	"The ramp is on the right in the foundry. Grab a second fire wheel for the mine junction.",
	"Accelerate through the glowing gates and take the short line on the way back.",
	"Jump over the approach at the rock arch. Ride the right wall after landing.",
	"Grab the fire wheel early to open the first gated shortcut.",
	"The left wall gives you the boost to reach the upper bridge deck.",
	"The ramp is on the left at the storm bridge after the loop. Grab the fire wheel to open it.",
	"The lanes cross in the fissure. The left wall then leads to the last vertical hairpin.",
	"Choose one of three lanes in the gorge. You’ll jump back across it later.",
	"Turn left through the control room and the substation coils, or head right into the glowing canyon.",
	"Two ramps are on the right after the wall. Each has its own fire wheel.",
	"The core airlock leads through the double loop. Brake before the tight vertical hairpin.",
]
const LIGHT := [
	[32, "fff3cb", 0.78], [-45, "94dfff", 0.91], [-70, "ffd7a6", 0.7], [72, "96fafa", 1.03], [10, "f2c8fc", 1.12],
	[128, "80a6ef", 1.31], [96, "ffc985", 0.88], [-146, "bda2ff", 1.08], [-86, "ffe5e1", 0.68], [159, "ff9981", 0.93],
	[24, "82ffe8", 0.83], [-32, "b095ff", 1.02], [-21, "72c2ff", 0.86], [60, "ffceb0", 0.94], [89, "89edff", 1.04],
	[-85, "97f9ee", 0.9], [167, "6b9bff", 1.17], [-48, "7982ea", 1.23], [125, "f0a0ff", 1.1], [-142, "4fc3ff", 1.22],
	[-31, "ffcfa4", 0.91], [67, "96ceff", 1.02], [-78, "a6eeff", 0.77], [115, "ffb685", 1.16], [22, "e3f7ff", 0.97],
	[149, "8cafff", 0.83], [-123, "68ffdc", 0.93], [49, "c8a6ff", 1.12], [-16, "fff7db", 1.23], [-165, "ffc0ce", 1.1],
	[80, "ffd87c", 0.76], [-48, "fff3ce", 1.19], [-85, "83efff", 0.72], [130, "ffad49", 0.92], [97, "ebb3ff", 0.77],
	[-13, "ffba9a", 1.27], [54, "ffd1b8", 1.01], [-110, "ffea93", 0.83], [161, "ff9459", 0.9], [-152, "ffc779", 1.1],
	[80, "d3ffa4", 0.74], [-95, "ffb8da", 1.02], [-125, "65ffdb", 0.83], [23, "9cecff", 0.96], [50, "a4d9ea", 1.27],
	[152, "ffb066", 1.1], [-43, "ffd899", 1.02], [-61, "65c2cc", 1.21], [12, "a7ffee", 0.95], [-149, "ff9470", 0.88],
	[-23, "ffd4e0", 0.7], [46, "95bcff", 0.84], [79, "b6ffc8", 1.02], [-104, "ffd299", 0.89], [157, "8df2ff", 1.05],
	[-55, "ff8a93", 0.96], [-15, "a6baff", 0.67], [137, "f5bfff", 1.08], [116, "837dfb", 1.14], [-137, "e081ff", 1.01],
	[64, "fffee4", 0.95], [-37, "a0cdf1", 1.29], [-69, "ffbc74", 0.85], [17, "b4effa", 0.83], [137, "ffa88c", 1.15],
	[107, "ffde9c", 0.69], [45, "ff9566", 1.21], [-105, "eeac99", 1.1], [-144, "ff774c", 1.06], [164, "ff785c", 1.18],
	[90, "ffddaf", 0.75], [-45, "ffb977", 0.88], [148, "9acaef", 1.03], [119, "ffc796", 0.81], [-65, "f49aff", 1.13],
	[-21, "85dbff", 0.82], [37, "ff806e", 1.21], [-114, "f3b1fa", 1.04], [61, "86b3ff", 0.91], [-158, "ff9462", 0.86],
]
const COURSE_INKS := ["7bf2bd", "65d6ff", "ffdf64", "ff9d51", "ff6672"]
const CUP_PROFILES := {
	"Rookie": {"ink": "81f4bd", "hint": "Easy to learn"},
	"Pro": {"ink": "65e5ff", "hint": "For experienced drivers"},
	"Elite": {"ink": "ff9066", "hint": "High difficulty"},
	"Wildcard": {"ink": "dcb1ff", "hint": "Mixed difficulty"},
}
const QUALIFIERS := {
	2: {"kind": "tracks", "count": 3, "label": "Finish 3 different tracks."},
	4: {"kind": "race", "track": 63, "place": 1, "label": "Win on the Thunder Falls track."},
	5: {"kind": "trial", "track": 44, "seconds": 465, "label": "Complete the Time Trial on the Absolute Zero track in 7:45 min or less."},
	6: {"kind": "race", "track": 19, "place": 3, "label": "Finish in the top 3 on the Cloud Crossing track."},
	7: {"kind": "cup", "series": 1, "place": 6, "label": "Complete the Sky to Sea cup."},
	8: {"kind": "cup", "series": 5, "place": 3, "label": "Finish in the top 3 in the Core Breaker cup."},
}
const TOTAL := FIRST + 80  # Stable ID space, including retired slots.
const CATALOG := CLASSIC + ACTIVE


static func world(track: int) -> int:
	return track if track<FIRST else WORLDS[track-FIRST]


static func series(row: int) -> int:
	return 0 if row<FIRST else 1+(row-FIRST)/COUNT


static func offset(cup: int) -> int:
	return 0 if cup==0 else FIRST+(cup-1)*COUNT


static func row_for(track: int, previous: int) -> int:
	if previous>=0 and previous<CATALOG.size() and CATALOG[previous]==track: return previous
	return maxi(0,CATALOG.find(track))
