// Player smoke test. Simulate only the DOM controls, validate all media paths on disk.
const fs=require('node:fs')
const path=require('node:path')
const vm=require('node:vm')
const assert=require('node:assert/strict')
const file=path.resolve(__dirname,'../../Build/RaceMusic-3.3.0.html')
const source=fs.readFileSync(file,'utf8')
const script=source.split('<script>')[1].split('</script>')[0]
class Element {
  constructor(){this.children=[];this.value='0'}
  setAttribute(name,val){this[name]=val}
  replaceChildren(...children){this.children=children}
  appendChild(child){this.children.push(child)}
  set textContent(value){this._text=value;this.children=[]}
  get textContent(){return this._text}
  set innerHTML(html){
    this._html=html
    if(!html.includes('class="num"'))return
    this.children=Array.from({length:4},()=>new Element())
    for(const i of [1,2])this.children[i].replaceChildren(new Element(),new Element())
  }
  get innerHTML(){return this._html}
  focus(){}
  pause(){this.paused=true;this.onpause?.()}
  play(){this.paused=false;this.onplay?.();return Promise.resolve()}
  load(){this.currentTime=0;this.readyState=1;this.onloadedmetadata()}
}
const ui={}
for(const [,id] of source.split('<script>')[0].matchAll(/\bid="([^"]+)"/g)){
  assert.ok(!ui[id],id)
  ui[id]=new Element()
}
ui.gain.value='60'
ui.audio.loop=true
const document={
  getElementById:id=>ui[id],createElement:()=>new Element(),
  documentElement:{style:{setProperty(){}}}
}
const listeners={}
const location={hash:'#ss04'}
const context={document,location,requestAnimationFrame:()=>1,cancelAnimationFrame:()=>{},history:{replaceState(s,t,url){location.hash=url}},
   window:{addEventListener(k,v){listeners[k]=v}}}
const page=vm.runInNewContext(script+'\n;({catalog,groups,choose,race,get selected(){return selected}})',context)
assert.equal(page.selected.title,'Caravan Radio')
assert.ok(ui.audio.paused)
assert.equal(ui.tracks.children.length,7)
assert.equal(ui.groups.children.length,9)
assert.equal(ui.audio.volume,.6)
assert.equal(new Set(page.catalog.map(t=>t.code)).size,71)
const seen=new Set()
for(const mode of ['world','cup']){
 ui[mode].onclick()
 let matches=0
 for(let g=0;g<9;g++){
  ui.groups.children[g].onclick()
  assert.equal(ui.groups.children[g]['aria-current'],'true')
  assert.equal(ui.tracks.children.length,g===8?15:7)
  const members=new Set()
  for(let i=0;i<ui.tracks.children.length;i++){
    ui.tracks.children[i].onclick()
    const t=page.selected
    assert.ok(!members.has(t.code))
    members.add(t.code)
    assert.equal(ui.tracks.children[i]['aria-current'],'true')
    assert.equal(location.hash,'#'+t.code)
    assert.ok(ui.open.href.endsWith('#'+(t.code[0]==='h'?'classic/':'')+t.code.slice(1)))
    assert.equal(ui.song.textContent,t.title)
    assert.equal(ui.audio.src,'../Game/assets/audio/cups/'+t.code+'.ogg')
    for(const src of [ui.audio.src,ui.photo.src])assert.ok(fs.statSync(path.join(path.dirname(file),src)).size>20000)
    assert.ok(t.bpm>100&&t.seconds>80&&t.seconds<120)
    assert.equal(t.levels.length,180)
    assert.ok(t.levels.every(n=>n>0&&n<=100))
    assert.ok(!/NaN|undefined/.test(ui.wave.d))
    if(!ui.match.hidden)matches++
    seen.add(t.code)
  }
  assert.equal(members.size,g===8?15:7)
 }
 assert.equal(matches,30)
}
assert.equal(seen.size,71)
ui.entry.value='45'
ui.entry.onchange()
assert.equal(ui.audio.currentTime,45)
ui.entry.value='-1'
ui.seek.oninput({target:{value:'405'}})
const pos=ui.audio.currentTime
ui.next.onclick()
assert.equal(ui.audio.currentTime,pos)
assert.equal(page.selected.code,'hvc2')
ui.outro.onclick()
assert.equal(ui.audio.currentTime,page.selected.seconds-6)
ui.match.children[0].onclick({preventDefault(){}})
assert.equal(page.selected.code,'wvc2')
ui.toggleLoop.onclick()
assert.equal(ui.audio.loop,false)
ui.audio.onended()
assert.notEqual(page.selected.code,'wvc2')
ui.toggle.onclick()
assert.ok(ui.audio.paused)
location.hash='#oo10'
listeners.hashchange()
assert.equal(page.selected.title,'Light Cone')
assert.ok(ui.audio.paused)
// Listen through each family or cup exactly once. Start in the middle to
// verify wrap and restoration of the previous full-length playback mode.
for(const mode of ['world','cup']){
 ui[mode].onclick()
 for(let g=0;g<9;g++){
  ui.groups.children[g].onclick()
  const n=ui.tracks.children.length
  ui.tracks.children[Math.floor(n/2)].onclick()
  const first=page.selected
  const loop=g%2===0
  ui.audio.loop=loop
  ui.entry.value=['0','20','45'][g%3]
  ui.samples.onclick()
  assert.equal(first,page.selected)
  const captured=new Set()
  for(let i=0;i<n;i++){
   const song=page.selected
   assert.equal(ui.audio.paused,false)
   assert.equal(ui.audio.loop,false)
   assert.equal(ui.samples['aria-pressed'],'true')
   assert.equal(ui.toggleLoop.disabled,true)
   assert.equal(ui.audio.volume,0)
   assert.equal(captured.has(song.code),false)
   captured.add(song.code)
   const start=ui.audio.currentTime
   assert.ok(Math.abs(start-Number(ui.entry.value))<5)
   const bar=240/song.bpm
   assert.ok(Math.abs(start/bar/4-Math.round(start/bar/4))<1e-5)
   ui.audio.currentTime=start+4*bar
   ui.audio.ontimeupdate()
   assert.equal(ui.audio.volume,.6)
   ui.toggle.onclick()
   assert.ok(ui.audio.paused)
   ui.audio.ontimeupdate()
   assert.equal(song,page.selected)
   ui.toggle.onclick()
   ui.audio.currentTime=start+8*bar-.05
   ui.audio.ontimeupdate()
   assert.ok(ui.audio.volume<.2)
   assert.equal(song,page.selected)
   ui.audio.currentTime=start+8*bar
   ui.audio.ontimeupdate()
  }
  assert.ok(ui.audio.paused)
  assert.equal(ui.samples['aria-pressed'],'false')
  assert.equal(ui.toggleLoop.disabled,false)
  assert.equal(ui.audio.volume,.6)
  assert.equal(ui.audio.loop,loop)
  assert.equal(captured.size,n)
 }
}
ui.entry.value='-1'
ui.audio.currentTime=page.selected.seconds-1
ui.samples.onclick()
assert.ok(ui.audio.currentTime<page.selected.seconds-8)
ui.outro.onclick()
assert.equal(ui.samples['aria-pressed'],'false')
assert.equal(ui.audio.currentTime,page.selected.seconds-6)
ui.samples.onclick()
ui.samples.onclick()
assert.ok(ui.audio.paused)
assert.equal(ui.audio.volume,.6)
ui.samples.onclick()
ui.seek.oninput({target:{value:'125'}})
assert.equal(ui.audio.currentTime,page.selected.seconds/8)
assert.equal(ui.samples['aria-pressed'],'false')
ui.samples.onclick()
ui.entry.value='45'
ui.entry.onchange()
assert.ok(Math.abs(ui.audio.currentTime-45)<5)
listeners.keydown({key:'Escape',target:{tagName:'BUTTON'}})
assert.equal(ui.samples['aria-pressed'],'false')
assert.ok(ui.audio.paused)
assert.equal(ui.audio.volume,.6)
console.log('18 eight-bar playlists, switching, pause and fades passed.')
if(!page.race){
 assert.equal(typeof ui.mix.onclick,'undefined')
 assert.ok(!process.argv.includes('--require-mixes'),'The optional race excerpts are missing')
 console.log('71 recordings and cover images checked. Optional game mix excerpts not installed.')
 process.exit(0)
}
// The race recordings and their solo counterparts share the same position.
assert.ok(ui.mix&&!ui.sources.hidden)
ui.entry.value='0'
let mixTakes=0
for(const t of page.catalog){
 page.choose(t,false)
 ui.audio.currentTime=12.375
 ui.mix.onclick()
 assert.equal(page.selected.code,t.code)
 assert.equal(ui.audio.paused,true)
 assert.equal(ui.audio.currentTime,8.375)
 assert.equal(ui.mix['aria-pressed'],'true')
 assert.ok(ui.entryLabel.hidden&&!ui.segment.hidden)
 assert.equal(ui.audio.src,'Scenes-3.3.0/In-Race/'+t.code+'.ogg')
 assert.ok(fs.statSync(path.join(path.dirname(file),ui.audio.src)).size>20000)
 assert.ok(t.mix.length===180&&t.mix.every(n=>n>0&&n<=100))
 assert.ok(!/NaN|undefined/.test(ui.wave.d))
 ui.toggle.onclick()
 ui.seek.oninput({target:{value:'500'}})
 assert.equal(ui.audio.currentTime,10)
 ui.outro.onclick()
 assert.equal(ui.audio.currentTime,14)
 ui.solo.onclick()
 assert.ok(!ui.audio.paused)
 assert.equal(ui.audio.currentTime,18)
 assert.equal(ui.audio.src,'../Game/assets/audio/cups/'+t.code+'.ogg')
 assert.equal(ui.solo['aria-pressed'],'true')
 assert.ok(!ui.entryLabel.hidden&&ui.segment.hidden)
 mixTakes++
}
assert.equal(mixTakes,71)
ui.audio.currentTime=50
ui.mix.onclick()
assert.equal(ui.audio.currentTime,0)
for(const mode of ['world','cup']){
 ui[mode].onclick()
 for(let g=0;g<9;g++){
  ui.groups.children[g].onclick()
  ui.samples.onclick()
  const heard=new Set()
  for(let i=0;i<ui.tracks.children.length;i++){
    const song=page.selected
    assert.ok(!heard.has(song.code))
    heard.add(song.code)
    const begin=ui.audio.currentTime
    assert.ok(Math.abs((begin+4)*song.bpm-960)<1e-4)
    assert.ok(!ui.audio.paused&&ui.audio.src.endsWith('/In-Race/'+song.code+'.ogg'))
    ui.audio.currentTime=begin+1920/song.bpm
    assert.ok(ui.audio.currentTime<20)
    ui.audio.ontimeupdate()
  }
  assert.equal(heard.size,ui.tracks.children.length)
  assert.ok(ui.audio.paused)
 }
}
console.log('71 aligned game mixes, position transfer and 18 race playlists passed.')
console.log('71 recordings, two orders, 30 links between editions. Paths, transport and entry modes passed.')
