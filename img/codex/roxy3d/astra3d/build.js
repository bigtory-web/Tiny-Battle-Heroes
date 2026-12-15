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
 for(let i=0;i<a.idx.length;i+=3)f.push(b+a.idx[i],b+a.idx[i+2],b+a.idx[i+1])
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
 let j=a.b+i,f=ao[j]/(wt[j]||1) * (a.m===2?(a.g.name==="Roxy"?.76:.24):.98)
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
for(let [name,roughnessFactor,metallicFactor] of [["Cloth and stone",.84,0],["Chestnut curls",.54,0],["Face",.76,0],["Gilt",.32,.49]])gl.materials.push({name,pbrMetallicRoughness:{roughnessFactor,metallicFactor},doubleSided:true})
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
clip('Idle',Array.from({length:161},(_,i)=>i/40),[
 [1,'translation',t=>[b[0],b[1]+.009*sin(2*t),b[2]]],
 [1,'rotation',t=>quat(.013*sin(2*t),.026*sin(t),.014*cos(t))],
 [2,'rotation',t=>quat(.031*sin(2*t-.7),.105*sin(t-.3),.031*sin(t+.6))],
 [3,'scale',(_,t)=>[1,1-.904*max(0,1-Math.abs(t-1.425)/.099,1-Math.abs(t-3.6)/.087),1]],
 [4,'rotation',t=>quat(.072*sin(2*t-.6)-.045,.054*cos(t),.022*cos(2*t))],
 [5,'rotation',t=>quat(.049*cos(t),.041*sin(2*t),-.041+.072*sin(2*t-.5))],
 [6,'rotation',t=>quat(.039*sin(2*t-.7),.045*sin(t-.7),.028*cos(2*t))]])
clip('Turntable',[0,2,4,6,8],[[0,'rotation',t=>quat(0,t/2,0)]])
gl.buffers=[{byteLength:size}]
let json=Buffer.from(JSON.stringify(gl));json=Buffer.concat([json,Buffer.alloc((4-json.length%4)%4,32)])
let header=(...v)=>Buffer.from(new Uint32Array(v).buffer)
fs.writeFileSync('Roxy.glb',Buffer.concat([header(0x46546c67,2,28+size+json.length,json.length,0x4e4f534a),json,header(size,0x004e4942),...chunks]))
console.log(geo.reduce((s,a)=>s+a.f.length,0)/3,'triangles')
