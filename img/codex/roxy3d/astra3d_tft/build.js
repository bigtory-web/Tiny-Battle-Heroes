process.chdir(__dirname)
const fs=require("fs"),nodes=require("./model")
const {cos,sin,sqrt,max,min,PI}=Math
const sub=(a,b)=>a.map((x,i)=>x-b[i]),pos=([x,y,z])=>[x*.001,-y*.001,z*.001]
let geo=[]
for(let g of nodes){
 g.groups=[]
 for(let m=0;m<4;m++){
 let p=[],c=[],n=[],f=[]
 for(let a of g.parts.filter(q=>q.mat===m)){
 let b=p.length
 for(let i=0;i<a.idx.length;i+=3){
 let [x,y,z]=a.idx.slice(i,i+3),u=sub(a.p[x],a.p[y]),v=sub(a.p[z],a.p[y])
 if(Math.hypot(u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])>.001)f.push(b+x,b+z,b+y)
 }
 p.push(...a.p);c.push(...a.c);n.push(...a.norm)
 }
 if(!p.length)continue
 let piece={p,c,n,f,m,g}
 geo.push(piece);g.groups.push(piece)
 }}
// Bake cosine-weighted sky visibility into the vertex colours.
function bake(){
 let N=0,F=[],P=[],D=[]
 for(let a of geo){a.b=N;N+=a.p.length;if(a.g.name!=="Blink")for(let i of a.f)F.push(a.b+i)
 P.push(...a.p);D.push(...a.n)}
 let W=1152,z=new Float32Array(W*W),xv=new Float32Array(N),yv=xv.slice(),dv=xv.slice(),ao=xv.slice(),wt=xv.slice()
 for(let j=0;j<100;j++){
 let a=2.399963*j,s=(j+.5)/50-1,c=sqrt(1-s*s),h=sin(a),l=cos(a)
 z.fill(-1e6)
 for(let i=0;i<N;i++){
 let [x,y,w]=P[i],b=x*h+w*l;y-=616
 xv[i]=576+.76*(x*l-w*h);yv[i]=576+.76*(y*c-b*s);dv[i]=b*c+y*s
 }
 for(let i=0;i<F.length;i+=3){
 let i0=F[i],i1=F[i+1],i2=F[i+2],x=xv[i0],y=yv[i0],d=dv[i0],u=xv[i1]-x,v=yv[i1]-y,r=xv[i2]-x,t=yv[i2]-y,k=u*t-v*r
 if(Math.abs(k)<.001)continue
 let l=Math.ceil(x+min(0,u,r)),e=x+max(0,u,r),b=y+max(0,v,t)
 for(let m=Math.ceil(y+min(0,v,t));m<=b;m++)for(let n=l;n<=e;n++){
 let f=((n-x)*t-(m-y)*r)/k,g=((m-y)*u-(n-x)*v)/k
 if(f>=0&&g>=0&&f+g<=1){let o=m*W+n;z[o]=max(z[o],d+f*(dv[i1]-d)+g*(dv[i2]-d))}
 }}
 for(let i=0;i<N;i++){
 let [x,y,w]=D[i],k=(x*h+w*l)*c+y*s
 if(k<=0)continue
 wt[i]+=k
 let diff=z[Math.round(yv[i])*W+Math.round(xv[i])]-dv[i]
 if(diff>2.7/k)ao[i]+=k
 }}
 for(let a of geo)for(let i=0;i<a.c.length;i++){
 let j=a.b+i,f=ao[j]/(wt[j]||1) * (a.m===2?(a.g.name==="Roxy"?.76:.32):.96)
 a.c[i]=a.c[i].map((x,k)=>x*(a.m===2&&a.g.name!=="Roxy"?1.05:1)*(1-f*[.48,.58,.58][k]))
 }
}
if(!process.argv.includes('--fast'))bake()
let gl={asset:{version:'2.0',generator:'Roxy / Node procedural modelling study'},scene:0,scenes:[{nodes:[0]}],nodes:[],meshes:[],bufferViews:[],accessors:[],buffers:[],materials:[],animations:[]}
let chunks=[],size=0
function acc(data,type='VEC3',integer=false,range=false){
 let count=data.length,stride=type==='SCALAR'?1:+type.at(-1),flat=stride>1?data.flat():data
 let buf=Buffer.from(new (integer?Uint16Array:Float32Array)(flat).buffer)
 let a={bufferView:gl.bufferViews.length,componentType:integer?5123:5126,count,type}
 if(range){
 a.min=Array(stride).fill(Infinity);a.max=a.min.map(x=>-x)
 for(let i=0;i<flat.length;i++){let j=i%stride;flat[i]=Math.fround(flat[i]);a.min[j]=min(a.min[j],flat[i]);a.max[j]=max(a.max[j],flat[i])}
 }
 gl.bufferViews.push({buffer:0,byteOffset:size,byteLength:buf.length})
 let pad=(4-buf.length%4)%4;chunks.push(buf,Buffer.alloc(pad));size+=buf.length+pad
 gl.accessors.push(a);return gl.accessors.length-1
}
for(let [name,roughnessFactor,metallicFactor] of [["Cloth and stone",.84,0],["Chestnut curls",.54,0],["Face",.76,0],["Gilt and steel",.32,.49]])gl.materials.push({name,pbrMetallicRoughness:{roughnessFactor,metallicFactor},doubleSided:true})
for(let g of nodes){
 let name=g.name,children=nodes.map((v,i)=>v.parent===g?i:-1).filter(i=>i>=0)
 let node={name,translation:pos(sub(g.pivot,g.parent?g.parent.pivot:g.pivot)),mesh:gl.meshes.length}
 if(children.length)node.children=children
 gl.nodes.push(node)
 gl.meshes.push({name,primitives:g.groups.map(({p,n,c,m,f})=>({
 attributes:{POSITION:acc(p.map(v=>pos(sub(v,g.pivot))),'VEC3',false,true),NORMAL:acc(n.map(([x,y,z])=>[x,-y,z])),COLOR_0:acc(c.map(a=>a.map(v=>Math.pow(min(1,max(0,v/255)),2.2))))},indices:acc(f,'SCALAR',true),material:m}))})
}
function clip(name,times,spec){
 let input=acc(times,'SCALAR',false,true),channels=[],samplers=[]
 for(let [node,path,fn] of spec){
 let data=times.map(t=>fn(t*PI*2/4,t))
 channels.push({sampler:samplers.length,target:{node,path}})
 samplers.push({input,output:acc(data,path==='rotation'?'VEC4':'VEC3'),interpolation:'LINEAR'})
 }
 gl.animations.push({name,channels,samplers})
}
function quat(x,y,z){
 let a=sin(x/2),b=sin(y/2),c=sin(z/2),d=cos(x/2),e=cos(y/2),f=cos(z/2)
 return [a*e*f+d*b*c,d*b*f-a*e*c,d*e*c+a*b*f,d*e*f-a*b*c]
}

let b=gl.nodes[1].translation
const seq=(n,fps)=>Array.from({length:n+1},(_,i)=>i/fps)
clip('Idle',seq(160,40),[
 [1,'translation',t=>[0,b[1]+.011*sin(2*t),0]],
 [1,'rotation',t=>quat(.014*sin(2*t),.036*sin(t),.014*sin(t))],
 [2,'rotation',t=>quat(.031*sin(2*t),.118*sin(t),.039*sin(t))],
 [3,'scale',(_,t)=>[1,1-.95*max(0,1-Math.abs(t-1.425)/.095,1-Math.abs(t-3.6)/.087),1]],
 [4,'rotation',t=>quat(.09*sin(2*t),.094*sin(t),.045*sin(2*t))],
 [5,'rotation',t=>quat(.041*sin(t),.049*sin(2*t),.092*sin(2*t))],
 [6,'rotation',t=>quat(.04*sin(2*t),.052*sin(t),.026*sin(2*t))],
 [7,'rotation',t=>quat(.017*sin(t),.03*sin(t),.056*sin(2*t))]])
clip('Turntable',[0,2,4,6,8],[[0,'rotation',t=>quat(0,t/2,0)]])
// Time, hips (offset, yaw, pitch), arm, wrist, guard and trailing cape.
// Shoulder leads the cut and wrist catches up on the follow-through.
let keys=[
 [0,0,0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0],
 [.23,-.015,-.019,-.22,-.032, 0,-.32,-.14, -.09,-.18,-.3, -.17,-.35,.16, .03,.11],
 [.48,-.024,-.03,-.39,-.086, -.18,-.43,-.5, -.18,-.14,-.17, -.19,-.49,.21, .09,.26],
 [.57,-.014,-.018,-.26,-.06, -.18,-.25,-.47, -.22,-.22,-.23, -.17,-.4,.16, .12,.28],
 [.71,.021,.001,.155,.058, -.19,.58,-.08, -.12,.25,-.11, -.13,-.24,.074, .18,.22],
 [.86,.03,-.034,.36,.14, .18,.76,.17, .48,1.21,.26, -.19,-.16,.055, .22,-.18],
 [1.04,.025,-.028,.31,.103, .14,.69,.19, .53,1.19,.27, -.14,-.19,.06, .11,-.34],
 [1.33,.007,-.009,.08,.02, .09,.21,.21, .44,.29,.23, -.08,-.14,.045, -.034,.055],
 [1.58,-.005,.006,-.056,-.018, -.03,-.083,-.075, -.046,-.08,-.05, .027,.02,-.016, .051,.064],
 [2,0,0,0,0, 0,0,0, 0,0,0, 0,0,0, 0,0]]
function track(t){
 let i=keys.findIndex(a=>a[0]>=t);if(i<=0)return keys[0]
 let a=keys[i-1],d=keys[i],h=(t-a[0])/(d[0]-a[0]),f=h*h*(3-2*h)
 return a.map((x,j)=>{
 let dt=d[0]-a[0],slope=(d[j]-x)/dt
 function tangent(l,r){
 let v=(r[j]-l[j])/(r[0]-l[0])
 return v*slope<=0?0:2*slope*v/(slope+v)
 }
 let l=keys[i-2],r=keys[i+1]
 return x+(d[j]-x)*f+dt*h*(1-h)*((1-h)*(l?tangent(l,a):0)-h*(r?tangent(d,r):0))
 })
}
let attack=[
 [1,'translation',k=>[k[1],b[1]+k[2],k[1]*1.5]],
 [1,'rotation',k=>quat(k[4],k[3],-k[1]*2)],
 [2,'rotation',k=>quat(-.2*k[4],-.74*k[3],k[1]*3)],
 [4,'rotation',k=>quat(k[14],k[15],.4*k[15])],
 ...[5,6,7].map((n,i)=>[n,'rotation',k=>quat(...k.slice([5,11,8][i],[8,14,11][i]))])]
clip('Attack',seq(120,60),attack.map(([n,p,fn])=>[n,p,(_,t)=>fn(track(t))]))
gl.buffers=[{byteLength:size}]
let json=Buffer.from(JSON.stringify(gl));json=Buffer.concat([json,Buffer.alloc((4-json.length%4)%4,32)])
let header=(...v)=>Buffer.from(new Uint32Array(v).buffer)
fs.writeFileSync('Roxy_tft.glb',Buffer.concat([header(0x46546c67,2,28+size+json.length,json.length,0x4e4f534a),json,header(size,0x004e4942),...chunks]))
console.log(geo.reduce((s,a)=>s+a.f.length,0)/3,'triangles')



