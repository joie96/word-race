"""Cockpit tubs, reclined shell seats and dash instruments for the small castings."""
from coachwork import *


def insert(c,rows,y):
    # A separate, dark vacuum-formed tub lies on top of the painted floor.
    # Limit its width where the two curved skins meet. The glass ends can
    # dive under the bonnet or the cowl, so the insert must do so too.
    fabric=len(c.mats)
    c.mats.append(material("Seat weave",lin("152134"),.02,.68))
    thread=fabric+1
    tint=lin(c.spec.stripe)
    c.mats.append(material("Harness",[x*.53 for x in tint],.073,.474))
    well=[]
    for d,w,b,h in sample(rows,.092):
        panel,deck,_=interpolate(c.profile,d)
        width=min(panel*.866,w*.942)
        sink=min(1.,max(0.,(h-deck-.048)*8.))
        bottom=deck-.065
        top=bottom+sink*.095
        sec=[(0,top-.009),(.56*width,top-.008),(.924*width,top-.019),
            (width,top-.041),(.966*width,bottom-.006)]
        well.append([v(x,d,z) for x,z in sec+[(0,bottom-.012)]+[(-x,z) for x,z in sec[:0:-1]]])
    c.shaped.rings(well,fabric)
    w,low,top=interpolate(rows,y)
    base=max(interpolate(c.profile,y)[1]+.028,low+.046)
    if top-base<.196:return
    h=top-base
    # Form fitting cushions. Keep the steering wheel below even a split
    # or pointed windscreen and narrow the seats in the single seaters.
    seats=[0] if c.single else SIDES
    seat_w=min(.499,w*(1.087 if c.single else .67))
    front=min(rows[-1][0]-.091,y+(.33 if c.single else .47))
    dw,dlo,dh=interpolate(rows,front)
    panel,deck,_=interpolate(c.profile,front)
    dash_width=min(dw*.902,panel*.8)
    dial_z=min(base+h*.344,dh-.081)
    dz=max(deck+.037,dial_z-.049)
    if dh>dz+.064:
        c.oval([(front-.074,0,dz-.023,dash_width*.945,.041),
            (front-.029,0,dz,dash_width,.071),(front+.094,0,dz-.007,dash_width*.981,.062),
            (front+.223,0,min(dz-.081,deck-.007),dash_width*.859,.025)],fabric,.462,24)
        if not c.single:
            c.box(0,front-.087,dz,.202,.036,.074,D)
            for x in (-.06,0,.06):
                c.disk((x,front-.104,dz),Y,.021,.022,A,10)
            for side in SIDES:
                for j in range(3):c.box(dash_width*.843*side,front-.06,dz-.023+j*.019,.091,.029,.008,B)
        if w>.63 and h>.56 and not c.single:
            # Slim rear view mirror, suspended below the roof in front of the seats.
            stem=y+.317
            mount=interpolate(rows,stem)[2]
            c.beam((0,stem,mount-.018),(0,stem-.036,mount-.088),B,.012)
            c.oval([(stem-.076,0,mount-.092,.11,.029),(stem-.057,0,mount-.091,.121,.038),
                    (stem-.032,0,mount-.091,.112,.029)],B,.39,16)
            c.box(0,stem-.078,mount-.092,.202,.009,.047,D)
    for side in seats:
        # Keep the shoulder wings inside the glazing, even on a narrow tail.
        x=side*w*.396
        sw=seat_w
        rear=y-.131
        rw,rl,rh=interpolate(rows,rear-.056)
        t=min(rh-.061,base+h*.859)
        if t<base+.132 or rw<abs(x)+sw*.185:continue
        height=t-base
        c.oval([(y-.213,x,base+.016,sw*.32,.019),(y-.115,x,base+.046,sw*.46,.062),
            (y+.13,x,base+.036,sw*.498,.051),(y+.221,x,base+.032,sw*.43,.046)],fabric,.54,16)
        # Bucket back. A softly tapered wrap at the shoulders with two slots
        # and a curved head pad replaces the rectangular blocks.
        bands=[]
        for f,r,thick in [(-.037,.321,.045),(.073,.428,.071),(.412,.433,.061),
                (.553,.481,.059),(.632,.467,.054),(.738,.301,.043),(.758,.226,.03)]:
            row=[]
            for j in range(20):
                a=tau*j/20
                dx=power(cos(a),.624)
                row.append(v(x+dx*sw*r,y-.062-.113*f+thick*power(sin(a),.682)+.064*dx*dx,base+height*f))
            bands.append(row)
        c.shaped.rings(bands,fabric)
        for i in SIDES:
            off=i*sw
            c.tube([(x+off*r,y-.062-.113*f+.067,base+height*f) for r,f in [
                (.295,.087),(.252,.264),(.172,.53),(.172,.674)]],min(.019,.046*sw),thread,8)
            c.box(x+off*.172,y-.085,base+height*.629,sw*.177,.033,.026,D)
        c.oval([(rear-.121,x,base+height*.835,sw*.201,height*.101),
            (rear-.088,x,base+height*.852,sw*.282,height*.153),
            (rear-.023,x,base+height*.864,sw*.308,height*.144),
            (rear+.012,x,base+height*.877,sw*.235,height*.12)],fabric,.51,20)
        c.tube([(x+sw*u,rear+.01,base+height*vz) for u,vz in [(-.175,.93),(0,.942),(.175,.93)]],.006,thread,6)
        if side>0 or dh-dz<.074:continue
        pos=v(x,front-.156,dial_z)
        radius=min(.141,(dh-base)*.239,dw*.38)
        if radius<.062:continue
        c.disk(pos+Y*.055,Y,radius*.32,.136,D,16)
        c.ring(pos,Y,radius,.016,B,24)
        for i in (-1,0,1):
            c.beam(pos,pos+X*i*radius-Z*(1-abs(i))*.86*radius,A,.014)
        c.disk(pos-Y*.015,Y,radius*.257,.016,B,16)
        for i in (-1,0,1):
            p=v(x+radius*.53*i,front-.089,dz+.05)
            size=radius*(.29 if i else .393)
            c.disk(p,Y,size,.034,A,18)
            c.disk(p-Y*.016,Y,size*.899,.012,B,18)
            c.beam(p-Y*.025,p-Y*.025+Z*size*.68+X*(i-.5)*size*.334,H,.006)
