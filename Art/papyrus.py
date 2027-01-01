"""Adapt Grab3D's CC0 eight-stem papyrus column to the existing sockets.

The sandstone shader supplies the high-frequency grain. All four geometric
levels use exactly the same UV chart, even along the coloured neck rings.
"""
import json
from hashlib import sha256
from pathlib import Path
import struct
import numpy as np
import bpy
from worlds import SURFACE

DIGEST="8ace512f5cd030096c93218f04dcb3ba5e33d4be912fa1d96fefe616ba5049e0"
HEIGHT=23.82
ROOT=Path(__file__).resolve().parent
SOURCE=ROOT/"Environment/Models/egyptian-column.glb"


def column_data(src):
    data=src.read_bytes()
    assert sha256(data).hexdigest()==DIGEST
    n=struct.unpack_from("<I",data,12)[0]
    doc=json.loads(data[20:20+n])
    assert doc["nodes"][1]["extras"]["license"]=="CC0-1.0"
    bins=memoryview(data)[n+28:]
    def array(i):
        acc=doc["accessors"][i]
        buf=doc["bufferViews"][acc["bufferView"]]
        start=buf.get("byteOffset",0)+acc.get("byteOffset",0)
        return np.frombuffer(bins,dtype={5123:'<u2',5125:'<u4',5126:'<f4'}[acc["componentType"]],
                             count=buf["byteLength"]//{5123:2,5125:4,5126:4}[acc["componentType"]],offset=start).reshape(acc["count"],-1)
    body=doc["meshes"][0]["primitives"][0]
    source=body["attributes"]
    x=array(source["POSITION"]).astype(float)
    uv=array(source["TEXCOORD_0"]).copy()
    uv[:,1]=1.-uv[:,1]
    normal=array(source["NORMAL"]).astype(float)
    faces=array(body["indices"]).reshape(-1,3)
    # First weld only UV seams and normal splits. Keep the 57 distinct
    # stone and paint pieces, so the petal charts retain their borders.
    _,sel,ids=np.unique(x.round(5),axis=0,return_inverse=True,return_index=True)
    ids=ids.ravel()
    parent=np.arange(len(sel))
    def root(i):
        while parent[i]!=i:
            parent[i]=parent[parent[i]]
            i=parent[i]
        return int(i)
    for a,b,c in ids[faces]:
        group=root(a)
        parent[root(b)]=group
        parent[root(c)]=group
    part=np.array([root(t) for t in ids])
    # The source has a few millimetres of daylight between the five separate
    # collars. At race scale this would show as bright cracks in silhouette.
    rings=0
    abacus=np.zeros(len(x),dtype=bool)
    for key in np.unique(part):
        keep=part==key
        y=x[keep,1]
        lower,upper=y.min(),y.max()
        if lower>=4.09: abacus[keep]=True
        if 3.05<lower and upper<3.42:
            mid=(lower+upper)*.5
            x[keep,1]=mid+(y-mid)*1.218
            rings+=1
        elif .201<lower<.204:
            x[keep,1]-=.011
    assert rings==5
    # The stone plinth keeps its diameter of 7.08 m. The head flares
    # gently towards the square abacus under the existing lintels.
    y=x[:,1].copy()
    levels=np.array([0.,.20,2.,3.12,3.38,3.83,4.12])
    spread=np.array([5.618,5.62,5.76,5.66,5.74,6.51,6.69])
    width=np.interp(y,levels,spread)
    width[abacus]=11.3
    x[:,0]*=width
    x[:,2]*=width
    x[:,1]*=HEIGHT/4.36
    points=x[sel][:,[0,2,1]]
    points[:,1]*=-1.
    triangles=ids[faces]
    # Blender identifies hard borders before each simplification. Keep the
    # original split normals on the complete mesh, with the cap rescaled.
    scale=HEIGHT/4.36
    slope=np.interp(y,levels,np.gradient(spread,levels))
    slope[abacus]=0.
    normal[:,1]=(normal[:,1]*width-slope*(normal[:,0]*x[:,0]+normal[:,2]*x[:,2])/width)/scale
    normal=normal[:,[0,2,1]]
    normal[:,1]*=-1.
    normal/=np.linalg.norm(normal,axis=1,keepdims=True)
    # A recessed limestone drum below the plinth. The extra depth is
    # buried in the bank and covers both tessellations of the dunes.
    extra=[]; skirt=[]; mapping=[]; edge_normals=[]
    count=48
    for z,r in [(-11.25,3.257),(.22,3.257)]:
        for i in range(count):
            angle=i*np.pi*2./count
            extra.append((r*np.cos(angle),r*np.sin(angle),z))
    for j in range(count):
        k=(j+1)%count
        u=1.5+j/count
        for tri in [(j,k,k+count),(j,k+count,j+count)]:
            skirt.append([len(points)+i for i in tri])
            for i in tri:
                angle=(i%count)*np.pi*2./count
                edge_normals.append((np.cos(angle),np.sin(angle),0.))
                mapping.append((u+(i%count==k)/count,float(i//count)))
    return (np.vstack((points,extra)),np.vstack((triangles,skirt)),
            np.vstack((uv[faces].reshape(-1,2),mapping)),np.vstack((normal[faces].reshape(-1,3),edge_normals)))


def build(src=SOURCE):
    xyz,faces,uv,normals=column_data(src)
    template=bpy.data.meshes.new("Lotus")
    template.from_pydata(xyz.tolist(),[],faces.tolist())
    template.materials.append(SURFACE)
    template.update()
    chart=template.uv_layers.new(name="papyrus")
    chart.data.foreach_set("uv",np.ascontiguousarray(uv.ravel(),dtype=np.float32))
    template.shade_smooth()
    template.set_sharp_from_angle(angle=1.09)
    template.normals_split_custom_set(normals.tolist())
    out=[]
    for level,ratio in enumerate((1.,.435,.206,.104)):
        name="Lotus"+("_Form"+str(level) if level else "")
        mesh=template.copy() if level else template
        mesh.name=name
        ob=bpy.data.objects.new(name,mesh)
        bpy.context.collection.objects.link(ob)
        if level:
            bpy.context.view_layer.objects.active=ob
            mod=ob.modifiers.new(name="Nightform",type='DECIMATE')
            mod.ratio=ratio
            mod.use_collapse_triangulate=True
            assert 'FINISHED' in bpy.ops.object.modifier_apply(modifier=mod.name)
            # Keep the contact of the square abacus and the separately
            # modelled lotus bud independent of the chosen index buffer.
            body=ob.data
            upper=max(v.co.z for v in body.vertices)
            for vertex in body.vertices:
                if vertex.co.z>22.55:
                    vertex.co.z=22.55+(vertex.co.z-22.55)*(HEIGHT-22.55)/(upper-22.55)
            body.update()
        print(name,len(ob.data.polygons),"triangles",flush=True)
        out.append(ob)
    return out
