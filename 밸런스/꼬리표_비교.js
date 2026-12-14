// 속성 꼬리표 있음 vs 뺌: node 밸런스/꼬리표_비교.js [--seeds=60] → 밸런스/꼬리표_비교.md (2026-12-04)
// 사용자: "꼬리표에서 빼자는거엿잖아" · "뺀게낫나.. 아니면 그냥 합친게낫나" → "둘 다 재기"
// 꼬리표 있음 = 불씨 [불] 불 아군만 · 서리 손아귀 [얼음] 얼음 아군만 · 화상 유물 불 영웅 뺌(예전 규칙)
// 꼬리표 뺌   = 불씨·서리 손아귀 아군 전체 · 화상 유물 불 영웅도 받음(지금 데이터 + 엔진 불 제외 줄만 뺀 사본)
// 1) 덱 힘: 불만·얼음만·섞음(일반·고급 1성 5명) vs 같은 등급 무작위 5명. 양쪽 같은 유물(불씨·서리 손아귀·인간의 횃불). 남은 체력 점수(0.5 = 비김), 자리 바꿔 두 번.
//    시간대별: 덱 쪽이 준 피해를 0~5·5~10·10~20·20초~로 나눠 초당 피해.
// 2) 모으기: 스테이지 1~10마다 영웅 3명이 나오고(실제 등급 표·pickHeroByGrade) 1명 고름(목표 속성 먼저, 없으면 높은 등급). 5칸 차면 목표 속성 아닌 가장 낮은 등급과 바꿈.
//    스테이지마다 불씨가 힘을 주는 아군 수: 있음 = 불 영웅 수 · 뺌 = 화상을 거는 영웅(불)이 1명이라도 있으면 팀 전원. (가정: 한 스테이지 3명 중 1명, 상점·별 합치기 없음)
process.chdir(require('path').join(__dirname, '..'));
const fs = require('fs'), os = require('os'), path = require('path');
const arg = (k, d) => { const a = process.argv.find(x => x.startsWith('--' + k + '=')); return a ? a.split('=')[1] : d; };
const SEEDS = +arg('seeds', 60), RELICS = ['kindle', 'rime', 'burnhuman'];
const fresh = () => { delete require.cache[require.resolve(process.cwd() + '/게임/data.js')]; return require(process.cwd() + '/게임/data.js'); };
const Dnow = fresh(), Dtag = fresh();
Dtag.skills.list.find(s => s.id === 'kindle').tag = { el: 'fire' }; Dtag.skills.list.find(s => s.id === 'rime').tag = { el: 'water' };
const Etag = require(process.cwd() + '/게임/engine.js'), CUT = "if (d.kind === 'lineBurn' && x.el === 'fire') return;", src = fs.readFileSync('게임/engine.js', 'utf8');
if (src.indexOf(CUT) < 0) throw new Error('엔진 불 제외 줄을 못 찾음');
const tmp = path.join(os.tmpdir(), 'engine_tagfree_' + process.pid + '.js'); fs.writeFileSync(tmp, src.replace(CUT, '')); const Efree = require(tmp); fs.unlinkSync(tmp);
const V = [['있음', Dtag, Etag], ['뺌', Dnow, Efree]];
const rng = seed => () => { seed = (seed + 0x6D2B79F5) | 0; let x = Math.imul(seed ^ (seed >>> 15), 1 | seed); x = (x + Math.imul(x ^ (x >>> 7), 61 | x)) ^ x; return ((x ^ (x >>> 14)) >>> 0) / 4294967296; };
const pickOf = (r, L) => L[Math.floor(r() * L.length)];
const P = Dnow.heroes.filter(h => Dnow.recruit.pool.indexOf(h.id) >= 0);
const LOW = P.filter(h => (h.grade || 1) <= 2), byEl = el => LOW.filter(h => h.el === el);
function place(L) { const front = [0, 1, 2, 3, 4, 5], back = [8, 7, 6, 5, 4, 3], used = new Set(); return L.map(h => { const Q = h.range === 'melee' ? front : back, s = Q.find(x => !used.has(x)); used.add(s); return s; }); }
function deck(kind, r) { const out = [], ids = new Set(), take = L => { const c = L.filter(h => !ids.has(h.id)); const h = pickOf(r, c); ids.add(h.id); out.push(h); };
  if (kind === '섞음') { take(byEl('fire')); take(byEl('fire')); take(byEl('water')); take(byEl('water')); take(LOW); } else for (let i = 0; i < 5; i++) take(byEl(kind === '불만' ? 'fire' : 'water')); return out; }
function rand5(r, like) { return like.map(h => pickOf(r, LOW.filter(x => (x.grade || 1) === (h.grade || 1)))); }
const team = L => { const p = place(L); return L.map((h, i) => ({ id: h.id, slot: p[i], level: 1, star: 1 })); };
const WIN = [[0, 5], [5, 10], [10, 20], [20, 999]];
function measure(D, E, kind) { let sc = 0, n = 0; const dmg = WIN.map(() => 0), sec = WIN.map(() => 0);
  for (let s = 1; s <= SEEDS; s++) { const r = rng(s * 977 + kind.length), A = deck(kind, r), B = rand5(r, A), sk = RELICS.map(id => ({ id }));
    for (const sw of [0, 1]) { const b = sw ? E.createBattle(D, team(B), team(A), { seed: s, skills: sk, enemySkills: sk }) : E.createBattle(D, team(A), team(B), { seed: s, skills: sk, enemySkills: sk });
      const X = sw ? b.E : b.A, Y = sw ? b.A : b.E, M0 = X.concat(Y).reduce((a, v) => a + v.maxHp, 0); let last = 0, wi = 0;
      while (!b.result && b.time < 90) { b.step(); const d = X.reduce((a, v) => a + v.stats.dealt, 0); while (wi < WIN.length - 1 && b.time >= WIN[wi][1]) wi++; dmg[wi] += d - last; sec[wi] += DT; last = d; }
      const left = S => S.reduce((a, v) => a + (v.alive ? Math.max(0, v.hp) : 0), 0); sc += 0.5 + (left(X) - left(Y)) / M0; n++; } }
  return { score: sc / n, dps: dmg.map((d, i) => sec[i] > 0 ? d / sec[i] : 0) }; }
// 시간 칸: 한 step의 길이를 엔진에서 읽음
const DT = (() => { const b = Etag.createBattle(Dnow, [{ id: LOW[0].id, slot: 0, level: 1 }], [{ id: LOW[0].id, slot: 0, level: 1 }], { seed: 1 }); const t0 = b.time; b.step(); return b.time - t0; })();
let md = '# 속성 꼬리표 있음 vs 뺌 (' + new Date().toISOString().slice(0, 10) + ')\n\n- 있음 = 불씨 [불] 불 아군만 · 서리 손아귀 [얼음] 얼음 아군만 · 화상 유물은 불 영웅 뺌. 뺌 = 불씨·서리 손아귀 아군 전체 · 화상 유물 불 영웅도.\n- 숫자는 지금 그대로(화상 수치 하나·냉기 쌓이는 초).\n\n## 1. 덱 힘\n\n- 일반·고급 1성 5명. 불만·얼음만은 그 속성 5명, 섞음은 불 2 + 얼음 2 + 아무나 1. 상대는 같은 등급 무작위 5명(시험 풀). 양쪽 다 불씨·서리 손아귀·인간의 횃불. 판 ' + SEEDS + '개 × 자리 바꿈.\n- 점수 = 남은 체력으로 본 이김 정도(0.5 비김, 1 완승). 초당 피해 = 덱 쪽이 그 시간대에 준 피해 ÷ 초.\n\n| 덱 | 꼬리표 | 점수 | 초당 피해 0~5초 | 5~10초 | 10~20초 | 20초~ |\n|---|---|---|---|---|---|---|\n';
for (const kind of ['불만', '얼음만', '섞음']) for (const [nm, D, E] of V) { const m = measure(D, E, kind), R = x => Math.round(x);
  const line = `| ${kind} | ${nm} | ${m.score.toFixed(2)} | ${m.dps.map(R).join(' | ')} |`; md += line + '\n'; console.log(line); }
// 2) 모으기
function gather(goal, s) { const r = rng(s * 31 + goal.length), T = [], out = [];
  for (let n = 1; n <= 10; n++) { const lv = Dnow.campaign.gradeLv[n - 1], ex = T.map(h => h.id), offer = []; for (let k = 0; k < 3; k++) { const id = Etag.pickHeroByGrade(Dnow, r, lv, ex.concat(offer.map(h => h.id))); offer.push(Dnow.heroes.find(h => h.id === id)); }
    const g = offer.filter(h => h.el === goal).sort((a, b) => b.grade - a.grade)[0], best = g || offer.slice().sort((a, b) => b.grade - a.grade)[0];
    if (T.length < 5) T.push(best); else if (g) { const i = T.map((h, j) => [h, j]).filter(([h]) => h.el !== goal).sort((a, b) => a[0].grade - b[0].grade)[0]; if (i) T[i[1]] = g; }
    const cnt = T.filter(h => h.el === goal).length; out.push({ tag: cnt, free: cnt > 0 ? T.length : 0 }); } return out; }
md += '\n## 2. 모으기 쉬움\n\n- 스테이지 1~10마다 영웅 3명이 나오고(실제 등급 표) 1명을 고름: 목표 속성 먼저, 없으면 높은 등급. 5칸이 차면 목표 속성이 아닌 가장 낮은 등급과 바꿈. 판 ' + (SEEDS * 4) + '개 평균.\n- 가정: 한 스테이지에 1명만 얻음, 상점·별 합치기·되팔기 없음.\n- 칸 = 그 스테이지에서 유물(불씨 / 서리 손아귀)이 힘을 주는 아군 수(최대 5).\n\n| 목표 | 꼬리표 | ' + [...Array(10)].map((_, i) => 's' + (i + 1)).join(' | ') + ' |\n|---|---|' + '---|'.repeat(10) + '\n';
const POOL0 = Dnow.recruit.pool, ALL = Dnow.heroes.filter(h => !h.mob && h.art !== false).map(h => h.id); /* 정식 풀(5속성)이면 어떨지도 같이 */
for (const [pl, pn] of [[POOL0, '시험 풀(불·얼음 ' + POOL0.length + '명)'], [ALL, '정식 풀(5속성 ' + ALL.length + '명)']]) { Dnow.recruit.pool = pl;
  for (const [goal, nm] of [['fire', pn + ' 불(불씨)'], ['water', pn + ' 얼음(서리 손아귀)']]) { const S = [...Array(SEEDS * 4)].map((_, i) => gather(goal, i + 1)), av = k => [...Array(10)].map((_, n) => (S.reduce((a, o) => a + o[n][k], 0) / S.length).toFixed(1));
    for (const [k, t] of [['tag', '있음'], ['free', '뺌']]) { const line = `| ${nm} | ${t} | ${av(k).join(' | ')} |`; md += line + '\n'; console.log(line); } } }
Dnow.recruit.pool = POOL0;
fs.writeFileSync('밸런스/꼬리표_비교.md', md); console.log('\n' + md);
