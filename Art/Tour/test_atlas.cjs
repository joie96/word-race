// Offline logic check. Only the small set of DOM properties needed by
// the atlas is simulated. The game and temporary screenshots are not needed.
const fs = require('node:fs')
const path = require('node:path')
const vm = require('node:vm')
const assert = require('node:assert/strict')
const html = fs.readFileSync(process.argv[2]||path.resolve(__dirname, '../../Build/TrackAtlas.html'), 'utf8')
const staging=process.argv.includes('--preview')
const script = html.split('<script>')[1].split('</script>')[0]
const elements = {}
const document = {
  getElementById(id) {
    return elements[id] ??= {
      style: {setProperty() {}}, querySelector() {return {}}, paused:true, ended:false,
      showModal() {this.open=true},close(){this.open=false},focus(){},scrollIntoView(){},
      setAttribute(k,v) {this[k]=String(v)}, children: [], pause(){this.paused=true},play(){this.paused=false;return Promise.resolve()}
    }
  },
  documentElement: {style: {setProperty() {}}},
  addEventListener() {}
}
let link = '', callback
const env = {
  document,Math,
  location: {hash: '#w05:3'},
  history: {replaceState(_state, _title, url) { link = url }},
  requestAnimationFrame(fn) {callback = fn; return 7},
  cancelAnimationFrame() {callback = null}
}
const atlas = vm.runInNewContext(script + '\n' +
    ';({get path(){return route},tilt,orbit,nextPair,get chosen(){return mask},get distance(){return along*metres},choose,selected,get loc(){return loc},get xy(){return xy},branch,jump,seek,toggle,stop,original,trace,openRace,twin,originals,source,data,reelPosition,reelTime,filmJump,openFilm,screenDistance,iceSpot,scrubIce})', env)
assert.equal(atlas.path.key, 'w05')
assert.equal(atlas.chosen, 3)
atlas.seek(0)
assert.equal(elements.car.opacity,'0')
atlas.seek(.5)
assert.equal(elements.car.opacity,'1')
atlas.seek(1)
assert.equal(elements.car.opacity,'0')
atlas.seek(0)
const schedule=fs.readFileSync(path.resolve(__dirname,'lineup.txt'),'utf8').trim().split(/\r?\n/).filter(x=>x&&x[0]!=='#').map(x=>x.split('|'))
const names=schedule.map(x=>x[1])
assert.equal(new Set(atlas.data.cups.map(c=>c.routes.at(-1).family)).size,8)
for(const cup of atlas.data.cups)assert.equal(new Set(cup.routes.map(r=>r.family)).size,7)
assert.deepEqual(Array.from(atlas.data.cups,c=>c.name),names)
assert.deepEqual(Array.from(atlas.data.cups,c=>c.profile),schedule.map(x=>x[3]))
const gd=fs.readFileSync(path.resolve(__dirname,'../../Game/core/world_tour.gd'),'utf8').replace(/\r/g,'')
const levels=JSON.parse('['+gd.split('const DEMAND := [')[1].split('\n]')[0].trim().slice(0,-1)+']')
assert.deepEqual(Array.from(atlas.originals,r=>r.demand),levels[0])
atlas.data.cups.forEach((cup,i)=>assert.deepEqual(Array.from(cup.routes,r=>r.demand),levels[i+1]))
assert.equal(atlas.data.main,'Highway 35')
const tabs=elements.cups.innerHTML.match(/<button .*?<\/button>/g)
assert.equal(tabs.length,9)
const profiles=['Rookie','Pro','Elite','Wildcard']
assert.deepEqual(Object.keys(atlas.data.badges),profiles)
assert.equal(atlas.data.classicProfile,'Wildcard')
const tags=JSON.parse('['+gd.split('const PROFILES := [')[1].split('\n]')[0].trim().slice(0,-1)+']')
const inks=JSON.parse(gd.split('const COURSE_INKS := ')[1].split('\n')[0])
assert.deepEqual(Array.from(atlas.data.inks),inks)
assert.equal(new Set(inks).size,5)
const displayed=new Set()
for(const [i,name] of [atlas.data.main,...names].entries()){
  const label=i===0?'Wildcard':schedule[i-1][3]
  const badge=atlas.data.badges[label]
  assert.equal(tags[i],label)
  assert.ok(tabs[i].includes('>'+name+'<span class="grade"><svg '),name)
  assert.ok(tabs[i].includes('</svg>'+label+'</span>'),name)
  assert.ok(tabs[i].includes('--ink:#'+badge.ink+'"'),name)
  assert.ok(tabs[i].includes('d="'+badge.path+'"'),name)
  assert.ok(tabs[i].includes('aria-label="'+name+' · '+label+' · '+badge.hint+'"'),name)
  assert.ok(tabs[i].includes('title="'+name+' · '+label+' · '+badge.hint+'"'),name)
  assert.doesNotMatch(tabs[i],/Track difficulty|--level|data-level|class="rating"/)
  displayed.add(badge.path)
}
assert.equal(displayed.size,4)
function drawnLevels(){
  return [...elements.races.innerHTML.matchAll(/<svg class="rating" data-level="([1-5])".*?<\/svg>/g)].map(([image,raw])=>{
    const level=Number(raw)
    assert.ok(image.includes('fill="#'+inks[level-1]+'"'))
    assert.ok(image.includes('viewBox="0 0 '+(12+9*(level-1))+' 16"'))
    const arrows=[...image.matchAll(/<path transform="translate\((\d+) 0\)" d="([^"]+)"/g)]
    assert.deepEqual(arrows.map(m=>[+m[1],m[2]]),Array.from({length:level},(_,i)=>[9*i,atlas.data.chevron]))
    return level
  })
}
assert.deepEqual(Array.from(atlas.data.cups,c=>c.qualifier?.kind||''),['','tracks','','race','trial','race','cup','cup'])
for(const {qualifier} of atlas.data.cups) if(qualifier){
  assert.ok(['tracks','cup','race','trial'].includes(qualifier.kind))
  assert.ok(qualifier.label && !/ or (?!less\.$)/i.test(qualifier.label))
}
assert.doesNotMatch(html,/class="flag"|Also in Classic|aria-label="Classic"/)
let combinations = 0, toggles = 0, events = 0, wheels = 0, cuts = 0
let originalRaces=0,classicLines=0,classicChanges=0
const keys=new Set(),ids=new Set(),mixes=new Set()
function checkMix(code,key) {
  const song=code+key
  if(atlas.data.steering) {
    assert.equal(elements['control-study'].hidden,false)
    assert.equal(elements['control-study'].href,'SteeringComparison-3.3.0.html#'+key)
  }
  assert.ok(!elements.radio.hidden)
  assert.ok(atlas.data.scores[song][1]>100)
  assert.equal(elements.music.src,'../Game/assets/audio/cups/'+song+'.ogg')
  assert.ok(fs.existsSync(path.resolve(__dirname,'../../Build',elements.music.src)))
  assert.ok(elements.musicname.textContent.includes(atlas.data.scores[song][0]))
  assert.equal(elements.musicname.href,'RaceMusic-3.3.0.html#'+song)
  mixes.add(song)
}
const expectedCalendar=schedule.map(x=>x[4].trim().split(/\s+/))
function drawing(key){
  const map=elements.map.innerHTML
  const finish=map.match(/<g id="finish" class="pick" transform="translate\(([-.\d]+) ([-.\d]+)\) rotate\(([^)]+)\)" onclick="jump\(0\)">([\s\S]*?)<\/g>/)
  assert.ok(finish&&map.split('id="finish"').length===2,'one finish on '+key)
  const [x,y,a]=finish.slice(1,4).map(Number)
  assert.ok(x>23&&x<737&&y>23&&y<421&&Number.isFinite(a),'finish clearance '+key)
  const [x1,y1]=atlas.xy(atlas.loc(0)),[x2,y2]=atlas.xy(atlas.loc(9))
  assert.ok(Math.hypot(x1-x,y1-y)<.02 && Math.abs(Math.atan2(y2-y1,x2-x1)*180/Math.PI-a)<.01,'finish angle '+key)
  assert.equal((finish[4].match(/h5v5h-5z/g)||[]).length,8,'checks '+key)
  assert.ok(!map.includes('>START</text>')&&finish[4].includes('Start / Finish'))

  const base=atlas.source.find(r=>r.key===key)
  if(base?.example){
    const [url,name]=base.example
    assert.ok(!elements.example.hidden)
    assert.equal(elements.example.href,url)
    assert.ok(elements.example.textContent.includes(name))
    const [id,mode]=url.split('#')[1].split('/')
    const target=atlas.source.find(r=>r.key===id)
    assert.equal(target.name,name)
    assert.equal(Math.floor(atlas.source.indexOf(target)/7),Math.floor(atlas.source.indexOf(base)/7))
    if(mode){assert.ok(base.classic);assert.equal(mode,'classic')}
  }
  for(const id of ['map','profile','notes','metrics','branches','wheels','rank','races','sources','cups']){
    assert.doesNotMatch(id==="sources"?elements[id].textContent:elements[id].innerHTML,/NaN|undefined|Infinity|Nr\. 0 /,id+' '+key)
  }
}
function checkNetwork(cup,race,base,header){
  const g=base.graph,all=new Set(),used=new Set()
  const classicSlot=atlas.originals.indexOf(atlas.source[cup*7+race])
  if(base.classic){
    originalRaces++
    assert.equal(base.id,[1,2,3,0,4,5,6,7,8,9,10,11,12,13,14][classicSlot])
    assert.ok(base.id>=0&&base.id<15)
  }else{
    assert.equal(classicSlot,-1)
    events+=base.e.length
    wheels+=g.switches.length
    cuts+=g.roads.filter(x=>x.saving).length
    for(const [,a,b,tag] of [...g.across,...g.roads.flatMap(x=>x.spots||[])])sightTotals[tag]=(sightTotals[tag]||0)+1
  }
  for(let rank=0;rank<g.ways;rank++){
    const r=rank?atlas.original(base,rank):base
    const signature=r.path.join(',')
    assert.ok(!all.has(signature),'duplicate path '+signature)
    all.add(signature)
    if(base.classic)classicLines++;else combinations++
    checkSights(r,header,rank)
    assert.equal(r.path[0],g.start)
    assert.equal(r.path.at(-1),g.end)
    assert.equal(r.path.length,new Set(r.path).size)
    const length=r.path.reduce((m,j)=>m+g.roads[j].m,0)
    assert.ok(Math.abs(length-r.m)<.001,base.key)
    assert.equal(r.p.length,Math.ceil(Math.round(length)/9)+1)
    assert.ok(r.p[0].every((v,k)=>Math.abs(v-r.p.at(-1)[k])<.12),'start/finish '+base.key)
    assert.ok(r.p.every(p=>p.every(Number.isFinite)))
    let last=-1
    for(const [kind,a,b] of r.e){
      assert.ok(last<=a+.001&&a<b&&b<=length+.001,base.key+' '+rank+' '+kind+' '+last+' '+a+' '+b)
      last=b
    }
    assert.equal(r.alt.length,r.actions.length)
    assert.equal(r.actions.length,r.choices.length)
    for(const [at,i,seconds,x,text] of r.wheels){
      assert.ok(at>=0&&at<=length&&i>=-1&&i<r.e.length&&seconds>0&&Number.isFinite(x))
      assert.ok(text.includes(seconds+' s')&&!text.includes('No. 0 '))
    }
    for(const [n,a] of r.actions.entries()){
      assert.ok(a.dest!==rank&&a.dest>=0&&a.dest<g.ways)
      const next=atlas.trace(g,a.dest)
      const at=r.path.indexOf(a.from)
      assert.ok(at>=0)
      for(let j=0;j<=at;j++)assert.equal(next[j],r.path[j])
      assert.equal(next[at+1],a.to)
      assert.ok(Math.abs(r.e[r.choices[n]][1]-a.at)<.001)
      assert.ok(r.alt[n].length>=2)
      used.add(a.from+':'+a.to)
      if(base.classic)classicChanges++;else toggles++
    }
  }
  assert.equal(all.size,g.ways)
  assert.equal(used.size,g.roads.reduce((v,r)=>v+(r.to.length>1?r.to.length:0),0))
  for(const rank of new Set([0,Math.floor(g.ways/2),g.ways-1])){
    atlas.choose(cup,race,rank)
    assert.equal(link,'#'+base.key+(rank?':'+rank:''))
    drawing(base.key)
    const r=atlas.path
    checkUI(r)
    assert.equal(elements['ice-guide'].hidden,r.iceBands.length===0)
    if(r.iceBands.length){
      assert.ok(elements.spots.innerHTML.includes('iceSpot('))
      for(const [i,{m,plan}] of r.iceBands.entries()){
        atlas.iceSpot(m)
        assert.ok(elements['ice-guide'].open)
        assert.doesNotMatch(elements.icy.innerHTML,/NaN|undefined|Infinity/)
        assert.ok(elements.icy.innerHTML.includes('scrubIce(event,'+i+')'))
        atlas.scrubIce({detail:1,clientX:440,currentTarget:{getBoundingClientRect:()=>({left:140,width:400})}},i)
        assert.ok(Math.abs(atlas.distance-m-.75*(plan.b-plan.a))<.001)
      }
      elements['ice-guide'].open=false
      elements['ice-guide'].ontoggle()
      atlas.seek(0)
    }
    if(base.classic){
    const profile=elements.profile.innerHTML, map=elements.map.innerHTML
    atlas.seek(.43)
    atlas.twin(8,classicSlot)
    assert.equal(atlas.path.key,base.key)
    assert.equal(atlas.distance,.43*r.m)
    assert.equal(atlas.chosen,rank)
    assert.equal(link,'#classic/'+base.key+(rank?':'+rank:''))
    assert.equal(elements.profile.innerHTML,profile)
    assert.equal((elements.races.innerHTML.match(/<button /g)||[]).length,15)
    assert.deepEqual(drawnLevels(),levels[0])
    assert.equal(elements.map.innerHTML.replaceAll('var(--jump)','jump'),map.replaceAll('var(--jump)','jump'))
    atlas.openRace(link)
    assert.equal(atlas.path.key,base.key)
    assert.equal(atlas.chosen,rank)
    atlas.twin(cup,race)
    }
    for(const [n,a] of r.actions.entries()){
      atlas.branch(n)
      assert.equal(atlas.chosen,a.dest)
      assert.ok(Math.abs(atlas.distance-a.at)<.01)
      drawing(base.key)
      atlas.choose(cup,race,rank)
    }
  }
}
const sightTotals={},icySections=new Set()
function checkSights(r,header,mask){
  const roads=header.links
  const path=Array.from(r.path)
  // The driving view refers to an actual edge and a race station. Check
  // its distance independently for every path which contains that edge.
  for(const image of r.views||[]){
    assert.equal(image.at[mask]!==undefined,path.includes(image.edge))
    if(!path.includes(image.edge))continue
    const road=roads[image.edge]
    const before=path.slice(0,path.indexOf(image.edge)).reduce((d,i)=>d+roads[i].length,0)
    const here=before+(image.metres-road.begin)*road.length/(road.end-road.begin)
    assert.ok(Math.abs(image.at[mask]-here)<.001,r.key+' camera station')
  }
  let station=0,ice=0
  for(const id of path){
    const road=roads[id]
    for(const [edge,begin,end,row] of header.tour?.frost?.links||[]){
      if(edge!==id)continue
      const match = r.sights.find(([name,a])=>name==='Ice patches'&&Math.abs(a-station-begin)<.02)
      assert.ok(match && Math.abs(match[2]-station-end)<.02)
      const view=r.iceBands.find(b=>b.plan.edge===edge)
      assert.ok(view && Math.abs(view.m-match[1])<.001)
      if(!icySections.has(r.key+'/'+id)){
        const {cuts,half,line,a,b}=view.plan
        assert.equal(a,begin);assert.equal(b,end)
        assert.equal(cuts.length,(end-begin)*2)
        assert.equal(half.length,line.length)
        assert.ok(line.every((x,k)=>Math.abs(x)<half[k]-10&&half[k]<132))
        const f=header.tour.frost
        const grid=require('node:zlib').inflateSync(Buffer.from(f.deflate,'base64'))
        assert.equal(grid.length,f.height*f.width)
        // Do not reconstruct the shapes from design splines. The in-game
        // packed field is authoritative, down to isolated slivers of water.
        let full=0, interrupted=0, crossings=0, lastFull=false
        for(let i=0;i<cuts.length;i++){
          const start=(row+Math.floor((i+.5)*f.rate/2))*f.width
          const edges=[]
          let wet=false
          for(let col=0;col<=f.width;col++){
            const inside=col<f.width&&grid[start+col]>=128
            if(inside!==wet)edges.push(col-f.width/2)
            wet=inside
          }
          assert.deepEqual(Array.from(cuts[i]),edges)
          const u=(i+.5)/cuts.length*(line.length-1)
          const k=Math.floor(u),x=Math.round(line[k]+(u-k)*(line[k+1]-line[k]))
          const centre=start+f.width/2
          const reach=Math.ceil(half[k]+(u-k)*(half[k+1]-half[k]))
          const joined=grid.subarray(centre-reach,centre+reach).every(v=>v>=153)
          if(joined){
            if(!lastFull)crossings++
            full+=.5
          }
          lastFull=joined
          if(grid.subarray(centre+x-11,centre+x+12).some(v=>v>102)) interrupted+=.5
        }
        const floods=['e06/4','e06/6','e07/9','e07/23','e10/4','e10/12','e10/19']
        if(floods.includes(r.key+'/'+id)){
          assert.equal(crossings,1)
          assert.ok(full>=10&&full<=23&&interrupted>=full&&interrupted<46)
        }else assert.equal(interrupted,0)
        assert.ok(Math.abs(full-view.plan.full)<1.1,'actual crossing length '+r.key+'/'+id)
      }
      icySections.add(r.key+'/'+id)
      ice++
    }
    const row=r.graph.roads[id]
    assert.equal(row.a,road.begin);assert.equal(row.b,road.end)
    assert.ok(row.m>0&&row.m===road.length)
    if(row.water){
      let [below,cuts]=row.water
      for(const [k,to] of [...cuts,road.length].entries()){
        const from=k?cuts[k-1]:0
        if(to-from>.01){
          const m=station+(from+to)/2
          assert.equal(r.wet.some(([a,b])=>m>=a&&m<=b),below,r.key+' water '+m)
        }
        below=!below
      }
    }
    station+=road.length
  }
  assert.ok(Math.abs(station-r.m)<.02 && r.m>1850 && r.m<11000,r.key+' total '+r.m)
  assert.equal(ice,r.iceBands.length)
  assert.equal(ice,r.sights.filter(s=>s[3]==='ice').length)
  assert.equal(r.path.filter(i=>r.graph.roads[i].half).length,r.sights.filter(s=>s[3]==='lip').length)
  if(!r.classic){
    assert.equal(r.places.filter(p=>!p[2]).length,4)
    for(const [k,[name,at]] of r.places.entries()){
      assert.ok(at>=0&&at<r.m&&name.length>3&&(k===0||at>=r.places[k-1][1]))
    }
    assert.equal(r.sights.filter(s=>s[3]==='wild').length,(r.key.startsWith('u')||['j03','j09','j10'].includes(r.key))?1:0)
  }
  let last=-1
  for(const [name,a,b,tag] of r.sights){
    if(tag==='chain'){
      assert.ok(b-a<150)
      assert.ok(r.e.some(([kind,start])=>Math.abs(start-b)<.002&&kind===(name.startsWith('Straight')?'h':'b')))
    }
    assert.ok(a>=last && a<b && b<=r.m+.001,r.key+' '+name+' '+a+' '+b)
    last=a
  }
}
function checkUI(r){
  assert.ok(elements.metrics.innerHTML.includes((r.m/1000).toFixed(2)+' km'),r.key+' selected path length '+r.m)
  if(!r.classic)assert.equal(elements.nearby.hidden,false)
  for(const [name,at] of r.places)assert.ok(elements.places.innerHTML.includes(name) && elements.places.innerHTML.includes('jump('+at+')'))
  for(const [name,a,,tag] of r.sights){
    const handler=tag==='ice'?'iceSpot':'jump'
    assert.ok(elements.spots.innerHTML.includes(name) && elements.spots.innerHTML.includes(handler+'('+a+')'))
    atlas.jump(a)
    assert.ok(Math.abs(atlas.distance-a)<.02)
    assert.ok(r.sights.some(([label,begin,end])=>label===elements['active-spot'].textContent && begin<=a+.01 && end>=a-.01))
  }
  if(r.wet.length&&r.wet[0][0]>0)assert.ok(elements.profile.innerHTML.includes('Sea level'))
  atlas.seek(2)
  assert.equal(atlas.distance, r.m)
  atlas.toggle()
  assert.equal(atlas.distance, 0)
  callback(1)
  callback(51)
  assert.ok(Math.abs(atlas.distance - 8) < .001)
  atlas.stop()
  assert.equal(callback, null)
  elements.home.onclick()
  assert.equal(atlas.distance, 0)
}
for (let cup = 0; cup < 8; cup++) {
  for (let race = 0; race < 7; race++) {
    atlas.choose(cup, race)
    const base = atlas.path
    assert.equal(base.rank, race + 1)
    checkMix(base.family,base.key)
    const id = base.id
    assert.doesNotMatch(elements.races.innerHTML+elements.rank.innerHTML,/class="goto"|class="flag"|Classic/i)
    assert.equal(elements.sources.textContent.startsWith('Unlock cup'),![0,2].includes(cup))
    assert.equal(base.key,expectedCalendar[cup][race])
    assert.ok(!keys.has(base.key)&&!ids.has(id))
    keys.add(base.key); ids.add(id)
    const binary=fs.readFileSync(path.resolve(__dirname,'../../Game/assets/roads/'+base.key+'.road'))
    const header=JSON.parse(binary.subarray(8,8+binary.readUInt32LE(4)).toString())
    assert.equal(header.name,base.name)
    assert.ok(Math.abs(header.length-base.m)<.001)
    assert.equal((elements.races.innerHTML.match(/<button /g)||[]).length,7)
    assert.deepEqual(drawnLevels(),levels[cup+1])
    assert.ok(elements.races.innerHTML.includes('aria-label="Race '+(race+1)+' · '+base.name+' · Track difficulty '+base.demand+' of 5'))
    drawing(base.key)
    if(!base.classic){
      assert.ok(base.rooms.length>=1&&base.bridges.length,base.key+' main route')
      assert.equal(base.rooms.length,base.places.filter(p=>p[2]==='room').length)
      for(const row of base.rooms)assert.ok(row.a>=0&&row.a<row.b&&row.b<=base.m+.02)
      atlas.tilt(true)
      assert.equal(elements['deck-list'].hidden,false)
      const before=elements.map.innerHTML
      atlas.orbit(30)
      assert.notEqual(elements.map.innerHTML,before)
      assert.doesNotMatch(elements.map.innerHTML,/NaN|undefined|Infinity/)
      for(let index=0;index<base.bridges.length;index++){
        const pair=base.bridges[index]
        assert.ok(elements['deck-list'].innerHTML.includes('jump('+pair.over+')'))
        assert.ok(elements['deck-list'].innerHTML.includes('jump('+pair.under+')'))
        assert.ok(pair.head>=18&&Math.abs(pair.over-pair.under)>50)
        const [x,y,z]=atlas.loc(pair.over),[u,v,w]=atlas.loc(pair.under)
        assert.ok(Math.hypot(x-u,z-w)<3.1&&Math.abs(y-v-pair.head)<2.1,base.key+' vertical pair')
        atlas.jump(pair.over)
        assert.equal(elements.upper['aria-current'],'true')
        assert.equal(link,'#'+base.key+':0:3d:'+(index+1)+':upper')
        atlas.jump(pair.under)
        assert.equal(elements.lower['aria-current'],'true')
        const bookmark='#'+base.key+':0:3d:'+(index+1)+':lower'
        assert.equal(link,bookmark)
        atlas.openRace(bookmark)
        assert.equal(elements.lower['aria-current'],'true')
        assert.ok(Math.abs(atlas.distance-pair.under)<.001)
        assert.equal(link,bookmark)
        atlas.nextPair(1)
      }
      atlas.orbit(-30)
      atlas.tilt(false)
      assert.equal(elements['deck-list'].hidden,true)
    }
    checkNetwork(cup,race,base,header)
    if(staging)continue
    // The branch walk ends on its last alternative. The menu card
    // always reports the main road, so return to it before comparing.
    atlas.choose(cup,race)
    assert.equal(atlas.chosen,0)
    assert.equal(atlas.path.m,base.m)
    const card = path.resolve(__dirname, '../../Game/assets/Tracks/guides/' + id + '.tres')
    assert.ok(fs.existsSync(card),card)
    {
      const expected = Number(fs.readFileSync(card, 'utf8').match(/^length_m = ([0-9.]+)/m)[1])
      assert.ok(Math.abs(base.m - expected) < .001, 'in-game length ' + base.key)
      assert.ok(elements.metrics.innerHTML.includes((expected/1000).toFixed(2) + ' km'),base.key+' card length '+expected)
    }
    assert.ok(base.photo.startsWith('data:image/jpeg;base64,/9j/'))
    assert.ok(base.p.length > 200 && base.m > 2000)
  }
}
let diagramLinks=0
for(const entry of atlas.source){
 for(const [i,pool] of (entry.graph?.pools||[]).entries()){
   // Starting from the main road, even a shortcut-only section must
   // switch to a real lap and keep that lap when the URL is reopened.
   atlas.openRace('#'+entry.key+':0:eis:'+(i+1)+':64')
   const section=atlas.path.iceBands.find(v=>v.plan===pool)
   assert.ok(section&&elements['ice-guide'].open&&!elements['ice-guide'].hidden)
   const d=section.m+.64*(pool.b-pool.a), addr=link
   assert.equal(addr,'#'+entry.key+':'+atlas.chosen+':eis:'+(i+1)+':64')
   assert.ok(Math.abs(atlas.distance-d)<.01)
   atlas.openRace(addr)
   assert.ok(Math.abs(atlas.distance-d)<.01)
   assert.doesNotMatch(elements.icy.innerHTML,/NaN|undefined|Infinity/)
   elements['ice-guide'].open=false
   elements['ice-guide'].ontoggle()
   diagramLinks++
 }
}
assert.equal(diagramLinks,12)
console.log(diagramLinks+' selectable ice diagrams checked against the tyre contact grids')
if(atlas.source.some(r=>r.views)){
  const shots=new Set()
  let changes=0,locations=0
  for(const [index,base] of atlas.source.entries()){
    if(!base.views)continue
    for(const [photo,view] of base.views.entries()){
      assert.match(view.src,/^Scenes-3\.3\.0\/[A-Za-z0-9-]+\.jpg$/)
      assert.ok(!shots.has(view.src))
      shots.add(view.src)
      const image=fs.readFileSync(path.resolve(path.dirname(process.argv[2]||path.resolve(__dirname,'../../Build/TrackAtlas.html')),view.src))
      assert.ok(image.length>45000 && image.readUInt16BE()===0xffd8)
      const total=base.graph.ways
      const absent=Array.from({length:total},(_,k)=>k).find(k=>view.at[k]===undefined)??0
      for(const plan of new Set([0,total-1,Math.floor(total/2),absent,Number(Object.keys(view.at)[0])])){
        atlas.choose(Math.floor(index/7),index%7,plan)
        elements.photo.onclick()
        assert.ok(elements.zoom.open && !elements.strip.hidden)
        assert.equal(elements.full.src,base.photo)
        assert.ok(elements.actual.hidden)
        elements.prev.onclick()
        assert.equal(elements.full.src,base.views.at(-1).src)
        elements.next.onclick()
        elements.locate.onclick()
        for(let i=0;i<photo;i++)elements.next.onclick()
        assert.equal(elements.full.src,view.src)
        assert.equal(elements.shotlabel.textContent,view.title)
        assert.ok(!elements.actual.hidden)
        const {lens,actual,full}=elements
        Object.assign(lens,{clientWidth:960,clientHeight:540,scrollWidth:3840,scrollHeight:2160})
        full.getBoundingClientRect=()=>({left:60,top:25,width:960,height:540})
        full.setPointerCapture=id=>{full.capture=id}
        actual.onclick()
        assert.equal(actual['aria-pressed'],'true')
        assert.deepEqual([lens.scrollLeft,lens.scrollTop],[1440,810])
        full.onpointerdown({pointerId:6,button:0,clientX:240,clientY:180})
        full.onpointermove({pointerId:6,clientX:160,clientY:200})
        assert.equal(full.capture,6)
        assert.deepEqual([lens.scrollLeft,lens.scrollTop],[1520,790])
        full.onpointerup()
        full.onclick({clientX:160,clientY:200})
        assert.equal(actual.textContent,'Fit')
        full.ontouchstart({touches:[{clientX:300,clientY:280}]})
        full.ontouchend({changedTouches:[{clientX:150,clientY:280}]})
        assert.equal(full.src,view.src)
        actual.onclick()
        assert.deepEqual([lens.scrollLeft,lens.scrollTop],[0,0])
        full.onpointerdown({pointerType:'touch'})
        full.onclick({clientX:780,clientY:160})
        assert.deepEqual([lens.scrollLeft,lens.scrollTop],[2400,270])
        elements.next.onclick()
        assert.equal(actual['aria-pressed'],'false')
        elements.prev.onclick()
        assert.equal(full.src,view.src)
        elements.locate.onclick()
        assert.ok(!elements.zoom.open)
        assert.ok(Math.abs(atlas.distance-view.at[atlas.chosen])<.001)
        if(view.at[plan]!==undefined)assert.equal(atlas.chosen,plan)
        else{
          const path=atlas.trace(base.graph,plan)
          const line=new Map(path.slice(0,-1).map((j,i)=>[j,path[i+1]]))
          const penalty=n=>atlas.trace(base.graph,n).reduce((sum,j,i,p)=>sum+(line.has(j)&&line.get(j)!==p[i+1]?1:0),0)
          assert.equal(penalty(atlas.chosen),Math.min(...Object.keys(view.at).map(penalty)))
          changes++
        }
        locations++
      }
    }
  }
  let pairs=0,comparisons=0
  for(const base of atlas.source){
    if(!base.views)continue
    for(const [i,view] of base.views.entries()){
      const uri='#'+base.key+':0:photo:'+(i+1)
      atlas.openRace(uri)
      assert.ok(elements.zoom.open)
      assert.equal(link,uri)
      assert.equal(elements.full.src,view.src)
      elements.zoom.oncancel({preventDefault(){}})
      assert.equal(link,'#'+base.key)
      assert.ok(!elements.zoom.open)
    }
    if(base.classic){
      assert.ok(elements.sides.hidden)
      continue
    }
    const {pair,fork}=base.landmarks
    assert.ok(pair.length===2 && pair[0].shot!==pair[1].shot)
    pairs++
    if(fork!==undefined)comparisons++
    const start=base.graph.ways-1
    atlas.openRace('#'+base.key+':'+start+':photo:'+pair[0].shot)
    for(const i of [1,0,1]){
      const {shot,name}=pair[i],view=base.views[shot-1]
      const btn=elements[i?'second-shot':'first-shot']
      if(i)btn.onclick()
      else elements.zoom.onkeydown({key:'1',stopPropagation(){},preventDefault(){}})
      assert.equal(elements.full.src,view.src)
      assert.equal(btn['aria-pressed'],'true')
      assert.ok(btn.textContent.includes(name)&&!elements.sides.hidden)
      assert.equal(atlas.chosen,start)
      assert.equal(link,'#'+base.key+':'+start+':photo:'+shot)
      if(fork!==undefined){
        assert.ok(elements.branches.innerHTML.includes(name))
        const arm=base.graph.roads[fork].to[i]
        for(const n of Object.keys(view.at)){
          const path=atlas.trace(base.graph,Number(n))
          assert.equal(path[path.indexOf(fork)+1],arm)
        }
      }
    }
    elements.locate.onclick()
    const where=base.views[pair[1].shot-1]
    assert.ok(!elements.zoom.open&&Math.abs(atlas.distance-where.at[atlas.chosen])<.001)
  }
  assert.equal(pairs,41)
  assert.equal(comparisons,8)
  console.log(pairs,'photo pairs with',comparisons,'left and right route comparisons')
  assert.equal(shots.size,fs.readFileSync(path.resolve(__dirname,'views.txt'),'utf8').trim().split(/\r?\n/).filter(x=>x[0]!=='#'&&x&&keys.has(x.split('|')[0])).length)
  assert.ok(changes>0)
  console.log('Driver photos',shots.size,'locations checked',locations,'branch corrections',changes)
}
console.log('Variants',combinations,cuts)
console.log('Route highlights',sightTotals,icySections.size,'frozen sections including shortcuts')
assert.deepEqual(sightTotals,{narrows:61,lip:56,cliff:23,spiral:21,view:16,well:2,dive:5,mirror:25,loop:20,wild:8,inverted:4,ice:12,lift:5,junction:54,sideways:5})
assert.equal(icySections.size,12)
assert.deepEqual([combinations,cuts],[11442,95])
assert.deepEqual([originalRaces,classicLines,keys.size,ids.size],[15,3953,56,56])
for(const [old,key] of Object.entries(atlas.data.replacements)){
  atlas.openRace('#'+old+':4')
  assert.equal(atlas.path.key,key)
  assert.equal(atlas.chosen,0)
}
for(const fragment of ['#u10','#classic/sc2:16','#w05:3','#vj1:659']){
  atlas.openRace(fragment)
  assert.equal(link,fragment)
}
// The steering comparison should open ten highlighted points plus a real
// classic and a new track at the documented station for all 51 features.
// Also verify the selected road and position of the slowest measured
// 300 m on each circuit. Its route can include a different landing deck.
for(const name of ['DrivingStudy','TestDrives','TestBuild','Shortcuts']){
 const version=['TestBuild','Shortcuts'].includes(name)?'3.4.3':'3.3.0'
 const report=path.resolve(__dirname,'../../Build/'+name+'-'+version+'.md')
 if(!fs.existsSync(report))continue
 const points=[...fs.readFileSync(report,'utf8').matchAll(/TrackAtlas\.html#(classic\/)?([a-z0-9]+):(\d+):m:(\d+)/g)]
 if(name==='DrivingStudy'){
  assert.equal(points.length,112)
  assert.equal(points.filter(p=>p[1]).length,51)
  assert.equal(new Set(points.slice(10).map(p=>p[2])).size,56)
 }else if(name==='Shortcuts'){
  // One lip per measured shortcut and one pickup for each locked lip.
  assert.equal(points.length,77+68)
  assert.equal(points.filter(p=>p[1]).length,21*2)
 }else if(name==='TestBuild'){
  // One location per loop set, vertical turn and half-width lip.
  assert.equal(points.length,136)
  assert.equal(points.filter(p=>p[1]).length,39)
  for(const [,key,mask,no] of fs.readFileSync(report,'utf8').matchAll(/TrackAtlas\.html#([a-z0-9]+):(\d+):film:(\d+)/g)){
   if(atlas.data.films?.[key]) assert.equal(atlas.data.films[key][+no-1].mask,+mask)
  }
 }else{
  assert.equal(new Set(points.map(p=>p[2])).size,56)
 }
 for(const [,classic,key,rank,metre] of points){
  const href='#'+(classic||'')+key+':'+rank+':m:'+metre
  atlas.openRace(href)
  assert.equal(atlas.path.key,key)
  assert.equal(atlas.chosen,+rank)
  assert.equal(link,href)
  assert.ok(Math.abs(atlas.distance-Number(metre))<.01)
 }
 console.log(points.length,'station links checked in',name)
}
for (let i=0;i<15;i++) {
  atlas.choose(8,i)
  checkMix('h',atlas.path.key)
}
assert.equal(mixes.size,71)
atlas.choose(0,3)
elements.music.duration=97.3
elements.loop.onclick()
assert.equal(elements.music.currentTime,91.3)
assert.equal(elements.music.paused,false)
atlas.branch(0)
assert.equal(elements.music.paused,false)
atlas.choose(0,4)
assert.equal(elements.music.paused,true)
if(atlas.data.films&&Object.keys(atlas.data.films).length){
 const video=elements.drive,film=elements.film
 let n=0,poses=0
 for(const [key,items] of Object.entries(atlas.data.films)){
  items.forEach((take,i)=>{
   const href='#'+key+':'+take.mask+':film:'+(i+1)
   atlas.openRace(href)
   assert.ok(film.open && !elements['play-drive'].hidden)
   assert.equal(link,href)
   assert.ok(video.src.endsWith(take.file))
   assert.ok(atlas.path.path.join(',').includes(take.route.join(',')))
   if(!staging)assert.ok(fs.statSync(path.join(path.dirname(process.argv[2]||path.resolve(__dirname,'../../Build/TrackAtlas.html')),video.src)).size>50000)
   assert.equal(take.metres.length,Math.ceil((take.frames-1)/6)+1)
   assert.ok(take.metres.every((d,i)=>!i||take.metres[i-1]<d))
   for(let f=0;f<take.frames;f++){
    const m=atlas.reelPosition(take,f/60)
    const t=atlas.reelTime(take,m)
    assert.ok(Math.abs(t-f/60)<.00001)
    poses++
   }
   for(let j=0;j<take.stops.length;j++){
    atlas.filmJump(j)
    assert.ok(video.currentTime>=0 && video.currentTime<take.frames/60)
   }
   const at=atlas.screenDistance()
   elements['to-map'].onclick()
   assert.ok(!film.open&&Math.abs(atlas.distance-at)<.02)
   assert.equal(atlas.chosen,take.mask)
   n++
  })
 }
 if(atlas.data.films.w05){
  const [first,second]=atlas.data.films.w05
  assert.ok(first.route.includes(6)&&first.route.includes(23))
  assert.ok(second.route.includes(5)&&second.route.includes(22))
  assert.ok(!second.route.includes(6)&&!second.route.includes(23))
 }
 if(atlas.data.films.e07){
  const [frost,clear]=atlas.data.films.e07
  for(const sample of [frost,clear]){
   assert.equal(sample.lane.length,sample.frames)
   assert.ok(sample.lane.every(x=>Number.isFinite(x)&&Math.abs(x)<11))
   assert.equal(sample.ice.length,sample.frames)
   assert.ok(sample.ice.every(([e,a])=>e>=0&&e<=100&&a>=0&&a<20))
  }
  assert.equal(Math.max(...frost.ice.map(x=>x[0])),100)
  // Both drivers must slide at the last pool. Only the centre line
  // hits the earlier patches. Verify the comparison at both stations.
  const icyFrames = run => run.ice.filter(([e])=>e>=50).length
  assert.ok(icyFrames(clear)>20 && icyFrames(clear)<60)
  assert.ok(icyFrames(frost)>3*icyFrames(clear))
  const peakSlip = run => Math.max(...run.ice.map(x=>x[1]))
  assert.ok(peakSlip(frost)>15 && peakSlip(clear)>10)
  assert.ok(clear.ice.slice(0,8*60).every(([e,a])=>!e&&a<6))
  atlas.openRace('#e07:0:film:1')
  assert.ok(!elements['film-guide'].hidden && elements['ice-reel'].innerHTML.includes('ice-car'))
  assert.doesNotMatch(elements['ice-reel'].innerHTML,/NaN|undefined|Infinity/)
  elements['reel-strip'].onclick({detail:0})
  assert.equal(elements['ice-car'].visibility,'visible')
  assert.ok(Math.abs(Number(elements['ice-car'].cx)-360)<.001)
  video.currentTime=5.2
  video.ontimeupdate()
  const at=atlas.reelPosition(frost,video.currentTime)
  assert.ok(!elements['ice-data'].hidden && elements['ice-data'].textContent.includes('100 %'))
  video.pause()
  atlas.openFilm(1)
  video.onloadedmetadata()
  assert.ok(video.paused && Math.abs(atlas.reelPosition(clear,video.currentTime)-at)<.0001)
  assert.ok(elements['ice-data'].textContent.includes(' 0 %'))
  video.currentTime=9.36
  video.ontimeupdate()
  assert.ok(elements['ice-data'].textContent.includes('100 %'))
 }
 const [dry,wet]=atlas.data.films.u06
  atlas.openRace('#u06:'+dry.mask+':film:1')
 assert.ok(elements['film-guide'].hidden)
 assert.ok(elements['ice-data'].hidden)
 video.currentTime=12.58
 video.play()
 const p=atlas.reelPosition(dry,video.currentTime)
 atlas.openFilm(1)
 video.onloadedmetadata()
 assert.equal(video.paused,false)
 assert.ok(Math.abs(atlas.reelPosition(wet,video.currentTime)-p)<.0001)
 video.pause()
 atlas.openFilm(0)
 video.onloadedmetadata()
 assert.ok(video.paused && Math.abs(video.currentTime-12.58)<.0001)
 for(const [key,items] of Object.entries(atlas.data.films)){
  elements.films.value=key
  elements.films.onchange()
  video.onloadedmetadata()
  assert.ok(film.open && video.src.endsWith(items[0].file))
  assert.equal(video.currentTime,0)
  assert.ok(video.paused)
  assert.equal(link,'#'+key+':'+items[0].mask+':film:1')
  assert.ok(elements.races.innerHTML.includes('film-mark'))
 }
 video.play()
 elements.films.value='s04'
 elements.films.onchange()
 video.onloadedmetadata()
 assert.ok(film.open && !video.paused && video.currentTime===0)
 assert.ok(video.src.endsWith('Nile-Skyline.mp4'))
 video.pause()
 video.ended=true
 elements.films.value='j04'
 elements.films.onchange()
 video.onloadedmetadata()
 assert.ok(film.open && !video.paused && video.currentTime===0)
 video.ended=false
 atlas.openRace('#w06')
 assert.ok(!film.open && elements['play-drive'].hidden)
 console.log(n,'movies,',poses,'frame positions and branch synchronization')
}
console.log('71 race arrangements and continuous branch playback')
console.log('Classics' ,{originalRaces,classicLines,classicChanges})
console.log(elements.status.textContent, {events, combinations, toggles, wheels, cuts})
