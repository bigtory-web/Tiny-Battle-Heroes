class_name Rules
extends RefCounted
## 캠페인 진행 규칙. 원래 engine.js의 스테이지 적 팀, 보상, 레벨, 전리품, 상점, 합성 함수를 그대로 옮겼어요.
## 같은 데이터와 같은 난수를 주면 원작과 같은 값이 나와요(tests/rules_test.gd로 확인).
## 이벤트(상인·미믹·종 등)는 아직 옮기지 않았어요. ev는 null 또는 모닥불만 받아요.

## Math.random 대신 쓰는 난수. 시험할 때 시드 난수로 바꿔 끼워요.
static var random: Callable = Callable()


static func rand() -> float:
	return random.call() if random.is_valid() else randf()


static func _fl(x: float) -> int:
	return int(floorf(x))


static func _arr(v) -> Array:
	return v if v is Array else []


static func _d(v) -> Dictionary:
	return v if v is Dictionary else {}


static func hero(d: Dictionary, id) -> Dictionary:
	return _d(GameDB.hero_by_id(d, id))


# ───── 스테이지 ─────
static func stage_count(d: Dictionary) -> int:
	return int(d.campaign.chapters) * int(d.campaign.perChapter)


static func is_boss(d: Dictionary, n: int) -> bool:
	var C: Dictionary = d.campaign
	var i := n % int(C.perChapter) + 1
	var B: Array = _arr(C.get("bossAt")) if C.get("bossAt") != null else [C.perChapter]
	for b in B:
		if int(b) == i:
			return true
	return false


static func stage_name(d: Dictionary, n: int) -> String:
	var C: Dictionary = d.campaign
	return "%d-%d" % [n / int(C.perChapter) + int(JS.orv(C.get("chapterNo"), 1)), n % int(C.perChapter) + 1]


static func from_table(arr: Array, n: int):
	return arr[mini(n, arr.size() - 1)]


static func stage_level(d: Dictionary, n: int) -> int:
	var C: Dictionary = d.campaign
	if C.get("enemyLv") != null:
		return int(from_table(C.enemyLv, n))
	var S = C.levelStep
	var lv := 1.0
	if S is Array:
		for i in n:
			lv += float(S[mini(i / int(C.perChapter), S.size() - 1)])
	else:
		lv += n * float(S)
	if _arr(C.get("walls")).has(float(n)) or _arr(C.get("walls")).has(n):
		lv += float(C.wallBonus)
	return int(JS.jround(lv))


static func hero_level(d: Dictionary, plv: int) -> int:
	var C: Dictionary = d.campaign
	return plv + int(JS.num(C.get("heroLvPlus"))) if C.get("heroLv") == "player" else int(d.startLevel)


# ───── 플레이어 레벨 ─────
static func player_level(d: Dictionary, xp: int) -> Dictionary:
	var need: Array = d.player.need
	var lv := 1
	var left := xp
	while lv - 1 < need.size() and left >= int(need[lv - 1]):
		left -= int(need[lv - 1])
		lv += 1
	var mx := lv - 1 >= need.size()
	return {"level": lv, "cur": 0 if mx else left, "need": 0 if mx else int(need[lv - 1]), "max": mx}


static func _row(P: Dictionary, k: String, i: int, def):
	var t = P.get(k)
	if t is Array and t.size() > 0:
		return t[mini(i, t.size() - 1)]
	return def


static func perk(d: Dictionary, lv: int) -> Dictionary:
	var P: Dictionary = d.player
	var i := clampi(lv - 1, 0, P.field.size() - 1)
	return {"field": int(P.field[i]), "skillSlots": int(P.skillSlots[i]), "shopGrade": grade_row(d, "shopGrade", -1, i + 1),
		"shopSlots": int(_row(P, "shopSlots", i, 0)), "campfire": int(_row(P, "campfire", i, 0)), "clearGold": float(_row(P, "clearGold", i, 0)),
		"bag": mini(10, int(_row(P, "bag", i, d.recruit.get("bag", 5)))), "potion": int(_row(P, "potion", i, 2))}


# ───── 등급 표 ─────
## gn: 스테이지 번호, 없으면 -1 (그때는 플레이어 레벨 줄)
static func grade_lv_of(d: Dictionary, gn: int, plv: int) -> int:
	var G = JS.g(d.get("campaign"), "gradeLv")
	if gn >= 0 and G is Array:
		return int(from_table(G, gn))
	return maxi(plv, 1)


static func grade_table(d: Dictionary, tbl: String):
	var P: Dictionary = _d(d.get("player"))
	if tbl == "":
		tbl = "heroGrade"
	if P.get(tbl) != null:
		return P[tbl]
	var F = JS.g(P.get("gradeFrom"), tbl)
	var B = P.get(F.base) if F is Dictionary else null
	if B == null:
		return P.get("heroGrade")
	var out := []
	for i in B.size():
		out.append(B[mini(i + int(JS.num(F.get("shift"))), B.size() - 1)])
	return out


static func grade_row(d: Dictionary, tbl: String, gn: int, plv: int):
	var T = grade_table(d, tbl)
	if T == null:
		return null
	return T[clampi(grade_lv_of(d, gn, plv) - 1, 0, T.size() - 1)]


static func hero_grade(d: Dictionary, id) -> int:
	return GameDB.hero_grade(d, id)


static func hero_grade_at(d: Dictionary, id, star) -> int:
	return mini(4, hero_grade(d, id) + int(JS.orv(star, 1)) - 1)


static func _in_pool(d: Dictionary, h: Dictionary) -> bool:
	var PL = d.recruit.get("pool")
	return PL == null or not (PL is Array) or PL.is_empty() or PL.has(h.id)


## 등급 확률로 영웅 하나. out을 주면 out.star = 합성 단계
static func pick_hero_by_grade(d: Dictionary, rnd: Callable, plv: int, exclude: Array, tbl: String, out = null) -> String:
	var T = grade_table(d, tbl) if d.get("player") != null else null
	var W: Array = T[clampi(plv - 1, 0, T.size() - 1)] if T != null else [1, 1, 1, 1, 1]
	var tot := 0.0
	for w in W:
		tot += float(w)
	var r: float = rnd.call() * tot
	var gg0 := 1
	for k in W.size():
		r -= float(W[k])
		if r < 0:
			gg0 = k + 1
			break
	var all := []
	for h in d.heroes:
		if h.get("art") != false and _in_pool(d, h):
			all.append(h)
	var top := 1
	for h in all:
		top = maxi(top, int(JS.orv(h.get("grade"), 1)))
	var g := mini(gg0, top)
	if out is Dictionary:
		out.star = 1
	var id := ""
	var CD: Dictionary = _d(d.campaign.get("chapterDef"))
	var FT = CD.get("featured")
	var FM := float(JS.orv(CD.get("featuredMul"), 1))
	var found := false
	for dd in 5:
		for sgn in [-1, 1]:
			var gg: int = g + dd * sgn
			var c := []
			for h in all:
				if int(JS.orv(h.get("grade"), 1)) == gg and not exclude.has(h.id):
					c.append(h)
			if c.size() > 0:
				if FT is Array and FM > 1:
					var tw := 0.0
					var ws := []
					for h in c:
						var w := FM if FT.has(h.id) else 1.0
						tw += w
						ws.append(w)
					var x: float = rnd.call() * tw
					for ci in c.size():
						x -= ws[ci]
						if x < 0:
							id = c[ci].id
							found = true
							break
					if found:
						break
				id = c[_fl(rnd.call() * c.size())].id
				found = true
				break
		if found:
			break
	if not found:
		id = all[_fl(rnd.call() * all.size())].id
	if out is Dictionary and gg0 > top:
		out.star = maxi(1, 1 + gg0 - hero_grade(d, id))
	return id


# ───── 유물(스킬) ─────
static func skill_pool(d: Dictionary) -> Array:
	var S: Dictionary = d.skills
	var PL = S.get("pool")
	var out := []
	for x in S.list:
		if (not JS.truthy(x.get("trigger")) or JS.truthy(S.get("triggerOn"))) and (PL == null or not (PL is Array) or PL.is_empty() or PL.has(x.id)):
			out.append(x)
	return out


static func skill_grade(d: Dictionary, id) -> int:
	return int(JS.orv(_d(GameDB.skill_by_id(d, id)).get("grade"), 1))


static func skill_grade_now(d: Dictionary, s: Dictionary) -> int:
	if JS.truthy(d.skills.get("gradeUp")):
		return mini(int(JS.orv(d.skills.get("maxGrade"), 4)), skill_grade(d, s.id) + int(JS.orv(s.get("level"), 1)) - 1)
	return skill_grade(d, s.id)


static func skill_max_level(d: Dictionary, id) -> int:
	if JS.truthy(d.skills.get("gradeUp")):
		return int(JS.orv(d.skills.get("maxGrade"), 4)) - skill_grade(d, id) + 1
	return int(d.skills.maxLevel)


static func _owned(owned: Array, id):
	for s in owned:
		if s.id == id:
			return s
	return null


static func can_take(d: Dictionary, owned: Array, id, slots: int) -> bool:
	var o = _owned(owned, id)
	if o != null:
		return int(o.level) < skill_max_level(d, id)
	return owned.size() < (slots if slots > 0 else int(d.skills.slots))


static func take_skill(d: Dictionary, owned: Array, id) -> void:
	var o = _owned(owned, id)
	if o != null:
		o.level = int(o.level) + 1
	else:
		owned.append({"id": id, "level": 1})


static func start_relic(d: Dictionary, hero_id):
	return _d(d.skills.get("startWith")).get(hero_id)


static func skill_price(d: Dictionary, id, cleared: int) -> int:
	return int(JS.jround(float(_d(GameDB.skill_by_id(d, id)).price) * pow(float(d.shop.priceGrowth), cleared)))


static func skill_mana_price(d: Dictionary, id, owned: Array) -> int:
	var MN = d.get("mana")
	if not (MN is Dictionary) or not JS.truthy(MN.get("enabled")):
		return 0
	var o = _owned(owned, id)
	var g := mini(int(JS.orv(d.skills.get("maxGrade"), 4)), skill_grade_now(d, o) + 1) if o != null else skill_grade(d, id)
	return int(JS.num(MN.skillCost.get(str(g))))


static func skill_buy_price(d: Dictionary, id, cleared: int, owned: Array) -> Dictionary:
	var mp := skill_mana_price(d, id, owned)
	if mp > 0 and JS.truthy(JS.g(d.get("mana"), "exclusive")):
		return {"gold": 0, "mana": mp}
	return {"gold": skill_price(d, id, cleared), "mana": mp}


static func skill_sell_price(d: Dictionary, s: Dictionary, cleared: int) -> int:
	var rate = d.shop.get("sellRate")
	return int(JS.jround(skill_price(d, s.id, cleared) * int(JS.orv(s.get("level"), 1)) * (0.5 if rate == null else float(rate))))


static func hero_sell_price(d: Dictionary, id, star: int) -> int:
	var G: Array = _arr(JS.g(d.recruit.get("sell"), "grade"))
	if G.is_empty():
		G = [5, 10, 20, 40]
	return int(float(G[mini(hero_grade(d, id), G.size()) - 1]) * pow(2, star - 1))


static func tag_fit(d: Dictionary, id, team) -> int:
	var d0 = GameDB.skill_by_id(d, id)
	var tg = d0.get("tag") if d0 is Dictionary else null
	if not JS.truthy(tg) or not (team is Array) or team.is_empty():
		return 0
	var k := "race" if tg.get("race") != null else ("job" if tg.get("job") != null else "el")
	var v = tg.get(k)
	if v is String and v == "*":
		return 0
	var vs: Array = v if v is Array else [v]
	var n := 0
	for hid in team:
		var h = GameDB.hero_by_id(d, hid)
		if h is Dictionary and vs.has(h.get(k)):
			n += 1
	return n


## 상점 진열(유물 id 목록). gn = 스테이지(-1이면 플레이어 레벨 줄)
static func roll_shop(d: Dictionary, rnd: Callable, plv: int, owned: Array, team, gn: int) -> Array:
	var SR = d.shop.get("rows")
	if SR != null:
		return _roll_shop_rows(d, rnd, plv, owned, team, gn)
	var ids := []
	for x in skill_pool(d):
		ids.append(x.id)
	var out := []
	var W = grade_row(d, "shopGrade", gn, plv) if plv > 0 and d.get("player") != null else null
	while out.size() < mini(int(d.shop.stock), ids.size()) and ids.size() > 0:
		var cand: Array = ids
		if W != null:
			var byG := {}
			for id in ids:
				var g := skill_grade(d, id)
				if not byG.has(g):
					byG[g] = []
				byG[g].append(id)
			var tot := 0.0
			for g2 in range(1, 5):
				if byG.has(g2):
					tot += JS.num(W[g2 - 1] if g2 - 1 < W.size() else 0)
			if tot > 0:
				var r: float = rnd.call() * tot
				for g2 in range(1, 5):
					if not byG.has(g2):
						continue
					r -= JS.num(W[g2 - 1] if g2 - 1 < W.size() else 0)
					if r < 0:
						cand = byG[g2]
						break
		var id = cand[_fl(rnd.call() * cand.size())]
		out.append(id)
		ids.erase(id)
	return out


static func _roll_shop_rows(d: Dictionary, rnd: Callable, plv: int, owned: Array, team, gn: int) -> Array:
	var TB := JS.num(d.shop.get("tagBoost"))
	var SR: Dictionary = d.shop.rows
	var W = grade_row(d, "shopGrade", gn, plv) if plv > 0 and d.get("player") != null else null
	var out := []
	var all := []
	for x in skill_pool(d):
		if can_take(d, owned, x.id, 999):
			all.append(x.id)
	for row in [["gold", false], ["mana", true]]:
		var pool := []
		for id in all:
			if (skill_buy_price(d, id, 0, owned).mana > 0) == row[1]:
				pool.append(id)
		var nRow: int = perk(d, plv).shopSlots if row[0] == "gold" and plv > 0 and d.get("player") != null and d.player.get("shopSlots") != null else int(JS.num(SR.get(row[0])))
		var k := 0
		while k < nRow and pool.size() > 0:
			var tot := 0.0
			var ws := []
			for id in pool:
				var o = _owned(owned, id)
				var tg := mini(int(JS.orv(d.skills.get("maxGrade"), 4)), skill_grade_now(d, o) + 1) if o != null else skill_grade(d, id)
				var w := (JS.num(W[tg - 1]) if W != null and tg - 1 < W.size() else (0.0 if W != null else 1.0)) * (1 + TB * tag_fit(d, id, team))
				tot += w
				ws.append(w)
			if tot == 0:
				ws = []
				for _i in pool:
					ws.append(1.0)
				tot = pool.size()
			var x: float = rnd.call() * tot
			var j := 0
			while j < pool.size() - 1:
				x -= ws[j]
				if x < 0:
					break
				j += 1
			out.append(pool[j])
			pool.remove_at(j)
			k += 1
	return out


static func roll_scroll(d: Dictionary, rnd: Callable, plv: int, owned: Array, team = null):
	var ids := roll_shop(d, rnd, plv, owned, team, -1)
	return ids[_fl(rnd.call() * ids.size())] if ids.size() > 0 else null


# ───── 영웅 덤 ─────
static func hero_bonus(d: Dictionary, id, n: int, rnd: Callable, plv: int):
	var B = d.get("heroBonus")
	if not (B is Dictionary):
		return null
	if rnd.call() >= JS.num(B.chance.get(str(hero_grade(d, id)))):
		return null
	var K: Dictionary = B.kinds
	var tot := float(K.s) + float(K.g) + float(K.m)
	var r: float = rnd.call() * tot
	if r < float(K.s):
		var sid = roll_scroll(d, rnd, plv, [])
		if sid != null:
			return {"type": "s", "id": sid}
		r = float(K.s)
	if r < float(K.s) + float(K.g):
		var R: Dictionary = d.campaign.reward
		return {"type": "g", "amt": int(maxf(1, JS.jround(float(R.base) * pow(float(R.growth), n) * float(B.gold))))}
	return {"type": "m", "amt": B.mana}


# ───── 합성 배율 ─────
static func star_muls(d: Dictionary, star: int, grade: int) -> Dictionary:
	return {"hp": GameDB.star_mul(d, star, grade), "atk": GameDB.star_arr(d, star, "atkMul", grade)}


# ───── 적 팀 ─────
# 종(분노): 울릴 수 있는 횟수
static func bell_max(d: Dictionary, n: int, ev) -> int:
	if ev is Dictionary and ev.get("kind") == "chest" and _d(d.get("events")).get("chest") is Dictionary and _d(d.events.chest).get("grades") != null:
		return 0
	return int(JS.num(d.bell.max)) if d.get("bell") is Dictionary else 0


# 종 효과: k번째 울림은 tiers[k]에서 하나 (스테이지·레벨로 정해져요)
static func bell_fx(d: Dictionary, n: int, bell: int, plv: int) -> Array:
	var out := []
	var BL = d.get("bell")
	if not (BL is Dictionary) or BL.get("tiers") == null:
		return out
	var T: Array = BL.tiers
	var k := 0
	while k < bell and k < T.size():
		var r := JS.make_rng(n * 977 + 53 + maxi(plv, 1) * 7919 + k * 131)
		r.next()
		var L: Array = T[k]
		out.append(L[_fl(r.next() * L.size())])
		k += 1
	return out


# from번 다음부터 to번까지 울린 골드 합 (k번째 = 클리어 골드 × instant[k])
static func bell_gold(d: Dictionary, n: int, from: int, to: int, plv: int) -> int:
	var B = d.get("bell")
	if not (B is Dictionary) or B.get("instant") == null:
		return 0
	var I = B.instant
	var base := stage_reward(d, n, plv)
	var s := 0
	for k in range(from, to):
		var f: float = float(I) if not (I is Array) else float(I[mini(k, I.size() - 1)])
		s += int(JS.jround(base * f))
	return s


static func stage_team(d: Dictionary, n: int, ev, plv: int, bell := 0) -> Dictionary:
	plv = maxi(plv, 1)
	bell = clampi(bell, 0, bell_max(d, n, ev))
	var RS := (int(JS.num(d.get("runSeed"))) % 100003) * 104729
	var C: Dictionary = d.campaign
	var R: Dictionary = d.recruit
	var lv := stage_level(d, n)
	var base := int(from_table(R.enemyCount, n))
	var BLd: Dictionary = _d(d.get("bell"))
	var cnt := mini(int(R.fieldSlots), base) + int(JS.num(BLd.get("enemy"))) * bell
	var rnd := JS.make_rng(n * 977 + 13 + plv * 7919 + RS)
	var rf := func() -> float: return rnd.next()
	var bfx: Array = [] if (ev is Dictionary and (ev.get("kind") == "mobs" or ev.get("kind") == "chest")) else bell_fx(d, n, bell, plv)
	var BFX: Dictionary = _d(BLd.get("fx"))
	var bv := func(k: String) -> float: return JS.num(_d(BFX.get(k)).get("v"))
	var baseCnt := cnt
	if bfx.has("more"):
		cnt += int(bv.call("more"))
	var picks := []
	var pst := []
	var gshift := int(JS.num(_d(C.get("diff")).get("gradeShift")))
	for _pi in cnt:
		var po := {}
		picks.append(pick_hero_by_grade(d, rf, grade_lv_of(d, n, plv) + gshift, picks, "enemyGrade", po))
		pst.append(po.star)
	if n == 0 and JS.truthy(C.get("firstEnemy")) and picks.size() > 0:
		picks[0] = C.firstEnemy
		pst[0] = 1
	var em: float = float(C.enemyMul) if C.get("heroLv") == "player" else float(C.enemyMul) * minf(1, float(C.earlyMul) + n * float(C.earlyRamp))
	if n == 0 and JS.truthy(C.get("firstEnemyMul")):
		em *= float(C.firstEnemyMul)
	var SM: Array = _arr(C.get("stageMul"))
	em *= float(JS.orv(SM[n] if n < SM.size() else null, 1))
	var boss := is_boss(d, n)
	var AP: Dictionary = d.battle.arena
	var FC: Array = AP.get("frontCells", [0, 1, 2])
	var MC: Array = AP.get("midCells", [3, 4, 5])
	var BC: Array = AP.get("backCells", [6, 7, 8, 9, 10])
	var rndP := JS.make_rng(n * 977 + 61 + plv * 7919 + RS)
	var rndL := JS.make_rng(n * 977 + 67 + plv * 7919 + RS)
	var shuf := func(L: Array) -> Array:
		L = L.duplicate()
		for q in range(L.size() - 1, 0, -1):
			var j := _fl(rndP.next() * (q + 1))
			var tq = L[q]
			L[q] = L[j]
			L[j] = tq
		return L
	var frontOrd: Array = shuf.call(FC)
	var midOrd: Array = shuf.call(MC)
	var backOrd: Array = shuf.call(BC)
	var usedSlots := []
	var team := []
	for id in picks:
		var rg = hero(d, id).get("range")
		var order: Array
		if rg == "long" or rg == "far":
			order = (backOrd + midOrd + frontOrd) if AP.get("lines") != null else (midOrd + backOrd + frontOrd)
		else:
			order = frontOrd + midOrd + backOrd
		var s = null
		for q in order:
			if not usedSlots.has(q):
				s = q
				break
		usedSlots.append(s)
		var sp := int(JS.num(C.get("enemyLvSpread"))) if lv >= 3 else 0
		var lvl := maxi(1, lv + (_fl(rndL.next() * (2 * sp + 1)) - sp if sp != 0 else 0))
		team.append({"id": id, "level": lvl, "slot": int(s), "mul": {"hp": em, "atk": em}})
	if boss:
		var b: Dictionary = team[0]
		for i in mini(baseCnt, team.size()):
			if team[i].slot < b.slot:
				b = team[i]
		b.boss = true
		if C.get("bossLvPlus") != null:
			b.level = lv + int(C.bossLvPlus)
		else:
			b.mul = {"hp": float(C.bossHp) * em, "atk": float(C.bossAtk) * em}
	for i in team.size():
		var st := int(JS.orv(pst[i], 1))
		if st > 1:
			var u: Dictionary = team[i]
			var gr := hero_grade(d, u.id)
			u.star = st
			u.tierUp = st
			u.mul = {"hp": u.mul.hp * GameDB.star_mul(d, st, gr), "atk": u.mul.atk * GameDB.star_arr(d, st, "atkMul", gr)}
	var ES = C.get("enemySkills")
	var ecount := 0
	var eskills := []
	if ES is Dictionary:
		for x in ES.table:
			if n >= int(x.from):
				ecount = int(x.count)
		if boss and ecount > 0:
			ecount += int(JS.num(ES.get("bossExtra")))
		var sids := []
		for x in skill_pool(d):
			sids.append(x.id)
		var rndS := JS.make_rng(n * 977 + 29 + plv * 7919 + RS)
		for k in range(sids.size() - 1, 0, -1):
			var r2 := _fl(rndS.next() * (k + 1))
			var t2 = sids[k]
			sids[k] = sids[r2]
			sids[r2] = t2

		var eN := mini(ecount + int(JS.num(BLd.get("skill"))) * bell + (int(bv.call("relic")) if bfx.has("relic") else 0), int(d.skills.slots))
		for i in mini(eN, sids.size()):
			var slv := 1 if JS.truthy(d.skills.get("gradeUp")) else mini(int(d.skills.maxLevel), 1 + n / int(ES.levelEvery))
			eskills.append({"id": sids[i], "level": slv})
	if ev is Dictionary and ev.get("kind") == "mimic":
		var MMd: Dictionary = _d(d.events.get("mimic"))
		var MS = MMd.get("slots", [0, 1, 2, 3])
		var MCn := {"w": 0, "b": 0, "k": 0}
		var mt := []
		for i in ev.ids.size():
			var id = ev.ids[i]
			var bl: Array = _arr(ev.get("blue"))
			var k := "k" if id == "mimicKing" else ("b" if i < bl.size() and JS.truthy(bl[i]) else "w")
			var sl = null
			if MS is Array:
				sl = MS[i] if i < MS.size() else null
			else:
				var L: Array = _arr(MS.get(k))
				sl = L[MCn[k]] if MCn[k] < L.size() else null
				MCn[k] += 1
			mt.append({"id": id, "level": lv, "slot": int(sl) if sl != null else i, "mul": {"hp": em * (float(JS.orv(MMd.get("blueHp"), 1)) if k == "b" else 1.0), "atk": 0},
				"mob": true, "blue": k == "b", "drop": _arr(ev.drops[i]) if i < ev.drops.size() else []})
		return {"n": n, "name": stage_name(d, n), "level": lv, "boss": false, "wall": false, "skills": [], "event": ev, "bell": 0, "team": mt}
	var EQ = d.get("equip")
	var eqN := int(from_table(EQ.enemyCount, n)) if EQ is Dictionary and JS.truthy(EQ.get("enabled")) and EQ.get("enemyCount") != null else 0
	if eqN > 0:
		var rndQ := JS.make_rng(n * 977 + 83 + plv * 7919 + RS)
		var eW = grade_row(d, "equipGrade", n, plv)
		if eW == null:
			eW = [1, 0, 0, 0]
		var eT := 0.0
		for w in eW:
			eT += float(w)
		for u in team:
			if JS.truthy(hero(d, u.id).get("mob")):
				continue
			u.eq = []
			for _qi in mini(eqN, int(JS.orv(EQ.get("slots"), 3))):
				var r: float = rndQ.next() * eT
				var g := 1
				for k in eW.size():
					r -= float(eW[k])
					if r < 0:
						g = k + 1
						break
				u.eq.append({"id": EQ.list[_fl(rndQ.next() * EQ.list.size())].id, "grade": g})
	var rndB := JS.make_rng(n * 977 + 41 + plv * 7919 + RS)
	var rb := func() -> float: return rndB.next()
	for u in team:
		u.bonus = hero_bonus(d, u.id, n, rb, plv)
		if bfx.has("haste"):
			u.spd = 1 + bv.call("haste")
		if bfx.has("energy"):
			u.energy = bv.call("energy")
		if bfx.has("endure"):
			u.endure = 1
		if bfx.has("rage") or bfx.has("tough"):
			u.mul = {"hp": JS.num(JS.orv(u.mul.get("hp"), 1)) * (1 + (bv.call("tough") if bfx.has("tough") else 0.0)),
				"atk": JS.num(JS.orv(u.mul.get("atk"), 1)) * (1 + (bv.call("rage") if bfx.has("rage") else 0.0))}
	if bfx.has("star") and team.size() > 0:
		var sU: Dictionary = team[_fl(rndB.next() * team.size())]
		var sgr := hero_grade(d, sU.id)
		var sst := 1 + int(bv.call("star"))
		var sg := GameDB.star_mul(d, sst, sgr) / GameDB.star_mul(d, 1, sgr)
		sU.star = sst
		sU.mul = {"hp": sU.mul.hp * sg, "atk": sU.mul.atk * GameDB.star_arr(d, sst, "atkMul", sgr)}
	# 늪 칸(늪지대 챕터): 적이 선 칸에서 cells개를 골라 그 적은 every초마다 공격력 +amount
	var SW = C.get("swamp")
	var swamp := []
	if SW is Dictionary and team.size() > 0:
		var rndW := JS.make_rng(n * 977 + 71 + plv * 7919 + RS)
		var occ := []
		for u in team:
			occ.append(u.slot)
		var nW := int(JS.num(SW.get("cells"))) + (int(bv.call("swamp")) if bfx.has("swamp") else 0)
		var wi := occ.size() - 1
		while wi > 0:
			var wj := _fl(rndW.next() * (wi + 1))
			var wt = occ[wi]
			occ[wi] = occ[wj]
			occ[wj] = wt
			wi -= 1
		swamp = occ.slice(0, nW)
		for u in team:
			if swamp.has(u.slot):
				u.swamp = SW.amount if SW.get("amount") != null else SW.get("perSec")
				u.swampE = JS.orv(SW.get("every"), 0)
	if ev is Dictionary and ev.get("kind") == "merc":
		for u in team:
			if u.id == ev.id:
				u.merc = true
				break
	return {"n": n, "name": stage_name(d, n), "level": lv, "boss": boss, "wall": _arr(C.get("walls")).has(float(n)), "team": team, "skills": eskills,
		"event": ev, "bell": bell, "bellFx": bfx, "curse": bv.call("curse") if bfx.has("curse") else 0, "swamp": swamp, "crystalMore": bv.call("crystal") if bfx.has("crystal") else 0}


# ───── 보상 ─────
static func stage_reward(d: Dictionary, n: int, plv: int) -> int:
	var CG: float = perk(d, plv).clearGold if plv > 0 else 0.0
	var R: Dictionary = d.campaign.reward
	return int(JS.jround(CG if CG != 0 else float(R.base) * pow(float(R.growth), n)))


static func loss_damage(d: Dictionary, units: Array) -> int:
	var L = d.get("life")
	if not (L is Dictionary) or not JS.truthy(L.get("enabled")):
		return 0
	var dmg := 0.0
	for x in units:
		if x.side != "E" or not x.alive or JS.truthy(x.get("escaped")) or JS.truthy(x.get("mob")):
			continue
		dmg += float(L.base) + float(L.perGrade) * (hero_grade(d, x.id) - 1) + (JS.num(L.get("bossExtra")) if JS.truthy(x.get("boss")) else 0.0)
	return int(dmg)


static func loss_gold(d: Dictionary, n: int, kills: int, streak: int, frac: float) -> int:
	var L = d.get("life")
	if not (L is Dictionary) or not JS.truthy(L.get("enabled")) or not JS.truthy(L.get("consolation")):
		return 0
	var CO: Dictionary = L.consolation
	var R: Dictionary = d.campaign.reward
	var k := 1.0 + JS.num(CO.get("streakBonus")) * (mini(maxi(streak, 1), int(JS.orv(CO.get("streakMax"), 3))) - 1)
	var amt := float(CO.perDamage) * maxf(JS.num(CO.get("min")), frac) if CO.get("perDamage") != null else JS.num(CO.get("perKill")) * kills
	return int(maxf(JS.num(CO.get("minGold")), JS.jround(float(R.base) * pow(float(R.growth), n) * amt * k)))


static func dmg_frac(units: Array) -> float:
	var mx := 0.0
	var lost := 0.0
	for u in units:
		if u.side != "E":
			continue
		mx += float(u.maxHp)
		lost += float(u.maxHp) - maxf(0, float(u.hp) if u.alive else 0.0)
	return lost / mx if mx > 0 else 0.0


# ───── 전리품 룰렛 ─────
## 칸 키: 'h:영웅[:단계]' · 's:유물' · 'g:골드' · 'm:마나'
static func loot_parse(key: String) -> Dictionary:
	var i := key.find(":")
	if i < 0:
		return {"type": "h", "id": key}
	var t := key.substr(0, i)
	var v := key.substr(i + 1)
	if t == "g" or t == "m":
		return {"type": t, "amt": int(v)}
	var j := v.find(":") if t == "h" else -1
	if j < 0:
		return {"type": t, "id": v}
	return {"type": t, "id": v.substr(0, j), "star": maxi(1, int(v.substr(j + 1)))}


static func loot_pool(d: Dictionary, st: Dictionary, rnd: Callable, plv: int) -> Array:
	var L: Dictionary = _d(d.recruit.get("loot"))
	var out := []
	for u in st.team:
		if not JS.truthy(u.get("mob")):
			out.append("h:" + str(u.id) + (":" + str(u.tierUp) if int(JS.num(u.get("tierUp"))) > 1 else ""))
	if L.get("skills") != false:
		for s in st.skills:
			out.append("s:" + str(s.id))
	var R: Dictionary = d.campaign.reward
	var cg: float = perk(d, plv).clearGold if plv > 0 else 0.0
	var rew: float = cg if cg != 0 else float(R.base) * pow(float(R.growth), st.n)
	var gmin := float(JS.orv(L.get("goldMin"), 0.3))
	var gmax := float(JS.orv(L.get("goldMax"), 0.7))
	for i in int(JS.num(L.get("goldSlots"))):
		out.append("g:%d" % int(maxf(1, JS.jround(rew * (gmin + rnd.call() * (gmax - gmin))))))
	var MN = d.get("mana")
	if MN is Dictionary and JS.truthy(MN.get("enabled")) and rnd.call() < float(MN.loot.chance):
		out.append("m:" + str(MN.loot.amount))
	return out


static func loot_pick(d: Dictionary, keys: Array, plv: int, rnd: Callable, gn: int) -> int:
	var W = grade_row(d, "lootWeight", gn, plv)
	if W == null:
		return _fl(rnd.call() * keys.size())
	var w := []
	var t := 0.0
	for k in keys:
		var p := loot_parse(k)
		var v: float
		if p.type == "h":
			v = float(W[hero_grade_at(d, p.id, p.get("star", 1)) - 1])
		elif p.type == "s":
			v = float(W[skill_grade(d, p.id) - 1])
		elif p.type == "g" and d.player.get("lootGoldWeight") != null:
			v = float(d.player.lootGoldWeight)
		else:
			v = float(W[4])
		w.append(v)
		t += v
	var x: float = rnd.call() * t
	for i in w.size():
		x -= w[i]
		if x < 0:
			return i
	return w.size() - 1


static func reroll_max(d: Dictionary, plv: int) -> int:
	var M = d.recruit.reroll.get("max")
	return int(M[mini(plv - 1, M.size() - 1)]) if M is Array else 999


static func roll_campfire(d: Dictionary, rnd: Callable, plv: int, gn: int, stars: Array) -> Array:
	var CF: Dictionary = d.events.campfire
	var cn: int = perk(d, plv).campfire if d.get("player") != null and d.player.get("campfire") != null else int(CF.count)
	var out := []
	for _i in cn:
		var co := {}
		out.append(pick_hero_by_grade(d, rnd, grade_lv_of(d, gn, plv), out, "", co))
		stars.append(co.star)
	return out


# ───── 영웅 개체 ─────
static func new_unit(units: Array, id, star: int) -> Dictionary:
	var uid := 0
	for u in units:
		uid = maxi(uid, int(u.uid))
	var u := {"uid": uid + 1, "id": id, "star": star}
	u.alt = rand() < 0.5
	units.append(u)
	return u


static func can_merge(d: Dictionary, a, b) -> bool:
	if a == null or b == null:
		return false
	var M: Dictionary = _d(d.recruit.get("merge"))
	var mx: int
	if JS.truthy(M.get("byGrade")):
		mx = int(JS.orv(M.get("maxStar"), 4)) - hero_grade(d, a.id) + 1
	else:
		mx = int(JS.orv(M.get("maxStar"), JS.orv(d.recruit.get("maxStar"), 3)))
	return a.uid != b.uid and a.id == b.id and maxi(int(a.star), int(b.star)) < mx


static func _unit(units: Array, uid):
	for u in units:
		if u.uid == uid:
			return u
	return null


## b를 a에 겹쳐 합성. 반환: 합쳐진 a (안 되면 null)
static func merge_units(d: Dictionary, units: Array, a_uid, b_uid, eq_bag = null):
	var a = _unit(units, a_uid)
	var b = _unit(units, b_uid)
	if not can_merge(d, a, b):
		return null
	if int(b.star) > int(a.star):
		if b.get("rk") != null:
			a.rk = b.rk
		a.alt = b.get("alt")
	var pend: Array = _arr(a.get("rkPend")) + _arr(b.get("rkPend"))
	a.star = maxi(int(a.star), int(b.star)) + 1
	var rc: Array = GameDB.rank_cards(d, a, JS.make_rng(GameDB.rank_seed(a, 0)))
	if rc.size() > 0:
		pend.append(rc)
	if pend.is_empty():
		a.erase("rkPend")
	else:
		a.rkPend = pend
	if b.get("tr") is Dictionary:
		if not (a.get("tr") is Dictionary):
			a.tr = {}
		var mx := int(JS.orv(JS.g(d.get("transcend"), "maxSkills"), 3))
		for k in b.tr:
			if a.tr.get(k) != null or k == a.id:
				a.tr[k] = maxi(int(JS.num(a.tr.get(k))), int(b.tr[k]))
			else:
				var cnt := 1
				for q in a.tr:
					if q != a.id:
						cnt += 1
				if cnt < mx:
					a.tr[k] = b.tr[k]
	equip_back(b, eq_bag)
	units.erase(b)
	return a


## 영웅 얻기: 새 개체를 넣고 자동 합성. 반환 { unit, merged }
static func gain_unit(d: Dictionary, units: Array, id, star: int) -> Dictionary:
	var u := new_unit(units, id, star)
	GameDB.rank_random(d, u, hero_grade(d, id) - 1 + star - 1)
	if not JS.truthy(JS.g(d.recruit.get("merge"), "auto")):
		return {"unit": u, "merged": 0}
	var n := 0
	while true:
		var o = null
		for x in units:
			if can_merge(d, x, u):
				o = x
				break
		if o == null:
			break
		merge_units(d, units, o.uid, u.uid)
		u = o
		n += 1
	return {"unit": u, "merged": n}


## 궁극기 칸 카드: 티어가 오를 때 쌓인 카드를 고르기(i번째 카드)
static func rank_pick(d: Dictionary, u: Dictionary, i: int):
	var P: Array = _arr(u.get("rkPend"))
	if P.is_empty():
		return null
	var p: Array = P[0]
	var c = p[clampi(i, 0, p.size() - 1)]
	GameDB.rank_apply(d, u, c)
	P.remove_at(0)
	if P.is_empty():
		u.erase("rkPend")
	return c


## 전투용 내 영웅 한 명
static func battle_spec(d: Dictionary, u: Dictionary, cell: int, plv: int) -> Dictionary:
	var m := star_muls(d, int(u.star), hero_grade(d, u.id))
	var extra := []
	var tr: Dictionary = _d(u.get("tr"))
	for k in tr:
		for _i in int(tr[k]):
			extra.append({"from": k, "lv": 1})
	return {"id": u.id, "level": hero_level(d, plv), "star": u.star, "slot": cell, "tuid": u.uid, "mul": m,
		"ultLv": 1, "extra": extra.slice(0, 2), "rk": u.get("rk"), "alt": JS.truthy(u.get("alt")), "keep": u.get("keep"), "eq": u.get("eq")}


# ───── 이벤트 (engine.js rollEvent 등) ─────
static func merchant_no_battle(d: Dictionary) -> bool:
	var M = JS.g(d.get("events"), "merchant")
	return M is Dictionary and M.get("battle") == false


static func is_event_stage(d: Dictionary, kind) -> bool:
	var K = JS.g(d.get("events"), "stageKinds")
	if K == null:
		K = ["campfire", "merchant", "chest"]
	return K.has(kind) and not (kind == "merchant" and not merchant_no_battle(d))


static func _lvrow(d: Dictionary, k: String, plv: int, def):
	var P = JS.g(d, "player")
	var t = P.get(k) if P is Dictionary else null
	if t is Array and t.size() > 0:
		return t[clampi(plv - 1, 0, t.size() - 1)]
	return def


static func _pick_w(keys: Array, W: Dictionary, r: float) -> String:
	var kind: String = keys[0]
	for k in keys:
		r -= float(W[k])
		if r < 0:
			return k
	return kind


static func roll_event(d: Dictionary, n: int, rnd: Callable, plv: int, opts: Dictionary = {}):
	var V = d.get("events")
	if not (V is Dictionary):
		return null
	var bo := JS.truthy(opts.get("battleOnly"))
	var force: bool = not bo and JS.num(V.get("forceEvery")) > 0 and n > 0 and n % int(V.forceEvery) == 0
	var off: Array = _arr(V.get("off"))
	var FX: Dictionary = _d(V.get("fixed"))
	var fixedK = null
	if JS.truthy(opts.get("forceKind")):
		fixedK = opts.forceKind
	elif not bo and JS.truthy(FX.get(str(n))) and not off.has(FX[str(n)]):
		fixedK = FX[str(n)]
	if fixedK == null and not force and (n < int(V.from) or is_boss(d, n) or rnd.call() >= float(V.chance)):
		return null
	var keys := []
	for k in V.weights:
		if off.has(k):
			continue
		if force:
			if not is_event_stage(d, k):
				continue
		elif bo and is_event_stage(d, k):
			continue
		keys.append(k)
	var tot := 0.0
	for k in keys:
		tot += float(V.weights[k])
	if keys.is_empty() or tot <= 0:
		return null
	var kind := _pick_w(keys, V.weights, rnd.call() * tot)
	if fixedK != null:
		kind = fixedK
	var GR = JS.g(V.get("groups"), kind)
	if GR is Dictionary and fixedK == null:
		var gt := 0.0
		for k in GR:
			gt += float(GR[k])
		kind = _pick_w(GR.keys(), GR, rnd.call() * gt)
	var ev := {"kind": kind}
	if kind == "swampShop":
		ev.ids = roll_potions(d, rnd, plv)
	if kind == "crystalShop":
		ev.ids = roll_crystals(d, rnd, plv)
	if kind == "merc":
		var mo := {}
		ev.id = pick_merc(d, n, rnd, plv, mo)
		ev.star = mo.star
		ev.price = merc_price(d, ev.id, n, mo.star)
	if kind == "mimic":
		roll_mimic(d, n, rnd, plv, ev)
	if kind == "dais":
		ev.tag = roll_dais(d, rnd, null)
	if kind == "fairy":
		ev.ids = []
		var FY: Dictionary = _d(V.get("fairy"))
		var cnt := int(JS.orv(FY.get("count"), 4))
		if _arr(FY.get("triggerAt")).has(float(n)) or _arr(FY.get("triggerAt")).has(n):
			var W = perk(d, plv).shopGrade if d.get("player") != null else null
			var tp := []
			for x in skill_pool(d):
				if JS.truthy(x.get("trigger")) and (W == null or float(W[int(JS.orv(x.get("grade"), 1)) - 1]) > 0):
					tp.append(x)
			var wf := func(x) -> float: return float(W[int(JS.orv(x.get("grade"), 1)) - 1]) if W != null else 1.0
			while ev.ids.size() < cnt and tp.size() > 0:
				var tw := 0.0
				for x in tp:
					tw += wf.call(x)
				var tr: float = rnd.call() * tw
				var ti := 0
				while ti < tp.size() - 1:
					tr -= wf.call(tp[ti])
					if tr < 0:
						break
					ti += 1
				ev.ids.append(tp[ti].id)
				tp.remove_at(ti)
			if ev.ids.size() > 0:
				return ev
		for _fi in cnt:
			var ow := []
			for x in ev.ids:
				ow.append({"id": x, "level": 1})
			var fs0 := []
			for x in roll_shop(d, rnd, plv, ow, opts.get("team"), -1):
				if not ev.ids.has(x):
					fs0.append(x)
			if fs0.size() > 0:
				ev.ids.append(fs0[_fl(rnd.call() * fs0.size())])
	if kind == "campfire":
		ev.stars = []
		ev.ids = roll_campfire(d, rnd, plv, n, ev.stars)
		ev.bonus = []
		for id in ev.ids:
			ev.bonus.append(hero_bonus(d, id, n, rnd, plv))
	if JS.truthy(V.get("fork")) and not (JS.truthy(opts.get("forceKind")) or JS.truthy(opts.get("noFork"))) and not JS.truthy(FX.get(str(n))) and is_event_stage(d, kind):
		var k2s := []
		var t2 := 0.0
		for k in keys:
			if k != kind and is_event_stage(d, k):
				k2s.append(k)
				t2 += float(V.weights[k])
		if k2s.size() > 0 and t2 > 0:
			var kind2 := _pick_w(k2s, V.weights, rnd.call() * t2)
			var o2 := opts.duplicate()
			o2.forceKind = kind2
			return {"kind": "fork", "options": [ev, roll_event(d, n, rnd, plv, o2)]}
	return ev


static func pick_merc(d: Dictionary, n: int, rnd: Callable, plv: int, out: Dictionary) -> String:
	out.star = 1
	var W = grade_row(d, "mercGrade", n, plv)
	if W == null:
		W = [1, 1, 1, 1]
	var C := []
	for u in stage_team(d, n, null, plv).team:
		if not JS.truthy(u.get("mob")) and not JS.truthy(hero(d, u.id).get("mob")):
			C.append(u)
	if C.is_empty():
		return pick_hero_by_grade(d, rnd, grade_lv_of(d, n, plv), [], "mercGrade", out)
	var w := []
	var tot := 0.0
	for u in C:
		var gi := hero_grade_at(d, u.id, u.get("tierUp")) - 1
		var x := float(W[gi]) if gi < W.size() else 0.0
		w.append(x)
		tot += x
	if tot == 0:
		var u0: Dictionary = C[_fl(rnd.call() * C.size())]
		out.star = int(JS.orv(u0.get("tierUp"), 1))
		return u0.id
	var r: float = rnd.call() * tot
	for i in C.size():
		r -= w[i]
		if r < 0:
			out.star = int(JS.orv(C[i].get("tierUp"), 1))
			return C[i].id
	out.star = int(JS.orv(C[-1].get("tierUp"), 1))
	return C[-1].id


static func merc_price(d: Dictionary, id, n: int, star) -> int:
	var M: Dictionary = d.events.merc
	return int(JS.jround(float(M.price) * hero_grade_at(d, id, star) * pow(float(d.shop.priceGrowth), n) * (1 - minf(90, JS.num(M.get("costCut"))) / 100)))


static func merchant_off(d: Dictionary, plv: int) -> int:
	var r = _lvrow(d, "merchantOff", plv, null)
	if r != null:
		return int(r)
	var M: Dictionary = d.events.merchant
	var disc := float(M.discount) if M.get("discount") != null else float(JS.orv(M.get("priceMul"), 1))
	return int(JS.jround((1 - disc) * 100))


static func roll_merchant(d: Dictionary, n: int, rnd: Callable, plv: int, owned: Array) -> Array:
	var M: Dictionary = d.events.merchant
	var out := []
	var nH := int(_lvrow(d, "merchantHeroes", plv, M.get("heroes")))
	var ms = _lvrow(d, "merchantSlots", plv, null)
	var nS := int(ms) - nH if ms != null else int(M.get("skills"))
	var sk := []
	for x in skill_pool(d):
		if int(JS.orv(x.get("grade"), 1)) >= int(M.minGrade) and can_take(d, owned, x.id, 999):
			sk.append(x.id)
	for _i in nS:
		if sk.is_empty():
			break
		var k := _fl(rnd.call() * sk.size())
		var id = sk[k]
		sk.remove_at(k)
		var bp := skill_buy_price(d, id, n, owned)
		out.append({"type": "s", "id": id, "base": bp.gold if bp.gold != 0 else bp.mana, "cur": "gold" if bp.gold > 0 else "mana"})
	var gotH := []
	for _j in nH:
		var ho := {}
		var hid := pick_hero_by_grade(d, rnd, grade_lv_of(d, n, plv), gotH, "merchantHeroGrade", ho)
		gotH.append(hid)
		out.append({"type": "h", "id": hid, "star": ho.star, "base": int(JS.jround(float(M.heroPrice) * hero_grade_at(d, hid, ho.star) * pow(float(d.shop.priceGrowth), n))), "cur": "gold"})
	var mx := merchant_off(d, plv)
	var st := int(JS.orv(M.get("offStep"), 5))
	var omin := float(M.offMin) if M.get("offMin") != null else 0.5
	var lo := mini(mx, int(ceil(mx * omin / st)) * st + int(JS.num(M.get("offMinAdd"))))
	var top := _fl(rnd.call() * out.size()) if out.size() > 0 else -1
	for k in out.size():
		var it: Dictionary = out[k]
		var o := mx if k == top else mini(mx, lo + st * _fl(rnd.call() * (_fl(float(mx - lo) / st) + 1)))
		var p := maxi(int(JS.orv(M.get("minPrice"), 1)), int(JS.jround(float(it.base) * (1 - o / 100.0)))) if float(it.base) > 0 else 0
		it.off = o
		it.price = p
		it.gold = p if it.cur == "gold" else 0
		it.mana = p if it.cur == "mana" else 0
	return out


static func roll_mimic(d: Dictionary, n: int, rnd: Callable, plv: int, ev: Dictionary) -> Dictionary:
	var MM: Dictionary = _d(d.events.get("mimic"))
	var cnt := int(_lvrow(d, "mimicCount", plv, 3))
	var rew := stage_reward(d, n, plv)
	var nk := 1 if plv >= int(JS.orv(MM.get("kingFrom"), 99)) else 0
	var nb := mini(cnt - nk, int(_lvrow(d, "mimicBlue", plv, 0)))
	var nw := cnt - nk - nb
	if JS.num(MM.get("kingUp")) > 0 and nk == 0 and cnt > 0 and rnd.call() * 100 < JS.num(MM.kingUp):
		nk = 1
		if nw > 0:
			nw -= 1
		else:
			nb -= 1
	if JS.num(MM.get("blueUp")) > 0:
		var bu := nw
		for _j in bu:
			if rnd.call() * 100 < JS.num(MM.blueUp):
				nw -= 1
				nb += 1
	ev.ids = []
	ev.drops = []
	ev.blue = []
	for i in cnt:
		var king := i >= nw + nb
		ev.ids.append("mimicKing" if king else "mimic")
		ev.blue.append(not king and i >= nw)
		if king:
			var sid = roll_scroll(d, rnd, plv, [])
			var dr := ["s:" + sid] if sid != null else []
			dr.append("g:%d" % maxi(1, int(JS.jround(rew * float(JS.orv(MM.get("kingGold"), 0.5))))))
			ev.drops.append(dr)
		else:
			var gm = MM.get("blueGold") if (i >= nw and JS.truthy(MM.get("blueGold"))) else JS.orv(MM.get("gold"), 0.3)
			ev.drops.append(["g:%d" % maxi(1, int(JS.jround(rew * float(gm))))])
	return ev


static func dais_kinds(d: Dictionary) -> Array:
	var out := []
	for r in _d(d.get("races")):
		if r != "monster":
			out.append("r:" + r)
	for e in d.elements.names:
		out.append(e)
	return out


static func roll_dais(d: Dictionary, rnd: Callable, not_v):
	var DS: Dictionary = _d(JS.g(d.get("events"), "dais"))
	var K: Dictionary = DS.get("kinds", {"race": 1, "el": 1})
	var rc := []
	for r in _d(d.get("races")):
		if r != "monster":
			rc.append("r:" + r)
	var el: Array = d.elements.names.keys()
	var v = null
	for _t in 20:
		var kr := JS.num(K.get("race"))
		var pool: Array = rc if rnd.call() * (kr + JS.num(K.get("el"))) < kr else el
		v = pool[_fl(rnd.call() * pool.size())]
		if v != not_v:
			return v
	return v


static func roll_dais_cell(d: Dictionary, rnd: Callable, pads: Dictionary) -> int:
	var n: int = d.battle.arena.pos.size()
	var has := []
	for k in pads:
		has.append(int(k))
	var pool := []
	for i in n:
		if not has.has(i):
			pool.append(i)
	if pool.is_empty():
		pool = has
	return pool[_fl(rnd.call() * pool.size())] if pool.size() > 0 else 0


static func groll_cost(d: Dictionary, n: int, plv: int) -> int:
	var G: Dictionary = _d(d.events.get("groll"))
	return maxi(1, int(JS.jround(stage_reward(d, n, plv) * float(JS.orv(G.get("cost"), 1)) * (1 - minf(90, JS.num(G.get("costCut"))) / 100))))


static func groll_spins(d: Dictionary, plv: int) -> int:
	return int(_lvrow(d, "grollSpins", plv, 1))


static func roll_groll(d: Dictionary, n: int, rnd, plv: int, owned: Array) -> Array:
	var G: Dictionary = _d(d.events.get("groll"))
	var W = grade_row(d, "grollGrade", n, plv)
	if W == null:
		W = [1, 1, 1, 1]
	var out := []
	if not (rnd is Callable) or not (rnd as Callable).is_valid():
		var rr := JS.make_rng(n * 7919 + plv * 104729 + 17)
		rnd = func() -> float: return rr.next()
	var pickG := func() -> int:
		var t := 0.0
		for w in W:
			t += float(w)
		var x: float = rnd.call() * t
		for k in W.size():
			x -= float(W[k])
			if x < 0:
				return k + 1
		return 1
	var hs := []
	for h in d.heroes:
		if not JS.truthy(h.get("mob")) and h.get("art") != false and _in_pool(d, h):
			hs.append(h)
	for _i in int(JS.num(G.get("heroes"))):
		if hs.is_empty():
			break
		var g: int = pickG.call()
		var c := []
		for dd in 4:
			if not c.is_empty():
				break
			for h in hs:
				if absi(int(JS.orv(h.get("grade"), 1)) - g) == dd:
					c.append(h)
		var h: Dictionary = c[_fl(rnd.call() * c.size())]
		hs.erase(h)
		var mg := int(JS.orv(h.get("grade"), 1))
		for x in hs:
			mg = maxi(mg, int(JS.orv(x.get("grade"), 1)))
		var gs := 1 + g - int(JS.orv(h.get("grade"), 1)) if g > mg else 1
		out.append("h:" + h.id + (":%d" % gs if gs > 1 else ""))
	var sk := []
	for x in skill_pool(d):
		if can_take(d, owned, x.id, 999):
			sk.append(x)
	for _j in int(JS.num(G.get("skills"))):
		if sk.is_empty():
			break
		var g2: int = pickG.call()
		var c2 := []
		for dd in 4:
			if not c2.is_empty():
				break
			for x in sk:
				if absi(int(JS.orv(x.get("grade"), 1)) - g2) == dd:
					c2.append(x)
		var s: Dictionary = c2[_fl(rnd.call() * c2.size())]
		sk.erase(s)
		out.append("s:" + s.id)
	var gold := groll_cost(d, n, plv) * int(JS.orv(G.get("goldWin"), 2))
	for _q in int(JS.num(G.get("goldSlots"))):
		out.append("g:%d" % gold)
	return out


static func mob_loot(st: Dictionary, units) -> Array:
	var out := []
	var ev = st.get("event")
	if not (ev is Dictionary) or not JS.truthy(ev.get("drops")):
		return out
	for i in st.team.size():
		var u: Dictionary = st.team[i]
		var dead := units == null
		if not dead:
			for x in units:
				if x.side == "E" and int(x.slot) == int(u.slot) and not x.alive and not JS.truthy(x.get("escaped")):
					dead = true
					break
		if dead:
			out.append_array(_arr(ev.drops[i]) if i < ev.drops.size() else [])
	return out


# ───── 초월 ─────
static func unit_skills(d: Dictionary, u: Dictionary) -> Array:
	var TR: Dictionary = _d(d.get("transcend"))
	var out := [{"from": u.id, "lv": 1, "main": true}]
	var tr: Dictionary = _d(u.get("tr"))
	for k in tr:
		for _i in int(tr[k]):
			out.append({"from": k, "lv": 1, "main": false})
	return out.slice(0, int(JS.orv(TR.get("maxSkills"), 3)))


static func can_transcend(d: Dictionary, a, m):
	var TR = d.get("transcend")
	if not (TR is Dictionary) or not JS.truthy(TR.get("enabled")) or a == null or m == null or a.uid == m.uid:
		return null
	if TR.get("trMaterial") == false and not _d(m.get("tr")).is_empty():
		return null
	var sk := unit_skills(d, a)
	var same := false
	for s in sk:
		if s.from == m.id:
			same = true
	return ("up" if same else "add") if sk.size() < int(JS.orv(TR.get("maxSkills"), 3)) else null


static func transcend(d: Dictionary, units: Array, a_uid, m_uid, eq_bag = null):
	var a = _unit(units, a_uid)
	var m = _unit(units, m_uid)
	var kind = can_transcend(d, a, m)
	if kind == null:
		return null
	if not (a.get("tr") is Dictionary):
		a.tr = {}
	a.tr[m.id] = int(JS.num(a.tr.get(m.id))) + 1
	equip_back(m, eq_bag)
	units.erase(m)
	return {"unit": a, "kind": kind, "from": m.id, "lv": 1}


# ───── 장비 (engine.js equipPrice · rollShopEquip 등) ─────
static func equip_price(d: Dictionary, it) -> int:
	var P: Array = _arr(JS.g(d.get("equip"), "price"))
	if P.is_empty():
		return 0
	return int(P[clampi(int(JS.orv(JS.g(it, "grade"), 1)) - 1, 0, P.size() - 1)])


static func equip_sell_price(d: Dictionary, it) -> int:
	return int(floor(equip_price(d, it) * float(JS.orv(JS.g(d.get("shop"), "sellRate"), 0.5))))


static func roll_shop_equip(d: Dictionary, rnd: Callable, plv: int, gn: int) -> Array:
	var Q = d.get("equip")
	if not (Q is Dictionary) or not JS.truthy(Q.get("enabled")) or _arr(Q.get("list")).is_empty():
		return []
	var W = grade_row(d, "equipGrade", gn, plv)
	if W == null:
		W = [1, 0, 0, 0]
	var tot := 0.0
	for w in W:
		tot += float(w)
	var out := []
	for _i in int(JS.num(Q.get("shop"))):
		var id = Q.list[_fl(rnd.call() * Q.list.size())].id
		var r: float = rnd.call() * tot
		var g := 1
		for k in W.size():
			r -= float(W[k])
			if r < 0:
				g = k + 1
				break
		out.append({"id": id, "grade": g, "price": equip_price(d, {"grade": g})})
	return out


## slot칸에 it을 끼우고 원래 있던 장비를 돌려줘요(없으면 null)
static func equip_put(d: Dictionary, u, slot: int, it):
	var n := int(JS.orv(JS.g(d.get("equip"), "slots"), 3))
	if u == null or slot < 0 or slot >= n:
		return null
	if not (u.get("eq") is Array):
		u.eq = []
	while u.eq.size() <= slot:
		u.eq.append(null)
	var old = u.eq[slot]
	u.eq[slot] = it
	return old


## 영웅이 빠질 때: 끼운 장비를 가방으로
static func equip_back(u, bag) -> void:
	if u == null or not (u.get("eq") is Array):
		return
	if bag is Array:
		for it in u.eq:
			if it != null:
				bag.append(it)
	u.erase("eq")


# ───── 챕터: 수정·늪지 상인 (engine.js crystalStart 등) ─────
## 챕터 시작 때 수정 슬롯: 1번에 start 중 하나, 나머지는 빈 칸. 수정 챕터가 아니면 null
static func crystal_start(d: Dictionary, rnd: Callable):
	var CC = JS.g(d.get("campaign"), "crystal")
	if not (CC is Dictionary):
		return null
	var out := []
	for _i in int(JS.num(CC.get("slots"))):
		out.append(null)
	var stt: Array = _arr(CC.get("start"))
	if stt.size() > 0 and out.size() > 0:
		out[0] = stt[_fl(rnd.call() * stt.size())]
	return out


## 수정 칸 자리: 우리 쪽 칸 중 무작위 2칸 [붉은(마이너스), 푸른(플러스)]
static func crystal_cells(d: Dictionary, rnd: Callable):
	if not (JS.g(d.get("campaign"), "crystal") is Dictionary):
		return null
	var cs := []
	for i in d.battle.arena.pos.size():
		cs.append(i)
	var i := cs.size() - 1
	while i > 0:
		var j := _fl(rnd.call() * (i + 1))
		var t = cs[i]
		cs[i] = cs[j]
		cs[j] = t
		i -= 1
	return cs.slice(0, 2)


static func _lv_count(d: Dictionary, k: String, plv: int, def: int) -> int:
	var SS = JS.g(d.get("player"), k)
	if SS is Array and SS.size() > 0:
		return int(SS[clampi(plv - 1, 0, SS.size() - 1)])
	return def


static func roll_potions(d: Dictionary, rnd: Callable, plv: int) -> Array:
	var L := []
	for p in _arr(JS.g(d.get("potions"), "list")):
		L.append(p.id)
	var n := mini(L.size(), _lv_count(d, "swampSlots", plv, int(JS.orv(JS.g(JS.g(d.get("events"), "swampShop"), "count"), 4))))
	var out := []
	while out.size() < n:
		out.append(L.pop_at(_fl(rnd.call() * L.size())))
	return out


static func roll_crystals(d: Dictionary, rnd: Callable, plv: int) -> Array:
	var L := []
	for c in _arr(JS.g(d.get("crystals"), "list")):
		L.append(c.id)
	var k := "crystalSlots" if JS.g(d.get("player"), "crystalSlots") != null else "swampSlots"
	var n := mini(L.size(), _lv_count(d, k, plv, 4))
	var out := []
	while out.size() < n:
		out.append(L.pop_at(_fl(rnd.call() * L.size())))
	return out


static func crystal_sell_price(d: Dictionary, id) -> int:
	var c = GameDB.crystal_by_id(d, id)
	return int(round(float(c.price) * float(JS.orv(JS.g(d.get("crystals"), "sellRate"), 0.5)))) if c != null else 0


# ───── 영구 강화(메타) · 훈장 (engine.js metaData 등) ─────
## 강화 상태(nodes = { 노드 id: 단계 })를 판 자료에 입혀요. 원본 data는 바꾸지 않아요
static func meta_data(data: Dictionary, nodes: Dictionary) -> Dictionary:
	var M = data.get("meta")
	if not (M is Dictionary):
		return data
	var d: Dictionary = data.duplicate(true)
	var HB := {}
	var GU := {}
	var flat: Array = _arr(M.get("flatAlso")).duplicate()
	for L in M.lines:
		for N in L.nodes:
			if N.get("key") != null:
				flat.append(N.key)
	for k in flat:
		var r = d.player.get(k)
		if r is Array:
			d.player[k] = r.map(func(_x): return r[0])
	for L in M.lines:
		for N in L.nodes:
			var n := mini(int(JS.num(nodes.get(N.id, 0))), N.cost.size())
			if n == 0:
				continue
			var add := float(N.add) * n
			if N.get("key") != null and d.player.get(N.key) is Array:
				var cap = N.get("cap")
				d.player[N.key] = d.player[N.key].map(func(v):
					var w: float = float(v) + add
					return maxf(float(v), minf(w, float(cap))) if cap != null else w)
			elif N.get("shift") != null and d.player.get(N.shift) is Array:
				var row: Array = data.player[N.shift]
				var fx := flat.has(N.shift)
				var out := []
				for i in row.size():
					out.append(row[mini((0 if fx else i) + n, row.size() - 1)])
				d.player[N.shift] = out
			elif N.get("path") != null:
				var ks: PackedStringArray = str(N.path).split(".")
				var o: Dictionary = d
				for i in ks.size() - 1:
					if not (o.get(ks[i]) is Dictionary):
						o[ks[i]] = {}
					o = o[ks[i]]
				var last := ks[ks.size() - 1]
				var v0 = o.get(last)
				if v0 is Array:
					o[last] = v0.map(func(x): return float(x) + add)
				else:
					o[last] = JS.num(v0) + add
			elif N.get("gradeUp") is Dictionary:
				var tb: String = N.gradeUp.table
				if not GU.has(tb):
					GU[tb] = {}
				var g := int(N.gradeUp.grade)
				GU[tb][g] = float(GU[tb].get(g, 0.0)) + add
			elif N.get("hero") != null:
				var job: String = str(L.get("job"))
				if not HB.has(job):
					HB[job] = {}
				HB[job][N.hero] = float(HB[job].get(N.hero, 0.0)) + add
	for gf in _d(data.player.get("gradeFrom")):
		d.player[gf] = grade_table(data, gf)
	for gt in GU:
		if d.player.get(gt) is Array:
			d.player[gt] = d.player[gt].map(func(row): return grade_add(row, GU[gt]))
	d.heroBoost = HB
	return d


## 등급 확률 +%p: 높은 등급부터 더하고, 더한 만큼 낮은 등급부터 뺌. 가중치 합은 그대로
static func grade_add(row: Array, add: Dictionary) -> Array:
	var tot := 0.0
	for k in 4:
		tot += JS.num(row[k] if k < row.size() else 0)
	if tot == 0:
		return row
	var p := []
	for k in 4:
		p.append(JS.num(row[k] if k < row.size() else 0) / tot * 100.0)
	for g in range(4, 1, -1):
		var want := float(add.get(g, 0.0))
		var lo := 0
		while lo < g - 1 and want > 0:
			var take := minf(p[lo], want)
			p[lo] -= take
			p[g - 1] += take
			want -= take
			lo += 1
	var out := row.duplicate()
	for k in 4:
		out[k] = roundf(p[k] * tot) / 100.0
	return out


static func meta_node(d: Dictionary, id):
	for L in _arr(JS.g(d.get("meta"), "lines")):
		for N in L.nodes:
			if N.id == id:
				return N
	return null


static func meta_line(d: Dictionary, id):
	for L in _arr(JS.g(d.get("meta"), "lines")):
		for N in L.nodes:
			if N.id == id:
				return L
	return null


## 'max'(다 찍음) · 'open'(찍을 수 있음) · 'locked'(앞 칸을 아직 안 찍음)
static func meta_status(d: Dictionary, nodes: Dictionary, id):
	var N = meta_node(d, id)
	if N == null:
		return null
	var n := int(JS.num(nodes.get(id, 0)))
	if n >= N.cost.size():
		return "max"
	var req: Array = _arr(N.get("req"))
	if req.is_empty():
		return "open"
	for q in req:
		if JS.num(nodes.get(q, 0)) > 0:
			return "open"
	return "locked"


static func meta_next(d: Dictionary, nodes: Dictionary, id):
	var N = meta_node(d, id)
	var n := int(JS.num(nodes.get(id, 0)))
	if N != null and meta_status(d, nodes, id) == "open":
		return {"node": N, "step": n + 1, "cost": N.cost[n]}
	return null


## state = { medals, nodes } 를 바꿔요
static func meta_buy(d: Dictionary, state: Dictionary, id) -> bool:
	if not (state.get("nodes") is Dictionary):
		state.nodes = {}
	var nx = meta_next(d, state.nodes, id)
	if nx == null or JS.num(state.get("medals", 0)) < float(nx.cost):
		return false
	state.medals = int(JS.num(state.get("medals", 0)) - float(nx.cost))
	state.nodes[id] = nx.step
	return true


## 판 끝 훈장: 깬 스테이지마다 clear(보스면 +boss), 첫 클리어면 +firstClear, 난이도 배율을 곱해요
static func meta_medals(d: Dictionary, cleared: int, first_clear: bool) -> int:
	var M: Dictionary = _d(JS.g(d.get("meta"), "medal"))
	var m := 0.0
	for i in cleared:
		m += JS.num(M.get("clear")) + (JS.num(M.get("boss")) if is_boss(d, i) else 0.0)
	var mul := float(JS.orv(JS.g(JS.g(d.get("campaign"), "diff"), "medalMul"), 1))
	return int(roundf((m + (JS.num(M.get("firstClear")) if first_clear else 0.0)) * mul))


## 강화 설명의 "기존" 값(판 시작 값). 능력치·확률 칸은 null
static func meta_base(data: Dictionary, N: Dictionary):
	if N.get("hero") != null or N.get("shift") != null or N.get("gradeUp") != null:
		return null
	if N.get("key") != null:
		var t = JS.g(data.get("player"), N.key)
		return t[0] if t is Array else null
	var v = data
	for k in str(N.get("path", "")).split("."):
		v = v.get(k) if v is Dictionary else null
	if v is Array:
		v = v[0]
	return 0 if v == null else v


# ───── 리셋(다시 돌리기) ─────
## 상점 새로 고침 값 (원작 refreshPrice)
static func refresh_price(d: Dictionary, n: int) -> int:
	return int(JS.jround(float(d.shop.refresh) * pow(float(JS.orv(d.shop.get("refreshGrowth"), 1)), n)))


## 상점 새로 고침 횟수 한도 (없으면 무제한)
static func refresh_max(d: Dictionary) -> int:
	return int(d.shop.refreshMax) if d.shop.get("refreshMax") != null else 999


## 룰렛 리셋 값 (원작 lootRerollPrice)
static func loot_reroll_price(d: Dictionary, k: int, n: int) -> int:
	var RR: Dictionary = d.recruit.reroll
	return int(JS.jround(float(RR.base) * pow(float(RR.growth), k) * pow(float(JS.orv(d.shop.get("priceGrowth"), 1)), maxi(0, n))))


## 모닥불·요정 룰렛 리셋 횟수 (원작 eventRerolls)
static func event_rerolls(d: Dictionary, plv: int, kind := "") -> int:
	var Pl: Dictionary = _d(d.get("player"))
	var P = Pl.get("fairyReroll") if kind == "fairy" and Pl.get("fairyReroll") != null else Pl.get("eventReroll")
	if P is Array:
		return int(P[clampi(plv - 1, 0, P.size() - 1)])
	return reroll_max(d, plv)


## 양탄자 리셋 횟수 (원작 daisRerolls)
static func dais_rerolls(d: Dictionary, plv: int) -> int:
	var P = _d(d.get("player")).get("daisReroll")
	return int(P[clampi(plv - 1, 0, P.size() - 1)]) if P is Array else 0


## 상인(방랑·늪지·수정) 리셋 횟수 (원작 merchRRMax)
static func merch_rerolls(d: Dictionary, kind: String, plv: int) -> int:
	var MR = _d(_d(d.events.get(kind)).get("reroll"))
	var m: Array = MR.get("max", [0]) if MR.get("max") is Array else [0]
	var i := mini(m.size(), plv) - 1
	return int(m[i]) if i >= 0 and m[i] != null else 0


static func merch_reroll_cost(d: Dictionary, kind: String) -> int:
	return int(JS.num(_d(_d(d.events.get(kind)).get("reroll")).get("cost")))
