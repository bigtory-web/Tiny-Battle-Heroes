// 평타 직업 궁극기 필요 에너지(hero.ultCost)를 "한 판에 몇 번"으로 맞추기 (2026-11-29)
// 사용자: "평타위주는 2번 아니면 3번" / "전원해보자". 3번 = 11-28 안에서 50%·75%였던 영웅, 나머지 2번. 3번이 안 나오면 2번으로.
// 측정: 실제 길이 전투(양쪽 체력 ×0.6) 거울전, 팀원은 판마다 같은 직업 무작위. 필요 에너지 15~100을 5씩 바꿔 가장 가까운 값.
// node 밸런스/궁극기_횟수.js [--seeds=120] [--names=키츠,팽] → 밸런스/궁극기_횟수.json
process.chdir(require('path').join(__dirname, '..'));
const fs = require('fs'), D = require(process.cwd() + '/게임/data.js'), E = require(process.cwd() + '/게임/engine.js');
const arg = (k, d) => { const a = process.argv.find(x => x.startsWith('--' + k + '=')); return a ? a.split('=')[1] : d; };
const N = +arg('seeds', 120), IDS = arg('names', '') ? arg('names').split(',') : null;
const THREE = ['팽', '로빈', '아이리스', '캐넌', '섀도', '레이븐']; /* 2026-11-30 블레이크·키츠·지프는 2번으로(궁극기 연계 패시브라 덜 자주, 사용자: "자주시면 차라리 덜자주로해") */
const JOBS = ['guardian', 'warrior', 'archer', 'mage', 'bard'], byJob = {}, slots = [0, 1, 3, 6, 4];
D.heroes.filter(h => !h.mob).forEach(h => (byJob[h.job] = byJob[h.job] || []).push(h.id));
const rng = s => () => { s = (s + 0x6D2B79F5) | 0; let x = Math.imul(s ^ (s >>> 15), 1 | s); x = (x + Math.imul(x ^ (x >>> 7), 61 | x)) ^ x; return ((x ^ (x >>> 14)) >>> 0) / 4294967296; };
function casts(h, cost) { const keep = h.ultCost, jobs = JOBS.slice(); if (h.job === 'assassin') jobs[4] = 'assassin'; const idx = jobs.indexOf(h.job); h.ultCost = cost; let c = 0;
  for (let s = 1; s <= N; s++) { const r = rng(s * 131 + 7), team = jobs.map((j, i) => ({ id: i === idx ? h.id : byJob[j][Math.floor(r() * byJob[j].length)], slot: slots[i], level: 1, star: 1 }));
    const b = E.createBattle(D, team, team.map(x => ({ ...x })), { seed: s * 7 + 3 }); [...b.A, ...b.E].forEach(u => { u.maxHp *= 0.6; u.hp *= 0.6; });
    while (!b.result && b.time < 90) b.step(); c += b.A[idx].stats.ults; }
  if (keep === undefined) delete h.ultCost; else h.ultCost = keep; return c / N; }
const L = D.heroes.filter(h => !h.mob && ['warrior', 'archer', 'assassin'].includes(h.job) && !(h.ult && h.ult.trig) && (!IDS || IDS.includes(h.name))), OUT = [];
for (const h of L) { const want = THREE.includes(h.name) ? 3 : 2, grid = []; for (let c = 100; c >= 15; c -= 5) grid.push([c, casts(h, c)]);
  const pick = w => grid.reduce((b, g) => Math.abs(g[1] - w) < Math.abs(b[1] - w) - 0.05 ? g : b); /* 0.05 안쪽이면 더 높은(드문) 값 */
  let p = pick(want), tier = want, note = ''; if (want === 3 && p[1] < 2.6) { p = pick(2); tier = 2; note = '3번 안 나옴 → 2번'; }
  const o = { name: h.name, job: h.job, grade: h.grade || 1, want, tier, cost: p[0], casts: +p[1].toFixed(2), at100: +grid[0][1].toFixed(2), note }; OUT.push(o);
  console.log(o.name, o.job, '목표', want + '번', '→ 필요 에너지', o.cost, o.casts + '번', '(100일 때', o.at100 + '번)', note); }
const OF = '밸런스/궁극기_횟수.json', prev = IDS && fs.existsSync(OF) ? JSON.parse(fs.readFileSync(OF, 'utf8')).heroes.filter(o => !IDS.includes(o.name)) : [];
fs.writeFileSync(OF, JSON.stringify({ seeds: N, at: new Date().toISOString(), heroes: prev.concat(OUT) }, null, 1));
