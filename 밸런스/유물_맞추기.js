// 유물 가치 맞추기: node 밸런스/유물_맞추기.js --ids=burnfront,burnarcher [--seeds=120] [--check] [--count=burnhuman] → 밸런스/유물_맞추기.md (2026-12-04)
// 목표: 유물 1개 = 같은 등급 영웅 0.5명분 (사용자: "영웅 0.5개 급으로도해"). 영웅 총가치는 등급 한 칸 +12%(1 · 1.12 · 1.24 · 1.36).
//   5명 팀(65명 무작위)에서 유물 쪽 vs 유물 없이 5명 전원 체력·공격·방어 +m 쪽. 비기는 m = 유물 가치(팀 능력치 %).
//   목표 m = 0.5 × 등급 배율 ÷ (5 × 65명 평균 등급 배율). 능력치를 다 같이 올리면 총가치도 거의 같은 비율로 오른다는 총가치.js 가정을 그대로 씀.
// 기대 인원: 판마다 65명에서 5명 무작위(사용자: "지금은 65명다씀", "5칸이지") → 꼬리표 유물은 실제로 나오는 인원만큼 붙음. 열 유물은 근접부터 앞 칸(0·1·2 = 전방열)에 세워 열을 채움.
// 측정은 궁극기_맞추기.js와 같음: 체력 ×0.6(약 14초), 자리별 체력·공격 ±25% 섞기, 양쪽 자리 바꿔 한 번씩, 남은 체력 차로 점수.
// --check: 지금 amount 그대로 가치만 잼. --count=id: 그 유물 범위 인원을 0~5명으로 고정해 가치가 인원 따라 커지는지 봄.
process.chdir(require('path').join(__dirname, '..'));
const fs = require('fs'), D = require(process.cwd() + '/게임/data.js'), E = require(process.cwd() + '/게임/engine.js');
const arg = (k, d) => { const a = process.argv.find(x => x.startsWith('--' + k + '=')); return a ? a.split('=')[1] : d; };
const SEEDS = +arg('seeds', 120), HPK = 0.6, JIT = 0.25, GF = [1, 1.12, 1.24, 1.36], LV = 1;
const JOBS = ['guardian', 'warrior', 'archer', 'mage', 'bard', 'assassin'];
const heroes = D.heroes.filter(h => !h.mob && JOBS.includes(h.job)), avgGF = heroes.reduce((a, h) => a + GF[(h.grade || 1) - 1], 0) / heroes.length;
const rng = seed => () => { seed = (seed + 0x6D2B79F5) | 0; let x = Math.imul(seed ^ (seed >>> 15), 1 | seed); x = (x + Math.imul(x ^ (x >>> 7), 61 | x)) ^ x; return ((x ^ (x >>> 14)) >>> 0) / 4294967296; };
const relic = id => D.skills.list.find(s => s.id === id);
const place = L => L.slice().sort((a, b) => (a.range === 'melee' ? 0 : 1) - (b.range === 'melee' ? 0 : 1)).map((h, i) => ({ id: h.id, slot: i, level: LV, star: 1 }));
function pick(s, pool, n) { const r = rng(s * 131 + 7), L = pool.slice(), t = []; for (let k = 0; k < n; k++) t.push(L.splice(Math.floor(r() * L.length), 1)[0]); return t; }
const teamRand = s => place(pick(s, heroes, 5));
const allUp = (u, m) => { u.maxHp *= 1 + m; u.hp *= 1 + m; u.atk *= 1 + m; u.def *= 1 + m; };
let covered = 0, coveredN = 0;
function score(id, m, teamOf) { let w = 0, n = 0; for (let s = 1; s <= SEEDS; s++) for (const sw of [0, 1]) {
  const t = teamOf(s), o = { seed: s * 7 + 3 }, sk = [{ id }], b = sw ? E.createBattle(D, t, t.map(x => ({ ...x })), { ...o, enemySkills: sk }) : E.createBattle(D, t, t.map(x => ({ ...x })), { ...o, skills: sk });
  const r = rng(s * 977 + 11); b.A.forEach((u, i) => { const fh = 1 - JIT + 2 * JIT * r(), fa = 1 - JIT + 2 * JIT * r(); [u, b.E[i]].forEach(v => { v.maxHp *= fh * HPK; v.hp *= fh * HPK; v.atk *= fa; }); });
  const X = sw ? b.E : b.A, Y = sw ? b.A : b.E, M0 = X.reduce((a, u) => a + u.maxHp, 0); Y.forEach(u => allUp(u, m)); covered += X.filter(u => u.relBurn).length; coveredN++;
  while (!b.result && b.time < 90) b.step(); const left = S => S.reduce((a, u) => a + Math.max(0, u.alive ? u.hp : 0), 0); w += (left(X) - left(Y)) / M0; n++; } return 0.5 + w / n; }
function value(id, teamOf) { let lo = -0.3, hi = 1; if (score(id, hi, teamOf) > 0.5) return Infinity; if (score(id, lo, teamOf) < 0.5) return -Infinity; for (let i = 0; i < 9; i++) { const m = (lo + hi) / 2; if (score(id, m, teamOf) > 0.5) lo = m; else hi = m; } return (lo + hi) / 2; }
const pct = x => Math.round(x * 1000) / 10 + '%', r3 = x => Math.round(x * 1000) / 1000;
let md = '# 유물 맞추기 (' + new Date().toISOString().slice(0, 10) + ')\n\n- 목표: 같은 등급 영웅 0.5명분 = 팀 5명 능력치 +(0.5 × 등급 배율 ÷ (5 × 65명 평균 등급 배율 ' + r3(avgGF) + ')). 판 ' + SEEDS + '개 × 양쪽.\n- 값 = 유물 없는 쪽 5명 체력·공격·방어를 몇 % 올려야 비기나.\n\n';
const ids = arg('ids', '').split(',').filter(Boolean), CHECK = process.argv.includes('--check'), CNT = arg('count', '');
if (ids.length) { md += '| 유물 | 등급 | 목표 | amount 전 → 후 | 잰 값 | 평균 붙은 인원 |\n|---|---|---|---|---|---|\n';
  for (const id of ids) { const d = relic(id), tgt = 0.5 * GF[d.grade - 1] / (5 * avgGF), a0 = d.amount;
    if (!CHECK) { let lo = 0, hi = 4; for (let i = 0; i < 10; i++) { d.amount = (lo + hi) / 2; if (score(id, tgt, teamRand) > 0.5) hi = d.amount; else lo = d.amount; } d.amount = r3((lo + hi) / 2); }
    covered = coveredN = 0; const v = value(id, teamRand), cv = coveredN ? covered / coveredN : 0;
    const line = `| ${d.name} | ${d.grade} | ${pct(tgt)} | ${a0} → ${d.amount} | ${pct(v)} | ${Math.round(cv * 100) / 100} |`; md += line + '\n'; console.log(line); } }
if (CNT) { const d = relic(CNT), ok = h => h.el !== 'fire' && (d.tag ? (d.tag.job ? h.job === d.tag.job : d.tag.race ? h.race === d.tag.race : h.el === d.tag.el) : true), IN = heroes.filter(ok), OUT = heroes.filter(h => !ok(h));
  md += '\n## ' + d.name + ' 인원별 (amount ' + d.amount + ')\n\n| 범위 안 인원 | 잰 값 | 1명당 |\n|---|---|---|\n';
  for (let k = 0; k <= 5; k++) { const v = value(CNT, s => place(pick(s, IN, k).concat(pick(s + 5000, OUT, 5 - k)))), line = `| ${k} | ${pct(v)} | ${k ? pct(v / k) : '—'} |`; md += line + '\n'; console.log(line); } }
fs.writeFileSync('밸런스/유물_맞추기.md', md); console.log('\n' + md);
