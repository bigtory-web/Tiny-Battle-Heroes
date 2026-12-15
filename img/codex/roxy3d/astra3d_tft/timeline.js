// The two-second idle cycle straddles the matching endpoints of Attack.
// Finish with six seconds of eased spin and three breaths.
function shot(i,board=false){
 let t=i/30,u=Math.max(0,Math.min(1,(t-4)/6))
 let a=2*Math.PI*(u<.14?u*u/.28:u>.86?.86-(1-u)**2/.28:u-.07)/.86
 let attack=t>=2&&t<4
 return [(board?.335:.16)+a,board?Math.PI/4:.185,attack?t-2:t>=4?t-2:t,attack?2:0,board?.583:.605]
}
module.exports=shot




