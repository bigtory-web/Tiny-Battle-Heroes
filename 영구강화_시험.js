// 영구 강화 엔진 자체 시험(2026-11-27). 실행: node 영구강화_시험.js
const assert=require("assert");const D=require((process.argv[2]||"./게임")+"/data.js"),E=require((process.argv[2]||"./게임")+"/engine.js");
D.heroes.forEach(h=>{if(h.ult2)h.ult2.off=false}); /* 2026-12-08 ult2 시험은 켠 채로, 맨 끝 "ult2 끔" 시험 */ const PASOFF=D.gradeEffects.passiveOn.off; D.gradeEffects.passiveOn.off=false; /* 2026-12-08 각성은 인게임에서 꺼 뒀지만, 패시브 동작 시험은 켠 채로(맨 끝 "각성 끔" 시험만 원래 값) */
// 다 찍은 상태
const full={medals:0,nodes:{}}; D.meta.lines.forEach(L=>L.nodes.forEach(N=>full.nodes[N.id]=N.cost.length));
const M=E.metaData(D,full);
assert.strictEqual(D.player.bag[0],5,"원본 그대로"); assert.strictEqual(M.player.bag[0],7); assert.strictEqual(M.player.bag[9],7,"cap");
assert.strictEqual(M.player.skillSlots[0],6); assert.strictEqual(M.player.potion[0],2,"물약 칸 최대 2");
assert.deepStrictEqual(M.player.shopGrade[0],[45,35,10,10],"2026-11-27 상점도 기준 표(1판 75/25/0/0, 2026-12-15 20줄 표) + 등급별 +10%, 일반에서 뺌");
assert.strictEqual(M.shop.refreshMax,D.shop.refreshMax+1,"리셋 +1까지만"); assert.strictEqual(M.campaign.startGold,150); assert.strictEqual(M.life.max,16);
assert.deepStrictEqual(M.recruit.reroll.max,[1]); assert.strictEqual(D.recruit.reroll.max[0],0,"리셋 기본 0");
assert.strictEqual(M.player.clearGold[0],150);
assert.ok(Math.abs(M.heroBoost.guardian.hp-0.10)>=0 && Math.abs(M.heroBoost.guardian.hp-0.15)<1e-9);
// 자유형 망: 가운데(모닥불)부터, 앞 칸을 찍어야 열림
const st={medals:20,nodes:{}}; assert.strictEqual(E.metaStatus(D,st,"bag"),"locked"); assert.strictEqual(E.metaStatus(D,st,"start"),"open");
assert.ok(!E.metaBuy(D,st,"bag"),"앞 칸 안 찍음"); assert.ok(E.metaBuy(D,st,"start")); assert.strictEqual(E.metaStatus(D,st,"start"),"max"); assert.strictEqual(E.metaStatus(D,st,"bag"),"open");
assert.ok(E.metaBuy(D,st,"bag")); assert.strictEqual(st.medals,9); assert.strictEqual(E.metaStatus(D,st,"potion"),"open");
st.nodes={start:1,bag:1}; st.medals=0;
assert.strictEqual(D.events.campfire.startPicks,1); assert.strictEqual(E.metaData(D,{nodes:{start:1}}).events.campfire.startPicks,2); assert.strictEqual(D.events.campfire.startPicks,1,"원본 그대로");

assert.strictEqual(E.metaMedals(D,10,false),10+1*2); assert.strictEqual(E.metaMedals(D,10,true),22); assert.strictEqual(E.metaMedals(D,20,false),20+2*2); /* 2026-12-15 보스 10·20판(예전 5·10): 10판엔 보스 1번 */
// 전투: 우리 편만 강해짐
const b0=E.createBattle(D,[{id:"knight",level:3,slot:0}],[{id:"knight",level:3,slot:0}],{seed:1}), b1=E.createBattle(M,[{id:"knight",level:3,slot:0}],[{id:"knight",level:3,slot:0}],{seed:1});
assert.ok(Math.abs(b1.A[0].maxHp/b0.A[0].maxHp-1.24)<1e-9 && b1.E[0].maxHp===b0.E[0].maxHp,"적은 그대로");
// 봇
let c0=0,c1=0; for(let s=1;s<=8;s++){ c0+=E.campaign(D,{seed:s}).cleared; c1+=E.campaign(D,{seed:s,meta:full}).cleared; const D2=E.chapterData(D,2); E.campaign(D2,{seed:s,meta:full}); }
console.log("ok · 훈장 합",D.meta.lines.reduce((a,L)=>a+L.nodes.reduce((b,N)=>b+N.cost.reduce((x,y)=>x+y,0),0),0),"· 봇 클리어 판 합(8판) 강화 전",c0,"후",c1);
// "영구 강화로" 모드: 옮긴 줄은 Lv1 값 고정, 등장 확률·출전 인원은 그대로
const MM=E.metaData(D,{mode:"meta"}); assert.ok(MM.player.bag.every(v=>v===D.player.bag[0])); assert.ok(MM.player.clearGold.every(v=>v===D.player.clearGold[0])); assert.ok(MM.player.mimicBlue.every(v=>v===D.player.mimicBlue[0]));
assert.deepStrictEqual(MM.player.field,D.player.field); assert.deepStrictEqual(MM.player.heroGrade,D.player.heroGrade,"모드와 상관없이 기준 표 그대로"); assert.deepStrictEqual(MM.player.enemyGrade,D.player.heroGrade,"적·상점도 기준 표"); assert.deepStrictEqual(MM.player.shopGrade,D.player.heroGrade);
const MF=E.metaData(D,{mode:"meta",nodes:full.nodes}); assert.ok(MF.player.bag.every(v=>v===7)); assert.strictEqual(E.metaData(D,{mode:"level"}),D,"레벨 모드 + 강화 없음 = 원본");
let cm=0; for(let s=1;s<=5;s++){ cm+=E.campaign(D,{seed:s,meta:{mode:"meta"}}).cleared; E.campaign(E.chapterData(D,2),{seed:s,meta:{mode:"meta",nodes:full.nodes}}); E.campaign(E.chapterData(D,3),{seed:s,meta:{mode:"meta",nodes:full.nodes}}); }
console.log("ok · 영구 강화 모드(강화 0) 봇 클리어 판 합(5판)",cm);
// 제약(난이도): 쉬움 = 원본, 보통·어려움 = 적 레벨·등급·유물·훈장 배율, 장 정보 유지
{ const N=E.difficultyData(D,"normal"),H=E.difficultyData(D,"hard"),C2=E.chapterData(D,3);
  assert.strictEqual(E.difficultyData(D,"easy"),D); assert.strictEqual(N.campaign.enemyLv[3],D.campaign.enemyLv[3]+1); assert.strictEqual(H.campaign.enemySkills.table[0].from,0);
  assert.strictEqual(E.metaMedals(H,10,false),E.metaMedals(D,10,false)*2); assert.ok(E.difficultyData(C2,"hard").campaign.swamp,"장 정보 유지");
  const MH=E.metaData(H,{nodes:{bag:1}}); assert.strictEqual(MH.campaign.diff.id,"hard","강화와 같이 써도 제약 유지");
  console.log("ok · 제약"); }
// 장 정보(장 고르기 화면)
{ const I1=E.chapterInfo(D,1), I2=E.chapterInfo(D,3); assert.strictEqual(I1.bell.length,3); assert.strictEqual(I1.feats.length,0);
  assert.ok(I2.feats[0].desc.includes("5초마다 공격력 1%")); assert.strictEqual(I2.bell[2].name,"늪지대"); assert.ok(I2.events[0].note.includes("70%")); console.log("ok · 장 정보"); }
// 2026-11-30 영웅 풀 = 만든 65명 전부, 특별 출현 없음, 등급 22·17·14·12
{ const cnt=[0,0,0,0]; D.heroes.forEach(h=>cnt[h.grade-1]++); assert.deepStrictEqual(cnt,[34,8,23,0]); /* 2026-12-09 풀 13명 모두 티어1 시작(예전 [28,8,29,0]) */ assert.ok(D.recruit.pool.every(id=>D.heroes.find(x=>x.id===id).grade===1),"풀은 모두 티어1 시작"); /* 2026-12-07 풀 30명을 직업마다 티어3 2명·나머지 티어1로 */ /* 2026-12-07 티어4 시작 12명 → 티어3 (예전 [22,17,14,12]) */ assert.strictEqual(D.recruit.pool.length, 13) /* 2026-12-07 18 → 13 (티어1 5명 더 뺌) */; assert.strictEqual(D.recruit.openBuild.length, 30); /* 2026-12-07 테스트 제외 12명 */ assert.ok(D.recruit.pool.every(id=>D.heroes.some(x=>x.id===id)) && D.recruit.pool.indexOf("coral") < 0); /* 2026-12-07 풀 = 오픈 빌드 30명(사용 안 할 35명 뺌, 예전 42). 예전 2026-12-04 빛·어둠 뺀 풀 */
  for(const c of [1,2,3]) assert.strictEqual(E.chapterInfo(D,c).featured.length,0);
  const seen=new Set(); for(const c of [1,2,3]){ const C=E.chapterData(D,c); for(let lv=1;lv<=10;lv++) for(let st=0;st<10;st++) E.stageTeam(C,st,null,0,lv).team.forEach(u=>seen.add(u.id)); }
  assert.ok(["bear","boar","sprout","candle","ranger","batling"].some(id=>seen.has(id)),"풀 영웅이 적으로 나옴"); assert.ok([...seen].every(id=>D.recruit.pool.includes(id)||D.heroes.find(h=>h.id===id).mob),"테스트 제외·사용 안 함 영웅은 적으로 안 나옴"); /* 2026-12-07 풀 18명 */
  console.log("ok · 영웅 풀 65명, 적으로 나온 영웅", seen.size); }
// 상인 최저 할인: 찍을수록 상품 할인율의 아래 끝이 5%씩 오름(최대 할인을 넘지 않음)
{ const minOff = st => { let m = 100; for (let s = 1; s < 60; s++) { let x = s; const r = () => (x = (x * 9301 + 49297) % 233280) / 233280; E.rollMerchant(E.metaData(D, st), 3, r, 5).forEach(it => { m = Math.min(m, it.off); }); } return m; };
  const a = minOff({ nodes: {} }), b = minOff({ nodes: { merchOffMin: 2 } }); assert.strictEqual(b - a, 10, "최저 +5% 두 번");
  console.log("ok · 상인 최저 할인", a + "% → " + b + "%"); }
// 파랑·왕관 미믹 확률: 안 찍으면 예전과 같고, 찍으면 레벨 1에서도 파랑이 늘고 왕관이 나옴
{ const cnt = (st, lv) => { let b = 0, k = 0, s = 7; const r = () => (s = (s * 9301 + 49297) % 233280) / 233280; const M = E.metaData(D, st);
    for (let i = 0; i < 400; i++) { const e = E.rollEvent(M, 5, r, lv, { forceKind: "mimic" }); b += e.blue.filter(Boolean).length; k += e.ids.filter(x => x === 'mimicKing').length; } return [b / 400, k / 400]; };
  const a = cnt({ nodes: {} }, 1), c = cnt({ nodes: { mBlueUp: 2, mKingUp: 2 } }, 1);
  assert.deepStrictEqual(a, [1, 0], "안 찍으면 Lv1 파랑 1·왕관 0 그대로"); assert.ok(c[0] > 1.1 && c[1] > 0.1 && c[1] < 0.3, "파랑 늘고 왕관 약 20%");
  console.log("ok · 미믹 확률", JSON.stringify(a), "→", JSON.stringify(c.map(x => +x.toFixed(2)))); }
// 모닥불·요정 리셋 나눔: 요정 리셋 칸은 요정에만
{ const M = E.metaData(D, { nodes: { fairyReset: 1 } }); assert.strictEqual(E.eventRerolls(M, 1), 0); assert.strictEqual(E.eventRerolls(M, 1, "fairy"), 1); console.log("ok · 모닥불·요정 리셋 나눔"); }
// 강화 설명 "기존" 값: 레벨 1 값
{ const b = id => E.metaBase(D, E.metaNode(D, id)); assert.strictEqual(b("eventReset"), 0, "리셋 기본 0"); assert.strictEqual(b("life"), 10); assert.strictEqual(b("startGold"), 0); assert.strictEqual(b("lootReset"), 0); assert.strictEqual(b("g_hp"), null);
  console.log("ok · 기존 값", ["eventReset", "life", "startGold", "mimic", "bag"].map(i => E.metaNode(D, i).name + " " + b(i) + E.metaNode(D, i).unit).join(", ")); }
// 2026-11-27 레벨업 → 영구 강화: 하트 없음, 영웅 레벨 칸, 영웅·돈고블린·상인 영웅 등급 앞당김(영구 강화로 모드는 Lv1 고정 + 칸), 적 등급은 그대로
{ assert.strictEqual(D.life.perLevel, 0, "레벨업 하트 없음");
  assert.strictEqual(E.heroLevel(E.metaData(D, { nodes: { heroLv: 2 } }), 3), 3, "2026-11-27 영웅 레벨 노드 뺌: 예전 저장에 남아 있어도 효과 없음");
  const F = E.metaData(D, { mode: 'meta', nodes: {} }), F1 = E.metaData(D, { mode: 'meta', nodes: { hg4: 1, gg3: 2, mg2: 1 } });
  assert.deepStrictEqual(F.player.heroGrade, D.player.heroGrade, "영구 강화로 모드도 등급은 레벨업 메인");
  assert.deepStrictEqual(F1.player.heroGrade[0], [73, 25, 0, 2], "영웅 전설 +2%: 일반에서");
  assert.deepStrictEqual(F1.player.grollGrade[0], [71, 25, 4, 0], "룰렛 희귀 +4% (기준 표 1판 75/25/0/0)");
  { const DL = Object.assign({}, D, { player: Object.assign({}, D.player, { heroGrade: D.player.heroGrade.map((r, i) => i === 9 ? [5, 25, 40, 30] : r) }) }); assert.deepStrictEqual(E.metaData(DL, { nodes: { hg4: 5 } }).player.heroGrade[9], [0, 20, 40, 40], "일반이 모자라면 다음 낮은 등급에서"); } /* 2026-12-15 20줄 표는 일반이 늘 20 이상이라 모자란 줄을 따로 만듦 */
  assert.deepStrictEqual(E.metaData(D, { nodes: { lg4: 5 } }).player.lootWeight[0][4], D.player.lootWeight[0][4], "전리품 골드 칸은 그대로");
  assert.strictEqual(E.grollCost(E.metaData(D, { nodes: { grollCost: 2 } }), 3, 1), Math.round(E.grollCost(D, 3, 1) * 0.8), "돈고블린 비용 20% 감소");
  assert.deepStrictEqual(F1.player.enemyGrade, D.player.heroGrade, "적 등급은 기준 표 그대로(영웅 업그레이드 안 샘)");

  console.log("ok · 레벨업 → 영구 강화(하트·영웅 레벨·등급별 %·돈고블린 비용)"); }
// 합류 영웅(떠돌이 용병): 비용 감소 칸, 등급 칸은 합류 영웅 표에만
{ const r0 = () => 0.3, ev = d => E.rollEvent(d, 5, r0, 3, { forceKind: "merc" });
  const a = ev(D), b = ev(E.metaData(D, { nodes: { mercCost: 2 } })); assert.strictEqual(a.id, b.id); assert.ok(Math.abs(b.price - a.price * 0.8) <= 1, "비용 20% 감소");
  const M = E.metaData(D, { nodes: { rg4: 5 } }); assert.deepStrictEqual(M.player.mercGrade[0], [65, 25, 0, 10]); assert.deepStrictEqual(M.player.heroGrade, D.player.heroGrade, "영웅 표는 그대로");
  console.log("ok · 합류 영웅 비용 " + a.price + " → " + b.price + ", 전설 +10%"); }
// 기준 표(2026-11-27): 상인·합류 영웅은 영웅 등급 표를 읽음(상인 2줄 위). 영웅 업그레이드는 새지 않고, 기준 표를 고치면 따라감
{ const P = D.player; assert.ok(!P.merchantHeroGrade && !P.mercGrade, "복사본 없음");
  const M = E.metaData(D, { nodes: { hg4: 5 } }); assert.deepStrictEqual(M.player.merchantHeroGrade[0], P.heroGrade[2]); assert.deepStrictEqual(M.player.mercGrade[0], P.heroGrade[0], "영웅 업그레이드가 상인·합류로 안 샘");
  const D2 = Object.assign({}, D, { player: Object.assign({}, P, { heroGrade: P.heroGrade.map((r, i) => i === 2 ? [1, 1, 1, 97] : r) }) });
  /* 2026-12-07 티어4로 시작하는 영웅이 없어져 상인 뽑기로는 표 따라감이 안 보여서 뺌(윗줄 metaData 확인이 같은 것을 봄). 예전: 표 Lv3 줄을 티어4로 몰면 상인에서 티어4 영웅이 1명 이상 */
  console.log("ok · 기준 표(상인·합류)"); }
// 등급 줄 = 스테이지(2026-11-27): 스테이지를 주면 레벨과 상관없이 gradeLv 줄, 안 주면 예전처럼 레벨 줄
{ const H = D.player.heroGrade; assert.deepStrictEqual(E.gradeRow(D, 'heroGrade', 9, 1), H[9], "1-10 = 10번째 줄, 레벨 1이어도(2026-12-15 20줄 표)"); assert.deepStrictEqual(E.gradeRow(D, 'heroGrade', 9, 3), H[9]);
  assert.deepStrictEqual(E.gradeRow(D, 'heroGrade', null, 3), H[2], "스테이지 없으면 레벨 줄"); assert.deepStrictEqual(E.gradeRow(D, 'lootWeight', 9, 1), D.player.lootWeight[9], "전리품은 자기 무게, 줄만 스테이지");
  console.log("ok · 등급 줄 = 스테이지"); }
// 수정 칸(2026-11-27, 2장 수정 동굴): 마이너스 칸 체력 -50%, 플러스 칸 +25%. 플러스는 마이너스 칸 영웅이 살아 있을 때만, 슬롯이 비면 효과 없음
{ const C2 = E.chapterData(D, 2), C3 = E.chapterData(D, 3); assert.ok(C2.campaign.crystal && !C2.campaign.swamp, "2장 = 수정 동굴"); assert.ok(C3.campaign.swamp && !C3.campaign.crystal, "3장 = 늪지대");
  assert.deepStrictEqual(E.crystalStart(C2), ['hp', null], "1번 슬롯 체력 수정 고정"); assert.strictEqual(E.crystalStart(D), null);
  const cc = E.crystalCells(C2, () => 0.42); assert.ok(cc && cc.length === 2 && cc[0] !== cc[1], "칸 한 쌍(챕터 시작 때)"); assert.strictEqual(E.crystalCells(D), null); assert.strictEqual(E.stageTeam(C2, 0, null, 0, 1).crystal, undefined, "판마다 안 뽑음");
  const id = D.heroes[0].id, cells = [0, 6], foe = [{ id: id, slot: 0, level: 1 }];
  const hp = o => { const b = E.createBattle(C2, [{ id: id, slot: 0, level: 1 }, { id: id, slot: 6, level: 1 }], foe, { seed: 3, crystal: o }); return [b, b.A[0].maxHp, b.A[1].maxHp]; };
  const [, b0, b1] = hp(null), [bt, m, p] = hp({ cells: cells, ids: ['hp'] });
  assert.ok(Math.abs(m - b0 * 0.5) < 1e-9 && Math.abs(p - b1 * 1.25) < 1e-9, "-50% / +25%"); assert.deepStrictEqual(hp({ cells: cells, ids: [] }).slice(1), [b0, b1], "빈 슬롯 = 효과 없음");
  const one = E.createBattle(C2, [{ id: id, slot: 6, level: 1 }], foe, { seed: 3, crystal: { cells: cells, ids: ['hp'] } }); assert.strictEqual(one.A[0].maxHp, b1, "마이너스 칸 비면 플러스 꺼짐");
  bt.A[0].alive = false; bt.step(); assert.ok(Math.abs(bt.A[1].maxHp - b1) < 1e-9 && !bt.crystal.on, "마이너스 영웅이 죽으면 플러스 끝");
  const mm = E.createBattle(C2, [{ id: id, slot: 0, level: 1 }], foe, { seed: 3, crystal: { cells: cells, ids: ["hp"], more: 0.25 } }); assert.ok(Math.abs(mm.A[0].maxHp - b0 * 0.25) < 1e-9, "분노 3단계: -75%");
  assert.strictEqual(E.stageTeam(C2, 0, null, 3, 1).crystalMore, 0.25); assert.strictEqual(E.stageTeam(C2, 0, null, 0, 1).crystalMore, 0);
  console.log("ok · 수정 칸"); }
// 수정 9종 + 수정 상인(2026-11-27)
{ const C2 = E.chapterData(D, 2), id = D.heroes.find(h => h.range === 'mid').id, foe = [{ id: id, slot: 0, level: 1 }];
  const mk = (ids) => E.createBattle(C2, [{ id: id, slot: 0, level: 1 }, { id: id, slot: 6, level: 1 }], foe, { seed: 3, crystal: ids && { cells: [0, 6], ids: ids } });
  const b0 = mk(null); assert.strictEqual(D.crystals.list.length, 9);
  const chk = (cid, f) => { const b = mk([cid]); f(b.A[0], b.A[1], b0.A[0], b0.A[1]); };
  chk('def', (m, p, m0, p0) => assert.ok(Math.abs(m.def - m0.def * 0.5) < 1e-9 && Math.abs(p.def - p0.def * 1.25) < 1e-9));
  chk('aspd', (m, p, m0, p0) => assert.ok(Math.abs(m.interval - m0.interval * 2) < 1e-9 && Math.abs(p.interval - p0.interval / 1.25) < 1e-9));
  chk('care', (m, p) => assert.ok(Math.abs(m.lineCare + 0.5) < 1e-9 && Math.abs(p.lineCare - 0.25) < 1e-9));
  chk('energy', (m, p) => assert.ok(m.enMul === 0.5 && p.enMul === 1.25));
  chk('reach', (m, p, m0, p0) => { assert.strictEqual(m0.reach, 150); assert.strictEqual(m.reach, 100); assert.strictEqual(p.reach, 210); });
  const r = mk(['reach']); r.A[0].alive = false; r.step(); assert.strictEqual(r.A[1].reach, 150, "거울 수정 플러스 꺼지면 원래 사거리");
  assert.deepStrictEqual(C2.events.groups, { merchant: { merchant: 3, crystalShop: 7 } }); assert.strictEqual(E.crystalSellPrice(D, 'atk'), 30);
  const ids = E.rollCrystals(D, () => 0.3, 1); assert.ok(ids.length > 0 && new Set(ids).size === ids.length);
  assert.strictEqual(E.chapterData(D, 3).campaign.enemyLv[0], D.campaign.enemyLv[0] + 2, "3장 적 레벨 +2"); assert.strictEqual(C2.campaign.enemyLv[0], D.campaign.enemyLv[0] + 1);
  let seen = 0, bought = 0; for (let s = 1; s <= 40; s++) { const R = E.campaign(C2, { seed: s }); const c = (R.events || {}).crystalShop; if (c) { seen += c.seen || 0; bought += c.bought || 0; } }
  console.log("ok · 수정 9종·상인 (봇 수정 상인", seen, "번, 산 것", bought + ")"); }
// 전투 중 지금 능력치·전투력 배율(2026-11-27): 수정 칸·늪이 걸리면 바뀜
{ const C2 = E.chapterData(D, 2), id = D.heroes[0].id; const b = E.createBattle(C2, [{ id, slot: 0, level: 1 }, { id, slot: 6, level: 1 }], [{ id, slot: 0, level: 1 }], { seed: 3, crystal: { cells: [0, 6], ids: ['hp', 'atk'] } });
  assert.ok(Math.abs(b.stats(b.A[0].uid).powerMul - 0.5) < 1e-9 && Math.abs(b.stats(b.A[1].uid).powerMul - 1.25) < 1e-9);
  const b1 = E.createBattle(D, [{ id, slot: 0, level: 1 }], [{ id, slot: 0, level: 1 }], { seed: 3 }); assert.strictEqual(b1.stats(b1.A[0].uid).powerMul, 1, "효과 없으면 1");
  console.log("ok · 전투 중 능력치"); }
// 수정 설명 글(2026-11-27 사용자 글)
{ assert.deepStrictEqual(E.crystalText(D, 'hp'), ['붉은 수정의 영웅은 체력이 50% 감소한다.', '푸른 수정의 영웅은 체력이 25% 증가한다.', '영웅이 살아 있을 때만 효과가 발동한다.']);
  assert.strictEqual(E.crystalText(D, 'move')[1], '푸른 수정의 영웅은 이동 속도가 25% 증가한다.'); assert.strictEqual(E.crystalText(D, 'reach')[0], '붉은 수정의 영웅은 사거리가 1칸 감소한다.'); assert.strictEqual(E.crystalText(D, 'hp', 0.25)[0], '붉은 수정의 영웅은 체력이 75% 감소한다.');
  console.log("ok · 수정 설명 글"); }
// 뺀 노드 훈장 돌려주기(2026-11-27)
{ const st = { medals: 5, nodes: { heroLv: 3, t_hp: 1 } }; assert.strictEqual(E.metaRefund(D, st), 60); assert.strictEqual(st.medals, 65); assert.ok(!('heroLv' in st.nodes) && st.nodes.t_hp === 1);
  assert.strictEqual(E.metaRefund(D, st), 0, "두 번째는 0"); const s2 = { medals: 0, nodes: { heroLv: 1 } }; assert.strictEqual(E.metaRefund(D, s2), 10); console.log("ok · 뺀 노드 훈장 돌려주기"); }
// 리셋 +1까지만, 레벨업 증가 없음(2026-11-27)
{ assert.deepStrictEqual(D.player.eventReroll, Array(10).fill(0)); const st = { medals: 0, nodes: { shopReset: 2, eventReset: 1, daisReset: 2 } }; assert.strictEqual(E.metaRefund(D, st), 24); assert.deepStrictEqual(st.nodes, { shopReset: 1, eventReset: 1, daisReset: 1 }); assert.strictEqual(E.metaRefund(D, st), 0);
  const M = E.metaData(D, { nodes: { eventReset: 1, fairyReset: 1, daisReset: 1 } }); assert.strictEqual(E.eventRerolls(M, 10), 1); assert.strictEqual(E.eventRerolls(M, 10, "fairy"), 1); console.log("ok · 리셋 +1까지만"); }
// 방랑상인 리셋: 기본 0, 업그레이드 +1(2026-11-27)
{ const M = E.metaData(D, { nodes: { merchReset: 1 } }); assert.deepStrictEqual(D.events.merchant.reroll.max, [0]); assert.deepStrictEqual(M.events.merchant.reroll.max, [1]); assert.strictEqual(E.metaBase(D, E.metaNode(D, 'merchReset')), 0); console.log("ok · 상인 리셋"); }
// 늪지·수정 상인 리셋, 수정 상인 수정 수(2026-11-27)
{ const M = E.metaData(D, { mode: 'meta', nodes: { swampReset: 1, crystalReset: 1, crystalSlot: 2 } }); assert.deepStrictEqual(D.events.swampShop.reroll.max, [0]); assert.deepStrictEqual(M.events.swampShop.reroll.max, [1]); assert.deepStrictEqual(M.events.crystalShop.reroll.max, [1]);
  assert.strictEqual(E.rollCrystals(M, () => 0.5, 1).length, 6, "수정 수 4 + 2"); assert.strictEqual(E.rollCrystals(E.metaData(D, { mode: 'meta', nodes: {} }), () => 0.5, 1).length, 4); console.log("ok · 상인 리셋·수정 수"); }
// 밸런스 툴 힘 곡선(2026-11-27): 스테이지 10줄, 클리어율 0~1, 전투력 숫자
{ const c = E.powerCurve(E.chapterData(D, 2), { runs: 3, meta: { mode: 'meta', nodes: {} } }); assert.strictEqual(c.length, D.campaign.perChapter); /* 2026-12-15 장당 판 수(예전 10, 지금 20) */ assert.ok(c.every(r => r.clearRate >= 0 && r.clearRate <= 1 && r.foePow >= 0)); assert.ok(c[0].myPow > 0 && c[0].foePow > 0); console.log("ok · 힘 곡선", c.map(r => r.ratio).join(" ")); }
// 능력치만 옵션(2026-11-27 밸런스 측정): 궁극기·패시브 안 씀
{ const id = D.heroes.find(h => h.ult && h.passive).id, mk = o => { const b = E.createBattle(D, [{ id, slot: 0, level: 5, star: 3 }], [{ id: 'knight', slot: 0, level: 5, mul: { hp: 50, atk: 0 } }], Object.assign({ seed: 1 }, o)); while (!b.result && b.time < 40) b.step(); return b.A[0]; };
  const on = mk({}), off = mk({ statsOnly: true }); assert.ok(on.stats.ults > 0 && off.stats.ults === 0 && !off.pas); console.log("ok · 능력치만 옵션"); }
// 패시브 추가 피해(평타 N번째)는 맞은 쪽 에너지를 안 채움(2026-11-29)
{ const D2 = Object.assign({}, D, { modules: JSON.parse(JSON.stringify(D.modules)), gradeEffects: Object.assign({}, D.gradeEffects, { passiveOn: Object.assign({}, D.gradeEffects.passiveOn, { off: false }) }) }); /* 2026-12-08 각성 끔이라 이 시험만 켬 */ Object.assign(D2.modules.energy.options.both, { onAttack: 0, perSec: 0 }); const h = D.heroes.find(h => !h.mob && h.passive && h.passive.kind === "nthAll"), w = D.heroes.find(h => !h.mob && h.job === "guardian" && !h.ult.trig).id; /* 2026-11-30 맞아서 에너지가 차는 건 기사만 */
  const b = E.createBattle(D2, [{ id: h.id, slot: 6, level: 1, star: 3, noUlt: true }], [{ id: w, slot: 0, level: 20 }, { id: w, slot: 2, level: 20 }, { id: w, slot: 1, level: 20 }], { seed: 1 });
  let quiet = 0; while (!b.result && b.time < 12) { const before = b.E.map(u => [u.stats.taken, u.energy]); b.step(); const hit = b.E.filter((u, i) => u.stats.taken > before[i][0]); if (hit.length === 3) { const fed = b.E.filter((u, i) => u.energy > before[i][1]).length; assert.ok(fed <= 1, "평타 대상만 에너지 " + fed); quiet++; } }
  assert.ok(quiet > 0, "추가 피해가 한 번은 나가야 함"); console.log("ok · 추가 피해는 에너지 안 줌"); }
// 2026-11-30 에너지: 기사는 맞을 때마다 6, 다른 직업은 맞아도 안 참, 1초마다 3은 전사만
{ const g = D.heroes.find(h => !h.mob && h.job === "guardian" && !h.ult.trig).id, a = D.heroes.find(h => !h.mob && h.job === "archer").id, w = D.heroes.find(h => !h.mob && h.job === "warrior" && !h.ult.trig).id;
  const b = E.createBattle(D, [{ id: g, slot: 0, level: 1 }, { id: a, slot: 6, level: 1 }, { id: w, slot: 1, level: 1, noUlt: true }], [{ id: g, slot: 0, level: 1 }], { seed: 1 });
  const G = b.A[0], A = b.A[1], W = b.A[2]; let gHit = 0, aHit = 0, ok = true; while (!b.result && b.time < 10) { const e0 = [G.energy, A.energy], h0 = [G.stats.taken, A.stats.taken], at = A.timer; b.step();
    if (G.stats.taken > h0[0] && G.energy < G.enMax && G.energy >= e0[0]) { gHit++; /* 2026-12-04 그 틱에 궁극기를 써서 에너지가 빠진 경우는 뺌 */ if (G.energy - e0[0] < D.battle.jobPassive.guardian.hitFlat - 0.01) ok = false; /* 2026-12-04 6 → 데이터 값 */ } if (A.stats.taken > h0[1]) aHit++; }
  assert.ok(gHit > 0 && ok, "기사는 맞을 때마다 hitFlat 이상"); assert.ok(W.energy > 0, "전사는 평타로 참"); assert.strictEqual(D.battle.jobPassive.warrior.attackEnergy, 3); assert.strictEqual(D.battle.jobPassive.mage.perSec, 3); assert.ok(!D.battle.jobPassive.mage.attackEnergy && !D.battle.jobPassive.warrior.perSec, "2026-12-08 전사 평타 3, 마법사 1초 3"); assert.strictEqual(D.modules.energy.options.both.perSec, 0); assert.strictEqual(D.modules.energy.options.both.onHitScale, 0);
  console.log("ok · 에너지(기사 맞을 때, 전사 평타 3, 마법사 1초 3)", gHit); }
// 2026-12-04 화상: 적마다 수치 하나, 1초마다 한 번, 두 명이 걸면 틱 수는 같고 피해가 커짐, 안 걸면 틱마다 10%씩 줄어듦
{ const EH = D.heroes.find(h => h.name === "엠버"), P0 = [EH.passive, EH.pasPow]; EH.passive = { kind: "burnHit", v: 2 }; EH.pasPow = 1; /* 평타 화상 영웅으로 잠깐 */ const em = EH.id, tank = D.heroes.find(h => h.name === "록시").id, ticks = n => { const A = [...Array(n)].map((_, i) => ({ id: em, slot: [3, 6, 4][i], level: 1, star: 5 - (EH.grade || 1), noUlt: true })); /* 2026-12-05 패시브는 전설에서 켜짐 */
    const b = E.createBattle(D, A, [{ id: tank, slot: 0, level: 30, noUlt: true }], { seed: 1, record: true }); b.E[0].atk = 0; while (b.time < 20 && !b.result) b.step(); const L = b.log.filter(e => e.kind === "hit" && e.to === b.E[0].uid && e.burn); return { n: L.length, sum: L.reduce((a, e) => a + e.amt, 0) }; };
  const t1 = ticks(1), t2 = ticks(2); assert.ok(t1.n >= 18 && t1.n <= 20, "1명 화상 틱 1초마다 " + t1.n); assert.ok(Math.abs(t2.n - t1.n) <= 1, "2명이어도 화상 하나(틱 수 같음)"); assert.ok(t2.sum > t1.sum * 1.5, "2명이면 수치가 더 커짐"); [EH.passive, EH.pasPow] = P0;
  { const u = { alive: true }, b = E.createBattle(D, [{ id: em, slot: 3, level: 1, noUlt: true }], [{ id: tank, slot: 0, level: 30, noUlt: true }], { seed: 1, record: true }); b.A[0].atk = 0; b.E[0].atk = 0; b.E[0].burn = { v: 100, tick: 1, src: b.A[0], loud: true }; b.A[0].atk = 1; while (b.time < 3.5) b.step(); const A = b.log.filter(e => e.kind === "hit" && e.burn).map(e => e.amt); assert.ok(A.length >= 3 && Math.abs(A[1] / A[0] - 0.9) < 0.03 && Math.abs(A[2] / A[1] - 0.9) < 0.03, "틱마다 10%씩 줄어듦 " + A); }
  console.log("ok · 화상 수치 하나", t1.n, t2.n, Math.round(t1.sum), Math.round(t2.sum)); }
// 2026-12-04 화상 유물(lineBurn): 범위 안 아군(불 빼고)만, 평타·궁극기에 유물 화상, 세기는 유물 amount
{ const t = [{ id: 'knight', slot: 0, level: 1, star: 1 }, { id: 'assassin', slot: 1, level: 1, star: 1 }, { id: 'frog', slot: 6, level: 1, star: 1 }];
  const run = id => { const b = E.createBattle(D, t, t.map(x => ({ ...x })), { seed: 3, skills: id ? [{ id }] : [] }); let rb = null; while (!b.result && b.time < 30) { b.step(); b.E.forEach(x => { if (x.burn) rb = x.burn; }); } return { got: b.A.filter(u => u.relBurn).map(u => u.h.id), rb }; };
  const f = run('burnfront'), h = run('burnhuman'), n = run(null); assert.deepStrictEqual(f.got, ['knight', 'assassin'], "전방열만(후반열 리비 빼고)"); assert.ok(f.rb && f.rb.v > 0, "유물 화상이 걸림");
  assert.deepStrictEqual(h.got, ['knight', 'assassin'], "인간만"); assert.ok(!n.rb && !n.got.length, "유물 없으면 없음");
  const fire = D.heroes.find(x => !x.mob && x.el === 'fire' && x.race === 'human').id, b = E.createBattle(D, [{ id: fire, slot: 0, level: 1 }], [{ id: 'knight', slot: 0, level: 1 }], { seed: 1, skills: [{ id: 'burnhuman' }] }); assert.ok(b.A[0].relBurn, "불 영웅도 받음(2026-12-04 속성 꼬리표 뗌)");
  console.log("ok · 화상 유물"); }
// 2026-12-04 냉기: 적마다 남은 초 하나, 걸 때마다 더해짐, 1초에 1씩 줄어듦, 이동은 안 늦춤
{ const id = n => D.heroes.find(h => h.name === n).id, b = E.createBattle(D, [{ id: id("리비"), slot: 6, level: 5 }, { id: id("크리스탈"), slot: 7, level: 5 }], [{ id: id("록시"), slot: 0, level: 30, noUlt: true }], { seed: 1 });
  const T = b.E[0]; T.atk = 0; let mx = 0; while (b.time < 20 && !b.result) { b.step(); mx = Math.max(mx, T.chill || 0); }
  assert.ok(mx > 4, "냉기 초가 더해짐(예전엔 최대 3초) " + mx.toFixed(1)); const b2 = E.createBattle(D, [{ id: id("엠버"), slot: 6, level: 1, noUlt: true }], [{ id: id("록시"), slot: 0, level: 30, noUlt: true }], { seed: 1 }); b2.A[0].atk = 0; b2.E[0].atk = 0; b2.E[0].chill = 5; while (b2.time < 2) b2.step();
  assert.ok(Math.abs(b2.E[0].chill - 3) < 0.1, "1초에 1씩 줄어듦 " + b2.E[0].chill); console.log("ok · 냉기 초 쌓임", mx.toFixed(1)); }
// 2026-12-07 티어4 칸 = 가장 높은 시작 등급(티어3)을 합성된 상태로: 적 팀·정예 (사용자: "티어 34합쳐 티어 3으로" · 적도 "같은 규칙" · 정예 "네, 붙여요")
{ const D3 = JSON.parse(JSON.stringify(D)); D3.bell.tiers = [['elite']]; let merged = 0, elite = 0;
  for (let n = 0; n < 20; n++) { const t = E.stageTeam(D, n, null, 0, 10); t.team.forEach(u => { if ((u.star || 1) > 1) { merged++; assert.strictEqual(E.heroGrade(D, u.id), 1); /* 2026-12-09 모두 티어1 시작이라 합성된 티어1 (예전 3) */ } });
    if (E.bellFx(D3, n, 1, 10).indexOf('elite') >= 0) { const t3 = E.stageTeam(D3, n, null, 1, 10), u = t3.team[t3.team.length - 1], top = Math.max(...t3.team.slice(0, -1).map(x => E.heroGrade(D3, x.id) + (x.star || 1) - 1)); if (top >= 3) { elite++; assert.strictEqual(E.heroGrade(D3, u.id) + (u.star || 1) - 1, 4, '정예 = 한 등급 위(티어4 = 티어3 합성)'); } } }
  assert.ok(merged > 0 && elite > 0); console.log('ok · 티어4 칸 = 티어3 합성(적 ' + merged + '명, 정예 ' + elite + '번)'); }
// 2026-12-07 플레이어가 받는 곳도 티어4 칸 = 티어3 합성(상점·상인·모닥불·룰렛·전리품·합류): 합성 단계(star)를 같이 넘기고 gainUnit이 받음
{ assert.deepStrictEqual(E.lootParse('h:shadow:2'), { type: 'h', id: 'shadow', star: 2 }); assert.deepStrictEqual(E.lootParse('h:shadow'), { type: 'h', id: 'shadow' });
  const u = []; E.gainUnit(D, u, 'shadow', 2); E.gainUnit(D, u, 'shadow', 1); assert.deepStrictEqual(u.map(x => x.star), [2, 1], '티어3 시작 + 합성 1번 = 티어4, 더는 합성 안 됨');
  const mk = s => { let x = s; return () => (x = (x * 9301 + 49297) % 233280) / 233280; }; let camp = 0, merch = 0, groll = 0, loot = 0;
  for (let n = 0; n < 20; n++) { const r = mk(n + 1), cs = [], ids = E.rollCampfire(D, r, 10, n, cs); cs.forEach((s, i) => { if (s > 1) { camp++; assert.strictEqual(E.heroGrade(D, ids[i]), 1); /* 2026-12-09 모두 티어1 시작 (예전 3) */ } });
    E.rollMerchant(D, n, r, 10, []).forEach(it => { if (it.star > 1) merch++; }); E.rollGroll(D, n, r, 10, []).forEach(k => { if (E.lootParse(k).star > 1) groll++; });
    E.lootPool(D, E.stageTeam(D, n, null, 0, 10), r, 10).forEach(k => { if (E.lootParse(k).star > 1) loot++; }); }
  assert.ok(camp && merch && groll && loot); console.log('ok · 받는 곳 티어3 합성(모닥불 ' + camp + ' · 상인 ' + merch + ' · 룰렛 ' + groll + ' · 전리품 ' + loot + ')'); }
{ /* 2026-12-07 칸델라 궁극기: 가까운 적 3명만 맞고 화상 */
  const D=require('./게임/data.js'),E=require('./게임/engine.js'),assert=require('assert');
  const U=D.heroes.find(h=>h.id==='candle').ult; assert.strictEqual(U.targets,3);
  const k=D.battle.ultPower.mage*D.heroes.find(h=>h.id==='candle').ultPow; assert.strictEqual(Math.round(U.mul*k*100),79); assert.strictEqual(Math.round(D.elementFx.fire.mul*U.burnAll*100),40);
  console.log('ok candle targets');
}
{ /* 2026-12-07 숫자 3칸: 18명 모두 칸 표 3개, 게일 가까운 적 3명 */
  const D=require('./게임/data.js'),assert=require('assert');
  for(const id of D.recruit.pool){ const U=D.heroes.find(h=>h.id===id).ult; assert.strictEqual(Object.keys(U.ranks||{}).length,3,id+' 칸 3개'); }
  assert.strictEqual(D.heroes.find(h=>h.id==='windlord').ult.targets,3);
  console.log('ok ranks 18');
}
{ /* 2026-12-07 티어업 칸 카드: 합성하면 카드 2장, 고르면 칸, 티어3 시작은 무작위 칸, 전투에 반영 */
  const D=require('./게임/data.js'),E=require('./게임/engine.js'),assert=require('assert');
  const us=[]; E.gainUnit(D,us,'candle',1); assert.ok(!us[0].rk||!Object.keys(us[0].rk).length,'티어1 시작은 칸 없음');
  const u=E.gainUnit(D,us,'candle',1).unit; assert.strictEqual(u.star,2); assert.strictEqual(u.rkPend.length,1); assert.strictEqual(u.rkPend[0].length,2);
  const c=E.rankPick(D,u,1); assert.strictEqual(u.rk[c.key],c.n); assert.ok(!u.rkPend,'고르면 대기 카드 없음');
  const t3=[]; E.gainUnit(D,t3,'knight',1); assert.ok(!t3[0].rk||!Object.keys(t3[0].rk).length,'안셀름도 티어1 시작이라 칸 없음'); /* 2026-12-09 모두 티어1 시작 (예전: 티어3 시작은 칸이 올라가 있음) */
  const h=D.heroes.find(x=>x.id==='candle'), U=E.rankedUlt(D,h,{targets:2,dmg:5}); assert.strictEqual(U.targets,5); assert.ok(Math.abs(U.mul/h.ult.mul-1.79/0.79)<1e-9); assert.strictEqual(h.ult.targets,3,'원본은 그대로');
  assert.strictEqual(E.rankedUlt(D,D.heroes.find(x=>x.id==='bear'),{trigger:5}).trig.n,5);
  assert.strictEqual(E.rankValue(D,'candle','dmg',99),1.79,'최대에서 멈춤');
  console.log('ok rank cards');
}
{ /* 2026-12-07 칸 따라 바뀌는 설명 */
  const D=require('./게임/data.js'),E=require('./게임/engine.js'),assert=require('assert');
  assert.strictEqual(E.ultDesc(D,'candle',{targets:2,dmg:1}),'가까운 적 5명에게 공격력 99% 피해를 주고, 화상(총 공격력 40%)을 입힌다.');
  assert.strictEqual(E.ultDesc(D,'candle'),D.heroes.find(h=>h.id==='candle').ult.desc);
  for(const id of D.recruit.pool) assert.ok(!/\{\w+\}/.test(D.heroes.find(h=>h.id===id).ult.desc),id+' 설명에 틀 글자 없음');
  console.log('ok ult desc');
}
// 2026-12-07 둘째 궁극기(ult2) 견본: 풀 영웅마다 있고, 칸 3개·설명 채움, 궁극기로 바꿔 끼워도 전투가 끝까지 돎
{
  for(const id of D.recruit.pool){ const h=D.heroes.find(x=>x.id===id), U=h.ult2; assert.ok(U&&U.name,id+' ult2'); assert.strictEqual(Object.keys(U.ranks).length,3,id+' ult2 칸 3개'); assert.ok(!/\{\w+\}/.test(U.desc),id+' ult2 설명');
    for(const k in U.ranks) assert.ok(D.skills.rankLabels[k],id+' 칸 이름 '+k);
    const o=h.ult; h.ult=U; try{ const b=E.createBattle(D,[{id,slot:0,level:1}],[{id:'knight',slot:0,level:1},{id:'wolf',slot:1,level:1}],{seed:3}); let g=0; while(!b.result&&g++<200000) b.step(); assert.ok(b.result,id+' ult2 전투 끝남'); } finally { h.ult=o; } }
  console.log('ok ult2');
}
// 2026-12-07 둘째 궁극기 무작위: 새 개체 반반, 전투에서 그 궁극기를 씀, 합성은 높은 단계 쪽, 설명·칸도 그 궁극기
{
  let alt=0; for(let i=0;i<400;i++){ const units=[]; if(E.gainUnit(D,units,'ranger').unit.alt) alt++; } assert.ok(alt>140 && alt<260,"새 게임 첫 개체도 반반쯤: "+alt);
  const b=E.createBattle(D,[{id:'ranger',slot:0,level:1,alt:true}],[{id:'knight',slot:0,level:1}],{seed:1}); assert.strictEqual(b.A[0].h.ult.kind,'aoe',"alt면 흩뿌리는 화살"); assert.strictEqual(b.A[0].alt,true);
  const b2=E.createBattle(D,[{id:'ranger',slot:0,level:1,alt:false}],[{id:'knight',slot:0,level:1}],{seed:1}); assert.strictEqual(b2.A[0].h.ult.kind,'pierce');
  const r=E.createBattle(D,[{id:'ranger',slot:0,level:1,alt:true,rk:{targets:2}}],[{id:'knight',slot:0,level:1}],{seed:1}); assert.strictEqual(r.A[0].h.ult.targets,4,"ult2 칸도 오름");
  assert.ok(/가까운 적 4명/.test(E.ultDesc(D,'ranger',{targets:2},true)),"ult2 설명");
  const m=[]; const a1=E.gainUnit(D,m,'boar').unit; a1.alt=false; const a2=E.gainUnit(D,m,'boar').unit; // merge.auto면 이미 합쳐짐
  const one=m.find(u=>u.id==='boar'); assert.ok(one && (one.star||1)>=1);
  const x=[{uid:1,id:'boar',star:1,alt:false},{uid:2,id:'boar',star:2,alt:true,rk:{targets:1}}]; E.mergeUnits(D,x,1,2); assert.strictEqual(x[0].alt,true,"높은 단계 쪽 궁극기"); 
  const cards=E.rankCards(D,{id:'fox',alt:true},()=>0.1); assert.ok(cards.every(c=>['hits','dmg','burn'].includes(c.key)),"ult2 칸 카드");
  console.log('ok ult2 무작위');
}
// 2026-12-08 각성(패시브) 끔: 티어4여도 인게임에서 안 켜짐
{ D.gradeEffects.passiveOn.off=PASOFF; assert.strictEqual(PASOFF,true,'data에서 꺼 둠'); const h=D.heroes.find(h=>!h.mob&&h.passive); const b=E.createBattle(D,[{id:h.id,slot:0,level:1,star:4}],[{id:'knight',slot:0,level:1}],{seed:1}); assert.ok(!b.A[0].pas && !b.A[0].pasLv,'각성 꺼짐'); console.log('ok 각성 끔'); }
{ delete require.cache[require.resolve("./게임/data.js")]; const D2=require("./게임/data.js"); const r=D2.heroes.find(h=>h.id==='ranger'); assert.ok(r.ult2.off,'data에서 꺼 둠'); const b=E.createBattle(D2,[{id:'ranger',slot:0,level:1,alt:true}],[{id:'knight',slot:0,level:1}],{seed:1}); assert.strictEqual(b.A[0].h.ult.kind,'pierce','alt여도 첫째 궁극기'); assert.strictEqual(E.ultDesc(D2,'ranger',null,true),E.ultDesc(D2,'ranger',null,false)); console.log('ok ult2 끔'); }
// 2026-12-08 록시: 기본 공격 10번 맞을 때마다 주변 피해 + 냉기, 스킬로 맞은 건 안 셈
{ const D3=require("./게임/data.js"); const b=E.createBattle(D3,[{id:'bear',slot:0,level:1}],[{id:'bear',slot:0,level:1},{id:'bear',slot:1,level:1}],{seed:2}); const R=b.A[0]; assert.ok(R.h.ult.chill>0); assert.ok(!R.h.ult.stun&&!R.h.ult.selfShield,'기절·보호막 없음');
  let chilled=false; while(!b.result&&b.time<20){ b.step(); if(b.E.some(x=>x.chill>0)) chilled=true; } assert.ok(chilled,'냉기를 검');
  assert.ok(E.ultDesc(D3,'bear',null,false).startsWith('기본 공격을 10번'),'설명'); console.log('ok 록시 냉기'); }
// 2026-12-08 새 발동 조건·스킬 12명: 실제 전투에서 다 터지는지, 조건 영웅은 다른 에너지를 안 받는지
{ const D4=require("./게임/data.js"); const T=[['bear','candle','fox','valkyrie','song'],['knight','gate','boar','ranger','sprout'],['wolf','thunderbird','batling','fox','song']], EN=['knight','wolf','gate','candle','song'], SL=[0,1,3,6,4], cnt={};
  for(let s=1;s<=10;s++) for(const t of T){ const b=E.createBattle(D4,t.map((id,i)=>({id,slot:SL[i],level:1})),EN.map((id,i)=>({id,slot:SL[i],level:1})),{seed:s}); while(!b.result&&b.time<90) b.step();
    b.A.forEach(u=>{ cnt[u.id]=(cnt[u.id]||0)+u.stats.ults; /* 2026-12-09 레이븐 적마다 한 번 시험 뺌(게이지로 바뀜) */ }); }
  ['bear','candle','fox','valkyrie','song','knight','gate','boar','ranger','sprout','wolf','thunderbird','batling'].forEach(id=>assert.ok(cnt[id]>0,id+' 궁극기가 한 번은 터짐'));
  const k=D4.heroes.find(h=>h.id==='knight').ult; assert.strictEqual(k.trig.kind,'enemyUlt'); assert.ok(!k.win,'안셀름 피해 감소 뺌');
  assert.ok(/^적이 궁극기를 [0-9]+번/.test(E.ultDesc(D4,'knight',null,false))); assert.ok(/^화상 걸린 적을/.test(E.ultDesc(D4,'fox',null,false)));
  { const v=D4.heroes.find(h=>h.id==='valkyrie').ult.ranks.dmg; assert.ok(E.ultDesc(D4,'valkyrie',{dmg:2},false).includes('공격력 '+Math.round((v.base+2*v.per)*100)+'%로'),'칸 오르면 설명도'); }
  console.log('ok 새 스킬 12명'); }
// 2026-12-08 스킬 다듬기: 러시는 적이 쓰러지면 자신만 공격력, 녹스·멜로디는 공속 쌓임, 록시·안셀름·블룸은 최대 체력 기반
{ const D5=require("./게임/data.js"); const T=['boar','batling','song','bear','knight'], EN=['piper','piper','piper','piper','piper'], SL=[0,1,3,6,4]; let boarAtk=0, other=0, spd=0;
  for(let s=1;s<=5;s++){ const b=E.createBattle(D5,T.map((id,i)=>({id,slot:SL[i],level:10})),EN.map((id,i)=>({id,slot:SL[i],level:1})),{seed:s}); while(!b.result&&b.time<90) b.step();
    b.A.forEach(u=>{ if(u.id==='boar') boarAtk=Math.max(boarAtk,u.stkAtk||0); else other=Math.max(other,u.stkAtk||0); if(u.id!=='boar') spd=Math.max(spd,u.stkSpd||0); }); }
  assert.ok(boarAtk>0,'러시 공격력 쌓임'); assert.strictEqual(other,0,'러시 버프는 자신만'); assert.ok(spd>0,'공속 쌓임');
  ['bear','knight','sprout'].forEach(id=>assert.strictEqual(D5.heroes.find(h=>h.id===id).ult.base,'hp',id+' 체력 기반'));
  assert.ok(E.ultDesc(D5,'bear',null,false).includes('최대 체력')); console.log('ok 스킬 다듬기'); }
// 2026-12-09 러시 쌓임은 판이 끝나도 남음(keep): 1판 결과를 applyKeep으로 영웅에 넣고 2판은 그 값에서 시작
{ const D6=require("./게임/data.js"); const units=[{uid:7,id:'boar',star:1}]; const sp=()=>[{id:'boar',slot:0,level:10,uid:7,keep:E.unitBattleSpec(D6,units[0]).keep}].concat(['batling','song','bear'].map((id,i)=>({id,slot:[1,3,6][i],level:10})));
  const EN=['piper','piper','piper','piper','piper'].map((id,i)=>({id,slot:[0,1,3,6,4][i],level:1}));
  const r1=E.applyKeep(units,E.battle(D6,sp(),EN,{seed:1})); const k1=units[0].keep; assert.ok(k1&&k1.n>0&&k1.atk>0,'1판 쌓임 저장');
  const b=E.createBattle(D6,sp(),EN,{seed:2}); assert.ok(Math.abs(b.A[0].stkAtk-k1.atk)<1e-9,'2판은 쌓인 값에서 시작'); while(!b.result&&b.time<90) b.step();
  assert.ok(b.A[0].keepN>=k1.n && b.A[0].keepN<=D6.heroes.find(h=>h.id==='boar').ult.max,'최대치까지만'); assert.ok(r1.units[0].tuid===7); console.log('ok 러시 쌓임 영구'); }

// 2026-12-09 체력 조건·아군 쓰러짐 발동 없음(사용자: "적체력이나 아군체력 이하일때 발동은 빼" · "블룸도 쓰러지면 사망이야")
{ const D7=require("./게임/data.js"); D7.recruit.pool.forEach(id=>{ const t=(D7.heroes.find(h=>h.id===id).ult.trig||{}).kind; assert.ok(t!=="lowHp"&&t!=="allyDeath",id+" 발동 조건 "+t); }); console.log("ok 한 번뿐인 발동 없음"); }
// 2026-12-09 유물 풀 11개(사용자: "이 10개로" → 12-09 전투 북 더함), 모두 그림 아이콘 있음
{ const D8=require("./게임/data.js"); assert.strictEqual(E.skillPool(D8).length,11); D8.skills.pool.forEach(id=>assert.ok(require("fs").existsSync(__dirname+"/게임/img/p/skill_"+id+".png"),id+" 아이콘")); console.log("ok 유물 풀 10개"); }
// 2026-12-09 유물 keep(불씨 먼저): 쌓인 횟수가 유물 칸에 남고, 다음 판은 그만큼 공격력에서 시작
{ const D9=require("./게임/data.js"); const sk=[{id:'kindle',level:1}]; const T=['candle','thunderbird','fox','knight','song'].map((id,i)=>({id,slot:[0,1,3,6,4][i],level:10})), EN=['piper','piper','piper','piper','piper'].map((id,i)=>({id,slot:[0,1,3,6,4][i],level:1}));
  E.applyKeep([],E.battle(D9,T,EN,{seed:1,skills:sk})); const n1=(sk[0].keep||{}).n; assert.ok(n1>0&&n1<=100,'불씨 쌓임 저장 '+n1);
  const b=E.createBattle(D9,T,EN,{seed:2,skills:sk}); const a=D9.skills.list.find(s=>s.id==='kindle').amount; assert.ok(Math.abs(b.A[0].stkAtk-n1*a)<1e-9,'2판은 쌓인 만큼에서 시작');
  const sk2=[{id:'pulse',level:1}]; /* 2026-12-09 서리 손아귀도 keep이 돼서 keep 없는 숲의 맥박으로 */ E.applyKeep([],E.battle(D9,T,EN,{seed:1,skills:sk2})); assert.ok(!sk2[0].keep,'keep 없는 유물은 안 남음'); console.log('ok 유물 쌓임 영구(불씨)'); }
// 2026-12-09 쿨타임 유물 grow: 쓸 때마다 효과 5%씩, 판을 넘어 남음(최대 20번). 쌓임 유물 4개도 keep
{ const DA=require("./게임/data.js"); assert.ok(DA.skills.pool.every(id=>DA.skills.list.find(s=>s.id===id).keep),'풀 유물 10개 모두 keep');
  const T=['candle','thunderbird','fox','knight','song'].map((id,i)=>({id,slot:[0,1,3,6,4][i],level:10})), EN=['piper','piper','piper','piper','piper'].map((id,i)=>({id,slot:[0,1,3,6,4][i],level:1}));
  const sk=[{id:'meteor',level:1}]; E.applyKeep([],E.battle(DA,T,EN,{seed:1,skills:sk})); const n1=(sk[0].keep||{}).n; assert.ok(n1>0&&n1<=20,'유성 쓴 횟수 저장 '+n1);
  const b=E.createBattle(DA,T,EN,{seed:2,skills:sk}); assert.strictEqual(b.A[0].stkAtk||0,0,'쿨타임 유물은 공격력을 직접 주지 않음'); console.log('ok 유물 grow'); }
// 2026-12-09 유물끼리 맞물림: 서리 바람→서리 손아귀, 수호막→빛의 축복, 유성(화상)→불씨 (사용자: "스킬이랑 유물조합조은지 안맞으면 효과바꿔")
{ const T=['wolf','boar','song','gate','batling'].map((id,i)=>({id,slot:i,level:1,star:1}));
  [['rime','frost'],['grace','ward'],['kindle','meteor']].forEach(function(p){ const n=function(ids){ return E.battle(D,T,T.map(x=>Object.assign({},x)),{seed:5,skills:ids.map(id=>({id:id,keep:{n:0}}))}).relics[0].keep.n; };
    assert.ok(n(p)>n([p[0]])+5, p.join('+')+' 같이 들면 더 쌓임: '+n([p[0]])+' → '+n(p)); }); console.log('ok 유물끼리 맞물림'); }
// 2026-12-09 own: 로빈·키츠는 짝(냉기·화상)이 없어도 자기 평타로 궁극기가 나감 (사용자: "네, 고쳐 줘")
{ const mk=ids=>ids.map((id,i)=>({id,slot:i,level:1,star:1})), B=E.createBattle(D,mk(['wolf','boar','ranger','fox','song']),mk(['wolf','boar','batling','song','sprout']),{seed:1}); while(!B.result&&B.time<120)B.step();
  ['ranger','fox'].forEach(id=>assert.ok(B.A.find(u=>u.h.id===id).stats.ults>0,id+' 혼자서도 궁극기')); console.log('ok 짝 없이도 궁극기'); }
// 2026-12-09 시작 유물: 풀 영웅 13명 모두 짝 유물이 있고, 봇도 시작할 때 받음 (사용자: "1")
{ D.recruit.pool.forEach(id=>assert.ok(D.skills.pool.includes(E.startRelic(D,id)),id+' 시작 유물')); assert.strictEqual(E.startRelic(D,'candle'),'kindle');
  const R=E.campaign(D,{seed:2}); assert.ok((R.skills||[]).length>0,'봇 유물'); console.log('ok 시작 유물'); }
// 2026-12-09 스테이지별 적 배율(stageMul): 1-2는 약하게, 1-10은 세게 (사용자: "난이도부터")
{ const a=E.stageTeam(D,1,{seed:1}).team, b=E.stageTeam(D,9,{seed:1}).team; assert.ok(a[0].mul.hp<1,'1-2 적 약하게 '+a[0].mul.hp); assert.ok(b.some(u=>u.mul.hp>=1.9),'1-10 적 세게'); console.log('ok 스테이지별 적 배율'); }
// 2026-12-09 판마다 다른 적 팀: data.runSeed가 다르면 팀이 다르고, 같으면 같음 (사용자: "다르게 규칙해. 영웅많은데 왜..")
{ const ids=rs=>{ const d=Object.assign({},D,{runSeed:rs}); return [1,3,5,7,9].map(n=>E.stageTeam(d,n,null,0,3).team.map(u=>u.id).join(',')).join('|'); };
  assert.strictEqual(ids(5),ids(5),'같은 판은 같은 팀'); assert.ok(new Set([1,2,3,4,5,6].map(ids)).size>=5,'판마다 다른 팀'); console.log('ok 판마다 다른 적 팀'); }

// 2026-12-15 처치 골드: 적을 쓰러뜨리면 player.killGold만큼 골드 (사용자: "적을 처치하면 경험치처럼 골드도 획득하도록 해줘")
{ const a=E.campaign(D,{seed:3}), d0=Object.assign({},D,{player:Object.assign({},D.player,{killGold:0})}), b=E.campaign(d0,{seed:3});
  assert.ok(a.killGold>0&&a.killGold%D.player.killGold===0,'처치 골드 받음 '+a.killGold); assert.strictEqual(b.killGold,0,'0이면 안 받음'); console.log('ok 처치 골드'); }

// 2026-12-15 장비: 능력치만, 영웅마다 3칸, 상점 장비 줄, 영웅이 빠지면 가방으로 (사용자: "역시 장비를 만들어야겠어")
{ const Q=D.equip; assert.ok(Q&&Q.enabled&&Q.slots===3&&Q.list.length,'장비 표');
  const s=E.equipStats(D,[{id:'sword',grade:1},{id:'sword',grade:4},null]); assert.ok(Math.abs(s.atk-(Q.list[0].v[0]+Q.list[0].v[3]))<1e-9&&s.hp===0,'능력치 합');
  const mk=eq=>E.createBattle(D,[{id:'knight',slot:0,level:1,star:1,eq}],E.stageTeam(D,0).team,{seed:1}).A[0];
  const a=mk(null), b=mk([{id:'sword',grade:2},{id:'armor',grade:2},{id:'gloves',grade:2}]);
  assert.ok(Math.abs(b.atk/a.atk-1.1)<1e-6&&Math.abs(b.maxHp/a.maxHp-1.1)<1e-6&&Math.abs(a.interval/b.interval-1.08)<1e-6,'전투 능력치 반영');
  const sh=E.rollShopEquip(D,(()=>{let x=1;return()=>(x=x*16807%2147483647)/2147483647})(),1,0); assert.strictEqual(sh.length,Q.shop,'상점 장비 줄 칸'); assert.ok(sh.every(x=>x.price===E.equipPrice(D,x)),'값');
  const u={uid:1,id:'knight',star:1}; assert.strictEqual(E.equipPut(D,u,0,{id:'sword',grade:1}),null); assert.deepStrictEqual(E.equipPut(D,u,0,{id:'armor',grade:1}),{id:'sword',grade:1},'바꾸면 원래 것을 돌려줌');
  const units=[{uid:1,id:'knight',star:1,eq:[{id:'sword',grade:1}]},{uid:2,id:'knight',star:1,eq:[{id:'armor',grade:3},null,{id:'gloves',grade:2}]}], bag=[];
  E.mergeUnits(D,units,1,2,bag); assert.strictEqual(units.length,1); assert.strictEqual(bag.length,2,'합성 재료 장비는 가방으로');
  const R=E.campaign(D,{seed:2}); assert.ok(R.equip.bought>0&&R.equip.worn>0,'봇이 장비를 사서 낌 '+JSON.stringify(R.equip)); console.log('ok 장비'); }
// 2026-12-15 적 장비: 스테이지 따라 늘고 무작위 (사용자: "스테이지 따라 늘리고 무작위로 껴줘")
{ const c=n=>E.stageTeam(D,n,null,0,3).team.filter(u=>!u.mob).map(u=>(u.eq||[]).length);
  assert.ok(c(0).every(x=>x===0),'1-1 적은 장비 없음'); assert.ok(c(12).every(x=>x===3),'뒤쪽 적은 3개');
  const t=E.stageTeam(D,12,null,0,3).team.filter(u=>!u.mob)[0], b=E.createBattle(D,[],[t],{seed:1}).E[0], b0=E.createBattle(D,[],[Object.assign({},t,{eq:null})],{seed:1}).E[0];
  const s=E.equipStats(D,t.eq); assert.ok(Math.abs(b.maxHp/b0.maxHp-(1+s.hp))<1e-6&&Math.abs(b.atk/b0.atk-(1+s.atk))<1e-6,'적 전투 능력치 반영'); console.log('ok 적 장비'); }
// 2026-12-15 봇 장비가 실제 전투에 넘어가는지(autoFormation이 eq를 빠뜨렸던 것)
{ const R=E.campaign(D,{seed:2,trace:true}), b=R.trace.filter(t=>t.k==='battle'&&t.det); assert.ok(b.some(t=>t.det.my.some(m=>m[3].length)),'우리 편 전투에 장비가 들어감'); console.log('ok 봇 장비 전투 반영'); }
