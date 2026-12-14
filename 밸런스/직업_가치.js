// 직업 가치(조합 안): node 밸런스/직업_가치.js [--seeds=120] → 밸런스/직업_가치.md (2026-12-04)
// 사용자: "조합으로 먼저 재기". 영웅 가치 = √(버티는 힘 × DPS)(밸런스 노트 0절)가 못 세는 몫(사거리·자리·직업 효과)을 직업마다 본다.
// 판마다 1성 일반 영웅으로 무작위 5명 팀. 4명은 양쪽 같고, 한 자리만 재는 직업(A) vs 전사(B). 근접은 앞 칸, 원거리는 뒤 칸.
// 재는 영웅의 체력·공격을 ×k 해서 비기는 k를 찾음 → 팀 안 가치(전사 = 1) = 1 ÷ k. 같은 영웅들의 식 가치 비와 나란히 놓음.
// 스킬 끔(statsOnly: 궁극기·패시브 없음), 직업 효과는 남김. 체력·기사 에너지 등 지금 규칙 그대로.
process.chdir(require('path').join(__dirname, '..'));
const fs = require('fs'), D = require(process.cwd() + '/게임/data.js'), E = require(process.cwd() + '/게임/engine.js');
const arg = (k, d) => { const a = process.argv.find(x => x.startsWith('--' + k + '=')); return a ? a.split('=')[1] : d; };
const SEEDS = +arg('seeds', 120), JOBS = ['guardian', 'warrior', 'assassin', 'bard', 'archer', 'mage'];
const H1 = D.heroes.filter(h => !h.mob && (h.grade || 1) === 1 && JOBS.includes(h.job)), byJob = j => H1.filter(h => h.job === j);
const rng = seed => () => { seed = (seed + 0x6D2B79F5) | 0; let x = Math.imul(seed ^ (seed >>> 15), 1 | seed); x = (x + Math.imul(x ^ (x >>> 7), 61 | x)) ^ x; return ((x ^ (x >>> 14)) >>> 0) / 4294967296; };
const pickOf = (r, L) => L[Math.floor(r() * L.length)];
const unit1 = id => E.createBattle(D, [{ id, slot: 0, level: 1 }], [{ id, slot: 0, level: 1 }], { seed: 1 }).A[0];
const fval = u => Math.sqrt(u.maxHp * (1 + u.def / D.battle.defK) * u.atk / u.interval * (1 + (u.crit || 0) * ((D.battle.crit || {}).mul - 1 || 1)));
// 자리: 근접 앞(0·1·2), 원거리 뒤(8·7·6), 넘치면 가운데
function place(L) { const front = [0, 1, 2, 3, 4, 5], back = [8, 7, 6, 5, 4, 3], used = new Set(); return L.map(h => { const P = h.range === 'melee' ? front : back, s = P.find(x => !used.has(x)); used.add(s); return s; }); }
function cases(job) { const out = []; for (let s = 1; s <= SEEDS; s++) { const r = rng(s * 131 + 7), others = [0, 1, 2, 3].map(() => pickOf(r, H1)), X = pickOf(r, byJob(job)), W = pickOf(r, byJob('warrior')); out.push({ s, others, X, W }); } return out; }
function score(C, k) { let w = 0, n = 0; for (const c of C) for (const sw of [0, 1]) {
  const LA = c.others.concat([c.X]), LB = c.others.concat([c.W]), pa = place(LA), pb = place(LB);
  const tA = LA.map((h, i) => ({ id: h.id, slot: pa[i], level: 1, star: 1 })), tB = LB.map((h, i) => ({ id: h.id, slot: pb[i], level: 1, star: 1 })), o = { seed: c.s * 7 + 3, statsOnly: true };
  const b = sw ? E.createBattle(D, tB, tA, o) : E.createBattle(D, tA, tB, o), X = sw ? b.E : b.A, Y = sw ? b.A : b.E, u = X[4]; u.maxHp *= k; u.hp *= k; u.atk *= k;
  const M0 = X.reduce((a, v) => a + v.maxHp, 0) + Y.reduce((a, v) => a + v.maxHp, 0);
  while (!b.result && b.time < 90) b.step(); const left = S => S.reduce((a, v) => a + Math.max(0, v.alive ? v.hp : 0), 0); w += (left(X) - left(Y)) / M0 * 2; n++; } return 0.5 + w / n; }
function tieK(C) { let lo = Math.log(0.2), hi = Math.log(5); if (score(C, 5) < 0.5) return Infinity; if (score(C, 0.2) > 0.5) return 0; for (let i = 0; i < 12; i++) { const m = (lo + hi) / 2; if (score(C, Math.exp(m)) > 0.5) hi = m; else lo = m; } return Math.exp((lo + hi) / 2); }
const avg = a => a.reduce((x, y) => x + y, 0) / a.length, r2 = x => Math.round(x * 100) / 100;
let md = '# 직업 가치 — 조합 안 (' + new Date().toISOString().slice(0, 10) + ')\n\n- 1성 일반 영웅, 무작위 5명 팀에서 한 자리만 재는 직업 vs 전사. 판 ' + SEEDS + '개 × 양쪽 자리 바꿈. 스킬 끔, 직업 효과 남김.\n- 잰 가치 = 비기려고 재는 영웅 체력·공격에 곱한 k의 역수(전사 = 1). 식 가치 = √(버티는 힘 × DPS)의 같은 영웅끼리 비.\n- 식이 못 세는 몫 = 잰 가치 ÷ 식 가치. 1보다 크면 식보다 실제가 값짐(사거리·자리·직업 효과 등).\n\n| 직업 | 식 가치 | 잰 가치 | 식이 못 세는 몫 | 일반 영웅 수 |\n|---|---|---|---|---|\n';
for (const j of JOBS) { const C = cases(j), fx = avg(C.map(c => fval(unit1(c.X.id)) / fval(unit1(c.W.id)))), k = j === 'warrior' ? null : tieK(C), mv = k == null ? 1 : 1 / k;
  const line = `| ${D.jobs[j]} | ${r2(fx)} | ${k == null ? '1 (기준)' : r2(mv)} | ${k == null ? '—' : r2(mv / fx)} | ${byJob(j).length} |`; md += line + '\n'; console.log(line); }
fs.writeFileSync('밸런스/직업_가치.md', md); console.log('\n' + md);
