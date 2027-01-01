// The CC0 garden pine is trained into flat, radial whorls. Retain the
// branch silhouette and texture orientation across all three mesh levels.
import fs from 'node:fs';
import assert from 'node:assert/strict';

export const conifers=new Set(['pruned-garden-pine','juniper-shrub']);
export function needleCharts(name,uv) {
 const offset=name==='juniper-shrub'?8:0;
 for(let j=0;j<uv.length;j+=2){
  const u=uv[j]*3,v=uv[j+1]*3;
  const x=Math.floor(u),y=Math.floor(v);
  assert(x>=0 && y>=0 && x<3 && y<3 && x+3*y!==5);
  const tile=x+3*y;
  const slot=offset+tile-(tile>5?1:0);
  uv[j]=(Math.floor(slot/4)+u-x)*.25;
  uv[j+1]=(slot%4+v-y)*.25;
 }
}

// The snow sheets of the CC0 spruce are three vertices wide. Preserve
// the original bends, wind weights and contact with the needles while
// mapping a continuous spray along each bough. A few have reversed
// topology at the tip. Their shared-edge order, not an axis in world
// space, tells us which direction the snow runs.
export function snowCharts(lod,position,normal,uv,indices,colours) {
 const pads=[1381,518,81][lod];
 const cap=[41,22,11][lod];
 const rows=4-lod;
 const vertices=rows*3, corners=(rows-1)*12;
 assert.equal(position.length/3,vertices*pads+cap);
 const common=[[0,1,5],[3,2,4],[9,7,6],[11,10,8]];
 const reverse=[[3,2,4],[0,1,6],[5,7,9],[8,10,11]];
 let flips=0;
 for(let k=0;k<pads;k++){
  const start=k*vertices,cursor=k*corners;
  const alt=lod===0 && indices[cursor+9]===start+1;
  if(alt)flips++;
  const order=(alt?reverse:common);
  const mid=(k*11+Math.trunc(Math.abs(position[3*start+1])*19.))%16;
  const tileX=mid%4,tileY=mid>>2;
  for(let row=0;row<rows;row++){
   for(let j=0;j<3;j++){
    const vertex=start+((lod===1&&row===2&&j===0)?8:order[row][j]);
    assert(vertex>=start && vertex<start+vertices);
    const v=row/(rows-1);
    const inset=lod===0?.054:(lod===1?.087:.129);
    uv[2*vertex]=(tileX+inset+j*(.5-inset))*.25;
    uv[2*vertex+1]=(tileY+(1.-inset)-v*(1.-2.*inset))*.25;
   }
  }
  for(let f=0;f<corners;f+=3){
   const a=indices[cursor+f],b=indices[cursor+f+1],c=indices[cursor+f+2];
   for(const v of [a,b,c])assert(v>=start && v<start+vertices);
   const area=(uv[2*b]-uv[2*a])*(uv[2*c+1]-uv[2*a+1])-(uv[2*b+1]-uv[2*a+1])*(uv[2*c]-uv[2*a]);
   assert(Math.abs(area)>.001 && Math.abs(area)<.025,"snow UV triangle "+k);
  }
 }
 assert.equal(flips,lod===0?6:0);
 // Keep the solid snow on the leader opaque and reuse the powder
 // from the middle of a bough at the same texel density.
 for(let v=vertices*pads;v<position.length/3;v++){
  // A sloping drape just above the highest tier of branches leaves the
  // leader and its needles exposed. Keep the same shape across all LODs.
  const x=position[3*v]-.036,z=position[3*v+2]-.073;
  const h=Math.min(1,Math.max(0,(position[3*v+1]-18.72)/.64));
  const a=Math.atan2(z,x);
  const lip=Math.max(0,1.-h*2.7);
  const curve=.702-.096*lip+.057*Math.sin(3.*a+.16)*(1.-h);
  position[3*v]=.036+x*curve*1.14;
  position[3*v+2]=.073+z*curve*.84;
  position[3*v+1]=18.37+.52*(position[3*v+1]-18.72)+.195*x-.128*z-.049*lip*Math.sin(4.*a-.46);
  const n=normal.subarray(3*v,3*v+3);
  n[1]=n[1]/.52-lip*.82;
  n[0]=(n[0]-.195*n[1])/(curve*1.14);
  n[2]=(n[2]+.128*n[1])/(curve*.84);
  const inv=1/Math.hypot(n[0],n[1],n[2]);
  for(let i=0;i<3;i++)n[i]*=inv;
  uv[2*v]=.125+.071*position[3*v];
  uv[2*v+1]=.125+.071*position[3*v+2];
  colours[4*v+3]=255;
 }
}

// Rejoin the clipped twig ends with tapering, slightly bowed wood. End
// points were measured on the decoded LOD meshes by pine_joints.py.
// Build the distance shell from the SAME 518 boughs as the intermediate
// tree. Shorten each 3 x 3 chart to two bent quads, keeping the snow's
// silhouette, original UV footprint and the leader of the tree.
export function distantPowder(mid,first){
 const patches=518, cap=22,old=patches*9,original=mid.meta.vertices;
 assert.equal(original,old+cap);
 const streams=mid.streams;
 const src=streams[6],base=first-original;
 const keep=[],tri=[];
 for(let j=0;j<patches;j++){
  const i=first+keep.length;
  // Two strongly folded pads touch the twig only along their spine.
  // Preserve all nine vertices and all eight original triangles.
  if(j===457||j===511){
   for(let k=0;k<9;k++)keep.push(j*9+k);
   for(const k of src.subarray(j*24,j*24+24))tri.push(i+k-base-j*9);
   continue;
  }
  for(const k of [0,5,4,3,6,8])keep.push(9*j+k);
  for(const k of [0,2,1, 0,3,2, 2,3,4, 3,5,4])tri.push(i+k);
 }
 const start=first+keep.length;
 for(let j=old;j<original;j++)keep.push(j);
 for(const x of src.subarray(patches*24)){
  const index=x-(base+old);
  assert(index>=0 && index<cap);
  tri.push(start+index);
 }
 const result=streams.slice(0,6).map((buffer,k)=>{
  const n=[3,3,4,2,2,4][k];
  const dst=new buffer.constructor(n*keep.length);
  for(let i=0;i<keep.length;i++)dst.set(buffer.subarray(n*keep[i],n*(1+keep[i])),n*i);
  return dst;
 });
 result.push(new Uint32Array(tri));
 return {meta:{vertices:keep.length,indices:tri.length,cut:.06,duration:0},streams:result};
}

export function forks(T,name,lod) {
 const coral=name==='staghorn-coral';
 const chart=[];
 const holes=JSON.parse(fs.readFileSync(new URL('./pine_joints.json',import.meta.url)))[name][lod];
 const position=[],normal=[],uv=[],faces=[];
 const n=lod===0?7:5;
 for(const points of holes){
  const a=new T.Vector3().fromArray(points);
  const b=new T.Vector3().fromArray(points,3);
  const d=b.clone().sub(a);
  const length=d.length();
  assert(length>.0002 && length<1.46);
  const u=d.clone().normalize();
  const r=coral?points[6]:Math.min(.092,points[6]);
  const v=new T.Vector3().crossVectors(u,Math.abs(u.y)<.92?new T.Vector3(0,1,0):new T.Vector3(1,0,0)).normalize();
  const w=new T.Vector3().crossVectors(u,v);
  const bend=length*.126;
  const first=position.length/3;
  const steps=length>.31?4:2;
  for(let j=0;j<=steps;j++){
   const k=j/steps;
   const width=r*(1.343-.523*k);
   const p=a.clone().addScaledVector(d,k).addScaledVector(u,r*(2*k-1)*1.46).addScaledVector(w,bend*4*k*(1.-k));
   const along=d.clone().addScaledVector(u,2.92*r).addScaledVector(w,4*bend*(1.-2.*k));
   const axis=along.clone().normalize(),side=new T.Vector3().crossVectors(axis,v);
   for(let i=0;i<=n;i++){
    const angle=(i%n)*Math.PI*2/n;
    const radial=v.clone().multiplyScalar(Math.cos(angle)).addScaledVector(side,Math.sin(angle));
    position.push(...p.clone().addScaledVector(radial,width));
    normal.push(...radial.addScaledVector(axis,r*.523/along.length()).normalize());
    uv.push(.457*i/n,1.-k*(length+r*2.92)/1.62);
    if(coral)chart.push(points[7]);
    if(j<steps && i<n){
     const x=first+j*(n+1)+i,y=x+n+1;
     faces.push(x,x+1,y,x+1,y+1,y);
    }
   }
  }
 }
 return {position,normal,uv,faces,chart};
}
