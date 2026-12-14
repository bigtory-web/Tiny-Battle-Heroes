// 유물 쌓임 재기: node 밸런스/유물_쌓임.js [--seeds=40] [--only=id,a+b(같이 든 조합)] [--with=영웅id(팀에 꼭 넣기)] [--set=id.키=값,...(파일은 안 고치고 값만 바꿔 재기)] [--nohero] (2026-12-09 사용자: "플레이해서 밸런스 맞춰줘 스킬이랑 유물 조합 좋은지")
// 풀 영웅 13명에서 5명 무작위 팀끼리 거울 대결. 한쪽만 유물을 들고, 반대쪽 5명 체력·공격·방어를 몇 % 올려야 비기는지 = 유물 값.
//   쌓임 0번 / 절반 / 끝까지 세 번 잼. "한 판에 쌓이는 횟수"는 0번에서 시작한 판의 평균.
//   영웅별: 그 영웅이 팀에 있을 때와 없을 때 한 판에 쌓이는 횟수(쌓임 유물이 누구와 맞는지).
process.chdir(require('path').join(__dirname, '..'));
const D = require(process.cwd() + '/게임/data.js'), E = require(process.cwd() + '/게임/engine.js');
const arg = (k, d) => { const a = process.argv.find(x => x.startsWith('--' + k + '=')); return a ? a.slice(k.length + 3) : d; };
const SEEDS = +arg('seeds', 40), ONLY = arg('only', '').split(',').filter(Boolean), LV = +arg('lv', 1);
arg('set', '').split(',').filter(Boolean).forEach(x => { const [k, v] = x.split('='), [id, key] = k.split('.'); D.skills.list.find(s => s.id === id)[key] = +v; });
const rel = id => D.skills.list.find(s => s.id === id), mk = (id, kn) => id.split('+').map(x => ({ id: x, keep: { n: kn < 0 ? rel(x).max : Math.round(rel(x).max * kn) } }));
const heroes = D.recruit.pool.map(id => D.heroes.find(h => h.id === id));
const rng = seed => () => { seed = (seed + 0x6D2B79F5) | 0; let x = Math.imul(seed ^ (seed >>> 15), 1 | seed); x = (x + Math.imul(x ^ (x >>> 7), 61 | x)) ^ x; return ((x ^ (x >>> 14)) >>> 0) / 4294967296; };
const place = L => L.slice().sort((a, b) => (a.range === 'melee' ? 0 : 1) - (b.range === 'melee' ? 0 : 1)).map((h, i) => ({ id: h.id, slot: i, level: LV, star: 1 }));
function pick(s, pool, n) { const r = rng(s * 131 + 7), L = pool.slice(), t = []; for (let k = 0; k < n; k++) t.push(L.splice(Math.floor(r() * L.length), 1)[0]); return t; }
const allUp = (u, m) => { u.maxHp *= 1 + m; u.hp *= 1 + m; u.atk *= 1 + m; u.def *= 1 + m; };
function score(id, kn, m, teamOf) { let w = 0, n = 0; for (let s = 1; s <= SEEDS; s++) for (const sw of [0, 1]) {
  const t = teamOf(s), sk = mk(id, kn), b = E.createBattle(D, t, t.map(x => ({ ...x })), sw ? { seed: s * 7 + 3, enemySkills: sk } : { seed: s * 7 + 3, skills: sk });
  const X = sw ? b.E : b.A, Y = sw ? b.A : b.E, M0 = X.reduce((a, u) => a + u.maxHp, 0); Y.forEach(u => allUp(u, m));
  while (!b.result && b.time < 120) b.step(); const left = S => S.reduce((a, u) => a + Math.max(0, u.alive ? u.hp : 0), 0); w += (left(X) - left(Y)) / M0; n++; } return 0.5 + w / n; }
function value(id, kn, teamOf) { let lo = -0.2, hi = 3; if (score(id, kn, hi, teamOf) > 0.5) return Infinity; if (score(id, kn, lo, teamOf) < 0.5) return -Infinity; for (let i = 0; i < 8; i++) { const m = (lo + hi) / 2; if (score(id, kn, m, teamOf) > 0.5) lo = m; else hi = m; } return (lo + hi) / 2; }
// 한 판에 쌓이는 횟수(0에서 시작) — 아군 쪽에만 유물
function gain(id, teamOf) { let g = 0, n = 0, T = 0; for (let s = 1; s <= SEEDS; s++) { const t = teamOf(s), r = E.battle(D, t, t.map(x => ({ ...x })), { seed: s * 7 + 3, skills: mk(id, 0) }); const k = (r.relics || [])[0]; g += k && k.keep ? k.keep.n : 0; T += r.time || 0; n++; } return { g: g / n, t: T / n }; }
const pct = x => isFinite(x) ? Math.round(x * 1000) / 10 + '%' : (x > 0 ? '300%+' : '-20%-'), r1 = x => Math.round(x * 10) / 10;
const WITH = arg('with', '').split('+').filter(Boolean).map(id => heroes.find(h => h.id === id)), teamRand = s => place(WITH.concat(pick(s, heroes.filter(h => !WITH.includes(h)), 5 - WITH.length)));
const withH = h => s => place([h].concat(pick(s, heroes.filter(x => x !== h), 4))), withoutH = h => s => place(pick(s, heroes.filter(x => x !== h), 5));
const ids = ONLY.length ? ONLY : D.skills.pool;
console.log('| 유물 | 최대 | 한 판에 쌓임 | 최대까지 판 수 | 값(0번) | 값(절반) | 값(끝) |\n|---|---|---|---|---|---|---|');
const G = {};
for (const id of ids) { const d = rel(id.split('+')[0]), g = gain(id, teamRand); G[id] = g.g;
  console.log(`| ${id.split('+').map(x => rel(x).name).join(' + ')} | ${d.max} | ${r1(g.g)} | ${g.g ? r1(d.max / g.g) : '∞'} | ${pct(value(id, 0, teamRand))} | ${pct(value(id, 0.5, teamRand))} | ${pct(value(id, -1, teamRand))} |`); }
if (!process.argv.includes('--nohero') && !ONLY.length) { console.log('\n영웅이 있을 때 / 없을 때 한 판에 쌓이는 횟수 (쌓임 유물)\n| 영웅 | ' + ids.filter(id => D.skills.list.find(s => s.id === id).kind === 'stack').map(id => D.skills.list.find(s => s.id === id).name).join(' | ') + ' |\n|---|---|---|---|---|');
  for (const h of heroes) console.log('| ' + h.name + ' | ' + ids.filter(id => D.skills.list.find(s => s.id === id).kind === 'stack').map(id => r1(gain(id, withH(h)).g) + ' / ' + r1(gain(id, withoutH(h)).g)).join(' | ') + ' |'); }
