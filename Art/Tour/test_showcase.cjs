// Check the offline comparison without opening a personal browser or profile.
const fs=require('node:fs')
const path=require('node:path')
const vm=require('node:vm')
const assert=require('node:assert/strict')
const built=process.argv[2]||path.resolve(__dirname,'../../Build/Environments-2.9.1.html')
const html=fs.readFileSync(built,'utf8')
const source=html.split('<script>')[1].split('</script>')[0]
const make=()=>({
  children:[],listeners:{},attributes:{},
  style:{setProperty(k,v){this[k]=v}},
  addEventListener(k,f){this.listeners[k]=f},
  setAttribute(k,v){this.attributes[k]=v},
  append(...items){this.children.push(...items)}
})
const nodes=Object.fromEntries([...html.matchAll(/ id="([a-z]+)"/g)].map(([,id])=>[id,make()]))
const document=Object.assign(make(),{documentElement:make(),createElement:make,getElementById(id){assert.ok(nodes[id],id);return nodes[id]}})
const window=make()
const location={hash:'#u02'}
const history={replaceState(_,title,hash){location.hash=hash}}
const ctx={document,window,history,location}
vm.runInNewContext(source+'\nthis.cases=frames',ctx)
const tests=ctx.cases
assert.equal(new Set(tests.map(x=>x.cup)).size,8)
assert.equal(nodes.title.textContent,'Razor Shoals')
assert.equal(nodes.list.children.length,tests.length)
assert.equal(nodes.choose.children.length,tests.length)
const press=(key,shiftKey=false)=>document.listeners.keydown({target:document,key,shiftKey,preventDefault(){}})
for(let i=0;i<tests.length;i++){
 const entry=tests[i]
 assert.equal(entry.paint.length,6)
 assert.ok(entry.rank>=1&&entry.rank<=10)
 assert.ok(entry.before.startsWith('data:image/jpeg;base64,/9j/'))
 assert.ok(entry.after.startsWith('data:image/jpeg;base64,/9j/'))
 nodes.list.children[i].listeners.click()
 assert.equal(nodes.title.textContent,entry.name)
 location.hash='#'+entry.key+'/classic'
 window.listeners.hashchange()
 assert.equal(nodes.title.textContent,entry.classic.name)
 assert.equal(nodes.original.hidden,false)
 nodes.classic.onclick()
 assert.equal(nodes.title.textContent,entry.name)
 assert.equal(nodes.earlier.src,entry.before)
 assert.equal(nodes.later.src,entry.after)
 assert.equal(nodes.desc.textContent,entry.text)
 assert.equal(nodes.atlas.href,'TrackAtlas.html#'+entry.key)
 assert.equal(location.hash,'#'+entry.key)
 assert.equal(nodes.list.children.filter(v=>v.attributes['aria-current']==='true').length,1)
 nodes.split.oninput({target:{value:'68.6'}})
 assert.equal(nodes.picture.style['--clip'],'68.6%')
 nodes.before.onclick()
 assert.equal(nodes.picture.style['--clip'],'100%')
 assert.ok(nodes.right.hidden&&nodes.line.hidden)
 nodes.after.onclick()
 assert.equal(nodes.picture.style['--clip'],'0%')
 assert.ok(nodes.left.hidden&&nodes.line.hidden)
 nodes.both.onclick()
 assert.equal(nodes.picture.style['--clip'],'68.6%')
 const classic=entry.classic
 assert.ok(classic.photo.startsWith('data:image/jpeg;base64,/9j/'))
 assert.equal(nodes.original.src,classic.photo)
 assert.equal(nodes.original.hidden,true)
 assert.ok(classic.distance>0)
 press('c')
 assert.ok(!nodes.original.hidden && nodes.split.hidden && nodes.line.hidden)
 assert.equal(nodes.title.textContent,classic.name)
 assert.equal(nodes.desc.textContent,classic.text)
 assert.equal(nodes.atlas.href,'TrackAtlas.html#classic/'+classic.key)
 assert.equal(nodes.classic.attributes['aria-pressed'],'true')
 assert.ok(nodes.nameplate.textContent.includes(classic.name))
 nodes.classic.onclick()
 assert.equal(nodes.title.textContent,entry.name)
 assert.equal(nodes.picture.style['--clip'],'68.6%')
 assert.ok(nodes.original.hidden&&!nodes.split.hidden)
 assert.equal(nodes.classic.attributes['aria-pressed'],'false')
 nodes.classic.onclick()
 nodes.after.onclick()
 assert.ok(nodes.original.hidden&&!nodes.later.hidden)
 assert.equal(nodes.picture.style['--clip'],'0%')
 nodes.both.onclick()
 press('ArrowRight')
 assert.equal(nodes.picture.style['--clip'],'72.6%')
 press('ArrowLeft',true)
 assert.equal(nodes.picture.style['--clip'],'71.6%')
 press('C')
 press('ArrowDown')
 assert.ok(nodes.original.hidden&&!nodes.split.hidden)
 assert.equal(location.hash,'#'+tests[(i+1)%tests.length].key)
 press('ArrowUp')
 assert.equal(location.hash,'#'+entry.key)
 nodes.prev.onclick()
 assert.equal(location.hash,'#'+tests[(i+tests.length-1)%tests.length].key)
 nodes.next.onclick()
 assert.equal(location.hash,'#'+entry.key)
}
nodes.choose.listeners.change({target:{value:'1'}})
assert.equal(nodes.title.textContent,tests[1].name)
location.hash='#missing'
window.listeners.hashchange()
assert.equal(location.hash,'#'+tests[0].key)
if(process.argv[3]){
 const atlas=fs.readFileSync(process.argv[3],'utf8').replace(/\r\n/g,'\n')
 const first=atlas.indexOf('const data=')
 const last=atlas.indexOf(';\nconst $=id=>')
 assert.ok(first>0&&last>first)
 const book=JSON.parse(atlas.slice(first+'const data='.length,last))
 const seen=new Set()
 let rows=0
 for(const cup of book.cups){
  for(const entry of cup.routes){
   const [file,route]=entry.example[0].split('#')
   const [id,mode]=route.split('/')
   const pair=tests.find(x=>x.key===id)
   assert.equal(file,'Environments-2.9.1.html')
   assert.equal(entry.example[1],pair.name)
   // The archived gallery keeps its release names. Match theme and
   // physical venue by their stable code, colour and ordered slot.
   assert.equal(pair.key[0],cup.code)
   assert.equal('#'+pair.paint,cup.color)
   assert.equal(cup.routes[pair.rank-1].key,pair.key)
   if(tests.find(x=>x.key===entry.key))assert.equal(id,entry.key)
   if(mode){assert.equal(mode,'classic');assert.equal(entry.key,pair.classic.key)}
   location.hash='#'+route
   window.listeners.hashchange()
   assert.equal(nodes.title.textContent,mode?pair.classic.name:pair.name)
   assert.ok(nodes.atlas.href.endsWith(mode?'#classic/'+entry.key:'#'+pair.key))
   seen.add(id);rows++
  }
 }
 assert.equal(seen.size,tests.length)
 assert.equal(rows,80)
 console.log('ATLAS',rows,'course links, all comparison modes verified')
}
console.log('SHOWCASE',tests.length,'matched scenes with classics, 8 cups, 0 failures')
