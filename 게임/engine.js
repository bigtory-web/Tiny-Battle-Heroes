// 방치형 RPG 전투 테스트베드 엔진. 화면과 분리되어 있어서 Node에서도 같은 코드로 대량 실행해요.
//  battle(data, ally, enemy, { seed, modules, record }) → 실시간 자동 전투 한 판
//    ally/enemy: [{ id, level, slot(0~4: 0·1 앞줄, 2~4 뒷줄), mul?: { hp, atk } }]
//  stageTeam(data, n) → 캠페인 n번째 스테이지의 적 팀
//  campaign(data, { seed, modules, maxHours }) → 봇이 편성·전투·레벨업·방치를 반복하며 진행
//  compare(data, moduleKey, optionA, optionB, opts) → 요소 하나만 바꿔 캠페인을 나란히 비교
(function (root) {
  'use strict';

  function makeRng(seed) {
    var a = (seed >>> 0) || 1;
    return function () {
      a = (a + 0x6D2B79F5) | 0;
      var t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  function heroById(data, id) { for (var i = 0; i < data.heroes.length; i++) if (data.heroes[i].id === id) return data.heroes[i];
    var M = data.mobs || []; for (var j = 0; j < M.length; j++) if (M[j].id === id) return M[j]; return null; }
  // 바꿔 끼우는 요소: opts.modules로 덮어쓸 수 있어요 ({ targeting: 'lowest' } 처럼)
  function mod(data, mods, key) { var m = data.modules[key], pick = (mods && mods[key]) || m.pick; return { pick: pick, o: m.options[pick] }; }

  // ───── 전투 한 판 ─────
  function createBattle(data, ally, enemy, opts) {
    opts = opts || {};
    var B = data.battle, rand = makeRng(opts.seed || 1), mods = opts.modules || {}, rec = opts.record;
    var EN = mod(data, mods, 'energy').o, TG = mod(data, mods, 'targeting').pick, EL = mod(data, mods, 'element').o;
    var SY = mod(data, mods, 'synergy'), HD = mod(data, mods, 'healDecay'), SE = mod(data, mods, 'startEnergy').o;
    var t = 0, log = [], uid = 0;

    function makeUnit(spec, side, team) {
      var h = heroById(data, spec.id), alt0 = spec.alt != null ? !!spec.alt : side === 'E' && h && !h.mob && h.ult2 ? rand() < 0.5 : false, rk0 = spec.rk || (side === 'E' && h && !h.mob && h.ult && h.ult.ranks ? rankRandom(data, { id: h.id, uid: spec.slot + 1, star: spec.star || 1, alt: alt0 }, (h.grade || 1) - 1 + (spec.star || 1) - 1) : null); if (h && ((rk0 && h.ult && h.ult.ranks) || (alt0 && h.ult2))) { var h1 = {}; for (var hq in h) h1[hq] = h[hq]; h1.ult = rankedUlt(data, h, rk0, alt0); if (alt0 && h.ult2) h1.ultName = h.ult2.name; h = h1; } /* 2026-12-07 alt: 둘째 궁극기(ult2)를 가진 개체(적은 무작위) */ /* 2026-12-07 칸만큼 바뀐 궁극기(적은 등급·합성만큼 무작위) */ var lv = spec.level || 1, g = 1 + data.growth.perLevel * (lv - 1), m = spec.mul || {};
      var eqS = equipStats(data, spec.eq); /* 2026-12-15 장비(우리 편·적 모두 spec.eq) */ var HB = side === 'A' && data.heroBoost ? data.heroBoost : null, hb = function (s) { return HB ? ((HB[h.job] || {})[s] || 0) + ((HB.all || {})[s] || 0) : 0; }; // 2026-11-27 영구 강화 영웅 줄(우리 편만). shortcut: 방어력도 %라 탱커만 득, 숫자 정할 때 고정값으로 바꿀지 봄
      var hp = h.hp * g * (m.hp || 1) * (1 + hb('hp')) * (h.mob ? 1 : B.heroHp || 1) * (1 + eqS.hp); /* 2026-12-15 장비 체력 */ /* 2026-12-04 영웅 기본 체력 배율(몹 빼고, 아군·적 영웅 모두) */
      var AR = B.arena, p0 = AR.pos[spec.slot] || AR.pos[0];
      return { uid: ++uid, id: h.id, name: h.name, h: h, side: side, slot: spec.slot, star: spec.star || 1, line: AR.lines ? (AR.lines[spec.slot] || 0) : (spec.slot < 2 ? 0 : 1), front: (AR.lines ? (AR.lines[spec.slot] || 0) === 0 : spec.slot < 2) || h.mob === 'goblin' || h.mob === 'chest', level: lv,
        x: spec.x != null ? spec.x : (side === 'A' ? p0[0] : AR.w - p0[0]), y: spec.y != null ? spec.y : p0[1], face: side === 'A' ? 1 : -1, moving: false, tgt: null,
        reach: AR.reach[h.range], spd: AR.speed[h.range],
        maxHp: hp, hp: hp, atk: h.atk * g * (m.atk || 1) * (1 + hb('atk')) * (1 + eqS.atk), def: h.def * g * starArr(data, spec.star, 'defMul', h.grade) * (1 + hb('def')) * (1 + eqS.def), /* 2026-12-04 별은 방어를 안 올림(merge.defMul) (사용자: "체력 기준인거고. DPS는 2배까진 아니고. 1.5배." · "방어 공속 치명타 사거리는 동일하네 태생인가봐"). 예전 2026-11-27 별이 방어도 올림("일단 다 올리자") */ interval: h.interval / (spec.spd || 1) / (1 + eqS.spd), range: h.range, swampV: spec.swamp || 0, swampE: spec.swampE || 0, /* 2026-11-26 늪: 살아 있는 1초마다 공격력 +swampV. 2026-11-27: swampE가 있으면 swampE초마다 계단식(늪 칸) */ race2: spec.race2 && spec.race2 !== h.race ? spec.race2 : null, /* 단상으로 더해진 종족 */ el: spec.el || h.el, el2: spec.el2 && spec.el2 !== (spec.el || h.el) ? spec.el2 : null, // el2: 진영 발판으로 더해진 진영 // spec.el: 진영 발판 위면 그 진영
        enMax: (h.ultCost || (B.energyCost && B.energyCost[h.job]) || B.energyMax), /* 2026-11-28 영웅별 ultCost(코라, 사용자: "다 130일필요없어") > 직업별 궁극기 필요 에너지 */ energy: h.ult && h.ult.trig ? (h.ult.trig.kind === 'start' ? ((h.ultCost || (B.energyCost && B.energyCost[h.job]) || B.energyMax)) : 0) : Math.min((h.ultCost || (B.energyCost && B.energyCost[h.job]) || B.energyMax), SE.value + (spec.energy || 0)), trig: h.ult && h.ult.trig || null, timer: rand() * B.startJitter, alive: true, shield: 0, taunt: 0, slow: 0, slowAmt: 0, haste: 0, hasteAmt: 0,
        grade: h.grade || 1, ultLv: 0, pasLv: 0, uk: 1, pas: null, pv: 0, crit: critChance(data, h) + hb('crit'),
        rk: rk0 || null, alt: !!alt0, /* alt: 둘째 궁극기 */ /* 2026-12-07 화면 게이지용: 이 전투 유닛의 오른 칸(적은 무작위) */ boss: !!spec.boss, merc: !!spec.merc, blue: !!spec.blue, endureOnce: !!spec.endure, stats: { dealt: 0, taken: 0, healed: 0, ults: 0, shield: 0 } };
    }
    var A = ally.map(function (s) { var x = makeUnit(s, 'A'); x.tuid = s.tuid != null ? s.tuid : s.uid; if (s.keep) { x.keepN = s.keep.n || 0; x.keepAtk = s.keep.atk || 0; x.stkAtk = (x.stkAtk || 0) + x.keepAtk; } return x; }) /* 2026-12-09 keep: 쌓인 공격력이 판이 끝나도 남음(러시) (사용자: "적이 몇명이나잇다고 저래? 저렇게하려면 영구로 해야됨") */, E = enemy.map(function (s) { return makeUnit(s, 'E'); });
    // 영웅 효과 2개: 궁극기·패시브. 레벨 = spec.ultLv / spec.pasLv (없으면 등급 기본 레벨). 성급은 능력치만 올려요
    var GE = data.gradeEffects || { 1: { ult: 1, pas: 1 }, ultPer: 0.25, pasPer: 0.5, maxLv: 5 };
    A.concat(E).forEach(function (u, i) { var spec = i < A.length ? ally[i] : enemy[i - A.length], base = GE[u.grade] || GE[1] || { ult: 1, pas: 0 };
      var TRD = data.transcend || {}, lvCap = Math.max(GE.maxLv || 5, TRD.enabled ? TRD.maxLv || 5 : 0);
      u.ultLv = Math.min(lvCap, spec.ultLv || base.ult);
      // 초월 추가 스킬: spec.extra = [{ from: 영웅 id, lv }]. 그 영웅의 궁극기를 그 레벨 위력으로 함께 써요
      u.extra = (spec.extra || []).map(function (e) { var hh = heroById(data, e.from); return hh && hh.ult ? { from: e.from, ult: hh.ult, el: hh.el, lv: e.lv, kr: 1 + (GE.ultPer || 0) * (Math.min(lvCap, e.lv) - 1), k: (1 + (GE.ultPer || 0) * (Math.min(lvCap, e.lv) - 1)) * ((B.ultPower && B.ultPower[hh.job]) || 1) * (hh.ultPow || 1) } : null; }) /* 2026-11-28 초월 스킬도 원래 영웅의 직업 위력·영웅 위력을 받음(k), 덤 효과는 레벨만(kr) */.filter(Boolean); var PO = GE.passiveOn, pas0 = PO && PO.off ? 0 : /* 2026-12-08 off: 각성(패시브) 인게임에서 끔 */ PO && (spec.star || 1) >= (PO.star || 1) && (u.grade || 1) + (data.recruit.merge && data.recruit.merge.byGrade ? (spec.star || 1) - 1 : 0) >= PO.grade ? 1 : base.pas; /* 2026-12-05 등급 합성이면 지금 등급(시작 + 합성)으로 봐요 */ /* 패시브: 등급 PO.grade 이상 영웅이 ★PO.star가 되면 켜져요 */ u.pasLv = u.h.passive ? Math.min(GE.maxLv || 5, spec.pasLv != null ? spec.pasLv : pas0) : 0;
      u.ukLv = 1 + (GE.ultPer || 0) * (u.ultLv - 1); /* 2026-11-28 덤 효과(확률·비율)는 궁극기 레벨만 받음 */ u.uk = (1 + (GE.ultPer || 0) * (u.ultLv - 1)) * ((B.ultPower && B.ultPower[u.h.job]) || 1) * (u.h.ultPow || 1); /* 2026-11-28 직업별 궁극기 위력(data.battle.ultPower) × 영웅별(hero.ultPow) */
      u.noUlt = !!spec.noUlt; u.noPas = !!spec.noPas; /* 2026-11-28 밸런스 측정용: 이 영웅만 궁극기·초월 스킬(noUlt) / 패시브(noPas) 끔 */
      if (opts.statsOnly || u.noUlt) u.extra = []; /* 2026-11-27 밸런스 측정용: 능력치만(궁극기·패시브·초월 스킬 끔, 직업 효과는 남김) */
      Object.defineProperty(u, 'pv', { configurable: true, enumerable: true, get: function () { return this.winT > 0 && this.win && this.win.kind === this._k ? this._pvW || 0 : this.pv0 || 0; }, set: function (v) { this._pvW = v; } }); /* 2026-11-29 버그: 궁극기 창이 켜진 동안 종류가 다른 패시브도 창 값을 읽던 것 — 마지막으로 확인한 종류(_k)가 창 종류일 때만 창 값, 아니면 패시브 값(pv0) */
      if (u.pasLv > 0 && !opts.statsOnly && !u.noPas) { u.pas = u.h.pasPow ? Object.assign({}, u.h.passive, { v: u.h.passive.v * u.h.pasPow }) : u.h.passive; u.pv = u.pv0 = u.pas.v * (1 + (GE.pasPer || 0) * (u.pasLv - 1)); } /* 2026-11-28 pasPow: 영웅별 패시브 위력(v에 곱함), pv0: 궁극기 창이 끝나면 되돌릴 패시브 값 */ });
    // 시작할 때 걸리는 패시브
    A.concat(E).forEach(function (u) { if (!u.pas) return; var k = u.pas.kind, mine = u.side === 'A' ? A : E, opp = u.side === 'A' ? E : A;
      if (k === 'shieldAlly') { var na = mine.filter(function (x) { return x !== u; }).sort(function (a, b) { return dist(a, u) - dist(b, u); })[0] || u; na.shield += na.maxHp * u.pv; }
      else if (k === 'openHaste') { u.haste = PP(u).dur; u.hasteAmt = u.pv; }
      else if (k === 'teamEnergyStart') mine.forEach(function (x) { x.energy = Math.min(x.enMax, x.energy + u.pv); });
      else if (k === 'ambush') u.stealth = u.pv;
      else if (k === 'dive' && opp.length) { var bk = opp.reduce(function (m, x) { return Math.abs(x.x - u.x) > Math.abs(m.x - u.x) ? x : m; }); u.x = bk.x - u.face * 40; u.y = bk.y; }
      if (k === 'shieldStart') u.shield += u.maxHp * u.pv;
      else if (k === 'energyStart') u.energy = Math.min(u.enMax, u.energy + u.pv);
      else if (k === 'haste') u.interval /= 1 + u.pv;
      else if (k === 'auraAtk') (u.side === 'A' ? A : E).forEach(function (x) { x.atk *= 1 + u.pv; }); });
    function team(side) { return side === 'A' ? A : E; }
    function foes(u) { return u.side === 'A' ? E : A; }
    function JP(u) { return (u && B.jobPassive && B.jobPassive[u.h.job]) || {}; } // 2026-11-26 직업 효과
    function alive(list) { return list.filter(function (x) { return x.alive; }); }
    // ───── 영웅 특성(2026-11-21): has(u, 종류) = 살아 있고 그 특성을 가졌는지. 같은 편/상대 편에서 그 특성 가진 영웅들 ─────
    function on(u, k) { u._k = k; return (u.pas && u.pas.kind === k) || (u.winT > 0 && u.win && u.win.kind === k); }
    function has(u, k) { return !!u && u.alive && on(u, k); }
    function holders(side, k) { return alive(team(side)).filter(function (x) { return on(x, k); }); }
    function PP(u) { return u.winT > 0 && u.win && (!u.pas || u.win.kind === u._k) ? u.win : (u.pas || {}); } // 지금 켜진 효과의 값들
    function reviveU(src, d, pct) { d.alive = true; d.hp = d.maxHp * pct; d.shield = 0; d.burn = null; d.burns = []; d.stun = 0; if (rec) log.push({ t: t, kind: 'heal', from: src.uid, to: d.uid, amt: Math.round(d.hp) }); }
    var shSrc = null; // 지금 행동 중인 영웅: 그 사이에 생긴 보호막을 이 영웅이 준 것으로 세요 (DPS 창)
    function addShield(x, amt) { if (!x.alive || amt <= 0) return; if (x.lineCare) amt *= 1 + x.lineCare; if (x.side === 'A' && opts.curse) amt *= 1 - opts.curse; x.shield += amt; trig('shield', x); /* 2026-12-09 빛의 축복: 아군 보호막이면 무엇이든 셈(예전엔 빛 속성 평타만 세서 한 번도 안 쌓임) */ if (rec) log.push({ t: t, kind: 'shield', from: shSrc ? shSrc.uid : undefined, to: x.uid, amt: Math.round(amt) }); /* 2026-11-26: 방패 숫자 연출용 */ if (shSrc && shSrc.stats) shSrc.stats.shield += amt; holders(x.side, 'shieldRally').forEach(function (l) { if ((l.rallyN || 0) < (PP(l).max || 10)) { l.rallyN = (l.rallyN || 0) + 1; l.stkAtk = (l.stkAtk || 0) + l.pv; } }); }
    function trigFill(L, kind) { L.forEach(function (x) { if (x.alive && x.trig && x.trig.kind === kind) { x.energy = Math.min(x.enMax, x.energy + x.enMax / (x.trig.n || 1)); if (x.trig.now && x.energy >= x.enMax && !x.noUlt && !opts.statsOnly) { x.energy = 0; var pm1 = magic; ultimate(x); magic = pm1; } } }); } /* 2026-12-08 now: 공격을 기다리지 않고 바로 터짐(러시 버프가 평타 한 번을 잡아먹어 손해였음) */ /* 2026-12-08 발동 조건 */ function gainEnergy(x, n) { if (x.alive && !(x.trig && x.trig.kind !== 'start')) /* 2026-12-08 발동 조건 영웅은 조건으로만 에너지 */ x.energy = Math.min(x.enMax, x.energy + n * (x.enMul || 1)); } // enMul: 번개 수정
    function lifestealHeal(u, amt) { if (amt <= 0) return; heal(u, u, amt); holders(u.side, 'lifestealEnergy').forEach(function (d) { gainEnergy(d, d.pv); }); }
    // 쓰러짐 처리(모든 피해가 여기로): 버팀·환생·부활을 먼저 보고, 진짜 쓰러지면 처치·아군 쓰러짐 특성
    function die(dst, src) {
      var nun = holders(dst.side, 'endure').filter(function (x) { return x.winT > 0 || !x.pUsed; })[0];
      if (nun) { if (!(nun.winT > 0)) nun.pUsed = true; dst.hp = 1; return; }
      if (dst.endureOnce) { dst.endureOnce = false; dst.hp = 1; return; } // 종 효과 불굴
      if (on(dst, 'rebirth') && !dst.pUsed) { dst.pUsed = true; dst.hp = dst.maxHp * Math.min(1, PP(dst).hp || dst.pv); var rb = PP(dst), rpv = dst.pv; if (rb.blast) alive(foes(dst)).forEach(function (x) { if (dist(x, dst) <= (rb.r || 90)) hurt(dst, x, rb.teamAtk ? rb.blast : rb.blast * rpv); }); if (rb.teamAtk) alive(team(dst.side)).forEach(function (x) { x.stkAtk = (x.stkAtk || 0) + rpv; }); /* teamAtk: 아군 전체 공격력 +pv(이그나) */ /* blast: 되살아날 때 주변 피해(이그나), hp가 있으면 체력은 고정 */ alive(foes(dst)).forEach(function (x) { if (dist(x, dst) <= (PP(dst).r || 90)) addBurn(x, dst, 'rebirth', (EFX.fire || {}).dur || 4); }); return; }
      var sr = holders(dst.side, 'reviveAlly').filter(function (x) { return x !== dst && !x.pUsed; })[0];
      if (sr && !dst.h.mob) { sr.pUsed = true; dst.hp = dst.maxHp * sr.pv; if (rec) log.push({ t: t, kind: 'heal', from: sr.uid, to: dst.uid, amt: Math.round(dst.hp) }); return; }
      dst.hp = 0; dst.alive = false; if (rec) log.push({ t: t, kind: 'die', uid: dst.uid }); trigFill(alive(foes(dst)), 'kill'); trigFill(alive(team(dst.side)), 'allyDeath'); /* 2026-12-08 발동 조건 */
      if (src && magic && ultSrc === src && has(src, 'ultKillEnergy')) gainEnergy(src, src.pv); /* 2026-11-30 키츠: 궁극기로 쓰러뜨리면 에너지 */
      if (!dst.h.mob) alive(team(dst.side)).forEach(function (x) { var v = JP(x).allyDeathAtk; if (v) x.atk *= 1 + v; }); // 전사: 아군이 쓰러질 때마다 공격력
      if (!dst.h.mob && (dst.star || 1) <= 2) allSkills.forEach(function (sk) { if (sk.def.kind !== 'starStep' || sk.side !== dst.side) return; /* 디딤돌: ★1·★2가 쓰러지면 같은 열 별 최고 아군에게 에너지 */
        var L = alive(team(dst.side)).filter(function (x) { return x.line === dst.line; }); if (!L.length) return; gainEnergy(L.reduce(function (m, x) { return (x.star || 1) > (m.star || 1) ? x : m; }), sk.def.amount * sk.mul); sk.fired++; });
      if (dst.markT > 0) holders(dst.side === 'A' ? 'E' : 'A', 'markKillEnergy').forEach(function (hh) { gainEnergy(hh, hh.pas.v); }); /* 밤추적자: 표식 적이 쓰러지면 에너지 */
      if (src && src.side !== dst.side && src.pas && src.pas.kind === 'killAtkStack' && src.alive) src.kStk = Math.min(src.pas.max || 5, (src.kStk || 0) + 1); /* 처형자: 쓰러뜨릴 때마다 공격력 쌓기 */
      if (src && src.side !== dst.side) { if (EN.onKill) gainEnergy(src, EN.onKill);
        if (has(src, 'killRush')) src.timer = 0; if (has(src, 'killEnergy')) gainEnergy(src, src.pv); if (has(src, 'killStealth')) src.stealth = src.pv; if (has(src, 'killBurn')) src.nextBurn = true; }
      holders(dst.side === 'A' ? 'E' : 'A', 'deathEnergy').forEach(function (n) { gainEnergy(n, n.pv); }); holders(dst.side, 'deathEnergy').forEach(function (n) { if (PP(n).ally) gainEnergy(n, n.pv); }); [].concat(holders('A', 'deathEnergy'), holders('E', 'deathEnergy')).forEach(function (n) { var nv = n.pv; if (PP(n).team) alive(team(n.side)).forEach(function (x) { if (x !== n) gainEnergy(x, nv); }); }); /* team: 아군 전체에게도(모르티아) */
      if (src && src.side !== dst.side && has(src, 'killTeamAtk') && (src.ktaN || 0) < (PP(src).max || 5)) { src.ktaN = (src.ktaN || 0) + 1; var kv = src.pv; alive(team(src.side)).forEach(function (x) { x.stkAtk = (x.stkAtk || 0) + kv; }); } /* 레이븐: 쓰러뜨리면 아군 전체 공격력 */ /* ally: 아군이 쓰러져도(모르티아) */
      if (dst.burn) holders(dst.side === 'A' ? 'E' : 'A', 'burnBlast').forEach(function (f) { alive(team(dst.side)).forEach(function (x) { if (dist(x, dst) <= (PP(f).r || 90)) skillHurt(x, atkOf(f) * f.pv, f); }); });
      if (!dst.h.mob) holders(dst.side, 'martyr').forEach(function (m) { m.atk *= 1 + m.pv; var add = m.maxHp * m.pv; m.maxHp += add; m.hp += add; });
    }
    function guardOf(dst) { var g = holders(dst.side, 'guardShare').filter(function (x) { return x !== dst; })[0]; if (!g) return null;
      var lo = alive(team(dst.side)).reduce(function (m, x) { return x.hp / x.maxHp < m.hp / m.maxHp ? x : m; }); return lo === dst ? g : null; }

    // 진영 시너지: 같은 진영 3명 이상이면 공격 보너스
    if (SY.pick === 'on') [A, E].forEach(function (L) {
      var cnt = {}; L.forEach(function (u) { cnt[u.el] = (cnt[u.el] || 0) + 1; if (u.el2) cnt[u.el2] = (cnt[u.el2] || 0) + 1; });
      L.forEach(function (u) { var c = Math.max(cnt[u.el], u.el2 ? cnt[u.el2] : 0); if (c >= 5) u.atk *= 1 + SY.o.at5; else if (c >= 3) u.atk *= 1 + SY.o.at3; });
    });

    function elemMul(a, d) {
      var beats = data.elements.beats;
      if (beats[a.el] === d.el) return EL.adv;
      if (beats[d.el] === a.el && !(a.el === 'light' || a.el === 'dark')) return EL.dis;
      return 1;
    }
    function atkOf(u) { var a = u.atk; var stA = alive(team(u.side)).filter(function (x) { return x.pas && x.pas.kind === 'stealthTeamAtk' && x.stealth > 0; })[0]; /* holders()는 on()이 _k를 바꿔 PP를 흔들어서 직접 봄 */ if (stA) a *= 1 + stA.pv; /* 2026-11-30 셰이드: 숨은 동안 아군 전체 공격력 */ if (u.swampV) a *= 1 + u.swampV * (u.swampE ? Math.floor(t / u.swampE) : t); if (u.kStk) a *= 1 + u.pas.v * u.kStk; if (u.pas && u.pas.kind === 'rage' && u.hp / u.maxHp < 0.5) a *= 1 + u.pv; if (u.buffT > 0) a *= 1 + u.buffAmt; if (u.stkAtk) a *= 1 + u.stkAtk; if (u.drumT > 0) a *= 1 + (u.drumA || 0); else u.drumA = 0; /* 2026-11-28 전투 북(탬버) */
      if (u.pas && u.pas.kind === 'burnRally') a *= 1 + u.pv * alive(foes(u)).filter(function (x) { return x.burn; }).length; return a; }

    function nearGoblin(u, F) { return (F || alive(foes(u))).filter(function (x) { return x.h.mob === 'goblin' && dist(u, x) <= u.reach * 1.2; })[0] || null; }
    function F0hack(u, list) { var CW = B.crowd || {}, cpen = u.range === 'melee' ? (CW.pen || 0) : 0, mates = alive(team(u.side)).filter(function (y) { return y !== u && y.tgt; }); var sc = function (x) { return dist(u, x) + cpen * mates.filter(function (y) { return y.tgt === x && dist(y, x) <= y.reach + 8; }).length; }; return list.reduce(function (m, x) { return sc(x) < sc(m) ? x : m; }); } // 막혔을 때 다른 대상 고르기(아군이 덜 붙은 가까운 적)
    // 공격 대상 고르기
    function pickTarget(u, skip) { // skip(2026-11-28): 도발한 적에게 막혔을 때 그 적을 빼고, 도발도 무시하고 다시 고르기
      var F0 = alive(foes(u)).filter(function (x) { return x !== skip; }); if (!F0.length) return null; var F = F0.filter(function (x) { return !(x.stealth > 0); }); if (!F.length) F = F0; // 숨은 적은 못 노려요
      var tauntU = skip ? [] : F.filter(function (x) { return tauntsMe(x, u); }); if (tauntU.length) return tauntU[0];
      var gob = nearGoblin(u, F); if (gob) return gob; // 돈고블린이 사거리 근처에 있으면 먼저 노려요
      var JT = B.jobTarget && B.jobTarget[u.h.job]; if (JT === 'far') return F.reduce(function (m, x) { return dist(u, x) > dist(u, m) ? x : m; }); if (JT === 'lowHp') return F.reduce(function (m, x) { return x.hp + (x.shield || 0) < m.hp + (m.shield || 0) ? x : m; }); // 2026-11-26 직업별 대상: 궁수 가장 먼 적, 암살자 체력 가장 낮은 적
      if (TG === 'near') { var CW = B.crowd || {}, cpen = u.range === 'melee' ? (CW.pen || 0) : 0, mates = cpen ? alive(team(u.side)).filter(function (y) { return y !== u && y.tgt; }) : []; /* 2026-11-26: 근접은 아군이 이미 붙어 때리는 적을 덜 골라요(사용자: "다른캐릭터가 또 그대상을때릴때 사이를비집으면 … 계속 밀고 들어오려고만해") */
        var sc = function (x) { return dist(u, x) + (cpen ? cpen * mates.filter(function (y) { return y.tgt === x && dist(y, x) <= y.reach + 8; }).length : 0); };
        return F.reduce(function (m, x) { return sc(x) < sc(m) ? x : m; }); } // 실제로 가장 가까운 적 (앞에 선 유닛이 먼저 맞아요)
      if (TG === 'lowest') return F.reduce(function (m, x) { return x.hp / x.maxHp < m.hp / m.maxHp ? x : m; });
      if (TG === 'random') return F[Math.floor(rand() * F.length)];
      var front = F.filter(function (x) { return x.front; }), pool = front.length ? front : F;
      if (TG === 'lane') { // 마주 보는 자리(같은 칸 번호)가 살아 있으면 그쪽
        var same = pool.filter(function (x) { return B.arena.lines ? x.slot % 3 === u.slot % 3 : (x.slot === u.slot || (u.slot >= 2 && x.slot === u.slot - 2)); }); // 9칸: 같은 높이(가운데·아래·위)
        if (same.length) return same[0];
      }
      return pool.reduce(function (m, x) { return x.slot < m.slot ? x : m; });
    }

    var magic = false, burning = false; // 지금 피해가 스킬(궁극기·팀 스킬)에서 나왔는지: 로그 hit.mag로 화면이 평타와 색을 구분해요
    var inLink = false; // 영혼 사슬이 서로 끝없이 주고받지 않게
    function hurt(src, dst, mul) {
      var quiet = noFeed; noFeed = false; /* 2026-11-29 패시브 추가 피해는 맞은 쪽 에너지를 안 채움(사용자: "되돌리고 추가피해만") */
      if (!dst.alive || dst.stone > 0) return 0; // 돌이 된 동안은 피해 없음
      var basic = !magic && !burning;
      if (basic && src.blind > 0 && rand() < (src.blindAmt || 0)) return 0; // 실명: 평타가 빗나가요
      var crit = !burning && rand() < (src.crit || 0) + (src.pas && src.pas.kind === 'crit' ? src.pv : 0) + (dst.burn && has(src, 'burnCrit') ? src.pv : 0); /* burnCrit(2026-11-28 스파키): 화상 걸린 적에게 치명 확률 + */
      if (basic && has(src, 'dmgStack')) { mul *= 1 + src.pv * (src.dStk || 0); src.dStk = Math.min(PP(src).max || 5, (src.dStk || 0) + 1); } /* 2026-11-30 페드라: 평타마다 피해 쌓기 */ if (basic && src.nextHitMul) { mul *= src.nextHitMul; src.nextHitMul = 0; } /* allyUltPower(2026-11-28 탬버): 아군 궁극기 뒤 다음 평타 */

      if (src.forceCrit && !burning) { src.forceCrit = false; crit = true; } // 그림자: 첫 공격은 치명타
      if (crit) mul *= (data.crit && data.crit.mul) || 2; // 화상 틱은 치명타 없음
      if (basic && has(src, 'firstStrike') && !src.pUsed) { src.pUsed = true; mul *= src.pv; dst.stun = Math.max(dst.stun || 0, PP(src).stun || 0.5); }
      if (basic && src.charged && has(src, 'chargeHit')) { src.charged = false; mul *= src.pv; }
      if (has(src, 'vsSlow') && (dst.slow > 0 || dst.chill > 0)) mul *= 1 + src.pv;
      if (has(src, 'vsBurn') && dst.burn) mul *= 1 + src.pv;
      var vha = has(src, 'vsHighAtk') ? src : holders(src.side, 'teamVsHighAtk')[0]; if (vha && alive(foes(src)).every(function (x) { return atkOf(x) <= atkOf(dst); })) mul *= 1 + vha.pv; /* 2026-11-29 트레사: 공격력 가장 높은 적(teamVsHighAtk면 아군 전체) */
      if (has(src, 'executeScale')) mul *= 1 + src.pv * (1 - dst.hp / dst.maxHp); /* 아이리스: 적 체력이 낮을수록 */
      if (has(src, 'vsBack') && !dst.front) mul *= 1 + src.pv; /* 와이엇: 뒤쪽 적 */
      if (has(src, 'atkChill') && (dst.slow > 0 || dst.chill > 0)) mul *= 1 + src.pv; /* 네베: 평타가 둔화(PP.slow), 느린 적 피해 +pv */
      if (basic && src.hid && (has(src, 'stealthCrit') || has(src, 'ambush'))) { src.hid = false; crit = true; if (has(src, 'stealthCrit')) mul *= 1 + src.pv; } /* 더크·셰이드: 숨었다 나온 첫 평타 치명 */
      if (has(src, 'execute') && dst.hp / dst.maxHp < (PP(src).below || 0.3)) mul *= 1 + src.pv;
      if (has(src, 'farShot')) mul *= 1 + src.pv * Math.min(1, dist(src, dst) / 210);
      if (!burning && src.pact && has(src, 'bloodPact')) { src.pact = false; mul *= 1 + src.pv; }
      if (magic && ultSrc === src && src.ultStk) mul *= 1 + src.pv * src.ultStk; if (magic && ultSrc === src && has(src, 'ultAmp')) mul *= 1 + src.pv; /* 2026-11-30 타이라: 궁극기 피해 증가 (사용자: "타이라는 궁극기 강화쪽으로") */ if (magic && ultSrc === src && has(src, 'ultExecute')) mul *= 1 + src.pv * (1 - dst.hp / dst.maxHp); /* 2026-11-30 근거리 평타 패시브 → 궁극기 연계 (사용자: "근거리는 평타를 궁극기와 연계되는 스킬로 효과로 바꾸자") */ /* ultExecute: 궁극기 피해가 체력 낮은 적에게 커짐(젠) */ // 천둥새: 쌓인 만큼 궁극기가 세져요
      if (B.enrage && t > B.enrage.at) mul *= 1 + B.enrage.perSec * (t - B.enrage.at); // 광폭화: 오래 끌면 양쪽 피해가 점점 커져요
      var dfE = dst.def * (dst.defT > 0 ? 1 + (dst.defAmt || 0) : 1), dmg = (magic && ultSrc === src && ultHpB ? src.maxHp : atkOf(src)) * mul * (1 - dfE / (dfE + B.defK)) * elemMul(src, dst);
      if (dst.markT > 0) dmg *= 1 + (dst.markV || 0); // 표식: 받는 피해 증가
      if (dst.root > 0 && dst.rootV) dmg *= 1 + dst.rootV; /* 2026-11-30 아이비 패시브: 묶인 동안 받는 피해 증가 */
      if (dst.lineDR) dmg *= 1 - Math.min(0.8, dst.lineDR); // 열 유물: 받는 피해 감소
      if (dst.coralT > 0) dmg *= 1 - (dst.coralDR || 0); /* 2026-11-28 산호 갑옷(코라) */
      var sg = dst.shield > 0 && holders(dst.side, 'shieldGuard')[0]; if (sg) dmg *= 1 - Math.min(0.8, sg.pv); /* 2026-11-29 위력이 커도 80%까지 */
      if (dst.taunt > 0 && has(dst, 'tauntDR')) dmg *= 1 - Math.min(0.8, dst.pv); if (dst.shield > 0 && has(dst, 'shieldedDR')) dmg *= 1 - Math.min(0.8, dst.pv); var tdr = holders(dst.side, 'teamDR')[0]; if (tdr) dmg *= 1 - Math.min(0.8, tdr.pv); /* 애비·셸리·코라 */
      var gd = guardOf(dst); if (gd) { var share = dmg * gd.pv; dmg -= share; var ga = Math.min(gd.shield, share); gd.shield -= ga; gd.hp -= share - ga; gd.stats.taken += share; if (gd.hp <= 0) die(gd, src); }
      var hadSh = dst.shield > 0, absorbed = Math.min(dst.shield, dmg); dst.shield -= absorbed; dmg -= absorbed;
      dst.hp -= dmg; if (dst.hp > 0) alive(foes(dst)).forEach(function (x) { if (x.trig && x.trig.kind === 'lowHp' && dst.hp < dst.maxHp * (x.trig.v || 0.3) && !(dst.lowBy = dst.lowBy || {})[x.uid]) { dst.lowBy[x.uid] = true; x.energy = x.enMax; x.lowTgt = dst; } }); /* 2026-12-08 발동 조건 */ src.stats.dealt += dmg + absorbed; dst.stats.taken += dmg + absorbed;
      if (quiet) {} else if (dst.trig) { if (dst.trig.kind === 'struck' && basic) /* 2026-12-08 기본 공격만 셈(사용자: "맞는것도 기본 공격과 스킬 공격 구분") */ dst.energy = Math.min(dst.enMax, dst.energy + dst.enMax / dst.trig.n); } // 발동 타입: 피격 N회마다
      else if (JP(dst).hitFlat) { if (!burning && dmg + absorbed > 0) dst.energy = Math.min(dst.enMax, dst.energy + JP(dst).hitFlat * (dst.enMul || 1)); } /* 2026-11-30 기사: 맞을 때마다 고정 에너지(화상 틱 빼고) */
      else if (EN.onHitScale) dst.energy = Math.min(dst.enMax, dst.energy + (dmg / dst.maxHp) * EN.onHitScale * (JP(dst).hitEnergy || 1) * (dst.enMul || 1)); // 기사: 맞으면 차는 에너지 배
      if (rec) log.push({ t: t, kind: 'hit', from: src.uid, to: dst.uid, amt: Math.round(dmg + absorbed), crit: crit || undefined, mag: magic || undefined, burn: burning || undefined });
      if (dst.linkT > 0 && dst.linkTo && dst.linkTo.alive && dst.linkTo.linkT > 0 && !inLink && dmg + absorbed > 0) { inLink = true; var lk = dst.linkTo, la = (dmg + absorbed) * (dst.linkV || 0); lk.hp -= la; (dst.linkSrc || src).stats.dealt += la; lk.stats.taken += la; if (rec) log.push({ t: t, kind: 'skillHit', to: lk.uid, amt: Math.round(la), link: true }); if (lk.hp <= 0) die(lk, dst.linkSrc || src); (dst.linkX || []).forEach(function (lx) { if (lx.alive && lx.linkT > 0) { lx.hp -= la; (dst.linkSrc || src).stats.dealt += la; lx.stats.taken += la; if (rec) log.push({ t: t, kind: 'skillHit', to: lx.uid, amt: Math.round(la), link: true }); if (lx.hp <= 0) die(lx, dst.linkSrc || src); } }); /* 2026-11-30 3명 사슬 */ inLink = false; } /* 2026-11-28 영혼 사슬(헬가): 묶인 짝도 같이 받음 */
      if (dst.hp <= 0) die(dst, src);
      if (hadSh && dst.shield <= 0) holders(dst.side, 'shieldBreakHeal').forEach(function (h) { heal(h, dst, dst.maxHp * h.pv); }); /* 2026-11-28 코라 패시브: 아군 보호막이 깨지면 회복 */
      if (hadSh && dst.shield <= 0 && has(dst, 'shieldBreakStun')) alive(foes(dst)).forEach(function (x) { if (dist(x, dst) <= (PP(dst).r || 90)) x.stun = Math.max(x.stun || 0, dst.pv); });
      // 때린 쪽 특성
      if (src.alive && dmg > 0) { var ls = 0;
        if (on(src, 'lifesteal')) ls += dmg * src.pv;
        holders(src.side, 'teamLifesteal').forEach(function (d) { ls += dmg * d.pv; });
        if (has(src, 'lowLifesteal')) ls += dmg * src.pv * (src.hp / src.maxHp < (PP(src).below || 0.3) ? 1 : PP(src).always || 0); /* always: 체력이 높아도 이 비율만큼(타이라) */
        if (magic && ultSrc === src && has(src, 'ultDrain')) ls += dmg * src.pv;
        if (ls) lifestealHeal(src, ls); }
      if (magic && ultSrc === src && !burning && dst.alive) { if (has(src, 'ultStun')) dst.stun = Math.max(dst.stun || 0, src.pv); if (has(src, 'ultMark')) { dst.markT = Math.max(dst.markT || 0, PP(src).dur || 4); dst.markV = Math.max(dst.markV || 0, src.pv); } if (has(src, 'ultHitHaste')) src.uhN = (src.uhN || 0) + 1; if (has(src, 'ultSlow')) addChill(dst, PP(src).dur || 2, src); } /* ultSlow 녹스 */ /* 2026-11-30 근거리 평타 패시브 → 궁극기 연계 (사용자: "근거리는 평타를 궁극기와 연계되는 스킬로 효과로 바꾸자") */ /* ultStun 와이엇 · ultMark 섀도 · ultHitHaste 지프 */
      if (magic && ultSrc === src && !burning) { if (has(src, 'ultBurnAmp')) { dst.burnAmp = PP(src).dur || 4; dst.burnAmpV = src.pv; } if (has(src, 'ultBlind')) { dst.blind = PP(src).dur || 2; dst.blindAmt = src.pv; } }
      if (crit && basic && has(src, 'critFollow') && !src.inFollow && dst.alive) { src.inFollow = true; hurt(src, dst, src.pv); src.inFollow = false; }
      // 맞은 쪽 특성
      if (dmg + absorbed > 0 && dst.alive) {
        if (has(dst, 'hitHeal')) heal(dst, dst, dst.maxHp * dst.pv);
        if (has(dst, 'hitSlow') && src.alive) addChill(src, PP(dst).dur || 1, dst);
        if (has(dst, 'tauntDrain') && dst.taunt > 0 && src.alive) { var st = Math.min(src.energy, dst.pv); src.energy -= st; gainEnergy(dst, st); }
        if (has(dst, 'hitShield')) { dst.hitC = (dst.hitC || 0) + 1; if (dst.hitC % (PP(dst).n || 10) === 0) { var hsv = dst.pv; (PP(dst).team ? alive(team(dst.side)) : [dst]).forEach(function (x) { addShield(x, x.maxHp * hsv); }); } } /* team: 아군 전체(버클리) */
        if (has(dst, 'hitHealAlly')) { var hhv = dst.pv, lo2 = alive(team(dst.side)).reduce(function (m, x) { return x.hp / x.maxHp < m.hp / m.maxHp ? x : m; }); heal(dst, lo2, lo2.maxHp * hhv); } /* 모스 */
        if (has(dst, 'hitNova')) { dst.hitC = (dst.hitC || 0) + 1; if (dst.hitC % (PP(dst).n || 8) === 0) { var pm = magic; magic = true; alive(foes(dst)).forEach(function (x) { if (dist(x, dst) <= (PP(dst).r || 90)) hurt(dst, x, dst.pv); }); magic = pm; } }
        if (has(dst, 'petrify') && !(dst.petCd > 0) && !dst.pUsed && dst.hp / dst.maxHp < 0.5) { if (PP(dst).cd) dst.petCd = PP(dst).cd; else dst.pUsed = true; dst.stone = PP(dst).dur || 3; dst.stoneHeal = dst.pv0; if (PP(dst).taunt) tauntOn(dst, dst.stone); /* taunt: 돌이 되면 적을 끌어모음(스톤) */ } /* cd: 여러 번(스톤) */ }
      if (dst.lineTh && src.alive && dmg + absorbed > 0) { var rl = (dmg + absorbed) * dst.lineTh; src.hp -= rl; dst.stats.dealt += rl; src.stats.taken += rl; if (rec) log.push({ t: t, kind: 'skillHit', to: src.uid, amt: Math.round(rl), thorns: true }); if (src.hp <= 0) die(src, dst); } // 열 유물: 맞으면 되돌리기
      if (dst.coralT > 0 && src.alive && dmg + absorbed > 0 && !burning) { var cr2 = (dmg + absorbed) * (dst.coralTh || 0); src.hp -= cr2; dst.stats.dealt += cr2; src.stats.taken += cr2; if (rec) log.push({ t: t, kind: 'skillHit', to: src.uid, amt: Math.round(cr2), thorns: true }); if (src.hp <= 0) die(src, dst); } /* 산호 갑옷 반사 */
      if (src.alive && on(dst, 'thorns') && (src.range === 'melee' || PP(dst).all) && src.alive && dmg + absorbed > 0) { var rf = (dmg + absorbed) * dst.pv; src.hp -= rf; dst.stats.dealt += rf; src.stats.taken += rf;
        if (rec) log.push({ t: t, kind: 'skillHit', to: src.uid, amt: Math.round(rf), thorns: true });
        if (src.hp <= 0) die(src, dst); }
      if (ultSrc === src && ultEl && !burning) { ultHit = true; elemHit(src, dst, dmg, ultEl); }
      if (ultSrc === src && src.relBurn && !burning) { relHit = true; addBurn(dst, src, 'rb', 1 / ((EFX.fire || {}).decay || 0.1), false, src.relBurn.mul); } /* 2026-12-04 화상 유물(lineBurn): 궁극기에 맞은 적에게 속성 화상과 같은 화상 (사용자: "기본적으로는 스킬에만" · "같은걸쓰고") */
      return dmg;
    }
    var noFeed = false; function extraHit(u, x) { noFeed = true; hurt(u, x, u.pv); }
    function heal(src, dst, amt) {
      if (!dst.alive) return; if (dst.linkT > 0 && dst.linkNoHeal) return; /* 2026-11-28 헬가 패시브 */ if (dst.lineCare) amt *= 1 + dst.lineCare;
      if (HD.pick === 'on') amt *= Math.max(HD.o.minMul, 1 - (t / B.timeLimit) * (1 - HD.o.minMul));
      if (dst.side === 'A' && opts.curse) amt *= 1 - opts.curse; // 종 효과 저주
      var real = Math.min(amt, dst.maxHp - dst.hp); dst.hp += real; src.stats.healed += real; if (real > 0 && src.side === dst.side) trig('shield', dst); /* 2026-12-09 빛의 축복: 회복도 셈(블룸·치유의 비와 맞물리게) */
      if (has(src, 'overhealShield') && amt > real) addShield(dst, (amt - real) * src.pv);
      if (has(src, 'healHaste') && real > 0 && !(dst.haste > 0 && dst.hasteAmt > src.pv)) { dst.haste = PP(src).dur || 2; dst.hasteAmt = src.pv; }
      if (rec) log.push({ t: t, kind: 'heal', from: src.uid, to: dst.uid, amt: Math.round(real) });
    }

    // 속성 효과는 스킬(궁극기)에 붙어요: 스킬이 맞힌 적마다 생기고, 아무도 안 맞히는 스킬이면 가장 가까운 적(불·얼음·어둠) 또는 자기 편(숲·빛)에 한 번 생겨요
    var ultSrc = null, ultEl = null, ultHit = false, relHit = false, ultHpB = false; /* 2026-12-08 ultHpB: 궁극기 피해가 최대 체력 기반(base 'hp', 사용자: "때에 따라 체력이나 공속 그런거 기반으로도") */
    function ultimate(u, ult0, k0, el, kr0) { var ps = ultSrc, pe = ultEl, ph = ultHit, pr = relHit, pb = ultHpB; relHit = false; ultSrc = u; ultHpB = (ult0 || u.h.ult || {}).base === 'hp'; ultEl = (B.elemOnUlt === false || (ult0 || u.h.ult || {}).noElem) ? null : el || u.el; /* 2026-12-04 elemOnUlt false: 궁극기에 속성 효과가 저절로 안 붙음, 화상·냉기 등은 스킬에 적힌 것만 (사용자: "꼬리표를 붙이면 냉기가 무조건 있어야돼" · "현재 기점으로 커밋하고 이기점으로 때는걸로". 되돌리기: git 태그 꼬리표-떼기-전) */ /* 2026-11-28 noElem: 궁극기 피해에 속성 효과 없음(탬버, 사용자: "속성 기절 빼기") */ ultHit = false;
      ultimate0(u, ult0, k0, kr0);
      if (ultEl && !ultHit && u.alive) { var e0 = ultEl; if (e0 === 'forest' || e0 === 'light') elemHit(u, null, atkOf(u), e0); else { var nt = pickTarget(u); if (nt) elemHit(u, nt, atkOf(u), e0); } }
      if (!relHit && u.alive && u.relBurn) { var rbT = pickTarget(u); if (rbT) addBurn(rbT, u, 'rb', u.relBurn.dur, false, u.relBurn.mul); } /* 아무도 안 맞히는 궁극기면 속성 화상처럼 가까운 적에게 한 번 */
      ultSrc = ps; ultEl = pe; ultHit = ph; relHit = pr; ultHpB = pb; }
    function tauntOn(u, dur, r) { var n = B.tauntN ? B.tauntN[(u.h.grade || 1) - 1] || 0 : 0; u.taunt = Math.max(u.taunt || 0, dur || 0); r = r || B.tauntR; var near = alive(foes(u)).filter(function (x) { return !r || dist(x, u) <= r; }).sort(function (a, b) { return dist(a, u) - dist(b, u); }); u.tauntSet = n ? near.slice(0, n) : near; /* 2026-11-30 도발은 칸 기준: 주변 r(기본 battle.tauntR) 안의 적 중 가까운 n명(등급별, 0 = 그 안의 전부). 안에 없으면 안 걸림 (사용자: "일단 칸 기준으로 해 … 범위없으면안걸림") */
      var got = (u.tauntSet || alive(foes(u))).filter(function (x) { return !x.h.mob; }); if (B.tauntInstant) { got.forEach(function (x) { x.tgt = u; x.stuckT = 0; x.lastD = null; x.tbT = 0; }); u.tauntSet = []; } return got; } /* 2026-11-30 즉시 도발: 쓰는 순간 대상만 기사로 바꾸고 그 뒤는 평소 규칙(막히면 다른 적). u.taunt는 "도발 뒤 몇 초" 창(애비 에너지 빼앗기)으로만 남음 (사용자: "도발은 즉시야") */ /* 2026-11-28 도발은 가까운 적 n명만(등급별 battle.tauntN, 0 = 전부. 사용자: "223") */
    function tauntHold(x) { return !B.tauntInstant && x.taunt > 0; } /* 2026-11-30 즉시 도발이면 도발 중이라고 대상을 붙잡지 않음 */
    function tauntsMe(x, u) { return !B.tauntInstant && x.taunt > 0 && (!x.tauntSet || x.tauntSet.indexOf(u) >= 0); }
    function ultimate0(u, ult0, k0, kr0) {
      magic = true; var U0 = ult0 || u.h.ult, k = k0 || u.uk || 1, kr = kr0 || k0 || u.ukLv || 1, U = {}; for (var q in U0) U[q] = U0[q]; /* 2026-11-28 위력(k: 레벨 × 직업 × 영웅)은 본 효과의 양(피해·회복·보호막)에만, 덤 효과(확률·비율·감소·나눠 받기)는 레벨(kr)만 (사용자: "피해에만 곱하기") */
      if (U.mul) U.mul *= k; if (U.shieldPct) U.shieldPct *= k; if (U.tick) U.tick *= k; if (U.blast) U.blast *= k; if (U.thorns) U.thorns *= k; if (U.hitMul) U.hitMul *= k; if (U.nearMul) U.nearMul *= k; if (U.tauntMul) U.tauntMul *= k; if (U.healPct) U.healPct *= k; if (U.defPct) U.defPct *= k; if (U.aoeMul) U.aoeMul *= k; if (U.follow) U.follow *= k; if (U.amount) U.amount *= U.kind === 'seeds' ? k : kr; if (U.dr) U.dr = Math.min(0.8, U.dr * kr); if (U.share) U.share = Math.min(1, U.share * kr); // 궁극기 레벨만큼 세져요
      var F = alive(foes(u)), T = alive(team(u.side)); if (U.targets) F = F.sort(function (a, b) { return dist(u, a) - dist(u, b); }).slice(0, U.targets); /* 2026-12-07 대상 수: 가까운 적부터 N명(칸델라, 사용자: "3명으로 시작", "가까운 적부터") */ u.stats.ults++; var cnt0 = !(u.trig && /^(enemyUlt|allyUlt|hitBurn)$/.test(u.trig.kind)); /* 2026-12-08 적·아군 궁극기 조건: 같은 조건형(멜로디·안셀름)과 키츠 덤 베기만 빼고 다 셈(UI 짚음: 13명끼리면 안 터짐) */ if (cnt0) trigFill(alive(foes(u)), 'enemyUlt'); if (cnt0) trigFill(alive(team(u.side)).filter(function (x) { return x !== u; }), 'allyUlt'); /* 2026-12-08 발동 조건 */ if (JP(u).ultEnergy && !u.trig) /* 2026-12-08 발동 조건 궁극기(멜로디·블룸)도 서포터 에너지 없음: 아군 궁극기마다 터져서 에너지가 무한히 돎 */ T.forEach(/* 2026-11-28 전투 시작형 궁극기는 서포터 직업 에너지 없음(피프·클라렌, 사용자: A) */function (x) { if (x !== u) gainEnergy(x, JP(u).ultEnergy); }); // 서포터: 궁극기를 쓰면 다른 아군 에너지
      // shortcut: 초월 추가 스킬의 창도 같은 u.win을 써서 기본 스킬 창을 덮어써요, 둘 다 창이 있는 조합이 많아지면 창을 여러 개로 나눠요
      if (U0.win) { u.win = U0.win; u.winT = U0.win.t || 0.5; u.pv = (U0.win.v || 0) * kr; u.pvWin = true; if (U0.win.every) u.evT = 0; if (U0.win.kind === 'comboN') u.atkC2 = 0; if (U0.win.kind === 'hasteStack') u.dStk = 0; } /* 2026-11-29 버그: 궁극기를 쓸 때마다 패시브의 몇 초마다 타이머·평타 횟수·쌓인 공속이 0으로 돌아가던 것 — 창이 같은 종류일 때만 */
      if (rec) log.push({ t: t, kind: 'ult', uid: u.uid, ult: U.kind });
      switch (U.kind) {
        case 'taunt': var tGot = tauntOn(u, U.dur, U.r); if (U.tauntMul) tGot.forEach(function (x) { hurt(u, x, U.tauntMul); }); /* 2026-11-30 tauntMul: 도발한 적에게만 바로 피해(로즈, 사용자: "3명에게만") */ if (U.shieldPct) addShield(u, u.maxHp * U.shieldPct); if (U.nearMul) F.forEach(function (x) { if (dist(x, u) <= (U.nearR || 100)) hurt(u, x, U.nearMul); }); /* 2026-11-30 nearMul: 도발하며 주변 적에게 바로 피해(로즈) */ break;
        case 'teamShield': (U.n ? T.slice().sort(function (a, b) { return dist(a, u) - dist(b, u); }).slice(0, U.n) : T).forEach(function (x) { /* 2026-12-08 n: 가까운 아군 n명(안셀름) */ addShield(x, U.shieldPct ? x.maxHp * U.shieldPct : (U.base === 'hp' ? u.maxHp : atkOf(u)) * U.mul); }); /* 2026-12-08 base hp: 시전자 최대 체력 기반(안셀름) */ /* 2026-11-28 shieldPct: 각 아군 최대 체력 비율(테티스) */ if (U.rally) u.stkAtk = (u.stkAtk || 0) + U.rally * T.length; break;
        case 'strike': { var tg = pickTarget(u); if (tg) { if (U.crit) u.forceCrit = true; hurt(u, tg, U.mul); for (var hi = 1; hi < (U.hits || 1) && tg.alive; hi++) hurt(u, tg, U.mul); /* 2026-11-26 hits: 같은 적을 여러 번(연타 연출) */ if (U.follow && tg.alive) hurt(u, tg, U.follow); if (U.burn && tg.alive) addBurn(tg, u, 'ult', U.burn); /* 2026-12-04 burn: 맞은 적에게 화상(초, 속성 화상 세기) */ if (U.tgN > 1) alive(foes(u)).filter(function (x) { return x !== tg; }).sort(function (a, b) { return dist(a, tg) - dist(b, tg); }).slice(0, U.tgN - 1).forEach(function (x) { if (U.crit) u.forceCrit = true; hurt(u, x, U.mul); if (U.burn && x.alive) addBurn(x, u, 'ult', U.burn); }); /* 2026-12-07 tgN: 옆 적도 같은 베기(키츠 칸) */ if (U.root && tg.alive) { tg.root = U.root; if (has(u, 'rootVuln')) tg.rootV = u.pv; if (has(u, 'ultRootNear')) alive(foes(u)).forEach(function (x) { if (x !== tg && dist(x, tg) <= (PP(u).r || 80)) x.root = Math.max(x.root || 0, u.pv); }); } if (U.disarm && tg.alive) { tg.disarm = Math.max(tg.disarm || 0, U.disarm); if (has(u, 'ultDisarmNear')) alive(foes(u)).forEach(function (x) { if (x !== tg && dist(x, tg) <= (PP(u).r || 80)) x.disarm = Math.max(x.disarm || 0, u.pv); }); } } /* disarm: 맞은 적이 몇 초 동안 공격 못 함, ultDisarmNear: 주변 적도 */ /* ultRootNear: 묶을 때 주변 적도 pv초 묶기(아이비) */ /* rootVuln: 묶인 적이 받는 피해 증가(아이비) */ if (U.boost || U.boostBurn) { u.boostN = U.boostN || 3; u.boostV = U.boost || 0; u.boostBurn = U.boostBurn || 0; } break; } /* 2026-12-04 boostBurn: 다음 평타 n번이 화상(블레이크) */
        case 'multi': { var mm = U.mul; if (U.useStk) { u.useC = (u.useC || 0) + 1; mm *= 1 + U.useStk * Math.min(U.useMax || 5, u.useC - 1); } /* 2026-12-08 팽: 쓸 때마다 */ if (U.scale === 'missing') mm *= 1 + ((U.scaleMax || 2) - 1) * (1 - u.hp / u.maxHp); /* 2026-12-07 scaleMax: 최대 배율 칸(팽) */ if (U.scale === 'low' && u.hp / u.maxHp < 0.3) mm *= 2;
          for (var i = 0; i < U.hits; i++) { var tg2 = pickTarget(u); if (tg2) { hurt(u, tg2, mm * (U.biteStk ? 1 + U.biteStk * Math.min(U.biteMax || 20, (u.biteC = (u.biteC || 0) + 1) - 1) : 1)); if (U.biteSpd && (u.biteC = (u.biteC || 0) + 1) <= (U.biteMax || 20)) u.stkSpd = (u.stkSpd || 0) + U.biteSpd * k; /* 2026-12-08 녹스: 물 때마다 공속 쌓기 */ /* 2026-12-08 녹스: 물 때마다 */ if (U.chill && tg2.alive) addChill(tg2, U.chill, u); /* 2026-12-04 chill: 벨 때마다 냉기 초(마리나) */ if (has(u, 'ultCleave')) alive(foes(u)).filter(function (x) { return x !== tg2 && dist(x, tg2) <= (PP(u).r || 90); }).forEach(function (x) { noFeed = true; hurt(u, x, mm * u.pv); }); } } break; } /* 2026-11-30 마리나: 궁극기로 벨 때마다 주변 적에게도(추가 타격은 에너지 안 줌) */
        case 'zigzag': F.slice().sort(function () { return rand() - 0.5; }).slice(0, U.hits).forEach(function (x) { hurt(u, x, U.mul); }); break;
        case 'blink': var bx0 = u.x, by0 = u.y, bf0 = u.face; for (var bc = 0, bHit = []; bc < (U.chain || 1); bc++) { var BF = alive(foes(u)).filter(function (x) { return bHit.indexOf(x) < 0; }); if (!BF.length) break; /* 2026-12-09 이어 벨 때 벤 적은 빼요(살아 있으면 같은 적을 또 고르던 것) */ var bt0 = bc === 0 && U.toLow && u.lowTgt && u.lowTgt.alive ? u.lowTgt : BF.reduce(function (m, x) { return x.hp / x.maxHp < m.hp / m.maxHp ? x : m; }); /* 2026-12-08 레이븐: 처음 약해진 적 */
          bHit.push(bt0); u.x = bt0.x + u.face * 30; u.y = bt0.y; u.face = -u.face; for (var bh = 0; bh < (U.hits || 1) && bt0.alive; bh++) hurt(u, bt0, U.mul * (bc > 0 && has(u, 'chainFree') ? u.pv : 1) * (U.bonus && bt0.burn ? 1 + U.bonus : 1)); /* 2026-12-08 hits: 같은 적을 여러 번 벰(레이븐) */ if (bt0.alive && !has(u, 'chainFree')) break; } /* 2026-11-30 레이븐: 못 쓰러뜨려도 이어 벰, 이어 벤 공격은 피해 pv */ if (U.back) { u.x = bx0; u.y = by0; u.face = bf0; } break; // 등 뒤로 순간이동해 베고, 쓰러뜨리면 다음 적으로. back이면 제자리로 돌아와요
        case 'mark': F.slice().sort(function (a, b) { return atkOf(b) - atkOf(a); }).slice(0, U.n || 1).forEach(function (mk) { hurt(u, mk, U.mul); if (mk.alive) { if (U.amount) { mk.markT = U.dur; mk.markV = U.amount; } if (U.chill) addChill(mk, U.chill, u); } /* 2026-12-08 헬가: 냉기 */ }); break; /* 2026-11-28 n: 공격력 높은 적 n명(트레사) */
        case 'barrage': (u.brgL = u.brgL || []).push({ left: U.hits, every: U.every || 0.4, t: 0, mul: U.mul, el: ultEl }); break; /* 2026-11-28 연발 여러 개를 함께(초월로 연발 둘이 붙으면 하나가 덮이던 것) */ // 여러 번 공격: 0.4초마다 1번씩 (첫 발은 바로)
        case 'shieldOne': { var na = T.filter(function (x) { return x !== u; }).sort(function (a, b) { return dist(a, u) - dist(b, u); })[0] || u; addShield(na, na.maxHp * U.shieldPct); break; }
        case 'selfShield': addShield(u, u.maxHp * U.shieldPct); break;
        case 'selfHeal': heal(u, u, u.maxHp * U.healPct); break; /* 2026-11-30 버클리: 자기 회복 */
        case 'defUp': u.defT = U.dur; u.defAmt = U.defPct; break;
        case 'teamDefUp': T.forEach(function (x) { x.defT = U.dur; x.defAmt = U.defPct; }); break; /* 2026-11-30 매디: 아군 전체 방어력 +% (사용자: "아군 전체로") */
        case 'healPctAll': T.forEach(function (x) { heal(u, x, x.maxHp * U.healPct); }); break; /* 2026-11-30 버클리: 아군 전체 최대 체력 % 회복 */ /* 2026-11-30 매디: 몇 초 동안 자기 방어력 +% */
        case 'revive1': { var d1 = team(u.side).filter(function (x) { return !x.alive && !x.escaped && !x.h.mob; })[0]; if (d1) reviveU(u, d1, U.pct); else T.forEach(function (x) { addShield(x, atkOf(u) * (U.mul || 1)); }); break; }
        case 'reviveAll': { var ds = team(u.side).filter(function (x) { return !x.alive && !x.escaped && !x.h.mob; }); if (ds.length) ds.forEach(function (x) { reviveU(u, x, U.pct); }); else T.forEach(function (x) { heal(u, x, atkOf(u) * (U.mul || 1.5)); }); break; }
        case 'stone': u.stone = U.dur; tauntOn(u, U.dur); u.stoneHeal = U.heal * k; break; // 돌이 풀릴 때 u.pv만큼 회복
        case 'chillEnergy': { var nC = F.filter(function (x) { return x.alive && x.chill > 0; }).length; T.forEach(function (x) { if (x !== u && x.alive) gainEnergy(x, U.per * nC); }); break; } /* 2026-12-04 테티스: 냉기 걸린 적 1명마다 다른 아군 에너지(궁극기 순환) */
        case 'tide': T.forEach(function (x) { x.tideT = U.dur; x.tideV = U.amount; }); break; /* 2026-11-28 해일(테티스): 칠 때 에너지 더 */
        case 'rallyAtk': (U.self ? [u] : T).forEach(function (x) { var cn = U.keep ? 'keepN' : 'rlyN'; if ((x[cn] || 0) < (U.max || 5)) { x[cn] = (x[cn] || 0) + 1; if (U.atkUp) x.stkAtk = (x.stkAtk || 0) + U.atkUp * k; if (U.keep && U.atkUp) x.keepAtk = (x.keepAtk || 0) + U.atkUp * k; if (U.spdUp) x.stkSpd = (x.stkSpd || 0) + U.spdUp * k; } }); break; /* 2026-12-08 self: 자신만(러시), spdUp: 공속 쌓기(멜로디) */ /* 2026-12-08 멜로디: 아군 공격력 쌓기(위력 k를 받음) */ case 'buff': break; // 스킬 창만 켜요
        case 'selfHaste': u.haste = U.dur; u.hasteAmt = U.amount; break;
        case 'chillAll': F.forEach(function (x) { addChill(x, U.dur, u); }); break;
        case 'nova': F.forEach(function (x) { if (dist(x, u) <= (U.r || 100)) { hurt(u, x, U.mul); if (U.stun) x.stun = Math.max(x.stun || 0, U.stun); /* 2026-12-04 stun 없으면 기절 없음(힐다 효과 하나로). 예전엔 없으면 1초 */ if (U.burn && x.alive) addBurn(x, u, 'ult', U.burn); if (U.chill && x.alive) addChill(x, U.chill, u); /* 2026-12-08 록시 냉기 */ } }); break; /* 2026-12-04 burn: 맞은 적 화상(힐다) */
        case 'dash': if (F.length) { var CPl = U.bonus ? F.filter(function (x) { return x.chill > 0; }) : [], far = (CPl.length ? CPl : F).reduce(function (m, x) { return dist(u, x) > dist(u, m) ? x : m; }), farC = far.chill > 0; /* 2026-12-08 러시: 냉기 걸린 적 먼저 */ var dx0 = u.x, dy0 = u.y, dfar = dist(u, far); u.x = far.x - u.face * 40; u.y = far.y; if (rec) log.push({ t: t, kind: 'dash', uid: u.uid, to: far.uid, fx: dx0, fy: dy0 }); /* 2026-11-27 화면 돌진 연출용: 떠난 자리 fx·fy */ hurt(u, far, U.mul * (farC && U.bonus ? 1 + U.bonus : 1) * (has(u, 'dashFar') ? 1 + u.pv * Math.min(1, dfar / 210) : 1)); /* 2026-11-30 러시: 멀수록 피해 */ if (U.stun && far.alive) far.stun = Math.max(far.stun || 0, U.stun); if (U.tgN > 1) F.filter(function (x) { return x !== far && x.alive; }).sort(function (a, b) { return dist(a, far) - dist(b, far); }).slice(0, U.tgN - 1).forEach(function (x) { hurt(u, x, U.mul); if (U.stun && x.alive) x.stun = Math.max(x.stun || 0, U.stun); }); /* 2026-12-07 tgN: 내려선 곳 옆 적도(러시 칸) */ } break;
        case 'bombard': if (F.length) { var rr = U.r || 90, ctr = F.reduce(function (m, x) { var c1 = F.filter(function (y) { return dist(x, y) <= rr; }).length, c0 = F.filter(function (y) { return dist(m, y) <= rr; }).length; return c1 > c0 ? x : m; });
          var bN = F.filter(function (x) { return dist(x, ctr) <= rr; }).length; F.forEach(function (x) { if (dist(x, ctr) <= rr) { hurt(u, x, U.mul * (has(u, 'bombCount') ? 1 + u.pv * bN : 1)); if (U.burn && x.alive) addBurn(x, u, 'ult', U.burn); } }); } break; /* 2026-12-04 burn: 맞은 적 화상(캐넌) */ /* 2026-11-30 캐넌: 맞은 적 1명마다 피해 + */
        case 'pierce': { for (var pk = 0; pk < (U.hits || 1); pk++) { var pt = pickTarget(u); if (pt) alive(foes(u)).forEach(function (x) { if (x === pt || Math.abs(x.y - pt.y) < 35) { hurt(u, x, U.mul * (U.bonus && x.chill > 0 ? 1 + U.bonus : 1)); /* 2026-12-08 로빈 */ if (U.stun && x.alive) x.stun = Math.max(x.stun || 0, U.stun); } }); } break; } /* 2026-12-07 hits: 꿰뚫는 화살 발 수, stun: 맞은 적 기절(로빈 칸) */
        case 'backstab': { if (U.crit) u.forceCrit = true; if (U.deadBonus) U.mul *= 1 + U.deadBonus * team(u.side).filter(function (x) { return !x.alive && !x.escaped; }).length; var back = TG === 'near' ? F.slice().sort(function (a, b) { return dist(u, b) - dist(u, a); }).slice(0, Math.max(1, F.length - 2)) : F.filter(function (x) { return !x.front; }), pool = back.length ? back : F; // 가까운 2명을 뺀 뒤쪽
          if (pool.length) { var bsT = pool.reduce(function (m, x) { return x.hp < m.hp ? x : m; }); hurt(u, bsT, U.mul); for (var bx = 0; bx < (U.next || 0) && !bsT.alive; bx++) { var BL = alive(foes(u)); if (!BL.length) break; bsT = BL.reduce(function (m, x) { return x.hp < m.hp ? x : m; }); if (U.crit) u.forceCrit = true; hurt(u, bsT, U.mul); } } /* 2026-11-28 next: 쓰러뜨리면 다음 적에게 이어서 */ if (U.stealth) u.stealth = U.stealth; break; }
        case 'snipe': if (F.length) { var sn = U.far ? F.reduce(function (m, x) { return dist(u, x) > dist(u, m) ? x : m; }) : F.reduce(function (m, x) { return x.hp / x.maxHp < m.hp / m.maxHp ? x : m; });
          hurt(u, sn, U.mul); if (U.burn && sn.alive) addBurn(sn, u, 'ult', U.burn); for (var sx = 0; sx < (U.next || 0) && !sn.alive; sx++) { var SF = alive(foes(u)); if (!SF.length) break; sn = U.far ? SF.reduce(function (m, x) { return dist(u, x) > dist(u, m) ? x : m; }) : SF.reduce(function (m, x) { return x.hp / x.maxHp < m.hp / m.maxHp ? x : m; }); hurt(u, sn, U.mul); if (U.burn && sn.alive) addBurn(sn, u, 'ult', U.burn); } } break; /* 2026-11-28 next: 쓰러뜨리면 다음 적에게 이어서(마무리 공격 남는 피해 문제) */
        case 'aoe': F.forEach(function (x) { hurt(u, x, U.mul); if (U.slow) addChill(x, U.slowDur, u); if (U.burnMore && x.alive && x.burn) addBurn(x, u, 'ult', U.burnMore); if (U.burnMul && x.alive && x.burn) x.burn.v *= U.burnMul; }); break; /* 2026-12-04 burnMore: 화상 걸린 적에게 화상 더(블레이즈) · burnMul: 화상 수치 ×(볼란) */
        case 'chain': for (var j = 0; j < U.hits; j++) { var L = alive(foes(u)); if (L.length) { var cT = L[Math.floor(rand() * L.length)]; hurt(u, cT, U.mul); if (U.burn && cT.alive) addBurn(cT, u, 'ult', U.burn); } } break; /* 2026-12-08 토라: 맞은 적 화상 */
        case 'healAll': (U.n ? T.slice().sort(function (a, b) { return a.hp / a.maxHp - b.hp / b.maxHp; }).slice(0, U.n) : T).forEach(function (x) { heal(u, x, (U.base === 'hp' ? u.maxHp : atkOf(u)) * U.mul); }); break; /* 2026-12-08 n: 체력 낮은 아군 n명, base hp: 시전자 최대 체력 기반(블룸) */
        case 'haste': T.forEach(function (x) { x.haste = U.dur; x.hasteAmt = U.amount; }); break;
        case 'coral': T.forEach(function (x) { x.coralT = U.dur; x.coralDR = U.dr; x.coralTh = U.thorns; if (U.shieldPct) addShield(x, x.maxHp * U.shieldPct); }); break; // 2026-11-28 산호 갑옷(코라)
        case 'seeds': T.slice().sort(function (a, b) { return a.hp / a.maxHp - b.hp / b.maxHp; }).slice(0, U.n || 3).forEach(function (x) { x.seed = { t: U.dur, heal: U.amount, src: u, noEarly: !!U.noEarly, hpB: U.base === "hp" }; /* 2026-12-08 hpB: 시전자 최대 체력 기반(블룸) */ }); break; // 2026-11-28 새싹 씨앗(블룸)
        case 'link': { var la0 = pickTarget(u); if (la0) { hurt(u, la0, U.mul); var lb0 = alive(foes(u)).filter(function (x) { return x !== la0; }).sort(function (a, b) { return dist(a, la0) - dist(b, la0); })[0]; if (U.both && lb0) hurt(u, lb0, U.mul); var lc0 = (has(u, 'linkThree') || (U.tgN || 2) >= 3) && lb0 ? /* 2026-12-07 tgN 3: 칸으로 3명(헬가) */ alive(foes(u)).filter(function (x) { return x !== la0 && x !== lb0; }).sort(function (a, b) { return dist(a, la0) - dist(b, la0); })[0] : null; if (lc0) { hurt(u, lc0, U.mul); if (la0.alive && lb0.alive && lc0.alive) { [la0, lb0, lc0].forEach(function (x, i, G) { x.linkTo = G[(i + 1) % 3]; x.linkX = [G[(i + 2) % 3]]; x.linkT = U.dur; x.linkV = U.share * u.pv; /* 3명이면 나눠 받는 피해 = 사슬 값 × pv */ x.linkSrc = u; x.linkNoHeal = has(u, 'linkNoHeal'); }); if (rec) { log.push({ t: t, kind: 'link', a: la0.uid, b: lb0.uid, dur: U.dur, uid: u.uid }); log.push({ t: t, kind: 'link', a: lb0.uid, b: lc0.uid, dur: U.dur, uid: u.uid }); } } } /* 2026-11-30 헬가 패시브: 3명 묶기 + 나눠 받는 피해 + */ else if (la0.alive && lb0 && lb0.alive) { [[la0, lb0], [lb0, la0]].forEach(function (p) { p[0].linkTo = p[1]; p[0].linkX = null; p[0].linkT = U.dur; p[0].linkV = U.share; p[0].linkSrc = u; p[0].linkNoHeal = has(u, 'linkNoHeal'); }); if (rec) log.push({ t: t, kind: 'link', a: la0.uid, b: lb0.uid, dur: U.dur, uid: u.uid }); } } break; } // 2026-11-28 영혼 사슬(헬가)
        case 'ember': if (F.length) { var eb = F.reduce(function (m, x) { return x.hp / x.maxHp < m.hp / m.maxHp ? x : m; }); var ex0 = u.x, ey0 = u.y; var ef = eb.x >= u.x ? 1 : -1; if (U.mul) { u.x = eb.x + ef * 30; u.y = eb.y; u.face = -ef; hurt(u, eb, U.mul); } /* 2026-12-04 mul 없으면 순간이동·베기 없이 불씨만(스파키 효과 하나로) */ var ec = U.cluster ? F.reduce(function (m, x) { var rr3 = U.r || 80, c1 = F.filter(function (y) { return dist(x, y) <= rr3; }).length, c0 = F.filter(function (y) { return dist(m, y) <= rr3; }).length; return c1 > c0 ? x : m; }) : eb; /* 2026-11-28 cluster: 불씨는 적이 가장 많이 모인 곳(스파키) */ fieldFx.push({ kind: 'ember', side: u.side, x: ec.x, y: ec.y, r: U.r || 80, t: U.delay || 2, mul: U.blast, burn: U.burn, src: u }); if (rec && !U.mul) log.push({ t: t, kind: 'emberDrop', uid: u.uid, ex: ec.x, ey: ec.y, r: U.r || 80, delay: U.delay || 2 }); /* 2026-12-04 순간이동 없이 불씨만 놓을 때 화면용(UI 요청 보냄) */ if (rec && U.mul) log.push({ t: t, kind: 'jobBlink', uid: u.uid, to: eb.uid, fx: ex0, fy: ey0, ex: ec.x, ey: ec.y }); /* ex·ey: 불씨 자리(UI 요청) */ } break; // 2026-11-28 불씨 자국(스파키)
        case 'thorn': if (F.length) { var tf = U.cluster ? F.reduce(function (m, x) { var rr2 = U.r || 70, c1 = F.filter(function (y) { return dist(x, y) <= rr2; }).length, c0 = F.filter(function (y) { return dist(m, y) <= rr2; }).length; return c1 > c0 ? x : m; }) : F.reduce(function (m, x) { return dist(u, x) > dist(u, m) ? x : m; }); /* 2026-11-28 cluster: 적이 가장 많이 모인 곳 */ hurt(u, tf, U.mul); fieldFx.push({ kind: 'thorn', side: u.side, x: tf.x, y: tf.y, r: U.r || 70, t: U.dur || 3, mul: U.tick, slow: U.slow, src: u }); if (rec) log.push({ t: t, kind: 'thornZone', x: tf.x, y: tf.y, r: U.r || 70, dur: U.dur || 3, uid: u.uid }); } break; // 2026-11-28 가시덤불 화살(루나)
      }
      if (U.hitMul) { var hmT = pickTarget(u); if (hmT) hurt(u, hmT, U.hitMul); } if (U.aoeMul) (U.targets ? F.filter(function (x) { return x.alive; }) : alive(foes(u))).forEach(function (x) { hurt(u, x, U.aoeMul); }); /* 2026-12-07 targets: 게일도 가까운 적 N명 */ if (U.tauntDur) tauntOn(u, U.tauntDur); /* 2026-11-28 본 효과가 없던 궁극기에 더하는 피해·도발 */
      if (U.teamEnergy) T.forEach(function (x) { if (x !== u && (!U.race || x.h.race === U.race || x.race2 === U.race)) gainEnergy(x, U.teamEnergy); });
      if (U.energyPerSlow) gainEnergy(u, U.energyPerSlow * F.filter(function (x) { return x.alive && x.chill > 0; }).length);
      if (U.forestHaste) T.forEach(function (x) { if (x.alive && x.el === 'forest') elemHit(x, null, 0, 'forest'); });
      if (U.burnAll) F.forEach(function (x) { if (x.alive) addBurn(x, u, 'ult', U.burnAll); });
      if (U.detonate) F.forEach(function (x) { if (x.alive && x.burn) { var rest = x.burn.v / ((EFX.fire || {}).decay || 0.1); x.burn = null; skillHurt(x, rest, u); } }); /* 2026-12-04 블레이즈: 남은 화상(수치 ÷ decay)을 한 번에. 예전 가장 긴 화상 초 × 블레이즈 공격력 × 0.3 */
      if (U.selfCost) u.hp = Math.max(1, u.hp - u.maxHp * U.selfCost);
      if (U.selfShield) addShield(u, u.maxHp * U.selfShield * k); /* 2026-11-28 록시: 궁극기 덤 자기 보호막 */
      T.forEach(function (x) { if (x === u || !x.alive) return; if (has(x, 'allyUltPower')) x.nextHitMul = x.pas && x.pas.kind === 'allyUltPower' ? x.pas.v : x.pv; /* 궁극기 창(pv)과 섞이지 않게 패시브 값을 직접 읽음 */ if (has(x, 'beastVolley') && (u.h.race === 'beast' || u.race2 === 'beast')) x.volleyNext = true; }); /* 2026-11-28 아군 궁극기에 반응: 탬버·루나 패시브 */
    }

    var result = null, fx = [], AR = B.arena, fieldFx = []; // fieldFx(2026-11-28): 바닥 효과 [{ kind, side, x, y, r, t, mul, src, burn?, slow? }]
    // ───── 팀 스킬: opts.skills = 아군(A), opts.enemySkills = 적(E). [{ id, level }]. 스킬마다 자기 쿨타임으로 자동 발동 ─────
    var SK = data.skills;
    function mkSkills(list, side) { return (list || []).map(function (s) {
      var def = skillById(data, s.id); return { def: def, side: side, lv: s.level || 1, mul: 1 + (SK.gradeUp ? SK.perGrade : SK.perLevel) * ((s.level || 1) - 1), timer: def.cd * SK.firstAt, fired: 0, src: s, kn: def.keep && s.keep ? Math.min(s.keep.n || 0, def.max) : 0 }; }); } /* 2026-12-09 유물 keep: 쌓인 횟수가 유물에 남아 판이 끝나도 이어짐(사용자: "현재것들 더강해질수잇게 빌드업되도록" → "판을 넘어 쌓기") */
    var skills = mkSkills(opts.skills, 'A'), enemySkills = mkSkills(opts.enemySkills, 'E'), allSkills = skills.concat(enemySkills);
    allSkills.forEach(function (sk) { sk.stats = { dealt: 0, healed: 0, shield: 0, casts: 0 }; if (sk.kn && sk.def.kind === 'stack') { var kT = sk.side === 'E' ? E : A, kok = tagMatch(sk.def.tag, kT); kT.filter(kok).forEach(function (x) { x.stkAtk = (x.stkAtk || 0) + sk.kn * sk.def.amount * sk.mul; }); } }); // 유물별 기록 (DPS 창 유물 판)
    var status = { A: { burn: 0, slow: 0, stun: 0 }, E: { burn: 0, slow: 0, stun: 0 } }; // 그 편이 상대에게 건 상태이상 횟수 (걸리기 시작한 순간만 세요)
    // shortcut: 유물 몫은 발동 순간의 체력·보호막 변화로 세요. 유물이 건 화상의 지속 피해는 빠져요. 필요해지면 피해 함수에 출처를 넘겨요
    function relicRun(sk) { var mine = sk.side === 'E' ? E : A, foe = sk.side === 'E' ? A : E, sum = function (L, k) { return L.reduce(function (s, x) { return s + Math.max(0, x[k] || 0); }, 0); };
      var f0 = sum(foe, 'hp') + sum(foe, 'shield'), h0 = sum(mine, 'hp'), s0 = sum(mine, 'shield'); fireSkill(sk);
      sk.stats.casts++; sk.stats.dealt += Math.max(0, f0 - sum(foe, 'hp') - sum(foe, 'shield')); sk.stats.healed += Math.max(0, sum(mine, 'hp') - h0); sk.stats.shield += Math.max(0, sum(mine, 'shield') - s0); }
    // ───── 열 유물(def.trigger === 'line', 2026-11-23): 전투 시작 때 선 열(u.line 0 전방 · 1 중반 · 2 후반)로 한 번 정해져요. line 없으면 모든 열, alone = 그 열에 혼자일 때, full = 그 열에 full명 이상일 때 ─────
    allSkills.forEach(function (sk) { var d = sk.def; if (d.trigger !== 'line') return; var T = team(sk.side), v = d.amount * sk.mul, hitU = [], cnt = {}, starSum = T.filter(function (x) { return !x.h.mob; }).reduce(function (a, x) { return a + (x.star || 1); }, 0);
      T.forEach(function (x) { cnt[x.line] = (cnt[x.line] || 0) + 1; });
      var tmL = tagMatch(d.tag, T); T.forEach(function (x) { if (d.line != null && x.line !== d.line) return; if (d.tag && (x.h.mob || !tmL(x))) return; /* 2026-12-04 꼬리표 범위 */ /* 2026-12-04 불 영웅 빼기 없앰(속성 꼬리표 뗌, 궁극기 속성 화상도 없어짐) */ if (d.alone && cnt[x.line] !== 1) return; if (d.full && cnt[x.line] < d.full) return;
        if (d.kind === 'lineGuard') x.lineDR = (x.lineDR || 0) + v; else if (d.kind === 'lineThorns') x.lineTh = (x.lineTh || 0) + v; else if (d.kind === 'lineEnergy') x.energy = Math.min(x.enMax, x.energy + v);
        else if (d.kind === 'lineCare') x.lineCare = (x.lineCare || 0) + v; else if (d.kind === 'lineHaste') x.interval /= 1 + v; else if (d.kind === 'lineHide') x.stealth = Math.max(x.stealth || 0, v);
        else if (d.kind === 'lineAtk') x.atk *= 1 + v; else if (d.kind === 'starCrown') x.atk *= 1 + v * starSum; else if (d.kind === 'lineDef') x.def += v; else if (d.kind === 'lineBurn') x.relBurn = { dur: Math.max(d.dur, x.relBurn ? x.relBurn.dur : 0), mul: Math.max(v, x.relBurn ? x.relBurn.mul : 0) }; hitU.push(x.uid); }); sk.fired++; if (rec && hitU.length) log.push({ t: t, kind: 'relicLine', id: d.id, side: sk.side, uids: hitU }); }); // 2026-11-27 열 유물이 걸린 영웅(화면 이펙트용)
    // ───── 물약(2026-11-26): opts.potions = [{ id, slot? }] 우리 편에 전투 시작 때 한 번. target 'rand'는 slot(마실 때 정한 영웅), 없으면 무작위 1명. 열 유물과 같은 효과 ─────
    A.concat(E).forEach(function (u) { u.b0 = { hp: u.maxHp, atk: u.atk, iv: u.interval }; }); // 2026-11-27 물약·수정·늪 등 전투 효과 전 값(전투력·상세 창 변화 비교용)
    var potionLog = []; (opts.potions || []).forEach(function (pt) { var P = potionById(data, pt.id); if (!P) return; var T = alive(A).filter(function (x) { return !x.h.mob; }); if (!T.length) return;
      if (P.target === 'rand') { var one = T.filter(function (x) { return x.slot === pt.slot; })[0] || T[Math.floor(rand() * T.length)]; T = [one]; }
      T.forEach(function (x) { var v = P.amount, k = P.kind; if (k === 'swamp') { x.swampV = (x.swampV || 0) + v; if (P.every) x.swampE = P.every; } else if (k === 'lineGuard') x.lineDR = (x.lineDR || 0) + v; else if (k === 'lineThorns') x.lineTh = (x.lineTh || 0) + v; else if (k === 'lineEnergy') x.energy = Math.min(x.enMax, x.energy + v);
        else if (k === 'lineCare') x.lineCare = (x.lineCare || 0) + v; else if (k === 'lineHaste') x.interval /= 1 + v; else if (k === 'lineHide') x.stealth = Math.max(x.stealth || 0, v); else if (k === 'lineAtk') x.atk *= 1 + v; });
      potionLog.push({ id: P.id, uids: T.map(function (x) { return x.uid; }), slots: T.map(function (x) { return x.slot; }) }); });
    // ───── 2026-11-27 수정 칸(2장 수정 동굴): opts.crystal = { cells: [마이너스 칸, 플러스 칸], ids: 슬롯에 박힌 수정 id }. 슬롯이 비면 효과 없음. 수정마다 마이너스 칸 영웅은 minus, 플러스 칸 영웅은 plus(비율)
    //   more: 분노 '수정 균열'이면 마이너스 감소를 그만큼 더(stageTeam의 crystalMore)
    //   플러스는 마이너스 칸에 영웅이 있을 때만, 그 영웅이 죽으면 꺼져요(사용자: "마이너스에있어야 플러스가 활성화야", "죽으면 끝나야지")
    var CRY = null; (function () { var OC = opts.crystal; if (!OC || !OC.cells) return; var cL = (OC.ids || []).map(function (id) { return crystalById(data, id); }).filter(Boolean); if (!cL.length) return;
      var on = function (sl) { return A.filter(function (x) { return x.slot === sl && !x.h.mob; })[0]; }, mU = on(OC.cells[0]), pU = on(OC.cells[1]);
      var RC = [52, 100, 150, 210, 262, 314, 366]; // 사거리 칸(1~5칸 = 근접·2칸·중거리·장거리·최장거리, 6·7칸은 거울 수정으로만)
      var app = function (u, key, sign) { cL.forEach(function (c) { var v = (c[key] || 0) - (key === 'minus' ? OC.more || 0 : 0), f = 1 + v, s = c.stat; if (sign < 0) { f = 1 / f; v = -v; }
        if (s === 'hp') { u.maxHp *= f; u.hp *= f; } else if (s === 'atk') u.atk *= f; else if (s === 'def') u.def *= f; else if (s === 'aspd') u.interval /= f; else if (s === 'crit') u.crit *= f; else if (s === 'move') u.spd *= f;
        else if (s === 'energy') u.enMul = (u.enMul || 1) * f; else if (s === 'care') u.lineCare = (u.lineCare || 0) + v;
        else if (s === 'reach') { var ci = 0; RC.forEach(function (r, i) { if (Math.abs(r - u.reach) < Math.abs(RC[ci] - u.reach)) ci = i; }); u.reach = RC[Math.max(0, Math.min(RC.length - 1, ci + Math.round(v)))]; } }); };
      if (mU) app(mU, 'minus', 1); if (mU && pU) { app(pU, 'plus', 1); CRY = { m: mU, p: pU, on: true, app: app }; } })();
    // ───── 연계 스킬(def.trigger): 쿨타임 없이, 조건(tag)에 맞는 아군에게 그 일이 생길 때마다 공격력이 쌓여요(최대 max번, 그 전투 동안) ─────
    // trigger: 'attack'(평타) | 'burn'(화상 피해) | 'haste'(숲 가속) | 'heal'(빛 회복) | 'chill'(얼음 둔화) | 'stun'(어둠 기절). to: 'self'(일으킨 영웅) | 'tag'(조건 맞는 아군 모두)
    function trig(kind, u) { for (var i = 0; i < allSkills.length; i++) { var sk = allSkills[i], d = sk.def; if (d.trigger !== kind || sk.side !== u.side) continue;
        var T = alive(team(u.side)), ok = tagMatch(d.tag, T); if (!ok(u)) continue;
        if (d.keep) { if (sk.kn >= d.max) continue; sk.kn++; (d.to === 'self' ? [u] : T.filter(ok)).forEach(function (x) { x.stkAtk = (x.stkAtk || 0) + d.amount * sk.mul; if (rec) log.push({ t: t, kind: 'relicStack', id: d.id, uid: x.uid, n: sk.kn, max: d.max }); }); sk.fired++; continue; } /* 2026-12-09 유물 keep: 쌓인 횟수가 유물에 남아 판이 끝나도 이어짐(사용자: "현재것들 더강해질수잇게 빌드업되도록" → "판을 넘어 쌓기") */
        (d.to === 'self' ? [u] : T.filter(ok)).forEach(function (x) { x.stk = x.stk || {}; if ((x.stk[d.id] || 0) >= d.max) return; x.stk[d.id] = (x.stk[d.id] || 0) + 1; x.stkAtk = (x.stkAtk || 0) + d.amount * sk.mul; if (rec) log.push({ t: t, kind: 'relicStack', id: d.id, uid: x.uid, n: x.stk[d.id], max: d.max }); }); // 2026-11-27 연계 유물이 쌓일 때(화면 이펙트용)
        sk.fired++; } }
    // ───── 속성 고유 효과(data.elementFx): 그 속성 영웅의 평타가 맞으면 늘 생겨요 ─────
    var EFX = data.elementFx || {};
    /* 2026-12-04 화상 = 적마다 수치 하나(x.burn.v). 걸 때마다 (공격력 × 세기 × 초 × decay)만큼 더해짐(예전 한 번 화상 총피해와 같게), 1초마다 수치만큼 피해 후 수치 decay(10%)씩 줄어듦 (사용자: "불 1초마다 데미지주고. 주면서 현재 불 수치의 10%씩 사라짐. 불 그리고 스킬마다가 아니라 불 1개로" · "이거이렇게해보자"). 화상 강화(burnPower·burnAmpTeam)는 더할 때 곱함. 예전: 2026-11-30 화상: 거는 영웅 + 스킬(key)마다 하나. 같은 것으로 다시 걸면 남은 시간만 새로(1초 시계는 그대로). x.burn = 화상이 있으면 마지막 것(다른 효과는 "화상 있음"으로 봄) */
    function addBurn(x, src, key, left, quiet, mul) { var FF = EFX.fire || {}, bat = holders(src.side, 'burnAmpTeam')[0], v = atkOf(src) * (mul || FF.mul) * left * (FF.decay || 0.1) * (bat ? 1 + bat.pv : 1) * (has(src, 'burnPower') ? 1 + src.pv : 1); if (!(v > 0) || !x.alive) return; var b = x.burn || (x.burn = { v: 0, tick: 1 }); b.v += v; b.src = src; if (!quiet) b.loud = true; } /* key: 예전 영웅·스킬마다 나누던 이름(지금은 안 씀). quiet만 모인 화상은 맞은 쪽 에너지를 안 채움 */
    /* 2026-12-04 냉기 = 적마다 남은 초 하나(x.chill). 걸 때마다 초가 더해지고 1초에 1씩 줄어듦. 걸린 동안 공격 속도만 elementFx.water.slow 늦춤(피해·이동 늦춤 없음). 예전 느려짐(slow: 공속+이동, 값 따로)은 모두 냉기로 (사용자: "냉기도 스택을 쌓는데 … 스택은 그냥 시간초야. 1 냉기면 그냥 1초 … 냉기로 디버프를 그냥 주는 용도" · "나는 공격 속도를 말한 거야" · "슬로우는 없을 거야. 그런 게 있다면 일단은 냉기") */
    function addChill(x, sec, src) { if (!x || !x.alive || !(sec > 0)) return; x.chill = (x.chill || 0) + sec; if (src && src.side !== x.side) trigFill(alive(team(src.side)), 'chillN'); /* 2026-12-08 발동 조건 */ x.chillAmt = (EFX.water || {}).slow || 0.3; if (rec) log.push({ t: t, kind: 'fx', fx: 'chill', uid: x.uid }); if (src && src.side !== x.side) trig('chill', src); }
    function elemHit(u, tg, dmg, el) { el = el || u.el; var F = EFX[el]; if (!F) return; if (!tg && el !== 'forest' && el !== 'light') return;
      if (el === 'fire') addBurn(tg, u, 'el', F.dur);
      else if (el === 'forest') { u.fst = Math.min(F.max, (u.fst || 0) + 1); u.fstT = F.dur; trig('haste', u); holders(u.side, 'forestHeal').forEach(function (d) { heal(d, u, u.maxHp * d.pv); }); }
      else if (el === 'water' && tg.alive) addChill(tg, F.dur, u);
      else if (el === 'light' && dmg > 0) { var lo = alive(team(u.side)).sort(function (a, b) { return a.hp / a.maxHp - b.hp / b.maxHp; })[0]; if (lo) { addShield(lo, dmg * F.shield); } } /* 2026-12-04 빛 = 보호막(예전 회복) (사용자: "빛은 보호막으로 하고 어둠은 표식 좋네" · "응, 바꿔") */
      else if (el === 'dark' && tg.alive) { tg.markT = Math.max(tg.markT || 0, F.dur); tg.markV = Math.max(tg.markV || 0, F.mark); if (rec) log.push({ t: t, kind: 'fx', fx: 'mark', uid: tg.uid }); trig('mark', u); } } /* 2026-12-04 어둠 = 표식(예전 기절) */
    function elemTick(x) { // 매 프레임: 화상 피해(1초마다), 숲 가속·얼음 둔화 시간
      if (x.burn) { var bb = x.burn; bb.tick -= B.dt;
        if (bb.tick <= 0 && x.alive) { bb.tick += 1; var bs = bb.src, ak = atkOf(bs); magic = burning = true; noFeed = !bb.loud; if (ak > 0) hurt(bs, x, bb.v * (x.burnAmp > 0 ? x.burnAmpV || 1 : 1) / ak); magic = burning = false; if (bs.alive) trig('burn', bs); /* 피해 기록은 마지막에 건 영웅 앞으로. 드라코 burnAmp: 그 적 화상 ×n */
          holders(bs.side, 'burnEnergy').forEach(function (h) { alive(team(bs.side)).forEach(function (y) { gainEnergy(y, h.pv); }); }); bb.v *= 1 - ((EFX.fire || {}).decay || 0.1); }
        if (!x.alive || bb.v < ((EFX.fire || {}).min || 1)) x.burn = null; }
      if (x.fstT > 0) { x.fstT -= B.dt; if (x.fstT <= 0) x.fst = 0; }
      if (x.chill > 0) x.chill = Math.max(0, x.chill - B.dt); }
    var relicNow = null; // 2026-11-26: 지금 발동 중인 유물 id(유물 DPS 창이 유물별 피해·회복을 세게 기록에 붙여요)
    function skillHurt(dst, raw, src) {
      if (!dst.alive || dst.stone > 0) return;
      var dmg = raw * (1 - dst.def / (dst.def + B.defK)), ab = Math.min(dst.shield, dmg); dst.shield -= ab; dmg -= ab; dst.hp -= dmg; dst.stats.taken += dmg + ab;
      if (rec) log.push({ t: t, kind: 'skillHit', to: dst.uid, amt: Math.round(dmg + ab), relic: relicNow || undefined });
      if (dst.hp <= 0) die(dst, src || null);
    }
    // 시너지 태그: { race | job | el: 값 또는 [값...] }. el: '*'은 가장 많은 같은 속성
    function tagMatch(tag, T) {
      if (!tag) return function () { return true; };
      var k = tag.race != null ? 'race' : tag.job != null ? 'job' : 'el', v = tag[k];
      var val = function (x) { return k === 'el' ? x.el : x.h[k]; }, vals = function (x) { return k === 'el' && x.el2 ? [x.el, x.el2] : k === 'race' && x.race2 ? [x.h.race, x.race2] : [val(x)]; }; /* 단상 종족도 쳐요 */ // 진영은 발판으로 더해진 것까지 // 속성은 발판으로 바뀐 값
      if (v === '*') { var c = {}; T.forEach(function (x) { vals(x).forEach(function (q) { c[q] = (c[q] || 0) + 1; }); }); v = Object.keys(c).reduce(function (a, b) { return c[b] > (c[a] || 0) ? b : a; }, null); }
      var vs = [].concat(v); return function (x) { return vals(x).some(function (q) { return vs.indexOf(q) >= 0; }); };
    }
    function fireSkill(sk) { magic = true;
      var d = sk.def, m = sk.mul, T = alive(sk.side === 'E' ? E : A), F = alive(sk.side === 'E' ? A : E); if (!T.length || !F.length) return;
      if (d.tag) { var ok = tagMatch(d.tag, T), nT = T.filter(ok).length;
        if (d.only) { T = T.filter(ok); if (!T.length) return; } // 조건 맞는 아군이 없으면 발동 안 해요
        if (d.per) m *= 1 + d.per * nT; }
      var gm = d.keep && d.grow ? 1 + d.grow * sk.kn : 1; m *= gm; if (d.keep && d.grow && sk.kn < d.max) sk.kn++; /* 2026-12-09 grow: 쓸 때마다 효과가 grow씩 커지고 판을 넘어 남음 (사용자: "판을 넘어 쌓기" → 불씨 시험본에 "이대로, 나머지도") */
      sk.fired++; if (rec) log.push({ t: t, kind: 'skill', id: d.id, side: sk.side }); relicNow = d.id;
      switch (d.kind) {
        case 'atkBuff': T.forEach(function (x) { x.buffT = d.dur; x.buffAmt = d.amount * m; }); break;
        case 'healPct': T.forEach(function (x) { var real = Math.min(x.maxHp * d.amount * m, x.maxHp - x.hp); x.hp += real; if (real > 0) trig('shield', x); /* 2026-12-09 빛의 축복 */ if (rec && real > 0) log.push({ relic: d.id, t: t, kind: 'heal', to: x.uid, amt: Math.round(real) }); }); break;
        case 'shieldPct': T.forEach(function (x) { addShield(x, x.maxHp * d.amount * m); }); break;
        case 'nuke': { var avg = T.reduce(function (s2, x) { return s2 + atkOf(x); }, 0) / T.length; F.forEach(function (x) { skillHurt(x, avg * d.amount * m); if (d.burn) addBurn(x, T[0], 'relic', (EFX.fire || {}).dur || 4, false, d.burn * m); }); break; } /* 2026-12-09 유성 화상: 불씨·키츠와 맞물리게 */
        case 'slowAll': F.forEach(function (x) { addChill(x, d.dur * gm, T[0]); }); break; /* 2026-12-09 아군이 건 냉기로 셈: 서리 손아귀·로빈과 맞물리게 */ /* 2026-12-09 grow는 냉기 시간으로 */ /* 유물 서리 바람: 냉기 d.dur초(amount는 안 씀) */
        case 'hasteAll': T.forEach(function (x) { x.haste = d.dur; x.hasteAmt = d.amount * m; }); break;
        case 'execute': { var top = Math.max.apply(null, T.map(atkOf)), low = F.reduce(function (a, b) { return b.hp < a.hp ? b : a; }); skillHurt(low, top * d.amount * m); break; }
        case 'energyAll': T.forEach(function (x) { x.energy = Math.min(x.enMax, x.energy + d.amount * m); }); break;
        case 'knockback': F.forEach(function (x) { if (x.h.mob === 'chest') return; /* 보물상자는 자리 고정 */ var dir = sk.side === 'E' ? -1 : 1; // 상대 진영 쪽으로 밀어내요
          x.x += dir * d.amount * m; x.stun = Math.max(x.stun || 0, d.dur || 0); if (rec) log.push({ t: t, kind: 'knock', uid: x.uid, dx: dir * d.amount * m }); }); break;
        case 'volley': T.forEach(function (x) { var L2 = alive(sk.side === 'E' ? A : E); if (L2.length) skillHurt(L2[Math.floor(rand() * L2.length)], atkOf(x) * d.amount * m); }); break;
      }
      relicNow = null;
    }
    function afterUlt(u, healed) { var T = alive(team(u.side));
      if (has(u, 'ultRefund')) u.energy = Math.min(u.enMax, u.pv);
      if (has(u, 'ultStack')) u.ultStk = Math.min(PP(u).max || 5, (u.ultStk || 0) + 1);
      if (has(u, 'ultTeamHeal')) T.forEach(function (x) { heal(u, x, x.maxHp * u.pv); });
      if (has(u, 'ultTeamAtk')) { var tad = PP(u).dur || 4, tav = u.pv; T.forEach(function (x) { x.buffT = Math.max(x.buffT || 0, tad); x.buffAmt = Math.max(x.buffT > 0 ? x.buffAmt || 0 : 0, tav); }); } /* 2026-11-30 젠·타이라: 궁극기를 쓰면 몇 초 동안 아군 전체 공격력 (사용자: "그래, 그렇게 해봐") */ /* 2026-11-30 타이라: 궁극기를 쓰면 아군 전체 회복 */
      if (u.uhN) { if (has(u, 'ultHitHaste')) { u.haste = PP(u).dur || 3; u.hasteAmt = Math.max(u.hasteAmt || 0, u.pv * u.uhN); } u.uhN = 0; } /* 2026-11-30 지프: 궁극기에 맞은 적 수만큼 공격 속도 */
      if (has(u, 'ultBeastEnergy')) T.forEach(function (x) { if (x !== u && (x.h.race === 'beast' || x.race2 === 'beast')) gainEnergy(x, u.pv); });
      if (has(u, 'ultHasteShielded')) T.forEach(function (x) { if (x.shield > 0) { x.haste = PP(u).dur || 3; x.hasteAmt = Math.max(x.hasteAmt || 0, u.pv); } });
      if (has(u, 'healSteal') && healed > 0) { var F = alive(foes(u)); if (F.length) skillHurt(F.reduce(function (m, x) { return x.hp / x.maxHp < m.hp / m.maxHp ? x : m; }), healed * u.pv, u); }
      holders(u.side, 'allyUltEnergy').forEach(function (a) { if (a !== u) gainEnergy(a, a.pv); }); }
    function afterAttack(u, tg) { if (!u.alive) return; magic = false;
      if (has(u, 'drumRally')) alive(team(u.side)).forEach(function (x) { x.drumA = (x.drumT > 0 ? x.drumA || 0 : 0) + u.pv; x.drumT = Math.max(x.drumT || 0, u.winT || 0); }); /* 2026-11-28 전투 북(탬버): 칠 때마다 아군 공격력이 쌓임 */
      if (u.volleyNext) { u.volleyNext = false; var t3 = tg && tg.alive ? tg : pickTarget(u); if (t3) hurt(u, t3, 1); } /* 2026-11-28 루나 패시브: 수인 아군 궁극기 뒤 화살 2발 */
      if (has(u, 'attackShield')) { u.shield = Math.max(0, u.shield - (u.bSh || 0)); u.bSh = u.maxHp * u.pv; addShield(u, u.bSh); u.bShT = PP(u).dur || 1; }
      if (has(u, 'hasteStack')) u.dStk = Math.min(PP(u).max || 10, (u.dStk || 0) + 1);
      if (has(u, 'pierceChance') && rand() < u.pv) { var bk = alive(foes(u)).filter(function (x) { return x !== tg; }).sort(function (a, b) { return dist(a, tg) - dist(b, tg); })[0]; if (bk) hurt(u, bk, 1); }
      if (has(u, 'ultSplit') && u.winT > 0 && tg) alive(foes(u)).filter(function (x) { return x !== tg; }).sort(function (a, b) { return dist(a, tg) - dist(b, tg); }).slice(0, PP(u).n || 2).forEach(function (x) { noFeed = true; hurt(u, x, u.pv); }); /* 2026-11-30 게일: 궁극기 동안 평타가 주변 적 n명에게도 */
      if (has(u, 'hasteDouble') && (u.haste > 0 || u.fst > 0 || u.winT > 0)) { var t2 = tg && tg.alive ? tg : pickTarget(u); if (t2) hurt(u, t2, u.pv); }
      if (!tg || !tg.alive) return;
      if (has(u, 'rootHit')) tg.root = Math.max(tg.root || 0, u.pv);
      if (has(u, 'burnHit')) addBurn(tg, u, 'burnHit', u.pv);
      if (u.relBurn) addBurn(tg, u, 'rb', 1 / ((EFX.fire || {}).decay || 0.1), false, u.relBurn.mul); /* 2026-12-04 유물 세기 = 쌓이는 화상 수치(공격력 비율) */ /* 2026-12-04 화상 유물은 예외로 평타에도 (사용자: "화상유물은 예외지") */
      if (has(u, 'lowBurn') && tg.hp / tg.maxHp < u.pv) addBurn(tg, u, 'lowBurn', (EFX.fire || {}).dur || 4);
      if (u.nextBurn && has(u, 'killBurn')) { u.nextBurn = false; addBurn(tg, u, 'killBurn', u.pv); }
      if (has(u, 'comboN')) { u.atkC2 = (u.atkC2 || 0) + 1; if (u.atkC2 % (PP(u).n || 4) === 0) hurt(u, tg, u.pv); }
      /* 2026-11-29 패시브 다시 설계: 평타 N번째마다(nthChain 옆 적 · nthBolt 무작위 적 · nthDouble 같은 적 · nthPierce 뒤 적), 평타 효과(atkBlind·atkHealAlly·atkVuln·atkStack·atkSlow) */
      var NK = u.pas && { nthChain: 1, nthBolt: 1, nthDouble: 1, nthPierce: 1, nthSplash: 1, nthAll: 1 }[u.pas.kind] ? u.pas.kind : null; if (NK) { u.nthC = (u.nthC || 0) + 1; if (u.nthC % (u.pas.n || 3) === 0) { if (NK === 'nthSplash') alive(foes(u)).forEach(function (x) { if (x !== tg && dist(x, tg) <= (u.pas.r || 80)) extraHit(u, x); }); else if (NK === 'nthAll') alive(foes(u)).forEach(function (x) { extraHit(u, x); }); else { var OF = alive(foes(u)).filter(function (x) { return x !== tg; }), nt2 = NK === 'nthDouble' ? tg : NK === 'nthBolt' ? (alive(foes(u))[Math.floor(rand() * alive(foes(u)).length)]) : OF.sort(function (a, b) { return dist(a, tg) - dist(b, tg); })[0]; if (nt2 && nt2.alive) extraHit(u, nt2); } } } /* 2026-11-29 nthSplash 주변 적 · nthAll 적 전체 */
      if (has(u, 'atkBlind') && tg.alive && rand() < u.pv) { tg.blind = Math.max(tg.blind || 0, PP(u).dur || 2); tg.blindAmt = Math.max(tg.blind > 0 ? tg.blindAmt || 0 : 0, PP(u).amt || 0.5); }
      if (has(u, 'atkHealAlly')) { var hl = alive(team(u.side)).reduce(function (m, x) { return x.hp / x.maxHp < m.hp / m.maxHp ? x : m; }); heal(u, hl, atkOf(u) * u.pv); }
      if (has(u, 'atkVuln') && tg.alive) { var vk = u.pv, vd = PP(u).dur || 2; [tg].concat(alive(foes(u)).filter(function (x) { return x !== tg; }).sort(function (a, b) { return dist(a, tg) - dist(b, tg); }).slice(0, (PP(u).n || 1) - 1)).forEach(function (x) { x.markT = Math.max(x.markT || 0, vd); x.markV = Math.max(x.markV || 0, vk); }); } /* n: 옆 적까지(헬가) */
      if (has(u, 'atkDrain') && tg.alive) { var dr2 = Math.min(tg.energy || 0, u.pv); tg.energy -= dr2; gainEnergy(u, dr2); } /* 더크: 평타가 적 에너지를 빼앗음 */
      if (has(u, 'atkStack')) u.kStk = Math.min(u.pas.max || 10, (u.kStk || 0) + 1);
      if ((has(u, 'atkSlow') || has(u, 'atkChill')) && tg.alive) addChill(tg, PP(u).dur || 1, u);
      if (has(u, 'burnCrit') && tg.alive) addBurn(tg, u, 'burnCrit', PP(u).burn || 2); }
    var SELF_ULT = { coral: 1, seeds: 1, taunt: 1, teamShield: 1, healAll: 1, haste: 1, shieldOne: 1, selfShield: 1, selfHeal: 1, defUp: 1, teamDefUp: 1, healPctAll: 1, revive1: 1, reviveAll: 1, stone: 1, buff: 1, selfHaste: 1, chillAll: 1, dash: 1, tide: 1, chillEnergy: 1 }; /* 2026-12-04 chillEnergy(테티스): 예전 tide처럼 사거리 상관없이 */ // 사거리와 상관없이 쓰는 궁극기
    function dist(a, b) { var dx = a.x - b.x, dy = a.y - b.y; return Math.sqrt(dx * dx + dy * dy); }
    // 겹친 유닛끼리 살짝 밀어내요 (같은 편은 더 넓게)
    function separate(all) {
      for (var it = 0; it < 3; it++) // 여러 번 밀어서 한 명에게 몰려도 간격이 유지되게
      for (var i = 0; i < all.length; i++) for (var j = i + 1; j < all.length; j++) {
        var a = all[i], b = all[j]; if (!a.alive || !b.alive) continue;
        var need = a.side === b.side ? AR.spacing : (AR.spacingFoe || AR.spacing * 0.8), d = dist(a, b);
        if (d >= need) continue;
        var nx = d > 0.01 ? (a.x - b.x) / d : 0, ny = d > 0.01 ? (a.y - b.y) / d : (i % 2 ? 1 : -1), push = (need - d) / 2;
        if (a.side !== b.side) { // 상대끼리: 공격으로 밀리지 않게, 움직이던 쪽만 물러나요 (둘 다 서 있으면 그대로)
          var wa = a.moving && !b.moving ? 2 : a.moving && b.moving ? 1 : 0, wb = b.moving && !a.moving ? 2 : a.moving && b.moving ? 1 : 0;
          a.x += nx * push * wa; a.y += ny * push * wa; b.x -= nx * push * wb; b.y -= ny * push * wb; continue; }
        if (a.moving !== b.moving) { // 같은 편: 움직이는 쪽만 위아래로 비켜 돌아가요. 서 있는(때리는) 쪽은 그대로 (2026-11-26, 롤토체스처럼)
          var mv = a.moving ? a : b, st = mv === a ? b : a, sy = Math.abs(mv.y - st.y) > 0.5 ? Math.sign(mv.y - st.y) : (mv.uid % 2 ? 1 : -1);
          mv.y += sy * push * 2; continue; } // 앞으로는 막지 않아요: 땅 띠(84px)가 좁아 비킬 틈이 없으면 살짝 겹쳐 지나가요
        a.x += nx * push; a.y += ny * push; b.x -= nx * push; b.y -= ny * push; // 둘 다 서 있거나 둘 다 움직이면 반씩
      }
      all.forEach(function (u) {
        u.x = Math.max(36, Math.min(AR.w - 36, u.x)); // 그림(2배, 폭 72)이 화면 밖으로 잘리지 않게
        u.y = Math.max(AR.yMin, Math.min(AR.yMax, u.y)); // 땅 띠 안에서만 움직여요
      });
    }
    function step() {
      if (result) return;
      t += B.dt;
      if (CRY && CRY.on && !CRY.m.alive) { CRY.on = false; if (CRY.p.alive) CRY.app(CRY.p, 'plus', -1); if (rec) log.push({ t: t, kind: 'crystalOff', uid: CRY.p.uid }); } // 마이너스 칸 영웅이 죽으면 플러스 끝(체력은 비율 그대로 줄어요)
      var all = A.concat(E); shSrc = null;
      for (var si = 0; si < allSkills.length; si++) { var sk = allSkills[si]; if (sk.def.trigger) continue; sk.timer -= B.dt; if (sk.timer <= 0) { sk.timer += sk.def.cd; relicRun(sk); } }
      for (var zi = fieldFx.length - 1; zi >= 0; zi--) { var Z = fieldFx[zi]; Z.t -= B.dt; /* 2026-11-28 바닥 효과: ember = 시간이 지나면 한 번 터짐(스파키), thorn = 남아 있는 동안 1초마다 피해·둔화(루나) */
        var ZF = alive(Z.side === 'A' ? E : A).filter(function (x) { return Math.sqrt((x.x - Z.x) * (x.x - Z.x) + (x.y - Z.y) * (x.y - Z.y)) <= Z.r; }), pm0 = magic, us0 = ultSrc; magic = true;
        if (Z.kind === 'ember' && Z.t <= 0) { ultSrc = null; ZF.forEach(function (x) { if (Z.src.alive || true) { hurt(Z.src, x, Z.mul); if (x.alive && Z.burn) addBurn(x, Z.src, 'ult', Z.burn); } }); if (rec) log.push({ t: t, kind: 'emberBlast', x: Z.x, y: Z.y, r: Z.r, uid: Z.src.uid }); fieldFx.splice(zi, 1); }
        else if (Z.kind === 'thorn') { Z.tick = (Z.tick || 0) + B.dt; ZF.forEach(function (x) { x.chill = Math.max(x.chill || 0, 0.3); x.chillAmt = (EFX.water || {}).slow || 0.3; } /* 가시덤불 안: 냉기 유지(초는 안 쌓음) */); if (Z.tick >= 1) { Z.tick -= 1; ultSrc = null; ZF.forEach(function (x) { hurt(Z.src, x, Z.mul); }); } if (Z.t <= 0) fieldFx.splice(zi, 1); }
        magic = pm0; ultSrc = us0; }
      if (!alive(E).length) result = 'win'; else if (!alive(A).length) result = 'lose';
      for (var k = 0; k < all.length && !result; k++) {
        var u = all[k]; if (!u.alive) continue; shSrc = u;
        var pS = (EN.perSec || 0) + (JP(u).perSec || 0); /* 2026-11-30 전사 직업 효과: 1초마다 에너지 */ if (u.trig && u.trig.kind === 'every') u.energy = Math.min(u.enMax, u.energy + u.enMax / u.trig.n * B.dt); /* 2026-12-08 발동 조건 */ else if (pS && !u.trig) /* 2026-12-08 발동 조건이 있는 영웅은 직업 1초 에너지 안 받음 */ u.energy = Math.min(u.enMax, u.energy + pS * B.dt * (u.enMul || 1));
        if (u.pas && u.pas.kind === 'auraRegen') alive(team(u.side)).forEach(function (x) { if (x.hp < x.maxHp) heal(u, x, x.maxHp * u.pv * B.dt); });
        ['taunt', 'defT', 'disarm', 'slow', 'haste', 'buffT', 'stun', 'stealth', 'root', 'blind', 'burnAmp', 'winT', 'markT', 'tbT', 'drumT', 'coralT', 'linkT', 'tideT', 'petCd'].forEach(function (f) { if (u[f] > 0) u[f] = Math.max(0, u[f] - B.dt); }); if (u.stealth > 0) u.hid = true; if (u.pvWin && !(u.winT > 0)) { u.pvWin = false; u.pv = u.pv0 || 0; } /* 2026-11-28 버그: 궁극기 창 값이 패시브 값을 끝까지 덮어쓰던 것 — 창이 끝나면 되돌림. shortcut: 창이 켜진 동안 다른 종류 패시브도 창 값을 읽음, 겹치는 영웅이 문제되면 값을 나눔 */ /* 2026-11-28 drumT 전투 북 · coralT 산호 갑옷 · linkT 영혼 사슬 */
        if (u.seed) { u.seed.t -= B.dt; if (u.seed.t <= 0 || (!u.seed.noEarly && u.hp / u.maxHp < 0.5)) { var sd0 = u.seed; u.seed = null; if (sd0.src) { heal(sd0.src, u, (sd0.hpB ? sd0.src.maxHp : u.maxHp) * sd0.heal); if (has(sd0.src, 'seedRoot')) alive(foes(u)).forEach(function (x) { if (dist(x, u) <= 90) x.root = Math.max(x.root || 0, sd0.src.pv || 1); }); if (rec) log.push({ t: t, kind: 'seedBloom', uid: u.uid, from: sd0.src.uid }); } } } /* 2026-11-28 블룸 새싹 씨앗: 5초 뒤 또는 체력이 반 아래로 떨어지면 핌 */
        if (u.stone > 0) { u.stone -= B.dt; if (u.stone <= 0) { u.stone = 0; heal(u, u, u.maxHp * (u.stoneHeal != null ? u.stoneHeal : u.pv)); u.stoneHeal = null; } u.moving = false; continue; } // 가고일: 돌이 된 동안 아무것도 안 해요
        if (u.bShT > 0) { u.bShT -= B.dt; if (u.bShT <= 0) { u.shield = Math.max(0, u.shield - (u.bSh || 0)); u.bSh = 0; } } // 바위곰: 1초 보호막이 사라져요
        if (PP(u).every) { var EP = PP(u); u.evT = (u.evT || 0) + B.dt; if (u.evT >= EP.every) { u.evT -= EP.every; var pk = EP.kind, mt = alive(team(u.side));
          if (pk === 'teamShieldEvery') mt.forEach(function (x) { addShield(x, x.maxHp * u.pv); });
          else if (pk === 'burnAllEvery') alive(foes(u)).forEach(function (x) { addBurn(x, u, 'burnAllEvery', u.pv, true); }); /* 2026-11-29 볼란·칸델라 · quiet: 이 화상은 에너지를 안 채움(이미 걸린 다른 화상은 그대로) */
          else if (pk === 'slowAllEvery') alive(foes(u)).forEach(function (x) { addChill(x, EP.dur || 2, u); }); /* 네베 */
          else if (pk === 'stealthCrit') u.stealth = Math.max(u.stealth || 0, EP.dur || 1); /* 셰이드: 잠깐 숨기 */
          else if (pk === 'teamEnergyEvery') mt.forEach(function (x) { if (x !== u) gainEnergy(x, u.pv); }); /* 2026-11-29 테티스 */
          else if (pk === 'teamHealEvery') mt.forEach(function (x) { heal(u, x, x.maxHp * u.pv); }); /* 윌로 */
          else if (pk === 'seedEvery') { var sl = mt.filter(function (x) { return !x.seed; }).sort(function (a, b) { return a.hp / a.maxHp - b.hp / b.maxHp; })[0]; if (sl) sl.seed = { t: EP.dur || 4, heal: u.pv, src: u }; } /* 블룸 */
          else if (pk === 'shieldLowEvery' && mt.length) { var lw = mt.reduce(function (m, x) { return x.hp / x.maxHp < m.hp / m.maxHp ? x : m; }); addShield(lw, lw.maxHp * u.pv); } /* 그레이스 */
          else if (pk === 'healEvery' && mt.length) { var lo = mt.reduce(function (m, x) { return x.hp / x.maxHp < m.hp / m.maxHp ? x : m; }); heal(u, lo, lo.maxHp * u.pv); }
          else if (pk === 'bloodPact' && !u.pact) { u.hp = Math.max(1, u.hp - u.maxHp * (PP(u).cost != null ? PP(u).cost : 0.05)); u.pact = true; }
          else if (pk === 'reviveEvery') { var dd = team(u.side).filter(function (x) { return !x.alive && !x.escaped && !x.h.mob; })[0]; if (dd) { dd.alive = true; dd.hp = dd.maxHp * u.pv; dd.shield = 0; dd.burn = null; dd.burns = []; dd.stun = 0; if (rec) log.push({ t: t, kind: 'heal', from: u.uid, to: dd.uid, amt: Math.round(dd.hp) }); } } } }
        elemTick(u); if (!u.alive) { if (!alive(E).length) { result = 'win'; break; } if (!alive(A).length) { result = 'lose'; break; } continue; }
        var speed = (1 + (u.haste > 0 ? u.hasteAmt : 0) + (u.stkSpd || 0) /* 2026-12-08 쌓인 공속(멜로디·녹스) */ + (u.fst ? u.fst * EFX.forest.per : 0)) * (1 - (u.chill > 0 ? u.chillAmt : 0));
        if (has(u, 'bloodHaste')) speed *= 1 + u.pv * (1 - u.hp / u.maxHp);
        if (u.dStk && on(u, 'hasteStack')) speed *= 1 + Math.min(u.dStk, PP(u).max || 10) * u.pv; /* 2026-11-29 버그: 창이 끝나면 패시브 최대까지만 */
        holders(u.side, 'chillAura').forEach(function (f) { if (alive(foes(u)).filter(function (x) { return x.slow > 0 || x.chill > 0; }).length >= (PP(f).n || 3)) speed *= 1 + f.pv; });
        if (u.stun > 0 && u.h.mob !== 'mimic') { u.moving = false; continue; } /* 미믹은 기절해도 도망 시간은 봐요(아래에서 방해만 멈춤) */
        if (u.brgL && u.brgL.length) u.brgL = u.brgL.filter(function (bg) { bg.t -= B.dt; if (bg.t <= 0) { bg.t += bg.every; var BF2 = alive(foes(u)); if (BF2.length) { var ps2 = ultSrc, pe2 = ultEl; ultSrc = u; ultEl = bg.el || u.el; magic = true;
            hurt(u, BF2[Math.floor(rand() * BF2.length)], bg.mul); magic = false; ultSrc = ps2; ultEl = pe2; } bg.left--; } return bg.left > 0; });
        if (u.brgL && u.brgL.length) { if (!alive(E).length) { result = 'win'; break; } if (!alive(A).length) { result = 'lose'; break; } }
        if (u.castT > 0) { u.castT -= B.dt; u.moving = false; if (u.castT <= 0) { u.castT = 0; var hc = u.stats.healed; ultimate(u); (u.extra || []).forEach(function (e) { if (u.alive) ultimate(u, e.ult, e.k, e.el, e.kr); }); afterUlt(u, u.stats.healed - hc); // 주문 끝: 스킬이 나가요 (기절하면 멈췄다가 이어서 외워요)
            if (!alive(E).length) { result = 'win'; break; } if (!alive(A).length) { result = 'lose'; break; } } continue; } // 넉백으로 잠깐 멈춤
        if (u.h.mob === 'mimic') { /* 미믹(2026-11-26): 평타 = 고정 피해 dmg, 에너지가 차면 영웅 1명 방해(갈색 둔화, 파랑 실명, 왕관 밀치기). dur초가 지나면 도망 */
          var MM = data.events.mimic || {}; u.age = (u.age || 0) + B.dt; u.moving = false;
          if (t >= (MM.dur || 20)) { /* 전투 시간 기준(기절해도 흘러요) */ u.alive = false; u.escaped = true; if (rec) log.push({ t: t, kind: 'escape', uid: u.uid }); if (!alive(E).length) { result = 'win'; break; } continue; }
          if (u.stun > 0) continue; u.mt = (u.mt == null ? rand() * 0.5 : u.mt) + B.dt; /* 2026-11-26: 공속(interval)마다 평타(고정 피해 dmg, 사거리 안 가장 가까운 영웅), 평타로 에너지가 차면 방해 스킬(사용자: 공속을 쳐야지 스킬 생기자나) */
          var mrc = u.blue ? ((typeof MM.blueRange === 'number' ? MM.blueRange : B.arena.reach[MM.blueRange || 'mid']) || u.reach) : u.reach; /* 사거리: 갈색 1칸(melee), 파랑 2칸(blueRange), 왕관 4칸(mobs range far) */
          if (u.mt >= u.interval) { u.mt -= u.interval; var MF = alive(foes(u)).filter(function (x) { return dist(u, x) <= mrc; }); if (MF.length) { var mt2 = MF.reduce(function (m, x) { return dist(u, x) < dist(u, m) ? x : m; }); /* 사거리 안에서 가장 가까운 영웅 */
            if (MM.dmg) { var mab = Math.min(mt2.shield || 0, MM.dmg); mt2.shield -= mab; mt2.hp -= MM.dmg - mab; u.stats.dealt += MM.dmg; mt2.stats.taken += MM.dmg; if (rec) log.push({ t: t, kind: 'hit', from: u.uid, to: mt2.uid, amt: MM.dmg, mm: u.blue || u.h.king ? 'spit' : 'bite' }); /* mm: 화면 연출(갈색 깨물기, 파랑·왕관 침 투사체) */ if (mt2.hp <= 0) die(mt2, u); }
            u.energy = Math.min(B.energyMax, u.energy + (EN.onAttack || 0));
            if (u.energy >= B.energyMax && mt2.alive) { u.energy = 0; var mv2 = mt2; /* 방해는 평타 대상에게 */
            if (u.h.king) { var kdx = (mv2.side === 'A' ? -1 : 1) * (MM.knock || 40); mv2.x += kdx; mv2.stun = Math.max(mv2.stun || 0, MM.knockStun || 0.4); if (rec) { log.push({ t: t, kind: 'knock', uid: mv2.uid, dx: kdx }); log.push({ t: t, kind: 'mimicFx', uid: u.uid, to: mv2.uid, fx: 'knock' }); } }
            else if (u.blue) { mv2.blind = Math.max(mv2.blind || 0, MM.blindDur || 2); mv2.blindAmt = Math.max(mv2.blindAmt || 0, MM.blindAmt || 0.5); if (rec) log.push({ t: t, kind: 'mimicFx', uid: u.uid, to: mv2.uid, fx: 'blind' }); } /* 파랑 = 실명(2026-11-26: 색깔별 방해) */
            else { addChill(mv2, MM.slowDur || 2); if (rec) log.push({ t: t, kind: 'mimicFx', uid: u.uid, to: mv2.uid, fx: 'slow' }); } } } }
          continue; }
        if (u.h.mob === 'chest') { // 보물상자: 아무것도 안 해요. dur초가 지나면 사라져요(그때까지 입힌 피해로 보상)
          u.age = (u.age || 0) + B.dt; u.moving = false;
          if (u.age >= data.events.chest.dur) { u.alive = false; u.escaped = true; if (rec) log.push({ t: t, kind: 'escape', uid: u.uid });
            if (!alive(E).length) { result = 'win'; break; } }
          continue; }
        if (u.h.mob === 'goblin') { // 돈고블린: 싸우지 않고 가장 가까운 상대에게서 도망쳐요. flee초가 지나면 사라져요
          var GB = data.events.goblin; u.age = (u.age || 0) + B.dt;
          if (u.age >= GB.flee) { u.alive = false; u.escaped = true; if (rec) log.push({ t: t, kind: 'escape', uid: u.uid });
            if (!alive(E).length) { result = 'win'; break; } if (!alive(A).length) { result = 'lose'; break; } continue; }
          // 전장 전체를 이리저리 뛰어다녀요 (무작위 지점으로 달리고, 상대가 너무 붙으면 옆으로 피해요)
          if (!u.wp || Math.abs(u.wp.x - u.x) + Math.abs(u.wp.y - u.y) < 12) u.wp = { x: 80 + rand() * (AR.w - 160), y: AR.yMin + rand() * (AR.yMax - AR.yMin) };
          var gvx = u.wp.x - u.x, gvy = u.wp.y - u.y, nf = alive(foes(u)).sort(function (a, b) { return dist(a, u) - dist(b, u); })[0];
          if (nf && dist(nf, u) < 45) { gvx += (u.x - nf.x) * 2; gvy += (u.y - nf.y) * 2; }
          var gl = Math.sqrt(gvx * gvx + gvy * gvy) || 1, gv = GB.speed * B.dt;
          u.x += gvx / gl * gv; u.y += gvy / gl * gv; u.face = gvx >= 0 ? 1 : -1; u.moving = true;
          continue; }
        // 대상: 없거나 죽었거나, 상대에 도발이 걸렸으면 다시 골라요
        var taunting = alive(foes(u)).some(function (x) { return tauntsMe(x, u); });
        if (!u.tgt || !u.tgt.alive || (taunting && !tauntsMe(u.tgt, u) && !(u.tbT > 0)) || (!taunting && u.tgt.h.mob !== 'goblin' && nearGoblin(u))) u.tgt = pickTarget(u);
        if (JP(u).blinkTo && u.tgt && !u.blinkDone && t >= (JP(u).blinkAt || 0) /* 2026-11-29 blinkAt초 뒤부터(사용자: "특성을 1초 후에 발동되게") */ && !(u.stats.dealt > 0) && !tauntHold(u.tgt) && !u.tgt.h.mob && !(u.root > 0) && dist(u, u.tgt) > u.reach) { /* 2026-11-27 암살자: 첫 공격 전에 한 번만, 체력 가장 낮은 적 등 뒤로 순간이동(도발·몹·묶임은 제외) (사용자: "첫 공격 시 체력이 가장 낮은 적에게로") */
          u.blinkDone = true; var jf = u.tgt.x >= u.x ? 1 : -1, jx = u.x, jy = u.y; u.x = u.tgt.x + jf * 30; u.y = u.tgt.y; u.face = -jf; if (rec) log.push({ t: t, kind: 'jobBlink', uid: u.uid, to: u.tgt.uid, fx: jx, fy: jy }); }
        var tg = u.tgt; if (tg && dist(u, tg) > u.reach) { /* 2026-11-26: 대상이 막혀 못 닿으면 사거리 안의 적부터 쳐요(같은 편이 안 비켜 주니 갇히지 않게) */ var nr = alive(foes(u)).filter(function (x) { return dist(u, x) <= u.reach && x.h.mob !== 'chest'; })[0]; if (nr && !tauntHold(tg) && !(B.jobTarget && B.jobTarget[u.h.job])) tg = u.tgt = nr; } /* 2026-11-27: 자기 대상 규칙이 있는 직업(궁수 먼 적·암살자 약한 적)은 걷다가 바꾸지 않음, 막히면 아래 stuck 규칙만 (사용자: "궁수·암살자만") */
        if (tg && dist(u, tg) > u.reach && tg.h.mob !== 'goblin' && (B.crowd || {}).stuck) { /* 2026-11-26: 대상 쪽으로 가는데 가까워지지 않으면(아군에 막힘) crowd.stuck초 뒤 다른 적으로 바꿔요 */ var dNow = dist(u, tg); u.stuckT = (u.lastTg === tg && u.lastD != null && dNow >= u.lastD - 0.5) ? (u.stuckT || 0) + B.dt : 0; u.lastTg = tg; u.lastD = dNow;
          if (u.stuckT >= B.crowd.stuck && tauntHold(tg)) { /* 도발한 적에게 막혀 못 닿으면 tauntWait초 동안 사거리 안의 다른 적을 쳐요. 2026-11-28: 사거리 안에 없으면 도발한 적을 빼고 평소 규칙으로 다시 골라 그쪽으로 가요(사용자: "도발의 기능이 공격타깃을 바꾸는데 그게 안되면 다시 대상 찾는거지?" / "너가말한대로 고쳐"). 예전: 그대로 서 있었음 */ var nr2 = alive(foes(u)).filter(function (x) { return x !== tg && dist(u, x) <= u.reach && x.h.mob !== 'chest' && !(x.stealth > 0); })[0] || pickTarget(u, tg); if (nr2) { u.tbT = B.crowd.tauntWait || 1.5; tg = u.tgt = nr2; } u.stuckT = 0; u.lastD = null; }
          else if (u.stuckT >= B.crowd.stuck) { var old = tg; u.tgt = null; var others = alive(foes(u)).filter(function (x) { return x !== old && !(x.stealth > 0); }); if (others.length) { var keep = F0hack(u, others); tg = u.tgt = keep; } else tg = u.tgt = old; u.stuckT = 0; u.lastD = null; } }
        if (!tg) { // 칠 수 있는 적이 없으면 가장 가까운 적 쪽으로 다가가요
          var near = alive(foes(u)).sort(function (a, b) { return Math.abs(a.x - u.x) - Math.abs(b.x - u.x); })[0];
          if (near) { var dx = near.x - u.x; u.face = dx >= 0 ? 1 : -1; u.moving = Math.abs(dx) > 30; if (u.moving) u.x += Math.sign(dx) * Math.min(Math.abs(dx) - 30, u.spd * B.dt); }
          u.timer = Math.max(0, u.timer - B.dt * speed); continue;
        }
        u.face = tg.x >= u.x ? 1 : -1;
        var d = dist(u, tg), inReach = d <= u.reach;
        u.moving = !inReach;
        if (!inReach && u.root > 0) u.moving = false; // 묶이면 못 움직여요
        else if (!inReach) { if (has(u, 'chargeHit')) u.charged = true; var mv = Math.min(d - u.reach * 0.9, u.spd * B.dt); u.x += (tg.x - u.x) / d * mv; u.y += (tg.y - u.y) / d * mv; }
        u.timer = Math.max(0, u.timer - B.dt * speed);
        if (u.timer > 0) continue;
        if (u.disarm > 0) continue; /* 2026-11-30 무장해제: 움직일 수는 있지만 평타·궁극기를 못 씀(아이비, 사용자: "적을 묶는게 아니라 적이 공격 못하게") */
        var ultReady = !opts.statsOnly && !u.noUlt && !!u.h.ult && u.energy >= u.enMax && !u.trigDone; if (ultReady && u.trig && u.trig.kind === 'start') u.trigDone = true; // 전투 시작형은 한 번만 // 몹은 궁극기가 없어요
        if (!inReach && !(ultReady && (SELF_ULT[u.h.ult.kind] || (u.h.ult.kind === 'ember' && !u.h.ult.mul)))) continue; /* 2026-12-04 불씨만 놓는 ember(스파키)는 사거리 상관없이(UI 세션 짚음) */ // 사거리 밖이면 다가가기만 해요
        u.timer += u.interval;
        if (ultReady && u.h.ult.cast && !has(u, 'noCast')) { /* 2026-11-30 이그나: 주문 없이 */ u.energy = 0; u.castT = u.h.ult.cast; u.moving = false; if (rec) log.push({ t: t, kind: 'cast', uid: u.uid, dur: u.h.ult.cast }); continue; } // 마법사: 주문을 외우기 시작해요
        if (ultReady) { u.energy = 0; var hb = u.stats.healed; ultimate(u); (u.extra || []).forEach(function (e) { if (u.alive) ultimate(u, e.ult, e.k, e.el, e.kr); }); // 초월 추가 스킬도 함께 써요
          afterUlt(u, u.stats.healed - hb); }
        if (!ultReady || (u.h.ult && u.h.ult.onTop)) { /* 2026-11-28 onTop: 궁극기 + 평타(녹스) */ if (TG === 'lowest' || TG === 'random') { var nt = pickTarget(u); if (nt && dist(u, nt) <= u.reach) tg = u.tgt = nt; }
          magic = false; var am = 1; if (u.boostN > 0) { am *= 1 + u.boostV; u.boostN--; if (u.boostBurn && tg.alive) addBurn(tg, u, 'boost', u.boostBurn); } if (has(u, 'secondHit')) { u.atkC = (u.atkC || 0) + 1; if (u.atkC % 2 === 0) am *= 1 + u.pv; }
          hurt(u, tg, am); trig('attack', u); var hb1 = u.trig && u.trig.kind === 'hitBurn' ? (tg.alive && tg.burn ? 1 : u.trig.own || 0) : 0; /* 2026-12-09 own: 짝이 없어도 자기 평타가 조건 own번으로 세어짐(사용자: "네, 고쳐 줘") */ if (hb1 && !u.noUlt && !opts.statsOnly && (u.hbC = (u.hbC || 0) + hb1) >= (u.trig.n || 1)) { u.hbC -= u.trig.n || 1; ultimate(u); magic = false; } /* 2026-12-08 키츠: 화상 걸린 적을 기본 공격하면 바로 한 번 더 */ u.energy = Math.min(u.enMax, u.energy + (u.trig ? (u.trig.kind === 'hits' ? u.enMax / u.trig.n : u.trig.own && u.trig.kind !== 'hitBurn' ? u.enMax / u.trig.n * u.trig.own : 0) : EN.onAttack + (JP(u).attackEnergy || 0)) + (u.tideT > 0 ? u.tideV || 0 : 0)); afterAttack(u, tg); /* 마법사: 평타 때 에너지 더 */ // 발동 타입: N번째 공격마다 에너지
          if (u.pas && u.pas.kind === 'splash') alive(foes(u)).forEach(function (x) { if (x !== tg && dist(x, tg) <= (u.pas.r || 70)) extraHit(u, x); }); }
        if (!alive(E).length) { result = 'win'; break; }
        if (!alive(A).length) { result = 'lose'; break; }
      }
      separate(all);
      shSrc = null; all.forEach(function (u) { var o = u.side === 'A' ? 'E' : 'A', s = u.alive && u.stun > 0, l = u.alive && u.chill > 0, b = u.alive && !!u.burn;
        if (s && !u._ps) status[o].stun++; if (l && !u._pl) status[o].slow++; if (b && !u._pb) status[o].burn++; u._ps = s; u._pl = l; u._pb = b; });
      if (!result && t >= B.timeLimit) result = 'timeout';
    }
    function finish() {
    var hpLeft = A.reduce(function (s, x) { return s + x.hp; }, 0) / A.reduce(function (s, x) { return s + x.maxHp; }, 0);
    var enemyLeft = E.reduce(function (s, x) { return s + x.hp; }, 0) / E.reduce(function (s, x) { return s + x.maxHp; }, 0);
    return { result: result, win: result === 'win', time: Math.round(t * 10) / 10, hpLeft: hpLeft, enemyLeft: enemyLeft,
      units: A.concat(E).map(function (x) { return { side: x.side, id: x.id, name: x.name, slot: x.slot, level: x.level, alive: x.alive, ultLv: x.ultLv, pasLv: x.pasLv, escaped: !!x.escaped, tuid: x.tuid, keep: x.keepN ? { n: x.keepN, atk: x.keepAtk || 0 } : null, mob: x.h.mob || null, merc: !!x.merc, boss: !!x.boss,
        maxHp: Math.round(x.maxHp), hp: Math.round(Math.max(0, x.hp)), /* 2026-11-24: 위로금 피해 비율(dmgFrac)이 읽어요 */ dealt: Math.round(x.stats.dealt), taken: Math.round(x.stats.taken), healed: Math.round(x.stats.healed), ults: x.stats.ults, shield: Math.round(x.stats.shield) }; }),
      relics: allSkills.map(function (sk) { return { side: sk.side, id: sk.def.id, keep: sk.def.keep ? { n: sk.kn } : null, src: sk.src, dealt: Math.round(sk.stats.dealt), healed: Math.round(sk.stats.healed), shield: Math.round(sk.stats.shield), casts: sk.stats.casts }; }), status: status,
      log: rec ? log : null };
    }
    var self = { A: A, E: E, skills: skills, enemySkills: enemySkills, status: status, potions: potionLog, /* 2026-11-26: 마신 물약이 걸린 영웅(화면 표시용) */ stats: function (uid) { var u = A.concat(E).filter(function (x) { return x.uid === uid; })[0]; if (!u) return null; var a = atkOf(u), b = u.b0 || { hp: u.maxHp, atk: u.atk, iv: u.interval };
      return { hp: u.hp, maxHp: u.maxHp, atk: a, def: u.def, interval: u.interval, crit: u.crit, reach: u.reach, spd: u.spd, base: { maxHp: b.hp, atk: b.atk, interval: b.iv }, powerMul: Math.sqrt((u.maxHp / b.hp) * (a / b.atk) * (b.iv / u.interval)) }; }, /* 2026-11-27 지금 능력치(늪·수정·물약 등이 걸린 값)와 전투 효과 전 값. powerMul = 전투력 배율(체력×공격력÷공격 간격의 제곱근 비) (사용자: "늪지대나 다른 효과가 수치 올라가면 파티 전투력과 상세 정보창에서도 변화") */ get crystal() { return CRY ? { m: CRY.m.uid, p: CRY.p.uid, on: CRY.on } : null; }, /* 2026-11-27 수정 칸이 걸린 영웅(화면 표시용) */ step: step, finish: finish, get time() { return t; }, get result() { return result; }, log: log };
    return self;
  }
  function battle(data, ally, enemy, opts) {
    var b = createBattle(data, ally, enemy, opts);
    while (!b.result) b.step();
    return b.finish();
  }

  // ───── 캠페인 ─────
  function stageCount(data) { return data.campaign.chapters * data.campaign.perChapter; }
  // 보스 판: 장 안 번호(1부터)가 campaign.bossAt에 있으면. 없으면 장 마지막 판
  function isBoss(data, n) { var C = data.campaign, i = n % C.perChapter + 1; return (C.bossAt || [C.perChapter]).indexOf(i) >= 0; }
  function stageName(data, n) { return (Math.floor(n / data.campaign.perChapter) + (data.campaign.chapterNo || 1)) + '-' + (n % data.campaign.perChapter + 1); } // chapterNo: E.chapterData로 만든 장이면 그 장 번호부터
  // 2026-11-26 장(챕터): 그 장의 data를 만들어요. 판 번호는 0~9 그대로 쓰고(장마다 처음부터), 적 레벨 +lvPlus, 늪 칸, 분노 단계, 이벤트 그룹만 바꿔요. 1장이면 data 그대로
  function chapterData(data, c) { var C = data.campaign, def = (C.chapterDefs || [])[(c || 1) - 1]; if (!def || ((c || 1) <= 1 && !def.featured)) return data;
    var d = {}; for (var k in data) d[k] = data[k]; var cp = function (o) { var r = {}; for (var q in o) r[q] = o[q]; return r; };
    if (def.featured && data.recruit && data.recruit.pool && data.recruit.pool.length) { d.recruit = cp(data.recruit); d.recruit.pool = data.recruit.pool.concat(def.featured.filter(function (id) { return data.recruit.pool.indexOf(id) < 0; })); } // 2026-11-27 특별 출현 영웅은 그 챕터의 영웅 풀에 더해져요
    if ((c || 1) <= 1) { d.campaign = cp(C); d.campaign.chapterDef = def; return d; } // 1장: 특별 출현만
    d.campaign = cp(C); d.campaign.chapters = 1; d.campaign.chapterNo = c; d.campaign.chapterDef = def; d.campaign.swamp = def.swamp || null; d.campaign.crystal = def.crystal || null;
    if (def.lvPlus) d.campaign.enemyLv = C.enemyLv.slice(0, C.perChapter).map(function (x) { return x + def.lvPlus; });
    if (def.bellTiers && data.bell) { d.bell = cp(data.bell); d.bell.tiers = def.bellTiers; }
    if (def.groups && data.events) { d.events = cp(data.events); d.events.groups = def.groups; }
    return d; }
  // 2026-11-27 장 고르기 화면용 장 정보(사용자: "이 화면에서 난이도뿐만 아니라 분노랑 맵 특징 같은 내용도 필요하지 않을까?"). 글은 데이터에서 만들어요
  //   { no, name, bg, lvPlus, feats: [{ name, desc }], bell: [{ tier, name, desc }], events: [{ name, desc, note }] }
  function chapterInfo(data, c) { var C = data.campaign, def = (C.chapterDefs || [])[(c || 1) - 1] || {}, BF = (data.bell && data.bell.fx) || {}, INF = (data.events && data.events.info) || {}, out = { no: c || 1, name: def.name || '', story: def.story || '', bg: def.bg || '', lvPlus: def.lvPlus || 0, foeIcon: (def.foeIcon || 'img/p/ui_foe') + '1.png', rageName: (def.foeName || '') + ' 분노', /* 2026-11-27 분노 이름 = 챕터 상징 캐릭터 + 분노 */ feats: [], bell: [], events: [] }; /* 2026-11-27: 화면이 아이콘으로 보여 주게 icon·story를 같이 넘겨요 */
    if (def.crystal) out.feats.push({ name: '수정 칸', icon: '', desc: '우리 쪽 칸 2곳에 붉은 수정과 푸른 수정이 있다. 효과는 수정 슬롯에 박힌 수정이 정한다. 푸른 수정은 붉은 수정의 영웅이 살아 있을 때만 효과가 발동한다.' /* 2026-11-27 붉은·푸른 수정 말로 (사용자: "같이 바꿔") */ }); // icon: 그림 나오면 UI가 넣음
    if (def.swamp) out.feats.push({ name: '늪지대', icon: 'img/p/swamp_cell.png', desc: '적 쪽 칸 ' + (def.swamp.cells || 0) + '곳이 늪지대다. 해당 영웅은 ' + (def.swamp.every || 1) + '초마다 공격력 ' + Math.round((def.swamp.amount != null ? def.swamp.amount : def.swamp.perSec || 0) * 100) + '%씩 오른다.' });
    /* 2026-11-27: 적 레벨 +N은 특징에 안 보여요(사용자: "적레벨+1은 하지마"). 값은 out.lvPlus에 그대로 */
    (def.bellTiers || (data.bell && data.bell.tiers) || []).forEach(function (T, i) { T.forEach(function (k) { var F = BF[k] || {}; out.bell.push({ tier: i + 1, name: F.name || k, desc: F.desc || '', icon: F.icon || '', tierIcon: (def.foeIcon || 'img/p/ui_foe') + (i + 1) + '.png' }); }); });
    out.featured = (def.featured || []).map(function (id) { var h = heroById(data, id) || {}; return { id: id, name: h.name || id, alias: h.alias || '', grade: h.grade || 1 }; }); // 특별 출현 영웅(등급별 1명)
    var G = def.groups || {}; for (var g in G) { var W = G[g], tot = 0, k2; for (k2 in W) tot += W[k2]; for (k2 in W) if (k2 !== g) out.events.push({ icon: k2 === 'swampShop' ? 'img/p/ui_swampshop.png' : k2 === 'crystalShop' ? 'img/p/ui_cryshop.png' : '', name: (INF[k2] || {}).name || k2, desc: (INF[k2] || {}).desc || '', note: ((INF[g] || {}).name || g) + ' 자리에 ' + Math.round(W[k2] / tot * 100) + '% 확률로 나온다.' }); }
    return out; }
  // 2026-11-27 제약(난이도): 그 구간의 data를 만들어요. 적 레벨 +lvPlus, 적 영웅 등급 앞당김, 적 유물 표, 훈장 배율. 쉬움(또는 없음)이면 data 그대로
  function difficultyData(data, id) { var C = data.campaign, T = ((C.difficulty || {}).tiers || []).filter(function (t) { return t.id === id; })[0]; if (!T || (!T.lvPlus && !T.gradeShift && !T.relics && (T.medalMul || 1) === 1)) return data;
    var d = {}; for (var k in data) d[k] = data[k]; var cp = function (o) { var r = {}; for (var q in o) r[q] = o[q]; return r; };
    d.campaign = cp(C); d.campaign.diff = T; if (T.lvPlus && C.enemyLv) d.campaign.enemyLv = C.enemyLv.map(function (x) { return x + T.lvPlus; });
    if (T.relics && C.enemySkills) { d.campaign.enemySkills = cp(C.enemySkills); d.campaign.enemySkills.table = T.relics; }
    return d; }
  // 적 팀: 초반엔 1~2명, 점점 5명까지. 코스트 높은 영웅은 뒤쪽 스테이지부터 나와요. 챕터 마지막은 보스
  function isFrontRole(h) { return h.role === 'tank' || h.role === 'warrior'; }
  function fromTable(arr, n) { return arr[Math.min(n, arr.length - 1)]; }
  function enemyMaxCost(data, n) { var c = 1; data.recruit.enemyMaxCost.forEach(function (x) { if (n >= x.from) c = x.cost; }); return c; }
  // 자리 배치: 탱커·전사는 앞(0·1)부터, 나머지는 뒤(2~4)부터 채워요
  function placeSlots(data, ids) { // ids: 영웅 id 문자열 또는 { id, ... } 객체 (같은 영웅이 여러 번 있어도 돼요)
    var used = [], out = [];
    function key(x) { return typeof x === 'string' ? x : x.id; }
    ids.slice().sort(function (a, b) { return isFrontRole(heroById(data, key(b))) - isFrontRole(heroById(data, key(a))); }).forEach(function (x) {
      var id = key(x), order = data.battle.arena.lines ? (isFrontRole(heroById(data, id)) ? [0, 1, 2, 3, 4, 5, 6, 7, 8] : [6, 7, 8, 3, 4, 5, 0, 1, 2]) : (isFrontRole(heroById(data, id)) ? [0, 1, 2, 3, 4] : [2, 3, 4, 0, 1]); // 9칸: 탱커·전사는 전방열부터, 나머지는 후반열부터
      var s = order.filter(function (i) { return used.indexOf(i) < 0; })[0]; used.push(s); out.push({ id: id, slot: s, ref: x });
    });
    return out;
  }
  // 특수 몹 이벤트 굴리기: null | { kind: 'goblin' | 'merchant' | 'merc', id?(용병 영웅) }
  // 이벤트 스테이지(전투 대신 들르는 판): 스테이지 수를 쓰지 않고 n과 n+1 사이(n.5)에 들어가요
  function isEventStage(data, kind) { var K = (data.events && data.events.stageKinds) || ['campfire', 'merchant', 'chest']; return K.indexOf(kind) >= 0 && !(kind === 'merchant' && !merchantNoBattle(data)); }
  // opts.battleOnly: 이벤트 스테이지는 빼고 굴려요 (이벤트 스테이지를 들른 뒤 그 스테이지 전투, 또는 다시 도전할 때)
  // 2026-11-26 물약(늪지 상인): 겹치지 않게 count개 id
  function potionSellPrice(data, id) { var P = potionById(data, id); return P ? Math.round(P.price * ((data.potions || {}).sellRate || 0.5)) : 0; } // 2026-11-27: 물약 판매 값 = 산 값의 절반
  function crystalById(data, id) { return ((data.crystals || {}).list || []).filter(function (c) { return c.id === id; })[0] || null; }
  // 2026-11-27 챕터 시작 때 수정 슬롯: 1번 칸에 start 중 하나(여럿이면 무작위). 1번 칸도 팔 수 있어요(사용자: "1번 칸도 판매 가능해"), 나머지는 빈 칸(null). 수정 챕터가 아니면 null
  // 2026-11-27 수정 칸 자리: 챕터 시작 때 우리 쪽 9칸 중 무작위 2칸 [마이너스, 플러스], 그 챕터 동안 고정(사용자: "챕터 시작 시 랜덤이고 그 뒤 고정"). 수정 챕터가 아니면 null
  function crystalCells(data, rnd) { if (!(data.campaign && data.campaign.crystal)) return null; var cs = data.battle.arena.pos.map(function (_, i) { return i; }), r = rnd || Math.random; for (var i = cs.length - 1; i > 0; i--) { var j = Math.floor(r() * (i + 1)), t = cs[i]; cs[i] = cs[j]; cs[j] = t; } return cs.slice(0, 2); }
  // 2026-11-27 수정 설명 글(사용자 글 그대로: 붉은 수정 = 마이너스 칸, 푸른 수정 = 플러스 칸). more = 분노 '수정 균열'이면 붉은 쪽에 더함
  function crystalText(data, id, more) { var c = crystalById(data, id); if (!c) return []; var d = c.desc, l = d.charCodeAt(d.length - 1), j = l >= 0xAC00 && l <= 0xD7A3 && (l - 0xAC00) % 28 ? '이' : '가', u = c.unit === '칸', f = function (v) { return u ? Math.round(v) + '칸' : Math.round(v * 100) + '%'; };
    return ['붉은 수정의 영웅은 ' + d + j + ' ' + f(Math.abs(c.minus) + (more || 0)) + ' 감소한다.', '푸른 수정의 영웅은 ' + d + j + ' ' + f(c.plus) + ' 증가한다.', '영웅이 살아 있을 때만 효과가 발동한다.']; }
  function crystalStart(data, rnd) { var CC = data.campaign && data.campaign.crystal; if (!CC) return null; var S = []; for (var i = 0; i < (CC.slots || 0); i++) S.push(null); var st = CC.start || []; if (st.length && S.length) S[0] = st[Math.floor((rnd || Math.random)() * st.length)]; return S; }
  function potionById(data, id) { return ((data.potions || {}).list || []).filter(function (p) { return p.id === id; })[0] || null; }
  function rollPotions(data, rnd, plv) { var SS = data.player && data.player.swampSlots, L = ((data.potions || {}).list || []).map(function (p) { return p.id; }), n = Math.min(L.length, SS ? SS[Math.max(0, Math.min((plv || 1) - 1, SS.length - 1))] : ((data.events || {}).swampShop || {}).count || 4), /* 2026-11-27: 파는 수는 레벨별(player.swampSlots) */ out = [];
    while (out.length < n) out.push(L.splice(Math.floor(rnd() * L.length), 1)[0]); return out; }
  // 2026-11-27 수정 상인: 수정 n개(겹치지 않게). 파는 수는 늪지 상인과 같은 player.swampSlots(레벨별)
  function rollCrystals(data, rnd, plv) { var SS = data.player && (data.player.crystalSlots || data.player.swampSlots), /* 2026-11-27 수정 수는 crystalSlots */ L = ((data.crystals || {}).list || []).map(function (c) { return c.id; }), n = Math.min(L.length, SS ? SS[Math.max(0, Math.min((plv || 1) - 1, SS.length - 1))] : 4), out = [];
    while (out.length < n) out.push(L.splice(Math.floor(rnd() * L.length), 1)[0]); return out; }
  function crystalSellPrice(data, id) { var c = crystalById(data, id); return c ? Math.round(c.price * ((data.crystals || {}).sellRate || 0.5)) : 0; } // 끼운 수정 판매 = 반값
  function rollEvent(data, n, rnd, plv, opts) {
    var V = data.events; if (!V) return null;
    // forceEvery: N이면 스테이지 N개마다(n % N === 0) 이벤트 스테이지가 100% 나와요 (도구용, 0이면 꺼짐). 보스 앞도 나와요
    var force = !(opts && opts.battleOnly) && V.forceEvery > 0 && n > 0 && n % V.forceEvery === 0;
    var fixedK = opts && opts.forceKind ? opts.forceKind : !(opts && opts.battleOnly) && V.fixed && V.fixed[n] && (V.off || []).indexOf(V.fixed[n]) < 0 ? V.fixed[n] : null; // 정해 둔 판에는 그 이벤트가 꼭 나와요
    if (!fixedK && !force && (n < V.from || isBoss(data, n) || rnd() >= V.chance)) return null;
    var keys = Object.keys(V.weights).filter(function (k) { return (V.off || []).indexOf(k) < 0; }).filter(function (k) { return force ? isEventStage(data, k) : !(opts && opts.battleOnly && isEventStage(data, k)); }), tot = 0; keys.forEach(function (k) { tot += V.weights[k]; });
    if (!keys.length || tot <= 0) return null; var r = rnd() * tot, kind = keys[0]; for (var i = 0; i < keys.length; i++) { r -= V.weights[keys[i]]; if (r < 0) { kind = keys[i]; break; } }
    if (fixedK) kind = fixedK;
    var GR = V.groups && V.groups[kind]; if (GR && !fixedK) { var gk = Object.keys(GR), gt = gk.reduce(function (a, k) { return a + GR[k]; }, 0), gr = rnd() * gt; for (var gi = 0; gi < gk.length; gi++) { gr -= GR[gk[gi]]; if (gr < 0) { kind = gk[gi]; break; } } } // 2026-11-26: 같은 그룹(예: 방랑상인·늪지 상인)은 장별 확률로 하나
    var ev = { kind: kind };
    if (kind === 'swampShop') ev.ids = rollPotions(data, rnd, plv);
    if (kind === 'crystalShop') ev.ids = rollCrystals(data, rnd, plv);
    if (kind === 'merc') { var mo = {}; ev.id = pickMerc(data, n, rnd, plv, mo); ev.star = mo.star; ev.price = mercPrice(data, ev.id, n, ev.star); }
    if (kind === 'mobs') rollMobs(data, n, rnd, plv, ev);
    if (kind === 'mimic') rollMimic(data, n, rnd, plv, ev);
    if (kind === 'dais') ev.tag = rollDais(data, rnd);
    if (kind === 'fairy') { ev.ids = []; var FY = V.fairy || {}; if ((FY.triggerAt || []).indexOf(n) >= 0) { var W = data.player ? perk(data, plv).shopGrade : null, tp = skillPool(data).filter(function (x) { return x.trigger && (!W || W[(x.grade || 1) - 1] > 0); }); // 2026-11-23: 플레이어 레벨 등급 확률로 (1레벨에 전설 안 나오게)
      while (ev.ids.length < (FY.count || 4) && tp.length) { var tw = tp.reduce(function (s, x) { return s + (W ? W[(x.grade || 1) - 1] : 1); }, 0), tr = rnd() * tw, ti = 0; while (ti < tp.length - 1 && (tr -= (W ? W[(tp[ti].grade || 1) - 1] : 1)) >= 0) ti++; ev.ids.push(tp.splice(ti, 1)[0].id); } if (ev.ids.length) return ev; } /* 2026-12-07 연계 유물 후보가 없으면 보통 후보로(등장 유물 3개로 줄여 1-2 요정이 빈 룰렛) */ // 연계 유물만
       for (var fi = 0; fi < ((V.fairy || {}).count || 4); fi++) { var fs0 = rollShop(data, rnd, plv, ev.ids.map(function (x) { return { id: x, level: 1 }; }), opts && opts.team); fs0 = fs0.filter(function (x) { return ev.ids.indexOf(x) < 0; }); /* 2026-12-07 같은 유물 두 칸 안 나오게(등장 유물 3개라 겹침) */ if (fs0.length) ev.ids.push(fs0[Math.floor(rnd() * fs0.length)]); } } // 요정: 겹치지 않는 유물 후보
    if (kind === 'campfire') { ev.stars = []; ev.ids = rollCampfire(data, rnd, plv, n, ev.stars); /* 2026-12-04 스테이지 줄로(예전엔 n을 안 넘겨 플레이어 레벨 줄을 써서 1스테이지에 전설, 사용자: "왜 1 스테이지에서 전설이나오냐?") */ ev.bonus = ev.ids.map(function (id) { return heroBonus(data, id, n, rnd, plv); }); }
    // 갈림길(2026-11-22): 이벤트 스테이지면 다른 이벤트 스테이지 하나를 더 뽑아 둘 중 고르게 해요. { kind: 'fork', options: [ev, ev2] } (정해 둔 판은 갈림길 없음)
    if (V.fork && !(opts && (opts.forceKind || opts.noFork)) && !(V.fixed && V.fixed[n]) && isEventStage(data, kind)) {
      var k2s = keys.filter(function (k) { return k !== kind && isEventStage(data, k); }), t2 = 0; k2s.forEach(function (k) { t2 += V.weights[k]; });
      if (k2s.length && t2 > 0) { var r2 = rnd() * t2, kind2 = k2s[0]; for (var i2 = 0; i2 < k2s.length; i2++) { r2 -= V.weights[k2s[i2]]; if (r2 < 0) { kind2 = k2s[i2]; break; } }
        var o2 = {}; for (var q in (opts || {})) o2[q] = opts[q]; o2.forceKind = kind2; return { kind: 'fork', options: [ev, rollEvent(data, n, rnd, plv, o2)] }; } }
    return ev;
  }
  // 몹 무리: drops가 있는 몹 1마리를 뽑고, 그 몹의 drops 칸을 실제 물건 키로 정해요 (ev.ids = [id], ev.drops = 칸 키들)
  // 몹 판: drops가 있는 몹 종류 하나를 뽑아 pack마리. ev.ids = 몹 id들, ev.drops[i] = i번째 몹이 든 전리품 키 배열(loot개)
  // 미믹 판(2026-11-26): ev.ids = 미믹 id들, ev.drops[i] = i번째 미믹을 잡으면 받는 키들 (g:골드, s:유물)
  function rollMimic(data, n, rnd, plv, ev) { var MM = data.events.mimic || {}, P = data.player, li = Math.max(0, (plv || 1) - 1), cnt = P && P.mimicCount ? P.mimicCount[Math.min(li, P.mimicCount.length - 1)] : 3, rew = stageReward(data, n, 0, null, plv);
    var nk = (plv || 1) >= (MM.kingFrom || 99) ? 1 : 0, nb = Math.min(cnt - nk, P && P.mimicBlue ? P.mimicBlue[Math.min(li, P.mimicBlue.length - 1)] : 0), nw = cnt - nk - nb; /* 갈색 nw, 파랑 nb, 왕관 nk 순서 */
    if (MM.kingUp > 0 && !nk && cnt > 0 && rnd() * 100 < MM.kingUp) { nk = 1; if (nw > 0) nw--; else nb--; } /* 2026-11-27 영구 강화: 왕관 미믹 확률(갈색부터 바뀜). 0이면 rnd를 안 써서 예전 판과 같음 */
    if (MM.blueUp > 0) { for (var bu = nw, j0 = 0; j0 < bu; j0++) if (rnd() * 100 < MM.blueUp) { nw--; nb++; } } /* 파랑 미믹 확률: 갈색마다 굴림 */
    ev.ids = []; ev.drops = []; ev.blue = []; for (var i = 0; i < cnt; i++) { var king = i >= nw + nb; ev.ids.push(king ? 'mimicKing' : 'mimic'); ev.blue.push(!king && i >= nw);
      if (king) { var sid = rollScroll(data, rnd, plv, []); ev.drops.push((sid ? ['s:' + sid] : []).concat(['g:' + Math.max(1, Math.round(rew * (MM.kingGold || 0.5)))])); } else ev.drops.push(['g:' + Math.max(1, Math.round(rew * ((i >= nw && MM.blueGold) || MM.gold || 0.3)))]); }
    return ev; }
  function rollMobs(data, n, rnd, plv, ev) { var M = (data.mobs || []).filter(function (m) { return m.drops && m.drops.length; }), MB = data.events.mobs || {}, rew = stageReward(data, n, 0, null), els = Object.keys(data.elements.names);
    ev.ids = []; ev.drops = []; if (!M.length) return ev; var m = M[Math.floor(rnd() * M.length)], got = [];
    for (var i = 0; i < (m.pack || 1); i++) { ev.ids.push(m.id); var bag = [];
      for (var j = 0; j < (m.loot || 1); j++) { var k = m.drops[Math.floor(rnd() * m.drops.length)], sid = k === 's' ? rollScroll(data, rnd, plv, got) : null; if (sid) got.push({ id: sid, level: 1 });
        bag.push(k === 'p' ? 'p:' + els[Math.floor(rnd() * els.length)] : k === 'm' ? 'm:' + (MB.mana || 1) : sid ? 's:' + sid : 'g:' + Math.max(1, Math.round(rew * (MB.gold || 0.5) * (0.7 + rnd() * 0.6)))); }
      ev.drops.push(bag); }
    return ev; }
  // 몹 무리 전리품 칸: 몹을 쓰러뜨렸으면(units: 전투 결과) 그 몹의 drops 칸 전부, 아니면 빈 배열. units가 없으면 전부
  // 진영 발판: pads = { 전장 칸 번호: 속성 }. 그 칸에 선 영웅은 전투 동안 그 진영이 더해져요(원래 진영 + 발판 진영 둘 다: 시너지·진영 조건 유물에 쳐요. 상성·속성 효과는 원래 진영)
  function padTeam(team, pads) { return !pads ? team : team.map(function (x) { var el = pads[x.slot]; if (!el) return x; var y = {}; for (var q in x) y[q] = x[q]; if (String(el).indexOf('r:') === 0) y.race2 = el.slice(2); else y.el2 = el; return y; }); } // 단상(2026-11-26): 'r:종족'이면 종족, 아니면 속성
  // 단상 1개 뽑기: 'r:beast' 같은 종족이나 'fire' 같은 속성. not을 주면 그것과 다른 걸 뽑아요(다시 돌리기)
  function rollDais(data, rnd, not) { var DS = (data.events && data.events.dais) || {}, K = DS.kinds || { race: 1, el: 1 }, rc = Object.keys(data.races || {}).filter(function (r) { return r !== 'monster'; }).map(function (r) { return 'r:' + r; }), el = Object.keys(data.elements.names);
    for (var tries = 0; tries < 20; tries++) { var pool = rnd() * ((K.race || 0) + (K.el || 0)) < (K.race || 0) ? rc : el, v = pool[Math.floor(rnd() * pool.length)]; if (v !== not) return v; } return v; }
  // 양탄자 칸 뽑기(2026-11-26): 우리 쪽 칸(battle.arena.pos 번호) 중 양탄자가 없는 칸에서 무작위. 모든 칸에 양탄자가 있을 때만 양탄자 칸 중 하나를 골라 덮어요(개수 제한 없음. 사용자: "빈슬롯 중에서 하고 없으면 있는 슬롯도 포함", "빈칸이 이렇게 많은데 왜?")
  function rollDaisCell(data, rnd, pads) { var n = data.battle.arena.pos.length, has = Object.keys(pads || {}).map(Number), pool = [], i;
    for (i = 0; i < n; i++) if (has.indexOf(i) < 0) pool.push(i);
    if (!pool.length) pool = has;
    return pool.length ? pool[Math.floor(rnd() * pool.length)] : 0; }
  function eventRerolls(data, plv, kind) { var P = data.player && ((kind === 'fairy' && data.player.fairyReroll) || data.player.eventReroll); /* 2026-11-27 kind 'fairy'면 요정 리셋(fairyReroll), 아니면 모닥불 */ return P ? P[Math.max(0, Math.min((plv || 1) - 1, P.length - 1))] : rerollMax(data, plv); } // 모닥불·요정 룰렛 리셋 횟수
  function daisRerolls(data, plv) { var P = data.player && data.player.daisReroll; return P ? P[Math.max(0, Math.min((plv || 1) - 1, P.length - 1))] : 0; }
  // 돈고블린 홀짝: 걸 골드(스테이지 n), 결과 판정. pick = 'odd' | 'even', roll = 1~6 같은 숫자
  // 돈고블린 룰렛(2026-11-26): 한 번 돌리는 값, 레벨별 횟수, 후보(골드 칸 = 낸 값 × goldWin)
  function grollCost(data, n, plv) { var G = data.events.groll || {}; return Math.max(1, Math.round(stageReward(data, n, 0, null, plv) * (G.cost || 1) * (1 - Math.min(90, G.costCut || 0) / 100))); } /* 2026-11-27 costCut: 영구 강화 비용 감소(최대 90%) */
  function grollSpins(data, plv) { var S = data.player && data.player.grollSpins; return S ? S[Math.max(0, Math.min((plv || 1) - 1, S.length - 1))] : 1; }
  // 후보(2026-11-26 별도 표): 영웅 heroes명 + 유물 skills개 + 골드 goldSlots칸(낸 값 × goldWin). 등급은 groll.grade[레벨]. rnd를 안 주면 스테이지·레벨로 고정 시드 → 같은 스테이지는 같은 구성
  function rollGroll(data, n, rnd, plv, owned) { var G = data.events.groll || {}, W = gradeRow(data, 'grollGrade', n, plv) || [1, 1, 1, 1], out = [];
    rnd = rnd || makeRng(n * 7919 + (plv || 1) * 104729 + 17);
    function pickG() { var t = W.reduce(function (a, b) { return a + b; }, 0), x = rnd() * t; for (var k = 0; k < W.length; k++) { x -= W[k]; if (x < 0) return k + 1; } return 1; }
    var PL0 = data.recruit.pool, hs = data.heroes.filter(function (h) { return !h.mob && h.art !== false && (!PL0 || !PL0.length || PL0.indexOf(h.id) >= 0); });
    for (var i = 0; i < (G.heroes || 0) && hs.length; i++) { var g = pickG(), c = []; for (var d = 0; d < 4 && !c.length; d++) c = hs.filter(function (h) { return Math.abs((h.grade || 1) - g) === d; }); var h = c[Math.floor(rnd() * c.length)]; hs.splice(hs.indexOf(h), 1); var gs = g > hs.concat([h]).reduce(function (m, x) { return Math.max(m, x.grade || 1); }, 1) ? 1 + g - (h.grade || 1) : 1; out.push('h:' + h.id + (gs > 1 ? ':' + gs : '')); } /* 2026-12-07 시작 등급에 없는 등급이면 합성된 채로 */
    var sk = skillPool(data).filter(function (x) { return canTake(data, owned || [], x.id, 999); });
    for (var j = 0; j < (G.skills || 0) && sk.length; j++) { var g2 = pickG(), c2 = []; for (var d2 = 0; d2 < 4 && !c2.length; d2++) c2 = sk.filter(function (x) { return Math.abs((x.grade || 1) - g2) === d2; }); var s = c2[Math.floor(rnd() * c2.length)]; sk.splice(sk.indexOf(s), 1); out.push('s:' + s.id); }
    var gold = grollCost(data, n, plv) * (G.goldWin || 2); for (var q = 0; q < (G.goldSlots || 0); q++) out.push('g:' + gold);
    return out; }
  function oddEvenBet(data, n) { var O = data.events.oddeven || {}; return Math.max(1, Math.round(stageReward(data, n, 0, null) * (O.bet || 1))); }
  function oddEvenResult(data, n, pick, roll, k) { var bet = oddEvenBet(data, n) * Math.max(1, Math.min(k || 1, (data.events.oddeven || {}).maxBets || 1)), win = (roll % 2 === 1 ? 'odd' : 'even') === pick; return { bet: bet, win: win, gain: win ? bet * ((data.events.oddeven || {}).win || 2) - bet : -bet }; }
  function mobLoot(st, units) { var out = []; if (!st.event || !st.event.drops) return out; // 쓰러뜨린 몹(units: 전투 결과)이 든 전리품을 모두. units가 없으면 전부
    st.team.forEach(function (u, i) { var dead = !units || units.some(function (x) { return x.side === 'E' && x.slot === u.slot && !x.alive && !x.escaped; }); if (dead) out = out.concat(st.event.drops[i] || []); }); return out; }
  // 모닥불: 영웅 count명이 둘러앉아 있어요. 말풍선을 누르면 룰렛이 돌아 그중 1명이 동료가 돼요(전투 없음). 등급은 플레이어 레벨 확률(atStart면 레벨 1 확률)
  function rollCampfire(data, rnd, plv, gn, stars) { /* stars를 주면 ids와 짝인 합성 단계를 채워요(2026-12-07) */ var CF = data.events.campfire, out = [], cn = data.player && data.player.campfire ? perk(data, plv).campfire : CF.count; for (var i = 0; i < cn; i++) { var co = {}; out.push(pickHeroByGrade(data, rnd, gradeLvOf(data, gn, plv), out, null, co)); if (stars) stars.push(co.star); } return out; /* gn = 스테이지(2026-11-27) */ }
  function campfireAtStart(data) { var CF = data.events && data.events.campfire; return !!(CF && CF.atStart) && (data.events.off || []).indexOf('campfire') < 0; }
  // 합류 영웅(2026-11-27): 적을 더하지 않고, 그 판 적(분노 0) 중 1명을 등급 무게(player.mercGrade[레벨], 업그레이드 +%)로 뽑아요 (사용자: "합류 확률이라는 게 적 중에서 등급별 합류될 대상을 타깃하는 그 확률로")
  function pickMerc(data, n, rnd, plv, out) { out = out || {}; out.star = 1; /* out.star = 합성 단계(2026-12-07) */ var W = gradeRow(data, 'mercGrade', n, plv) || [1, 1, 1, 1], C = stageTeam(data, n, null, 0, plv).team.filter(function (u) { return !u.mob && !heroById(data, u.id).mob; });
    if (!C.length) return pickHeroByGrade(data, rnd, gradeLvOf(data, n, plv), null, 'mercGrade', out); var w = C.map(function (u) { return W[heroGradeAt(data, u.id, u.tierUp) - 1] || 0; }), tot = w.reduce(function (a, b) { return a + b; }, 0), pick = function (u) { out.star = u.tierUp || 1; return u.id; }; if (!tot) return pick(C[Math.floor(rnd() * C.length)]);
    var x = rnd() * tot; for (var i = 0; i < C.length; i++) { x -= w[i]; if (x < 0) return pick(C[i]); } return pick(C[C.length - 1]); }
  function mercPrice(data, id, n, star) { var M = data.events.merc; return Math.round(M.price * heroGradeAt(data, id, star) * Math.pow(data.shop.priceGrowth, n) * (1 - Math.min(90, M.costCut || 0) / 100)); } /* 2026-11-27 costCut: 업그레이드 비용 감소 */ // 등급이 높을수록 비싸요
  // 방랑상인 진열: [{ type: 's'|'h', id, gold, mana, price, cur: 'gold'|'mana' }]. 값은 원래 값 × discount, 최소 minPrice (재화는 하나만)
  // owned(가진 스킬)를 주면 가진 스킬은 등급업 값으로 쳐요. price는 그 재화의 값이에요
  function merchantOff(data, plv) { var P = data.player, M = data.events.merchant; return P && P.merchantOff ? P.merchantOff[Math.max(0, Math.min((plv || 1) - 1, P.merchantOff.length - 1))] : Math.round((1 - (M.discount != null ? M.discount : (M.priceMul || 1))) * 100); } // 방랑상인 할인율(%)
  function merchantPrice(data, v, plv) { var M = data.events.merchant, d = 1 - merchantOff(data, plv) / 100; return v > 0 ? Math.max(M.minPrice || 1, Math.round(v * d)) : 0; }
  function rollMerchant(data, n, rnd, plv, owned) { var M = data.events.merchant, out = [], PL = data.player, li = Math.max(0, (plv || 1) - 1), nH = PL && PL.merchantHeroes ? PL.merchantHeroes[Math.min(li, PL.merchantHeroes.length - 1)] : M.heroes, nS = PL && PL.merchantSlots ? PL.merchantSlots[Math.min(li, PL.merchantSlots.length - 1)] - nH : M.skills; /* 2026-11-26: 상품 수가 플레이어 레벨 따라 */
    var sk = skillPool(data).filter(function (x) { return (x.grade || 1) >= M.minGrade && canTake(data, owned || [], x.id, 999); }).map(function (x) { return x.id; });
    for (var i = 0; i < nS && sk.length; i++) { var id = sk.splice(Math.floor(rnd() * sk.length), 1)[0], bp = skillBuyPrice(data, id, n, owned || []);
      out.push({ type: 's', id: id, base: bp.gold || bp.mana, cur: bp.gold > 0 ? 'gold' : 'mana' }); }
    var gotH = [];
    for (var j = 0; j < nH; j++) { var ho = {}, hid = pickHeroByGrade(data, rnd, gradeLvOf(data, n, plv), gotH, 'merchantHeroGrade', ho); gotH.push(hid);
      out.push({ type: 'h', id: hid, star: ho.star, base: Math.round(M.heroPrice * heroGradeAt(data, hid, ho.star) * Math.pow(data.shop.priceGrowth, n)), cur: 'gold' }); } /* 2026-12-07 star = 합성 단계, 값은 합성까지 친 등급 */ // 상인은 레벨 +2 확률로 조금 더 좋은 영웅
    // 2026-11-26: 상품마다 할인율이 달라요(최대 = 레벨 할인율). offMin×최대 ~ 최대 사이 offStep 단위, 한 개는 꼭 최대 ("UP TO 50%")
    var mx = merchantOff(data, plv), st = M.offStep || 5, lo = Math.min(mx, Math.ceil(mx * (M.offMin != null ? M.offMin : 0.5) / st) * st + (M.offMinAdd || 0)), top = out.length ? Math.floor(rnd() * out.length) : -1;
    out.forEach(function (it, k) { var o = k === top ? mx : Math.min(mx, lo + st * Math.floor(rnd() * (Math.floor((mx - lo) / st) + 1))), p = it.base > 0 ? Math.max(M.minPrice || 1, Math.round(it.base * (1 - o / 100))) : 0;
      it.off = o; it.price = p; it.gold = it.cur === 'gold' ? p : 0; it.mana = it.cur === 'mana' ? p : 0; });
    return out; }
  function merchantNoBattle(data) { var M = data.events && data.events.merchant; return !!(M && M.battle === false); }
  // 보물상자 보상: frac = 입힌 피해 / 최대 체력(0~1), bell = 울린 횟수. 반환 { tier(넘은 칸 수), gold, mana, scroll(두루마리 개수), next(다음 칸 at, 없으면 null) }
  function chestGrade(data, plv) { var P = data.player, CH = data.events.chest; if (!CH.grades || !P || !P.chestGrade) return null; return Math.max(1, Math.min(CH.grades.length, P.chestGrade[Math.max(0, Math.min((plv || 1) - 1, P.chestGrade.length - 1))])); } // 보물상자 등급(1~3), 표가 없으면 null
  function chestTiers(data, plv) { var g = chestGrade(data, plv); return g ? data.events.chest.grades[g - 1].tiers : data.events.chest.tiers; }
  function chestReward(data, n, bell, frac, plv) { var CH = data.events.chest, CB = CH.bell || {}, G = chestGrade(data, plv), mul = G ? 1 : 1 + (CB.reward || 0) * (bell || 0), base = stageReward(data, n, 0, null), out = { tier: 0, gold: 0, mana: 0, scroll: 0, next: null, tiers: 0 };
    var TT = chestTiers(data, plv); out.tiers = TT.length; TT.forEach(function (T) { if (frac + 1e-9 >= T.at) { out.tier++; out.gold += (T.gold || 0) * base * mul;
        if (T.mana) out.mana += Math.max(T.mana, Math.floor(T.mana * mul)); if (T.scroll) out.scroll += Math.max(T.scroll, Math.floor(T.scroll * mul)); }
      else if (out.next == null) out.next = T.at; });
    out.gold = Math.round(out.gold); return out; }
  // 두루마리 1장: 상점 등급 확률로 스킬 하나 (가질 수 있는 것 중에서)
  function rollScroll(data, rnd, plv, owned, team) { var ids = rollShop(data, rnd, plv, owned || [], team); return ids.length ? ids[Math.floor(rnd() * ids.length)] : null; }
  // 이 스테이지에서 울릴 수 있는 최대 횟수: 전장 빈자리만큼 (적이 이미 5명이면 0)
  // ev: 그 판 이벤트. 용병은 적 1명을 차지하니 빈자리에서 빼요
  function bellMax(data, n, ev) { if (ev && ev.kind === 'chest' && data.events.chest.grades) return 0; return data.bell ? data.bell.max : 0; } // 어느 판이든 max번 (적은 5명을 넘어도 돼요)
  // 스테이지 n(0부터)의 적 레벨. levelStep이 숫자면 스테이지마다 그만큼, 배열이면 챕터별 오름폭 [1장, 2장, 3장]
  // 시작 덤 영웅: recruit.startExtra명, 플레이어 1레벨 등급 확률로 (have와 겹치지 않게). 화면도 새 판 시작 때 이걸 써요
  function startExtras(data, rnd, have, stars) { var out = []; for (var i = 0; i < (data.recruit.startExtra || 0); i++) { var xo = {}; out.push(pickHeroByGrade(data, rnd, 1, (have || []).concat(out), null, xo)); if (stars) stars.push(xo.star); } return out; } /* stars = 합성 단계(2026-12-07) */
  // 레벨업 선택지 후보: hero = 가진 영웅 id 중 무작위, relic = 가진 유물 중 최고 등급이 아닌 것 무작위 (없으면 null)
  // 레벨업 보상 종류: 새 레벨(lv)마다 levelPick을 번갈아 1개. 그 종류에 후보가 없으면 다른 종류, 둘 다 없으면 null
  function levelPickKind(data, lv, units, owned) { var P = data.player.levelPick || []; for (var i = 0; i < P.length; i++) { var k = P[(lv + i) % P.length]; if (levelPickRoll(data, function () { return 0; }, k, units, owned) != null) return k; } return null; }
  function levelPickRoll(data, rnd, kind, units, owned) { var L;
    if (kind === 'hero') { L = (units || []).filter(function (u) { return !heroById(data, u.id).mob; }).map(function (u) { return u.id; }); }
    else if (kind === 'skill') { L = (units || []).filter(function (u) { return unitSkills(data, u)[0].lv < ((data.transcend || {}).maxLv || 5); }).map(function (u) { return u.uid; }); } // 스킬: 개체 uid
    else { L = (owned || []).filter(function (s) { return canTake(data, owned, s.id, 999); }).map(function (s) { return s.id; }); }
    return L.length ? L[Math.floor(rnd() * L.length)] : null; }
  // 캐릭터 강화(=초월 강화): 그 개체의 기본 스킬 레벨 +1 (초월 승급과 같은 칸 u.tr[자기 id])
  function skillUp(data, units, uid) { var u = (units || []).filter(function (x) { return x.uid === uid; })[0]; if (!u) return false; u.tr = u.tr || {}; u.tr[u.id] = (u.tr[u.id] || 0) + 1; return true; }
  function heroLevel(data, plv) { var C = data.campaign; return C.heroLv === 'player' ? (plv || 1) + (C.heroLvPlus || 0) : data.startLevel; } // 내 영웅 레벨(= HUD에 보이는 플레이어 레벨)
  function stageLevel(data, n) { var C = data.campaign, S = C.levelStep, lv = 1; if (C.enemyLv) return C.enemyLv[Math.min(n, C.enemyLv.length - 1)]; // 2026-11-22: 적 레벨 표(보이는 레벨 = 실제 세기)
    if (typeof S === 'number') lv += n * S; else for (var i = 0; i < n; i++) lv += S[Math.min(Math.floor(i / C.perChapter), S.length - 1)];
    return Math.round(lv + (C.walls.indexOf(n) >= 0 ? C.wallBonus : 0)); }
  // 종 효과: k번째 울림은 tiers[k-1]에서 하나 (스테이지·레벨로 정해져요)
  function bellFx(data, n, bell, plv) { var BL = data.bell, out = []; if (!BL || !BL.tiers) return out;
    for (var k = 0; k < (bell || 0) && k < BL.tiers.length; k++) { var r = makeRng(n * 977 + 53 + (plv || 1) * 7919 + k * 131), L = BL.tiers[k]; r(); out.push(L[Math.floor(r() * L.length)]); } return out; }
  function stageTeam(data, n, ev, bell, plv) { plv = plv || 1; var RS = (data.runSeed || 0) % 100003 * 104729; /* 2026-12-09 판마다 다른 적 팀: data.runSeed(새 판을 시작할 때 정함)를 섞음. 같은 판 안에서는 그대로(사용자: "다르게 규칙해. 영웅많은데 왜..") */ bell = Math.max(0, Math.min(bell || 0, bellMax(data, n, ev)));
    var C = data.campaign, R = data.recruit, lv = stageLevel(data, n);
    var mercN = 0 /* 2026-11-27 합류 영웅은 적 중에서 고름(더하지 않음) */, base = fromTable(R.enemyCount, n), cnt = Math.min(R.fieldSlots, base + mercN) - mercN + (data.bell ? data.bell.enemy * bell : 0), rnd = makeRng(n * 977 + 13 + plv * 7919 + RS);
    // 적 영웅: 플레이어 레벨의 등급 확률(player.heroGrade)로 한 명씩 뽑아요. 같은 스테이지·레벨이면 늘 같은 적, 종으로 늘어난 적은 뒤에 붙어요
    var bfx = (ev && (ev.kind === 'mobs' || ev.kind === 'chest')) ? [] : bellFx(data, n, bell, plv), BFX = (data.bell && data.bell.fx) || {}, bv = function (k) { return (BFX[k] || {}).v || 0; }, bhas = function (k) { return bfx.indexOf(k) >= 0; };
    var baseCnt = cnt; if (bhas('more')) cnt += bv('more');
    var picks = [], pst = []; for (var pi = 0; pi < cnt; pi++) { var po = {}; picks.push(pickHeroByGrade(data, rnd, gradeLvOf(data, n, plv) + ((C.diff || {}).gradeShift || 0), picks, 'enemyGrade', po)); pst.push(po.star); } /* pst = 합성 단계(2026-12-07) */ /* 2026-11-27 적 등급 = 스테이지 줄 + 난이도 */ /* 2026-11-27 제약: 적 등급만 앞당김 */ if (n === 0 && C.firstEnemy && picks.length) { picks[0] = C.firstEnemy; pst[0] = 1; } // 1-1 적 고정
    if (bhas('elite')) { var topG = picks.reduce(function (g, id, i) { return Math.max(g, heroGrade(data, id) + (pst[i] || 1) - 1); }, 1), eg = Math.min(4, topG + 1), PL0e = data.heroes.filter(function (h) { return h.art !== false && !h.mob && (!data.recruit.pool || !data.recruit.pool.length || data.recruit.pool.indexOf(h.id) >= 0); }), topE = PL0e.reduce(function (m, h) { return Math.max(m, h.grade || 1); }, 1), eg0 = Math.min(eg, topE), PL = data.heroes.filter(function (h) { return h.art !== false && (h.grade || 1) === eg0 && picks.indexOf(h.id) < 0 && (!data.recruit.pool || !data.recruit.pool.length || data.recruit.pool.indexOf(h.id) >= 0); }); /* 2026-12-04 정예도 등장 풀 안에서 */
      if (PL.length) { picks.push(PL[Math.floor(rnd() * PL.length)].id); pst.push(1 + eg - eg0); } } /* 2026-12-07 정예: 시작 등급에 없는 등급이면 가장 높은 시작 등급을 합성된 상태로 (사용자: "네, 붙여요") */
    var em = C.heroLv === 'player' ? C.enemyMul : C.enemyMul * Math.min(1, C.earlyMul + n * C.earlyRamp); // 영웅 레벨 = 플레이어 레벨이면 숨은 초반 배율 없음 // 초반 적은 약하게 시작해서 점점 원래 세기로
    if (n === 0 && C.firstEnemyMul) em *= C.firstEnemyMul; em *= (C.stageMul || [])[n] || 1; /* 2026-12-09 스테이지별 적 체력·공격 배율(사용자: "난이도부터") */ // 1-1은 시작 영웅 혼자서도 이기게
    var m = { hp: em, atk: em }, boss = isBoss(data, n);
    var starUp = function (u, st) { var gr = heroGrade(data, u.id); u.star = st; u.tierUp = st; u.mul = { hp: u.mul.hp * starMul(data, st, gr), atk: u.mul.atk * starArr(data, st, 'atkMul', gr) }; }; /* 2026-12-07 합성된 적: 합성 배율만큼 (화면·봇 같은 식) */
    // 자리·레벨은 따로 굴려요(2026-11-23): 종으로 적이 늘어도 있던 적의 자리·레벨이 그대로. 자리: 뽑힌 순서대로 차례로 앉혀요(종으로 적이 늘어도 먼저 있던 적의 자리가 안 바뀌게). 용병은 늘 4번 자리
    var AP = data.battle.arena, FC = AP.frontCells || [0, 1, 2], MC = AP.midCells || [3, 4, 5], BC = AP.backCells || [6, 7, 8, 9, 10], rndP = makeRng(n * 977 + 61 + plv * 7919 + RS), rndL = makeRng(n * 977 + 67 + plv * 7919 + RS), shuf = function (L) { L = L.slice(); for (var q = L.length - 1; q > 0; q--) { var j = Math.floor(rndP() * (q + 1)), tq = L[q]; L[q] = L[j]; L[j] = tq; } return L; }, frontOrd = shuf(FC), midOrd = shuf(MC), backOrd = shuf(BC);
    var usedSlots = (mercN || (ev && ev.kind === 'goblin')) ? [4] : [], team = picks.map(function (id) { var rg = heroById(data, id).range, order = (rg === 'long' || rg === 'far') ? (AP.lines ? backOrd.concat(midOrd, frontOrd) : midOrd.concat(backOrd, frontOrd)) : frontOrd.concat(midOrd, backOrd); // 2026-11-23: 사거리 1~2칸은 앞 1~2줄, 3~4칸은 3~4줄에서 무작위, 그 줄이 차면 다음 줄
      var s = order.filter(function (q) { return usedSlots.indexOf(q) < 0; })[0]; usedSlots.push(s); var sp = lv >= 3 ? C.enemyLvSpread || 0 : 0; return { id: id, level: Math.max(1, lv + (sp ? Math.floor(rndL() * (2 * sp + 1)) - sp : 0)), slot: s, mul: m }; }); // 적마다 레벨이 조금씩 달라요
    if (boss) { var b = team.slice(0, baseCnt).reduce(function (x, y) { return y.slot < x.slot ? y : x; }); b.boss = true; if (C.bossLvPlus != null) b.level = lv + C.bossLvPlus; else b.mul = { hp: C.bossHp * em, atk: C.bossAtk * em }; } // 보스: 레벨이 더 높아요(보이는 차이)
    team.forEach(function (u, i) { if ((pst[i] || 1) > 1) starUp(u, pst[i]); });
    var ES = C.enemySkills, ecount = 0, eskills = [];
    if (ES) { ES.table.forEach(function (x) { if (n >= x.from) ecount = x.count; }); if (boss && ecount) ecount += ES.bossExtra || 0;
      var sids = skillPool(data).map(function (x) { return x.id; }), rndS = makeRng(n * 977 + 29 + plv * 7919 + RS); // 적 스킬은 따로 굴려요: 종으로 적이 늘어도 스킬이 바뀌지 않게
      for (var k = sids.length - 1; k > 0; k--) { var r2 = Math.floor(rndS() * (k + 1)), t2 = sids[k]; sids[k] = sids[r2]; sids[r2] = t2; }
      eskills = sids.slice(0, Math.min(ecount + (data.bell && data.bell.skill || 0) * bell + (bhas('relic') ? bv('relic') : 0), data.skills.slots)).map(function (id) { return { id: id, level: data.skills.gradeUp ? 1 : Math.min(data.skills.maxLevel, 1 + Math.floor(n / ES.levelEvery)) }; }); } // 적 스킬은 태생 등급 그대로
    if (ev && ev.kind === 'mobs') return { n: n, name: stageName(data, n), level: lv, boss: false, wall: false, skills: [], event: ev, bell: 0, // 몹 무리 판: 적 스킬·종 없음
      team: ev.ids.map(function (id, i) { var hm = ((data.events.mobs || {}).hp || 1) * (heroById(data, id).hpMul || 1); return { id: id, level: lv, slot: i, mul: { hp: em * hm, atk: em }, mob: true, drop: ev.drops[i] || [] }; }) };
    if (ev && ev.kind === 'mimic') { var MS = (data.events.mimic || {}).slots || [0, 1, 2, 3], MC = { w: 0, b: 0, k: 0 }; return { n: n, name: stageName(data, n), level: lv, boss: false, wall: false, skills: [], event: ev, bell: 0, /* 미믹 판: 적 스킬·종 없음, 공격력 0 */
      team: ev.ids.map(function (id, i) { var k = id === 'mimicKing' ? 'k' : ev.blue && ev.blue[i] ? 'b' : 'w', sl = Array.isArray(MS) ? MS[i] : (MS[k] || [])[MC[k]++]; /* 예전 저장(ev.blue 없음)은 모두 갈색 자리 */
        return { id: id, level: lv, slot: sl != null ? sl : i, mul: { hp: em * (k === 'b' ? (data.events.mimic.blueHp || 1) : 1), atk: 0 }, mob: true, blue: k === 'b', drop: ev.drops[i] || [] }; }) }; }
    if (ev && ev.kind === 'chest') { // 보물상자 판: 상자 1마리만, 적 스킬 없음. 종을 울릴 때마다 체력이 늘어요
      var CB = data.events.chest.bell || {}, CG = chestGrade(data, plv), hm = CG ? data.events.chest.grades[CG - 1].hp : 1 + (CB.hp || 0) * bell;
      return { n: n, name: stageName(data, n), level: lv, boss: false, wall: false, team: [{ id: 'chest', level: lv, slot: 3, /* 2026-11-24: 가운데 줄 가운데(화면 5번 칸) */ mul: { hp: em * hm, atk: 0 }, mob: true }], skills: [], event: ev, bell: bell }; }
    var EQ = data.equip, eqN = EQ && EQ.enabled && EQ.enemyCount ? fromTable(EQ.enemyCount, n) : 0; if (eqN > 0) { var rndQ = makeRng(n * 977 + 83 + plv * 7919 + RS), eW = gradeRow(data, 'equipGrade', n, plv) || [1, 0, 0, 0], eT = eW.reduce(function (a, b) { return a + b; }, 0); /* 2026-12-15 적 장비: 스테이지 따라 늘고 무작위(사용자: "스테이지 따라 늘리고 무작위로 껴줘") */
      team.forEach(function (u) { if (heroById(data, u.id).mob) return; u.eq = []; for (var qi = 0; qi < Math.min(eqN, EQ.slots || 3); qi++) { var r = rndQ() * eT, g = 1; for (var k = 0; k < eW.length; k++) { r -= eW[k]; if (r < 0) { g = k + 1; break; } } u.eq.push({ id: EQ.list[Math.floor(rndQ() * EQ.list.length)].id, grade: g }); } }); }
    var rndB = makeRng(n * 977 + 41 + plv * 7919 + RS); team.forEach(function (u) { u.bonus = heroBonus(data, u.id, n, rndB, plv); if (bhas('haste')) u.spd = 1 + bv('haste'); if (bhas('energy')) u.energy = bv('energy'); if (bhas('endure')) u.endure = 1;
      if (bhas('rage') || bhas('tough')) u.mul = { hp: (u.mul.hp || 1) * (1 + (bhas('tough') ? bv('tough') : 0)), atk: (u.mul.atk || 1) * (1 + (bhas('rage') ? bv('rage') : 0)) }; });
    if (bhas('star') && team.length) { var sU = team[Math.floor(rndB() * team.length)], sg = gradeMul(data, 1 + bv('star'), heroGrade(data, sU.id)) / gradeMul(data, 1, heroGrade(data, sU.id)); sU.star = 1 + bv('star'); sU.mul = { hp: sU.mul.hp * sg, atk: sU.mul.atk * starArr(data, sU.star, 'atkMul', heroGrade(data, sU.id)) }; } // 정예: 무작위 적 1명 별 +1 (2026-11-23) // 따로 굴려요: 종으로 적이 늘어도 있던 덤은 그대로
    // 2026-11-26 늪 칸(2장): 적 쪽 칸 cells개(+분노 '늪 확장'). 적이 선 칸에서 먼저 골라요(빈 늪은 뜻이 없어서). 늪에 선 적은 살아 있는 every초마다 공격력 +amount(최대 없음, 2026-11-27 계단식)
    var SW = C.swamp, swamp = []; if (SW && team.length) { var rndW = makeRng(n * 977 + 71 + plv * 7919 + RS), occ = team.map(function (u) { return u.slot; }), nW = (SW.cells || 0) + (bhas('swamp') ? bv('swamp') : 0);
      for (var wi = occ.length - 1; wi > 0; wi--) { var wj = Math.floor(rndW() * (wi + 1)), wt = occ[wi]; occ[wi] = occ[wj]; occ[wj] = wt; }
      swamp = occ.slice(0, nW); team.forEach(function (u) { if (swamp.indexOf(u.slot) >= 0) { u.swamp = SW.amount != null ? SW.amount : SW.perSec; u.swampE = SW.every || 0; } }); }
    if (ev && ev.kind === 'goblin') team.push({ id: 'goblin', level: lv, slot: 4, mul: m, mob: true });
    if (ev && ev.kind === 'merc') { var mu = team.filter(function (u) { return u.id === ev.id; })[0]; if (mu) mu.merc = true; } /* 2026-11-27 그 적이 합류 영웅(못 찾으면 표시 없음) */
    return { n: n, name: stageName(data, n), level: lv, boss: boss, wall: C.walls.indexOf(n) >= 0, team: team, skills: eskills, event: ev || null, bell: bell, bellFx: bfx, curse: bhas('curse') ? bv('curse') : 0, swamp: swamp, crystalMore: bhas('crystal') ? bv('crystal') : 0 };
  }
  // 영웅 덤(2026-11-18): 이 영웅을 얻으면 같이 받는 보상. null | { type: 's', id }(유물) | { type: 'g'|'m', amt }. 등급이 낮을수록 잘 붙어요
  function heroBonus(data, id, n, rnd, plv) { var B = data.heroBonus; if (!B || rnd() >= (B.chance[heroGrade(data, id)] || 0)) return null;
    var K = B.kinds, tot = K.s + K.g + K.m, r = rnd() * tot;
    if (r < K.s) { var sid = rollScroll(data, rnd, plv, []); if (sid) return { type: 's', id: sid }; r = K.s; }
    if (r < K.s + K.g) return { type: 'g', amt: Math.max(1, Math.round(data.campaign.reward.base * Math.pow(data.campaign.reward.growth, n) * B.gold)) };
    return { type: 'm', amt: B.mana }; }
  // 상점·적·상인이 고를 수 있는 스킬 목록 (연계 스킬은 skills.triggerOn일 때만)
  function skillPool(data) { var PL = data.skills.pool; return data.skills.list.filter(function (x) { return (!x.trigger || data.skills.triggerOn) && (!PL || !PL.length || PL.indexOf(x.id) >= 0); }); } /* 2026-12-04 skills.pool: 등장 유물을 이 목록으로 좁힘(시험용, 없으면 전부) */
  function skillById(data, id) { var L = data.skills.list; for (var i = 0; i < L.length; i++) if (L[i].id === id) return L[i]; return null; }
  function skillPrice(data, id, cleared) { return Math.round(skillById(data, id).price * Math.pow(data.shop.priceGrowth, cleared)); }
  // 상점에서 이 스킬을 살 때 드는 마나스톤 (꺼져 있으면 0)
  // owned(가진 스킬 목록)를 주면, 이미 가진 스킬은 등급업한 뒤의 등급으로 쳐요
  function skillManaPrice(data, id, owned) { var MN = data.mana; if (!MN || !MN.enabled) return 0; var o = (owned || []).filter(function (x) { return x.id === id; })[0];
    return MN.skillCost[o ? Math.min(data.skills.maxGrade || 4, skillGradeNow(data, o) + 1) : skillGrade(data, id)] || 0; }
  // 상점 구매 가격 { gold, mana }. mana.exclusive면 둘 중 하나만 0이 아니에요 (희귀·전설은 마나스톤만, 나머지는 골드만)
  function skillBuyPrice(data, id, cleared, owned) { var mp = skillManaPrice(data, id, owned);
    if (mp > 0 && data.mana && data.mana.exclusive) return { gold: 0, mana: mp };
    return { gold: skillPrice(data, id, cleared), mana: mp }; }
  function refreshPrice(data, n) { return Math.round(data.shop.refresh * Math.pow(data.shop.refreshGrowth, n)); }
  // 상점 진열: 스킬 목록에서 겹치지 않게 stock개
  // plv(플레이어 레벨)를 주면 그 레벨의 등급 확률(player.shopGrade)로 등급을 먼저 뽑고, 그 등급 안에서 골라요
  // shop.rows가 있으면 두 줄 진열: 골드로 사는 물건 rows.gold개 + 마나스톤으로 사는 물건 rows.mana개 (반환 배열은 골드 줄이 앞)
  // owned(가진 스킬)를 주면 등급업 뒤 가격으로 줄을 나누고, 최고 등급인 스킬은 빼요
  // team: 내 영웅 id 목록(선택). 그 영웅들 태그에 맞는 유물이 더 잘 나와요 (shop.tagBoost: 맞는 영웅 1명마다 뽑힐 확률 +배)
  function tagFit(data, id, team) { var d0 = skillById(data, id), tg = d0 && d0.tag; if (!tg || !team || !team.length) return 0; var k = tg.race != null ? 'race' : tg.job != null ? 'job' : 'el', v = tg[k]; if (v === '*') return 0; var vs = [].concat(v);
    return team.filter(function (hid) { var h = heroById(data, hid); return h && vs.indexOf(h[k]) >= 0; }).length; }
  function rollShop(data, rnd, plv, owned, team, gn) { var SR = data.shop.rows; if (SR) return rollShopRows(data, rnd, plv, owned || [], team, gn); /* gn = 스테이지(2026-11-27) */
    var ids = skillPool(data).map(function (x) { return x.id; }), out = [], W = plv && data.player ? gradeRow(data, 'shopGrade', gn, plv) : null;
    while (out.length < Math.min(data.shop.stock, ids.length) && ids.length) {
      var cand = ids;
      if (W) { var byG = {}; ids.forEach(function (id) { var g = skillGrade(data, id); (byG[g] = byG[g] || []).push(id); });
        var tot = 0, g2; for (g2 = 1; g2 <= 4; g2++) if (byG[g2]) tot += W[g2 - 1] || 0;
        if (tot > 0) { var r = rnd() * tot; for (g2 = 1; g2 <= 4; g2++) { if (!byG[g2]) continue; r -= W[g2 - 1] || 0; if (r < 0) { cand = byG[g2]; break; } } } }
      var id = cand[Math.floor(rnd() * cand.length)]; out.push(id); ids.splice(ids.indexOf(id), 1); } return out; }
  // 상점 영웅 칸: [{ id, price }] heroes개. 등급 확률은 플레이어 레벨(heroGrade 표), 서로 겹치지 않아요
  function rollShopHeroes(data, rnd, plv, n) { var S = data.shop, out = [], got = [];
    for (var i = 0; i < (S.heroes || 0); i++) { var so = {}, id = pickHeroByGrade(data, rnd, gradeLvOf(data, n, plv), got, null, so); if (!id) break; got.push(id); out.push({ id: id, star: so.star, price: Math.round((S.heroPrice || 110) * heroGradeAt(data, id, so.star) * Math.pow(S.priceGrowth, n || 0)) }); }
    return out; }
  function rollShopRows(data, rnd, plv, owned, team, gn) { var TB = data.shop.tagBoost || 0; var SR = data.shop.rows, W = plv && data.player ? gradeRow(data, 'shopGrade', gn, plv) : null, out = [];
    var all = skillPool(data).map(function (x) { return x.id; }).filter(function (id) { return canTake(data, owned, id, 999); });
    function target(id) { var o = owned.filter(function (x) { return x.id === id; })[0]; return o ? Math.min(data.skills.maxGrade || 4, skillGradeNow(data, o) + 1) : skillGrade(data, id); }
    [["gold", false], ["mana", true]].forEach(function (row) { var pool = all.filter(function (id) { return (skillBuyPrice(data, id, 0, owned).mana > 0) === row[1]; });
      var nRow = row[0] === 'gold' && plv && data.player && data.player.shopSlots ? perk(data, plv).shopSlots : (SR[row[0]] || 0); for (var k = 0; k < nRow && pool.length; k++) { var tot = 0, ws = pool.map(function (id) { var w = (W ? (W[target(id) - 1] || 0) : 1) * (1 + TB * tagFit(data, id, team)); tot += w; return w; }); if (!tot) { ws = pool.map(function () { return 1; }); tot = pool.length; } var x = rnd() * tot, j = 0; // 2026-11-23: 확률 0인 등급은 안 나와요(예전 +1 때문에 1레벨에도 전설이 나왔어요)
        while (j < pool.length - 1 && (x -= ws[j]) >= 0) j++; out.push(pool.splice(j, 1)[0]); } });
    return out; }
  // ───── 플레이어 레벨 ─────
  // xp(누적 경험치) → { level, cur(이번 레벨에서 쌓인 양), need(다음 레벨까지 필요한 양, 최고 레벨이면 0) }
  function playerLevel(data, xp) { var P = data.player, lv = 1, left = xp || 0;
    while (lv - 1 < P.need.length && left >= P.need[lv - 1]) { left -= P.need[lv - 1]; lv++; }
    return { level: lv, cur: lv - 1 < P.need.length ? left : 0, need: lv - 1 < P.need.length ? P.need[lv - 1] : 0, max: lv - 1 >= P.need.length }; }
  // 레벨 효과: { field 전장 칸, skillSlots 스킬 칸, shopGrade 등급 가중치 }
  function perk(data, lv) { var P = data.player, i = Math.max(0, Math.min((lv || 1) - 1, P.field.length - 1));
    return { field: P.field[i], skillSlots: P.skillSlots[i], shopGrade: gradeRow(data, 'shopGrade', null, i + 1), /* 레벨 줄(예전 화면용). 스테이지 줄은 gradeRow(data, 표, 스테이지) */ shopSlots: P.shopSlots ? P.shopSlots[Math.min(i, P.shopSlots.length - 1)] : 0, campfire: P.campfire ? P.campfire[Math.min(i, P.campfire.length - 1)] : 0, clearGold: P.clearGold ? P.clearGold[Math.min(i, P.clearGold.length - 1)] : 0, lootWeight: P.lootWeight ? P.lootWeight[Math.min(i, P.lootWeight.length - 1)] : null, bag: P.bag ? Math.min(10, P.bag[Math.min(i, P.bag.length - 1)]) : data.recruit.bag, potion: P.potion ? P.potion[Math.min(i, P.potion.length - 1)] : 2 }; }
  // 살 수 있나: 새 스킬은 빈 칸이 있어야, 가진 스킬은 최고 레벨 전이어야
  function canTake(data, owned, id, slots) { var o = owned.filter(function (s) { return s.id === id; })[0]; return o ? o.level < skillMaxLevel(data, id) : owned.length < (slots || data.skills.slots); }
  function startRelic(data, heroId) { return (data.skills.startWith || {})[heroId] || null; } /* 2026-12-09 시작 영웅에 맞는 유물 1개를 같이 줌(사용자: "1") */
  function takeSkill(data, owned, id) { var o = owned.filter(function (s) { return s.id === id; })[0]; if (o) o.level++; else owned.push({ id: id, level: 1 }); }
  // 스킬 판매: 판매가 = 지금 상점가 × 레벨 × sellRate
  function skillSellPrice(data, s, cleared) { return Math.round(skillPrice(data, s.id, cleared) * (s.level || 1) * (data.shop.sellRate == null ? 0.5 : data.shop.sellRate)); }
  // 영웅 판매가 = 등급별 값 × 합쳐진 수 (★1 1명 · ★2 2명 · ★3 4명)
  // 열·별 유물이 걸리는 아군 (화면 표시용, 전투 시작 때 규칙과 같아요). team: [{ slot, star? }] → 걸리는 아군의 순번 배열. 열·별 유물이 아니면 null(= 모두)
  function relicTargets(data, sid, team) { var d = skillById(data, sid), L = data.battle.arena.lines; if (!d || (d.trigger !== 'line' && d.trigger !== 'death')) return null;
    var ln = function (x) { return L ? (L[x.slot] || 0) : (x.slot < 2 ? 0 : 1); }, cnt = {}; team.forEach(function (x) { cnt[ln(x)] = (cnt[ln(x)] || 0) + 1; }); var out = [];
    team.forEach(function (x, i) { var l = ln(x); if (d.line != null && l !== d.line) return; if (d.alone && cnt[l] !== 1) return; if (d.full && cnt[l] < d.full) return; if (d.kind === 'starStep' && (x.star || 1) > 2) return; out.push(i); }); return out; }
  function heroSellPrice(data, id, star) { var G = (data.recruit.sell || {}).grade || [5, 10, 20, 40]; return G[Math.min(heroGrade(data, id), G.length) - 1] * Math.pow(2, (star || 1) - 1); }
  function sellSkill(data, owned, id) { for (var i = 0; i < owned.length; i++) if (owned[i].id === id) return owned.splice(i, 1)[0]; return null; }
  function skillGrade(data, id) { return skillById(data, id).grade || 1; } // 태생 등급
  // 등급업: s = { id, level }. level 1이 태생 등급, 1 오를 때마다 등급 +1
  function skillGradeNow(data, s) { return data.skills.gradeUp ? Math.min(data.skills.maxGrade || 4, skillGrade(data, s.id) + (s.level || 1) - 1) : skillGrade(data, s.id); }
  // 화면용 전투력에 곱할 유물 배율: 1 + 지금 등급 × powerPerGrade 합 (예: 3등급 유물 1개 = +15%)
  // shortcut: 유물 종류·조건을 안 따지는 어림값, 전투력 비교가 실제 승패와 자주 어긋나면 종류별 기대값으로 바꿔요
  function relicPowerMul(data, owned) { var p = data.skills.powerPerGrade || 0; return 1 + (owned || []).reduce(function (a, s) { return a + p * skillGradeNow(data, s); }, 0); }
  function skillMaxLevel(data, id) { return data.skills.gradeUp ? (data.skills.maxGrade || 4) - skillGrade(data, id) + 1 : data.skills.maxLevel; }
  // ───── 전리품 룰렛 ─────
  // 칸 키: 'h:<영웅 id>' 영웅 · 's:<스킬 id>' 스킬 두루마리 · 'g:<골드>' 골드 주머니 · 'm:<개수>' 마나스톤
  function lootPool(data, st, rnd, plv) {
    var L = data.recruit.loot || {}, out = st.team.filter(function (u) { return !u.mob; }).map(function (u) { return 'h:' + u.id + (u.tierUp > 1 ? ':' + u.tierUp : ''); }); /* 2026-12-07 합성된 적은 합성된 채로 */
    if (L.skills !== false) (st.skills || []).forEach(function (s) { out.push('s:' + s.id); });
    var rew = (plv && perk(data, plv).clearGold) || data.campaign.reward.base * Math.pow(data.campaign.reward.growth, st.n);
    var bellMul = 1 + (data.bell && st.bell ? data.bell.lootGold * st.bell : 0); // 종을 울린 만큼 주머니가 두둑해져요 (칸 수는 그대로)
    for (var i = 0; i < (L.goldSlots || 0); i++) out.push('g:' + Math.max(1, Math.round(rew * bellMul * ((L.goldMin || 0.3) + rnd() * ((L.goldMax || 0.7) - (L.goldMin || 0.3))))));
    var MN = data.mana; if (MN && MN.enabled && rnd() < MN.loot.chance) out.push('m:' + MN.loot.amount); // 마나스톤: 가끔만 끼어요
    return out;
  }
  // 룰렛 결과 칸 번호: player.lootWeight[레벨] 가중치로 뽑아요 (영웅·유물 = 등급 열, 골드·마나 = 골드 열). 표가 없으면 1/n
  function lootPick(data, keys, plv, rnd, gn, stars) { var W = gradeRow(data, 'lootWeight', gn, plv); /* gn = 스테이지(2026-11-27). 전리품은 자기 무게 표, 줄만 스테이지 */ if (!W) return Math.floor(rnd() * keys.length);
    var w = keys.map(function (k) { var p = lootParse(k); return p.type === 'h' ? W[heroGradeAt(data, p.id, p.star || (stars && stars[keys.indexOf(k)])) - 1] : p.type === 's' ? W[skillGrade(data, p.id) - 1] : p.type === 'g' && data.player.lootGoldWeight != null ? data.player.lootGoldWeight : W[4]; }) /* 2026-12-07 골드 칸은 자기 무게 */, t = w.reduce(function (a, b) { return a + b; }, 0), x = rnd() * t;
    for (var i = 0; i < w.length; i++) { x -= w[i]; if (x < 0) return i; } return w.length - 1; }
  // 전리품 다시 돌리기 비용 (k = 이번 판에서 이미 돌린 횟수, n = 이긴 스테이지 번호)
  // 룰렛 1번당 리셋 기회 (recruit.reroll.max[플레이어 레벨-1], 표가 짧으면 마지막 값). 표가 없으면 무제한
  function rerollMax(data, plv) { var M = data.recruit.reroll.max; return M ? M[Math.min((plv || 1) - 1, M.length - 1)] : Infinity; }
  // n: 가격 단계 = 깬 스테이지 번호 - 1 (게임 화면과 같은 값. 1-1·1-2는 기본값)
  function lootRerollPrice(data, k, n) { var RR = data.recruit.reroll; return Math.round(RR.base * Math.pow(RR.growth, k || 0) * Math.pow(data.shop.priceGrowth, Math.max(0, n || 0))); }
  function lootParse(key) { var i = key.indexOf(':'); if (i < 0) return { type: 'h', id: key }; var t = key.slice(0, i), v = key.slice(i + 1); if (t === 'g' || t === 'm') return { type: t, amt: +v }; var j = t === 'h' ? v.indexOf(':') : -1; return j < 0 ? { type: t, id: v } : { type: t, id: v.slice(0, j), star: +v.slice(j + 1) || 1 }; } /* 2026-12-07 'h:id:2' = 합성 단계 2로 받는 영웅 */
  function levelCost(data, lv) { return Math.round(data.levelCost.base * Math.pow(data.levelCost.growth, lv - 1)); }
  // 등급 배율 (합성 등급 1~maxGrade)
  // 성급 배율 (합성 ★1~maxStar)
  function gradeStep(data, star, grade, k) { var a = data.recruit.merge[k] || data.recruit.merge.mul, g0 = Math.min(grade || 1, a.length), g = Math.min(a.length, g0 + (star || 1) - 1); return a[g - 1] / a[g0 - 1]; } /* 2026-12-05 합성 = 등급 +1: 오른 등급 배율 ÷ 시작 등급 배율 */
  function starMul(data, star, grade) { var M = data.recruit.merge; if (M && M.byGrade) return gradeStep(data, star, grade, 'mul'); var arr = M && grade && M.mulByGrade && M.mulByGrade[grade] ? M.mulByGrade[grade] : M ? M.mul : data.recruit.starMul; /* 2026-11-28 mulByGrade: 등급마다 다른 별 배율(없으면 mul 하나) */ return arr[(star || 1) - 1] || arr[arr.length - 1] || 1; }
  function gradeMul(data, star, grade) { return starMul(data, star, grade); } // 예전 이름 (성급 배율)
  function starArr(data, star, k, grade) { var M = data.recruit.merge, a = M && M[k]; if (M && M.byGrade) return gradeStep(data, star, grade, k); return a ? a[(star || 1) - 1] || a[a.length - 1] || 1 : starMul(data, star); } /* 2026-12-04 별 배율을 능력치마다(merge.atkMul·defMul, 없으면 체력 배율) */
  function starMuls(data, star, grade) { return { hp: starMul(data, star, grade), atk: starArr(data, star, 'atkMul', grade), def: starArr(data, star, 'defMul', grade) }; } /* 화면이 별 배율을 따로 만들지 않게 */
  // 영웅 효과 레벨 (화면용): { ult, pas } — 등급 기본값
  function effectLevels(data, id) { var GE = data.gradeEffects || {}, b = GE[heroGrade(data, id)] || { ult: 1, pas: 0 }, h = heroById(data, id); return { ult: b.ult, pas: h && h.passive ? b.pas : 0 }; }
  function passiveValue(data, id, lv) { var h = heroById(data, id), GE = data.gradeEffects || {}; return h && h.passive && lv > 0 ? h.passive.v * (h.pasPow || 1) * (1 + (GE.pasPer || 0) * (lv - 1)) : 0; } /* 2026-11-28 pasPow 포함(설명 숫자도 따라감) */
  // 치명타 확률(기본 능력): 영웅 crit > 예전 치명타 패시브 수치 > 역할 기본값
  function critChance(data, h) { var C = data.crit; if (!C || !h) return 0; return h.crit != null ? h.crit : h.passive && h.passive.kind === 'crit' ? h.passive.v : (C.base[h.role] || 0); }
  function heroGrade(data, id) { var h = heroById(data, id); return (h && h.grade) || 1; }
  function heroGradeAt(data, id, star) { return Math.min(4, heroGrade(data, id) + (star || 1) - 1); } /* 2026-12-07 합성 단계까지 친 지금 등급(가격·확률 무게용) */ // 영웅 고유 등급 1~5
  // 플레이어 레벨의 등급 확률로 영웅 하나 뽑기. exclude에 든 영웅은 피하고, 그 등급에 없으면 가까운 등급에서
  // 등급 표 고르기(2026-11-27 기준 표): player에 그 표가 있으면 그것, 없고 gradeFrom에 있으면 기준 표를 shift줄 옮겨 만듦, 둘 다 없으면 heroGrade
  // 등급 줄(2026-11-27): 스테이지 gn을 주면 campaign.gradeLv[gn](기준 = 스테이지), 안 주면 예전처럼 플레이어 레벨 plv
  function gradeLvOf(data, gn, plv) { var G = data.campaign && data.campaign.gradeLv; return gn != null && G ? fromTable(G, gn) : (plv || 1); }
  function gradeRow(data, tbl, gn, plv) { var T = gradeTable(data, tbl); return T ? T[Math.max(0, Math.min(gradeLvOf(data, gn, plv) - 1, T.length - 1))] : null; }
  function gradeTable(data, tbl) { var P = data.player || {}; tbl = tbl || 'heroGrade'; if (P[tbl]) return P[tbl]; var F = P.gradeFrom && P.gradeFrom[tbl], B = F && P[F.base]; if (!B) return P.heroGrade; return B.map(function (r, i) { return B[Math.min(i + (F.shift || 0), B.length - 1)]; }); }
  function pickHeroByGrade(data, rnd, plv, exclude, tbl, out) { exclude = exclude || []; /* out을 주면 out.star = 합성 단계(1 = 시작 등급) */
    var P = data.player, T = P && gradeTable(data, tbl), W = T ? T[Math.max(0, Math.min((plv || 1) - 1, T.length - 1))] : [1, 1, 1, 1, 1]; /* 2026-11-27 tbl: 'enemyGrade'(적)·'merchantHeroGrade'(방랑 상인) */
    var tot = W.reduce(function (a, b) { return a + b; }, 0), r = rnd() * tot, g = 1; for (var k = 0; k < W.length; k++) { r -= W[k]; if (r < 0) { g = k + 1; break; } }
    var PL0 = data.recruit.pool, all = data.heroes.filter(function (h) { return h.art !== false && (!PL0 || !PL0.length || PL0.indexOf(h.id) >= 0); });
    /* 2026-12-07 시작 등급보다 높은 등급이 뽑히면 가장 높은 시작 등급 영웅을 그만큼 합성된 상태로 (사용자: "티어 34합쳐 티어 3으로" · 티어4 칸은 "바로 받아도 됨" · 적도 "같은 규칙") */
    var g0 = g, top = all.reduce(function (m, h) { return Math.max(m, h.grade || 1); }, 1); if (g > top) g = top; if (out) out.star = 1;
    var id = (function () {
    for (var dd = 0; dd < 5; dd++) for (var sgn = -1; sgn <= 1; sgn += 2) { var gg = g + dd * sgn;
      var c = all.filter(function (h) { return (h.grade || 1) === gg && exclude.indexOf(h.id) < 0; }); if (c.length) { var FT = (data.campaign.chapterDef || {}).featured, FM = (data.campaign.chapterDef || {}).featuredMul || 1; if (FT && FM > 1) { var tw = 0, ws = c.map(function (h) { var w = FT.indexOf(h.id) >= 0 ? FM : 1; tw += w; return w; }), x = rnd() * tw; for (var ci = 0; ci < c.length; ci++) { x -= ws[ci]; if (x < 0) return c[ci].id; } } return c[Math.floor(rnd() * c.length)].id; } } /* 2026-11-27 챕터 특별 출현: featured 영웅은 같은 등급 안에서 featuredMul배 잘 나와요 */
    return all[Math.floor(rnd() * all.length)].id; })();
    if (out && g0 > top) out.star = Math.max(1, 1 + g0 - heroGrade(data, id)); return id; }
  // 화면용 전투력(정수): 능력치 힘 × 스킬 배율(기본 스킬 승급 + 초월 스킬 레벨당 ultPer). u = { id, star, tr }
  function unitPower(data, u, lv) { var GE = data.gradeEffects || {}, per = GE.ultPer || 0.3, sk = unitSkills(data, u), base = effectLevels(data, u.id).ult || 1;
    var mul = 1 + per * (sk[0].lv - base) + sk.slice(1).reduce(function (a, s) { return a + per * s.lv; }, 0);
    return Math.round(power(data, u.id, lv || data.startLevel, u.star || 1) * mul); }
  function power(data, id, lv, star) { var h = heroById(data, id), g = 1 + data.growth.perLevel * (lv - 1), s = starMul(data, star, h.grade || 1), sa = starArr(data, star, 'atkMul', h.grade || 1); return Math.sqrt(h.hp * g * s * h.atk * g * sa / h.interval); }
  // 클리어 골드: 종을 울린 만큼 늘어요
  // 종 한 번에 바로 받는 골드
  function bellGold(data, n, from, to, plv) { var B = data.bell, I = B && B.instant, base = stageReward(data, n, 0, null, plv), s = 0; if (!I) return 0; from = from || 0; to = to == null ? from + 1 : to; // from번 다음부터 to번까지 울린 골드 합. 2026-11-25: k번째 = 클리어 골드 × instant[k-1]
    for (var k = from; k < to; k++) s += Math.round(base * (typeof I === 'number' ? I : I[Math.min(k, I.length - 1)])); return s; }
  function stageReward(data, n, bell, ev, plv) { var C = data.campaign, CG = plv && perk(data, plv).clearGold; bell = Math.max(0, Math.min(bell || 0, bellMax(data, n, ev))); return Math.round((CG || C.reward.base * Math.pow(C.reward.growth, n)) * (1 + (data.bell ? data.bell.gold * (bell || 0) : 0))); }
  function costCap(data, cleared) { var c = data.recruit.costCap; if (c.enabled === false) return 999; return Math.min(c.max, c.start + Math.floor(cleared / c.every)); }

  // 봇의 편성: 힘 센 순서로, 코스트 상한과 전장 칸 안에서 채워요
  // roster: [{ id, level, star }]
  // roster: [{ uid?, id, level, grade (또는 star) }]. 같은 영웅이 여러 명이어도 각각 올려요
  function autoFormation(data, roster, cap, field) { field = field || data.recruit.fieldSlots;
    function gr(r) { return r.star || 1; }
    var list = roster.slice().sort(function (a, b) { return power(data, b.id, b.level, gr(b)) - power(data, a.id, a.level, gr(a)); });
    var pick = [], used = 0;
    list.forEach(function (r) { var c = heroById(data, r.id).cost; if (pick.length < field && used + c <= cap) { pick.push(r); used += c; } });
    return placeSlots(data, pick).map(function (p) {
      var r = p.ref, s = gradeMul(data, gr(r), heroGrade(data, p.id)); return { uid: r.uid, id: p.id, level: r.level, star: gr(r), grade: heroGrade(data, p.id), slot: p.slot, mul: { hp: s, atk: starArr(data, gr(r), 'atkMul', heroGrade(data, p.id)) }, ultLv: r.ultLv, extra: r.extra, eq: r.eq /* 2026-12-15 장비가 전투로 넘어가게(빠져 있어 봇 장비가 안 먹던 것) */ };
    });
  }
  // ───── 영웅 개체 (같은 영웅도 여러 명) ─────
  // units: [{ uid, id, grade }]
  // units: [{ uid, id, star }]. 등급(희귀도)은 영웅마다 고정이라 heroGrade(data, id)로 봐요
  // ───── 궁극기 칸(2026-12-07) ─────  unit.rk = { 칸 키: 오른 칸 수 }, unit.rkPend = [[카드, 카드], …] (티어 오를 때 고를 카드 묶음)
  // 사용자: "티어 오를 때만", 카드 2장 중 1장, 칸 수는 카드마다 다름, 티어3 시작은 고르지 않은 만큼 무작위
  function rankLeft(R, k, n) { var r = R[k]; return Math.max(0, Math.round((r.max - r.base) / r.per) - (n || 0)); }
  function rankCards(data, u, rnd) { var h = heroById(data, u.id), R = h && heroUlt(h, u.alt) && heroUlt(h, u.alt).ranks; if (!R) return []; var rk = u.rk || {}, C = (data.skills || {}).rankCard || {};
    var ks = Object.keys(R).filter(function (k) { return rankLeft(R, k, rk[k]) > 0; });
    for (var i = ks.length - 1; i > 0; i--) { var j = Math.floor(rnd() * (i + 1)), t = ks[i]; ks[i] = ks[j]; ks[j] = t; }
    return ks.slice(0, C.n || 2).map(function (k) { return { key: k, n: Math.min(rankLeft(R, k, rk[k]), rnd() < (C.two || 0) ? 2 : 1) }; }); }
  function rankApply(data, u, c) { var h = heroById(data, u.id), R = h && heroUlt(h, u.alt) && heroUlt(h, u.alt).ranks; if (!R || !c || !R[c.key]) return; u.rk = u.rk || {}; u.rk[c.key] = (u.rk[c.key] || 0) + Math.min(c.n, rankLeft(R, c.key, u.rk[c.key])); }
  function rankPick(data, u, i) { var p = u.rkPend && u.rkPend[0]; if (!p) return null; var c = p[Math.max(0, Math.min(p.length - 1, i || 0))]; rankApply(data, u, c); u.rkPend.shift(); if (!u.rkPend.length) delete u.rkPend; return c; }
  function rankSeed(u, extra) { var s = (u.uid || 1) * 7919 + (u.star || 1) * 131 + (extra || 0); String(u.id).split('').forEach(function (ch) { s = s * 31 + ch.charCodeAt(0) | 0; }); return Math.abs(s) || 1; }
  // 고르지 않고 오르는 칸(티어3 시작·합성된 채로 받은 영웅·적): 카드 1장을 무작위로 times번
  function rankRandom(data, u, times) { var rnd = makeRng(rankSeed(u, 17)); for (var i = 0; i < times; i++) { var c = rankCards(data, u, rnd); if (c.length) rankApply(data, u, c[Math.floor(rnd() * c.length)]); } return u.rk; }
  // 칸만큼 바뀐 궁극기(복사본). 값 = 지금 값 × (칸 값 ÷ 처음 값), 횟수·명수는 반올림
  function rankedUlt(data, h, rk, alt) { var U = heroUlt(h, alt), R = U && U.ranks; if (!R || !rk) return U; var o = {}; for (var q in U) o[q] = U[q]; if (U.win) { o.win = {}; for (q in U.win) o.win[q] = U.win[q]; } if (U.trig) { o.trig = {}; for (q in U.trig) o.trig[q] = U.trig[q]; }
    Object.keys(R).forEach(function (k) { var n = rk[k] || 0, r = R[k]; if (!n || !r.f) return; var v = r.base + r.per * n; v = r.per > 0 ? Math.min(v, r.max) : Math.max(v, r.max); var p = r.f.split('.'), box = p.length > 1 ? o[p[0]] : o, f = p[p.length - 1];
      if (box && typeof box[f] === 'number') { box[f] = box[f] * v / r.base; if (/^(targets|tgN|hits|chain|n)$/.test(f) || r.f === 'trig.n') box[f] = Math.round(box[f]); } }); return o; }
  function rankValue(data, id, key, n, alt) { var h = heroById(data, id), HU = heroUlt(h, alt), r = HU && HU.ranks && HU.ranks[key]; if (!r) return null; var v = r.base + r.per * (n || 0); return r.per > 0 ? Math.min(v, r.max) : Math.max(v, r.max); }
  // 칸 따라 바뀌는 궁극기 설명(2026-12-07): ult.descT의 {키}를 지금 칸 값으로. 틀이 없으면 desc 그대로
  function ultDesc(data, id, rk, alt) { var h = heroById(data, id), U = heroUlt(h, alt); if (!U) return ''; if (!U.descT || !U.ranks) return U.desc || ''; var fmt = data.rankFmt || function (k, v) { return String(v); };
    return U.descT.replace(/\{(\w+)\}/g, function (m, k) { return U.ranks[k] ? fmt(k, rankValue(data, id, k, (rk || {})[k] || 0, alt)) : m; }); }
  // 2026-12-07 둘째 궁극기(사용자: "무작위로 해봐"): 개체마다 alt면 ult2. 새 개체가 생길 때 반반 무작위(uid·id 시드라 같은 개체는 늘 같음)
  function heroUlt(h, alt) { return h ? (alt && h.ult2 && !h.ult2.off ? h.ult2 : h.ult) : null; } /* 2026-12-08 ult2.off면 alt여도 첫째 궁극기 */
  // ───── 장비 (2026-12-15) ─────
  // 장비 하나 = { id: 'sword', grade: 1~4 }. 영웅 개체 u.eq = [장비 또는 null] (data.equip.slots칸)
  function equipDef(data, id) { return ((data.equip || {}).list || []).filter(function (x) { return x.id === id; })[0] || null; }
  function equipValue(data, it) { var d = it && equipDef(data, it.id); return d ? d.v[Math.max(0, Math.min(d.v.length - 1, (it.grade || 1) - 1))] || 0 : 0; }
  function equipStats(data, eq) { var s = { atk: 0, hp: 0, def: 0, spd: 0 }; (eq || []).forEach(function (it) { var d = it && equipDef(data, it.id); if (d) s[d.stat] += equipValue(data, it); }); return s; }
  function equipPrice(data, it) { var P = (data.equip || {}).price || []; return P[Math.max(0, Math.min(P.length - 1, (it.grade || 1) - 1))] || 0; }
  function equipSellPrice(data, it) { return Math.floor(equipPrice(data, it) * ((data.shop || {}).sellRate || 0.5)); }
  // 상점 장비 줄: [{ id, grade, price }]. gn = 스테이지(등급 표 줄)
  function rollShopEquip(data, rnd, plv, gn) { var Q = data.equip; if (!Q || !Q.enabled || !(Q.list || []).length) return [];
    var W = gradeRow(data, 'equipGrade', gn, plv) || [1, 0, 0, 0], tot = W.reduce(function (a, b) { return a + b; }, 0), out = [];
    for (var i = 0; i < (Q.shop || 0); i++) { var id = Q.list[Math.floor(rnd() * Q.list.length)].id, r = rnd() * tot, g = 1; for (var k = 0; k < W.length; k++) { r -= W[k]; if (r < 0) { g = k + 1; break; } }
      out.push({ id: id, grade: g, price: equipPrice(data, { grade: g }) }); }
    return out; }
  // 영웅에게 끼우기: slot칸에 it을 넣고, 원래 있던 장비를 돌려줌(없으면 null)
  function equipPut(data, u, slot, it) { var n = (data.equip || {}).slots || 3; if (!u || slot < 0 || slot >= n) return null; u.eq = u.eq || []; var old = u.eq[slot] || null; u.eq[slot] = it || null; return old; }
  // 영웅이 빠질 때(버림·합성 재료·초월 재료): 끼운 장비를 가방(bag 배열)으로
  function equipBack(u, bag) { if (!u || !u.eq) return; if (bag) u.eq.forEach(function (it) { if (it) bag.push(it); }); delete u.eq; }
  function newUnit(units, id, star) { var uid = units.reduce(function (m, u) { return Math.max(m, u.uid || 0); }, 0) + 1, u = { uid: uid, id: id, star: star || 1 }; u.alt = Math.random() < 0.5; /* 반반 무작위. shortcut: 확률은 여기와 makeUnit(적) 두 곳, 정해지면 data로 */ units.push(u); return u; }
  function canMerge(data, a, b) { var M = data.recruit.merge || {}, mx = M.byGrade ? (M.maxStar || 4) - heroGrade(data, a && a.id) + 1 : M.maxStar || data.recruit.maxStar || 3; /* 2026-12-05 등급 합성: 전설까지 남은 단계 */
    return !!(a && b && a.uid !== b.uid && a.id === b.id && Math.max(a.star || 1, b.star || 1) < mx); } // 성급이 달라도 돼요: 2성 + 1성 = 3성 (2026-11-18)
  // b를 a에 겹쳐 합성: a 성급 = 둘 중 높은 성급 +1, b는 사라져요. 반환: 합쳐진 a (안 되면 null)
  function mergeUnits(data, units, aUid, bUid, eqBag) { /* 2026-12-15 eqBag: 재료(b)가 끼운 장비가 돌아갈 가방 */
    var a = units.filter(function (u) { return u.uid === aUid; })[0], b = units.filter(function (u) { return u.uid === bUid; })[0];
    if (!canMerge(data, a, b)) return null; if ((b.star || 1) > (a.star || 1)) { if (b.rk) a.rk = b.rk; a.alt = b.alt; } /* 2026-12-07 높은 단계 쪽 궁극기·칸 */ a.rkPend = (a.rkPend || []).concat(b.rkPend || []); a.star = Math.max(a.star || 1, b.star || 1) + 1; var rc = rankCards(data, a, makeRng(rankSeed(a))); if (rc.length) a.rkPend.push(rc); if (!a.rkPend.length) delete a.rkPend; /* 2026-12-07 티어 오를 때 칸 카드 */
    if (b.tr) { a.tr = a.tr || {}; var TRm = data.transcend || {}; Object.keys(b.tr).forEach(function (k) { // 초월 스킬 합치기: 같은 스킬은 높은 레벨, 새 스킬은 칸이 남을 때만
      if (a.tr[k] != null || k === a.id) a.tr[k] = Math.max(a.tr[k] || 0, b.tr[k]); else if (1 + Object.keys(a.tr).filter(function (q) { return q !== a.id; }).length < (TRm.maxSkills || 3)) a.tr[k] = b.tr[k]; }); }
    equipBack(b, eqBag); units.splice(units.indexOf(b), 1); return a; }
  // 봇용: 합칠 수 있는 짝을 모두 합쳐요. 반환: 합성 횟수
  function autoMerge(data, units, eqBag) { var n = 0, again = true;
    while (again) { again = false;
      for (var i = 0; i < units.length && !again; i++) for (var j = i + 1; j < units.length; j++) if (canMerge(data, units[i], units[j])) { mergeUnits(data, units, units[i].uid, units[j].uid, eqBag); n++; again = true; break; } }
    return n; }
  // ───── 초월 ─────
  // unit.tr = { 영웅 id: 레벨 }. 자기 id 키는 기본 스킬의 추가 레벨(승급 횟수), 다른 id는 추가 스킬(레벨 1부터)
  // 이 개체의 스킬 목록: [{ from, lv, main }] (main = 기본 스킬). lv은 등급 기본 레벨 + 승급
  function unitSkills(data, u) { var TR = data.transcend || {}, cap = TR.maxLv || 5, tr = u.tr || {}, base = effectLevels(data, u.id).ult || 1;
    var out = [{ from: u.id, lv: 1, main: true }]; // 2026-11-22: 스킬 레벨 없음. 재료 1명 = 그 영웅 스킬 1개 추가(같은 영웅이면 같은 스킬 2개)
    Object.keys(tr).forEach(function (k) { for (var i = 0; i < tr[k]; i++) out.push({ from: k, lv: 1, main: false }); }); return out.slice(0, TR.maxSkills || 3); }
  // a에 재료 m을 넣을 수 있는지: 'up'(같은 스킬 하나 더) | 'add'(새 스킬) | null
  function canTranscend(data, a, m) { var TR = data.transcend; if (!TR || !TR.enabled || !a || !m || a.uid === m.uid) return null;
    if (TR.trMaterial === false && m.tr && Object.keys(m.tr).length) return null; // 2026-11-26: 이미 초월한 영웅은 재료로도 못 써요(사용자: "이미 초월한건 재료로도 못쓰게 하자. 일단은.")
    var sk = unitSkills(data, a), same = sk.filter(function (s) { return s.from === m.id; })[0];
    return sk.length < (TR.maxSkills || 3) ? (same ? 'up' : 'add') : null; } // 'up' = 같은 스킬 하나 더
  // 초월: m(재료)을 a에 넣어요. m은 사라져요. 반환: { unit: a, kind: 'up'|'add', from, lv } (안 되면 null)
  function transcend(data, units, aUid, mUid, eqBag) { /* 2026-12-15 eqBag: 재료 장비가 돌아갈 가방 */
    var a = units.filter(function (u) { return u.uid === aUid; })[0], m = units.filter(function (u) { return u.uid === mUid; })[0], kind = canTranscend(data, a, m);
    if (!kind) return null; a.tr = a.tr || {}; a.tr[m.id] = (a.tr[m.id] || 0) + 1; equipBack(m, eqBag); units.splice(units.indexOf(m), 1);
    var s = unitSkills(data, a).filter(function (x) { return x.from === m.id; })[0]; return { unit: a, kind: kind, from: m.id, lv: s.lv }; }
  // 전투용: roster 항목에 넣을 { ultLv, extra }
  function unitBattleSpec(data, u) { var sk = unitSkills(data, u); return { ultLv: sk[0].lv, extra: sk.slice(1).map(function (s) { return { from: s.from, lv: s.lv }; }), rk: u.rk, alt: !!u.alt, keep: u.keep || null, eq: u.eq || null }; }
  function applyKeep(units, res) { (res.units || []).forEach(function (r) { if (r.side !== 'A' || !r.keep) return; var u = units.filter(function (x) { return x.uid === r.tuid; })[0]; if (u) u.keep = r.keep; }); (res.relics || []).forEach(function (r) { if (r.side === 'A' && r.keep && r.src) r.src.keep = r.keep; }); return res; } /* 2026-12-09 keep: 쌓인 공격력이 판이 끝나도 남음(러시) (사용자: "적이 몇명이나잇다고 저래? 저렇게하려면 영구로 해야됨") */
  // 영웅 얻기(화면·봇 공용): 새 개체를 넣고, recruit.merge.auto면 같은 영웅·같은 성급과 바로 합쳐요.
  // 이미 있던 개체가 남아요(전장 자리 유지). 반환: { unit: 최종으로 남은 개체, merged: 합성 횟수 }
  function gainUnit(data, units, id, star) { /* star = 합성 단계로 받기(2026-12-07, 없으면 1) */
    var u = newUnit(units, id, star || 1), M = data.recruit.merge || {}, n = 0; rankRandom(data, u, heroGrade(data, id) - 1 + (star || 1) - 1); /* 2026-12-07 티어3 시작·합성된 채 받은 영웅: 고르지 않은 만큼 칸 무작위 */
    if (!M.auto) return { unit: u, merged: 0 };
    for (;;) { var o = units.filter(function (x) { return canMerge(data, x, u); })[0]; if (!o) break;
      mergeUnits(data, units, o.uid, u.uid); u = o; n++; }
    return { unit: u, merged: n }; }

  // 봇 진행: 도전 → 이기면 적 중 1명 영입 → 지면 출전 영웅을 고르게 레벨업 → 돈이 없으면 방치 보상을 기다림
  // ───── 영구 강화(2026-11-27 뼈대): state = { medals, nodes: { 칸id: 찍은 단계 } }. 표는 data.meta ─────
  // metaData: 강화를 반영한 data를 새로 만들어 돌려줘요(원본은 그대로). 봇은 campaign(opts.meta), 화면은 D 대신 이걸 쓰면 돼요
  // state.mode === 'meta'(도구 "영구 강화로"): 영구 강화로 옮긴 레벨 표 줄(칸의 key + flatAlso)은 레벨로 안 오르고 Lv1 값에 고정. 등장 확률·출전 인원은 그대로 레벨로 (2026-11-27 사용자: "레벨에 대한 효과는.. 없이")
  function metaData(data, state) { var M = data.meta, S = (state && state.nodes) || (state && state.mode === 'meta' ? {} : null); if (!M || !S) return data;
    var cp = function (o) { if (!o) return o; var r = {}; for (var q in o) r[q] = o[q]; return r; }, d = cp(data), HB = {}, GU = {};
    d.player = cp(data.player); d.shop = cp(data.shop); d.campaign = cp(data.campaign); d.life = cp(data.life); d.recruit = cp(data.recruit); if (d.recruit) d.recruit.reroll = cp(data.recruit.reroll);
    var flat = []; if (state.mode === 'meta') { flat = (M.flatAlso || []).slice(); M.lines.forEach(function (L) { L.nodes.forEach(function (N) { if (N.key) flat.push(N.key); }); }); flat.forEach(function (k) { var r = d.player[k]; if (r) d.player[k] = r.map(function () { return r[0]; }); }); }
    M.lines.forEach(function (L) { L.nodes.forEach(function (N) { var n = Math.min(S[N.id] || 0, N.cost.length); if (!n) return;
      if (N.key && d.player[N.key]) d.player[N.key] = d.player[N.key].map(function (v) { var w = v + N.add * n; return N.cap != null ? Math.max(v, Math.min(w, N.cap)) : w; });
      else if (N.shift && d.player[N.shift]) { var row = data.player[N.shift], fx = flat.indexOf(N.shift) >= 0; d.player[N.shift] = row.map(function (v, i) { return row[Math.min((fx ? 0 : i) + n, row.length - 1)]; }); } /* 2026-11-27 고정된 표면 Lv1 줄에서 n칸 앞 */ // 등급 확률 = 레벨 표를 n칸 앞당김
      else if (N.path) { var ks = N.path.split('.'), o = d; for (var i = 0; i < ks.length - 1; i++) o = o[ks[i]] = cp(o[ks[i]]); /* 지나는 객체는 복사(원본 data를 안 바꾸게) */ var last = ks[ks.length - 1], v0 = o[last]; o[last] = Array.isArray(v0) ? v0.map(function (x) { return x + N.add * n; }) : (v0 || 0) + N.add * n; }
      else if (N.gradeUp) { var GA = GU[N.gradeUp.table] || (GU[N.gradeUp.table] = {}); GA[N.gradeUp.grade] = (GA[N.gradeUp.grade] || 0) + N.add * n; }
      else if (N.hero) { var J = HB[L.job] || (HB[L.job] = {}); J[N.hero] = (J[N.hero] || 0) + N.add * n; } }); });
    for (var gf in (data.player.gradeFrom || {})) d.player[gf] = gradeTable(data, gf); /* 기준 표에서 만든 표는 원본 기준 표(업그레이드 전)에서 만들고 자기 +%만 얹음 */
    for (var gt in GU) if (d.player[gt]) d.player[gt] = d.player[gt].map(function (row) { return gradeAdd(row, GU[gt]); });
    d.heroBoost = HB; return d; }
  // 등급별 확률 +%p (2026-11-27): row 앞 4칸 = [일반, 고급, 희귀, 전설] 가중치(전리품 표는 5번째 골드 칸이 있어 그대로 둠). 높은 등급부터 더하고, 더한 만큼 낮은 등급부터 뺌(0 밑으로는 안 감, 뺄 게 없으면 그만큼만 더함). 가중치 합은 그대로
  function gradeAdd(row, add) { var tot = 0, k; for (k = 0; k < 4; k++) tot += row[k] || 0; if (!tot) return row; var p = []; for (k = 0; k < 4; k++) p[k] = (row[k] || 0) / tot * 100;
    for (var g = 4; g >= 2; g--) { var want = add[g] || 0; for (var lo = 0; lo < g - 1 && want > 0; lo++) { var take = Math.min(p[lo], want); p[lo] -= take; p[g - 1] += take; want -= take; } }
    var out = row.slice(); for (k = 0; k < 4; k++) out[k] = Math.round(p[k] * tot) / 100; return out; }
  // 강화 설명의 "기존" 값 = 레벨 1(판 시작) 값, 원본 data 기준. key 칸은 player 표 [0], path 칸은 그 값(배열이면 [0]). 능력치·확률 앞당김 칸은 null (2026-11-27 사용자: "레벨 1 값으로")
  function metaBase(data, N) { if (!N || N.hero || N.shift || N.gradeUp) return null; if (N.key) { var t = data.player && data.player[N.key]; return Array.isArray(t) ? t[0] : null; }
    var v = N.path ? N.path.split('.').reduce(function (o, k) { return o == null ? o : o[k]; }, data) : null; v = Array.isArray(v) ? v[0] : v; return v == null ? 0 : v; }
  function metaNode(data, id) { var r = null; ((data.meta || {}).lines || []).forEach(function (L) { L.nodes.forEach(function (N) { if (N.id === id) r = N; }); }); return r; }
  // 자유형 망(2026-11-27): req가 없거나(가운데) req 중 하나라도 1단계 이상 찍었으면 찍을 수 있어요
  // metaStatus → 'max'(다 찍음) | 'open'(찍을 수 있음, 일부 찍은 것 포함) | 'locked'(앞 칸을 아직 안 찍음, 화면에선 ?로 둘 수 있음)
  function metaStatus(data, state, id) { var N = metaNode(data, id), S = (state && state.nodes) || {}; if (!N) return null; var n = S[id] || 0; if (n >= N.cost.length) return 'max';
    return !N.req || !N.req.length || N.req.some(function (q) { return (S[q] || 0) > 0; }) ? 'open' : 'locked'; }
  function metaNext(data, state, id) { var N = metaNode(data, id), n = ((state && state.nodes) || {})[id] || 0; return N && metaStatus(data, state, id) === 'open' ? { node: N, step: n + 1, cost: N.cost[n] } : null; }
  // 2026-11-27 뺀 노드에 쓴 훈장 돌려주기: data.meta.removed = { 노드 id: 단계별 비용 }. 저장에 그 노드가 있으면 쓴 만큼 훈장에 더하고 노드를 지워요. 돌려준 훈장 수를 돌려줘요(state를 바꿔요, 여러 번 불러도 한 번만 돌려줌)
  function metaRefund(data, state) { var R = (data.meta && data.meta.removed) || {}, N = (state && state.nodes) || {}, got = 0; for (var id in R) { var n = N[id] || 0; for (var i = 0; i < n && i < R[id].length; i++) got += R[id][i]; delete N[id]; }
    var T = (data.meta && data.meta.trimmed) || {}, now = {}; ((data.meta && data.meta.lines) || []).forEach(function (L) { L.nodes.forEach(function (x) { now[x.id] = x.cost.length; }); });
    for (var t in T) { var k = now[t] || 0, m = N[t] || 0; for (var j = k; j < m && j < T[t].length; j++) got += T[t][j]; if (m > k) N[t] = k; } // 단계를 줄인 노드: 넘친 단계만 돌려줌
    if (got) state.medals = (state.medals || 0) + got; return got; }
  function metaBuy(data, state, id) { var nx = metaNext(data, state, id); if (!nx || (state.medals || 0) < nx.cost) return false; state.medals -= nx.cost; (state.nodes || (state.nodes = {}))[id] = nx.step; return true; } // state를 바꿔요
  function metaMedals(data, cleared, firstClear) { var M = (data.meta || {}).medal || {}, m = 0; for (var i = 0; i < (cleared || 0); i++) m += (M.clear || 0) + (isBoss(data, i) ? M.boss || 0 : 0); return Math.round((m + (firstClear ? M.firstClear || 0 : 0)) * (((data.campaign || {}).diff || {}).medalMul || 1)); } // 판 끝 훈장(제약 배율은 제약이 생기면 곱함)
  // 2026-11-27 한쪽 전투력(화면 전투력 막대와 같은 식): 우리 편 = unitPower 합 × 유물 배율, 적 = unitPower × √(체력·공격 배율) 합 × 유물 배율. 몹(고블린·상자)은 뺌
  function sidePower(data, team, skills, side) { var p = 0; (team || []).forEach(function (x) { var h = heroById(data, x.id); if (!h || h.mob) return; var m = side === 'E' ? Math.sqrt(((x.mul || {}).hp || 1) * ((x.mul || {}).atk || 1)) : 1; p += unitPower(data, { id: x.id, star: x.star || 1, ultLv: x.ultLv, pasLv: x.pasLv, extra: x.extra }, x.level) * m; }); return Math.round(p * relicPowerMul(data, skills)); }
  // 2026-11-27 밸런스 툴 '힘 곡선 표': 봇을 runs판 돌려 스테이지마다 { 적 전투력, 내 전투력, 클리어율, 첫 판 승률, 평균 도전 수, 남은 체력, 플레이어 레벨 } 평균. 봇은 사람보다 단순해서 참고용(사용자: "재도 돼 (참고용)")
  //   opts: { runs: 판 수(기본 20), meta: 업그레이드 상태 { mode, nodes } }. data는 chapterData·difficultyData를 거친 것
  function powerCurve(data, opts) { opts = opts || {}; var runs = opts.runs || 20, n = data.campaign.perChapter || 10, rows = [];
    for (var i = 0; i < n; i++) rows.push({ stage: i, name: stageName(data, i), boss: isBoss(data, i), cleared: 0, first: 0, tries: 0, myPow: 0, foePow: 0, hpLeft: 0, plv: 0 });
    for (var r = 1; r <= runs; r++) { var R = campaign(data, { seed: r, meta: opts.meta }), last = -1; (R.log || []).some(function (e) { if (e.stage <= last) return true; last = e.stage; /* 첫 판만(하트를 다 써서 1-1로 돌아가면 그만) */ var w = rows[e.stage]; if (!w) return; w.cleared++; if (e.tries <= 1) w.first++; w.tries += e.tries || 1; w.myPow += e.myPow || 0; w.foePow += e.foePow || 0; w.hpLeft += e.hpLeft || 0; w.plv += e.plv || 0; return false; }); }
    return rows.map(function (w) { var c = w.cleared || 1; return { stage: w.stage, name: w.name, boss: w.boss, clearRate: w.cleared / runs, firstWin: w.cleared ? w.first / w.cleared : 0, tries: w.tries / c, myPow: Math.round(w.myPow / c), foePow: Math.round(w.foePow / c), ratio: w.foePow ? Math.round(w.myPow / w.foePow * 100) / 100 : 0, hpLeft: Math.round(w.hpLeft / c * 100), plv: Math.round(w.plv / c * 10) / 10 }; }); }
  function campaign(data, opts) {
    opts = opts || {}; if (opts.meta) data = metaData(data, opts.meta); // 2026-11-27 영구 강화
    data = Object.assign({}, data, { runSeed: opts.seed || 1 }); /* 2026-12-09 판마다 다른 적 팀 */
    var C = data.campaign, R = data.recruit, levels = {}, owned = {}, gold = C.startGold || 0, time = 0, stage = 0, best = 0, tries = 0, total = stageCount(data), maxT = (opts.maxHours || 48) * 3600;
    var units = [];
    // 행동 기록용 전투 상세(2026-12-15): 영웅마다 [id, 레벨, 티어, 장비 이름+티어, 체력 배율, 공격 배율, 남은 체력%] / 우리 편은 배율 자리에 준 피해
    function battleDet(st, team, res) { var R = res.units || [], RA = R.filter(function (x) { return x.side === 'A'; }), RE = R.filter(function (x) { return x.side === 'E'; }),
        eqs = function (eq) { return (eq || []).filter(Boolean).map(function (q) { return ((equipDef(data, q.id) || {}).name || q.id) + q.grade; }); },
        left = function (r) { return r ? Math.round(Math.max(0, r.alive ? r.hp : 0) / (r.maxHp || 1) * 100) : null; };
      return { foe: st.team.map(function (u, i) { var M = u.mul || {}; return [u.id, u.level, heroGradeAt(data, u.id, u.star || 1), eqs(u.eq), Math.round((M.hp || 1) * 100) / 100, Math.round((M.atk || 1) * 100) / 100, left(RE[i])]; }),
        my: team.map(function (u, i) { var r = RA.filter(function (x) { return x.tuid === u.uid; })[0] || RA[i]; return [u.id, u.level, heroGradeAt(data, u.id, u.star || 1), eqs(u.eq), r ? Math.round(r.dealt || 0) : 0, left(r)]; }),
        rel: (st.skills || []).map(function (s) { return s.id; }), myRel: skills.map(function (s) { return s.id; }) }; }
    var trace = opts.trace ? [] : null, runNo = 0; function T(k, o) { if (!trace) return; o = o || {}; o.k = k; o.s = stage; o.r = runNo; o.g = Math.round(gold); o.lv = plv; trace.push(o); } /* 2026-12-15 봇 행동 기록(밸런스/봇_행동기록.js). opts.trace가 없으면 아무것도 안 해요 */
    function startHero() { var id = R.startHero; if (campfireAtStart(data)) { var sst = [], ids = rollCampfire(data, rnd, 1, undefined, sst), i0 = lootPick(data, ids, 1, rnd, undefined, sst), st0 = sst.splice(i0, 1)[0]; id = ids.splice(i0, 1)[0]; events.campfire.seen++; for (var sp = 1; sp < (data.events.campfire.startPicks || 1) && ids.length; sp++) { var i2 = lootPick(data, ids, 1, rnd, undefined, sst), x2 = ids.splice(i2, 1)[0]; newUnit(units, x2, sst.splice(i2, 1)[0]); levels[x2] = data.startLevel; } } newUnit(units, id, st0); levels[id] = data.startLevel; var sr0 = startRelic(data, id); if (sr0 && !skills.some(function (s) { return s.id === sr0; })) takeSkill(data, skills, sr0); /* 2026-12-09 시작 유물 */
      var xst = []; startExtras(data, rnd, [id], xst).forEach(function (x, xi) { rankRandom(data, newUnit(units, x, xst[xi]), heroGrade(data, x) - 1 + (xst[xi] || 1) - 1); levels[x] = data.startLevel; }); }
    var log = [], attempts = 0, battleTime = 0, idleTime = 0, seed = (opts.seed || 1) * 7919, rnd = makeRng(seed + 5);
    var recruits = { new: 0, merge: 0, star: 0, max: 0, dropped: 0 }, skills = [], pads = {}, xp = 0, mimicXp = 0, plv = 1, shop = rollShop(data, rnd, 1), rerolls = 0, sold = 0, spent = 0, stuck = false, mana = 0, manaGot = 0, manaSpent = 0;
    // 상점 봇: 진열된 것 중 살 수 있는 걸 앞에서부터 사요. 반환: 산 개수
    function shopping() { var n = 0, again = true;
      while (again) { again = false;
        for (var i = 0; i < shop.length; i++) { var id = shop[i], cost = skillBuyPrice(data, id, stage, skills), p = cost.gold;
          var SL = data.player ? perk(data, plv).skillSlots : data.skills.slots;
          var mp = cost.mana; if (mana < mp) continue; // 마나스톤이 모자라면 못 사요
          if (canTake(data, skills, id, SL) && gold >= p) { T('buy', { id: id, price: p, mana: mp }); gold -= p; spent += p; mana -= mp; manaSpent += mp; takeSkill(data, skills, id); shop.splice(i, 1); n++; again = true; break; }
          // 칸이 꽉 찼으면: 진열품보다 등급이 낮은 스킬 중 가장 낮은 것(같으면 레벨 낮은 것)을 팔고 사요
          if (skills.length >= SL && !skills.some(function (s) { return s.id === id; })) {
            var low = skills.slice().sort(function (a, b) { return skillGradeNow(data, a) - skillGradeNow(data, b); })[0];
            if (low && skillGradeNow(data, low) < skillGrade(data, id)) { var sv = skillSellPrice(data, low, stage);
              if (gold + sv >= p) { T('sell', { id: low.id, price: sv, for: id }); T('buy', { id: id, price: p, mana: mp }); sellSkill(data, skills, low.id); gold += sv; sold++; gold -= p; spent += p; mana -= mp; manaSpent += mp; takeSkill(data, skills, id); shop.splice(i, 1); n++; again = true; break; } } } } }
      /* 2026-12-15 봇 장비: 살 수 있으면 사서 가장 센 영웅의 빈 칸에, 빈 칸이 없으면 가장 약한 장비와 바꾸고(뺀 것은 가방), 그것도 아니면 가방에. 가방이 차면 안 삼. shortcut: 능력치 종류(공격·체력…)는 안 따지고 v만 봄, 밸런스 볼 때 고르는 기준을 넣어요 */
      for (var e = 0; e < shopE.length; e++) { var it = shopE[e]; if (gold < it.price) continue; var nE = data.equip.slots || 3, best3 = units.slice().sort(function (a, b) { return power(data, b.id, data.startLevel, b.star) - power(data, a.id, data.startLevel, a.star); }), put = false;
        for (var bi = 0; bi < best3.length && !put; bi++) { var bu = best3[bi]; bu.eq = bu.eq || []; for (var si = 0; si < nE; si++) if (!bu.eq[si]) { equipPut(data, bu, si, { id: it.id, grade: it.grade }); put = true; break; } }
        if (!put) { var lowU = null, lowS = 0, lowV = Infinity; units.forEach(function (x) { (x.eq || []).forEach(function (q, si) { var v = equipValue(data, q); if (q && v < lowV) { lowV = v; lowU = x; lowS = si; } }); });
          if (lowU && lowV < equipValue(data, it) && eqBag.length < (data.equip.bag || 0)) { eqBag.push(equipPut(data, lowU, lowS, { id: it.id, grade: it.grade })); put = true; equipLog.swapped++; }
          else if (eqBag.length < (data.equip.bag || 0) && lowU === null) { eqBag.push({ id: it.id, grade: it.grade }); put = true; } }
        if (!put) continue; gold -= it.price; spent += it.price; equipLog.bought++; T('equip', { id: it.id, grade: it.grade, price: it.price }); shopE.splice(e, 1); e--; n++; }
      for (var h = 0; h < shopH.length; h++) if (gold >= shopH[h].price) { T('buyHero', { id: shopH[h].id, price: shopH[h].price }); gold -= shopH[h].price; spent += shopH[h].price; gainHero(shopH[h].id, team, shopH[h].star); recruits.shopHero = (recruits.shopHero || 0) + 1; shopH.splice(h, 1); h--; n++; } // shortcut: 봇은 유물 다음 남은 골드로 영웅을 그냥 사요, 밸런스를 볼 때 고르는 기준을 넣어요
      return n; }
    var shopH = rollShopHeroes(data, rnd, 1, 0), eqBag = [], shopE = rollShopEquip(data, rnd, 1, 0), equipLog = { bought: 0, swapped: 0 }; /* 2026-12-15 장비: 가방·상점 장비 줄 */
    var LF = data.life && data.life.enabled ? data.life : null, life = LF ? LF.max : 0, stood = false, streak = 0, runs = [], runStart = 0, lossGoldSum = 0;
    // 체력이 0이 되면 판 전체를 처음(1-1)으로: 영웅·스킬·골드·마나스톤·경험치를 모두 잃어요
    function resetRun() { T('reset', { best: best }); runNo++; runs.push({ best: best, time: time - runStart }); runStart = time;
      units.length = 0; levels = {}; startHero();
      skills.length = 0; pads = {}; gold = C.startGold || 0; mana = 0; xp = 0; mimicXp = 0; plv = 1; stage = 0; best = 0; tries = 0; streak = 0; bellPaidN = 0; life = LF.max; stood = false; lastHp = 0; crys = crystalStart(data, rnd) || []; crysCells = crystalCells(data, rnd); shop = rollShop(data, rnd, 1, skills); shopH = rollShopHeroes(data, rnd, 1, 0); eqBag.length = 0; shopE = rollShopEquip(data, rnd, 1, 0); /* 2026-12-15 장비는 한 판만 */ T('start', { heroes: units.map(function (u) { return u.id; }) }); }
    var killGoldSum = 0; var lastHp = 0, bells = { rung: 0, lost: 0 }, fails = [], bellPaidN = 0; // bellPaidN: 이 판에서 골드를 이미 받은 종 횟수 // fails[n] = 스테이지 n에서 진 횟수
    var crys = crystalStart(data, rnd) || [], crysCells = crystalCells(data, rnd); // 2026-11-27 봇: 수정 슬롯(수정 상인 전엔 시작 수정만)
    var potions = []; // 2026-11-26 봇: 들고 있는 물약 id(최대 player.potion, 레벨별). 다음 일반 전투에 모두 마셔요
    var events = { goblin: { seen: 0, caught: 0, missed: 0 }, merchant: { seen: 0, bought: 0 }, merc: { seen: 0, hired: 0 }, campfire: { seen: 0 }, chest: { seen: 0, tiers: 0, gold: 0 } };
    startHero(); T('start', { heroes: units.map(function (u) { return u.id; }) }); // 첫 영웅 (모닥불이면 3명 중 룰렛으로 1명)
    // 이벤트 스테이지(모닥불·방랑상인·보물상자)는 스테이지 수를 쓰지 않아요: 시작 모닥불 뒤 첫 전투가 1-1이고, 판 중 이벤트는 n과 n+1 사이(n.5)예요
    var arrived = false; // 새 스테이지에 막 올라왔을 때만 이벤트 스테이지가 나올 수 있어요 (다시 도전할 때는 안 나와요)
    // 영웅 하나 얻기 (용병·상인): 백팩이 꽉 차면 백팩에서 가장 약한 영웅보다 셀 때만 바꿔요. 반환: 얻었으면 true
    // 영웅 하나 얻기: 새 개체로 들어오고, 같은 영웅·같은 등급이 있으면 봇은 바로 합쳐요.
    // 백팩(전장에 없는 영웅)이 R.bag을 넘으면 가장 약한 영웅을 버려요. 반환: 새 영웅이 남았으면 true
    function gainHero(id, team, star) {
      var u = newUnit(units, id, star || 1); rankRandom(data, u, heroGrade(data, id) - 1 + (star || 1) - 1); levels[id] = levels[id] || data.startLevel; recruits['new']++;
      var m = autoMerge(data, units, eqBag); recruits.merge += m; if (m) T('merge', { id: id, n: m });
      var inTeam = team.map(function (x) { return x.uid; }), kept = true;
      for (;;) { var bag = units.filter(function (x) { return inTeam.indexOf(x.uid) < 0; }); if (bag.length <= (data.player ? perk(data, plv).bag : R.bag)) break;
        // 버릴 영웅: 합성 짝(같은 영웅)이 있으면 한 단계 위 성급의 힘으로 쳐서 남겨요 (★1만 계속 버리면 ★3까지 못 가요)
        var mx = (R.merge && R.merge.maxStar) || R.maxStar || 3, val = function (x) { var pair = units.some(function (y) { return y !== x && y.id === x.id; });
          return power(data, x.id, data.startLevel, pair ? Math.min(mx, x.star + 1) : x.star); };
        var wk = bag.sort(function (a, b) { return val(a) - val(b); })[0];
        if (wk === u) kept = false;
        var host = !(data.transcend || {}).at && units.filter(function (x) { return x !== wk && inTeam.indexOf(x.uid) >= 0 && canTranscend(data, x, wk); }).sort(function (a, b) { return (canTranscend(data, b, wk) === 'up') - (canTranscend(data, a, wk) === 'up') || val(b) - val(a); })[0];
        if (host) { T('transcend', { host: host.id, mat: wk.id }); transcend(data, units, host.uid, wk.uid, eqBag); recruits.transcend = (recruits.transcend || 0) + 1; } // 봇: 버릴 영웅은 전장 영웅에 초월 재료로 넣어요 (같은 스킬 승급 먼저)
        else { T('drop', { id: wk.id }); equipBack(wk, eqBag); units.splice(units.indexOf(wk), 1); recruits.dropped++; } }
      return kept; }
    function giveBonus(b) { if (!b) return; recruits.bonus = (recruits.bonus || 0) + 1; if (b.type === 'g') gold += b.amt; else if (b.type === 'm') { mana += b.amt; manaGot += b.amt; } else if (canTake(data, skills, b.id, data.player ? perk(data, plv).skillSlots : 0)) takeSkill(data, skills, b.id); }
    function roster() { units.forEach(function (u) { while (u.rkPend) rankPick(data, u, (u.rkPend[0][1] && u.rkPend[0][1].n > u.rkPend[0][0].n) ? 1 : 0); }); /* 2026-12-07 봇: 칸 카드는 칸 수가 큰 쪽(같으면 첫 장) */ return units.map(function (u) { var bs = unitBattleSpec(data, u); return { uid: u.uid, id: u.id, level: C.heroLv === 'player' ? heroLevel(data, plv) : levels[u.id] || data.startLevel, star: u.star, ultLv: bs.ultLv, extra: bs.extra, rk: bs.rk, alt: bs.alt, keep: bs.keep, eq: bs.eq }; }); }
    while (stage < total && time < maxT) {
      // 종 전략: opts.bell = 'never' | 'always' | 'smart'(앞 판을 여유 있게 이겼으면 울려요) 또는 숫자
      var bp = opts.bell || 'never', bellN = typeof bp === 'number' ? bp : bp === 'always' ? (data.bell ? data.bell.max : 0) : bp === 'smart' ? (lastHp > 0.75 ? 2 : lastHp > 0.5 ? 1 : 0) : 0;
      var ev = rollEvent(data, stage, rnd, plv, { battleOnly: !arrived, team: units.map(function (x) { return x.id; }) }); if (ev && ev.kind === 'fork') { var fko = ev.options.map(function (o) { return o.kind; }); ev = ev.options[Math.floor(rnd() * ev.options.length)]; T('fork', { opts: fko, pick: ev.kind }); } arrived = false; // 봇: 갈림길은 아무거나
      var team = autoFormation(data, roster(), costCap(data, best), data.player ? perk(data, plv).field : 0), st = stageTeam(data, stage, ev, bellN, plv);
      if (ev && ev.kind === 'merchant' && merchantNoBattle(data)) bellN = 0;
      bellN = Math.min(bellN, bellMax(data, stage, ev)); bells.rung += bellN; var bellPaid = ev && ev.kind === 'chest' ? 0 : (bellN > bellPaidN ? bellGold(data, stage, bellPaidN, bellN, plv) : 0); gold += bellPaid; bellPaidN = Math.max(bellPaidN, bellN); // 같은 판에서 이미 받은 종 골드는 다시 안 줘요(2026-11-24)
      if (ev) { events[ev.kind] = events[ev.kind] || { seen: 0 }; events[ev.kind].seen++; T('event', { kind: ev.kind }); }
      if (ev && ev.kind === 'crystalShop') { /* 봇: 2번 슬롯이 비었으면 첫 수정을 사요(바꿔 끼우기는 안 함) */ var cid = (ev.ids || [])[0], CRx = crystalById(data, cid); events.crystalShop = events.crystalShop || {}; if (CRx && crys.length > 1 && !crys[1] && gold >= CRx.price * 2) { gold -= CRx.price; spent += CRx.price; crys[1] = cid; T('buyCrystal', { id: cid, price: CRx.price }); events.crystalShop.bought = (events.crystalShop.bought || 0) + 1; } continue; }
      if (ev && ev.kind === 'swampShop') { var HOLD = data.player ? perk(data, plv).potion : 2; (ev.ids || []).forEach(function (pid) { var P = potionById(data, pid); if (P && potions.length < HOLD && gold >= P.price * 2) { gold -= P.price; spent += P.price; potions.push(pid); T('buyPotion', { id: pid, price: P.price }); events.swampShop.bought = (events.swampShop.bought || 0) + 1; } }); continue; } // 봇: 늪지 상인은 골드가 값의 2배 이상이면 칸이 찰 때까지 사요
      if (ev && ev.kind === 'merchant' && merchantNoBattle(data)) { // 방랑상인 판: 싸우지 않고 특별 상점만 열고 넘어가요
        rollMerchant(data, stage, rnd, plv, skills).forEach(function (it) {
          var have = it.cur === 'mana' ? mana : gold; if (have < it.price) return;
          var ok = it.type === 's' ? canTake(data, skills, it.id, data.player ? perk(data, plv).skillSlots : 0) && (takeSkill(data, skills, it.id), true) : gainHero(it.id, team, it.star);
          if (!ok) return; T(it.type === 's' ? 'buy' : 'buyHero', { id: it.id, price: it.price, cur: it.cur, from: 'merchant' }); if (it.cur === 'mana') { mana -= it.price; manaSpent += it.price; } else { gold -= it.price; spent += it.price; } events.merchant.bought++; });
        continue; } // 이벤트 스테이지: 스테이지는 그대로, 바로 그 스테이지 전투로 가요
      if (ev && ev.kind === 'chest') { // 보물상자 판: 지지 않아요. 입힌 피해 구간만큼 보상받고 넘어가요
        var cres = applyKeep(units, battle(data, padTeam(team, pads), st.team, { seed: seed + attempts * 31, modules: opts.modules, skills: skills, enemySkills: [] })); attempts++; time += cres.time; battleTime += cres.time;
        var cr = chestReward(data, stage, bellN, 1 - cres.enemyLeft, plv); gold += cr.gold; mana += cr.mana; manaGot += cr.mana;
        for (var cs = 0; cs < cr.scroll; cs++) { var sid = rollScroll(data, rnd, plv, skills, units.map(function (x) { return x.id; })); if (sid && canTake(data, skills, sid, data.player ? perk(data, plv).skillSlots : 0)) takeSkill(data, skills, sid); }
        T('chest', { tier: cr.tier, gold: cr.gold, mana: cr.mana, scroll: cr.scroll }); events.chest.tiers = (events.chest.tiers || 0) + cr.tier; events.chest.gold = (events.chest.gold || 0) + cr.gold;
        shop = rollShop(data, rnd, plv, skills, units.map(function (x) { return x.id; })); rerolls = 0; continue; }
      if (ev && ev.kind === 'mimic') { /* 미믹 판(2026-11-26): 지지 않아요. 잡은 미믹마다 보상(골드, 왕관은 유물+골드) */
        var mmres = applyKeep(units, battle(data, padTeam(team, pads), st.team, { seed: seed + attempts * 31, modules: opts.modules, skills: skills, enemySkills: [] })); attempts++; time += mmres.time; battleTime += mmres.time;
        events.mimic = events.mimic || {}; events.mimic.seen = (events.mimic.seen || 0) + 1; events.mimic.gold = events.mimic.gold || 0; events.mimic.killed = events.mimic.killed || 0;
        mobLoot(st, mmres.units).forEach(function (key) { var mk = lootParse(key); if (mk.type === 'g') { gold += mk.amt; events.mimic.gold += mk.amt; } else if (mk.type === 's' && canTake(data, skills, mk.id, data.player ? perk(data, plv).skillSlots : 0)) takeSkill(data, skills, mk.id); });
        var mk2 = mmres.units.filter(function (x) { return x.side === 'E' && !x.alive && !x.escaped; }).length; events.mimic.killed += mk2; T('mimic', { killed: mk2 }); if (data.player) mimicXp += (data.player.xpPerKill || 1) * mk2; /* 2026-11-29 미믹 1마리당 경험치(화면과 같게, 사용자: "1마리당 1씩 줘"). shortcut: 다음 전투 경험치에 합쳐 레벨업(상점 한 번은 예전 레벨), 바로 올려야 하면 레벨업 처리를 함수로 빼기 */
        shop = rollShop(data, rnd, plv, skills, units.map(function (x) { return x.id; })); rerolls = 0; continue; }
      if (ev && ev.kind === 'mobs') { // 몹 무리 판: 지지 않아요. 몹을 쓰러뜨리면 그 몹의 drops 칸 중 1개를 받고 넘어가요
        var mres = applyKeep(units, battle(data, padTeam(team, pads), st.team, { seed: seed + attempts * 31, modules: opts.modules, skills: skills, enemySkills: [] })); attempts++; time += mres.time; battleTime += mres.time;
        var mpool = mobLoot(st, mres.units); T('mobs', { loot: mpool }); events.mobs.killed = (events.mobs.killed || 0) + mpool.length;
        mpool.forEach(function (key) { var mk = lootParse(key); events.mobs[mk.type] = (events.mobs[mk.type] || 0) + 1;
          if (mk.type === 'p') { var fs2 = data.battle.arena.lines ? data.battle.arena.pos.length : data.player ? perk(data, plv).field : data.recruit.fieldSlots; var emp = []; for (var ps = 0; ps < fs2; ps++) if (!pads[ps]) emp.push(ps); if (emp.length) pads[emp[Math.floor(rnd() * emp.length)]] = mk.id; } // 빈 칸 중 무작위 한 곳 (꽉 차면 버려요)
          else if (mk.type === 'g') gold += mk.amt; else if (mk.type === 'm') { mana += mk.amt; manaGot += mk.amt; } else if (canTake(data, skills, mk.id, data.player ? perk(data, plv).skillSlots : 0)) takeSkill(data, skills, mk.id); }); // 쓰러뜨린 몹의 전리품 전부
        shop = rollShop(data, rnd, plv, skills, units.map(function (x) { return x.id; })); rerolls = 0; continue; }
      if (ev && data.transcend && ev.kind === data.transcend.at) { // 초월 제단: 백팩 영웅을 전장 영웅에 초월 재료로 넣고 넘어가요 (같은 스킬 승급 먼저)
        units.filter(function (x) { return team.every(function (t) { return t.uid !== x.uid; }); }).forEach(function (wk) {
          var host = units.filter(function (x) { return team.some(function (t) { return t.uid === x.uid; }) && canTranscend(data, x, wk); }).sort(function (a, b) { return (canTranscend(data, b, wk) === 'up') - (canTranscend(data, a, wk) === 'up'); })[0];
          if (host) { transcend(data, units, host.uid, wk.uid, eqBag); recruits.transcend = (recruits.transcend || 0) + 1; } });
        continue; }
      if (ev && ev.kind === 'dais') { /* 봇: 다시 돌리지 않고, 양탄자 없는 무작위 칸(rollDaisCell)에 놓아요. 다 차 있으면 그 칸을 덮어요 */ events.dais.got = (events.dais.got || 0) + 1; T('dais', { tag: ev.tag }); pads[rollDaisCell(data, rnd, pads)] = ev.tag; continue; }
      if (ev && ev.kind === 'groll') { events.groll = events.groll || { passed: 0 }; events.groll.passed++; continue; } // 봇: 돈고블린 룰렛은 안 돌리고 지나가요
      if (ev && ev.kind === 'oddeven') { events.oddeven.passed = (events.oddeven.passed || 0) + 1; continue; } // 봇: 내기는 안 하고 지나가요(기대값 0)
      if (ev && ev.kind === 'fairy') { if (ev.ids.length) { var fid = ev.ids[lootPick(data, ev.ids, plv, rnd, stage)]; if (canTake(data, skills, fid, data.player ? perk(data, plv).skillSlots : 0)) { T('relic', { id: fid, from: 'fairy' }); takeSkill(data, skills, fid); } } continue; } // 요정: 룰렛으로 유물 1개
      if (ev && ev.kind === 'campfire') { var ci = lootPick(data, ev.ids, plv, rnd, stage, ev.stars); T('hero', { id: ev.ids[ci], from: 'campfire' }); gainHero(ev.ids[ci], team, ev.stars && ev.stars[ci]); giveBonus(ev.bonus && ev.bonus[ci]); continue; } // 모닥불: 싸우지 않고 1명 얻고, 같은 스테이지 전투로 가요
      var plvAt = plv; // 클리어 골드·전리품은 화면처럼 전투 시작 때 레벨로 (2026-11-24)
      var res = applyKeep(units, battle(data, padTeam(team, pads), st.team, { seed: seed + attempts * 31, modules: opts.modules, skills: skills, enemySkills: st.skills, curse: st.curse, potions: potions.map(function (id) { return { id: id }; }), crystal: crysCells ? { cells: crysCells, ids: crys.filter(Boolean), more: st.crystalMore } : null })); if (potions.length) { events.potionDrunk = (events.potionDrunk || 0) + potions.length; potions = []; } // 물약은 마신 전투가 끝나면 사라져요
      attempts++; tries++; time += res.time; battleTime += res.time;
      T('battle', { name: st.name, boss: st.boss, win: res.win, hp: res.hpLeft, sec: res.time, bell: bellN, team: team.map(function (x) { return x.id; }), tlv: team.length ? team[0].level : 0, foe: st.team.map(function (x) { return x.id; }), myPow: sidePower(data, team, skills, 'A'), foePow: sidePower(data, st.team, st.skills, 'E'), relics: skills.length, ev: ev ? ev.kind : null, det: trace ? battleDet(st, team, res) : null }); /* 2026-12-15 det: 전투마다 적 상태·결과값(사용자: "매 판마다 적과 싸울 때 적 상태랑 결과값 알려줘") */
      if (data.player) { var gx = data.player.xpPerKill * res.units.filter(function (x) { return x.side === 'E' && !x.alive && !x.escaped; }).length; var kg = (data.player.killGold || 0) * res.units.filter(function (x) { return x.side === 'E' && !x.alive && !x.escaped && x.mob !== 'chest'; }).length; gold += kg; killGoldSum += kg; /* 2026-12-15 처치 골드(이기든 지든) */ if (!res.win) gx = Math.max(gx, data.player.xpLoseMin || 0); T('gain', { gold: kg, xp: gx }); xp += gx + mimicXp; mimicXp = 0; var plv0 = plv; plv = playerLevel(data, xp).level; if (plv > plv0) T('levelup', { from: plv0, to: plv }); if (LF && LF.perLevel) life += (plv - plv0) * LF.perLevel;
        for (var lp = plv0; lp < plv && data.player.levelPick; lp++) { var LK = levelPickKind(data, lp + 1, units, skills); // 레벨마다 하나만, 번갈아
          if (LK === 'relic') { var rid = levelPickRoll(data, rnd, 'relic', units, skills); if (rid) { T('relic', { id: rid, from: 'level' }); takeSkill(data, skills, rid); recruits.lvRelic = (recruits.lvRelic || 0) + 1; } } else if (LK === 'skill') { var sid2 = levelPickRoll(data, rnd, 'skill', units, skills); if (sid2 != null && skillUp(data, units, sid2)) { T('skillUp', { id: (units.filter(function (x) { return x.uid === sid2; })[0] || {}).id }); recruits.lvSkill = (recruits.lvSkill || 0) + 1; } } } }
      if (res.win) { shop = rollShop(data, rnd, plv, skills, units.map(function (x) { return x.id; }), stage + 1); shopH = rollShopHeroes(data, rnd, plv, stage + 1); shopE = rollShopEquip(data, rnd, plv, stage + 1); rerolls = 0; // 판을 깨야 상점이 새로 채워져요
        var reward = stageReward(data, stage, bellN, ev, plvAt); lastHp = res.hpLeft;
        gold += reward; T('reward', { gold: reward });
        // 특수 몹 보상
        if (ev && ev.kind === 'goblin') { if (res.units.some(function (x) { return x.mob === 'goblin' && !x.alive && !x.escaped; })) { gold += Math.round(reward * data.events.goblin.goldMul); events.goblin.caught++; T('goblin', { gold: Math.round(reward * data.events.goblin.goldMul) }); } else events.goblin.missed++; }
        if (ev && ev.kind === 'merc') { if (gold >= ev.price && gainHero(ev.id, team, ev.star)) { T('buyHero', { id: ev.id, price: ev.price, from: 'merc' }); gold -= ev.price; spent += ev.price; events.merc.hired++; } }
        if (ev && ev.kind === 'merchant') { rollMerchant(data, stage, rnd, plv).forEach(function (it) {
          if (gold < it.price) return;
          if (it.type === 's' && canTake(data, skills, it.id, data.player ? perk(data, plv).skillSlots : 0)) { T('buy', { id: it.id, price: it.price, from: 'merchant' }); gold -= it.price; spent += it.price; takeSkill(data, skills, it.id); events.merchant.bought++; }
          else if (it.type === 'h' && gainHero(it.id, team, it.star)) { T('buyHero', { id: it.id, price: it.price, from: 'merchant' }); gold -= it.price; spent += it.price; events.merchant.bought++; } }); }
        // 전리품: 영웅·스킬·골드 칸 중 하나 무작위
        // 전리품 1개: 나온 걸 받거나, 버리고 다시 돌려요. 봇은 골드 주머니(꽝)가 나오면 돈이 될 때 버리고 다시 돌려요
        var pool = lootPool(data, st, rnd, plvAt), cur = lootPick(data, pool, plvAt, rnd, stage), rr = 0;
        while (lootParse(pool[cur]).type === 'g' && pool.some(function (k2) { return lootParse(k2).type !== 'g'; }) && rr < rerollMax(data, plv) && gold >= lootRerollPrice(data, rr, stage - 1)) {
          var rp2 = lootRerollPrice(data, rr, stage - 1); gold -= rp2; spent += rp2; rr++; recruits.reroll = (recruits.reroll || 0) + 1;
          pool.splice(cur, 1); cur = lootPick(data, pool, plvAt, rnd, stage); }
        var pk = lootParse(pool[cur]), got = null, kind; T('loot', { key: pool[cur], type: pk.type, id: pk.id, amt: pk.amt, rerolls: rr });
        if (pk.type === 'g') { gold += pk.amt; recruits.gold = (recruits.gold || 0) + 1; }
        else if (pk.type === 'm') { mana += pk.amt; manaGot += pk.amt; }
        else if (pk.type === 's') { if (canTake(data, skills, pk.id, data.player ? perk(data, plv).skillSlots : 0)) takeSkill(data, skills, pk.id); recruits.skill = (recruits.skill || 0) + 1; }
        else got = pk.id;
        if (got) { kind = gainHero(got, team, pk.star) ? 'new' : 'dropped'; var gb = st.team.filter(function (x) { return x.id === got && x.bonus; })[0]; giveBonus(gb && gb.bonus); }
        log.push({ stage: stage, name: st.name, wall: st.wall, boss: st.boss, tries: tries, time: time, teamLv: team.map(function (x) { return x.level; }), comp: team.map(function (x) { return [x.star || 1, x.grade || 1]; }), /* 2026-11-28 밸런스 툴: 출전 팀의 [별, 등급] */ plv: plv, field: team.length, battle: res.time, hpLeft: res.hpLeft, got: got, kind: kind, owned: units.length, maxStar: units.reduce(function (m, u) { return Math.max(m, u.star); }, 1), maxGrade: units.reduce(function (m, u) { return Math.max(m, heroGrade(data, u.id)); }, 1), myPow: sidePower(data, team, skills, 'A'), foePow: sidePower(data, st.team, st.skills, 'E') }); // 2026-11-27 밸런스 툴(힘 곡선)용 전투력
        if (LF) { streak = 0; if (st.boss && LF.recoverOnBoss) life = Math.max(life, LF.max); } // 장 보스를 깨면 체력이 다 차요
        stage++; tries = 0; bellPaidN = 0; best = Math.max(best, stage); arrived = true;
        shopping();
        continue;
      }
      lastHp = 0; fails[stage] = (fails[stage] || 0) + 1; if (bellN) bells.lost++; // 2026-11-23: 종 골드는 져도 그대로 (난이도를 올린 값)
      if (LF) { // 체력: 살아남은 적만큼 깎이고, 위로금을 받고, 같은 판에 다시 도전해요. 0이 되면 판 전체가 끝나요
        streak++; var kills = res.units.filter(function (x) { return x.side === 'E' && !x.alive && !x.escaped && !x.mob; }).length;
        var lg = lossGold(data, stage, kills, streak, dmgFrac(res.units)); gold += lg; lossGoldSum += lg;
        var ld0 = lossDamage(data, res.units); T('lose', { heart: ld0, consolation: lg, life: life - ld0 }); life -= ld0; if (life <= 0 && LF.lastStand && !stood) { life = 1; stood = true; } if (life <= 0) { resetRun(); continue; }
        if (LF.loseCampfire) { var lcs = [], lcf = rollCampfire(data, rnd, plv, stage, lcs); if (lcf.length) { var lci = lootPick(data, lcf, plv, rnd, stage, lcs); gainHero(lcf[lci], team, lcs[lci]); recruits.loseCampfire = (recruits.loseCampfire || 0) + 1; } } // 진 뒤 모닥불: 영웅 1명
        } // 진 판 전리품 룰렛(lossLoot)은 2026-11-25에 지움
      else if (C.loseStepBack && stage > 0) stage = Math.max(0, stage - C.loseStepBack); // 지면 앞 스테이지로
      var bought = shopping();
      if (data.levelCost.enabled !== false) for (;;) { // 골드 레벨업 (꺼져 있으면 건너뛰어요)
        var lowest = team.slice().sort(function (a, b) { return levels[a.id] - levels[b.id]; })[0];
        var lv = levels[lowest.id]; if (lv >= data.levelCost.maxLevel) break;
        var cost = levelCost(data, lv); if (gold < cost) break;
        T('goldLevel', { id: lowest.id, price: cost }); gold -= cost; levels[lowest.id]++; bought++;
        team = team.map(function (x) { x.level = levels[x.id]; return x; });
      }
      if (!bought) {
        // 방치 보상을 기다려요: 진열된 스킬 중 살 수 있는 가장 싼 것만큼 (없으면 새로고침 비용만큼) 쌓일 때까지
        if (C.idle.enabled === false) { if (C.loseStepBack || LF) continue; stuck = true; break; }
        var perMin = C.idle.base * Math.pow(C.idle.growth, stage);
        var takeable = shop.filter(function (id) { return canTake(data, skills, id); }).map(function (id) { return skillPrice(data, id, stage); });
        var anyRoom = data.skills.list.some(function (x) { return canTake(data, skills, x.id); });
        if (!anyRoom) { stuck = true; break; } // 스킬도 다 찼고 레벨업도 없으면 더 강해질 방법이 없어요
        var need;
        if (takeable.length) need = Math.min.apply(null, takeable) - gold;
        else { var rp = refreshPrice(data, rerolls); if (gold >= rp && rerolls < (data.shop.refreshMax != null ? data.shop.refreshMax : Infinity) /* 2026-11-27 0이면 리셋 없음(예전엔 0이 무제한이 됨) */) { T('refresh', { price: rp }); gold -= rp; spent += rp; rerolls++; shop = rollShop(data, rnd, plv, skills, units.map(function (x) { return x.id; })); continue; } need = rp - gold; }
        var wait = Math.max(60, Math.ceil(need / perMin) * 60);
        T('idle', { sec: wait, gold: Math.round(perMin * wait / 60) }); gold += perMin * wait / 60; time += wait; idleTime += wait;
      }
    }
    return { trace: trace, cleared: stage, total: total, time: time, battleTime: battleTime, idleTime: idleTime, attempts: attempts, log: log, levels: levels, owned: units, units: units, recruits: recruits, skills: skills, spent: spent, sold: sold, stuck: stuck, xp: xp, plv: plv, events: events, bells: bells, fails: fails, gold: gold, runs: runs, life: life, lossGold: lossGoldSum, killGold: killGoldSum, equip: { bought: equipLog.bought, swapped: equipLog.swapped, bag: eqBag.slice(), worn: units.reduce(function (s, u) { return s + (u.eq || []).filter(Boolean).length; }, 0) }, mana: { got: manaGot, spent: manaSpent, left: mana } };
  }

  // ───── 플레이어 체력 (life) ─────
  // 진 판에서 살아남은 적 1명마다 깎이는 체력: base + perGrade × (등급 − 1). 보스는 + bossExtra. 돈고블린·도망친 적은 안 깎아요
  // units: battle 결과의 units (side E만 봐요)
  function lossDamage(data, units) { var L = data.life; if (!L || !L.enabled) return 0; var d = 0;
    units.forEach(function (x) { if (x.side !== 'E' || !x.alive || x.escaped || x.mob) return; d += L.base + L.perGrade * (heroGrade(data, x.id) - 1) + (x.boss ? (L.bossExtra || 0) : 0); });
    return d; }
  // 진 판 위로금: 클리어 골드 × perKill × 쓰러뜨린 적 수 × (1 + streakBonus × (연패 − 1), 최대 streakMax연패)
  // 위로금. frac = 적에게 준 피해 비율(0~1, dmgFrac). perDamage가 없으면 예전 방식(처치 수 × perKill)
  function lossGold(data, n, kills, streak, frac) { var L = data.life; if (!L || !L.enabled || !L.consolation) return 0; var CO = L.consolation, C = data.campaign;
    var k = 1 + (CO.streakBonus || 0) * (Math.min(streak || 1, CO.streakMax || 3) - 1), amt = CO.perDamage != null ? CO.perDamage * Math.max(CO.min || 0, frac || 0) : (CO.perKill || 0) * kills;
    return Math.max(CO.minGold || 0, Math.round(C.reward.base * Math.pow(C.reward.growth, n) * amt * k)); }
  // 적 팀에 준 피해 비율: (최대 체력 − 남은 체력) 합 ÷ 최대 체력 합 (전투 결과 units)
  function dmgFrac(units) { var mx = 0, lost = 0; (units || []).forEach(function (u) { if (u.side !== 'E') return; mx += u.maxHp; lost += u.maxHp - Math.max(0, u.alive ? u.hp : 0); }); return mx ? lost / mx : 0; }



  // 요소 하나만 바꿔 같은 시드로 캠페인을 돌려 비교
  function compare(data, key, a, b, opts) {
    opts = opts || {};
    var seeds = opts.seeds || [1, 2, 3], out = {};
    [a, b].forEach(function (pick) {
      var runs = seeds.map(function (s) { var m = {}; for (var k in (opts.modules || {})) m[k] = opts.modules[k]; m[key] = pick; return campaign(data, { seed: s, modules: m, maxHours: opts.maxHours }); });
      out[pick] = runs;
    });
    return out;
  }

  var api = { equipDef: equipDef, equipValue: equipValue, equipStats: equipStats, equipPrice: equipPrice, equipSellPrice: equipSellPrice, rollShopEquip: rollShopEquip, equipPut: equipPut, equipBack: equipBack, startRelic: startRelic, battle: battle, createBattle: createBattle, chapterData: chapterData, potionById: potionById, crystalById: crystalById, powerCurve: powerCurve, sidePower: sidePower, crystalStart: crystalStart, crystalText: crystalText, crystalCells: crystalCells, rollCrystals: rollCrystals, crystalSellPrice: crystalSellPrice, difficultyData: difficultyData, chapterInfo: chapterInfo, metaData: metaData, metaNext: metaNext, metaBuy: metaBuy, metaRefund: metaRefund, metaStatus: metaStatus, metaNode: metaNode, metaBase: metaBase, metaMedals: metaMedals, potionSellPrice: potionSellPrice, rollPotions: rollPotions, stageTeam: stageTeam, heroLevel: heroLevel, levelPickRoll: levelPickRoll, levelPickKind: levelPickKind, skillUp: skillUp, startExtras: startExtras, bellFx: bellFx, stageLevel: stageLevel, stageName: stageName, stageCount: stageCount, autoFormation: autoFormation,
    campaign: campaign, compare: compare, lossDamage: lossDamage, lossGold: lossGold, dmgFrac: dmgFrac, levelCost: levelCost, heroById: heroById, makeRng: makeRng,
    costCap: costCap, starMul: starMul, starMuls: starMuls, gradeMul: gradeMul, heroGrade: heroGrade, pickHeroByGrade: pickHeroByGrade, effectLevels: effectLevels, relicPowerMul: relicPowerMul, passiveValue: passiveValue, power: power, newUnit: newUnit, canMerge: canMerge, mergeUnits: mergeUnits, autoMerge: autoMerge, gainUnit: gainUnit,
    skillById: skillById, applyKeep: applyKeep, gradeRow: gradeRow, gradeLvOf: gradeLvOf, heroSellPrice: heroSellPrice, relicTargets: relicTargets, heroBonus: heroBonus, isBoss: isBoss, critChance: critChance, lootPool: lootPool, lootPick: lootPick, chestGrade: chestGrade, chestTiers: chestTiers, mobLoot: mobLoot, grollCost: grollCost, grollSpins: grollSpins, rollGroll: rollGroll, oddEvenBet: oddEvenBet, oddEvenResult: oddEvenResult, padTeam: padTeam, lootParse: lootParse, lootRerollPrice: lootRerollPrice, rerollMax: rerollMax, rollEvent: rollEvent, rollDais: rollDais, rollDaisCell: rollDaisCell, daisRerolls: daisRerolls, eventRerolls: eventRerolls, rollCampfire: rollCampfire, campfireAtStart: campfireAtStart, stageReward: stageReward, bellMax: bellMax, bellGold: bellGold, rollMerchant: rollMerchant, isEventStage: isEventStage, unitSkills: unitSkills, canTranscend: canTranscend, transcend: transcend, unitBattleSpec: unitBattleSpec, unitPower: unitPower, skillPool: skillPool, merchantPrice: merchantPrice, merchantOff: merchantOff, merchantNoBattle: merchantNoBattle, chestReward: chestReward, rollScroll: rollScroll, mercPrice: mercPrice, skillPrice: skillPrice, skillManaPrice: skillManaPrice, skillBuyPrice: skillBuyPrice, skillGradeNow: skillGradeNow, skillMaxLevel: skillMaxLevel, refreshPrice: refreshPrice, rollShop: rollShop, rollShopHeroes: rollShopHeroes, canTake: canTake, takeSkill: takeSkill, playerLevel: playerLevel, perk: perk, skillSellPrice: skillSellPrice, sellSkill: sellSkill, rankCards: rankCards, rankPick: rankPick, rankApply: rankApply, rankRandom: rankRandom, rankedUlt: rankedUlt, rankValue: rankValue, ultDesc: ultDesc, heroUlt: heroUlt };
  if (typeof module !== 'undefined') module.exports = api; else root.IdleEngine = api;
})(this);
