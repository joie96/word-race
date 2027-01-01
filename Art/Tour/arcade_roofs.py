"""Cross sections for a clear view over the racing line.

Roof coordinates run inward from either wall to the ridge. The same
sections are swept over the actual width of the fork, including the
higher of two overlapping routes. No intermediate posts are necessary.
"""
import numpy as np
from plan import UP,unit
from arcade_architecture import IRON, PLATE, VENT, LAMP, PAINT, WINDOW, TRIM, STONE, STONE2, WALL, CARVING

SNOW, HOT, RED = 19, 17, 16

def style(site):
    if site.key[0]=='e':
        return 'shed' if site.kind=='snowbreak' else 'peak'
    if site.key[0]=='u':
        return 'dome' if site.kind=='quay' else 'sail'
    if site.key[0]=='o':return 'orbit'
    if site.kind=='foundry':return 'flue'
    if site.kind=='mine':return 'stope'
    if site.kind=='atrium':return 'vault'
    if site.kind=='dock':return 'cargo'
    return 'wing'


def ribs(roof,side,sky,high):
    # x = fraction of half the span, d = offset outwards, z = rise.
    # An external cornice covers the upper end of each wall.
    shoulder=(1.,.4,-4.47)
    if roof=='peak':
        return [shoulder,(.84,0.,-.98),(.32,0.,4.39),(.072,0.,7.86)]
    if roof=='shed':
        z=3.08 if side==high else -.98
        return [shoulder,(.96,0.,z-1.6),(.87,0.,z),(.11,0.,1.27+z*.22)]
    if roof=='sail':
        return [shoulder,(.84,0.,-.51),(.46,0.,.6),(.18,0.,3.2 if side==high else 1.24)]
    if roof in ('dome','vault'):
        # The measured upper envelope of a glazed tube extends out
        # past the rails, so the ribs of the dome spring higher.
        return [shoulder,(.91,0.,-.54),(.71,0.,2.46),(.48,0.,4.11),(.34 if sky else .19,0.,4.78)]
    if roof=='orbit':
        return [shoulder,(.79,0.,-.52),(.61,0.,-.52),(.54,0.,1.27),(.29,0.,1.27)]
    if roof=='flue':
        return [shoulder,(.89,0.,-.73),(.32,0.,1.78),(.32,0.,5.26)]
    if roof=='stope':
        return [shoulder,(.73,0.,-.2),(.48,0.,-.2),(.42,0.,1.6),(.1,0.,1.6)]
    if roof=='cargo':
        return [shoulder,(.76,0.,-.78),(.65,0.,.59),(.29,0.,.59)]
    return [shoulder,(.84,0.,.18),(.71,0.,.48),(.43,0.,.92),(.21 if sky else .095,0.,4.72)]


def coords(side,chain,y=0.):
    return [(u*side,d*side,1.,z+y) for u,d,z in chain]


def lining(arcade,roof,side,chain,grid,bays):
    # Sweep individual panels and the return over each wall. Roofs
    # marked as open retain a real skylight, not a row of dark insets.
    line,mesh=arcade.line,arcade.mesh
    alpine=roof in ('peak','shed')
    wide=roof in ('wing','sail','vault','orbit')
    top=SNOW if alpine else IRON if roof in ('stope','flue') else PLATE
    skin=IRON if roof=='flue' else PLATE
    for j,(a,b) in enumerate(zip(chain,chain[1:])):
        if (wide and j==len(chain)-2) or (roof=='wing' and j==1):
            # Real gaps between the spars expose other parts of the road.
            pitch=2 if roof!='orbit' else 3
            for i,(l,r) in enumerate(zip(bays,bays[1:])):
                if i%pitch==1 and i+2<len(bays):continue
                arc=np.linspace(l,r,6)
                arcade.shell(arc,coords(side,[a,b]),TRIM if roof=='wing' else PLATE)
        else:
            trim=WINDOW if roof=='dome' and j==1 else VENT if roof in ('stope','cargo') and j==1 else skin
            arcade.shell(grid,coords(side,[a,b]),trim)
    end=chain[-1]
    thickness=.91 if alpine else .69
    # Do not place a sheet of snow across an opening in a clerestory.
    if not wide:
        arcade.shell(grid,coords(side,chain,thickness),top)
    arcade.shell(grid,coords(side,[(1.,.4,-4.47),(1.,2.,-3.68),(1.,2.,-1.34),chain[1]]),skin)
    u,d,y=end
    arcade.rail(grid,side*u,d,y-.09,thickness+.21,1.,PAINT)
    if roof in ('flue','cargo','stope','orbit'):
        at=chain[1]
        arcade.rail(grid,side*at[0],at[1]-.12,at[2]-.51,.57,1.,HOT if roof=='flue' else PAINT)
    if alpine:
        # White overhang, stepped red eave and a continuous gutter.
        arcade.shell(grid,coords(side,[(1.,2.23,-1.46),(1.,2.41,-.54),
            (1.,1.47,-.28),(chain[1][0],chain[1][1],chain[1][2]+thickness)]),SNOW)
        arcade.rail(grid,side,2.39,-2.91,1.52,1.,RED)
    if roof=='wing':
        # The exposed side projects over the supports like a swept wing.
        lip=[(1.,.8,-1.),(1.,3.92,.17),(1.,5.49,2.29),(1.,5.34,2.73),
             (1.,1.6,.64),chain[1]]
        arcade.shell(grid,coords(side,lip),TRIM)
        arcade.rail(grid,side,5.48,2.28,.43,1.,PAINT)
    opening=roof in ('orbit','vault','flue','sail') or arcade.mode=='sky'
    if not opening:
        if roof=='peak':
            arcade.shell(grid,[(u*side,0.,1.,y+.16),(0.,0.,1.,y+.97)],SNOW)
        elif roof=='shed':
            arcade.shell(grid,[(u*side,0.,1.,y+.17),(0.,0.,1.,1.94)],SNOW)
        else:
            for j,(l,r) in enumerate(zip(bays,bays[1:])):
                if roof not in ('stope','dome') and j%2==0:continue
                arcade.shell(np.linspace(l,r,6),[(u*side,0.,1.,y+.13),(0.,0.,1.,y+.13)],
                             VENT if roof=='stope' else PLATE)


def crown(arcade,bays):
    line,mesh=arcade.line,arcade.mesh
    roof=style(line.spec)
    grid=line.grid(4.5)
    high=1 if arcade.mode in ('right','both','sky') else -1
    sides=(-1,1)
    chains=[ribs(roof,s,arcade.mode=='sky',high) for s in sides]
    for side,chain in zip(sides,chains):
        lining(arcade,roof,side,chain,grid,bays)
    alpine=roof in ('peak','shed')
    metal=roof in ('cargo','stope','flue')
    # One sloping, bevelled spar on each edge of a panel, with work
    # lights on the soffit. The load-bearing members are present at
    # all LODs. Trim on the far face is safe to drop at a distance.
    for i,x in enumerate(bays):
        p,r,w,h=line.section(x)
        forward=np.cross(UP,r)
        ends=[]
        portal=i in (0,len(bays)-1)
        main=RED if alpine else TRIM if portal else IRON if metal else PAINT if roof=='orbit' else PLATE
        depth=2.76 if portal else 1.05
        height=1.73 if portal else 1.21
        for sign,chain in zip(sides,chains):
            points=[p+r*sign*(w*u+d)+UP*(h+y-.56) for u,d,y in chain]
            ends.append(points[-1])
            for j,(a,b) in enumerate(zip(points,points[1:])):
                along=unit(b-a)
                mesh.bar(a-.19*along,b+.19*along,height,depth,main,forward)
                if portal or (i%2==1 and j==1):
                    edge=(.61*height)*UP
                    mesh.bar(a*.93+b*.07-edge,b*.93+a*.07-edge,.28,depth*.79,LAMP,forward)
            knee=points[1]
            root=p+r*sign*(w-.94)+UP*(h-5.)
            if alpine or metal:
                # Diagonal supports under the red alpine girders and
                # shallow folded roof over heavy machinery.
                to=points[2]*.34+knee*.66
                mesh.bar(root,to,.84,depth*.74,TRIM if metal else RED,forward)
                mesh.bar(knee,to-UP*1.1,.38,.48,TRIM,forward,detail=1)
            if roof=='peak':
                # Triangular knee stays and timber-line tie at the gable.
                stay=points[2]
                mesh.bar(stay-UP*3.47,stay,.68,.78,RED,r)
                mesh.bar(knee,stay-UP*3.47,.76,depth*.76,RED,forward)
            elif roof=='sail':
                # Retract the mast and cable to the outer half of the dock.
                tip=knee+UP*(8.4 if i%2==0 else 4.1)
                mesh.bar(knee,tip,.81,.81,TRIM,r)
                mesh.bar(tip,ends[-1],.2,.23,IRON,detail=1)
                mesh.bar(tip,tip+UP*.65,.94,.94,LAMP,r)
        if roof=='peak':
            a,b=(p+r*sign*w*.32+UP*(h+.36) for sign in sides)
            mesh.bar(a,b,.72,depth*.76,RED,forward)
        if roof in ('sail','wing','flue') and not (i%3==0 or portal):continue
        a,b=ends
        mesh.bar(a,b,height*.91,depth,main,forward)
        if roof=='flue':
            mesh.bar(a-UP*1.29,b-UP*1.29,.43,depth*1.8,HOT)
        elif portal or roof=='orbit':
            mesh.bar(a-UP*.61*height,b-UP*.61*height,.34,depth*.77,LAMP,forward)


def stepped_lintel(arcade,p,r,w,h,front,portal,arch):
    """Corbelled greenstone vault, interrupted by planted courts.
    The corbels brace a single span. There is no central column in a fork.
    """
    mesh=arcade.mesh
    jade=20
    for sign in (-1.,1.):
        # Stack blocks inward below the main lintel. Even in an
        # inverted chamber the spur never extends over the upper road.
        root=p+r*sign*(w+1.86)
        for t in range(3 if portal or arch else 2):
            a=root+UP*(h-5.3+1.69*t)
            b=a-r*sign*(5.2+t*2.7)
            thick=5.56 if portal else 2.45
            mesh.bar(a,b,thick,1.71,PLATE if t==1 else STONE,UP,1.02-.14*t)
            end=b+front*(thick*.5+.09)
            mesh.bar(end,end+r*sign*(5.12+t*2.71),.37,.59,jade)
            if portal:
                disk=b+r*sign*1.1+front*(thick*.5+.27)
                mesh.bar(disk-r*.61,disk+r*.61,.32,1.21,CARVING)
    if not arch and not portal:return
    q=p+UP*(h+.16)
    mesh.bar(q-r*(w+3.1),q+r*(w+3.1),5.24 if portal else 2.3,1.89,STONE2)
    if not portal:return
    for i,side in enumerate((.95,.76,.53,.31)):
        c=q+UP*(1.48+1.08*i)
        mesh.bar(c-r*(w*side),c+r*(w*side),5.8-i*.44,1.1,WALL)
        mesh.bar(c-r*(w*side)-UP*.42,c+r*(w*side)-UP*.42,6.1-i*.44,.26,jade)
    # A stone jaguar mask. Its recessed eyes and nose read from the
    # approach, without a text or a direction marker above the fork.
    c=q+front*3.47+UP*.34
    mesh.bar(c-r*3.89,c+r*3.89,2.77,3.8,WALL)
    for sign in (-1,1):
        a=c+r*sign*2.44
        mesh.bar(a+UP*1.5,a+UP*3.22,2.54,2.3,jade,r)
        mesh.bar(a+front*1.41+UP*.84,a-r*sign*1.55+front*1.41+UP*.22,.68,.69,jade)
        mesh.bar(a+front*1.53+UP*.44,a-r*sign*1.41+front*1.53-UP*.09,.36,.33,LAMP)
        mesh.bar(a+front*2.11-UP*.45,a+front*2.11-UP*2.12,.91,.89,TRIM,r)
        mesh.bar(c+r*sign*3.56,c+r*sign*7.12+UP*1.1,1.13,1.24,jade)
    nose=c+front*1.93-UP*.61
    mesh.bar(nose-r*2.17,nose+r*2.17,2.83,1.51,STONE2)
    mesh.bar(nose-r*.96+front*1.51+UP*.36,nose+r*.96+front*1.51+UP*.36,.82,1.,jade)


def court(arcade,left,right,full):
    # The upper faces overlap the lintel. Omit alternate bays in
    # open courtyards so trees and the crossing overhead remain visible.
    grid=np.linspace(left,right,6)
    for side in (-1,1):
        x=.39 if full else .75
        outline=[(side*1.,3.2*side,1.,2.71),(side*1.,3.2*side,1.,.76),
                 (side*x,0.,1.,.76),(side*x,0.,1.,3.44),(side*(x+.11),0.,1.,3.44),
                 (side*(x+.11),0.,1.,2.71),(side*1.,3.2*side,1.,2.71)]
        arcade.shell(grid,outline,STONE)
        arcade.rail(grid,side*x,0.,1.04,.74,1.,20)
        if full:
            arcade.shell(grid,[(side*x,0.,1.,3.36),(0.,0.,1.,4.11)],WALL)