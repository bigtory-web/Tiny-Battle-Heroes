process.chdir(__dirname)
const {execFileSync}=require('child_process')
const ff=(...args)=>execFileSync('ffmpeg',['-v','error','-y',...args],{stdio:'inherit'})
let shots=[
 ['Front',0,.09,0],['Shield side',-.65,.26,.21],['Sword side',.81,.22,.51],
 ['Profile',-1.57,.16,.1],['Back',Math.PI,.22,.17],['Cape',2.42,.32,.11],
 ['High guard',.16,.185,.48,2],['Follow-through',.31,.2,.86,2],['Board   /   45°',.335,Math.PI/4,0,0,.583]
]
execFileSync(process.execPath,['render.js','proof','1350',...shots.map(s=>s.slice(1).join(','))],{stdio:'inherit'})
let bg='0x0b1527',gold='0xffca72',white='0xfff2d5'
let filters=['scale=540:540:flags=lanczos','pad=540:594:0:0:'+bg,'tile=3x3:padding=12:color='+bg,'pad=1716:1980:36:142:'+bg]
function text(label,x,y,size,color=white,font='segoeuib'){
 filters.push("drawtext=fontfile='C\\:/Windows/Fonts/"+font+".ttf':text='"+label+"':x="+x+":y="+y+":fontsize="+size+":fontcolor="+color)
}
text('Roxy',39,36,74,white,'georgiab')
text('GROVE  GUARDIAN    /    TANK',294,69,25,gold)
text('49,450 TRIANGLES      /      3 CLIPS', 'w-text_w-42',70,23,'0x94c9c7')
shots.forEach(([label],i)=>{
 let x=36+552*(i%3),y=142+606*Math.floor(i/3)+559
 text('0'+(i+1),x+6,y,21,gold)
 text(label,x+57,y-2,24)
})
ff('-i','tmp_frames/f%d.png','-vf',filters.join(','),'-frames:v','1','Review.png')
ff('-i','Roxy_tft.mp4','-filter_complex','fps=15,scale=420:420:flags=lanczos,split[g][p];[p]palettegen=stats_mode=diff[pal];[g][pal]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle','-loop','0','Roxy_tft-preview.gif')
