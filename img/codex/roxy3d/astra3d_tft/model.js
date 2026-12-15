// Roxy study. Measurements in front-view pixels relative to the centre line.
// Model-space conversion and glTF packing are in build.js.
const {sin:S,cos:C,PI:P,pow,sqrt,abs,max,min}=Math,T=P*2
const add=(a,b)=>a.map((v,i)=>v+b[i]), sub=(a,b)=>a.map((v,i)=>v-b[i]), mul=(a,s)=>a.map(v=>v*s),dot=(a,b)=>a.reduce((s,v,i)=>s+v*b[i],0),unit=a=>mul(a,1/(Math.hypot(...a)||1)),cross=([a,b,c],[d,e,f])=>[b*f-c*e,c*d-a*f,a*e-b*d], mix=(a,b,t)=>add(mul(a,1-t),mul(b,t)),cl=t=>max(0,min(t,1))
const X=[1,0,0],Y=[0,1,0],Z=[0,0,1]
function rgb(c){return typeof c==='string'?c.match(/../g).map(x=>parseInt(x,16)):c}
const tint=(c,k)=>mul(rgb(c),k), blend=(a,b,t)=>mix(rgb(a),rgb(b),cl(t))


const nodes=[]
let g
function group(name,pivot=[0,1226,0],parent=null){
 g={name,pivot,parent,parts:[]}; nodes.push(g);return g
}
const root=group("Roxy"),body=group("Tunic",[0,894,0],root), head=group("Head",[0,541,20],body),eyes=group("Blink",[0,447,239],head),cape=group("Mantle",[0,616,-110],body),sword=group("Sword arm",[-147,679,0],body),shield=group("Guard",[147,679,0],body)
const skin="ffbb8c",leather="974022", dark="482032",gold="ffb433", brass="ffda70", cream="ffd387",green="328344",lime="d8ed50"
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
function ball(o,r,c,mat=0,n=16,transform=a=>a){
 grid(n,n/2,(u,v)=>{let a=u*T,b=(v-.5)*P;return add(o,transform([r[0]*S(a)*C(b),r[1]*S(b),r[2]*C(a)*C(b)]))},c,mat,o)
}
function spline(list,t){
 let h=cl(t)*(list.length-1),i=Math.floor(h),f=h-i,at=j=>list[max(0,min(list.length-1,i+j))]
 return at(0).map((b,k)=>{let a=at(-1)[k],c=at(1)[k],d=at(2)[k];return b+.5*f*(c-a+f*(2*a-5*b+4*c-d+f*(3*(b-c)+d-a)))})
}
// Sweep an elliptical profile along a cubic centreline with a transported frame.
function tube(path,color,mat=0,n=12,m=0,ref=Z,ratio=1,ridges=0){
 let prev,frame
 m=m||max(5,(path.length-1)*3)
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
function rod(a,b,r,s,c,mat=0,n=12){
 let path=[[0,.001],[.001,r*.94],[.035,r],[.965,s],[.999,s*.94],[1,.001]].map(([t,w])=>[...mix(a,b,t),w])
 // Linear interpolation keeps the end caps planar.
 let d=unit(sub(b,a)),A=unit(cross(abs(d[2])>.95?Y:Z,d)),B=cross(d,A)
 grid(n,5,(u,v)=>{let [x,y,z,w]=path[Math.round(v*5)];return add([x,y,z],add(mul(A,w*C(T*u)),mul(B,w*S(T*u))))},c,mat,mix(a,b,.5))
}
function lathe(o,profile,c,mat=0,n=26,warp=v=>v){
 grid(n,profile.length-1,(u,t)=>{let [y,x,z=x]=profile[Math.round(t*(profile.length-1))];return add(o,warp([x*S(u*T),y,z*C(u*T)],u*T,t))},c,mat,profile[profile.length-1][0]<profile[0][0])
}
function line(points,r,c,mat=0,n=8){tube(points.map(p=>[...p,r]),c,mat,n,points.length*2)}

// Folded leaves have a raised spine and a light-facing half.
function leaf(a,b,w,N=Z,col=lime){
 let D=sub(b,a),U=unit(cross(N,D)),V=unit(cross(D,U))
 grid(4,6,(u,t)=>{
 let k=S(P*t)**.78,x=2*u-1
 return add(mix(a,b,t),add(mul(U,x*w*k),mul(V,w*(.8-.51*abs(x))*k)))
 },(u,t)=>tint(blend("458e32",col,.22+.78*t**.5),[.68,.82,1.16,1,.92][u*4]),0,true,false)
}
function paint(a,b,c,t){return t<.57?blend(a,b,t/.57):blend(b,c,(t-.57)/.43)}
function metal(u,t,p){
 return paint("a6461a","ffa627","ffeb8e",cl(t*.66+.24+.26*C(u*T*3-.4)))
}
function trim(a,b,r,w,c=metal,n=16){
 let D=unit(sub(b,a)),A=unit(cross(abs(D[2])>.93?Y:Z,D)),B=cross(D,A)
 grid(n,5,(u,v)=>{
 let [t,f]=[[0,0],[0,.88],[.16,1],[.84,1],[1,.87],[1,0]][Math.round(v*5)]
 return add(mix(a,b,t),add(mul(A,C(u*T)*f*(r+t*(w-r))),mul(B,S(u*T)*f*(r+t*(w-r)))))
 },c,3)
}
g=head
const sp=(x,e)=>Math.sign(x)*abs(x)**e
function face(x,y){
 let t=(y-393)/178,k=sqrt(max(.001,1-t*t))
 return 70+171*k*max(.001,1-abs(x/(205*k))**2.55)**(1/2.55)
}
grid(46,26,(u,v)=>{
 let a=u*T,b=(v-.5)*P
 return [205*sp(S(a),2/2.55)*C(b),393+178*S(b),70+171*sp(C(a),2/2.55)*C(b)]
},(u,v,[x,y,z])=>blend(blend("ffe0ad","ef8159",cl((y-506)/100)),"ff785e",.71*Math.exp(-(((abs(x)-125)/47)**2+((y-490)/23)**2))*cl(z/95)),2)
function ink(p,c,z=6){
 tube(p.map(([x,y,r])=>[x,y,face(x,y)+z,r]),c,2,8,p.length*3,Z,.52)
}
ink([[-18,530,.1],[-6,527,2.45],[7,527,2.2],[16,530,.1]],"9f4335",4)
ball([0,496,face(0,496)-2],[7,6,7],"ffb47a",2,10)
for(let s of [-1,1]){
 let side=(p,c,z)=>ink(p.map(([x,...a])=>[s*x,...a]),c,z)
 side([[30,397,.2],[53,390,7],[100,376,9],[142,382,.2]],"682022",7)
 g=eyes
 let top=t=>424-12*t+8*t*t,bot=t=>488-10*t-56*t**4
 grid(24,6,(u,v)=>{let t=2*u-1,x=s*(83+57*t),y=top(t)*(1-v)+bot(t)*v;return [x,y,face(x,y)+5]},(u,v)=>blend("bf7062","fff9df",v*3),2,s<0,false)
 grid(26,13,(u,v)=>{let q=2*u-1,x=78+34*q,t=(x-83)/57,k=sqrt(max(0,1-q*q)),y=max(top(t),453-50*k)*(1-v)+min(bot(t),453+45*k)*v;return [s*x,y,face(x,y)+9]},(u,v,[x,y])=>{
 let r=Math.hypot((abs(x)-78)/34,(y-453)/46)
 return blend(paint("351220","bd5710","ffcd29",cl((y-427)/58)),"5f2010",cl((r-.85)*8))},2,s<0,false)
 function spot(x,y,w,h,c,z){grid(14,2,(u,t)=>{let a=s*(x+w*S(u*T)*t),b=y+h*C(u*T)*t;return [a,b,face(a,b)+z]},c,2,s<0)}
 spot(77,448,15,24,"371327",12);spot(77-s*10,436,6.4,7.3,"fffde9",16);spot(89,473,3,3.6,"fff891",13)
 side([[22,444,.2],[43,431,6],[89,420,10],[137,419,12],[163,403,.1]],"311022",15)
 side([[145,414,.2],[140,427,10],[137,444,5],[128,464,.1]],"311022",13)
 side([[117,418,.1],[137,411,5],[148,398,.1]],"311022",13)
 g=head
}
// Broad ridges instead of strands. Painted bands follow each lock's sweep.
function lock(p,col="b94e25",ref=Z,d=.78){
 tube(p,(u,t)=>{
 let a=u*T+.52*S(t*5),k=cl(.31+.56*S(P*t)+.16*C(3*a)+.11*S(a))
 let base=paint("4c1927",col,"df7130",k*.72)
 return blend(base,"ffbb57",(.35+.65*max(0,S(a))) * .48*max(0,1-abs(t-.42-.025*C(3*a))*11)**1.4)
 },1,18,(p.length-1)*5,ref,d,.048)
}
ball([0,339,-25],[298,249,260],(u,v)=>paint("55202b","95341e","c75b26",1-v),1,32)
ball([0,440,-97],[265,177,193],"702230",1,22)
for(let s of [-1,1]){
 const L=(p,c,d=.78,ref=Z)=>lock(p.map(([x,...r])=>[s*x,...r]),c,ref,d)
 // Recessed ear cups
 let rings=[[0,-107],[86,-87],[130,-53],[148,-7],[146,36],[130,78],[101,100],[89,97],[81,79],[74,86],[54,95],[0,103]]
 grid(32,11,(u,v)=>{
 let [r,z]=rings[Math.round(v*11)],x=r*C(u*T),y=r*S(u*T)
 return [s*(247+x),114+y,-26+z+.18*x]
 },(u,v)=>tint(["662331","702238","933323","ac4220","bd5625","d06a2c","b6491c","812523","ac4220","ffae51","ffce70","ffed96"][Math.round(v*11)],.91-.12*S(u*T)+.04*C(5*u*T)),1,s<0)
 L([[122,198,3,35],[221,293,-12,96],[278,402,-35,96],[351,451,-29,59],[388,409,-10,0]],"a44022")
 L([[213,362,-68,37],[279,453,-88,90],[300,550,-82,72],[259,611,-66,39],[278,652,-32,0]],"94341d")
 L([[123,248,64,34],[192,343,99,84],[224,445,119,72],[280,497,136,47],[329,464,135,0]],"ae4020")
 L([[167,310,112,28],[201,398,142,57],[196,471,152,56],[159,520,177,40],[166,564,190,25],[215,569,173,0]],"b94a22")
 L([[14,143,-41,24],[123,152,58,82],[208,215,87,88],[281,301,79,57],[350,302,64,27],[371,260,61,0]],"a5401e")
 L([[4,159,-61,38],[120,230,-171,111],[203,306,-164,104],[265,342,-140,68],[316,309,-122,0]],"b84819")
 L([[25,264,-159,40],[125,355,-231,107],[191,459,-221,94],[249,495,-198,57],[288,453,-169,0]],"9b3922")
 L([[23,361,-142,47],[90,444,-228,94],[102,533,-238,82],[161,595,-211,47],[195,587,-173,0]],"9b3d21")
}
lock([[0,132,27,65],[-15,150,-164,104],[-23,279,-246,111],[24,381,-284,78],[109,397,-286,41],[156,352,-270,0]])
lock([[51,333,-203,62],[-20,435,-270,92],[-33,510,-284,79],[10,570,-258,42],[0,617,-224,0]],"a1371c")
lock([[-10,143,26,38],[-76,189,137,88],[-177,260,165,75],[-260,268,157,45],[-299,212,139,0]])
lock([[15,153,64,44],[-44,239,181,93],[-117,332,214,77],[-201,366,226,47],[-257,318,199,0]],"c65523")
lock([[20,141,32,28],[112,188,125,81],[183,262,165,77],[211,344,186,56],[261,385,185,33],[305,363,166,0]])
lock([[33,180,82,38],[64,240,175,86],[79,319,225,78],[48,393,252,50],[0,446,266,0]],"a83e1e")
lock([[5,149,101,35],[10,208,193,58],[-13,282,242,50],[-21,356,257,28],[-8,404,264,0]],"b44522")
lock([[11,155,106,17],[59,179,189,51],[80,237,253,49],[57,284,290,31],[10,308,292,0]],"d35c22")
lock([[28,174,30,13],[19,75,55,41],[-33,36,66,32],[-103,61,68,0]],"cf5822")
// Lift gaze into the play camera before the animation pivots are bound.
function gaze([x,y,z],cy=430,cz=64){
 let a=.339;return [x,cy+(y-cy)*C(a)-(z-cz)*S(a),cz+(z-cz)*C(a)+(y-cy)*S(a)]
}
for(let node of [head,eyes]) for(let part of node.parts){
 part.p=part.p.map(v=>gaze(v));part.norm=part.norm.map(v=>gaze(v,0,0))
}
eyes.pivot=gaze(eyes.pivot)
// Wide planted boots with flared cuffs
g=root
for(let s of [-1,1]){
 let o=[s*173,0,0], turn=([x,y,z])=>[x+s*.22*z,y,z]
 rod([s*85,916,0],[s*168,1113,0],66,62,skin,2,18)
 lathe(o,[[1226,0],[1226,88,128],[1212,96,137],[1180,93,135],[1173,84,127],[1172,0]],dark,0,22,([x,y,z])=>turn([x,y,z+42]))
 lathe(o,[[1206,95,137],[1201,98,139],[1187,98,139],[1179,90,131]],metal,3,22,([x,y,z])=>turn([x,y,z+42]))
 ball(add(o,[s*12,1165,57]),[91,61,120],(u,t)=>paint("d27434","85321c","531b27",t),0,20,turn)
 lathe(o,[[1187,85,87],[1161,87,85],[1119,72],[1109,79],[1084,74],[1061,82],[1058,58]],(u,t)=>blend("602031","a44b26",t),0,18)
 lathe(o,[[1090,57],[1101,84],[1095,92],[1051,99],[1042,92],[1041,77],[1058,61]],metal,3,24,([x,y,z],a,t)=>[x,y-.17*x*s+max(0,1-t*2)*max(0,39-79*abs(Math.atan2(S(a-.28*s),C(a-.28*s)))),z])
}
let skirt=([x,y,z],a,t)=>{
 let k=1+(.03+.062*cl((y-831)/118))*C(8*a)
 return [k*x,y+10*C(4*a)-7*C(a),z*k]
}
lathe([0,0,0],[[823,139,121],[876,184,146],[936,213,174],[953,224,187],[969,228,191],[973,220,188],[967,195,165],[929,113,87],[917,0]],(u,t)=>tint(t<.375?blend("762031","cd5a25",t*4):t<.72?cream:"69262a",.89+.14*C(8*T*u)),0,56,skirt)
g=body
rod([0,510,0],[0,690,0],75,70,skin)
lathe([0,0,0],[[600,61],[645,153,123],[697,175,128],[779,143,120],[848,139,110],[908,117,93],[928,0]],(u,t)=>paint("65212a","a44723","6f2025",t))
for(let s of [-1,1])tube([[s*122,668,74,32],[s*85,708,111,36],[s*13,758,126,17]],cream,0,10,7,Z,.3)
lathe([0,0,0],[[778,128,110],[784,157,130],[794,160,134],[845,160,135],[854,155,133],[857,128,112]],(u,t)=>paint("a94f23","4b1b25","853320",t))
for(let s of [-1,1])line([[s*92,781,109],[s*95,814,111],[s*92,858,109]],13,"a14721")
// Continuous chamfer around a hollow buckle
grid(16,6,(u,v)=>{
 let a=u*T,[x,y,z]=[[53,41,119],[61,47,139],[58,45,158],[46,34,164],[36,26,157],[34,25,136],[38,26,121]][Math.round(v*6)]
 return [x*sp(C(a),.44),819+y*sp(S(a),.44),z]
},metal,3)
for(let s of [-1,1])trim([s*53,819,154],[s*18,819,154],10,7,metal,8)
// A pair of offset shawl folds
ball([0,597,20],[165,82,134],"488933",0,22)
for(let i of [0,1]){
 grid(40,10,(u,v)=>{
 let a=u*T,b=v*T,r=53*C(b)
 return [(172+i*14+r)*S(a),615+i*39+30*C(a*2)+(i?1:-1)*34*S(a*2+.42)+50*S(b),(144+i*19+r)*C(a)]
 },(u,v)=>paint("a8d93b",i?"398539":"65a72c","145840",.5+.47*S(v*T)),0)
}
for(let s of [-1,1]){
 leaf([s*7,679,219],[s*96,619,206],25,[s*.33,.1,1])
 leaf([s*108,680,192],[s*174,626,155],20,[s*.63,0,1])
}
// Five broad flutes sweep away from the boots
g=cape
function cloth(a,t,h=0){
 let w=S(a*1.29),f=C(5*a*P+.25),r=(.4+.6*t)*(1+.13*f)
 let flare=cl((-a-.46)*1.9)
 return [-132*t*t+w*(152+264*t+20*t*f)-flare*35*t*S(a*P*5),599+t*(312+74*a*a+37*f-55*a+flare*(22+84*S(a*P*5+.45))), -34-(182+357*t*t)*r*C(a*1.2)-h]
}
for(let k of [0,1])grid(50,14,(u,t)=>cloth(u*2-1,t,k?0:-10),(u,t)=>tint(k?paint("146149","308f45","81c238",t):blend("347530","98bf39",t),.9+.13*C(10*u*P+.25)),0,k===1,false)
for(let a of [-1,1])grid(1,14,(u,t)=>cloth(a,t,-10*u),"649737",0,a<0,false)
grid(50,1,(u,t)=>cloth(u*2-1,1,-10*t),"accc36",0,false,false)
grid(50,2,(u,t)=>cloth(u*2-1,.943+.055*t,2),"cedd51",0,true,false)
for(let a of [-.94,-.87,-.76])leaf(cloth(a,.55,-12),cloth(a,.93,-18),20,[.3,0,1],"e9dd51")
for(let a of [-.82,-.42,-.02,.38,.78]){
 let p=cloth(a,.49,8),q=cloth(a,.91,10)
 leaf(p,q,36,[a,-.65,-1],"e5ee62")
 
}
// Glove, plated vambrace, short puffed sleeve
for(let s of [-1,1]){
 g=s<0?sword:shield
 let a=[s*142,681,0],b=[s*241,781,85],h=[s*292,808,183]
 rod(a,b,57,45,skin,2,14)
 ball(b,[51,49,52],skin,2,12)
 ball(mix(a,b,.17),[86,79,84],leather,0,14)
 rod(a,mix(a,b,.48),82,72,leather)
 rod(mix(a,b,.35),mix(a,b,.54),78,79,cream)
 rod(b,h,57,49,dark)
 trim(mix(b,h,.06),mix(b,h,.27),60,59)
 rod(mix(b,h,.23),mix(b,h,.86),60,50,leather)
 trim(mix(b,h,.76),mix(b,h,.91),55,54)
 ball(h,[51,46,47],"632632",0,14)
}
const hand=group("Falchion",[-292,808,183],sword)
let D=unit([-.86,-.48,.30]),at=t=>add(hand.pivot,mul(D,t))
rod(at(-141),at(98),24,26,dark)
trim(at(-143),at(-108),33,38)
trim(at(67),at(106),104,96,metal,24)
trim(at(95),at(114),73,59,()=>"8a3d20")
let jewel=add(at(86),[23,0,93])
ball(jewel,[36,38,19],metal,3,12)
ball(add(jewel,[0,0,12]),[22,26,15],(u,t)=>blend("a4ff81","067465",t*1.5),3,8)
for(let i=0;i<3;i++){
 let o=add(at(-35+i*30),[0,13,36])
 tube([[...add(o,[-8,21,-10]),13],[...o,17],[...add(o,[10,-25,1]),15],[...add(o,[15,-34,-11]),7]],skin,2,8,6)
}
ball([-268,779,224],[27,19,18],skin,2,12)
let blade=[[...at(99),47],[-461,706,244,57],[-549,655,277,63],[-619,588,304,53],[-650,525,315,30],[-661,464,316,.1]]
// Wide facets and an ivory cutting edge
grid(10,16,(u,t)=>{
 let p=spline(blade,t),d=unit(sub(spline(blade,t+.01).slice(0,3),spline(blade,t-.01).slice(0,3))),a=unit(cross(Z,d)),b=cross(d,a),[x,h]=[[1,0],[.92,.74],[.29,1],[.24,1],[-.6,.52],[-1,0],[-.6,-.52],[.24,-1],[.29,-1],[.92,-.74]][Math.round(u*10)]
 return add(p.slice(0,3),add(mul(a,x*p[3]),mul(b,h*p[3]*.38)))},(u,t)=>blend(["dcffff","5071a0","648aba","b1eeff","95c0e5","fffde8","95c0e5","b1eeff","648aba","5071a0"][Math.round(u*10)],"fffbe3",.6*t**2+.66*max(0,1-abs(t-.49-.04*C(u*T))*11)),3)

g=shield
let center=[342,790,294],normal=unit([.36,-.35,1]),right=unit(cross(Y,normal)),down=cross(normal,right)
function local(x,y,h){return add(add(mul(right,x),mul(down,y)),mul(normal,h))}
function stone(x,y,h=0){return add(center,local(x,y,h+72*sqrt(max(0,1-(x*x+y*y)/68000))))}
rod([292,808,167],center,28,49,dark)
let ax=t=>add(center,mul(normal,t))
trim(ax(-71),ax(-19),212,232,()=>"553033",24)
trim(ax(-87),ax(-67),144,156,metal,20)
trim(ax(-94),ax(-81),115,115,()=>"63332d",20)
trim(ax(-27),ax(-3),234,243,metal,24)
trim(ax(-5),ax(24),242,235,()=>"3e3044",24)
ball(center,[239,246,73],"392e43",0,22,v=>local(...v))
let seeds=[[-174,-114],[-45,-195],[114,-159],[187,-58],[-84,-67],[56,-42],[-186,32],[-80,91],[65,87],[182,106],[-121,194],[14,204]]
for(let p of seeds){
 let poly=Array.from({length:24},(_,i)=>[244*C(T*i/24),250*S(T*i/24)])
 for(let q of seeds)if(q!==p){
 let d=sub(q,p),o=mix(p,q,.5),dist=a=>dot(sub(a,o),d),next=[]
 poly.forEach((a,i)=>{let b=poly[(i+1)%poly.length],u=dist(a),v=dist(b)
 if(u<=0)next.push(a)
 if((u<=0)!=(v<=0))next.push(mix(a,b,u/(u-v)))})
 poly=next
 }
 let mid=mul(poly.reduce(add),1/poly.length),h=24+9*S(p[1]),k=.97+.09*C(p[0])
 grid(poly.length*2,5,(u,t)=>{let b=u*poly.length,i=Math.floor(b),q=mix(poly[i],poly[(i+1)%poly.length],b-i)
 let [f,z]=[[.97,-31],[.97,1],[.91,h*.75],[.78,h],[.48,h+1],[0,h+2]][Math.round(t*5)]
 return stone(...mix(mid,q,f),z)},(u,t,a)=>tint(paint("3f354c","9e8991","beaa9e",cl(t*1.6)),k*(1.05-.001*(a[1]-750))),0)
}
// Moss cushions follow the diagonal seam. Ivy hugs opposite corners.
let moss=t=>stone(t*198,-t*125+10*S(5*t),33)
tube(Array.from({length:10},(_,i)=>[...moss(i/4.5-1),i===0||i===9?14:34]),"276025",0,10,16,normal)
for(let i=0;i<16;i++){
 let t=i/7.5-1,h=34+8*S(5*i),o=add(moss(t),local(0,12*C(4*i),22))
 let tuft=(p,w)=>ball(p,[w*1.12,w,w*.84],(u,v)=>paint("cdf543","7fb824","215829",v),0,10,v=>local(...v))
 tuft(o,h)
 tuft(add(o,local(11,31*S(3*i+1.4),9)),h*.64)
}
for(let s of [-1,1]){
 let vine=[[-175,-16],[-157,-84],[-114,-115],[-98,-189],[-42,-232]]
 let V=(x,y,z)=>stone(s*x,s*y,z)
 line(vine.map(([x,y])=>V(x,y,45)),11,"657622",0,8)
 for(let [x,y,u,v] of [[-96,-185,-175,-154],[-96,-185,-123,-101],[-96,-185,-33,-132],[-96,-185,-83,-255],[-96,-185,-11,-222],[-154,-85,-207,-51],[-154,-85,-108,-23],[-176,-26,-139,9]]){
 leaf(V(x,y,59),V(u,v,66),28,normal,s>0?"d8ef39":"b0d93e")
 }
}
module.exports=nodes




