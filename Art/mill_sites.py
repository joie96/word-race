"""Shared transforms of the log conveyors and cutters. Coordinates in Godot metres."""
import numpy as np
from roads import UP,unit


def frame(links,edge,distance):
    road=links[edge]
    row=round(min(.999,distance/road.length)*(road.count-1))
    d=unit(road.forward[row]*[1.,0.,1.])
    return road.xyz[row].copy(),d,np.cross(d,UP)


def cutters(links):
    # The third drive passes outside the bank trestle. The fourth
    # follows the wall a little farther to clear that drive on all sides.
    for e,s,x,h,k,scale in ((15,649.,39.,26.,.94,1.23),
                             (16,19.,31.,23.,1.,1.36),
                             (16,134.,37.,24.,np.cos(np.deg2rad(40.)),1.83),
                             (16,210.,32.,13.,.99,1.21)):
        p,f,w=frame(links,e,s)
        yield p+w*x+UP*h,scale,f*k+w*np.sqrt(1.-k*k)


def racks(links):
    for s,k in ((182.,1),(270.,-1),(330.,1),(380.,-1),(427.,1),(512.,-1)):
        p,_,side=frame(links,15,s)
        p[1]=76.
        yield p,p-UP*4.46,1.,k*side
    # Keep the first saddle clear of the tip of the spinning saw. The
    # timber stays in its original place, still intersecting the cutter.
    for e,s,dx,h,slide in ((15,647.,25.,16.8,8.),(16,87.,37.,16.,0.),(16,161.,3.,41.,0.)):
        p,d,w=frame(links,e,s)
        centre=p+UP*h+w*dx
        forward=d if e==15 else w
        yield centre,centre-UP*5.7-forward*(1.27*slide),1.27,forward
