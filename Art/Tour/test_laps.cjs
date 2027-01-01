// Run the offline lap comparison without starting a browser. Check the rendered
// traces, signal edges, navigation and playback from the file offered to players.
const fs=require('node:fs'),path=require('node:path')
const vm=require('node:vm'),assert=require('node:assert/strict')
const page=fs.readFileSync(process.argv[2]||path.resolve(__dirname,'../../Build/SteeringComparison-3.3.0.html'),'utf8')
const dom={},callbacks={},location={hash:'#s04'}
let tick,frames=0
for(const [,name] of page.matchAll(/\bid="([^"]+)"/g))dom[name]={}
function get(id){
 const elm=dom[id]??={}
 return Object.assign(elm,{setAttribute(k,v){elm[k]=v},getBoundingClientRect(){return {left:75,width:500}},
    setPointerCapture(id){this.id=id},hasPointerCapture(id){return id===this.id}})
}
dom.readings.textContent=page.split('application/json">')[1].split('</script>')[0]
dom.rate.value='1'
const env={atob,document:{getElementById:get,addEventListener(key,fn){callbacks[key]=fn}},
 window:{addEventListener(key,fn){callbacks[key]=fn}},location,
 history:{replaceState(a,b,x){location.hash=x}},
 requestAnimationFrame(fn){tick=fn;return ++frames},cancelAnimationFrame(){tick=null}}
const script=page.split('<script>')[1].split('</script>')[0]
const api=vm.runInNewContext(script+'\n;({book,keys,laps,show,go,unpack,parseHash,openLink,get point(){return point}})',env)
const {book,keys}=api
let checked=0,samples=0
assert.equal(keys.length,41)
assert.equal(book.cars.length,5)
assert.equal(book.classics.length,15)
for(const [era,entries] of Object.entries({now:book.now,old:book.old}))for(const [key,runs] of Object.entries(entries)){
 assert.equal(runs.length,5)
 for(const run of runs){
  const lap=api.unpack(run)
  const [ground,low,hard,brakes,,hits,,time]=lap.stats
  let longest=0,streak=0,air=0,left=0,right=0,calm=0,held=0,stops=0
  for(const s of lap.samples){
   assert.ok(Number.isInteger(s.speed)&&s.speed>=0&&s.speed<750)
   assert.ok(s.gap>=0&&s.gap<=3&&Math.abs(s.steer)<=100)
   if(s.gap){streak=0;air++;continue}
   if(s.brake)stops++
   if(s.steer>0)right++;if(s.steer<0)left++
   if(Math.abs(s.steer)>=35)held++
   if(Math.abs(s.steer)<16){calm++;longest=Math.max(longest,++streak)}
   else streak=0
  }
  assert.ok(Math.abs(lap.samples.length-15*time)<1.02)
  assert.ok(left>0&&right>0)
  assert.equal(ground,lap.samples.length-air)
  assert.equal(calm,low)
  assert.equal(held,hard)
  assert.equal(stops,brakes)
  assert.equal(longest,lap.rest[1])
  assert.ok(lap.samples.slice(lap.rest[0],lap.rest[0]+longest).every(s=>!s.gap&&Math.abs(s.steer)<16))
  checked++;samples+=lap.samples.length
 }
}
assert.equal(checked,485)
function load(key){
 location.hash='#'+key;callbacks.hashchange()
}
for(const k of [...keys,...book.classics]){
 for(let i=0;i<5;i++){
  load(k+'/before/'+i)
  const original=book.classics.includes(k)
  assert.equal(api.laps[1].key,original?book.pairs[k]:k)
  assert.equal(api.laps[0].key,k)
  assert.equal(dom.model.value,String(i))
  assert.ok(dom.atlas.href.endsWith('#'+api.laps[1].key))
  assert.ok(dom.prev.innerHTML.includes(book.names[k]))
  assert.ok(dom.next.innerHTML.includes(book.names[api.laps[1].key]))
  for(const tag of ['next','prev']){
   assert.doesNotMatch(dom[tag].innerHTML,/NaN|undefined|Infinity/)
   const lap=api.laps[tag==='next'?1:0]
   assert.ok(lap.xy.every(([x,y])=>x>=13.99&&y>=14.99&&x<=318.01&&y<=173.01))
   let metres=0
   for(let j=lap.rest[0];j<Math.min(lap.samples.length-1,lap.rest[0]+lap.rest[1]);j++){
    const a=lap.samples[j],b=lap.samples[j+1]
    metres+=Math.sqrt((a.x-b.x)**2+(a.y-b.y)**2+(a.z-b.z)**2)
   }
   assert.ok(dom[tag].innerHTML.includes('· '+Math.round(metres)+' m</small>'))
   dom[tag+'rest'].onclick()
   assert.ok(Math.abs(api.point*lap.samples.length-(lap.rest[0]+lap.rest[1]/2))<.00001)
   assert.ok(lap.samples[Math.floor(api.point*lap.samples.length)].rest)
  }
  for(const q of [-1,0,.25,.5,.75,1,1.5]){
   api.go(q)
   assert.ok(api.point>=0&&api.point<=1)
   for(const name of ['nextpos','prevpos','prevbar','nextbar'])assert.doesNotMatch(dom[name].transform,/NaN|undefined|Infinity/)
  }
 }
}
load('s04/before/0')
assert.equal(dom.against.value,'before')
dom.against.value='sc1';dom.against.onchange()
assert.equal(api.laps[0].key,'sc1')
assert.equal(dom.course.value,'s04')
const before=dom.nextpos.transform
dom.view.onclick()
assert.notEqual(before,dom.nextpos.transform)
dom.nextplot.onpointerdown({button:0,pointerId:10,clientX:200})
assert.equal(api.point,.25)
dom.nextplot.onpointermove({buttons:1,pointerId:10,clientX:450})
assert.equal(api.point,.75)
dom.play.onclick();tick(1000);tick(1070)
assert.ok(api.point>.75)
dom.play.onclick()
assert.equal(tick,null)
dom.scrub.oninput({target:{value:'10000'}})
assert.equal(api.point,1)
dom.play.onclick()
assert.equal(api.point,0)
env.document.hidden=true;callbacks.visibilitychange();assert.equal(tick,null)
dom.scrub.onkeydown({key:'ArrowRight',preventDefault(){}})
assert.ok(api.point>0)
load('____/untrusted/8')
assert.equal(dom.course.value,'s04')
assert.equal(dom.model.value,'0')
console.log('Telemetry:',checked,'different laps,',samples,'samples, 56 course links × 5 cars, keyboard, 3D and playback OK')
