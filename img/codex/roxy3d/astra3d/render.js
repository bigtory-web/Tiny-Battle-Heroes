const {Worker,isMainThread,parentPort,workerData}=require("worker_threads")
const fs=require('fs')
const {min,max,sqrt,pow,ceil,abs,sin,cos,PI}=Math
const size=+process.argv[3]||900
function renderer(W){
const data=fs.readFileSync('Roxy.glb'),{parts,pose}=require('./scene')(data.buffer.slice(data.byteOffset,data.byteOffset+data.byteLength))
const z=new Float32Array(W*W),frame=Buffer.alloc(W*W*3),back=Buffer.alloc(frame.length),V=new Float32Array(65536*6),scale=W*.667
const gamma=Float32Array.from({length:4097},(_,i)=>255*pow(i/4096,1/2.2))
for(let j=0;j<W;j++)for(let i=0;i<W;i++){
 let x=i/W-.5,y=j/W,t=Math.exp(-3.4*(x*x+(y-.52)**2)),l=Math.exp(-((y-.911)**2)*290),r=Math.hypot(x,(y-.908)*8),s=1-.36*Math.exp(-r*r*21)
 let k=(j*W+i)*3
 back[k]=(22+42*t+8*l)*s;back[k+1]=(24+48*t+8*l)*s;back[k+2]=(44+56*t+9*l)*s
}
return function draw(a,b,time){
 back.copy(frame);z.fill(-100)
 let matrices=pose(a,b,time)
 for(let s of [-1,1]){
 let x=.5+scale/W*(s*.173*cos(a)+.05*sin(a)),y=.497+scale/W*(.615*cos(b)+(.05*cos(a)-s*.173*sin(a))*sin(b))
 for(let j=max(0,ceil((y-.05)*W));j<min(W,(y+.05)*W);j++)for(let i=max(0,ceil((x-.21)*W));i<min(W,(x+.21)*W);i++){
 let d=(i/W-x)**2*143+((j/W-y)*67)**2,k=(j*W+i)*3,q=1-.66*Math.exp(-d)
 for(let h=0;h<3;h++)frame[k+h]*=q
 }}
 for(let {i,p,n,c,f,m} of parts){
 let M=matrices[i]
 for(let j=0;j<p.length;j+=3){
 let l=j*2,x=p[j],y=p[j+1],w=p[j+2]
 V[l]=W*.5+scale*(M[0]*x+M[4]*y+M[8]*w+M[12])
 V[l+1]=W*.497-scale*(M[1]*x+M[5]*y+M[9]*w+M[13])
 V[l+2]=M[2]*x+M[6]*y+M[10]*w+M[14]
 x=n[j];y=n[j+1];w=n[j+2]
 let u=M[0]*x+M[4]*y+M[8]*w,v=M[1]*x+M[5]*y+M[9]*w,r=M[2]*x+M[6]*y+M[10]*w
 let light=max(0,.15-.42*u+.68*v+.54*r),rim=max(0,.79*u+.46*v-.42*r)**3,edge=max(0,-.93*u+.31*v-.31*r)**4
 let spec=max(0,-.29*u+.41*v+.864*r)**(m===3?28:17)*(m===3?.72:m===1?.14:m===2?.009:.026)
 if(m===3)spec+=.29*max(0,.4*u-.5*v+.76*r)**16
 let fill=.45+.095*v+.14*r+(m===2?.17:0)
 V[l+3]=gamma[min(4096,((fill+light*.78)*c[j]+spec+.88*rim+.38*edge)*4096)|0]
 V[l+4]=gamma[min(4096,((fill+light*.64)*c[j+1]+spec*.83+.47*rim+.21*edge)*4096)|0]
 V[l+5]=gamma[min(4096,((fill+.1+light*.5)*c[j+2]+spec*.66+.25*rim+.58*edge)*4096)|0]
 }
 for(let j=0;j<f.length;j+=3){
 let o=f[j]*6,p=f[j+1]*6,q=f[j+2]*6,x=V[o],y=V[o+1],d=V[o+2],u=V[p]-x,v=V[p+1]-y,r=V[q]-x,t=V[q+1]-y,k=u*t-v*r
 if(abs(k)<.0001)continue
 let l=max(0,ceil(x+min(0,u,r))),e=min(W-1,x+max(0,u,r)),b=min(W-1,y+max(0,v,t))
 for(let h=max(0,ceil(y+min(0,v,t)));h<=b;h++)for(let w=l;w<=e;w++){
 let A=((w-x)*t-(h-y)*r)/k,B=((h-y)*u-(w-x)*v)/k
 if(A>=0&&B>=0&&A+B<=1){
 let ix=h*W+w,D=d+A*(V[p+2]-d)+B*(V[q+2]-d)
 if(D<=z[ix])continue
 z[ix]=D
 for(let c=3;c<6;c++)frame[ix*3+c-3]=V[o+c]+A*(V[p+c]-V[o+c])+B*(V[q+c]-V[o+c])
 }
 }}
 }
 return frame
}}
if(!isMainThread){
 let draw=renderer(workerData)
 parentPort.on("message",([a,b,t])=>{let img=Uint8Array.from(draw(a,b,t));parentPort.postMessage(img,[img.buffer])})
}else{
 let film=process.argv[2]==='film',seq=film?Array.from({length:360},(_,i)=>{
 let t=i/30,u=max(0,min(1,(t-2)/9)),a=2*PI*(u<.15?u*u/.3:u>.85?.85-(1-u)**2/.3:u-.075)/.85
 return [a+.29,.065+.071*sin(a),t]}):process.argv.slice(4).map(s=>s.split(',').map(Number))
const {crc32,deflateSync}=require('zlib')
 function png(data,w){
 function num(x){let h=Buffer.alloc(4);h.writeUInt32BE(x);return h}
 function chunk(label,bytes){let b=Buffer.concat([Buffer.from(label),bytes]);return Buffer.concat([num(bytes.length),b,num(crc32(b))])}
 let b=Buffer.alloc((w*3+1)*w)
 for(let i=0;i<w;i++)b.set(data.subarray(i*w*3,(i+1)*w*3),i*(w*3+1)+1)
 return Buffer.concat([Buffer.from("89504e470d0a1a0a","hex"),chunk("IHDR",Buffer.concat([num(w),num(w),Buffer.from([8,2,0,0,0])])),chunk("IDAT",deflateSync(b,{level:2})),chunk("IEND",Buffer.alloc(0))])
 }
 let next=0
 if(film)fs.mkdirSync('frames',{recursive:true})
 function feed(w){if(next<seq.length){w.job=next;w.postMessage(seq[next++])}else w.terminate()}
 for(let n=0;n<min(8,seq.length);n++){
 let w=new Worker(__filename,{workerData:size})
 w.on('message',img=>{fs.writeFileSync((film?'frames/f':'proof_')+w.job+'.png',png(img,size));feed(w)});feed(w)
 }}
