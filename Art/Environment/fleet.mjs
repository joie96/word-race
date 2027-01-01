// Conversions for the existing air, space and underwater craft. Axes
// in the level use -Z for the nose and +Y for the cabin roof.
import assert from 'node:assert/strict';
export const fleet={
 'speedboat': {scale:[1.61,1.66,1.62],cuts:[.021,.059],origin:[0,.042,0]},
 'comms-satellite': {scale:[4.8,4.8,4.8],cuts:[.034,.092],pitch:Math.PI*.5,origin:[0,1.95,0]},
 'submersible': {scale:[5.05,5.05,5.05],cuts:[.019,.063],origin:[0,1.07,0]},
 'scifi-fighter': {scale:[1.69,1.69,1.69],cuts:[.021,.067],origin:[0,1.95,0]},
};
export function airframe(T,name) {
 const def=fleet[name];
 const m=new T.Matrix4();
 if(def.pitch)m.makeRotationX(def.pitch);
 else m.makeRotationY(Math.PI);
 m.scale(new T.Vector3(...def.scale));
 return m.multiply(new T.Matrix4().makeTranslation(...def.origin.map(n=>-n)));
}
function part(p,pattern) {
 for(let n=p.obj;n;n=n.parent)if(pattern.test(n.name))return n;
}
export function flying(name,p){
 if(name==='scifi-fighter'&&part(p,/^gear_(main|nose)/))return null;
 return 'hull';
}
export function stow(name,level) {
 if(name!=='scifi-fighter')return;
 // Rotate the four doors on their original hinge axes. The wheel
 // meshes come deployed in the file and are inside the bay in flight.
 level.file.scene.traverse(n=>{
  if(!/^gear_door_(main|nose)_[LR]$/.test(n.name))return;
  n.rotateOnWorldAxis(n.position.clone().set(0,0,1),
   -Math.sign(n.position.x)*(Math.PI/2+(n.name.includes('nose')?.2:.29)));
 });
 level.file.scene.updateMatrixWorld(true);
}
export function coatings(exportMaps,levels,parts,key) {
 const maps={};
 const isCell=p=>p.label==='sat_cells';
 const painted=p=>!isCell(p)&&!!p.mat.pbrMetallicRoughness.baseColorTexture;
 for(let i=0;i<levels.length;i++){
  const list=parts[i].filter(painted);
  assert(list.length>0);
  Object.assign(maps,exportMaps(levels[i].src,list,key,i?'_'+i:''));
 }
 const cells=parts[0].filter(isCell);
 if(cells.length)Object.assign(maps,exportMaps(levels[0].src,cells,key,'_cells'));
 return maps;
}
// Store the surface class and two 5-bit factors in the second UV set.
// All integers remain exact in the half-precision mesh. A propeller
// pivot is constant across the three source levels.
export function finish(p) {
 const m=p.mat,metal=m.pbrMetallicRoughness;
 let role=metal.baseColorTexture?0:2;
 if(p.label==='sat_cells')role=1;
 if(m.emissiveFactor?.some(x=>x>0))role=3;
 if(m.extensions?.KHR_materials_transmission)role=4;
 const rotor=part(p,/^prop_(top_)?[LR]$/);
 if(p.label==='nozzle_liner')role=7;
 if(rotor)role=rotor.name.includes('top')?6:5;
 const shade=role===3?m.emissiveFactor:(metal.baseColorFactor||[1,1,1,1]);
 const material=Math.round((metal.roughnessFactor??1)*31)+32*Math.round((metal.metallicFactor??1)*31);
 return {role,shade,material};
}
// Bifacial cells. Reuse the CC0 cell sheet once per panel. The source
// uses 6 x 7 tiles on each wing section, too small at race distance.
// The back is a separate, slightly larger quad inside each metal frame.
export function arrays(position,normal,uv,aux,indices){
 let front=0,back=0;
 for(let j=0;j<position.length/3;j++) {
  const x=Math.abs(position[j*3]),y=position[j*3+1],z=position[j*3+2];
  const rear=x>11 && normal[3*j+1]>.99 && Math.abs(y-.096)<.003;
  if(!rear && aux[2*j]!==1)continue;
  if(rear)back++;else front++;
  const hinge=15.336+8.784*Math.round((x-15.336)/8.784);
  uv[2*j]=.5+(x-hinge)/(rear?8.4:8.016);
  uv[2*j+1]=.5+z/(rear?10.08:9.696);
  aux[2*j]=1;
 }
 assert.equal(front,24);
 assert.equal(back,24);
 // A flat shader selector must never cut through a triangle.
 for(let i=0;i<indices.length;i+=3)for(let k=1;k<3;k++)
  assert.equal(aux[2*indices[i]],aux[2*indices[i+k]]);
}
