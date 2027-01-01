"""A recognisable canopy and understorey for each jungle race.

Use the same number of draws, patches and clearings as the original survey.
Species are selected by habitat before reserving space for the actual crown.
"""
import math

# The first three entries are the common lowland trees, the following
# three dominate the upper slopes. Two minor species break up each grove.
CANOPY={
    'j01':'Palm Palm Banana Acacia HighAlbizia Palm Kapok RainTree',
    'j02':'RainTree RainTree Palm Canopy HighKapok RainTree Banana Acacia',
    'j03':'Banana Palm Banana HighKapok Kapok Banana Palm RainTree',
    'j04':'Canopy HighAlbizia Acacia HighAlbizia HighKapok HighAlbizia RainTree Kapok',
    'j06':'Kapok Kapok Acacia Canopy HighKapok Kapok RainTree HighAlbizia',
    'j08':'Palm RainTree Palm Canopy Canopy Palm HighAlbizia Acacia',
    'j09':'Acacia Banana Acacia RainTree RainTree Acacia Kapok Palm',
    'j10':'HighKapok RainTree Kapok HighKapok Canopy HighKapok Banana Palm',
}
# The two populations blend in pockets at 100–300 m intervals. The
# broad-leaved and understory species are not competing with the road.
GROUPS={
    'j01':'OrchidSpray Bromeliad CapeGold PrayerPlant RockLily LaceLeaf',
    'j02':'Starvine OrchidSpray FlameLily Bromeliad Sisal RoundLeaf',
    'j03':'SplitLeaf RoundLeaf SpearFern FlameLily PrayerPlant TreeFern',
    'j04':'Starvine TreeFern LaceLeaf Sisal Ferns SpearFern',
    'j06':'MossBank SplitLeaf PrayerPlant RockLily CurledFern Ferns',
    'j08':'Bromeliad Starvine TreeFern LaceLeaf CapeGold Ferns',
    'j09':'Ferns SpearFern CurledFern RockLily TreeFern MossBank',
    'j10':'FlameLily OrchidSpray Starvine SpearFern Sisal RoundLeaf',
}
CANOPY={k:v.split() for k,v in CANOPY.items()}
GROUPS={k:v.split() for k,v in GROUPS.items()}


def crown(key,d,p,n):
    choices=CANOPY[key]
    if n>=6:return choices[n]
    rise=math.sin(.017*d)+.51*math.cos(.013*p[0]+.018*p[2])+.006*p[1]
    return choices[n%3+(3 if rise>.41 else 0)]


def floor_mix(key,d,q,ordinary):
    # Shift the dominant colours and silhouettes. Keep green resting
    # spots and a complete set of secondary species from the same world.
    featured=GROUPS[key]
    variation=math.sin(.026*d+q[0]*.011)+.81*math.cos(.015*d-q[2]*.019)
    if variation>.86:return ordinary
    half=0 if variation>-.36 else 3
    return ordinary[::2]+featured+featured[half:half+2]
