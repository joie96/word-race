// Unit tests for the comparison state machine. Synthetic pairs only.
// terrain_review.py separately verifies the files and original image sizes.
const fs=require('node:fs')
const path=require('node:path')
const vm=require('node:vm')
const check=require('node:assert/strict')
const template=fs.readFileSync(path.join(__dirname,'terrain_review.html.in'),'utf8')
const script=template.split('<script>')[1].split('</script>')[0]
const ui={},events={}
const element=()=>({
  style:{setProperty(k,v){this[k]=v}},
  classList:{toggle(k,v){this[k]=v}},
  setAttribute(k,v){this[k]=String(v)},
  addEventListener(k,v){this[k]=v},
  children:[],append(...list){this.children.push(...list)},
  clientHeight:480,scrollHeight:864,clientWidth:1024,scrollWidth:1536
})
for(const m of template.matchAll(/\bid="([^"]+)"/g)) ui[m[1]]=element()
const examples=['demo','tree','sample'].map((key,i)=>({
  key,track:'track'+i,group:i,title:'example '+i,label:key,text:key,
  size:[1536,i===2?1024:864],frames:[key+' A',key+' B']
}))
ui.pairs.textContent=JSON.stringify(examples)
const env={
  document:{getElementById:id=>ui[id],createElement:element},
  window:{addEventListener:(k,v)=>{events[k]=v}},
  Option:function(label,value){this.label=label;this.value=value},
  location:{hash:'#tree'},history:{replaceState(a,b,url){env.location.hash=url}}
}
vm.runInNewContext(script,env)
const key=k=>events.keydown({key:k,preventDefault(){}})
check.equal(ui.old.src,'tree A')
check.equal(ui.now.src,'tree B')
check.equal(ui.stage.classList.tree,true)
check.equal(ui.atlas.href,'TrackAtlas.html#track1')
ui.divider.oninput({target:{value:'68'}})
check.equal(ui.stage.style['--split'],'68%')
for(const [k,id,pct] of [['b','before',100],['c','compare',68],['A','after',0]]){
  key(k)
  check.equal(ui.stage.style['--split'],pct+'%')
  check.equal(ui[id]['aria-pressed'],'true')
}
ui.next.onclick()
check.equal(env.location.hash,'#sample')
check.equal(ui.stage.classList.tree,false)
check.equal(ui.stage.style['--ratio'],1.5)
check.equal(ui.stage.style['--split'],'0%')
ui.zoom.onclick()
check.equal(ui.zoom['aria-pressed'],'true')
check.equal(ui.well.scrollLeft,256)
check.equal(ui.well.scrollTop,192)
key('Escape')
check.equal(ui.stage.classList.big,false)
key('ArrowDown')
check.equal(env.location.hash,'#demo')
ui.prev.onclick()
check.equal(env.location.hash,'#sample')
ui.pick.onchange({target:{value:'1'}})
check.equal(env.location.hash,'#tree')
env.location.hash='#unknown'
events.hashchange()
check.equal(ui.now.src,'demo B')
console.log('Material comparison, captions, split, keyboard, zoom, links and selection OK')
