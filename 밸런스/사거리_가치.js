// 사거리 1칸의 가치(조합 안): node 밸런스/사거리_가치.js [--seeds=120] → 밸런스/사거리_가치.md (2026-12-04)
// 사용자: "사거리도 비교해서 1칸당 가치도 알수있는거아니야?" 직업_가치.js와 같은 팀(1성 일반 무작위 5명, 근접 앞·원거리 뒤, 스킬 끔).
// 양쪽 팀이 같고, 한 자리 영웅만 A쪽은 사거리 +1칸(RC 다음 값). B쪽 같은 영웅 체력·공격을 ×k 해서 비기는 k → 1칸 = 능력치 (k − 1).
process.chdir(require('path').join(__dirname, '..'));
const fs = require('fs'), D = require(process.cwd() + '/게임/data.js'), E = require(process.cwd() + '/게임/engine.js');
const arg = (k, d) => { const a = process.argv.find(x => x.startsWith('--' + k + '=')); return a ? a.split('=')[1] : d; };
const SEEDS = +arg('seeds', 120), JOBS = ['guardian', 'warrior', 'assassin', 'bard', 'archer', 'mage'], RC = [52, 100, 150, 210, 262, 314, 366]; /* 능력치_가치.js의 칸 */
const H1 = D.heroes.filter(h => !h.mob && (h.grade || 1) === 1 && JOBS.includes(h.job)), byJob = j => H1.filter(h => h.job === j);
const rng = seed => () => { seed = (seed + 0x6D2B79F5) | 0; let x = Math.imul(seed ^ (seed >>> 15), 1 | seed); x = (x + Math.imul(x ^ (x >>> 7), 61 | x)) ^ x; return ((x ^ (x >>> 14)) >>> 0) / 4294967296; };
const pickOf = (r, L) => L[Math.floor(r() * L.length)];
const upOne = reach => { let ci = 0; RC.forEach((v, i) => { if (Math.abs(v - reach) < Math.abs(RC[ci] - reach)) ci = i; }); return RC[Math.min(RC.length - 1, ci + 1)]; };
function place(L) { const front = [0, 1, 2, 3, 4, 5], back = [8, 7, 6, 5, 4, 3], used = new Set(); return L.map(h => { const P = h.range === 'melee' ? front : back, s = P.find(x => !used.has(x)); used.add(s); return s; }); }
function cases(job) { const out = []; for (let s = 1; s <= SEEDS; s++) { const r = rng(s * 131 + 7), L = [0, 1, 2, 3].map(() => pickOf(r, H1)).concat([pickOf(r, byJob(job))]); out.push({ s, L }); } return out; }
let reachInfo = {};
function score(C, k) { let w = 0, n = 0; for (const c of C) for (const sw of [0, 1]) {
  const p = place(c.L), t = c.L.map((h, i) => ({ id: h.id, slot: p[i], level: 1, star: 1 })), o = { seed: c.s * 7 + 3, statsOnly: true };
  const b = E.createBattle(D, t, t.map(x => ({ ...x })), o), X = sw ? b.E : b.A, Y = sw ? b.A : b.E; const r0 = X[4].reach; X[4].reach = upOne(r0); reachInfo[c.L[4].job] = [r0, X[4].reach];
  Y[4].maxHp *= k; Y[4].hp *= k; Y[4].atk *= k; const M0 = X.reduce((a, v) => a + v.maxHp, 0) + Y.reduce((a, v) => a + v.maxHp, 0);
  while (!b.result && b.time < 90) b.step(); const left = S => S.reduce((a, v) => a + Math.max(0, v.alive ? v.hp : 0), 0); w += (left(X) - left(Y)) / M0 * 2; n++; } return 0.5 + w / n; }
function tieK(C) { let lo = Math.log(0.5), hi = Math.log(4); if (score(C, 4) > 0.5) return Infinity; if (score(C, 0.5) < 0.5) return 0.5; for (let i = 0; i < 12; i++) { const m = (lo + hi) / 2; if (score(C, Math.exp(m)) > 0.5) lo = m; else hi = m; } return Math.exp((lo + hi) / 2); }
const pc = x => (x >= 0 ? '+' : '') + Math.round(x * 100) + '%';
let md = '# 사거리 1칸의 가치 — 조합 안 (' + new Date().toISOString().slice(0, 10) + ')\n\n- 직업_가치.js와 같은 팀(1성 일반 무작위 5명, 스킬 끔). 한 영웅만 사거리 +1칸, 상대 쪽 같은 영웅 체력·공격 ×k로 비김. 판 ' + SEEDS + '개 × 양쪽.\n- 칸 = ' + RC.join(' · ') + '(능력치_가치.js와 같음).\n\n| 직업 | 사거리 지금 → +1칸 | 1칸 = 체력·공격 |\n|---|---|---|\n';
for (const j of JOBS) { const C = cases(j), k = tieK(C), ri = reachInfo[j] || [];
  const line = `| ${D.jobs[j]} | ${Math.round(ri[0])} → ${ri[1]} | ${k === Infinity ? '+300% 넘음' : pc(k - 1)} |`; md += line + '\n'; console.log(line); }
fs.writeFileSync('밸런스/사거리_가치.md', md); console.log('\n' + md);
