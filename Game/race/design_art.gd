extends RefCounted
## Generated from the editable Art/Liveries/Workshop.blend. See studio.py.
## In Fleet order. Only colours live here, the full prints stream on demand.
# Half-width, nose, inverse length, shoulder height, inverse sill height.
const SHAPES := [
	[1.167783, 2.349500, 0.214431, 0.549136, 1.243128],
	[1.167827, 2.371393, 0.229734, 0.621079, 1.330421],
	[1.167783, 2.798878, 0.207120, 0.630329, 1.486433],
	[1.167783, 2.308584, 0.220647, 0.894479, 1.064202],
	[1.222385, 2.326570, 0.200539, 1.573563, 0.758908],
	[1.129000, 2.519500, 0.200965, 1.061932, 1.187345],
	[1.166457, 2.414570, 0.196480, 1.272250, 1.014394],
	[1.140076, 2.579500, 0.201309, 1.003855, 1.298006],
	[1.137979, 2.459500, 0.202429, 1.138217, 1.117143],
	[1.160000, 2.709500, 0.199263, 1.139091, 1.099955],
	[1.111637, 2.290000, 0.203542, 1.113485, 1.141279],
	[1.246500, 2.439500, 0.196569, 1.423866, 0.894978],
	[1.167071, 2.619500, 0.198432, 0.973368, 1.273288],
	[1.093856, 2.529500, 0.201390, 1.105961, 1.639344],
	[1.200004, 2.649500, 0.194609, 1.009584, 1.240165],
	[1.144185, 2.417192, 0.203824, 1.079882, 1.170080],
	[1.140495, 2.489500, 0.209578, 1.028224, 1.217856],
	[1.194885, 2.636993, 0.200120, 1.004487, 1.190907],
	[1.325262, 2.734000, 0.179404, 0.725700, 1.639344],
	[1.117266, 2.539500, 0.207189, 1.100896, 1.120316],
	[1.128840, 2.639500, 0.180002, 1.357053, 0.879823],
	[1.081000, 2.529500, 0.195944, 1.099644, 1.141211],
	[1.230500, 2.549500, 0.196117, 1.514060, 1.097857],
	[1.137612, 2.599500, 0.198985, 1.222855, 1.113766],
	[1.162187, 2.466000, 0.204834, 1.123701, 1.157861],
	[1.227168, 2.337608, 0.196711, 1.602061, 0.734006],
	[1.175628, 2.235000, 0.211685, 1.311332, 1.089125],
	[1.192155, 2.154494, 0.204646, 1.316030, 0.927334],
	[1.178876, 2.409500, 0.207663, 1.127928, 1.112825],
	[1.294406, 2.360000, 0.200884, 0.658050, 1.639344],
	[1.140020, 2.047000, 0.231535, 0.752760, 1.639344],
	[1.140000, 2.681000, 0.199561, 1.123718, 1.120776],
	[1.120607, 2.386570, 0.199379, 1.441504, 0.981062],
	[1.091210, 2.619500, 0.202122, 1.101822, 1.127750],
	[1.149860, 2.437500, 0.203190, 1.090451, 1.163050],
	[1.167827, 2.371393, 0.229734, 0.621079, 1.330421],
	[1.227168, 2.337608, 0.196711, 1.602061, 0.734006]
]
# Title, lacquer, secondary, highlight, outline, pearl.
const PRINTS := [
	[ # Reefline GT
		["High Tide", Color("0bb7aa"), Color("06519d"), Color("fdbd30"), Color("052042"), Color("f2fff9")],
		["Malibu", Color("fcb52f"), Color("f3511c"), Color("fff67b"), Color("422051"), Color("fff6df")],
		["Reef Hunter", Color("f8fcff"), Color("92a4bc"), Color("e30f35"), Color("111e38"), Color("ffd049")],
		["Moon Pool", Color("240c58"), Color("b120cb"), Color("ff558b"), Color("0b0e2e"), Color("59faff")]
	],
	[ # Snapfire
		["Strike Point", Color("0b1643"), Color("2139a4"), Color("2bfefe"), Color("040a26"), Color("ff388c")],
		["Pit Lane", Color("f8fcff"), Color("92a4bc"), Color("e30f35"), Color("111e38"), Color("ffd049")],
		["Night Viper", Color("101b27"), Color("166551"), Color("a4fb15"), Color("071018"), Color("daffec")],
		["Apex Rush", Color("dd195a"), Color("7b103c"), Color("ffca77"), Color("2d0b32"), Color("fff4fa")]
	],
	[ # Double Barrel
		["Afterburn", Color("251524"), Color("c21d16"), Color("ff8d0d"), Color("0c0b12"), Color("fff59d")],
		["Bengal", Color("ffdc31"), Color("ff8d18"), Color("2476c7"), Color("171625"), Color("fffde6")],
		["Twin Comet", Color("221675"), Color("4748c5"), Color("ffd034"), Color("160d40"), Color("fffff5")],
		["Sidewinder", Color("adfaaf"), Color("24b998"), Color("f4464d"), Color("063147"), Color("fffded")]
	],
	[ # Ton Breaker
		["Snow Patrol", Color("aff3fc"), Color("1477aa"), Color("ff531d"), Color("073051"), Color("fffff7")],
		["Outback", Color("ad481e"), Color("6a2220"), Color("ffb849"), Color("27192a"), Color("ffeaca")],
		["Dustwall", Color("ff5921"), Color("d41e13"), Color("ffd71f"), Color("221329"), Color("fff9dd")],
		["Black Dunes", Color("141e36"), Color("35467c"), Color("f5b742"), Color("080e1b"), Color("fff0d6")]
	],
	[ # Cutback
		["Avalanche", Color("9bafc0"), Color("466087"), Color("f8f62e"), Color("14283f"), Color("f9ffff")],
		["Hill Runner", Color("caf017"), Color("63ab25"), Color("fc3b38"), Color("122128"), Color("fcffda")],
		["Wild Rose", Color("dd195a"), Color("7b103c"), Color("ffca77"), Color("2d0b32"), Color("fff4fa")],
		["Tidal Bore", Color("052862"), Color("008cbc"), Color("40ebdc"), Color("040e32"), Color("fff0cd")]
	],
	[ # Undertow
		["Heat Flash", Color("ff5921"), Color("d41e13"), Color("ffd71f"), Color("221329"), Color("fff9dd")],
		["Lifeguard", Color("aff3fc"), Color("1477aa"), Color("ff531d"), Color("073051"), Color("fffff7")],
		["Cold Fire", Color("242559"), Color("084991"), Color("0df9ff"), Color("0d1033"), Color("a7eaff")],
		["Last Light", Color("461574"), Color("a62bbb"), Color("ffbf40"), Color("160c3b"), Color("fff7d5")]
	],
	[ # Far Strider
		["Coast Ride", Color("fe6851"), Color("c32c63"), Color("34eadd"), Color("1c1d47"), Color("fff6dc")],
		["Timberline", Color("005349"), Color("098177"), Color("fbc249"), Color("03242c"), Color("fff4cf")],
		["Deep Scan", Color("221675"), Color("4748c5"), Color("ffd034"), Color("160d40"), Color("fffff5")],
		["Kyoto Bay", Color("fffcf6"), Color("cc1555"), Color("fb749c"), Color("270f2c"), Color("ffd597")]
	],
	[ # Pipe Dream
		["Bass Line", Color("10cde1"), Color("117abb"), Color("fc1364"), Color("170f40"), Color("fffcdd")],
		["Side Pipes", Color("262934"), Color("525563"), Color("ff3517"), Color("0c101d"), Color("ffeec8")],
		["Ion Flow", Color("291752"), Color("7835fc"), Color("b4ff13"), Color("130a30"), Color("eaffff")],
		["Sawtooth", Color("ffdc31"), Color("ff8d18"), Color("2476c7"), Color("171625"), Color("fffde6")]
	],
	[ # Forty Below
		["Gatsby", Color("005349"), Color("098177"), Color("fbc249"), Color("03242c"), Color("fff4cf")],
		["Driftwood", Color("fff1cf"), Color("d39751"), Color("f94222"), Color("3c1722"), Color("fffff6")],
		["Riviera", Color("970a2b"), Color("e62640"), Color("f2b557"), Color("270f1e"), Color("fff9ea")],
		["Silver Gull", Color("191728"), Color("373348"), Color("eefaef"), Color("080814"), Color("e2b15c")]
	],
	[ # Sunlance
		["Crosswind", Color("aff3fc"), Color("1477aa"), Color("ff531d"), Color("073051"), Color("fffff7")],
		["Red Shift", Color("dd195a"), Color("7b103c"), Color("ffca77"), Color("2d0b32"), Color("fff4fa")],
		["Golden Hour", Color("141e36"), Color("35467c"), Color("f5b742"), Color("080e1b"), Color("fff0d6")],
		["Polaris", Color("652376"), Color("ab36b0"), Color("4cffe8"), Color("2b083a"), Color("f9d4ff")]
	],
	[ # Crossdraft
		["Night Bloom", Color("461574"), Color("a62bbb"), Color("ffbf40"), Color("160c3b"), Color("fff7d5")],
		["Blue Heat", Color("052862"), Color("008cbc"), Color("40ebdc"), Color("040e32"), Color("fff0cd")],
		["Live Wire", Color("caf017"), Color("63ab25"), Color("fc3b38"), Color("122128"), Color("fcffda")],
		["Bubblegum", Color("ffaecc"), Color("e34183"), Color("45ecfd"), Color("241249"), Color("fffdfa")]
	],
	[ # Vector X12
		["Vector 12", Color("444653"), Color("818ab3"), Color("2ce1dc"), Color("151324"), Color("f4faff")],
		["Ice Code", Color("242559"), Color("084991"), Color("0df9ff"), Color("0d1033"), Color("a7eaff")],
		["Slipstream", Color("faf0ed"), Color("1d387f"), Color("f62137"), Color("19152d"), Color("ffbe26")],
		["Helios", Color("f3b135"), Color("a3650f"), Color("dc1730"), Color("17162c"), Color("fffff0")]
	],
	[ # Afterhours
		["Night Drive", Color("240c58"), Color("b120cb"), Color("ff558b"), Color("0b0e2e"), Color("59faff")],
		["Snow Leopard", Color("fff1cf"), Color("d39751"), Color("f94222"), Color("3c1722"), Color("fffff6")],
		["Spring Meet", Color("107445"), Color("26b870"), Color("fcee78"), Color("052431"), Color("f9ffea")],
		["Midnight Club", Color("262934"), Color("525563"), Color("ff3517"), Color("0c101d"), Color("ffeec8")]
	],
	[ # Street Comet
		["Launch Pad", Color("ffdc31"), Color("ff8d18"), Color("2476c7"), Color("171625"), Color("fffde6")],
		["Jet Wash", Color("1645bd"), Color("052777"), Color("ff571f"), Color("081532"), Color("fffff6")],
		["Red Planet", Color("251524"), Color("c21d16"), Color("ff8d0d"), Color("0c0b12"), Color("fff59d")],
		["Skyflash", Color("eef9ff"), Color("3874da"), Color("16d8fa"), Color("132756"), Color("e2feff")]
	],
	[ # Airstrike
		["Mistral", Color("adfaaf"), Color("24b998"), Color("f4464d"), Color("063147"), Color("fffded")],
		["Sky Strike", Color("e52429"), Color("9b1125"), Color("ffc728"), Color("1e1321"), Color("fff6ea")],
		["Ultraviolet", Color("291752"), Color("7835fc"), Color("b4ff13"), Color("130a30"), Color("eaffff")],
		["Starlet", Color("461574"), Color("a62bbb"), Color("ffbf40"), Color("160c3b"), Color("fff7d5")]
	],
	[ # Wild Colt
		["Thoroughbred", Color("faf0ed"), Color("1d387f"), Color("f62137"), Color("19152d"), Color("ffbe26")],
		["Echo Run", Color("101b27"), Color("166551"), Color("a4fb15"), Color("071018"), Color("daffec")],
		["Stampede", Color("f3b135"), Color("a3650f"), Color("dc1730"), Color("17162c"), Color("fffff0")],
		["Ghost Rider", Color("b995ff"), Color("6c3fd4"), Color("00ffb7"), Color("231348"), Color("f6ffff")]
	],
	[ # Boltfang
		["Jungle Raid", Color("78883b"), Color("354c37"), Color("ff9734"), Color("181f2b"), Color("ffe5aa")],
		["Ricochet", Color("aff3fc"), Color("1477aa"), Color("ff531d"), Color("073051"), Color("fffff7")],
		["Venom", Color("461574"), Color("a62bbb"), Color("ffbf40"), Color("160c3b"), Color("fff7d5")],
		["Lock On", Color("251524"), Color("c21d16"), Color("ff8d0d"), Color("0c0b12"), Color("fff59d")]
	],
	[ # Xyron
		["Razorback", Color("e52429"), Color("9b1125"), Color("ffc728"), Color("1e1321"), Color("fff6ea")],
		["Prism Cat", Color("b995ff"), Color("6c3fd4"), Color("00ffb7"), Color("231348"), Color("f6ffff")],
		["Serpentine", Color("107445"), Color("26b870"), Color("fcee78"), Color("052431"), Color("f9ffea")],
		["Nero", Color("191728"), Color("373348"), Color("eefaef"), Color("080814"), Color("e2b15c")]
	],
	[ # Flashpoint
		["Thunderhead", Color("aff3fc"), Color("1477aa"), Color("ff531d"), Color("073051"), Color("fffff7")],
		["Green Light", Color("107445"), Color("26b870"), Color("fcee78"), Color("052431"), Color("f9ffea")],
		["Heartbeat", Color("dd195a"), Color("7b103c"), Color("ffca77"), Color("2d0b32"), Color("fff4fa")],
		["Gold Rush", Color("141e36"), Color("35467c"), Color("f5b742"), Color("080e1b"), Color("fff0d6")]
	],
	[ # Kitehawk
		["Condor", Color("262934"), Color("525563"), Color("ff3517"), Color("0c101d"), Color("ffeec8")],
		["Badlands", Color("f1d293"), Color("b2602a"), Color("13bebe"), Color("2d2030"), Color("fffbe1")],
		["Prowler", Color("101b27"), Color("166551"), Color("a4fb15"), Color("071018"), Color("daffec")],
		["Bone Collector", Color("fffcf6"), Color("cc1555"), Color("fb749c"), Color("270f2c"), Color("ffd597")]
	],
	[ # Starburn
		["Blast Off", Color("1645bd"), Color("052777"), Color("ff571f"), Color("081532"), Color("fffff6")],
		["Plasma Core", Color("10cde1"), Color("117abb"), Color("fc1364"), Color("170f40"), Color("fffcdd")],
		["Starburn", Color("e52429"), Color("9b1125"), Color("ffc728"), Color("1e1321"), Color("fff6ea")],
		["Dark Matter", Color("191728"), Color("373348"), Color("eefaef"), Color("080814"), Color("e2b15c")]
	],
	[ # Piston Riot
		["Torque", Color("78883b"), Color("354c37"), Color("ff9734"), Color("181f2b"), Color("ffe5aa")],
		["Barracuda", Color("9bafc0"), Color("466087"), Color("f8f62e"), Color("14283f"), Color("f9ffff")],
		["King Cobra", Color("970a2b"), Color("e62640"), Color("f2b557"), Color("270f1e"), Color("fff9ea")],
		["White Noise", Color("eef9ff"), Color("3874da"), Color("16d8fa"), Color("132756"), Color("e2feff")]
	],
	[ # Octane Eight
		["Double Eight", Color("adfaaf"), Color("24b998"), Color("f4464d"), Color("063147"), Color("fffded")],
		["Feedback", Color("240c58"), Color("b120cb"), Color("ff558b"), Color("0b0e2e"), Color("59faff")],
		["Sand Cat", Color("ff5921"), Color("d41e13"), Color("ffd71f"), Color("221329"), Color("fff9dd")],
		["Eclipse", Color("005349"), Color("098177"), Color("fbc249"), Color("03242c"), Color("fff4cf")]
	],
	[ # Kaze RS
		["Plum Circuit", Color("dd195a"), Color("7b103c"), Color("ffca77"), Color("2d0b32"), Color("fff4fa")],
		["Silver Stage", Color("9bafc0"), Color("466087"), Color("f8f62e"), Color("14283f"), Color("f9ffff")],
		["Blue Crest", Color("221675"), Color("4748c5"), Color("ffd034"), Color("160d40"), Color("fffff5")],
		["Kintsugi", Color("f3b135"), Color("a3650f"), Color("dc1730"), Color("17162c"), Color("fffff0")]
	],
	[ # Torchline
		["Akatora", Color("faf0ed"), Color("1d387f"), Color("f62137"), Color("19152d"), Color("ffbe26")],
		["Radium", Color("101b27"), Color("166551"), Color("a4fb15"), Color("071018"), Color("daffec")],
		["Bayside", Color("10cde1"), Color("117abb"), Color("fc1364"), Color("170f40"), Color("fffcdd")],
		["Sakura Drift", Color("191728"), Color("373348"), Color("eefaef"), Color("080814"), Color("e2b15c")]
	],
	[ # Overcrank
		["Baja Crew", Color("f1d293"), Color("b2602a"), Color("13bebe"), Color("2d2030"), Color("fffbe1")],
		["Storm Chaser", Color("b995ff"), Color("6c3fd4"), Color("00ffb7"), Color("231348"), Color("f6ffff")],
		["Recon", Color("78883b"), Color("354c37"), Color("ff9734"), Color("181f2b"), Color("ffe5aa")],
		["Red Mesa", Color("251524"), Color("c21d16"), Color("ff8d0d"), Color("0c0b12"), Color("fff59d")]
	],
	[ # Sixteen Red
		["Candy Cane", Color("dd195a"), Color("7b103c"), Color("ffca77"), Color("2d0b32"), Color("fff4fa")],
		["Snow Cone", Color("eef9ff"), Color("3874da"), Color("16d8fa"), Color("132756"), Color("e2feff")],
		["Sweet Tooth", Color("ffaecc"), Color("e34183"), Color("45ecfd"), Color("241249"), Color("fffdfa")],
		["Royal Flush", Color("652376"), Color("ab36b0"), Color("4cffe8"), Color("2b083a"), Color("f9d4ff")]
	],
	[ # Trickster
		["Punchline", Color("caf017"), Color("63ab25"), Color("fc3b38"), Color("122128"), Color("fcffda")],
		["Cheshire", Color("652376"), Color("ab36b0"), Color("4cffe8"), Color("2b083a"), Color("f9d4ff")],
		["High Roller", Color("e52429"), Color("9b1125"), Color("ffc728"), Color("1e1321"), Color("fff6ea")],
		["Wild Card", Color("faf0ed"), Color("1d387f"), Color("f62137"), Color("19152d"), Color("ffbe26")]
	],
	[ # Big Bore 460
		["Inferno", Color("f3b135"), Color("a3650f"), Color("dc1730"), Color("17162c"), Color("fffff0")],
		["Track Day", Color("1645bd"), Color("052777"), Color("ff571f"), Color("081532"), Color("fffff6")],
		["Green Thunder", Color("005349"), Color("098177"), Color("fbc249"), Color("03242c"), Color("fff4cf")],
		["Red Claw", Color("970a2b"), Color("e62640"), Color("f2b557"), Color("270f1e"), Color("fff9ea")]
	],
	[ # Dragstrip GT
		["Quarter King", Color("141e36"), Color("35467c"), Color("f5b742"), Color("080e1b"), Color("fff0d6")],
		["Streamline", Color("e52429"), Color("9b1125"), Color("ffc728"), Color("1e1321"), Color("fff6ea")],
		["Salt Flats", Color("f1d293"), Color("b2602a"), Color("13bebe"), Color("2d2030"), Color("fffbe1")],
		["Jet Pulse", Color("291752"), Color("7835fc"), Color("b4ff13"), Color("130a30"), Color("eaffff")]
	],
	[ # Mach Rush
		["Hot Sunset", Color("ffdc31"), Color("ff8d18"), Color("2476c7"), Color("171625"), Color("fffde6")],
		["Cherry Bomb", Color("dd195a"), Color("7b103c"), Color("ffca77"), Color("2d0b32"), Color("fff4fa")],
		["Black Coral", Color("052862"), Color("008cbc"), Color("40ebdc"), Color("040e32"), Color("fff0cd")],
		["Black Tie", Color("191728"), Color("373348"), Color("eefaef"), Color("080814"), Color("e2b15c")]
	],
	[ # Vortex V8
		["Riptide Run", Color("652376"), Color("ab36b0"), Color("4cffe8"), Color("2b083a"), Color("f9d4ff")],
		["Great White", Color("0bb7aa"), Color("06519d"), Color("fdbd30"), Color("052042"), Color("f2fff9")],
		["Blue Vortex", Color("221675"), Color("4748c5"), Color("ffd034"), Color("160d40"), Color("fffff5")],
		["Fire Serpent", Color("251524"), Color("c21d16"), Color("ff8d0d"), Color("0c0b12"), Color("fff59d")]
	],
	[ # Daredevil
		["Stock Club", Color("fff1cf"), Color("d39751"), Color("f94222"), Color("3c1722"), Color("fffff6")],
		["High Voltage", Color("f3b135"), Color("a3650f"), Color("dc1730"), Color("17162c"), Color("fffff0")],
		["Emerald Fang", Color("107445"), Color("26b870"), Color("fcee78"), Color("052431"), Color("f9ffea")],
		["Velvet", Color("dd195a"), Color("7b103c"), Color("ffca77"), Color("2d0b32"), Color("fff4fa")]
	],
	[ # Nightform
		["Sunset Strip", Color("fcb52f"), Color("f3511c"), Color("fff67b"), Color("422051"), Color("fff6df")],
		["Violet Peak", Color("461574"), Color("a62bbb"), Color("ffbf40"), Color("160c3b"), Color("fff7d5")],
		["Sonic Boom", Color("aff3fc"), Color("1477aa"), Color("ff531d"), Color("073051"), Color("fffff7")],
		["Copperline", Color("251524"), Color("c21d16"), Color("ff8d0d"), Color("0c0b12"), Color("fff59d")]
	],
	[ # Torque Beat
		["Redline", Color("970a2b"), Color("e62640"), Color("f2b557"), Color("270f1e"), Color("fff9ea")],
		["Grand Sport", Color("221675"), Color("4748c5"), Color("ffd034"), Color("160d40"), Color("fffff5")],
		["Wildfire", Color("005349"), Color("098177"), Color("fbc249"), Color("03242c"), Color("fff4cf")],
		["Phoenix", Color("f3b135"), Color("a3650f"), Color("dc1730"), Color("17162c"), Color("fffff0")]
	],
	[ # Ghost 36
		["Phantom", Color("101b27"), Color("166551"), Color("a4fb15"), Color("071018"), Color("daffec")],
		["Overload", Color("e52429"), Color("9b1125"), Color("ffc728"), Color("1e1321"), Color("fff6ea")],
		["White Fang", Color("eef9ff"), Color("3874da"), Color("16d8fa"), Color("132756"), Color("e2feff")],
		["Void Edge", Color("191728"), Color("373348"), Color("eefaef"), Color("080814"), Color("e2b15c")]
	],
	[ # Jawbreaker
		["Amped Up", Color("e52429"), Color("9b1125"), Color("ffc728"), Color("1e1321"), Color("fff6ea")],
		["Beach Party", Color("10cde1"), Color("117abb"), Color("fc1364"), Color("170f40"), Color("fffcdd")],
		["Shark Bite", Color("caf017"), Color("63ab25"), Color("fc3b38"), Color("122128"), Color("fcffda")],
		["Backstage", Color("141e36"), Color("35467c"), Color("f5b742"), Color("080e1b"), Color("fff0d6")]
	]
]
