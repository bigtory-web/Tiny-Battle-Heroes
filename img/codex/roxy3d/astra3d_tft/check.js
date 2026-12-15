process.chdir(__dirname)
const fs=require('fs'),buf=fs.readFileSync('Roxy_tft.glb')
const {model,parts,pose}=require('./scene')(buf.buffer.slice(buf.byteOffset,buf.byteOffset+buf.byteLength))
const shot=require('./timeline'),assert=require('assert')
assert.equal(buf.readUInt32LE(8),buf.length)
assert.deepEqual(model.animations.map(a=>a.name),['Idle','Turntable','Attack'])
let tris=0
for(let {i,p,n,c,f} of parts){
 assert(p.every(Number.isFinite)&&c.every(x=>x>=0&&x<=1))
 assert(f.every(x=>x<p.length/3))
 for(let j=0;j<n.length;j+=3)assert(Math.abs(Math.hypot(...n.subarray(j,j+3))-1)<.001,'normal '+i+' '+j)
 tris+=f.length/3
}
console.log(tris,'triangles');assert(tris<60000)
for(let board of [true,false,null]){
 let bounds=[1,1,1,1],at=[0,0,0,0]
 for(let i=0;i<300;i++){
 let [a,b,t,c,k]=shot(i,board),m=pose(board===null?0:a,board===null?0:b,t,c)
 for(let {p,i:id} of parts){
 let M=m[id]
 for(let j=0;j<p.length;j+=3){
 let x=p[j],y=p[j+1],z=p[j+2]
 let X=.5+k*(M[0]*x+M[4]*y+M[8]*z+M[12])
 let Y=(board?.441:.492)-k*(M[1]*x+M[5]*y+M[9]*z+M[13])
 for(let l=0;l<4;l++){
 let d=l===0?X:l===1?Y:l===2?1-X:board===null?(.492-Y)/k+.615:1-Y
 if(d<bounds[l]){bounds[l]=d;at[l]=[i,id]}
 }
 }}}
 console.log(board===null?'Min Y (m)':board?'Board margins':'Main margins',bounds,at)
}
