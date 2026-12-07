global.window=global;global.IDLE_DATA=undefined;
require('../../../data.js');
const D=global.IDLE_DATA||window.IDLE_DATA;
console.log(D.recruit.openBuild.join(' '));
