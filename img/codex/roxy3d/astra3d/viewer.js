const fs=require('fs')
fs.writeFileSync("Roxy.html",`<!doctype html>
<html lang="en"><meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Roxy • 3D study</title>
<style>
*{box-sizing:border-box}body{margin:0;background:radial-gradient(ellipse at 50% 49%,#464967,#191c32 78%);color:#fff6e4;font:15px system-ui,sans-serif;height:100dvh;overflow:hidden;display:grid;grid-template-rows:auto 1fr auto;align-items:center;text-align:center}
header{display:flex;align-items:baseline;justify-content:space-between;padding:18px 5vw 0}strong{font:bold 32px Georgia}small{letter-spacing:2px;font-weight:600;color:#f2c580;font-size:11px}
main{position:relative;width:100%;height:100%;min-height:0}canvas,video{width:100%;height:100%;position:absolute;inset:0;touch-action:none;cursor:grab;object-fit:contain}canvas:active{cursor:grabbing}
main:before{content:'';position:absolute;top:86%;height:11%;left:25%;width:50%;background:radial-gradient(ellipse,#08091b99,transparent 65%);pointer-events:none}
footer{padding:0 8px 18px;color:#c5c5d6;font-size:13px}nav{display:flex;flex-wrap:wrap;gap:7px;justify-content:center;margin:0 auto 10px}
button{font:600 14px system-ui;background:#272a43;border:1px solid #545570;color:inherit;padding:9px 15px;border-radius:24px;cursor:pointer}button[aria-pressed=true]{color:#30211c;background:#ffc977;border-color:#ffc977}button:hover{border-color:#fff}
@media(max-height:530px){header{display:none}body{grid-template-rows:1fr auto}footer{padding-bottom:6px}}
</style>
<header><strong>Roxy</strong><small>3D CHARACTER STUDY</small></header>
<main><canvas aria-label="Roxy in 3D"></canvas></main>
<footer><nav><button id="spin" aria-pressed="true">Spin</button><button id="idle" aria-pressed="true">Idle</button><button id="front">Front</button><button id="back">Back</button><button id="reset">Reset</button></nav>Drag to orbit · Scroll to zoom · Space to pause all motion</footer>
<script>
${fs.readFileSync('scene.js','utf8')}
function start(){
const $=id=>document.getElementById(id),canvas=document.querySelector('canvas'),gl=canvas.getContext('webgl',{antialias:true,alpha:true})
if(!gl)throw Error('WebGL unavailable')
const {parts,pose}=loadRoxy(Uint8Array.from(atob("${fs.readFileSync('Roxy.glb').toString("base64")}"),c=>c.charCodeAt(0)).buffer)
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
 float l=max(0.,.15+dot(N,vec3(-.42,.68,.54)));
 float rim=pow(max(0.,dot(N,vec3(.79,.46,-.42))),3.);
 float edge=pow(max(0.,dot(N,vec3(-.93,.31,-.31))),4.);
 float spec=pow(max(0.,dot(N,vec3(-.29,.41,.864))),material==3.?28.:17.)*(material==3.?.72:material==1.?.14:material==2.?.009:.026);
 if(material==3.)spec+=.29*pow(max(0.,dot(N,vec3(.4,-.5,.76))),16.);
 float fill=.45+.095*N.y+.14*N.z+(material==2.?.17:0.);
 vec3 lit=(vec3(fill,fill,fill+.1)+l*vec3(.78,.64,.50))*c+spec*vec3(1.,.83,.66)+rim*vec3(.88,.47,.25)+edge*vec3(.38,.21,.58);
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
let yaw=.29,pitch=.065,zoom=1,time=0,spin=true,idle=true,drag=null,now=performance.now(),dirty=true
function status(){
 $('spin').setAttribute('aria-pressed',spin);$('idle').setAttribute('aria-pressed',idle);dirty=true
}
$('spin').onclick=()=>{spin=!spin;status()}
$('idle').onclick=()=>{idle=!idle;status()}
$('front').onclick=()=>{spin=false;yaw=pitch=0;zoom=1;status()}
$('back').onclick=()=>{spin=false;yaw=Math.PI;pitch=0;zoom=1;status()}
$('reset').onclick=()=>{spin=idle=true;yaw=.29;pitch=.065;zoom=1;time=0;status()}
canvas.onpointerdown=e=>{canvas.setPointerCapture(e.pointerId);spin=false;drag=e;status()}
canvas.onlostpointercapture=()=>drag=null
canvas.onpointermove=e=>{if(drag){yaw+=(e.clientX-drag.clientX)*.01;pitch=Math.max(-1.45,Math.min(1.45,pitch+(e.clientY-drag.clientY)*.008));drag=e;dirty=true}}
canvas.onwheel=e=>{e.preventDefault();zoom=Math.max(.55,Math.min(2.6,zoom*Math.exp(-e.deltaY*.001)));dirty=true}
window.onkeydown=e=>{if(e.code==='Space'){e.preventDefault();spin=idle=!(spin||idle);status()}}
window.onresize=()=>dirty=true
function frame(t){
 const dt=Math.min(.1,(t-now)/1000);now=t
 if(spin)yaw+=dt*Math.PI/6
 if(idle)time+=dt
 if(spin||idle||dirty){
 dirty=false
 let d=Math.min(devicePixelRatio,2),w=Math.round(canvas.clientWidth*d),h=Math.round(canvas.clientHeight*d)
 if(w!==canvas.width||h!==canvas.height){canvas.width=w;canvas.height=h}
 gl.viewport(0,0,w,h);gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT)
 let sz=Math.min(w*1.33,h*1.47)*zoom
 gl.uniform2f(fit,sz/w,sz/h)
 let matrices=pose(yaw,pitch,time)
 for(let part of draws){
 gl.uniformMatrix4fv(M,false,matrices[part.i]);gl.uniform1f(material,part.m)
 part.attrs.forEach((buf,i)=>{gl.bindBuffer(gl.ARRAY_BUFFER,buf);gl.vertexAttribPointer(loc[i],3,gl.FLOAT,false,0,0)})
 gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,part.indices);gl.drawElements(gl.TRIANGLES,part.count,gl.UNSIGNED_SHORT,0)
 }}
 requestAnimationFrame(frame)
}
requestAnimationFrame(frame)
}
try{start()}catch(err){console.error(err);document.querySelector('main').innerHTML='<video src="Roxy.mp4" autoplay muted loop controls playsinline></video>';document.querySelector('footer').textContent='WebGL unavailable · Playing the rendered film'}
</script></html>`)
