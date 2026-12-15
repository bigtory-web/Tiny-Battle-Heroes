process.chdir(__dirname)
const fs=require('fs')
fs.writeFileSync("Roxy_tft.html",`<!doctype html>
<html lang="en"><meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Roxy • Grove Guardian</title>
<style>
*{box-sizing:border-box}body{margin:0;background:radial-gradient(ellipse at 50% 49%,#246078,#0a1128 78%);color:#fff6e4;font:15px system-ui,sans-serif;height:100dvh;overflow:hidden;display:grid;grid-template-rows:auto 1fr auto;align-items:center;text-align:center}
header{display:flex;align-items:baseline;justify-content:space-between;padding:18px 5vw 0}strong{font:bold 32px Georgia}small{letter-spacing:2px;font-weight:600;color:#f2c580;font-size:11px}
main{position:relative;width:100%;height:100%;min-height:0}canvas,video{width:100%;height:100%;position:absolute;inset:0;touch-action:none;cursor:grab;object-fit:contain}canvas:active{cursor:grabbing}
#shade{position:absolute;left:50%;transform:translate(-50%,-50%);border-radius:50%;background:radial-gradient(ellipse,#050c1dc9,transparent 70%);pointer-events:none}
@media(max-width:650px){nav{max-width:370px}nav button{padding:8px 11px;font-size:12px}footer{font-size:11px}small{font-size:9px}}
footer{padding:0 8px 18px;color:#c5c5d6;font-size:13px}nav{display:flex;flex-wrap:wrap;gap:7px;justify-content:center;margin:0 auto 10px}
button{font:600 14px system-ui;background:#132b41;border:1px solid #456178;color:inherit;padding:9px 15px;border-radius:24px;cursor:pointer}button[aria-pressed=true]{color:#30211c;background:#ffc977;border-color:#ffc977}button:hover{border-color:#fff}
@media(max-height:530px){header{display:none}body{grid-template-rows:1fr auto}footer{padding-bottom:6px}}
</style>
<header><strong>Roxy</strong><small>GROVE GUARDIAN &nbsp; / &nbsp; TANK</small></header>
<main><div id="shade"></div><canvas aria-label="Roxy in 3D"></canvas></main>
<footer><nav aria-label="Controls"><button id="idle">Idle</button><button id="attack">Attack</button><button id="spin">Turntable</button><button id="pause">Pause</button><button id="front">Front</button><button id="board">Board 45°</button><button id="back">Back</button><button id="reset">Reset</button></nav>Drag to orbit · Scroll or pinch to zoom · Space to pause</footer>
<script>
${fs.readFileSync('scene.js','utf8')}
function start(){
const $=id=>document.getElementById(id),canvas=document.querySelector('canvas'),gl=canvas.getContext('webgl',{antialias:true,alpha:true})
if(!gl)throw Error('WebGL unavailable')
const {parts,pose}=loadRoxy(Uint8Array.from(atob("${fs.readFileSync('Roxy_tft.glb').toString("base64")}"),c=>c.charCodeAt(0)).buffer)
const program=gl.createProgram()
function shader(kind,code){
 let sh=gl.createShader(kind);gl.shaderSource(sh,code);gl.compileShader(sh)
 if(!gl.getShaderParameter(sh,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(sh))
 gl.attachShader(program,sh)
}
shader(gl.VERTEX_SHADER,\`
attribute vec3 a,n,c;
uniform mat4 M;
uniform vec2 fit;
uniform float material;
varying lowp vec3 color;
void main(){
 vec4 p=M*vec4(a,1.);
 gl_Position=vec4(p.xy*fit,-p.z,1.);
 vec3 N=normalize(mat3(M)*n);
 float l=max(0.,.13+dot(N,vec3(-.45,.68,.56)));
 float rim=pow(max(0.,dot(N,vec3(.81,.54,-.21))),5.);
 float edge=pow(max(0.,dot(N,vec3(-.91,.39,-.28))),5.);
 float spec=pow(max(0.,dot(N,vec3(-.29,.41,.864))),material==3.?28.:19.)*(material==3.?.74:material==1.?.066:material==2.?.005:.024);
 if(material==3.)spec+=.38*pow(max(0.,dot(N,vec3(.4,-.5,.76))),16.);
 if(material==2.){rim*=.18;edge*=.21;}
 float fill=.43+.13*N.y+.13*N.z+(material==2.?.23:0.);
 vec3 lit=(vec3(fill,fill,fill+.14)+l*vec3(.79,.67,.55))*c+spec*vec3(1.,.83,.66)+rim*vec3(1.15,.68,.28)+edge*vec3(.19,.61,.92);
 color=pow(clamp(lit,0.,1.),vec3(1./2.2));
}\`)
shader(gl.FRAGMENT_SHADER,'precision mediump float;varying lowp vec3 color;void main(){gl_FragColor=vec4(color,1.);}')
gl.linkProgram(program)
if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program))
gl.useProgram(program);gl.enable(gl.DEPTH_TEST)
function buffer(values,type=gl.ARRAY_BUFFER){let b=gl.createBuffer();gl.bindBuffer(type,b);gl.bufferData(type,values,gl.STATIC_DRAW);return b}
const draws=parts.map(({i,p,n,c,f,m})=>({i,m,attrs:[buffer(p),buffer(n),buffer(c)],indices:buffer(f,gl.ELEMENT_ARRAY_BUFFER),count:f.length}))
let loc=['a','n','c'].map(name=>gl.getAttribLocation(program,name))
for(let v of loc)gl.enableVertexAttribArray(v)
let [M,fit,material]=['M','fit','material'].map(name=>gl.getUniformLocation(program,name))
let yaw=.16,pitch=.185,zoom=1,time=0,clip=0,playing=true,now=performance.now(),dirty=true
const modes=['idle','spin','attack']
function status(){
 modes.forEach((id,i)=>$(id).setAttribute('aria-pressed',clip===i))
 $('pause').textContent=playing?'Pause':'Play'
 dirty=true
}
modes.forEach((id,i)=>$(id).onclick=()=>{time=0;playing=true;clip=i;status()})
$('pause').onclick=()=>{playing=!playing;status()}
function view(y,p){
 if(clip===1){time=0;clip=0}
 yaw=y;pitch=p;zoom=1;status()
}
$('front').onclick=()=>view(0,0)
$('back').onclick=()=>view(Math.PI,.12)
$('board').onclick=()=>view(.335,Math.PI/4)
$('reset').onclick=()=>{clip=time=0;playing=true;view(.16,.185)}
const pointers=new Map()
canvas.onpointerdown=e=>{
 canvas.setPointerCapture(e.pointerId)
 if(clip===1){yaw+=time*Math.PI/4;clip=0;time=0}
 pointers.set(e.pointerId,e);status()
}
canvas.onlostpointercapture=canvas.onpointercancel=canvas.onpointerup=e=>pointers.delete(e.pointerId)
function magnify(f){zoom=Math.max(.55,Math.min(2.6,zoom*f));dirty=true}
canvas.onpointermove=e=>{
 let d=pointers.get(e.pointerId);if(!d)return
 if(pointers.size===1){
 yaw+=(e.clientX-d.clientX)*.01
 pitch=Math.max(-1.45,Math.min(1.45,pitch+(e.clientY-d.clientY)*.008))
 }else{
 let o=[...pointers.values()].find(x=>x.pointerId!==e.pointerId)
 let dist=p=>Math.hypot(o.clientX-p.clientX,o.clientY-p.clientY)
 magnify(dist(e)/Math.max(1,dist(d)))
 }
 pointers.set(e.pointerId,e);dirty=true
}
canvas.onwheel=e=>{e.preventDefault();magnify(Math.exp(-e.deltaY*.001))}
window.onkeydown=e=>{if(e.code==='Space'){e.preventDefault();if(!e.repeat)$('pause').click()}}
status()
window.onresize=()=>dirty=true
function frame(t){
 const dt=Math.min(.1,(t-now)/1000);now=t
 if(playing)time+=dt
 if(playing||dirty){
 dirty=false
 let d=Math.min(devicePixelRatio,2),w=Math.round(canvas.clientWidth*d),h=Math.round(canvas.clientHeight*d)
 if(w!==canvas.width||h!==canvas.height){canvas.width=w;canvas.height=h}
 gl.viewport(0,0,w,h);gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT)
 let sz=Math.min(w*1.19,h*1.245)*zoom
 gl.uniform2f(fit,sz/w,sz/h)
 let matrices=pose(yaw,pitch,time,clip)
 Object.assign($('shade').style,{width:sz*.47+'px',height:sz*(.058+.21*Math.abs(Math.sin(pitch)))+'px',top:(h*.5+sz*.3075*Math.cos(pitch))/d+'px',opacity:pitch<0?0:1,transform:'translate(-50%,-50%) scale('+(1/d)+')'})
 for(let part of draws){
 gl.uniformMatrix4fv(M,false,matrices[part.i]);gl.uniform1f(material,part.m)
 part.attrs.forEach((buf,i)=>{gl.bindBuffer(gl.ARRAY_BUFFER,buf);gl.vertexAttribPointer(loc[i],3,gl.FLOAT,false,0,0)})
 gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,part.indices);gl.drawElements(gl.TRIANGLES,part.count,gl.UNSIGNED_SHORT,0)
 }}
 requestAnimationFrame(frame)
}
requestAnimationFrame(frame)
}
try{start()}catch(err){console.error(err);document.querySelector('main').innerHTML='<video src="Roxy_tft.mp4" autoplay muted loop controls playsinline></video>';document.querySelector('footer').textContent='WebGL unavailable · Playing the rendered film'}
</script></html>`)


