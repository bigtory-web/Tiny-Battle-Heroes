// 봇 행동 기록: 봇이 스테이지마다 무엇을 했는지(전투·이벤트·상점·전리품·레벨업·패배) 모아 웹페이지로 봐요 (2026-12-15)
// 사용자: "스테이지별로 AI가 어떤 행동을 했는지가 필요해. 지금은 결과론적인 것만 보니까 과정이 좀 부족해."
// 돌리기: node 밸런스/봇_행동기록.js [--seeds=20] [--ch=1]  →  밸런스/행동기록/data.json(목록·이름표) + data_<챕터>_<난이도>.json(기록). 20시드에 약 3분
// 보기: http://localhost:8765/밸런스/행동기록/index.html
// 설정: 챕터(기본 1장) × 난이도 3, 업그레이드 안 찍음(대시보드와 같음), 종은 안 울림(봇 기본)
process.chdir(require('path').join(__dirname, '..'));
const fs = require('fs'), D = require(process.cwd() + '/게임/data.js'), E = require(process.cwd() + '/게임/engine.js'), { save } = require('./기록.js');
const SEEDS = +((process.argv.find(a => a.startsWith('--seeds=')) || '--seeds=20').split('=')[1]);
const CHS = ((process.argv.find(a => a.startsWith('--ch=')) || '--ch=1').split('=')[1]).split(',').map(Number); /* 2026-12-15 기본 1장만(사용자: "1장만 하면 됨"). 셋 다: --ch=1,2,3 */
const OUT = '밸런스/행동기록'; fs.mkdirSync(OUT, { recursive: true });

// 이름표: 화면에 영어 id 대신 한글 이름을 보여 주려고
const nameMap = (list) => { const m = {}; (Array.isArray(list) ? list : Object.keys(list || {}).map(k => Object.assign({ id: k }, list[k]))).forEach(x => { if (x && x.id != null && x.name) m[x.id] = x.name; }); return m; };
const names = { heroes: nameMap(D.heroes), relics: nameMap(D.skills.list), crystals: nameMap((D.crystals || {}).list), potions: nameMap((D.potions || {}).list),
  events: Object.assign({ fork: '갈림길' }, ...Object.keys(D.events.info || {}).map(k => ({ [k]: D.events.info[k].name }))), tags: Object.assign({}, ...Object.keys(D.races || {}).map(k => ({ ['r:' + k]: D.races[k] })), (D.elements || {}).names || {}) }; /* 양탄자 꼬리표: 'r:종족' 또는 속성 */

const r2 = x => typeof x === 'number' ? Math.round(x * 100) / 100 : x;
const combos = [], summary = {}, t0 = Date.now();
for (const ch of CHS) for (const df of ['easy', 'normal', 'hard']) {
  const d = E.difficultyData(E.chapterData(D, ch), df), runs = [];
  for (let s = 1; s <= SEEDS; s++) {
    const R = E.campaign(d, { seed: s, meta: { mode: 'meta', nodes: {} }, trace: true });
    R.trace.forEach(t => { for (const k in t) t[k] = r2(t[k]); });
    runs.push({ seed: s, cleared: R.cleared, total: R.total, time: Math.round(R.time), battleTime: Math.round(R.battleTime), idleTime: Math.round(R.idleTime), resets: R.runs.length, trace: R.trace });
  }
  const names10 = [], losses = [];
  runs.forEach(r => r.trace.forEach(t => { if (t.k === 'battle') { names10[t.s] = t.name; if (!t.win) losses[t.s] = (losses[t.s] || 0) + 1; } }));
  names10.forEach((n, i) => { summary['챕터' + ch + ' ' + df + ' ' + n] = { 판당패배: r2((losses[i] || 0) / SEEDS) }; });
  combos.push({ chapter: ch, diff: df, file: 'data_' + ch + '_' + df + '.json' }); fs.writeFileSync(OUT + '/data_' + ch + '_' + df + '.json', JSON.stringify(runs)); /* 조합마다 파일을 나눠 페이지가 고른 것만 읽어요 */
  console.log('챕터', ch, df, '완료', ((Date.now() - t0) / 1000).toFixed(1) + '초');
}
const rec = save('봇_행동기록', summary, { chapters: CHS, seeds: SEEDS, meta: 'none', bell: 'never' });
fs.writeFileSync(OUT + '/data.json', JSON.stringify({ at: rec.rec.at, commit: rec.rec.commit, seeds: SEEDS, names, combos }));
console.log('저장:', OUT + '/data.json + data_챕터_난이도.json 9개 | 기록:', rec.file);
