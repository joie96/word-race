// Read only local, checksum-verified GLBs. Meshopt, Basis and Three are
// build dependencies. None of their code is copied into the game.
import {fleet,airframe,flying,stow,coatings,finish,arrays} from './fleet.mjs';
import {forks,needleCharts,conifers,snowCharts,distantPowder} from './conifers.mjs';
import fs from 'node:fs';
import path from 'node:path';
import {createRequire} from 'node:module';
import {pathToFileURL} from 'node:url';
import {createHash} from 'node:crypto';
import assert from 'node:assert/strict';
const join=!process.argv.includes('--unjoined');
const args=process.argv.slice(2).filter(s=>s!=='--unjoined');
const work=path.resolve(process.env.WR_KIT||'Build/Work26/FieldTrip');
const sandbox=path.join(work,'toolkit');
const packages=path.join(sandbox,'node_modules');
const require=createRequire(path.join(sandbox,'package.json'));
const {PNG}=require('pngjs');
const three=path.join(packages,'three');
const libs=path.join(three,'examples/jsm');
const get=p=>import(pathToFileURL(p).href);
const T=await get(path.join(three,'build/three.module.js'));
const {MeshoptDecoder}=await get(path.join(libs,'libs/meshopt_decoder.module.js'));
const {GLTFLoader}=await get(path.join(libs,'loaders/GLTFLoader.js'));
const bin=path.join(libs,'libs/basis');
const scratch=fs.mkdtempSync(path.join(work,'transcode-'));
const moduleFile=path.join(scratch,'basis.cjs');
fs.copyFileSync(path.join(bin,'basis_transcoder.js'),moduleFile);
const b=await require(moduleFile)({wasmBinary:fs.readFileSync(path.join(bin,'basis_transcoder.wasm'))});
b.initializeBasis();
fs.unlinkSync(moduleFile);
fs.rmdirSync(scratch);
await MeshoptDecoder.ready;
function unpack(data){
 const tex=new b.KTX2File(new Uint8Array(data));
 try{
  assert(tex.isValid() && tex.getFaces()===1 && tex.startTranscoding());
  const width=tex.getWidth(),height=tex.getHeight(),size=tex.getImageTranscodedSizeInBytes(0,0,0,13);
  assert(width<=8192 && height<=8192 && size===4*width*height);
  const bytes=new Uint8Array(size);
  assert(tex.transcodeImage(bytes,0,0,0,13,0,-1,-1));
  return PNG.sync.write({width,height,data:Buffer.from(bytes)},{deflateLevel:5});
 }finally{tex.close();tex.delete();}
}
function parse(bytes){
 assert(bytes.readUInt32LE(0)===0x46546c67 && bytes.readUInt32LE(4)===2);
 const end=20+bytes.readUInt32LE(12);
 const json=JSON.parse(bytes.subarray(20,end).toString('utf8'));
 const binary=bytes.subarray(end+8);
 assert(json.buffers.every(a=>a.uri===undefined));
 assert(json.images.every(a=>a.uri===undefined && a.mimeType==='image/ktx2'));
 return {json,binary};
}
async function load(src){
 const {json,binary}=src;
 const lean=structuredClone(json);
 // Strip external material inputs before parsing the hierarchy, including
 // transforms on the quantized UVs. Reapply them at export per material.
 lean.materials=lean.materials.map(({name})=>({name}));
 delete lean.images; delete lean.textures; delete lean.samplers;
 for(const tag of ['extensionsRequired','extensionsUsed'])
  lean[tag]=(lean[tag]||[]).filter(n=>n!=='KHR_texture_basisu');
 const txt=Buffer.from(JSON.stringify(lean),'utf8');
 const h=Buffer.alloc(20),bt=Buffer.alloc(8);
 const pad=Buffer.alloc((4-txt.length%4)%4,32);
 const n=txt.length+pad.length;
 [0x46546c67,2,28+n+binary.length,n,0x4e4f534a].forEach((v,i)=>h.writeUInt32LE(v,4*i));
 bt.writeUInt32LE(binary.length,0);bt.writeUInt32LE(0x004e4942,4);
 const buf=Buffer.concat([h,txt,pad,bt,binary]);
 const loader=new GLTFLoader().setMeshoptDecoder(MeshoptDecoder);
 const file=await loader.parseAsync(buf.buffer.slice(buf.byteOffset,buf.byteOffset+buf.length),'');
 const pieces=[];
 file.scene.updateMatrixWorld(true);
 file.scene.traverse(obj=>{
  if(!obj.isMesh)return;
  const index=file.parser.associations.get(obj.material).materials;
  const mat=json.materials[index],texture=mat.pbrMetallicRoughness.baseColorTexture;
  assert((texture||src.craft)&&!texture?.texCoord);
  const transform=texture?.extensions?.KHR_texture_transform??{};
  assert(!transform.rotation);
  const g=obj.geometry;
  const label=mat.name;
  const size=g.getAttribute('position').count;
  const uv=g.getAttribute('uv');
  const st=new Float32Array(size*2);
  const off=transform.offset||[0,0],scale=transform.scale||[1,1];
  assert(uv||!texture);
  if(uv)for(let i=0;i<size;i++) {
   st[i*2]=off[0]+uv.getX(i)*scale[0];st[i*2+1]=off[1]+uv.getY(i)*scale[1];
  }
  const pos=new T.Vector3(),box=new T.Box3();
  for(let i=0;i<size;i++)box.expandByPoint(obj.getVertexPosition(i,pos).applyMatrix4(obj.matrixWorld));
  pieces.push({obj,index,mat,st,box,size,label,faces:g.index.array});
 });
 return {file,pieces};
}
function sourceIndex(json,m){
 return json.textures[m.index].extensions.KHR_texture_basisu.source;
}
function pixels({json,binary},image){
 const field=json.bufferViews[json.images[image].bufferView];
 assert(!field.buffer && !field.extensions);
 const pos=field.byteOffset||0;
 return unpack(binary.subarray(pos,pos+field.byteLength));
}

// Shapes have the same forward direction, root and span as the original
// assemblies in worlds.py, pelagic.py, tundra.py, orchard.py and mist.py.
// These are local model transforms only. No track/placement data is rebuilt.
const library={
 ...fleet,
 // Keep the 3.2 km source in metres. Only its placement changes between skylines.
 'red-sandstone-arch': {scale:[1,1,1],cuts:[.056,.158]},
 'mountain-peak': {scale:[1,1,1],cuts:[.94,2.38]},
 // Ten units per radius. The live transform divides by ten, preserving
 // the old centre and orientation and the three original texture charts.
 'cratered-stony-asteroid': {scale:[2.24,2.77,2.44],cuts:[.047,.118]},
 'two-lobed-asteroid': {scale:[1.71,2.16,2.37],cuts:[.046,.122]},
 'rubble-pile-asteroid': {scale:[.728,.807,.736],cuts:[.037,.093]},
 // Match the footprint of the crowns, at the same foundation height.
 'snowy-boulder':{scale:[7.531,7.36,8.231],drop:1.144,cuts:[.014,.051]},
 'basalt-columns':{scale:[3.91,3.58,4.16],drop:2.31,cuts:[.019,.063]},
 // Match the footprint and bearing of the existing rock placements.
 // Model units here are a tenth of the transform used by scenery.
 'red-sandstone-mesa': {scale:[.386,.481,.473],drop:.31,cuts:[.027,.081]},
 'red-sandstone-hoodoo': {scale:[1.97,.933,2.053],drop:.31,cuts:[.024,.072]},
 'red-sandstone-fallen-slabs': {scale:[2.321,2.58,2.874],drop:.54,cuts:[.015,.056]},
 'rock-outcrop': {scale:[1.89,2.97,2.416],drop:.28,cuts:[.016,.056]},
 'sea-turtle': {scale:[-15.35,15.35,-15.35],clip:'swim',frames:42,cuts:[.027,.073]},
 // A floating mat and a reed fan seen at a shallow angle both need
 // volume. Reserve their flat overhead impostors for source checks.
 'common-reed': {shore:true,scale:[1,1,1],cuts:[.025]},
 'water-lily-pads': {shore:true,scale:[1,1,1],cuts:[.037]},
 'agave-rosette': {scale:[5.51,6.21,5.51],drop:.413,cuts:[.009,.033]},
 'heliconia-clump': {scale:[5.27,5.83,6.21],drop:.32,cuts:[.018,.047]},
 'bird-of-paradise-plant': {scale:[4.21,5.1,4.63],drop:.23,cuts:[.018,.044]},
 'reef-fish': {scale:[-10.65,9.3,-10.65],clip:'swim',frames:24,cuts:[.011,.0395]},
 'manta-ray': {scale:[-5.85,5.9,-7.65],clip:'swim',frames:40,cuts:[.035,.10]},
 'jellyfish': {scale:[16.,28.,16.],clip:'pulse',frames:28,cuts:[.024,.064]},
 'staghorn-coral': {scale:[14.,16.,13.],drop:1.55,cuts:[.016,.046]},
 'sugar-maple': {scale:[1.11,1.19,1.09],drop:1.41,cuts:[.032,.094]},
 'pruned-garden-pine': {scale:[3.03,5.73,4.59],drop:1.51,cuts:[.02,.067]},
 'norway-spruce': {scale:[1.65,1.49,1.67],drop:1.75,cuts:[.016,.058]},
 'snowy-spruce': {scale:[1.98,2.13,1.95],drop:1.61,cuts:[.018,.06]},
 'juniper-shrub': {scale:[4.93,1.66,4.68],drop:.78,cuts:[.015,.043]},
 'bilberry-bush': {scale:[21.5,12.6,22.4],drop:.43,cuts:[.015,.046]},
 // The smooth straps grow away from the face. The placement owns the
 // tilt, so the same tapered roots sit in a truss of bark or limestone.
 'harts-tongue-fern': {scale:[11.72,16.54,11.38],drop:.177,cuts:[.013,.051]},
 'tree-fern': {scale:[3.02,2.44,2.78],drop:1.48,cuts:[.014,.042]},
 'split-leaf-monstera': {scale:[2.95,4.21,2.86],drop:.34,cuts:[.015,.046]},
};
// The following models re-unwrap their UV islands at lower resolutions.
// Other levels share their main material and the generated mip chain.
const islands=new Set([...Object.keys(fleet),'red-sandstone-arch','mountain-peak','rubble-pile-asteroid','cratered-stony-asteroid','two-lobed-asteroid','snowy-boulder','basalt-columns','red-sandstone-mesa','red-sandstone-hoodoo','red-sandstone-fallen-slabs','rock-outcrop','sea-turtle','agave-rosette','reef-fish','manta-ray','jellyfish','staghorn-coral','bilberry-bush']);
const dest='Game/assets/Specimens';
const out=path.join(work,'assemblies');
fs.mkdirSync(dest,{recursive:true});
fs.mkdirSync(out,{recursive:true});
const manifest=new Map();
for(const line of fs.readFileSync('Art/Environment/specimens.csv','utf8').trim().split(/\r?\n/).slice(1)) {
 const [name,lod,artist,source,license,url,digest,size,triangles,file]=line.split(',');
 assert(license==='CC0-1.0' && artist==='tevy' && library[name] && /^[012]$/.test(lod));
 const key=name+'-'+lod;
 assert(!manifest.has(key) && file==='Art/Environment/Specimens/'+key+'.glb');
 manifest.set(key,{file,digest,triangles:Number(triangles),size:Number(size)});
}
async function read(key) {
 const {file,digest,triangles,size}=manifest.get(key);
 const bytes=fs.readFileSync(file);
 assert(bytes.length===size && createHash('sha256').update(bytes).digest('hex')===digest,key+' checksum');
 const src=parse(bytes);
 src.craft=!!fleet[key.slice(0,-2)];
 const data=await load(src);
 assert.equal(data.pieces.reduce((n,p)=>n+p.faces.length/3,0),triangles,key);
 return {src,...data};
}
function slotFor(name,p) {
 if(library[name].shore)return 'bank';
 if(name==='mountain-peak')return 'summit';
 if(name.endsWith('-asteroid'))return 'meteor';
 if(fleet[name])return flying(name,p);
 // Keep the colonnade. The three loose chips are designed for a flat
 // floor. At the lip of a cliff they would have no footing.
 if(name==='basalt-columns' && p.box.max.y<1.)return null;
 if(name.startsWith('red-sandstone-')||['rock-outcrop','snowy-boulder','basalt-columns'].includes(name))return 'stone';
 if(name==='agave-rosette')return 'leaves';
 if(p.label.startsWith('maple_leaves') || p.label.startsWith('bamboo_prop'))return null;
 if(p.label.includes('_snow'))return 'snow';
 if(p.mat.alphaMode==='MASK')return 'leaves';
 if(/pine|spruce|shrub|maple/.test(name))return 'trunk';
 return 'body';
}
function exportMaps(src,parts,key,suffix='') {
 const maps={},mat=parts[0].mat;
 const get=m=>({pigment:m.pbrMetallicRoughness.baseColorTexture,
  relief_map:m.normalTexture,gloss:m.pbrMetallicRoughness.metallicRoughnessTexture});
 for(const [role,ref] of Object.entries(get(mat))) {
  if(!ref)continue;
  const index=sourceIndex(src.json,ref);
  for(const p of parts)assert.equal(sourceIndex(src.json,get(p.mat)[role]),index,p.label);
  const name=key+'-'+role+suffix+'.png';
  const file=path.join(dest,name);
  const bytes=pixels(src,index);
  if(!fs.existsSync(file)||!fs.readFileSync(file).equals(bytes))fs.writeFileSync(file,bytes);
  maps[role+suffix]=name;
  if(fs.existsSync(file+'.import'))continue;
  const mask=role==='pigment' && mat.alphaMode==='MASK';
  const params=['[remap]','','importer="texture"','type="CompressedTexture2D"','','[params]','',
    'compress/mode=2','compress/high_quality=true','compress/normal_map='+(role==='relief_map'?1:2),
    'mipmaps/generate=true','mipmaps/limit=-1','mipmaps/preserve_alpha_test_coverage='+mask,
    'mipmaps/alpha_test_threshold='+(key==='harts-tongue-fern-leaves' && mask?0.34:0.41),'process/fix_alpha_border='+(role==='pigment'),
    'detect_3d/compress_to=0',''];
  fs.writeFileSync(file+'.import',params.join('\n'));
 }
 return maps;
}
// Skin the imported normals with exactly the same weights as the clip's
// positions, including the inverse bind transform on each joint.
function skinMatrices(obj) {
 if(!obj.isSkinnedMesh)return null;
 const {bones,boneInverses}=obj.skeleton;
 return bones.map((joint,i)=>new T.Matrix3().setFromMatrix4(obj.bindMatrixInverse.clone()
  .multiply(joint.matrixWorld).multiply(boneInverses[i]).multiply(obj.bindMatrix)));
}
function surfaceVectors(p,model) {
 const w=new T.Matrix4().multiplyMatrices(model,p.obj.matrixWorld);
 const n=new T.Matrix3().getNormalMatrix(w);
 assert(w.determinant()>0);
 const bones=skinMatrices(p.obj);
 const {normal,skinIndex,skinWeight}=p.obj.geometry.attributes;
 const v=new T.Vector3(),a=new T.Vector3();
 const pos=new T.Vector3(),dir=new T.Vector3();
 return i=>{
  p.obj.getVertexPosition(i,pos).applyMatrix4(w);
  dir.fromBufferAttribute(normal,i);
  if(bones){
   v.copy(dir);dir.setScalar(0);
   for(let j=0;j<4;j++) {
    const weight=skinWeight.getComponent(i,j);
    if(weight>0)dir.addScaledVector(a.copy(v).applyMatrix3(bones[skinIndex.getComponent(i,j)]),weight);
   }
  }
  dir.applyMatrix3(n).normalize();
  if(dir.lengthSq()<.5)dir.set(0,1,0);
  return {pos,dir};
 };
}
// An extra copy of frame zero closes each individual row. Hardware bilinear
// filtering interpolates along time, never across adjacent vertices.
function sheet(count,frames) {
 const width=1024,perRow=frames+1;
 const height=2*perRow*Math.ceil(count/width);
 const raw=new Uint16Array(width*height*4);
 const vector=(k,v)=>{
  raw[k]=T.DataUtils.toHalfFloat(v.x);raw[k+1]=T.DataUtils.toHalfFloat(v.y);
  raw[k+2]=T.DataUtils.toHalfFloat(v.z);raw[k+3]=0x3c00;
 };
 return {raw,width,height,frames,put(i,f,pos,normal){
  const k=4*((Math.floor(i/width)*perRow+f)*width+i%width);
  vector(k,pos);vector(k+width*height*2,normal);
 }};
}
function generateTangents(position,normal,uv,indices) {
 const mesh=new T.BufferGeometry();
 mesh.setIndex(new T.BufferAttribute(indices,1));
 mesh.setAttribute('position',new T.BufferAttribute(position,3));
 mesh.setAttribute('normal',new T.BufferAttribute(normal,3));
 mesh.setAttribute('uv',new T.BufferAttribute(uv,2));
 mesh.computeTangents();
 const t=mesh.attributes.tangent.array;
 const dir=new T.Vector3(),u=new T.Vector3(),axis=new T.Vector3();
 for(let i=0;i<position.length/3;i++){
  u.fromArray(t,4*i);
  if(u.lengthSq()>.9)continue;
  dir.fromArray(normal,3*i);
  if(Math.abs(dir.y)<.96)axis.set(0,1,0);else axis.set(1,0,0);
  u.crossVectors(axis,dir).normalize().toArray(t,4*i);
  t[4*i+3]=1;
 }
 return t;
}

// The CC0 colonnade is cut as separate pillars. Flare the buried ends
// into a common foundation so an outer pillar cannot hang over a cliff.
// Weld by position for island membership only. UVs, hard edges, face
// indices and the baked colour/ambient maps stay on their original seams.
function rootColumns(positions,normals,faces,bounds){
 const roots=Array.from({length:positions.length/3},(_,i)=>i);
 function root(i){
  while(i!==roots[i]){roots[i]=roots[roots[i]];i=roots[i];}
  return i;
 }
 const seams=new Map(),vertex=new T.Vector3();
 for(let i=0;i<roots.length;i++){
  const key=vertex.fromArray(positions,i*3).toArray().join(',');
  if(seams.has(key))roots[i]=seams.get(key);
  else seams.set(key,i);
 }
 for(let i=0;i<faces.length;i+=3){
  const a=root(faces[i]);
  roots[root(faces[i+1])]=a;
  roots[root(faces[i+2])]=a;
 }
 const boxes=new Map();
 for(let i=0;i<roots.length;i++){
  const id=root(i);
  if(!boxes.has(id))boxes.set(id,new T.Box3());
  boxes.get(id).expandByPoint(vertex.fromArray(positions,i*3));
 }
 const center=new T.Vector3(),n=new T.Vector3();
 for(let i=0;i<roots.length;i++){
  const box=boxes.get(root(i));
  box.getCenter(center);
  const a=vertex.fromArray(positions,i*3);
  const x=a.x-center.x,z=a.z-center.z;
  const depth=(.3-a.y)/11, span=Math.max(.05,box.max.y-box.min.y);
  const scale=1+.36*T.MathUtils.clamp(depth,0,1)+.052*(.58+.56*(box.max.y-a.y)/span);
  const slope=-(depth>0 && depth<1 ? .36/11 : 0)-.052*.56/span;
  a.x=center.x+x*scale;
  a.z=center.z+z*scale;
  a.toArray(positions,i*3);
  bounds.expandByPoint(a);
  // Inverse transpose of the local flare, before tangent generation.
  n.fromArray(normals,i*3);
  n.y=n.y*scale-slope*(n.x*x+n.z*z);
  n.normalize().toArray(normals,i*3);
 }
}

// The source decimator leaves three leaf margins 14–18 mm off the
// petioles. Move both sides of each affected UV seam into the petiole,
// before generating tangents. The remaining vertices are unchanged.
function fernJoints(points,lod){
 const seams=lod===1?[
  [.67730,.93716,-.12491, .66507,.94280,-.12278],
 ]:[
  [-.55286,1.02556,-.37122, -.54714,1.03173,-.35559],
  [.70013,1.09731,-.58296, .68446,1.10480,-.58192],
 ];
 for(const s of seams){
  let count=0;
  for(let i=0;i<points.length;i+=3){
   if(Math.hypot(points[i]-s[0],points[i+1]-s[1],points[i+2]-s[2])>.00004)continue;
   for(let j=0;j<3;j++)points[i+j]+=1.46*(s[3+j]-s[j]);
   count++;
  }
  assert.equal(count,2,'Harts-tongue LOD seam');
 }
}

function makeSurface(name,lod,level,parts,first,sheet,bounds) {
 const def=library[name];
 const model=fleet[name]?airframe(T,name):new T.Matrix4().makeScale(...def.scale).setPosition(0,-(def.drop||0),0);
 const kind=slotFor(name,parts[0]);
 const needles=conifers.has(name) && kind==='leaves';
 const links=join && ((conifers.has(name) && kind==='trunk') || name==='staghorn-coral')?forks(T,name,lod):null;
 const count=parts.reduce((n,p)=>n+p.size,0)+(links?links.position.length/3:0);
 const size=parts.reduce((n,p)=>n+p.faces.length,0)+(links?links.faces.length:0);
 const position=new Float32Array(count*3),normal=new Float32Array(count*3);
 const uv=new Float32Array(count*2),aux=new Float32Array(count*2);
 const indices=new Uint32Array(size),colours=new Uint8Array(count*4);
 const frames=def.frames||1;
 let mixer,start=0,duration=0;
 if(def.clip) {
  const clip=T.AnimationClip.findByName(level.file.animations,def.clip);
  assert(clip && clip.duration>0,name);
  start=Math.min(...clip.tracks.map(t=>t.times[0]));
  duration=clip.duration-start;
  mixer=new T.AnimationMixer(level.file.scene);
  mixer.clipAction(clip).play();
 }
 const byte=x=>Math.round(T.MathUtils.clamp(x,0,1)*255);
 for(let f=0;f<frames;f++){
  if(mixer){
   mixer.setTime(start+f*duration/frames);
   level.file.scene.updateMatrixWorld(true);
  }
  let base=0,ix=0;
  for(const p of parts){
   assert(!mixer||p.obj.isSkinnedMesh);
   const get=surfaceVectors(p,model);
   const {color,_wind}=p.obj.geometry.attributes;
   const surface=fleet[name]?finish(p):null;
   const shade=surface?.shade||p.mat.pbrMetallicRoughness.baseColorFactor||[1,1,1,1];
   for(let j=0;j<p.size;j++) {
    const {pos,dir}=get(j);
    if(name==='basalt-columns'){
     // Continue the bases down into the bank. Transform normals with
     // the inverse transpose of the local stretch below the visible rim.
     const t=1-(pos.y+def.drop)/3.18;
     if(t>0){
      pos.y-=9.86*t*t;
      dir.y/=1+2*9.86*t/3.18;
      dir.normalize();
     }
    }
    const k=base+j;
    bounds.expandByPoint(pos);
    if(sheet){
     sheet.put(first+k,f,pos,dir);
     if(!f)sheet.put(first+k,frames,pos,dir);
    }
    if(f)continue;
    pos.toArray(position,3*k);
    dir.toArray(normal,3*k);
    // Keep baked ambient colours and stiffness at 8 bits per channel.
    for(let c=0;c<3;c++)colours[4*k+c]=byte(shade[c]*(color?color.getComponent(j,c):1));
    colours[4*k+3]=p.label==='succulent_spines'?32:(islands.has(name)?Math.round(lod*127.5):byte(_wind?_wind.getZ(j):0));
    if(sheet){
     aux[2*k]=(first+k)%sheet.width;
     aux[2*k+1]=Math.floor((first+k)/sheet.width);
    }else if(surface){
     aux[2*k]=surface.role;
     aux[2*k+1]=surface.material;
    }else if(_wind){
     aux[2*k]=_wind.getX(j);
     aux[2*k+1]=_wind.getY(j);
    }
   }
   if(!f){
    uv.set(p.st,base*2);
    for(const j of p.faces)indices[ix++]=j+base;
   }
   base+=p.size;
  }
 }
 if(needles)needleCharts(name,uv);
 if(kind==='snow')snowCharts(lod,position,normal,uv,indices,colours);
 if(links){
  const start=count-links.position.length/3;
  position.set(links.position,start*3);
  normal.set(links.normal,start*3);
  uv.set(links.uv,start*2);
  indices.set(links.faces.map(i=>start+i),size-links.faces.length);
  for(let j=start;j<count;j++){
   bounds.expandByPoint(new T.Vector3().fromArray(position,j*3));
   if(links.chart.length){
    // The coral has a unique chart per LOD. Inherit the attached
    // branch's tint at its cut end, never another branch's UV island.
    const host=links.chart[j-start];
    uv[2*j]=uv[2*host]+.00168*(links.uv[2*(j-start)]-.24);
    uv[2*j+1]=uv[2*host+1]+.00168*(links.uv[2*(j-start)+1]-.5);
    colours.set(colours.subarray(4*host,4*host+4),4*j);
   }else colours.set([129,118,111,0],4*j);
  }
 }
 if(mixer)mixer.stopAllAction();
 if(name==='comms-satellite')arrays(position,normal,uv,aux,indices);
 if(name==='basalt-columns')rootColumns(position,normal,indices,bounds);
 if(name==='harts-tongue-fern' && lod>0)fernJoints(position,lod);
 const tangent=generateTangents(position,normal,uv,indices);
 // glTF and Godot use different front-face winding.
 for(let i=0;i<indices.length;i+=3) {
  const b=indices[i+1];indices[i+1]=indices[i+2]+first;indices[i+2]=b+first;indices[i]+=first;
 }
 for(const v of [position,normal,tangent,uv,aux])assert(v.every(Number.isFinite),name);
 return {meta:{vertices:count,indices:size,cut:lod===0?0:def.cuts[lod-1],duration},
   streams:[position,normal,tangent,uv,aux,colours,indices]};
}
async function bake(name) {
 const levels=[];
 for(let i=0;i<3;i++)levels.push(await read(name+'-'+i));
 if(fleet[name])for(const level of levels)stow(name,level);
 const slots=Array.from(new Set(levels[0].pieces.map(p=>slotFor(name,p)).filter(Boolean)));
 const def=library[name];
 const bounds=new T.Box3(),assemblies=[];
 for(const slot of slots){
  const key=name+'-'+slot,parts=levels.map(l=>l.pieces.filter(p=>slotFor(name,p)===slot));
  assert(parts.every(a=>a.length),key);
  // The toothed margins exist only on the finest agave. They share
  // its index buffer, with their own cutout instead of another draw.
  const spines=parts[0].filter(p=>p.label==='succulent_spines');
  const main=parts[0].filter(p=>p.label!=='succulent_spines');
  const maps=slot==='snow'?{pigment:'Frost.png',relief_map:'FrostLight.png'}:
   conifers.has(name) && slot==='leaves'?{pigment:'Needles.png',relief_map:'NeedlesLight.png'}:
   (fleet[name]?coatings(exportMaps,levels,parts,key):exportMaps(levels[0].src,main,key));
  if(spines.length){
   assert.equal(name,'agave-rosette');
   Object.assign(maps,exportMaps(levels[0].src,spines,key,'_spines'));
  }
  if(islands.has(name)&&!fleet[name])for(let i=1;i<levels.length;i++) {
   Object.assign(maps,exportMaps(levels[i].src,parts[i],key,'_'+i));
  }
  if(def.shore)assert(levels.length===3 && parts[2].length===1);
  const count=parts.flat().reduce((n,p)=>n+p.size,0);
  const motion=def.frames?sheet(count,def.frames):null;
  const meta={name,key,slot,maps,lods:[],mask:slot==='snow' || parts[0][0].mat.alphaMode==='MASK'};
  if(key==='sugar-maple-leaves') {
   // The two seasons in the CC0 file share one crown and UV layout.
   // Retain a single set of index buffers. Fail on any future divergence.
   const spring=levels.map(l=>l.pieces.filter(p=>p.label.startsWith('maple_leaves')));
   for(let i=0;i<levels.length;i++) {
    assert.equal(spring[i].length,parts[i].length);
    for(let j=0;j<parts[i].length;j++) {
     const a=spring[i][j],b=parts[i][j];
     assert.deepEqual(a.st,b.st);
     assert.deepEqual(a.faces,b.faces);
     assert.deepEqual(a.obj.geometry.attributes.position.array,b.obj.geometry.attributes.position.array);
    }
   }
   meta.spring=exportMaps(levels[0].src,spring[0],'sugar-maple-spring');
  }
  const data=[];
  let first=0;
  for(let i=0;i<(def.shore?2:levels.length);i++){
   // A reduced tree can have more individual leaf triangles even when
   // it uses far fewer branches. Godot only accepts cheaper index buffers.
   const last=meta.lods.at(-1);
   if(last && parts[i].reduce((n,p)=>n+p.faces.length,0)>=last.indices) {
    assert(!motion,key);
    continue;
   }
   const result=name==='snowy-spruce' && slot==='snow' && i===2
     ?distantPowder({meta:last,streams:data.slice(-7)},first)
     :makeSurface(name,i,levels[i],parts[i],first,motion,bounds);
   meta.lods.push(result.meta);
   data.push(...result.streams);
   first+=result.meta.vertices;
  }
  if(motion){
   meta.animation={width:motion.width,height:motion.height,frames:def.frames,clip:def.clip};
   data.push(motion.raw);
  }
  assemblies.push({key,meta,data});
 }
 // Trunk, leaves and snow use the union over all three levels and poses.
 for(const {key,meta,data} of assemblies){
  meta.bounds=[...bounds.min,...bounds.max];
  const header=Buffer.from(JSON.stringify(meta)),tag=Buffer.alloc(8);
  tag.write('WRP1');tag.writeUInt32LE(header.length,4);
  const bin=Buffer.concat([tag,header,...data.map(a=>Buffer.from(a.buffer,a.byteOffset,a.byteLength))]);
  fs.writeFileSync(path.join(out,key+'.wrp'),bin);
  console.log(key,meta.lods.map(l=>l.indices/3).join('/'),meta.bounds.map(v=>v.toFixed(2)).join(' '),bin.length);
 }
 return assemblies.map(a=>a.key);
}
// Use the original CC0 material channels at matching texel positions.
function surfaceMaterial(table,slug) {
 const maps=new Set(['color','normal','orm']);
 for(const row of fs.readFileSync('Art/Environment/'+table+'.csv','utf8').trim().split(/\r?\n/).slice(1)) {
  const [name,artist,source,license,url,digest,size,channel,file]=row.split(',');
  assert(name===slug && artist==='tevy' && license==='CC0-1.0');
  assert(source==='https://tevy.dev/materials/'+slug && maps.delete(channel));
  assert(file==='Art/Environment/Specimens/'+slug+'-'+channel+'-2k.ktx2');
  const bytes=fs.readFileSync(file);
  assert(bytes.length===Number(size) && createHash('sha256').update(bytes).digest('hex')===digest);
  const target=path.join(dest,slug+'-'+channel+'.png');
  const decoded=unpack(bytes);
  if(!fs.existsSync(target)||!fs.readFileSync(target).equals(decoded))fs.writeFileSync(target,decoded);
  if(!fs.existsSync(target+'.import')){
   const params=['[remap]','','importer="texture"','type="CompressedTexture2D"','','[params]','',
    'compress/mode=2','compress/high_quality=true','compress/normal_map='+(channel==='normal'?1:2),
    'mipmaps/generate=true','mipmaps/limit=-1','process/fix_alpha_border=false','detect_3d/compress_to=0',''];
   fs.writeFileSync(target+'.import',params.join('\n'));
  }
  console.log(target,decoded.length);
 }
 assert.equal(maps.size,0);
}
const materials={'--reef':['reef','reef-rock'],'--ice':['ice','ice']};
for(const [flag,params] of Object.entries(materials)) {
 if(!args.length || args.includes(flag))surfaceMaterial(...params);
}
const names=args.length?args.filter(n=>!Object.hasOwn(materials,n)):Object.keys(library);
if(!names.length)process.exit(0);
const list=[];
for(const name of names) {
 assert(Object.hasOwn(library,name));
 list.push(...await bake(name));
}
fs.writeFileSync(path.join(out,'parts.json'),JSON.stringify(list));
