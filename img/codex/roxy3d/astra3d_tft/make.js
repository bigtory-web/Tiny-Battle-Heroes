// Rebuild from source in this directory using Node and local FFmpeg.
process.chdir(__dirname)
const fs=require('fs'),{execFileSync}=require('child_process')
function run(cmd,...args){execFileSync(cmd,args.map(String),{stdio:'inherit'})}
function node(name,...args){run(process.execPath,name+'.js',...args)}
function ff(...args){run('ffmpeg','-hide_banner','-loglevel','error','-y',...args)}
const frames='tmp_frames/f%d.png'
if(!process.argv.includes('--media')){
 node('build')
 node('check')
}
if(!process.argv.includes('--review'))for(let angle of (process.argv.includes('--board')?['board']:['film','board'])){
 console.log(new Date(),angle)
 node('render',angle,1800)
 ff('-framerate',30,'-i',frames,'-frames:v',300,'-vf','scale=1080:1080:flags=lanczos:out_color_matrix=bt709,format=yuv420p','-colorspace','bt709','-color_trc','bt709','-color_primaries','bt709','-c:v','libx264','-crf',16,'-preset','fast','-movflags','+faststart',angle==='film'?'Roxy_tft.mp4':'Roxy_tft-board.mp4')
}
node('viewer')
node('extras')
node('verify')
// Only clean the render names written by this build, inside a real local directory.
if(fs.realpathSync('tmp_frames')!==require('path').join(fs.realpathSync('.'),'tmp_frames'))throw Error('Unexpected temp path')
for(let i=0;i<300;i++){
 const file='tmp_frames/f'+i+'.png'
 if(fs.existsSync(file))fs.unlinkSync(file)
}
fs.unlinkSync('tmp_frames/check.txt')
if(!fs.readdirSync('tmp_frames').length)fs.rmdirSync('tmp_frames')
console.log(new Date(),'done')


