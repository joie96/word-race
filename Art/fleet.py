"""Design sheets and driver index. No disc, importer or network needed.
Lengths in metres. Blender's local Y axis points toward the nose. Model IDs
0..3 remain stable for first-edition profiles and the four local player slots.
"""
from pathlib import Path
import json
from dataclasses import dataclass, replace
from typing import NamedTuple

ROOT=Path(__file__).resolve().parents[1]
ASSETS=ROOT/'Game/assets'
TEAMS=['Tidebreak','Neon Circuit','Iron Fangs','Sand Reapers','Cinder Crew']

# One fixed set per chassis in garage order. Scores range from one to
# six. Body mass and suspension are independent physical properties.
class Performance(NamedTuple):
    speed: int
    braking: int
    acceleration: int
    handling: int
    boost: int


@dataclass(frozen=True)
class Spec:
    number:int
    file:str
    name:str
    pilot:str
    ratings:Performance
    paint:str
    stripe:str
    # wheel radius, wheelbase half-length, front overhang to origin, rear to origin
    front:float
    rear:float
    axle:float
    nose:float
    tail:float
    # roof centre, decal height, wheel style
    roof:float
    side:float
    spokes:int
    @property
    def team(self):
        return 1 if self.number==36 else 3 if not self.number else (self.number-1)//7
    @property
    def canopy(self):
        if self.number==36:return '801323cf'
        if self.number==10:return '0d9139d1'
        if self.number==11:return '079540bb'
        if self.number==28:return 'bd5008ba'
        if self.number==16:return 'ffdd1cc2'
        if self.number==17:return 'ffce16bf'
        if self.number==21:return 'ffc70ee5'
        if self.number in (23,24):return 'f4560fc9'
        if self.number==35:return '9a0711d9'
        if self.number==20:return '293048d8'
        if self.number==6:return '0d3999cc'
        return ['105c91bb','07964ebd','ab6404b2','a4400fb3','a4090bb6'][self.team] if self.number not in {0,5,13,14,29,34} else {0:'135833ba',5:'4f1b85c0',13:'172d3dd9',14:'155239c6',29:'b98c09b6',34:'273444c1'}[self.number]
    @property
    def jets(self):
        return TIPS.get(self.number,(.57,.344))[:2]
    @property
    def throat(self):
        return TIPS.get(self.number,(.57,.344,.082))[2]

# Centreline and height of a PAIR of outlets, followed by nozzle radius.
# The same values drive the bright coil in Blender and geometry of the jet.
TIPS={
  0:(.74,.424,.093),  1:(.619,.512,.076), 2:(.738,.42,.072), 3:(.752,.31,.069),
  4:(.731,.386,.073), 5:(.369,.383,.119), 6:(.143,.758,.051), 7:(.32,.292,.076),
  8:(.331,.571,.069), 9:(.421,.328,.074),10:(.139,.34,.077),11:(.823,.358,.103),
  12:(.328,.324,.091),13:(.674,.354,.065),14:(.075,.216,.058),15:(.169,.303,.088),
  16:(.71,.343,.066),17:(.364,.522,.054),18:(.33,.86,.066),19:(.72,.353,.068),
  20:(.436,1.061,.234),21:(.063,.239,.045),22:(.547,.696,.079),23:(.727,.462,.065),
  24:(.116,.471,.087),25:(.74,.424,.093),26:(.401,.291,.069),27:(.684,.421,.079),
  28:(.558,.596,.083),29:(.691,.358,.089),30:(.323,.472,.06),31:(.33,.49,.065),
  32:(.43,.347,.116),33:(.594,.791,.052),34:(.297,.338,.076),35:(.091,.284,.064),
  36:(.331,.571,.069)
}
# Junction of the lens and a team-coloured running light, in contact space.
# The 3rd coordinate is measured from the tail, positive towards the camera.
LENS={
  0:(.867,.916,.102),1:(.667,.931,.013),2:(.736,1.046,.102),3:(.736,.799,.102),
  4:(.581,.836,.102),5:(.482,.757,.102),6:(.867,.821,.102),7:(.677,.822,.102),
  8:(.653,1.102,-.115),9:(.667,.63,.102),10:(.613,.76,.102),11:(.806,.769,.102),
  12:(.581,.7,.102),13:(.617,.607,.102),14:(.632,.738,.102),15:(.58,.673,.102),
  16:(.682,.728,.102),17:(.529,1.053,.052),18:(.117,.708,.102),19:(.677,.798,.102),
  20:(.889,.841,.102),21:(.725,.677,.102),22:(.367,.814,.102),23:(.674,1.071,.102),
  24:(.833,1.224,.102),25:(.867,.916,.102),26:(.307,.707,.102),27:(.727,.805,.102),
  28:(.818,1.319,.067),29:(.672,.727,.102),30:(.341,.71,.102),31:(.346,.728,.102),
  32:(.7,.753,.102),33:(.773,1.279,.102),34:(.582,.742,.102),35:(.511,.841,.102),
  36:(.653,1.102,-.115)
}
assert set(TIPS)==set(LENS)==set(range(37))
# Centre of each projector pair measured on our own exported models.
PROJECTORS=[
    (0.6,0.883,-2.371),(0.588,0.612,-2.160),(0.479,0.615,-2.188),(0.748,1.03,-2.276),
    (0.637,0.611,-2.250),(0.598,0.464,-2.355),(0.817,0.771,-2.301),(0.534,0.415,-2.469),
    (0.734,0.453,-2.281),(0.665,0.43,-2.450),(0.547,0.354,-2.090),(0.613,0.335,-2.232),
    (0.636,0.452,-2.361),(0.539,0.356,-2.361),(0.559,0.339,-2.548),(0.649,0.516,-2.232),
    (0.569,0.413,-2.304),(0.64,0.325,-2.456),(0.479,0.305,-2.814),(0.432,0.344,-2.445),
    (0.528,0.494,-2.676),(0.472,0.296,-2.394),(0.523,0.373,-2.376),(0.59,0.523,-2.450),
    (0.605,0.545,-2.125),(0.723,0.708,-2.308),(0.428,0.668,-2.051),(0.65,0.588,-2.079),
    (0.617,0.457,-2.180),(0.333,0.466,-1.927),(0.495,0.582,-1.728),(0.549,0.431,-2.397),
    (0.694,0.859,-2.219),(0.473,0.393,-2.319),(0.656,0.538,-2.226),(0.588,0.612,-2.160),
    (0.723,0.708,-2.308)
]

#                                           Speed, brake, acceleration, handling, boost
CARS=[
    Spec(1,'ReeflineGT','Reefline GT','Jace Navarro',Performance(3,4,4,3,4),'1075d9','ffac19',.420,.420,1.36,2.36,2.29,.819,.032,5),
    Spec(8,'Snapfire','Snapfire','Niko Vale',Performance(3,4,5,6,2),'5719a2','98e628',.412,.516,1.60,2.37,2.18,-.34,.224,7),
    Spec(17,'DoubleBarrel','Double Barrel','Remy Cole',Performance(5,1,3,5,2),'e91e19','ffcb36',.404,.468,1.55,2.799,2.047,-.84,.274,5),
    Spec(28,'TonBreaker','Ton Breaker','Axel Brant',Performance(3,4,2,2,6),'bb793c','39363a',.54,.54,1.47,2.28,2.13,-.11,.366,8),
    Spec(2,'Cutback','Cutback','Kai Rowan',Performance(4,3,3,2,5),'f1f5ff','101f3c',.441,.489,1.57,2.30,2.67,.19,.696,6),
    Spec(3,'Undertow','Undertow','Liv Mercer',Performance(4,4,3,3,4),'f5fbff','1498cd',.409,.502,1.63,2.45,2.43,.17,.549,5),
    Spec(4,'FarStrider','Far Strider','Nia Sol',Performance(3,5,3,3,5),'79e1e9','128bb1',.448,.492,1.56,2.34,2.61,-.12,.622,7),
    Spec(5,'PipeDream','Pipe Dream','Ren Ito',Performance(6,2,2,4,3),'0b202e','41cce6',.421,.471,1.61,2.51,2.39,.66,.556,6),
    Spec(6,'FortyBelow','Forty Below','Zane Shore',Performance(4,2,5,3,4),'123688','e1a73e',.420,.485,1.49,2.39,2.41,-.36,.588,5),
    Spec(7,'Sunlance','Sunlance','Mara Vale',Performance(5,4,2,4,2),'dcba73','55c6f7',.445,.516,1.57,2.64,2.26,-.66,.541,7),
    Spec(9,'Crossdraft','Crossdraft','Silas Reed',Performance(3,3,5,5,3),'9f234d','00a9dc',.406,.463,1.39,2.21,2.58,.22,.464,6),
    Spec(10,'VectorX12','Vector X12','Inez Ríos',Performance(4,6,3,4,3),'631db1','1ee457',.431,.471,1.56,2.37,2.51,.02,.494,5),
    Spec(11,'Afterhours','Afterhours','Theo Quinn',Performance(3,4,4,4,4),'292438','e81137',.424,.424,1.39,2.55,2.37,-.31,.595,6),
    Spec(12,'StreetComet','Street Comet','Otis Park',Performance(6,2,3,5,1),'1fdb42','cfed1a',.429,.493,1.48,2.46,2.57,.55,.473,8),
    Spec(13,'Airstrike','Airstrike','Ravi Sen',Performance(2,5,5,6,2),'c2070d','f8c633',.410,.469,1.49,2.58,2.49,-.13,.475,5),
    Spec(14,'WildColt','Wild Colt','Zoe Russo',Performance(3,2,5,3,5),'157334','a8e340',.445,.491,1.45,2.37,2.41,-.35,.518,5),
    Spec(15,'Boltfang','Boltfang','Dante Cruz',Performance(2,4,6,4,2),'0c9b33','1c2526',.467,.467,1.59,2.42,2.29,-.39,.459,7),
    Spec(16,'Xyron','Xyron','Elio West',Performance(3,4,3,5,4),'191d22','ff8105',.418,.486,1.52,2.53,2.31,.08,.428,6),
    Spec(18,'Flashpoint','Flashpoint','Dean Ryder',Performance(6,1,3,3,4),'9f460c','f8ebc7',.411,.590,2.06,2.66,2.84,-.61,.496,5),
    Spec(19,'Kitehawk','Kitehawk','Pia Beck',Performance(1,5,3,6,5),'a34309','27211c',.453,.531,1.69,2.47,2.22,.58,.431,6),
    Spec(20,'Starburn','Starburn','Leo Vidal',Performance(4,4,6,5,6),'7015b4','ffda0b',.415,.501,1.66,2.57,2.82,-.35,.554,10),
    Spec(21,'PistonRiot','Piston Riot','Alba Costa',Performance(4,5,3,3,3),'1f2028','f9a604',.446,.486,1.48,2.46,2.58,.14,.471,5),
    Spec(22,'OctaneEight','Octane Eight','Malik Grey',Performance(3,4,5,4,3),'dbb681','232127',.466,.491,1.54,2.48,2.63,1.05,.482,8),
    Spec(23,'KazeRS','Kaze RS','Sora Kato',Performance(3,5,3,5,3),'9eaf93','141c27',.467,.494,1.55,2.53,2.34,-.03,.576,6),
    Spec(24,'Torchline','Torchline','Tess Finch',Performance(3,3,6,4,2),'ffce0c','1e2025',.484,.484,1.52,2.37,2.30,-.24,.631,5),
    Spec(25,'Overcrank','Overcrank','Rocco Díaz',Performance(4,4,4,1,6),'3b3937','e6ae51',.456,.509,1.55,2.31,2.75,.39,.659,6),
    Spec(26,'SixteenRed','Sixteen Red','Arlo Bell',Performance(5,3,6,2,3),'22212a','f1c357',.433,.478,1.77,2.24,2.50,-.76,.704,8),
    Spec(27,'Trickster','Trickster','Juno Reyes',Performance(4,4,4,3,3),'b7a89c','252127',.446,.512,1.59,2.13,2.67,.46,.671,5),
    Spec(29,'BigBore460','Big Bore 460','Kenji Arata',Performance(5,2,5,3,3),'252125','f27609',.451,.498,1.44,2.34,2.36,-.45,.541,5),
    Spec(30,'DragstripGT','Dragstrip GT','Ivo Flint',Performance(3,2,6,2,4),'e53209','15161c',.445,.535,1.66,2.36,2.62,-.89,.59,5),
    Spec(31,'MachRush','Mach Rush','Lin Zhao',Performance(6,4,1,4,4),'171524','ff8808',.393,.612,1.66,2.04,2.28,-.61,.644,6),
    Spec(32,'VortexV8','Vortex V8','Nora Pike',Performance(3,4,2,5,5),'4a4543','f59209',.480,.528,1.52,2.68,2.27,.62,.532,7),
    Spec(33,'Daredevil','Daredevil','Dax Turner',Performance(2,1,5,3,4),'cf190c','ffd21e',.435,.512,1.49,2.36,2.55,-.56,.792,5),
    Spec(34,'Nightform','Nightform','Cleo Nash',Performance(5,3,4,5,2),'202126','ffce09',.443,.488,1.49,2.55,2.33,-.74,.53,5),
    Spec(35,'TorqueBeat','Torque Beat','Orion Hale',Performance(4,2,4,3,4),'ecedef','bb0d0e',.437,.487,1.54,2.36,2.42,-.49,.566,5),
]
CARS += [
    replace(CARS[1],number=36,name='Ghost 36',paint='0f0b12',stripe='9e121c'),
    replace(CARS[25],number=0,name='Jawbreaker',paint='0885c6',stripe='b2db64'),
]
assert sorted(c.number for c in CARS)==list(range(37))
PROFILES=list(range(35))+[1,25]
ORDER=sorted(range(len(CARS)),key=lambda i:(CARS[i].team,CARS[i].number or 99))

# Body mass is separate from the five performance ratings.
# One tuning class per body, independent of engine torque and top speed.
# Ghost 36 and Jawbreaker share the Snapfire and Overcrank chassis.
# These are relative classes, not published weights. Body envelope, wheel
# placement and mechanical layout all count (e.g. Double Barrel's two engines).
WEIGHT=[
    5,2,5,7,6,   # Reefline GT .. Cutback
    5,6,5,5,4,   # Undertow .. Sunlance
    2,3,3,2,2,   # Crossdraft .. Airstrike
    4,2,3,6,1,   # Wild Colt .. Kitehawk
    7,4,6,4,4,   # Starburn .. Torchline
    7,4,5,5,4,   # Overcrank .. Dragstrip GT
    3,6,6,3,5,   # Mach Rush .. Torque Beat
]
STYLES=['Touring','Light','Aero','Drift','Muscle','Truck','Speed']
CHASSIS=[
    'Touring', 'Light', 'Muscle', 'Truck', 'Truck',
    'Touring', 'Truck', 'Speed', 'Muscle', 'Speed',
    'Light', 'Aero', 'Drift', 'Speed', 'Aero',
    'Muscle', 'Light', 'Aero', 'Speed', 'Light',
    'Speed', 'Touring', 'Truck', 'Drift', 'Drift',
    'Truck', 'Speed', 'Touring', 'Muscle', 'Muscle',
    'Speed', 'Drift', 'Muscle', 'Aero', 'Muscle',
]
assert len(CHASSIS)==len(WEIGHT) and set(CHASSIS)==set(STYLES)
assert all(1<=n<=6 for c in CARS for n in c.ratings)
assert all(set(column)==set(range(1,7)) for column in zip(*(c.ratings for c in CARS)))
assert len({c.ratings for c in CARS[:35]})==35
assert len(WEIGHT)==35 and set(WEIGHT)==set(range(1,8))

# Halo height, lead beyond the bumper, length of the charged cone,
# half-width. Measurement rounds are adjusted for the new bodywork.
AURAS=[
    (.93,.21,1.61,1.37),(.91,.42,1.61,1.38),(.73,.38,1.61,1.4),(1.21,.22,1.61,1.5),
    (.96,.08,1.74,1.4),(.89,.25,1.61,1.35),(.99,.16,1.61,1.54),(.98,.11,1.61,1.49),
    (.89,.22,1.61,1.41),(.95,.20,1.61,1.38),(.71,.21,1.61,1.38),(1.04,.26,1.61,1.39),
    (.89,.09,2.1,1.51),(.83,.13,1.76,1.38),(.87,.08,2.29,1.35),(.84,.27,1.61,1.48),
    (.8,.33,1.61,1.38),(.91,.16,1.61,1.38),(.9,-.31,1.69,1.44),(.73,.27,1.61,1.38),
    (1.05,-.16,1.81,1.38),(.92,.053,1.83,1.38),(.91,.02,1.61,1.65),(.99,.09,1.61,1.38),
    (.85,.35,1.61,1.38),(.97,.03,1.61,1.45),(.92,.25,1.61,1.33),(.93,.22,1.61,1.38),
    (.86,.38,1.61,1.38),(.8,.08,1.79,1.32),(1.04,.42,1.61,1.38),(.97,.09,1.61,1.38),
    (.96,.23,1.61,1.38),(.94,.22,1.61,1.38),(.95,.24,1.61,1.38)]
# Sound design, in garage ID order. Purely acoustic, never fed into physics.
# Bank numbers match Art/Audio/engines.py (one-based here).
# A car's bank, idle ratio, peak ratio and gain trim in dB. The two
# alternative liveries inherit all three tunings from their original chassis.
V8, TURBO, V10, GT, DIESEL, TURBINE, TWIN = range(1,8)
ENGINES=[
    (GT,      .402,1.76,  .4),  # Reefline GT
    (TURBO,   .47, 1.97, -.3),  # Snapfire
    (TWIN,    .341,1.68,  .4),  # Double Barrel
    (DIESEL,  .322,1.42,  .7),  # Ton Breaker
    (DIESEL,  .388,1.58,  .4),  # Cutback
    (V8,      .37, 1.69,  .5),  # Undertow
    (DIESEL,  .369,1.54,  .6),  # Far Strider
    (GT,      .478,1.95, -.3),  # Pipe Dream
    (V8,      .33, 1.64,  .7),  # Forty Below
    (TURBINE, .432,1.71,-1.3),  # Sunlance
    (TURBO,   .51, 2.01, -.4),  # Crossdraft
    (V10,     .436,1.94,-1.2),  # Vector X12
    (TURBO,   .423,1.89,  .3),  # Afterhours
    (TURBINE, .493,1.91,-1.6),  # Street Comet
    (TURBINE, .448,1.84,-1.4),  # Airstrike
    (V8,      .412,1.82,  .2),  # Wild Colt
    (GT,      .45, 1.91, -.2),  # Boltfang
    (V10,     .417,1.89,-1.1),  # Xyron
    (V8,      .319,1.61,  .6),  # Flashpoint
    (V10,     .497,2.01,-1.5),  # Kitehawk
    (TURBINE, .332,1.59, -.9),  # Starburn
    (V10,     .391,1.83,-1.2),  # Piston Riot
    (DIESEL,  .433,1.67,  .3),  # Octane Eight
    (TURBO,   .483,1.94, -.3),  # Kaze RS
    (TURBO,   .442,1.86,  .1),  # Torchline
    (DIESEL,  .353,1.49,  .8),  # Overcrank
    (V8,      .4,  1.75,  .1),  # Sixteen Red
    (GT,      .398,1.82, -.1),  # Trickster
    (V8,      .303,1.56,  .8),  # Big Bore 460
    (V8,      .396,1.87,  .1),  # Dragstrip GT
    (V8,      .454,1.93, -.4),  # Mach Rush
    (GT,      .431,1.85,  .1),  # Vortex V8
    (V8,      .339,1.66,  .5),  # Daredevil
    (V10,     .467,1.98,-1.4),  # Nightform
    (V8,      .385,1.79,  .5),  # Torque Beat
]
assert len(ENGINES)==len(AURAS)==35 and len(set(ENGINES))==35

# Lift and descent multipliers for the low-flight ramps. Standard ramps
# use a common pair except for a handful of unusually buoyant cars.
FALL=[
    (1.68,1.75),(1.70,1.75),(1.70,1.76),(1.74,1.76),(1.775,1.795),
    (1.715,1.75),(1.605,1.75),(1.73,1.76),(1.78,1.78),(1.715,1.75),
    (1.75,1.75),(1.78,1.80),(1.685,1.75),(1.69,1.75),(1.73,1.73),
    (1.73,1.75),(1.585,1.75),(1.72,1.76),(1.78,1.80),(1.65,1.75),
    (1.78,1.80),(1.725,1.755),(1.74,1.75),(1.71,1.75),(1.69,1.75),
    (1.83,1.83),(1.73,1.75),(1.78,1.80),(1.665,1.75),(1.65,1.75),
    (1.75,1.77),(1.665,1.75),(1.795,1.8),(1.69,1.75),(1.61,1.75)]
ARC={0:(1.8,1.86),6:(1.82,1.83),14:(1.83,1.83),19:(1.8,1.86),34:(1.83,1.83)}

def gd():
    from dimensions import ROLLING, sizes, datum
    def measured(c,values):
        return 'Vector3'+str(tuple(round(a*b,5) for a,b in zip(sizes(c),values)))
    def seq(key,values):
        return 'const '+key+' := [\n\t'+',\n\t'.join(', '.join(values[i:i+5]) for i in range(0,len(values),5))+'\n]\n'
    s='extends Node3D\n## Generated by Art/fleet.py. Saved model indices 0 to 3 stay compatible with version one.\n'
    s+=seq('CLUBS',[json.dumps(x) for x in TEAMS])
    for key,prop in [('NAMES','name'),('FILES','file'),('PILOTS','pilot'),('COLORS','paint'),('ACCENTS','stripe'),('GLASS','canopy'),('HEIGHT',''),('RADII','rear'),('FRONT','front'),('NUMBER','number'),('DIVISION','team'),('TEAMS',''),('RATINGS','ratings'),('PRINT',''),('NOSE','nose'),('PIPES','')]:
        vals=[]
        for i,c in enumerate(CARS):
            value=getattr(c,prop,None)
            if key=='TEAMS': value=TEAMS[c.team]
            if key=='HEIGHT': value=round(datum(c),6)
            if key=='FRONT': value=ROLLING[c.number].front_radius
            if key=='RADII': value=ROLLING[c.number].rear_radius
            if key=='NOSE': value=round(c.nose*sizes(c)[2],5)
            v=json.dumps(value,ensure_ascii=False)
            if key in ['COLORS','ACCENTS','GLASS']:v='Color('+v+')'
            if key=='RATINGS':v=json.dumps(value._asdict(),separators=(',',':'))
            if key=='PRINT':v='Vector2(%s,%s)'%(c.side,-c.roof)
            if key=='PIPES':
                lip={1:2.308,8:2.192,36:2.192,17:2.081,20:2.969,28:2.272}.get(c.number,round(c.tail+(.124 if c.number in (7,10,15,23,35) else .11),3))
                v=measured(c,(*c.jets,lip))
            vals.append(v)
        if key=='RATINGS':
            s+='const MAX_STAT := 6\nconst RATINGS := [\n\t'+',\n\t'.join(vals)+'\n]\n'
        else:
            s+=seq(key,vals)
    for key,index in [('FRONT_AXLE',0),('REAR_AXLE',1)]:
        s+=seq(key,[str(ROLLING[c.number][index]) for c in CARS])
    s+=seq('TYRES',['Vector4'+str(tuple(ROLLING[c.number][2:4]+ROLLING[c.number][6:8])) for c in CARS])
    s+=seq('THROAT',[str(round(c.throat*sum(sizes(c)[:2])/2.,5)) for c in CARS])
    def socket(c):
        x,z,d=LENS[c.number]
        return measured(c,(x,z,c.tail+d))
    s+=seq('LENS_POS',[socket(c) for c in CARS])
    s+=seq('PROJECTOR_POS',['Vector3'+str(v) for v in PROJECTORS])
    s+=seq('WEIGHT',[str(WEIGHT[i]) for i in PROFILES])
    s+='enum Chassis { '+', '.join(k.upper() for k in STYLES)+' }\n'
    s+=seq('CHASSIS',['Chassis.'+CHASSIS[i].upper() for i in PROFILES])
    s+=seq('AURA',['Vector4'+str(AURAS[i]) for i in PROFILES])
    s+=seq('BANK',[str(ENGINES[i][0]) for i in PROFILES])
    s+=seq('GRAVITY',['Vector4'+str(ARC.get(i,(1.83,1.85))+FALL[i]) for i in PROFILES])
    s+=seq('TUNING',['Vector3'+str(ENGINES[i][1:]) for i in PROFILES])
    s+=seq('ORDER',[str(i) for i in ORDER])
    (ROOT/'Game/race/fleet.gd').write_text(s,encoding='utf8')
if __name__=='__main__': gd()
