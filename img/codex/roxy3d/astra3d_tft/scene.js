function loadRoxy(data){
const len=new DataView(data).getUint32(12,true),model=JSON.parse(new TextDecoder().decode(new Uint8Array(data,20,len)))
const {nodes,meshes,animations}=model
const access=model.accessors.map(a=>{
 let v=model.bufferViews[a.bufferView],Type=a.componentType===5123?Uint16Array:Float32Array
 return new Type(data,28+len+v.byteOffset,v.byteLength/Type.BYTES_PER_ELEMENT)
})
const parts=[]
nodes.forEach(({mesh},i)=>meshes[mesh].primitives.forEach(({attributes:a,indices,material:m})=>parts.push({i,p:access[a.POSITION],n:access[a.NORMAL],c:access[a.COLOR_0],f:access[indices],m})))
function tr([x,y,z,w]=[0,0,0,1],[a,b,c]=[1,1,1],[d,e,f]=[0,0,0]){
 return [(1-2*(y*y+z*z))*a,2*(x*y+z*w)*a,2*(x*z-y*w)*a,0,
 2*(x*y-z*w)*b,(1-2*(x*x+z*z))*b,2*(y*z+x*w)*b,0,
 2*(x*z+y*w)*c,2*(y*z-x*w)*c,(1-2*(x*x+y*y))*c,0,d,e,f,1]
}
function mul(a,b){return b.map((_,i)=>{let u=i%4,j=i-u;return a[u]*b[j]+a[u+4]*b[j+1]+a[u+8]*b[j+2]+a[u+12]*b[j+3]})}
function pose(yaw,pitch,time,clip=0){
 let h=Math.sin(yaw/2),k=Math.cos(yaw/2),s=Math.sin(pitch/2),l=Math.cos(pitch/2)
 let view=mul(tr([s,0,0,l]),tr([0,h,0,k],undefined,[0,-.615,0]))
 let pose=nodes.map(n=>({...n}))
 if(time!=null){
 let anim=animations[clip]
 for(let {sampler,target:{node,path}} of anim.channels){
 let key=anim.samplers[sampler],stride=path==='rotation'?4:3,d=access[key.output],keys=access[key.input],t=time%keys.at(-1),i=Math.min(keys.length-2,Math.floor(t*(keys.length-1)/keys.at(-1))),a=(t-keys[i])/(keys[i+1]-keys[i])
 let vals=Array.from({length:stride},(_,j)=>d[i*stride+j]*(1-a)+d[(i+1)*stride+j]*a)
 if(stride===4){let mag=Math.hypot(...vals);vals=vals.map(v=>v/mag)}
 pose[node][path]=vals
 }}
 let out=[]
 function rec(i,parent){let {rotation,scale,translation,children}=pose[i];out[i]=mul(parent,tr(rotation,scale,translation));if(children)for(let j of children)rec(j,out[i])}
 rec(0,view);return out
}
return {parts,pose,model}
}
if(typeof module!=='undefined')module.exports=loadRoxy

