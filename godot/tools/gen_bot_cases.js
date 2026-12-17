// 봇(engine.js campaign) 기대값 만들기 → godot/tests/bot_cases.json (tests/bot_test.gd가 비교)
// 돌리기: node godot/tools/gen_bot_cases.js
// 자료는 Godot와 같은 godot/data/base_c{장}_{난이도}.json + 업그레이드 안 찍음. 원작 newUnit의 Math.random은 시드 난수로 바꿔 끼워요(Godot는 Rules.random)
const path = require('path'), fs = require('fs');
const ROOT = path.join(__dirname, '..', '..'), E = require(path.join(ROOT, '게임', 'engine.js'));
const SEEDS = [1, 2], HOURS = 0.5; // shortcut: 반 시간(전투 약 40번)까지만 봐서 시험이 빨라요, 긴 판에서만 나는 차이가 의심되면 늘려요
const out = [], t0 = Date.now(), mathRandom = Math.random;
for (const c of [1, 2, 3]) for (const t of ['easy', 'normal', 'hard']) for (const seed of SEEDS) {
  const d = JSON.parse(fs.readFileSync(path.join(ROOT, 'godot', 'data', `base_c${c}_${t}.json`), 'utf8'));
  const mr = seed * 101 + c * 7 + 13; Math.random = E.makeRng(mr);
  const R = E.campaign(d, { seed, meta: { mode: 'meta', nodes: {} }, maxHours: HOURS, trace: true });
  delete R.owned; // units와 같은 배열
  out.push({ c, t, seed, maxHours: HOURS, mr, res: JSON.parse(JSON.stringify(R)) });
}
Math.random = mathRandom;
// 힘 곡선 표: 1장 NORMAL 3판(지는 판이 있어 첫 판만 세는 규칙까지 봐요)
const pcd = JSON.parse(fs.readFileSync(path.join(ROOT, 'godot', 'data', 'base_c1_normal.json'), 'utf8'));
const pc = { c: 1, t: 'normal', runs: 3, rows: E.powerCurve(pcd, { runs: 3, meta: { mode: 'meta', nodes: {} } }) };
const file = path.join(ROOT, 'godot', 'tests', 'bot_cases.json');
fs.writeFileSync(file, JSON.stringify({ campaign: out, powerCurve: pc }));
console.log(out.length + '개', ((Date.now() - t0) / 1000).toFixed(1) + '초', file);
