const {Worker,isMainThread,parentPort,workerData}=require("worker_threads")
const fs=require('fs')
const {min,max,sqrt,pow,ceil,abs,sin,cos,PI,exp,hypot,atan2}=Math
const size=+process.argv[3]||900
function renderer(W){
const data=fs.readFileSync(__dirname+'/Roxy_tft.glb'),{parts,pose}=require('./scene')(data.buffer.slice(data.byteOffset,data.byteOffset+data.byteLength))
const z=new Float32Array(W*W),frame=Buffer.alloc(W*W*3),back=Buffer.alloc(frame.length),V=new Float32Array(65536*6)
const gamma=Float32Array.from({length:4097},(_,i)=>255*pow(i/4096,1/2.2))
let origin=.492
let prev=''
function stage(b,scale){
 let id=b+','+scale;if(prev===id)return;prev=id
 let h=max(.085,sin(b))
 for(let j=0;j<W;j++)for(let i=0;i<W;i++){
 let x=i/W-.5,y=j/W,t=exp(-4*(x*x+(y-.4)**2)),l=exp(-18*((y-.5)**2)),k=(j*W+i)*3
 let X=x*W/scale,Y=((y-origin)*W/scale-.615*cos(b))/h,r=hypot(X,Y),a=atan2(Y,X),s=cos(a*12),bri=exp(-r*r*3.8)
 let col=[10+25*t+7*l,15+64*t+11*l,36+71*t+9*l]
 if(r<.54){
 let light=1-.29*X-.32*Y
 col=[44+21*bri,73+39*bri,89+43*bri].map(x=>x*light)
 if(r>.453)col=[23,41,59]
 if(r>.469)col=[43,69,83].map(x=>x*(.89+.12*s))
 if(abs(r-.45)<.003||abs(r-.523)<.004||r>.532)col=[128,175,169]
 if(abs(r-.494)<.003&&s<.73||abs(r-.494)*54+(1-s)*4<1.2)col=[237,193,106]
 if(r>.535)col=[60,84,97]
 col=col.map(x=>x*(1-.56*exp(-r*r*10)))
 }else if(Y>0&&hypot(X,Y-.052/h)<.54){
 let q=min(1,(Y-sqrt(.54**2-X*X))*h/.052)
 col=q>.69&&q<.83?[164,113,61]:[25+16*q,32+17*q,56+17*q]
 }
 for(let c=0;c<3;c++)back[k+c]=col[c]
 }
}
return function draw(a,b,time,clip=0,fit=.637){
 origin=b>.65?.441:.492
 let scale=W*fit
 stage(b,scale)
 back.copy(frame);z.fill(-100)
 let matrices=pose(a,b,time,clip)
 for(let s of [-1,1]){
 let x=.5+fit*(s*.173*cos(a)+.05*sin(a)),y=origin+fit*(.615*cos(b)+(.05*cos(a)-s*.173*sin(a))*sin(b))
 let dh=.019+.056*sin(b)
 for(let j=max(0,ceil((y-dh*3)*W));j<min(W,(y+dh*3)*W);j++)for(let i=max(0,ceil((x-.24)*W));i<min(W,(x+.24)*W);i++){
 let d=(i/W-x)**2*154+((j/W-y)/dh)**2,k=(j*W+i)*3,q=1-.77*exp(-d)
 for(let h=0;h<3;h++)frame[k+h]*=q
 }}
 for(let {i,p,n,c,f,m} of parts){
 let M=matrices[i]
 for(let j=0;j<p.length;j+=3){
 let l=j*2,x=p[j],y=p[j+1],w=p[j+2]
 V[l]=W*.5+scale*(M[0]*x+M[4]*y+M[8]*w+M[12])
 V[l+1]=W*origin-scale*(M[1]*x+M[5]*y+M[9]*w+M[13])
 V[l+2]=M[2]*x+M[6]*y+M[10]*w+M[14]
 x=n[j];y=n[j+1];w=n[j+2]
 let u=M[0]*x+M[4]*y+M[8]*w,v=M[1]*x+M[5]*y+M[9]*w,r=M[2]*x+M[6]*y+M[10]*w
 let light=max(0,.13-.45*u+.68*v+.56*r),rim=max(0,.81*u+.54*v-.21*r)**5,edge=max(0,-.91*u+.39*v-.28*r)**5
 let spec=max(0,-.29*u+.41*v+.864*r)**(m===3?28:19)*(m===3?.74:m===1?.066:m===2?.005:.024)
 if(m===3)spec+=.38*max(0,.4*u-.5*v+.76*r)**16
 if(m===2){rim*=.18;edge*=.21}
 let fill=.43+.13*v+.13*r+(m===2?.23:0)
 V[l+3]=gamma[min(4096,((fill+light*.79)*c[j]+spec+1.15*rim+.19*edge)*4096)|0]
 V[l+4]=gamma[min(4096,((fill+light*.67)*c[j+1]+spec*.83+.68*rim+.61*edge)*4096)|0]
 V[l+5]=gamma[min(4096,((fill+.14+light*.55)*c[j+2]+spec*.66+.28*rim+.92*edge)*4096)|0]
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
 // Ink along silhouettes and deep overlaps. Width is tied to output resolution.
 const w=max(1,Math.round(W/640))
 for(let i=w*W+w;i<W*(W-w)-w;i++){
 if(z[i]===-100)continue
 let diff=z[i]-min(z[i-w],z[i+w],z[i-W*w],z[i+W*w])
 if(diff>.082){
 let q=diff>2?.45:.70
 frame[i*3]=frame[i*3]*q+13*(1-q)
 frame[i*3+1]=frame[i*3+1]*q+12*(1-q)
 frame[i*3+2]=frame[i*3+2]*q+32*(1-q)
 }}
 return frame
}}
 const {crc32,deflateSync}=require('zlib')
 function png(data,w){
 function num(x){let h=Buffer.alloc(4);h.writeUInt32BE(x);return h}
 function chunk(label,bytes){let b=Buffer.concat([Buffer.from(label),bytes]);return Buffer.concat([num(bytes.length),b,num(crc32(b))])}
 let b=Buffer.alloc((w*3+1)*w)
 for(let i=0;i<w;i++)b.set(data.subarray(i*w*3,(i+1)*w*3),i*(w*3+1)+1)
 return Buffer.concat([Buffer.from("89504e470d0a1a0a","hex"),chunk("IHDR",Buffer.concat([num(w),num(w),Buffer.from([8,2,0,0,0])])),chunk("IDAT",deflateSync(b,{level:1})),chunk("IEND",Buffer.alloc(0))])
 }
if(!isMainThread){
 let draw=renderer(workerData)
 parentPort.on("message",(args)=>{let img=png(draw(...args),workerData);parentPort.postMessage(img,[img.buffer])})
}else{

 process.chdir(__dirname)
 fs.mkdirSync('tmp_frames',{recursive:true})
 let mode=process.argv[2],movie=mode==='film'||mode==='board'
 let seq=movie?Array.from({length:300},(_,i)=>require('./timeline')(i,mode==='board')):process.argv.slice(4).map(s=>s.split(',').map(Number))
 let next=0
 function feed(w){if(next<seq.length){w.job=next;w.postMessage(seq[next++])}else w.terminate()}
 for(let n=0;n<min(8,seq.length);n++){
 let w=new Worker(__filename,{workerData:size})
 w.on('message',img=>{fs.writeFileSync('tmp_frames/f'+w.job+'.png',img);feed(w)});feed(w)
 }
}


