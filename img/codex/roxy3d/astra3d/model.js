// Roxy study. Measurements in front-view pixels relative to the centre line.
// Model-space conversion and glTF packing are in build.js.
const {sin:S,cos:C,PI:P,pow,sqrt,abs,max,min}=Math,T=P*2
const add=(a,b)=>a.map((v,i)=>v+b[i]), sub=(a,b)=>a.map((v,i)=>v-b[i]), mul=(a,s)=>a.map(v=>v*s),dot=(a,b)=>a.reduce((s,v,i)=>s+v*b[i],0),unit=a=>mul(a,1/(Math.hypot(...a)||1)),cross=([a,b,c],[d,e,f])=>[b*f-c*e,c*d-a*f,a*e-b*d], mix=(a,b,t)=>add(mul(a,1-t),mul(b,t)),cl=t=>max(0,min(t,1))
const X=[1,0,0],Y=[0,1,0],Z=[0,0,1]
function rgb(c){return typeof c==='string'?c.match(/../g).map(x=>parseInt(x,16)):c}
const tint=(c,k)=>mul(rgb(c),k), blend=(a,b,t)=>mix(rgb(a),rgb(b),cl(t))
let seed=19
function rand(){seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296}
const nodes=[]
let g
function group(name,pivot=[0,1226,0],parent=null){
 g={name,pivot,parent,parts:[]}; nodes.push(g);return g
}
const root=group("Roxy"),body=group("Breath",[0,943,0],root), head=group("Head",[0,551,0],body),eyes=group("Blink",[0,457,0],head),cape=group("Cape",[0,636,-98],body),sword=group("Sword arm",[-140,672,0],body),shield=group("Shield arm",[140,672,0],body)
const skin="ffbc91",leather="8a4027", dark="50231c",gold="ffb338", brass="ffc04e", cream="ffcd92",green="959223",lime="e7d445",hair="a64b27"
function grid(n,m,point,color,mat=0,flip=false,loop=true){
 let p=[],c=[],idx=[],norm=[],cols=loop?n:n+1
 for(let j=0;j<=m;j++)for(let i=0;i<cols;i++){
 let u=i/n,v=j/m,a=point(u,v)
 p.push(a);c.push(rgb(typeof color==='function'?color(u,v,a):color));norm.push([0,0,0])
 if(j&&(loop||i<n)){
 let l=j*cols+i,r=j*cols+(i+1)%cols
 idx.push(l-cols,r-cols,l,r,l,r-cols)
 }}
 if(typeof flip==='object'){
 let k=(Math.floor(m*.5)*n)*6,a=p[idx[k]],b=p[idx[k+1]],d=p[idx[k+2]]
 flip=dot(cross(sub(b,a),sub(d,a)),sub(a,flip))<0
 }
 for(let i=0;i<idx.length;i+=3){
 if(flip)[idx[i+1],idx[i+2]]=[idx[i+2],idx[i+1]]
 let a=idx[i],b=idx[i+1],d=idx[i+2],no=cross(sub(p[b],p[a]),sub(p[d],p[a]))
 for(let k of [a,b,d])norm[k]=add(norm[k],no)
 }
 if(loop)for(let row of [0,m*cols])if(Math.hypot(...sub(p[row],p[row+cols/2|0]))<.01){
 let no=norm.slice(row,row+cols).reduce(add)
 for(let i=row;i<row+cols;i++)norm[i]=no
 }
 g.parts.push({p,c,idx,norm:norm.map((v,i)=>unit(Math.hypot(...v)>1e-12?v:norm[i<cols?i+cols:i-cols])),mat})
}
function ball(o,r,c,mat=0,n=24,transform=a=>a){
 grid(n,n/2,(u,v)=>{let a=u*T,b=(v-.5)*P;return add(o,transform([r[0]*S(a)*C(b),r[1]*S(b),r[2]*C(a)*C(b)]))},c,mat,o)
}
function spline(list,t){
 let h=cl(t)*(list.length-1),i=Math.floor(h),f=h-i,at=j=>list[max(0,min(list.length-1,i+j))]
 return at(0).map((b,k)=>{let a=at(-1)[k],c=at(1)[k],d=at(2)[k];return b+.5*f*(c-a+f*(2*a-5*b+4*c-d+f*(3*(b-c)+d-a)))})
}
// Sweep an elliptical profile along a cubic centreline with a transported frame.
function tube(path,color,mat=0,n=12,m=0,ref=Z,ratio=1,ridges=0){
 let prev,frame
 m=m||max(5,(path.length-1)*4)
 grid(n,m,(u,t)=>{
 if(prev!==t){
 let a=spline(path,t),D=unit(sub(spline(path,t+.0001).slice(0,3),spline(path,t-.0001).slice(0,3)))
 if(abs(dot(ref,D))>.999)ref=abs(D[0])<.9?X:Y
 let A=unit(cross(ref,D)),B=cross(D,A);ref=B
 frame=[a.slice(0,3),max(.008,a[3]),A,B];prev=t
 }
 let [o,r,A,B]=frame,a=u*T;r*=1+ridges*C(6*a+2*t)
 return add(o,add(mul(A,C(a)*r),mul(B,S(a)*r*ratio)))
 },color,mat,false)
}
function rod(a,b,r,s,c,mat=0,n=20){
 let path=[[0,.001],[.001,r*.94],[.035,r],[.965,s],[.999,s*.94],[1,.001]].map(([t,w])=>[...mix(a,b,t),w])
 // Linear interpolation keeps the end caps planar.
 let d=unit(sub(b,a)),A=unit(cross(abs(d[2])>.95?Y:Z,d)),B=cross(d,A)
 grid(n,5,(u,v)=>{let [x,y,z,w]=path[Math.round(v*5)];return add([x,y,z],add(mul(A,w*C(T*u)),mul(B,w*S(T*u))))},c,mat,mix(a,b,.5))
}
function lathe(o,profile,c,mat=0,n=40,warp=v=>v){
 grid(n,profile.length-1,(u,t)=>{let [y,x,z=x]=profile[Math.round(t*(profile.length-1))];return add(o,warp([x*S(u*T),y,z*C(u*T)],u*T,t))},c,mat,profile[profile.length-1][0]<profile[0][0])
}
function line(points,r,c,mat=0,n=8){tube(points.map(p=>[...p,r]),c,mat,n,points.length*2)}
function leaf(a,b,w,N=Z,col=lime){
 let D=sub(b,a),U=unit(cross(N,D)),V=unit(cross(D,U))
 let pt=(x,t,h=0)=>add(mix(a,b,t),add(mul(U,w*x),mul(V,h+w*(.35*C(x*1.5)+.28)*S(t*P))))
 grid(8,10,(u,t)=>pt((u*2-1)*pow(S(t*P),.78),t),(u,t)=>tint(col,.85+.17*S(t*P)+.12*(u-.5)),0,true,false)
 line([0,.24,.5,.75,.96].map(t=>pt(0,t,1)),w*.05,tint(col,.61))
 for(let s of [-1,1])for(let j of [.16,.39])line([0,.5,1].map(t=>pt(s*.7*t,j+.27*t,1)),w*.029,tint(col,.68),0,5)
}
function curl(path,col=hair,ref=Z,ratio=.75){
 tube(path,(u,t)=>tint(col,(.76+.24*S(t*P)+.1*t)*(.98+.075*C(u*6*T+2*t)+.038*S(u*T*9))),1,24,22,ref,ratio,.039)
}
g=head
// Soft jaw with the cheeks widest just below eye level.
function width(t){return 185*(1-.09*t)*sqrt(max(0,1-t*t))}
function face(x,y){let t=(y-397)/171;return 75+163*sqrt(max(.001,1-t*t-(x/(185*(1-.09*t)))**2))}
grid(80,52,(u,v)=>{let a=u*T,b=(v-.5)*P; return [width(S(b))*S(a),397+171*S(b),75+163*C(b)*C(a)]},(u,v,[x,y,z])=>blend("ffd1a4","ff8871",.55*Math.exp(-(((abs(x)-103)/46)**2+((y-500)/20)**2))*cl(z/130)),2)
ball([0,501,face(0,501)-2],[5,6,5],"ffc093",2,14)
function stroke(list,col,offset=5,groupScale=1){
 tube(list.map(([x,y,r])=>[x,y,face(x,y)+offset,r]),col,2,10,18,Z,groupScale)
}
stroke([[-14,537,.2],[0,535,2.15],[14,537,.2]],"a04c37",3)
for(let s of [-1,1]){
 g=eyes
 let top=x=>431-12*x+6*x*x,bot=x=>495-10*x-64*x**4
 grid(36,16,(u,v)=>{let t=2*u-1,x=s*(79+55*t),y=top(t)*(1-v)+bot(t)*v;return [x,y,face(x,y)+4]},(u,v)=>blend("d49078","fff3de",v*3),2,s<0,false)
 // Iris panels trimmed to the lid curvature.
 grid(36,24,(u,v)=>{let q=2*u-1,x=74+30*q,t=(x-79)/55,k=sqrt(1-q*q),y=max(top(t),459-49*k)*(1-v)+min(bot(t),459+46*k)*v;return [s*x,y,face(x,y)+7]},(u,v,[x,y])=>{
 let r=Math.hypot((abs(x)-74)/30,(y-459)/49)
 return blend(blend("43191a","ffab13",((y-432)/62)**2),"501c0d",cl((r-.86)*8))},2,s<0,false)
 function spot(x,y,w,h,c,z){grid(24,6,(u,t)=>{let a=s*(x+w*S(u*T)*t),b=y+h*C(u*T)*t;return [a,b,face(a,b)+z]},c,2,s<0)}
 spot(73,456,11,22,"421915",10);spot(67,444,4.7,5.4,"fffaf0",13);spot(88,480,2,2.4,"ffe885",10)
 const side=(p,c,z,r)=>stroke(p.map(([x,y,w])=>[s*x,y,w]),c,z,r)
 side([[22,446,.3],[40,433,6],[85,422,10],[131,421,10],[151,411,.1]],"351413",12,.65)
 side([[141,420,1],[134,429,9],[132,448,5],[125,469,.1]],"351413",10)
 side([[117,418,.1],[131,413,5],[142,400,.1]],"351413",11)
 g=head
 side([[30,406,.1],[54,395,7],[101,379,6],[125,380,.1]],"60261b",5)
}
// Mane, ears and sculpted curls
ball([0,336,-41],[271,221,228],"78311e",1,56)
ball([0,432,-93],[258,211,173],"6c2819",1,44)
for(let s of [-1,1]){
 let mirror=p=>p.map(([x,...r])=>[s*x,...r])
 function lock(p,c,r=Z,d){curl(mirror(p),c,r,d)}
 ball([s*198,163,-37],[137,137,111],(u,v)=>tint("944020",.91+.09*C(u*T*12+v*7)),1,52,([x,y,z])=>[x,y,z+s*x*.23])
 ball([s*203,175,47],[71,73,30],"ffb969",0,36,([x,y,z])=>[x,y,z+s*x*.25])
 for(let i=0;i<9;i++){
 let a=-1.48+i*.51
 let ep=(b,r,z,w)=>[198+r*C(b),163+r*S(b),z+.23*r*C(b),w]
 lock([ep(a-.35,95,-19,17),ep(a,113,-13,32),ep(a+.38,125,-9,22),ep(a+.61,143,1,0)],"984321")
 }
 // Lower ring runs all the way around the back.
 for(let i=0;i<6;i++){
 let a=.79+i*.42
 function hp(b,y,r,w){return [r*S(b),y,-50+r*C(b)*.89,w]}
 lock([hp(a,335,168,24),hp(a,420,222,74),hp(a+.1,500,247,65),hp(a-.04,573,241,49),hp(a-.17,631+(i%2)*20,212,0)],i%2?"86341e":"943e20",[s*S(a),0,C(a)])
 }
 lock([[116,160,-34,18],[207,239,-49,78],[266,338,-33,60],[328,356,-23,35],[349,302,-17,0]],"9a4224")
 lock([[187,322,-27,35],[261,409,-38,68],[304,493,-34,59],[341,552,-20,29],[370,521,-5,0]],"9f4522")
 lock([[179,289,28,24],[221,344,59,71],[285,402,58,58],[346,445,35,36],[331,511,37,0]],"ac5027")
 lock([[166,344,86,42],[218,415,90,62],[265,479,90,45],[248,533,100,27],[215,541,113,0]],"914022")
 lock([[140,342,112,27],[183,411,130,47],[196,483,137,45],[155,537,140,29],[151,574,148,18],[185,571,150,0]],"a64924")
 lock([[146,344,128,18],[169,415,148,39],[168,467,153,36],[143,498,168,24],[117,495,176,0]],"b55429")
 lock([[41,166,5,21],[125,186,56,64],[204,267,74,61],[255,360,98,50],[308,398,101,32],[335,366,91,0]],"b3522b")
 lock([[73,220,102,14],[132,284,149,52],[177,362,166,43],[189,423,164,24],[165,465,170,0]],"8f391f")
 lock([[0,200,90,18],[83,184,125,44],[161,265,149,54],[221,310,147,40],[265,300,132,23],[266,258,121,0]],"ba582b")
 lock([[172,241,-111,7],[225,309,-127,64],[258,387,-88,56],[299,415,-57,34],[329,395,-35,0]],"a74b25")
 lock([[196,337,-133,10],[241,408,-113,51],[262,494,-80,47],[289,545,-34,33],[274,592,-20,15],[256,598,-22,0]],"8c3920")
 // Tiered back locks
 for(let i=0;i<3;i++){
 let y=146+i*112+11*s,h=i===0?3:27,z=i===0?-163:-226
 lock([[h,y-26,z+60,18],[h+78,y+26,z,76],[h+153,y+110,z+29,69],[h+230,y+160,z+89,46],[h+272,y+115,z+99,0]],i%2?"9c4021":"af4c24")
 lock([[24,y-25,z+37,20],[81,y+34,z-29,59],[120,y+107,z-41,58],[93,y+157,z-55,38],[46,y+161,z-62,0]],i%2?"a74824":"b45328")
 }
}
curl([[0,145,-83,18],[19,202,-193,75],[-8,284,-257,79],[-67,348,-293,56],[-127,360,-284,29],[-153,322,-278,0]],"ad4f24")
curl([[-25,300,-222,23],[-32,368,-270,67],[16,443,-291,58],[29,508,-284,39],[-10,558,-264,0]],"9f4023")
curl([[25,182,60,30],[15,134,65,34],[-11,99,66,19],[-48,92,61,11],[-72,106,60,0]],"c05f30")
curl([[12,207,139,27],[-46,242,174,58],[-107,326,203,64],[-165,379,203,48],[-232,382,173,26],[-256,346,163,0]],"b65229")
curl([[22,203,134,32],[64,269,193,60],[57,348,217,56],[29,411,242,34],[3,450,256,19],[-23,475,259,0]],"a54824")
curl([[61,199,105,23],[89,265,141,42],[103,325,185,39],[91,381,206,25],[64,441,237,0]],"994122")
curl([[12,207,147,27],[-13,264,207,47],[-22,338,234,37],[-36,436,260,0]],"ab4a23")
curl([[4,197,137,16],[33,226,204,44],[49,269,248,38],[29,308,267,23],[-19,332,269,0]],"cf6731")
g=root
for(let s of [-1,1]){
 let o=[s*165,0,0]
 rod([s*97,913,0],[s*165,1116,0],60,53,skin,2,32)
 let turn=([x,y,z])=>[x+s*.21*z,y,z]
 lathe(o,[[1226,0],[1226,78,116],[1220,82,120],[1194,82,118],[1188,78,115],[1188,0]],dark,0,40,([x,y,z])=>turn([x,y,z+43]))
 lathe(o,[[1210,78,116],[1205,84,122],[1190,83,121],[1186,77,115]],gold,3,40,([x,y,z])=>turn([x,y,z+43]))
 ball(add(o,[s*12,1169,53]),[79,53,107],leather,0,36,turn)
 lathe(o,[[1187,74,79],[1164,72,74],[1120,61,61],[1110,67,65],[1090,65,64],[1068,72,74],[1065,57]],"79351f")
 lathe(o,[[1098,61],[1099,75],[1095,79],[1060,84],[1054,82],[1053,68],[1057,64],[1070,62]],brass,3,56,([x,y,z],a,t)=>[x,y-.18*x*s+max(0,1-t*2)*max(0,22-50*abs(Math.atan2(S(a-.42*s),C(a-.42*s)))),z])
}
function skirtWarp([x,y,z],a,t){let k=1+(.02+.08*cl((y-833)/112))*C(10*a);return [k*x,y+6*S(5*a),z*k]}
lathe([0,0,0],[[823,104,100],[850,134,119],[895,177,148],[934,201,164],[936,204,167],[967,217,183],[972,199,165],[943,145,120],[932,0]],(u,t)=>tint(t>.46?cream:"9f4828",.94+.06*C(10*T*u)),0,120,skirtWarp)
g=body
rod([0,529,0],[0,695,0],43,53,skin)
lathe([0,0,0],[[632,47],[655,139,107],[695,163,123],[768,133,116],[849,126,108],[896,101,92],[926,0]],leather)
for(let s of [-1,1]){
 tube([[s*113,680,65,28],[s*86,704,104,34],[s*23,748,120,17]],cream,0,16,12,Z,.31)
}
lathe([0,0,0],[[790,125,112],[793,141,123],[800,143,126],[843,143,127],[849,138,124],[849,117,111]],"632818")
for(let s of [-1,1])for(let j of [0,1])line([[s*21,747+j*17,115],[s*10,754+j*17,120],[0,760+j*17,119]],3,"622818")
for(let y of [800,842])lathe([0,0,0],[[y-2,143,126],[y,145,128],[y+2,143,126]],"9a4b29")
for(let s of [-1,1]){
 line([[s*38,793,129],[s*41,800,129],[s*41,848,129],[s*35,855,129],[0,855,129],[-s*35,855,129]],8,gold,3,12)
 line([[s*38,793,129],[0,792,129],[-s*38,793,129]],8,gold,3,12)
 rod([s*40,824,136],[s*18,824,136],5,5,brass,3)
 line([[s*83,793,100],[s*85,820,106],[s*84,849,100]],9,leather)
}
for(let s of [-1,1]){
 g=s<0?sword:shield
 let a=[s*126,686,0],b=[s*234,789,98],h=[s*260,812,153]
 rod(a,b,51,39,skin,2,32)
 ball(b,[45,43,46],dark)
 rod(a,mix(a,b,.43),69,64,leather)
 rod(mix(a,b,.32),mix(a,b,.48),70,69,cream)
 rod(mix(a,b,.73),mix(b,h,.62),48,42,dark)
 for(let i=0;i<3;i++)rod(mix(mix(a,b,.73),mix(b,h,.62),i/3),mix(mix(a,b,.73),mix(b,h,.62),(i+.88)/3),50-i*2,49-i*2,i%2?"793521":"904228")
 ball(h,[41,38,39],skin,2)
}
g=sword
let guard=[-318,760,198],pommel=[-180,862,103],D=unit(sub(guard,pommel))
let at=t=>add(guard,mul(D,t))
rod(pommel,guard,21,24,dark)
for(let i=0;i<9;i++)rod(at(-188+i*20),at(-170+i*20),23,23,"77331c")
rod(at(-209),at(-176),30,30,gold,3)
rod(at(-15),at(15),84,84,gold,3,48);rod(at(-10),at(10),87,87,brass,3,48)
rod(at(13),at(21),65,60,"854228",3,40)
for(let i=0;i<4;i++){
 let o=add(at(-45-i*19),[0,9,34])
 tube([[...add(o,[-7,19,-7]),11],[...o,14],[...add(o,[8,-17,3]),13],[...add(o,[17,-28,-6]),7]],skin,2,14,12)
}
ball([-246,787,194],[24,17,17],skin,2,20)
let blade=[[-318,756,198,44],[-423,698,247,49],[-520,639,302,52],[-562,594,331,31],[-581,546,351,.2]]
grid(8,36,(u,t)=>{
 let p=spline(blade,t),d=unit(sub(spline(blade,t+.01).slice(0,3),spline(blade,t-.01).slice(0,3))),a=unit(cross(Z,d)),b=cross(d,a),[x,h]=[[1,0],[.25,.85],[.22,1],[-.94,.55],[-1,0],[-.94,-.55],[.22,-1],[.25,-.85]][Math.round(u*8)]
 return add(p.slice(0,3),add(mul(a,x*p[3]),mul(b,h*p[3]*.3)))},u=>[0,.125,.875].includes(u)?"fff7ed":"b7a7b8",3,[-520,639,302])
// Draped mantle with fluted panels and leaf appliques.
g=cape
function cloth(a,t,h=0){
 let w=S(a*1.18),r=(.36+.64*t)*(1+.125*C(a*P*5))
 return [-63*t*t+w*(156+312*t)*(.99+.04*r*C(5*a*P)),618+t*(303+106*a*a+33*C(4*P*a)), -38-(147+315*t*t)*r*C(a*1.2)-h]
}
grid(112,30,(u,t)=>cloth(u*2-1,t,-4),(u,t)=>tint("80771a",.85+.12*t),0,false,false)
for(let a of [-1,1])grid(2,30,(u,t)=>cloth(a,t,-4*u),"b89d2d",0,a<0,false)
grid(112,2,(u,t)=>cloth(u*2-1,1,-4*t),"b89d2d",0,false,false)
for(let a of [-.86,-.71,-.58]){
 let p=cloth(a,.76,-10),q=cloth(a-.088,.925,-10)
 leaf(p,q,20,[0,.3,1],"c7ae35")
}
grid(112,30,(u,t)=>cloth(u*2-1,t),(u,t)=>tint("868023",.88+.09*C(u*10*T)+.12*t),0,true,false)
grid(112,4,(u,t)=>cloth(u*2-1,.986+.015*t,1),"bfac39",0,true,false)
for(let a of [-.8,-.4,0,.4,.8]){
 for(let t of [.42,.76]){
 let p=cloth(a,t,7),q=cloth(a+(a===0?.04:Math.sign(a)*.055),t+.16,7)
 leaf(p,q,15,[a,-.52,-1],"d8bd39")
 }}
g=body
for(let i=0;i<3;i++){
 let o=[0,608+i*25,0]
 grid(80,18,(u,v)=>{let a=u*T,b=v*T,r=41*C(b);return [(161+i*9+r)*S(a),o[1]+(i-1)*31*S(a*2+.7)+26*C(a*2)+42*S(b), (138+i*10+r)*C(a)]},(u,t)=>tint(i===2?"88821d":"a19b21",.95+.035*C(6*T*t)),0,false)
}
for(let s of [-1,1]){
 leaf([s*14,656,206],[s*87,605,182],19,[s*.38,.1,1])
 leaf([s*94,685,184],[s*151,643,151],15,[s*.6,.1,1])
 leaf([s*6,655,-205],[s*89,601,-186],19,[s*.38,0,-1])
}
// A round shield of cracked stone with raised vines, moss and leaves.
g=shield
rod([260,812,130],[303,798,226],23,24,dark)
let center=[303,798,245],normal=unit([.53,.03,1]),right=unit(cross(Y,normal)),down=cross(normal,right)
function stone(x,y,h=0){return add(center,add(add(mul(right,x),mul(down,y)),mul(normal,h+76*sqrt(max(0,1-(x*x+y*y)/51000)))))}
ball(center,[217,228,77],"543631",0,56,([x,y,z])=>add(add(mul(right,x),mul(down,y)),mul(normal,z)))
// Clipped Voronoi stone plates in a convex dome
let seeds=[]
for(let i=0;i<43;i++){let a=i*2.4,r=sqrt(i)*38;seeds.push([r*C(a)+rand()*33,r*S(a)+rand()*32])}
for(let p of seeds){
 let poly=Array.from({length:72},(_,i)=>[215*C(T*i/72),225*S(T*i/72)])
 for(let q of seeds)if(q!==p){
 let d=sub(q,p),o=mix(p,q,.5),dist=a=>dot(sub(a,o),d),next=[]
 poly.forEach((a,i)=>{let b=poly[(i+1)%poly.length],u=dist(a),v=dist(b)
 if(u<=0)next.push(a)
 if((u<=0)!=(v<=0))next.push(mix(a,b,u/(u-v)))})
 poly=next
 }
 if(poly.length<3)continue
 let mid=mul(poly.reduce(add),1/poly.length),h=8+rand()*9,k=.89+rand()*.22
 grid(poly.length*2,5,(u,t)=>{let b=u*poly.length,i=Math.floor(b),q=mix(poly[i],poly[(i+1)%poly.length],b-i)
 let [f,z]=[[.985,-23],[.98,0],[.91,h*.78],[.8,h],[.49,h+1],[0,h+2]][Math.round(t*5)]
 return stone(...mix(mid,q,f),z)},(u,t)=>tint("b58f80",k*(.61+.39*cl(t*1.7))*(.95+rand()*.1)),0,false)
}
for(let side of [-1,1]){
 let stems=Array.from({length:26},(_,i)=>{
 let t=i/25;return stone(side*(-168+166*t+10*S(t*21)),side*(-24-t*194),23)})
 line(stems,9,"8b7a28",0,10)
 for(let j of [8,14,19,22]){
 for(let d of [-1,1]){
 let o=stems[j]
 leaf(o,add(o,add(mul(right,side*d*38),add(mul(down,side*(d===1?36:-43)),mul(normal,15)))),17,normal,j%2?"b3bd1a":"9eac17")
 }}
}
let moss=t=>stone(t*174,-t*124+7*S(6*t),24)
line(Array.from({length:36},(_,i)=>moss(i/17.5-1)),25,"79830b")
for(let i=0;i<380;i++){
 let t=rand()*2-1,o=add(moss(t),add(mul(down,rand()*54-27),mul(normal,rand()*17+10))),r=6+rand()*8
 ball(o,[r,r,r],tint("99a510",.73+rand()*.46),0,8)
}
module.exports=nodes
