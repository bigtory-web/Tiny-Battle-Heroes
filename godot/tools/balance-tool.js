// 타이니 배틀 히어로즈 밸런스 툴 서버 (Node 기본 모듈만). 모험가 길드 balance-tool.js를 옮겨 고침.
// 실행(저장소 맨 위에서): node godot/tools/balance-tool.js  → http://127.0.0.1:8071
// 자기 확인: node godot/tools/balance-tool.js --self-test
// 봇 기록 글자는 tools/harness.gd가 냄(형식은 그 파일 맨 위). 시드×성향마다 Godot 하나, CPU 수 − 1개까지 동시에 돌림.
const http = require('http');
const fs = require('fs');
const path = require('path');
const os = require('os');
const { spawn } = require('child_process');
const assert = require('assert');

const HOST = '127.0.0.1';
const PORT = Number(process.env.BALANCE_PORT || 8071); // 길드 툴은 8070
const ROOT = path.resolve(__dirname, '..'); // godot 폴더
const RUNS_DIR = path.join(__dirname, 'balance-runs');
const HTML_PATH = path.join(__dirname, 'balance-tool.html');
const FIXTURE = path.join(__dirname, 'balance-tool-fixture.txt');
const SCRATCH = path.join(os.tmpdir(), 'tiny_balance');
const GODOT = process.env.GODOT_EXE || 'C:/Users/Home/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe';

// ───── 경고 기준 ─────
// 임시: 사용자가 아직 숫자를 정하지 않음. 정하면 여기만 바꿈
const TH = {
  resetPerSeed: 1,      // 임시 // 시드 한 판에서 1-1로 돌아간 횟수가 이 이상이면 경고
  stallTries: 4,        // 임시 // 같은 스테이지 도전 수가 이 이상이면 진행 정체
  concentration: 0.8,   // 임시 // 한 수입원이 전체 수입의 이 비율 이상이면 편중
  reversal: 0.15        // 임시(2026-12-17, 기획이 정함: 사용자 "너가임의로해줘") // 성향 역전: 느긋함이 적극 투자보다 첫 판 최고가 이 비율 이상 앞섬
};
const STYLES = ['spender', 'saver', 'core', 'lazy']; // 규칙은 scripts/core/bot.gd 맨 위
const MAX_PAR = Math.max(1, os.cpus().length - 1); // 동시에 띄우는 Godot 수

// ───── 한글 이름 ─────
const DIFF_KO = { easy: '쉬움', normal: '보통', hard: '어려움' };
const STYLE_KO = { spender: '적극 투자', saver: '절약형', core: '핵심 루프 집중', lazy: '느긋함' };
const SRC_KO = {
  reward: '클리어 보상', kill: '처치 골드', bell: '종', consolation: '위로금', loot: '전리품 골드', goblin: '고블린',
  chest: '보물상자', mimic: '미믹', mobs: '몹', sell: '유물 판매', idle: '방치 보상', bonus: '영웅 덤',
  relic: '유물 구매', hero: '영웅 구매', equip: '장비 구매', refresh: '상점 새로고침', reroll: '전리품 다시 돌리기',
  potion: '물약', crystal: '수정', merchant: '방랑상인', merc: '용병', level: '골드 레벨업', other: '기타(설명 못 함)'
};
// 상점 칸: 이 사건이 나왔을 때만 쓰임 여부를 봄(null = 늘 있음)
const SHOP_SECTIONS = { relic: null, hero: null, equip: null, refresh: null, reroll: null, potion: 'swampShop', crystal: 'crystalShop' };

function readJson(p) { try { return JSON.parse(fs.readFileSync(p, 'utf8')); } catch { return null; } }
function loadLabels() {
  const ch = readJson(path.join(ROOT, 'data', 'chapters.json'));
  const base = readJson(path.join(ROOT, 'data', 'base_c1_easy.json'));
  const chapters = {};
  for (const c of (ch && ch.chapters) || []) chapters[c.no] = c.name;
  const events = { fork: '갈림길' };
  for (const [k, v] of Object.entries((base && base.events && base.events.info) || {})) events[k] = v.name || k;
  return { chapters, events, sources: SRC_KO, diffs: DIFF_KO, styles: STYLE_KO };
}
const LABELS = loadLabels();
const evKo = k => LABELS.events[k] || k;
const srcKo = k => SRC_KO[k] || k;

// ───── 기록 읽기 ─────
function kv(str) {
  const o = {};
  for (const tok of str.trim().split(/\s+/)) {
    const i = tok.indexOf('=');
    if (i <= 0) continue;
    const v = tok.slice(i + 1);
    o[tok.slice(0, i)] = v === '-' ? null : (v !== '' && !isNaN(Number(v)) ? Number(v) : v);
  }
  return o;
}

function parseOutText(text, errText = '', seed = 0) {
  let style = '', cond = {}, kinds = [], end = null;
  const stages = [], resets = [];
  let chainOk = true, wallet = null;
  for (const l of text.split(/\r?\n/)) {
    if (l.startsWith('STYLE ')) { style = l.slice(6).trim(); continue; }
    if (l.startsWith('COND ')) { cond = kv(l.slice(5)); wallet = cond.wallet0 ?? 0; continue; }
    if (l.startsWith('KINDS ')) { kinds = l.slice(6).trim().split(',').filter(Boolean); continue; }
    if (l.startsWith('END ')) { end = kv(l.slice(4)); continue; }
    if (l.startsWith('RESET ')) {
      const r = kv(l.slice(6));
      if (r.lost !== wallet) chainOk = false;
      resets.push({ ...r, at: stages.length ? stages[stages.length - 1].n : 0 });
      wallet = r.wallet;
      continue;
    }
    const m = l.match(/^S(\d+) (.*?) \| (.*?) \| ev ?(.*)$/);
    if (!m) continue;
    const f = kv(m[2]);
    const ex = {};
    for (const p of m[3].split(', ').filter(Boolean)) {
      const q = p.match(/^(\S+) (-?\d+)$/);
      if (q) ex[q[1]] = (ex[q[1]] || 0) + Number(q[2]);
    }
    const sum = Object.values(ex).reduce((a, b) => a + b, 0);
    if (sum !== f.in - f.out || wallet + sum !== f.wallet) chainOk = false;
    wallet = f.wallet;
    stages.push({ n: Number(m[1]), ...f, ex, ev: m[4].split(',').filter(Boolean) });
  }
  const errors = errText.split(/\r?\n/).filter(l => /SCRIPT ERROR|^ERROR: (?!\d+ resources still in use)/.test(l)).slice(0, 10);
  const tot = { in: {}, out: {} };
  for (const s of stages) for (const [k, v] of Object.entries(s.ex)) {
    const side = v >= 0 ? 'in' : 'out';
    tot[side][k] = (tot[side][k] || 0) + Math.abs(v);
  }
  const sumv = o => Object.values(o).reduce((a, b) => a + b, 0);
  return {
    seed: cond.seed ?? seed, style: style || cond.style || '', cond, kinds, stages, resets, end, errors, chainOk,
    metrics: {
      cleared: end ? end.cleared : null, total: end ? end.total : null, runs: resets.length + 1,
      gold: end ? end.gold : wallet, plv: end ? end.plv : null,
      firstBest: resets.length ? resets[0].best : (end ? end.cleared : null),
      inTotal: sumv(tot.in), outTotal: sumv(tot.out), inBy: tot.in, outBy: tot.out,
      maxTries: Math.max(0, ...stages.map(s => s.tries || 0))
    }
  };
}

// ───── 경고 ─────
function buildAlerts(runs) {
  const alerts = [];
  const mixed = new Set(runs.map(r => r.style)).size > 1;
  const seedName = r => `시드 ${r.seed}` + (mixed ? `(${STYLE_KO[r.style] || r.style})` : '');
  const errs = runs.filter(r => r.errors.length);
  if (errs.length) alerts.push({ level: 'err', title: '오류', text: errs.map(r => `${seedName(r)}: ${r.errors[0].slice(0, 80)}`).join(' · ') });
  const inc = runs.filter(r => !r.end && !r.errors.length);
  if (inc.length) alerts.push({ level: 'err', title: '미완료', text: inc.map(seedName).join(' · ') + ' — END 줄 없음' });
  const broken = runs.filter(r => !r.chainOk);
  if (broken.length) alerts.push({ level: 'err', title: '기록 안 맞음', text: broken.map(seedName).join(' · ') + ' — 갈래 합·잔고가 안 이어짐' });
  // 1. 판 초기화(체력 0 → 1-1)
  const rs = runs.filter(r => r.resets.length >= TH.resetPerSeed);
  if (rs.length) alerts.push({ level: 'warn', title: '1-1로 돌아감', text: rs.map(r => `${seedName(r)} ${r.resets.length}번(${r.resets.map(x => `${r.cond.c}-${x.best + 1}`).join(', ')}에서)`).join(' · ') });
  // 2. 진행 정체
  const st = [];
  for (const r of runs) for (const s of r.stages) if ((s.tries || 0) >= TH.stallTries) st.push(`${seedName(r)} ${s.run + 1}번째 판 ${s.name || s.n} ${s.tries}번`);
  if (st.length) alerts.push({ level: 'warn', title: '진행 정체', text: `같은 스테이지 ${TH.stallTries}번 이상: ` + st.slice(0, 8).join(' · ') + (st.length > 8 ? ` 외 ${st.length - 8}` : '') });
  // 3. 미사용 콘텐츠
  const seen = new Set(runs.flatMap(r => r.stages.flatMap(s => s.ev)));
  const kinds = [...new Set(runs.flatMap(r => r.kinds))];
  const deadEv = kinds.filter(k => !seen.has(k));
  const outBy = {};
  for (const r of runs) for (const [k, v] of Object.entries(r.metrics.outBy)) outBy[k] = (outBy[k] || 0) + v;
  const deadShop = Object.entries(SHOP_SECTIONS).filter(([k, need]) => (!need || seen.has(need)) && !outBy[k]).map(([k]) => k);
  if (deadEv.length || deadShop.length) {
    alerts.push({ level: 'warn', title: '미사용', text: [deadEv.length ? '사건 ' + deadEv.map(evKo).join(', ') : '', deadShop.length ? '상점 ' + deadShop.map(srcKo).join(', ') : ''].filter(Boolean).join(' · ') + ' (0건)' });
  }
  // 4. 수입 편중
  const inBy = {};
  for (const r of runs) for (const [k, v] of Object.entries(r.metrics.inBy)) inBy[k] = (inBy[k] || 0) + v;
  const inTot = Object.values(inBy).reduce((a, b) => a + b, 0);
  const top = Object.entries(inBy).sort((a, b) => b[1] - a[1])[0];
  if (top && inTot > 0 && top[1] / inTot >= TH.concentration) {
    alerts.push({ level: 'warn', title: '수입 편중', text: `${srcKo(top[0])}이(가) 수입의 ${Math.round(top[1] / inTot * 100)}%` });
  }
  // 5. 성향 역전: 느긋함이 적극 투자보다 첫 판 최고(깬 스테이지)가 TH.reversal 이상 앞서면. 끝 골드는 안 봄(적극 투자는 돈을 다 쓰는 성향이라 늘 뜸, 2026-12-17 기획이 정함: 사용자 "너가임의로해줘")
  const sp = runs.filter(r => r.style === 'spender'), lz = runs.filter(r => r.style === 'lazy');
  if (sp.length && lz.length) {
    const avg = (a, k) => a.reduce((x, r) => x + (r.metrics[k] || 0), 0) / a.length;
    const rev = [['firstBest', '첫 판 최고', '판']].filter(([k]) => avg(lz, k) > avg(sp, k) && avg(lz, k) >= avg(sp, k) * (1 + TH.reversal))
      .map(([k, ko, u]) => `${ko} 느긋함 ${avg(lz, k).toFixed(1)}${u} vs 적극 투자 ${avg(sp, k).toFixed(1)}${u}`);
    if (rev.length) alerts.push({ level: 'err', title: '성향 역전', text: rev.join(' · ') });
  }
  return alerts;
}

// ───── 스테이지별 묶음 ─────
function stageTable(runs) {
  const by = {};
  for (const r of runs) for (const s of r.stages) {
    const b = by[s.n] || (by[s.n] = { n: s.n, name: s.name, lines: 0, firstWin: 0, battles: 0, tries: 0, ratio: 0, ratioN: 0, hp: 0, hpN: 0, plv: 0, wins: 0, ex: {} });
    b.lines++;
    if (s.name) b.name = s.name;
    if (s.first != null) { b.battles++; b.firstWin += s.first; b.tries += s.tries; }
    if (s.foePow > 0) { b.ratio += s.myPow / s.foePow; b.ratioN++; }
    if (s.win === 1) { b.wins++; b.hp += s.hp; b.hpN++; }
    b.plv += s.plv || 0;
    for (const [k, v] of Object.entries(s.ex)) b.ex[k] = (b.ex[k] || 0) + v;
  }
  const n = Math.max(1, runs.length);
  return Object.values(by).sort((a, b) => a.n - b.n).map(b => ({
    n: b.n, name: b.name || String(b.n), lines: b.lines,
    firstWin: b.battles ? Math.round(b.firstWin / b.battles * 100) : null,
    tries: b.battles ? Math.round(b.tries / b.battles * 10) / 10 : null,
    ratio: b.ratioN ? Math.round(b.ratio / b.ratioN * 100) / 100 : null,
    hp: b.hpN ? Math.round(b.hp / b.hpN) : null,
    plv: Math.round(b.plv / b.lines * 10) / 10,
    ex: Object.fromEntries(Object.entries(b.ex).map(([k, v]) => [k, Math.round(v / n)])) // 시드 한 판 평균
  }));
}

function buildAnalysis(runs, table) {
  if (!runs.length) return [];
  const avg = a => a.length ? a.reduce((x, y) => x + y, 0) / a.length : 0;
  const items = [];
  const inT = avg(runs.map(r => r.metrics.inTotal)), outT = avg(runs.map(r => r.metrics.outTotal));
  const rate = inT ? Math.round(outT / inT * 100) : 0;
  items.push({ level: 'info', topic: '골드 수지', finding: `시드 한 판 평균 수입 ${Math.round(inT).toLocaleString()}G · 지출 ${Math.round(outT).toLocaleString()}G (지출률 ${rate}%) · 끝 골드 평균 ${Math.round(avg(runs.map(r => r.metrics.gold || 0)))}G`, action: '가이드의 지출률 기준(70~90%)은 참고. 이 게임 기준은 아직 정하지 않음.' });
  const hard = table.filter(t => t.firstWin != null && t.firstWin < 50);
  if (hard.length) items.push({ level: 'warn', topic: '첫 도전에 잘 지는 스테이지', finding: hard.map(t => `${t.name} ${t.firstWin}%(힘 비율 ${t.ratio ?? '-'})`).join(' · '), action: '봇이 첫 도전에 반도 못 이기는 곳. 힘 비율(내/적)이 1보다 많이 낮으면 적 힘이나 그 전 보상을 볼 곳.' });
  const resetAvg = avg(runs.map(r => r.resets.length));
  items.push({ level: resetAvg > 0 ? 'warn' : 'ok', topic: '1-1로 돌아감', finding: `시드 한 판 평균 ${resetAvg.toFixed(1)}번 · 첫 판 최고 ${avg(runs.map(r => r.metrics.firstBest || 0)).toFixed(1)}판까지`, action: '체력·위로금·보스 회복을 볼 곳.' });
  return items;
}

// ───── 저장된 판 ─────
function parseRunDir(dirPath, id) {
  const meta = readJson(path.join(dirPath, 'cond.json')) || {};
  // 파일: out{시드}.txt(예전 한 성향) 또는 out{시드}_{성향}.txt
  const files = fs.readdirSync(dirPath).map(f => f.match(/^out(\d+)(?:_([a-z]+))?\.txt$/)).filter(Boolean)
    .sort((a, b) => STYLES.indexOf(a[2] || 'spender') - STYLES.indexOf(b[2] || 'spender') || a[1] - b[1]);
  const runs = files.map(m => {
    const ef = path.join(dirPath, m[0].replace(/^out/, 'err'));
    return parseOutText(fs.readFileSync(path.join(dirPath, m[0]), 'utf8'), fs.existsSync(ef) ? fs.readFileSync(ef, 'utf8') : '', Number(m[1]));
  });
  const c0 = runs[0] ? runs[0].cond : {};
  const styles = [...new Set(runs.map(r => r.style || 'spender'))];
  const cond = { c: meta.c ?? c0.c, t: meta.t ?? c0.t, hours: meta.hours ?? c0.hours, style: meta.style ?? c0.style, styles, seeds: [...new Set(runs.map(r => r.seed))] };
  const table = stageTable(runs);
  // 성향별 스테이지 표(대시보드는 성향 하나씩 봄)
  const tableBy = Object.fromEntries(styles.map(st => [st, stageTable(runs.filter(r => (r.style || 'spender') === st))]));
  const analysisBy = Object.fromEntries(styles.map(st => [st, buildAnalysis(runs.filter(r => (r.style || 'spender') === st), tableBy[st])]));
  return { id, createdAt: meta.createdAt || id, memo: meta.memo || '', cond, labels: LABELS, thresholds: TH, alerts: buildAlerts(runs), analysis: buildAnalysis(runs, table), analysisBy, table, tableBy, runs };
}

function listSavedRuns() {
  if (!fs.existsSync(RUNS_DIR)) return [];
  return fs.readdirSync(RUNS_DIR, { withFileTypes: true }).filter(d => d.isDirectory() && /^\d{8}-\d{6}$/.test(d.name))
    .map(d => d.name).sort().reverse()
    .map(id => { const p = parseRunDir(path.join(RUNS_DIR, id), id); return { id, createdAt: p.createdAt, memo: p.memo, cond: p.cond, alertCount: p.alerts.length }; });
}

// ───── 실행 ─────
let activeJob = null; // { startedAt, cond, done, total, children }
const pad2 = n => String(n).padStart(2, '0');
function makeRunId(d = new Date()) {
  return `${d.getFullYear()}${pad2(d.getMonth() + 1)}${pad2(d.getDate())}-${pad2(d.getHours())}${pad2(d.getMinutes())}${pad2(d.getSeconds())}`;
}
function parseSeeds(s) {
  const out = new Set();
  for (const part of String(s || '1').split(',')) {
    const m = part.trim().match(/^(\d+)(?:\s*-\s*(\d+))?$/);
    if (!m) throw new Error(`시드 형식: 1-5 또는 1,3,7 (${part})`);
    const a = Number(m[1]), b = Number(m[2] ?? m[1]);
    for (let i = Math.min(a, b); i <= Math.max(a, b) && out.size < 50; i++) out.add(i);
  }
  return [...out];
}

// shortcut: 잠금은 이 서버 안에서만(activeJob), 서버를 둘 띄우면 겹침 — 여러 사람이 쓰게 되면 잠금 파일을 둠
function startRun(body) {
  if (activeJob) throw new Error('이미 실행 중입니다.');
  const c = Number(body.c), t = String(body.t), style = String(body.style || 'spender');
  if (![1, 2, 3].includes(c)) throw new Error('챕터는 1~3');
  if (!DIFF_KO[t]) throw new Error('난이도는 easy·normal·hard');
  if (style !== 'all' && !STYLE_KO[style]) throw new Error('성향은 spender·saver·core·lazy·all');
  const styles = style === 'all' ? STYLES : [style];
  const hours = Math.max(0.1, Math.min(48, Number(body.hours) || 2));
  const seeds = parseSeeds(body.seeds);
  const id = makeRunId();
  const work = path.join(SCRATCH, id);
  fs.mkdirSync(work, { recursive: true });
  const cond = { c, t, hours, style, styles, seeds, memo: String(body.memo || '').slice(0, 120) };
  // 일 하나 = 시드 × 성향. 같은 시드를 성향마다 돌려 나란히 비교
  const jobs = styles.flatMap(st => seeds.map(sd => ({ sd, st })));
  activeJob = { id, startedAt: Date.now(), cond, done: 0, total: jobs.length, children: new Set() };
  let started = 0;
  const finish = () => {
    const dst = path.join(RUNS_DIR, id);
    fs.mkdirSync(dst, { recursive: true });
    for (const f of fs.readdirSync(work)) fs.copyFileSync(path.join(work, f), path.join(dst, f));
    fs.writeFileSync(path.join(dst, 'cond.json'), JSON.stringify({ ...cond, createdAt: new Date().toISOString() }, null, 2), 'utf8');
    fs.rmSync(work, { recursive: true, force: true });
    activeJob = null;
  };
  const launch = () => {
    const { sd, st } = jobs[started++];
    const name = `${sd}_${st}.txt`;
    const out = fs.openSync(path.join(work, 'out' + name), 'w');
    const err = fs.openSync(path.join(work, 'err' + name), 'w');
    const child = spawn(GODOT, ['--headless', '--path', ROOT, '-s', 'tools/harness.gd', '--', `c=${c}`, `t=${t}`, `seed=${sd}`, `hours=${hours}`, `style=${st}`],
      { cwd: ROOT, windowsHide: true, stdio: ['ignore', out, err] });
    activeJob.children.add(child);
    let closed = false;
    const fin = () => {
      if (closed) return; // 'error'와 'close'가 둘 다 와도 한 번만 셈
      closed = true;
      fs.closeSync(out); fs.closeSync(err);
      activeJob.children.delete(child);
      activeJob.done++;
      if (started < jobs.length) launch();
      else if (activeJob.done === jobs.length) finish();
    };
    child.on('error', e => { fs.appendFileSync(path.join(work, 'err' + name), `ERROR: Godot 실행 못 함 ${e.message}\n`); fin(); });
    child.on('close', fin);
  };
  for (let i = 0; i < Math.min(MAX_PAR, jobs.length); i++) launch();
  return { id, ...cond };
}

function sendJson(res, status, obj) {
  res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify(obj));
}
function readBody(req) {
  return new Promise((resolve, reject) => {
    let buf = '';
    req.on('data', c => { buf += c; if (buf.length > 65536) reject(new Error('Body too large')); });
    req.on('end', () => { try { resolve(buf ? JSON.parse(buf) : {}); } catch (e) { reject(e); } });
    req.on('error', reject);
  });
}

// ───── 자기 확인 ─────
function runSelfTest() {
  const txt = fs.readFileSync(FIXTURE, 'utf8');
  const p = parseOutText(txt, '', 1);
  assert.strictEqual(p.style, 'spender');
  assert.strictEqual(p.cond.c, 1);
  assert.strictEqual(p.cond.t, 'easy');
  assert.ok(p.end, 'END 줄');
  assert.ok(p.chainOk, '갈래 합 = 수입−지출, 잔고 이어짐');
  assert.ok(p.stages.length > 5);
  assert.strictEqual(p.metrics.runs, p.resets.length + 1);
  assert.strictEqual(p.metrics.runs, p.end.runs);
  assert.strictEqual(p.metrics.gold, p.stages[p.stages.length - 1].wallet);
  for (const s of p.stages) assert.ok(s.lo <= s.wallet, `lo ≤ wallet (${s.n})`);
  // 망가진 줄은 chainOk=false
  const bad = parseOutText(txt.replace(/^(S01 .*?)wallet=(\d+)/m, (m0, a, w) => `${a}wallet=${Number(w) + 1}`), '', 1);
  assert.strictEqual(bad.chainOk, false);
  // 경고: 같은 기록이면 도전 수·초기화·미사용이 기준대로
  const alerts = buildAlerts([p]);
  const has = t => alerts.some(a => a.title === t);
  assert.strictEqual(has('1-1로 돌아감'), p.resets.length >= TH.resetPerSeed);
  assert.strictEqual(has('진행 정체'), p.metrics.maxTries >= TH.stallTries);
  assert.ok(!has('기록 안 맞음') && !has('오류') && !has('미완료'));
  const unseen = p.kinds.filter(k => !p.stages.some(s => s.ev.includes(k)));
  assert.strictEqual(alerts.some(a => a.title === '미사용' && a.text.includes('사건')), unseen.length > 0);
  // 편중: 수입이 한 갈래뿐이면 켜짐
  const one = parseOutText('COND c=1 t=easy seed=1 wallet0=0\nS01 run=0 in=100 out=0 wallet=100 lo=0 name=1-1 tries=1 first=1 win=1 | reward 100 | ev \nEND cleared=1 total=20 runs=1 gold=100', '', 1);
  assert.ok(one.chainOk);
  assert.ok(buildAlerts([one]).some(a => a.title === '수입 편중'));
  const tb = stageTable([p]);
  assert.strictEqual(tb[0].n, 1);
  assert.ok(tb[0].firstWin != null);
  assert.ok(LABELS.chapters[1], '챕터 이름(data/chapters.json)');
  assert.ok(LABELS.events.mimic, '사건 이름(base_c1_easy events.info)');
  assert.deepStrictEqual(parseSeeds('1-3,7'), [1, 2, 3, 7]);
  // 성향 역전: 느긋함이 첫 판 최고로 TH.reversal 이상 앞서면 켜짐, 같거나 끝 골드만 앞서면 안 켜짐
  const lazyOf = (k, mul) => ({ ...p, style: 'lazy', metrics: { ...p.metrics, [k]: p.metrics[k] * mul + 1 } });
  const rev = rs2 => buildAlerts(rs2).some(a => a.title === '성향 역전');
  assert.ok(!rev([p, { ...p, style: 'lazy' }]), '같으면 역전 아님');
  assert.ok(rev([p, lazyOf('firstBest', 1 + TH.reversal)]), '첫 판 최고 역전');
  assert.ok(!rev([p, lazyOf('gold', 3)]), '끝 골드만 앞서면 역전 아님');
  assert.ok(!rev([lazyOf('gold', 3)]), '적극 투자가 없으면 안 켜짐');
  // 저장 폴더: 예전 out1.txt(적극 투자)와 out1_lazy.txt를 같이 읽고 성향별 표를 만듦
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'tiny_bt_'));
  fs.writeFileSync(path.join(tmp, 'out1.txt'), txt);
  fs.writeFileSync(path.join(tmp, 'out1_lazy.txt'), txt.replace(/^STYLE spender/m, 'STYLE lazy').replace(/style=spender/, 'style=lazy'));
  const pd = parseRunDir(tmp, 'x');
  fs.rmSync(tmp, { recursive: true, force: true });
  assert.deepStrictEqual(pd.cond.styles, ['spender', 'lazy']);
  assert.deepStrictEqual(pd.cond.seeds, [1]);
  assert.ok(pd.tableBy.lazy.length && pd.analysisBy.spender.length);
  assert.ok(pd.alerts.every(a => a.title !== '성향 역전'), '같은 기록이면 역전 아님');
  console.log('SELF-TEST OK', { stages: p.stages.length, resets: p.resets.length, alerts: alerts.map(a => a.title) });
}

if (process.argv.includes('--self-test')) {
  runSelfTest();
  process.exit(0);
}

const server = http.createServer(async (req, res) => {
  try {
    const url = new URL(req.url, `http://${HOST}:${PORT}`);
    if (req.method === 'GET' && url.pathname === '/') {
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
      res.end(fs.readFileSync(HTML_PATH, 'utf8'));
      return;
    }
    if (req.method === 'GET' && url.pathname === '/api/labels') return sendJson(res, 200, { labels: LABELS, thresholds: TH, styles: STYLES, parallel: MAX_PAR });
    if (req.method === 'GET' && url.pathname === '/api/runs') return sendJson(res, 200, { runs: listSavedRuns() });
    if (req.method === 'GET' && url.pathname.startsWith('/api/runs/')) {
      const id = decodeURIComponent(url.pathname.slice('/api/runs/'.length));
      if (!/^\d{8}-\d{6}$/.test(id)) return sendJson(res, 400, { error: '잘못된 기록 ID' });
      const dir = path.join(RUNS_DIR, id);
      if (!fs.existsSync(dir)) return sendJson(res, 404, { error: '기록 없음' });
      return sendJson(res, 200, parseRunDir(dir, id));
    }
    if (req.method === 'GET' && url.pathname === '/api/status') {
      const j = activeJob;
      return sendJson(res, 200, { running: Boolean(j), id: j ? j.id : null, cond: j ? j.cond : null, done: j ? j.done : 0, total: j ? j.total : 0, parallel: j ? j.children.size : 0, elapsedSec: j ? Math.round((Date.now() - j.startedAt) / 1000) : 0 });
    }
    if (req.method === 'POST' && url.pathname === '/api/run') return sendJson(res, 200, { ok: true, run: startRun(await readBody(req)) });
    sendJson(res, 404, { error: 'Not found' });
  } catch (e) {
    sendJson(res, 400, { error: e.message || String(e) });
  }
});

server.listen(PORT, HOST, () => console.log(`Balance Tool listening at http://${HOST}:${PORT}`));
