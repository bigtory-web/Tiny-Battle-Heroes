// 영웅 총가치(1성) = 능력치 점수 + 궁극기 점수, 등급 목표와 비교해 능력치 배율 제안 (2026-11-29)
// 사용자: A안 "너말이 맞아 의도도 명확해"(스킬 대신 능력치로 총가치 맞추기) / 등급 한 칸 "12프로로"
// 능력치 점수 = 최신 능력치_가격 기록의 '영웅 1성'. 궁극기 점수 = 궁극기_맞추기/<직업>.json 비율(%) × 10. 직업 평균은 그대로 두고 등급만 1 · 1.12 · 1.24 · 1.36.
// 제안 배율 = 목표 ÷ 지금 총가치 → 체력·공격·방어에 같이 곱함(궁극기도 능력치를 따라 커지므로 총가치가 거의 같은 비율로 움직임)
// node 밸런스/총가치.js → 밸런스/총가치.md
process.chdir(require('path').join(__dirname, '..'));
const fs = require('fs'), path = require('path'), D = require(process.cwd() + '/게임/data.js'), REC = require('./기록.js');
const JOBS = ['guardian', 'warrior', 'archer', 'mage', 'bard', 'assassin'], JN = { guardian: '기사', warrior: '전사', archer: '궁수', mage: '마법사', bard: '서포터', assassin: '암살자' };
const JP = { guardian: '수호자', warrior: '전사', archer: '궁수', mage: '마법사', bard: '음유시인', assassin: '암살자' }, GF = [1, 1.12, 1.24, 1.36], GN = ['일반', '고급', '희귀', '전설'];
const pF = REC.list('능력치_가격').pop(), PR = JSON.parse(fs.readFileSync(path.join(REC.DIR, pF), 'utf8')), SV = PR.values['영웅 1성'];
const ULT = {}; JOBS.forEach(j => { const f = '밸런스/궁극기_맞추기/' + j + '.json'; if (fs.existsSync(f)) JSON.parse(fs.readFileSync(f, 'utf8')).heroes.forEach(o => { ULT[o.id] = o; }); });
const SHAKY = ['셸리', '매디', '애비', '버클리', '안셀름', '피프', '테티스', '클라렌', '리비', '코라', '젠', '와이엇', '드라코']; /* 11-29 밸런스 노트 5절: 값이 흔들리는 묶음 */
const avg = a => a.reduce((x, y) => x + y, 0) / a.length, r0 = Math.round, r2 = x => Math.round(x * 100) / 100;
const rows = D.heroes.filter(h => !h.mob && JOBS.includes(h.job)).map(h => { const g = h.grade || 1, sv = SV[h.name + '(' + JP[h.job] + ' ' + g + '등급)'], u = ULT[h.id];
  const ur = u ? (u.ratio != null ? u.ratio : null) : null; return { h, g, sv, ur, note: u && u.note || (u ? '' : '궁극기 측정 없음'), tot: sv == null ? null : sv + (ur || 0) * 10 }; });
let md = '# 영웅 총가치(1성)와 능력치 배율 제안 (' + new Date().toISOString().slice(0, 10) + ')\n\n';
md += '- 총가치 = 능력치 점수(' + pF + ') + 궁극기 점수(궁극기 비율 % × 10). 패시브는 3성부터라 빼고, 등급 목표(10·20·40·60%)로 따로 맞춰요.\n';
md += '- 목표: 직업 평균 총가치는 그대로, 등급 한 칸 +12%(일반 1 · 고급 1.12 · 희귀 1.24 · 전설 1.36).\n';
md += '- 배율 = 목표 ÷ 지금. 체력·공격·방어에 같이 곱하는 제안이에요. 게임 숫자는 안 바꿨어요.\n- ⚠ = 값을 믿기 어려운 영웅: 궁극기가 "스킬 내용 문제"로 남았거나, 밸런스 노트 5절의 흔들리는 묶음(기사 5명 · 에너지형 5명 · 전사 젠·와이엇·드라코).\n\n';
const OUT = {};
for (const j of JOBS) { const R = rows.filter(r => r.h.job === j && r.tot != null); if (!R.length) continue; const R2 = R.filter(r => !r.note && !SHAKY.includes(r.h.name)), mg = avg(R2.map(r => GF[r.g - 1])), T = avg(R2.map(r => r.tot) .map((t, i) => t / GF[R2[i].g - 1])) * mg; /* 직업 평균은 ⚠ 영웅을 빼고 */
  md += '## ' + JN[j] + ' (직업 평균 총가치 ' + r0(T) + ')\n\n| 등급 | 영웅 | 능력치 | 궁극기 | 총가치 | 목표 | 배율 |\n|---|---|---|---|---|---|---|\n';
  R.sort((a, b) => a.g - b.g || a.tot - b.tot).forEach(r => { const tg = T * GF[r.g - 1] / mg, m = tg / r.tot; OUT[r.h.name] = r2(m);
    md += `| ${GN[r.g - 1]} | ${r.h.name} | ${r0(r.sv)} | ${r.ur == null ? '—' : r0(r.ur * 10)} | ${r0(r.tot)} | ${r0(tg)} | ×${r2(m)}${r.note || SHAKY.includes(r.h.name) ? ' ⚠' : ''} |\n`; });
  md += '\n'; }
const miss = rows.filter(r => r.tot == null).map(r => r.h.name); if (miss.length) md += '능력치 점수 없음: ' + miss.join('·') + '\n';
fs.writeFileSync('밸런스/총가치.md', md); fs.writeFileSync('밸런스/총가치.json', JSON.stringify({ at: new Date().toISOString(), price: pF, mul: OUT }, null, 1)); console.log(md);
