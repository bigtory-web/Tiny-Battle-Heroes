// Local smoke tests with a stubbed WebGL context. No browser or GPU is invoked.
process.chdir(__dirname)
const fs=require('fs'),vm=require('vm'),assert=require('assert/strict'),{execFileSync}=require('child_process')
let html=fs.readFileSync('Roxy_tft.html','utf8'),buf=fs.readFileSync('Roxy_tft.glb')
assert(html.length<5e6)
assert.deepEqual(Buffer.from(html.split('atob("')[1].split('"')[0],'base64'),buf)
const {parts,model,pose}=require('./scene')(buf.buffer.slice(buf.byteOffset,buf.byteOffset+buf.byteLength))
console.log(model.nodes.length+' nodes, '+parts.length+' primitives')
for(let [i,clip] of model.animations.entries()){
 let first=pose(0,0,0,i).flat(),dur=[4,8,2][i],last=pose(0,0,dur-1e-6,i).flat()
 assert(first.every((v,j)=>Math.abs(v-last[j])<1e-4))
 assert(pose(0,0,dur*.25,i).flat().some((v,j)=>Math.abs(v-first[j])>.001))
 console.log(clip.name,dur,'s')
}
let frame,draws=0
let gl=new Proxy({
 uniformMatrix4fv(id,transpose,m){assert(m.length===16&&m.every(Number.isFinite))},
 drawElements(mode,count){assert(count>0);draws++}
},{get:(t,k)=>t[k]||(()=>true)})
let elements={}
for(let [,key] of html.matchAll(/id="(\w+)"/g))elements[key]={style:{},setAttribute(){},click(){this.onclick()}}
let canvas={getContext:()=>gl,clientWidth:900,clientHeight:720,setPointerCapture(){}}
let window={},document={getElementById:key=>elements[key],querySelector:s=>s==='canvas'?canvas:null}
const tick=()=>{let n=draws;frame(clock+=50);assert.equal(draws-n,parts.length)}
let clock=0
vm.runInNewContext(html.split('<script>')[1].split('</script>')[0],{window,document,atob,devicePixelRatio:1,performance:{now:()=>clock},console,TextDecoder,requestAnimationFrame:fn=>frame=fn})
tick()
for(let key of ['board','attack','back','front','spin','idle','pause','pause','reset']){
 elements[key].click();tick()
}
canvas.onpointerdown({pointerId:1,clientX:50,clientY:100})
canvas.onpointermove({pointerId:1,clientX:150,clientY:10})
canvas.onwheel({deltaY:17,preventDefault(){}})
tick()
for(let [file,w,count] of [['Roxy_tft.mp4',1080,300],['Roxy_tft-board.mp4',1080,300],['Roxy_tft-preview.gif',420,150],['Review.png',1716,1]]){
 fs.mkdirSync('tmp_frames',{recursive:true})
 execFileSync('ffmpeg',['-v','error','-y','-xerror','-i',file,'-fps_mode','passthrough','-f','framecrc','tmp_frames/check.txt'],{stdio:'inherit'})
 let lines=fs.readFileSync('tmp_frames/check.txt','utf8').trim().split(/\r?\n/)
 let frames=lines.filter(s=>s.startsWith('0,'))
 let [num,den]=lines.find(s=>s.startsWith('#tb')).split(':')[1].split('/').map(Number)
 let last=frames.at(-1).split(',').map(Number),duration=(last[2]+last[3])*num/den
 let dims=lines.find(s=>s.startsWith('#dimensions')).split(':')[1].trim()
 console.log(file,dims,frames.length,duration)
 assert.equal(dims,w+'x'+(w===1716?1980:w));assert.equal(frames.length,count)
 if(count>1)assert(Math.abs(duration-10)<.06)
}
