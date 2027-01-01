"""Conservative swept volumes for the equipment in the route galleries.

The bounds use the actual vertices in both layers of the packed model. A
sample at one angle could miss a spoke, the outer edge of a hanging cabin
or the point at which a model planet passes closest to the driving camera.
This geometry is only used by the clearance tools.
"""
import numpy as np
from plan import UP,unit,norm


def solid(a,b):
    # Closed, convex prism. Orientation is immaterial for the SAT and BVH.
    n=len(a)
    k=np.arange(n)
    v=(k+1)%n
    sides=np.vstack((np.stack((k,k+n,v),1),np.stack((k+n,v+n,v),1)))
    cap=np.stack((np.zeros(n-2,dtype=int),k[1:-1],k[2:]),1)
    return np.vstack((a,b)),np.vstack((sides,cap,cap[:,::-1]+n))


def shuttle(points,travel,axis):
    # Keep the floors level and the suspension vertical. The box is aligned
    # to the horizontal projection of the chord, not the global X/Z axes.
    along=unit(axis*np.array([1.,0.,1.]))
    assert norm(along)>.999 and norm(np.cross(axis,travel))<.001
    basis=np.stack((along,np.cross(UP,along),UP))
    cloud=np.vstack((points+travel,points-travel))@basis.T
    low=cloud.min(0)-.02
    high=cloud.max(0)+.02
    corners=np.array([[0,0],[1,0],[1,1],[0,1]])
    xz=low[:2]+(high-low)[:2]*corners
    a,b=(np.column_stack((xz,np.full(4,z)))@basis for z in [low[2],high[2]])
    return solid(a,b)


def spindle(points,pivot,axis):
    along=(points-pivot)@axis
    radius=norm(points-pivot-along[:,None]*axis).max()+.02
    x=unit(np.cross(UP,axis))
    y=np.cross(axis,x)
    assert norm(x)>.999
    # Circumscribe the outermost circle instead of inscribing in it.
    steps=24
    u=np.arange(steps)*2*np.pi/steps
    rim=(np.outer(np.cos(u),x)+np.outer(np.sin(u),y))*(radius/np.cos(np.pi/steps))
    return solid(pivot+rim+axis*(along.min()-.02),pivot+rim+axis*(along.max()+.02))


def bounds(room,members):
    for i,part in enumerate(room['motion']):
        role=part[0]
        p=np.array(part[1:4])
        axis=np.array(part[4:7])
        assert abs(norm(axis)-1)<1.e-5 and .2<abs(part[7])<4.
        assert role in ('mill','orbit','fan','rail') and members[i]
        points=np.vstack(members[i])
        if role=='rail':
            vertices,triangles=shuttle(points,p,axis)
        else:
            vertices,triangles=spindle(points,p,unit(axis))
        yield room,2+i,vertices+room['origin'],triangles