class_name Bot
extends RefCounted
## 밸런스 봇. 원작 engine.js의 campaign(봇이 한 챕터를 끝까지 도는 것)과 powerCurve(힘 곡선 표)를 그대로 옮겼어요.
## 같은 자료·시드·Rules.random이면 원작과 같은 기록이 나와요(tests/bot_test.gd로 확인).
## 쓰는 법: Bot.campaign(base_c1_easy 자료, { seed, meta: { mode: "meta", nodes: {} }, maxHours, trace, bell, style })
## style(성향, 밸런스 툴용): spender 적극 투자(기본, 원작 그대로) · saver 절약형 · core 핵심 루프 집중(영웅 먼저) · lazy 느긋함
##   성향 규칙은 모두 임시(2026-12-17, 기획이 정함: 사용자 "너가임의로해줘")
## 원작 newUnit은 Math.random을 써서 원작도 같은 시드에 결과가 조금씩 달라요. 같게 하려면 Rules.random을 시드 난수로 바꿔 끼워요.

var d: Dictionary
var opts: Dictionary
var style := "spender"
var rng: JS.Rng
var rnd: Callable
var C: Dictionary
var R: Dictionary
var LF = null
var levels := {}
var gold := 0.0
var time := 0.0
var stage := 0
var best := 0
var tries := 0
var total := 0
var max_t := 0.0
var units: Array = []
var team: Array = []
var trace = null
var run_no := 0
var logs := []
var attempts := 0
var battle_time := 0.0
var idle_time := 0.0
var seed := 0
var recruits := {"new": 0, "merge": 0, "star": 0, "max": 0, "dropped": 0}
var skills: Array = []
var pads := {}
var xp := 0
var mimic_xp := 0
var plv := 1
var shop: Array = []
var rerolls := 0
var sold := 0
var spent := 0.0
var stuck := false
var mana := 0
var mana_got := 0
var mana_spent := 0
var shop_h: Array = []
var eq_bag: Array = []
var shop_e: Array = []
var equip_log := {"bought": 0, "swapped": 0}
var life := 0
var stood := false
var streak := 0
var runs := []
var run_start := 0.0
var loss_gold_sum := 0
var kill_gold_sum := 0
var last_hp := 0.0
var bells := {"rung": 0, "lost": 0}
var fails := []
var bell_paid_n := 0
var crys: Array = []
var crys_cells = null
var potions: Array = []
var events := {"goblin": {"seen": 0, "caught": 0, "missed": 0}, "merchant": {"seen": 0, "bought": 0}, "merc": {"seen": 0, "hired": 0}, "campfire": {"seen": 0}, "chest": {"seen": 0, "tiers": 0, "gold": 0}}
var arrived := false
var loot_kind = null # 원작 var kind는 판을 넘어 남아서 전리품이 영웅이 아닌 판에도 앞 값이 기록돼요. 그대로 따라 함


# ───────────────────────── 봇 한 판 (engine.js campaign) ─────────────────────────
static func campaign(data: Dictionary, p_opts: Dictionary = {}) -> Dictionary:
	return Bot.new()._run(data, p_opts)


func _run(data: Dictionary, p_opts: Dictionary) -> Dictionary:
	opts = p_opts
	style = str(JS.orv(opts.get("style"), "spender"))
	if opts.get("meta") is Dictionary:
		var S = opts.meta.get("nodes")
		if S == null and opts.meta.get("mode") == "meta":
			S = {}
		if S is Dictionary:
			data = Rules.meta_data(data, S)
	d = data.duplicate()
	d.runSeed = JS.orv(opts.get("seed"), 1)
	C = d.campaign
	R = d.recruit
	gold = JS.num(C.get("startGold"))
	total = Rules.stage_count(d)
	max_t = float(JS.orv(opts.get("maxHours"), 48)) * 3600.0
	trace = [] if JS.truthy(opts.get("trace")) else null
	seed = int(JS.orv(opts.get("seed"), 1)) * 7919
	rng = JS.make_rng(seed + 5)
	rnd = func() -> float: return rng.next()
	shop = Rules.roll_shop(d, rnd, 1, [], null, -1)
	shop_h = roll_shop_heroes(d, rnd, 1, 0)
	shop_e = Rules.roll_shop_equip(d, rnd, 1, 0)
	LF = d.life if JS.truthy(JS.g(d.get("life"), "enabled")) else null
	life = int(LF.max) if LF != null else 0
	crys = JS.orv(Rules.crystal_start(d, rnd), [])
	crys_cells = Rules.crystal_cells(d, rnd)
	_start_hero()
	_t("start", {"heroes": _ids(units)})
	while stage < total and time < max_t:
		if _step():
			break
	var worn := 0
	for u in units:
		for q in JS.orv(u.get("eq"), []):
			if q != null:
				worn += 1
	return {"trace": trace, "cleared": stage, "total": total, "time": time, "battleTime": battle_time, "idleTime": idle_time, "attempts": attempts, "log": logs,
		"levels": levels, "owned": units, "units": units, "recruits": recruits, "skills": skills, "spent": spent, "sold": sold, "stuck": stuck, "xp": xp, "plv": plv,
		"events": events, "bells": bells, "fails": fails, "gold": gold, "runs": runs, "life": life, "lossGold": loss_gold_sum, "killGold": kill_gold_sum,
		"equip": {"bought": equip_log.bought, "swapped": equip_log.swapped, "bag": eq_bag.duplicate(), "worn": worn}, "mana": {"got": mana_got, "spent": mana_spent, "left": mana}}


## 봇 행동 기록(opts.trace가 있을 때만)
func _t(k: String, o: Dictionary = {}) -> void:
	if trace == null:
		return
	o.k = k
	o.s = stage
	o.r = run_no
	o.g = JS.jround(gold)
	o.lv = plv
	trace.append(o)


func _ids(list: Array) -> Array:
	var out := []
	for x in list:
		out.append(x.id)
	return out


func _slots() -> int:
	return Rules.perk(d, plv).skillSlots if d.get("player") != null else 0


func _has_skill(id) -> bool:
	for s in skills:
		if s.id == id:
			return true
	return false


## 모닥불 영웅 룰렛: 원작은 id 목록에 stars를 따로 주지만, 'h:id:단계' 키로 바꿔 Rules.loot_pick에 넘겨도 무게가 같아요
func _pick_hero(ids: Array, p: int, gn: int, stars: Array) -> int:
	var keys := []
	for i in ids.size():
		var s := int(JS.orv(JS.idx(stars, i), 1))
		keys.append("h:%s:%d" % [ids[i], s] if s > 1 else "h:" + str(ids[i]))
	return Rules.loot_pick(d, keys, p, rnd, gn)


func _start_hero() -> void:
	var id = R.startHero
	var st0 = null
	if campfire_at_start(d):
		var sst := []
		var ids := Rules.roll_campfire(d, rnd, 1, -1, sst)
		var i0 := _pick_hero(ids, 1, -1, sst)
		st0 = sst.pop_at(i0)
		id = ids.pop_at(i0)
		events.campfire.seen += 1
		var sp := 1
		while sp < int(JS.orv(d.events.campfire.get("startPicks"), 1)) and ids.size() > 0:
			var i2 := _pick_hero(ids, 1, -1, sst)
			var x2 = ids.pop_at(i2)
			Rules.new_unit(units, x2, int(JS.orv(sst.pop_at(i2), 1)))
			levels[x2] = d.startLevel
			sp += 1
	Rules.new_unit(units, id, int(JS.orv(st0, 1)))
	levels[id] = d.startLevel
	var sr0 = Rules.start_relic(d, id)
	if JS.truthy(sr0) and not _has_skill(sr0):
		Rules.take_skill(d, skills, sr0)
	var xst := []
	var ex := start_extras(d, rnd, [id], xst)
	for xi in ex.size():
		var s := int(JS.orv(xst[xi], 1))
		GameDB.rank_random(d, Rules.new_unit(units, ex[xi], s), Rules.hero_grade(d, ex[xi]) - 1 + s - 1)
		levels[ex[xi]] = d.startLevel


## 이 값을 내도 되는지. 절약형은 지금 스테이지 클리어 골드만큼은 남겨요
## 임시(2026-12-17, 기획이 정함: 사용자 "너가임의로해줘")
func _can_pay(p: float) -> bool:
	return gold >= p + _reserve()


func _reserve() -> float:
	return float(Rules.stage_reward(d, stage, plv)) if style == "saver" else 0.0


## 이번에 장을 보는지. 느긋함은 3스테이지마다만 봐요
## 임시(2026-12-17, 기획이 정함: 사용자 "너가임의로해줘")
func _shop_now() -> bool:
	return style != "lazy" or stage % 3 == 0


## 상점 봇: 유물 → 장비 → 영웅 순으로 살 수 있는 걸 앞에서부터 사요. 반환: 산 개수
## 핵심 루프 집중은 영웅 → 장비 → 유물 순. 임시(2026-12-17, 기획이 정함: 사용자 "너가임의로해줘")
func _shopping() -> int:
	if style == "core":
		return _buy_heroes() + _buy_equip() + _buy_relics()
	return _buy_relics() + _buy_equip() + _buy_heroes()


func _buy_relics() -> int:
	var n := 0
	var again := true
	while again:
		again = false
		for i in shop.size():
			var id = shop[i]
			var cost := Rules.skill_buy_price(d, id, stage, skills)
			var p := float(cost.gold)
			var SL: int = Rules.perk(d, plv).skillSlots if d.get("player") != null else int(d.skills.slots)
			var mp := int(cost.mana)
			if mana < mp:
				continue
			if Rules.can_take(d, skills, id, SL) and _can_pay(p):
				_t("buy", {"id": id, "price": p, "mana": mp})
				gold -= p
				spent += p
				mana -= mp
				mana_spent += mp
				Rules.take_skill(d, skills, id)
				shop.remove_at(i)
				n += 1
				again = true
				break
			# 칸이 꽉 찼으면: 진열품보다 등급이 낮은 스킬 중 가장 낮은 것을 팔고 사요
			if skills.size() >= SL and not _has_skill(id):
				var low = _first_min(skills, func(s): return Rules.skill_grade_now(d, s))
				if low != null and Rules.skill_grade_now(d, low) < Rules.skill_grade(d, id):
					var sv := Rules.skill_sell_price(d, low, stage)
					if gold + sv >= p + _reserve():
						_t("sell", {"id": low.id, "price": sv, "for": id})
						_t("buy", {"id": id, "price": p, "mana": mp})
						sell_skill(skills, low.id)
						gold += sv
						sold += 1
						gold -= p
						spent += p
						mana -= mp
						mana_spent += mp
						Rules.take_skill(d, skills, id)
						shop.remove_at(i)
						n += 1
						again = true
						break
	return n


func _buy_equip() -> int:
	var n := 0
	# 장비: 가장 센 영웅의 빈 칸 → 가장 약한 장비와 바꿈(뺀 건 가방) → 가방. 가방이 차면 안 삼
	# shortcut: 원작처럼 능력치 종류는 안 따지고 v만 봐요, 원작 봇이 고르는 기준을 넣으면 같이 바꿔요
	var e := 0
	while e < shop_e.size():
		var it: Dictionary = shop_e[e]
		if not _can_pay(float(it.price)):
			e += 1
			continue
		var nE := int(JS.orv(d.equip.get("slots"), 3))
		var sl := int(d.startLevel)
		var best3 := JS.jsort(units.duplicate(), func(a, b): return power(d, b.id, sl, b.star) - power(d, a.id, sl, a.star))
		var put := false
		for bu in best3:
			if put:
				break
			if not (bu.get("eq") is Array):
				bu.eq = []
			for si in nE:
				if JS.idx(bu.eq, si) == null:
					Rules.equip_put(d, bu, si, {"id": it.id, "grade": it.grade})
					put = true
					break
		var bag_max := int(JS.num(d.equip.get("bag")))
		if not put:
			var low_u = null
			var low_s := 0
			var low_v := INF
			for x in units:
				var xe: Array = JS.orv(x.get("eq"), [])
				for si in xe.size():
					var q = xe[si]
					var v := GameDB.equip_value(d, q)
					if q != null and v < low_v:
						low_v = v
						low_u = x
						low_s = si
			if low_u != null and low_v < GameDB.equip_value(d, it) and eq_bag.size() < bag_max:
				eq_bag.append(Rules.equip_put(d, low_u, low_s, {"id": it.id, "grade": it.grade}))
				put = true
				equip_log.swapped += 1
			elif eq_bag.size() < bag_max and low_u == null:
				eq_bag.append({"id": it.id, "grade": it.grade})
				put = true
		if not put:
			e += 1
			continue
		gold -= float(it.price)
		spent += float(it.price)
		equip_log.bought += 1
		_t("equip", {"id": it.id, "grade": it.grade, "price": it.price})
		shop_e.remove_at(e)
		n += 1
	return n


func _buy_heroes() -> int:
	var n := 0
	# shortcut: 원작처럼 유물 다음 남은 골드로 영웅을 그냥 사요, 원작 봇에 고르는 기준이 생기면 같이 바꿔요
	var h := 0
	while h < shop_h.size():
		var sh: Dictionary = shop_h[h]
		if _can_pay(float(sh.price)):
			_t("buyHero", {"id": sh.id, "price": sh.price})
			gold -= float(sh.price)
			spent += float(sh.price)
			_gain_hero(sh.id, sh.star)
			recruits.shopHero = int(JS.num(recruits.get("shopHero"))) + 1
			shop_h.remove_at(h)
			n += 1
		else:
			h += 1
	return n


## 영웅 하나 얻기: 새 개체로 넣고 같은 영웅·같은 등급은 바로 합쳐요. 백팩이 넘치면 가장 약한 영웅을 버려요(초월 재료가 되면 넣고). 반환: 새 영웅이 남았으면 true
func _gain_hero(id, star) -> bool:
	var s := int(JS.orv(star, 1))
	var u := Rules.new_unit(units, id, s)
	GameDB.rank_random(d, u, Rules.hero_grade(d, id) - 1 + s - 1)
	levels[id] = JS.orv(levels.get(id), d.startLevel)
	recruits.new += 1
	var m := auto_merge(d, units, eq_bag)
	recruits.merge += m
	if m > 0:
		_t("merge", {"id": id, "n": m})
	var in_team := []
	for x in team:
		in_team.append(x.uid)
	var kept := true
	var sl := int(d.startLevel)
	while true:
		var bag := []
		for x in units:
			if not in_team.has(x.uid):
				bag.append(x)
		if bag.size() <= (Rules.perk(d, plv).bag if d.get("player") != null else int(R.bag)):
			break
		# 버릴 영웅: 합성 짝(같은 영웅)이 있으면 한 단계 위로 쳐서 남겨요
		var M: Dictionary = JS.orv(R.get("merge"), {})
		var mx := int(JS.orv(M.get("maxStar"), JS.orv(R.get("maxStar"), 3)))
		var val := func(x) -> float:
			var pair := false
			for y in units:
				if not is_same(y, x) and y.id == x.id:
					pair = true
					break
			return power(d, x.id, sl, mini(mx, int(x.star) + 1) if pair else int(x.star))
		var wk = _first_min(bag, val)
		if is_same(wk, u):
			kept = false
		var host = null
		if not JS.truthy(JS.g(d.get("transcend"), "at")):
			var hc := []
			for x in units:
				if not is_same(x, wk) and in_team.has(x.uid) and Rules.can_transcend(d, x, wk) != null:
					hc.append(x)
			JS.jsort(hc, func(a, b):
				var up := int(Rules.can_transcend(d, b, wk) == "up") - int(Rules.can_transcend(d, a, wk) == "up")
				return up if up != 0 else val.call(b) - val.call(a))
			host = hc[0] if hc.size() > 0 else null
		if host != null:
			_t("transcend", {"host": host.id, "mat": wk.id})
			Rules.transcend(d, units, host.uid, wk.uid, eq_bag)
			recruits.transcend = int(JS.num(recruits.get("transcend"))) + 1
		else:
			_t("drop", {"id": wk.id})
			Rules.equip_back(wk, eq_bag)
			units.erase(wk)
			recruits.dropped += 1
	return kept


func _give_bonus(b) -> void:
	if not (b is Dictionary):
		return
	recruits.bonus = int(JS.num(recruits.get("bonus"))) + 1
	if b.type == "g":
		gold += float(b.amt)
	elif b.type == "m":
		mana += int(b.amt)
		mana_got += int(b.amt)
	elif Rules.can_take(d, skills, b.id, _slots()):
		Rules.take_skill(d, skills, b.id)


func _roster() -> Array:
	var out := []
	for u in units:
		# 칸 카드는 칸 수가 큰 쪽(같으면 첫 장)
		while u.get("rkPend") != null:
			var p0: Array = u.rkPend[0]
			Rules.rank_pick(d, u, 1 if p0.size() > 1 and float(p0[1].n) > float(p0[0].n) else 0)
	for u in units:
		var bs := unit_battle_spec(d, u)
		out.append({"uid": u.uid, "id": u.id, "level": Rules.hero_level(d, plv) if C.get("heroLv") == "player" else JS.orv(levels.get(u.id), d.startLevel),
			"star": u.star, "ultLv": bs.ultLv, "extra": bs.extra, "rk": bs.rk, "alt": bs.alt, "keep": bs.keep, "eq": bs.eq})
	return out


func _battle(st: Dictionary, more: Dictionary) -> Dictionary:
	var o := {"seed": seed + attempts * 31, "modules": opts.get("modules"), "skills": skills}
	o.merge(more, true)
	return apply_keep(units, Battle.run(d, pad_team(team, pads), st.team, o))


func _dead_foes(res: Dictionary, f: Callable = Callable()) -> int:
	var n := 0
	for x in res.units:
		if x.side == "E" and not x.alive and not JS.truthy(x.get("escaped")) and (not f.is_valid() or f.call(x)):
			n += 1
	return n


func _ev(kind: String) -> Dictionary:
	if not (events.get(kind) is Dictionary):
		events[kind] = {}
	return events[kind]


## 루프 한 번. true면 멈춤(stuck)
func _step() -> bool:
	# 종 전략: opts.bell = 'never' | 'always' | 'smart' 또는 숫자
	var bp = JS.orv(opts.get("bell"), "never")
	var bell_n := 0
	if bp is int or bp is float:
		bell_n = int(bp)
	elif bp == "always":
		bell_n = int(d.bell.max) if d.get("bell") is Dictionary else 0
	elif bp == "smart":
		bell_n = 2 if last_hp > 0.75 else (1 if last_hp > 0.5 else 0)
	var ev = Rules.roll_event(d, stage, rnd, plv, {"battleOnly": not arrived, "team": _ids(units)})
	if ev is Dictionary and ev.kind == "fork":
		var fko := []
		for o in ev.options:
			fko.append(o.kind)
		ev = ev.options[int(floor(rnd.call() * ev.options.size()))]
		_t("fork", {"opts": fko, "pick": ev.kind})
	arrived = false
	team = auto_formation(d, _roster(), cost_cap(d, best), Rules.perk(d, plv).field if d.get("player") != null else 0)
	var st := Rules.stage_team(d, stage, ev, plv, bell_n)
	var kind: String = ev.kind if ev is Dictionary else ""
	if kind == "merchant" and Rules.merchant_no_battle(d):
		bell_n = 0
	bell_n = mini(bell_n, Rules.bell_max(d, stage, ev))
	bells.rung += bell_n
	var bell_paid := 0
	if kind != "chest" and bell_n > bell_paid_n:
		bell_paid = Rules.bell_gold(d, stage, bell_paid_n, bell_n, plv)
	gold += bell_paid
	bell_paid_n = maxi(bell_paid_n, bell_n)
	if kind != "":
		if not (events.get(kind) is Dictionary):
			events[kind] = {"seen": 0}
		events[kind].seen = JS.num(events[kind].get("seen")) + 1
		_t("event", {"kind": kind})
	var ids := _ids(units)
	if kind == "crystalShop":
		# 봇: 2번 슬롯이 비었으면 첫 수정을 사요(바꿔 끼우기는 안 함)
		var cid = JS.idx(JS.orv(ev.get("ids"), []), 0)
		var CRx = GameDB.crystal_by_id(d, cid)
		var E := _ev("crystalShop")
		if CRx != null and crys.size() > 1 and not JS.truthy(crys[1]) and gold >= float(CRx.price) * 2 and _can_pay(float(CRx.price)):
			gold -= float(CRx.price)
			spent += float(CRx.price)
			crys[1] = cid
			_t("buyCrystal", {"id": cid, "price": CRx.price})
			E.bought = int(JS.num(E.get("bought"))) + 1
		return false
	if kind == "swampShop":
		# 봇: 늪지 상인은 골드가 값의 2배 이상이면 칸이 찰 때까지 사요
		var HOLD: int = Rules.perk(d, plv).potion if d.get("player") != null else 2
		for pid in JS.orv(ev.get("ids"), []):
			var P = GameDB.potion_by_id(d, pid)
			if P != null and potions.size() < HOLD and gold >= float(P.price) * 2 and _can_pay(float(P.price)):
				gold -= float(P.price)
				spent += float(P.price)
				potions.append(pid)
				_t("buyPotion", {"id": pid, "price": P.price})
				events.swampShop.bought = int(JS.num(events.swampShop.get("bought"))) + 1
		return false
	if kind == "merchant" and Rules.merchant_no_battle(d):
		# 방랑상인 판: 싸우지 않고 특별 상점만 열고 넘어가요
		for it in Rules.roll_merchant(d, stage, rnd, plv, skills):
			var ok_pay := float(mana) >= float(it.price) if it.cur == "mana" else _can_pay(float(it.price))
			if not ok_pay:
				continue
			var ok: bool
			if it.type == "s":
				ok = Rules.can_take(d, skills, it.id, _slots())
				if ok:
					Rules.take_skill(d, skills, it.id)
			else:
				ok = _gain_hero(it.id, it.get("star"))
			if not ok:
				continue
			_t("buy" if it.type == "s" else "buyHero", {"id": it.id, "price": it.price, "cur": it.cur, "from": "merchant"})
			if it.cur == "mana":
				mana -= int(it.price)
				mana_spent += int(it.price)
			else:
				gold -= float(it.price)
				spent += float(it.price)
			events.merchant.bought += 1
		return false
	if kind == "chest":
		# 보물상자 판: 지지 않아요. 입힌 피해 구간만큼 보상받고 넘어가요
		var cres := _battle(st, {"enemySkills": []})
		attempts += 1
		time += float(cres.time)
		battle_time += float(cres.time)
		var cr := chest_reward(d, stage, bell_n, 1.0 - float(cres.enemyLeft), plv)
		gold += cr.gold
		mana += int(cr.mana)
		mana_got += int(cr.mana)
		for _cs in int(cr.scroll):
			var sid = Rules.roll_scroll(d, rnd, plv, skills, _ids(units))
			if sid != null and Rules.can_take(d, skills, sid, _slots()):
				Rules.take_skill(d, skills, sid)
		_t("chest", {"tier": cr.tier, "gold": cr.gold, "mana": cr.mana, "scroll": cr.scroll})
		events.chest.tiers = JS.num(events.chest.get("tiers")) + cr.tier
		events.chest.gold = JS.num(events.chest.get("gold")) + cr.gold
		shop = Rules.roll_shop(d, rnd, plv, skills, _ids(units), -1)
		rerolls = 0
		return false
	if kind == "mimic":
		# 미믹 판: 지지 않아요. 잡은 미믹마다 보상
		var mmres := _battle(st, {"enemySkills": []})
		attempts += 1
		time += float(mmres.time)
		battle_time += float(mmres.time)
		var EM := _ev("mimic")
		EM.seen = JS.num(EM.get("seen")) + 1
		EM.gold = JS.num(EM.get("gold"))
		EM.killed = JS.num(EM.get("killed"))
		for key in Rules.mob_loot(st, mmres.units):
			var mk := Rules.loot_parse(key)
			if mk.type == "g":
				gold += float(mk.amt)
				EM.gold += mk.amt
			elif mk.type == "s" and Rules.can_take(d, skills, mk.id, _slots()):
				Rules.take_skill(d, skills, mk.id)
		var mk2 := _dead_foes(mmres)
		EM.killed += mk2
		_t("mimic", {"killed": mk2})
		# shortcut: 원작처럼 미믹 경험치는 다음 전투 경험치에 합쳐 레벨업, 원작이 바로 올리게 바뀌면 같이
		if d.get("player") != null:
			mimic_xp += int(JS.orv(d.player.get("xpPerKill"), 1)) * mk2
		shop = Rules.roll_shop(d, rnd, plv, skills, _ids(units), -1)
		rerolls = 0
		return false
	if kind == "mobs":
		# 몹 무리 판: 지지 않아요. 쓰러뜨린 몹의 전리품 전부
		var mres := _battle(st, {"enemySkills": []})
		attempts += 1
		time += float(mres.time)
		battle_time += float(mres.time)
		var mpool := Rules.mob_loot(st, mres.units)
		_t("mobs", {"loot": mpool})
		events.mobs.killed = JS.num(events.mobs.get("killed")) + mpool.size()
		for key in mpool:
			var mk := Rules.loot_parse(key)
			events.mobs[mk.type] = JS.num(events.mobs.get(mk.type)) + 1
			if mk.type == "p":
				var AR: Dictionary = d.battle.arena
				var fs2: int = AR.pos.size() if JS.truthy(AR.get("lines")) else (Rules.perk(d, plv).field if d.get("player") != null else int(R.fieldSlots))
				var emp := []
				for ps in fs2:
					if not JS.truthy(pads.get(ps)):
						emp.append(ps)
				if emp.size() > 0:
					pads[emp[int(floor(rnd.call() * emp.size()))]] = mk.id
			elif mk.type == "g":
				gold += float(mk.amt)
			elif mk.type == "m":
				mana += int(mk.amt)
				mana_got += int(mk.amt)
			elif Rules.can_take(d, skills, mk.id, _slots()):
				Rules.take_skill(d, skills, mk.id)
		shop = Rules.roll_shop(d, rnd, plv, skills, _ids(units), -1)
		rerolls = 0
		return false
	if kind != "" and d.get("transcend") is Dictionary and kind == d.transcend.get("at"):
		# 초월 제단: 백팩 영웅을 전장 영웅에 초월 재료로 넣어요(같은 스킬 승급 먼저)
		var tu := []
		for x in team:
			tu.append(x.uid)
		var mats := []
		for x in units:
			if not tu.has(x.uid):
				mats.append(x)
		for wk in mats:
			var hc := []
			for x in units:
				if tu.has(x.uid) and Rules.can_transcend(d, x, wk) != null:
					hc.append(x)
			JS.jsort(hc, func(a, b): return int(Rules.can_transcend(d, b, wk) == "up") - int(Rules.can_transcend(d, a, wk) == "up"))
			if hc.size() > 0:
				Rules.transcend(d, units, hc[0].uid, wk.uid, eq_bag)
				recruits.transcend = int(JS.num(recruits.get("transcend"))) + 1
		return false
	if kind == "dais":
		# 봇: 다시 돌리지 않고 양탄자 없는 무작위 칸에 놓아요
		events.dais.got = int(JS.num(events.dais.get("got"))) + 1
		_t("dais", {"tag": ev.tag})
		pads[Rules.roll_dais_cell(d, rnd, pads)] = ev.tag
		return false
	if kind == "groll":
		# 봇: 돈고블린 룰렛은 안 돌리고 지나가요. 원작은 seen만 있는 칸에 passed++를 해서 NaN이 돼요(그대로 따라 함)
		events.groll.passed = JS.g(events.groll, "passed", NAN) + 1
		return false
	if kind == "oddeven":
		events.oddeven.passed = int(JS.num(events.oddeven.get("passed"))) + 1
		return false
	if kind == "fairy":
		# 요정: 룰렛으로 유물 1개
		if ev.ids.size() > 0:
			var fid = ev.ids[Rules.loot_pick(d, ev.ids, plv, rnd, stage)]
			if Rules.can_take(d, skills, fid, _slots()):
				_t("relic", {"id": fid, "from": "fairy"})
				Rules.take_skill(d, skills, fid)
		return false
	if kind == "campfire":
		# 모닥불: 싸우지 않고 1명 얻고, 같은 스테이지 전투로 가요
		var ci := _pick_hero(ev.ids, plv, stage, JS.orv(ev.get("stars"), []))
		_t("hero", {"id": ev.ids[ci], "from": "campfire"})
		_gain_hero(ev.ids[ci], JS.idx(ev.get("stars"), ci))
		_give_bonus(JS.idx(ev.get("bonus"), ci))
		return false
	var plv_at := plv # 클리어 골드·전리품은 전투 시작 때 레벨로
	var pots := []
	for id in potions:
		pots.append({"id": id})
	var cry = null
	if crys_cells != null:
		var cids := []
		for x in crys:
			if JS.truthy(x):
				cids.append(x)
		cry = {"cells": crys_cells, "ids": cids, "more": st.crystalMore}
	var res := _battle(st, {"enemySkills": st.skills, "curse": st.curse, "potions": pots, "crystal": cry})
	if potions.size() > 0:
		events.potionDrunk = int(JS.num(events.get("potionDrunk"))) + potions.size()
		potions = []
	attempts += 1
	tries += 1
	time += float(res.time)
	battle_time += float(res.time)
	_t("battle", {"name": st.name, "boss": st.boss, "win": res.win, "hp": res.hpLeft, "sec": res.time, "bell": bell_n, "team": _ids(team), "tlv": team[0].level if team.size() > 0 else 0,
		"foe": _ids(st.team), "myPow": side_power(d, team, skills, "A"), "foePow": side_power(d, st.team, st.skills, "E"), "relics": skills.size(), "ev": ev.kind if ev is Dictionary else null,
		"det": _battle_det(st, res) if trace != null else null})
	if d.get("player") != null:
		var P: Dictionary = d.player
		var gx := int(P.xpPerKill) * _dead_foes(res)
		var kg := int(JS.num(P.get("killGold"))) * _dead_foes(res, func(x): return x.get("mob") != "chest")
		gold += kg
		kill_gold_sum += kg
		if not res.win:
			gx = maxi(gx, int(JS.num(P.get("xpLoseMin"))))
		_t("gain", {"gold": kg, "xp": gx})
		xp += gx + mimic_xp
		mimic_xp = 0
		var plv0 := plv
		plv = int(Rules.player_level(d, xp).level)
		if plv > plv0:
			_t("levelup", {"from": plv0, "to": plv})
		if LF != null and JS.truthy(LF.get("perLevel")):
			life += (plv - plv0) * int(LF.perLevel)
		if JS.truthy(P.get("levelPick")):
			for lp in range(plv0, plv):
				# 레벨마다 하나만, 번갈아
				var LK = level_pick_kind(d, lp + 1, units, skills)
				if LK == "relic":
					var rid = level_pick_roll(d, rnd, "relic", units, skills)
					if rid != null:
						_t("relic", {"id": rid, "from": "level"})
						Rules.take_skill(d, skills, rid)
						recruits.lvRelic = int(JS.num(recruits.get("lvRelic"))) + 1
				elif LK == "skill":
					var sid2 = level_pick_roll(d, rnd, "skill", units, skills)
					if sid2 != null and skill_up(units, sid2):
						var su = Rules._unit(units, sid2)
						_t("skillUp", {"id": su.id if su != null else null})
						recruits.lvSkill = int(JS.num(recruits.get("lvSkill"))) + 1
	if res.win:
		# 판을 깨야 상점이 새로 채워져요
		shop = Rules.roll_shop(d, rnd, plv, skills, _ids(units), stage + 1)
		shop_h = roll_shop_heroes(d, rnd, plv, stage + 1)
		shop_e = Rules.roll_shop_equip(d, rnd, plv, stage + 1)
		rerolls = 0
		var reward := stage_reward(d, stage, bell_n, ev, plv_at)
		last_hp = float(res.hpLeft)
		gold += reward
		_t("reward", {"gold": reward})
		if kind == "goblin":
			var caught := false
			for x in res.units:
				if x.get("mob") == "goblin" and not x.alive and not JS.truthy(x.get("escaped")):
					caught = true
			if caught:
				var gg := JS.jround(reward * float(d.events.goblin.goldMul))
				gold += gg
				events.goblin.caught += 1
				_t("goblin", {"gold": gg})
			else:
				events.goblin.missed += 1
		if kind == "merc":
			if _can_pay(float(ev.price)) and _gain_hero(ev.id, ev.star):
				_t("buyHero", {"id": ev.id, "price": ev.price, "from": "merc"})
				gold -= float(ev.price)
				spent += float(ev.price)
				events.merc.hired += 1
		if kind == "merchant":
			for it in Rules.roll_merchant(d, stage, rnd, plv, []):
				if not _can_pay(float(it.price)):
					continue
				if it.type == "s" and Rules.can_take(d, skills, it.id, _slots()):
					_t("buy", {"id": it.id, "price": it.price, "from": "merchant"})
					gold -= float(it.price)
					spent += float(it.price)
					Rules.take_skill(d, skills, it.id)
					events.merchant.bought += 1
				elif it.type == "h" and _gain_hero(it.id, it.get("star")):
					_t("buyHero", {"id": it.id, "price": it.price, "from": "merchant"})
					gold -= float(it.price)
					spent += float(it.price)
					events.merchant.bought += 1
		# 전리품 1개: 골드 주머니(꽝)가 나오면 돈이 될 때 버리고 다시 돌려요
		# shortcut: Rules.loot_pool은 종 lootGold 배율을 안 곱해요(지금 자료는 0이라 같음), lootGold를 쓰게 되면 loot_pool에 넣어요
		var pool := Rules.loot_pool(d, st, rnd, plv_at)
		var cur := Rules.loot_pick(d, pool, plv_at, rnd, stage)
		var rr := 0
		while Rules.loot_parse(pool[cur]).type == "g" and pool.any(func(k2): return Rules.loot_parse(k2).type != "g") and rr < Rules.reroll_max(d, plv) and _can_pay(Rules.loot_reroll_price(d, rr, stage - 1)):
			var rp2 := Rules.loot_reroll_price(d, rr, stage - 1)
			gold -= rp2
			spent += rp2
			rr += 1
			recruits.reroll = int(JS.num(recruits.get("reroll"))) + 1
			pool.remove_at(cur)
			cur = Rules.loot_pick(d, pool, plv_at, rnd, stage)
		var pk := Rules.loot_parse(pool[cur])
		var got = null
		_t("loot", {"key": pool[cur], "type": pk.type, "id": pk.get("id"), "amt": pk.get("amt"), "rerolls": rr})
		if pk.type == "g":
			gold += float(pk.amt)
			recruits.gold = int(JS.num(recruits.get("gold"))) + 1
		elif pk.type == "m":
			mana += int(pk.amt)
			mana_got += int(pk.amt)
		elif pk.type == "s":
			if Rules.can_take(d, skills, pk.id, _slots()):
				Rules.take_skill(d, skills, pk.id)
			recruits.skill = int(JS.num(recruits.get("skill"))) + 1
		else:
			got = pk.id
		if got != null:
			loot_kind = "new" if _gain_hero(got, pk.get("star")) else "dropped"
			for x in st.team:
				if x.id == got and JS.truthy(x.get("bonus")):
					_give_bonus(x.bonus)
					break
		var comp := []
		var tlv := []
		for x in team:
			tlv.append(x.level)
			comp.append([JS.orv(x.get("star"), 1), JS.orv(x.get("grade"), 1)])
		var max_star := 1
		var max_grade := 1
		for u in units:
			max_star = maxi(max_star, int(u.star))
			max_grade = maxi(max_grade, Rules.hero_grade(d, u.id))
		logs.append({"stage": stage, "name": st.name, "wall": st.wall, "boss": st.boss, "tries": tries, "time": time, "teamLv": tlv, "comp": comp, "plv": plv, "field": team.size(),
			"battle": res.time, "hpLeft": res.hpLeft, "got": got, "kind": loot_kind, "owned": units.size(), "maxStar": max_star, "maxGrade": max_grade,
			"myPow": side_power(d, team, skills, "A"), "foePow": side_power(d, st.team, st.skills, "E")})
		if LF != null:
			streak = 0
			if st.boss and JS.truthy(LF.get("recoverOnBoss")):
				life = maxi(life, int(LF.max)) # 장 보스를 깨면 체력이 다 차요
		stage += 1
		tries = 0
		bell_paid_n = 0
		best = maxi(best, stage)
		arrived = true
		if _shop_now():
			_shopping()
		return false
	last_hp = 0.0
	while fails.size() <= stage:
		fails.append(null)
	fails[stage] = int(JS.num(fails[stage])) + 1
	if bell_n > 0:
		bells.lost += 1
	if LF != null:
		# 체력: 살아남은 적만큼 깎이고, 위로금을 받고, 같은 판에 다시 도전해요. 0이 되면 판 전체가 끝나요
		streak += 1
		var kills := _dead_foes(res, func(x): return not JS.truthy(x.get("mob")))
		var lg := Rules.loss_gold(d, stage, kills, streak, Rules.dmg_frac(res.units))
		gold += lg
		loss_gold_sum += lg
		var ld0 := Rules.loss_damage(d, res.units)
		_t("lose", {"heart": ld0, "consolation": lg, "life": life - ld0})
		life -= ld0
		if life <= 0 and JS.truthy(LF.get("lastStand")) and not stood:
			life = 1
			stood = true
		if life <= 0:
			# power_curve용: 첫 판 기록이 있으면 그 뒤는 안 봐도 표가 같아요
			if JS.truthy(opts.get("firstRun")) and logs.size() > 0:
				return true
			_reset_run()
			return false
		if JS.truthy(LF.get("loseCampfire")):
			# 진 뒤 모닥불: 영웅 1명
			var lcs := []
			var lcf := Rules.roll_campfire(d, rnd, plv, stage, lcs)
			if lcf.size() > 0:
				var lci := _pick_hero(lcf, plv, stage, lcs)
				_gain_hero(lcf[lci], lcs[lci])
				recruits.loseCampfire = int(JS.num(recruits.get("loseCampfire"))) + 1
	elif JS.truthy(C.get("loseStepBack")) and stage > 0:
		stage = maxi(0, stage - int(C.loseStepBack))
	var bought := _shopping() if _shop_now() else 0
	if _shop_now() and JS.g(d.levelCost, "enabled") != false:
		# 골드 레벨업
		while true:
			var lowest = JS.jsort(team.duplicate(), func(a, b): return JS.num(levels.get(a.id)) - JS.num(levels.get(b.id)))[0]
			var lv := int(levels[lowest.id])
			if lv >= int(d.levelCost.maxLevel):
				break
			var cost := level_cost(d, lv)
			if not _can_pay(cost):
				break
			_t("goldLevel", {"id": lowest.id, "price": cost})
			gold -= cost
			levels[lowest.id] = lv + 1
			bought += 1
			for x in team:
				x.level = levels[x.id]
	if bought == 0:
		# 방치 보상을 기다려요
		var IDL: Dictionary = C.idle
		if IDL.get("enabled") == false:
			if JS.truthy(C.get("loseStepBack")) or LF != null:
				return false
			stuck = true
			return true
		var per_min := float(IDL.base) * pow(float(IDL.growth), stage)
		var takeable := []
		for id in shop:
			if Rules.can_take(d, skills, id, 0):
				takeable.append(Rules.skill_price(d, id, stage))
		var any_room := false
		for x in d.skills.list:
			if Rules.can_take(d, skills, x.id, 0):
				any_room = true
				break
		if not any_room:
			stuck = true
			return true
		var need: float
		if takeable.size() > 0:
			need = float(takeable.min()) + _reserve() - gold
		else:
			var rp := Rules.refresh_price(d, rerolls)
			if _shop_now() and _can_pay(rp) and rerolls < Rules.refresh_max(d):
				_t("refresh", {"price": rp})
				gold -= rp
				spent += rp
				rerolls += 1
				shop = Rules.roll_shop(d, rnd, plv, skills, _ids(units), -1)
				return false
			need = rp + _reserve() - gold
		var wait := maxf(60, ceilf(need / per_min) * 60)
		_t("idle", {"sec": wait, "gold": JS.jround(per_min * wait / 60)})
		gold += per_min * wait / 60
		time += wait
		idle_time += wait
	return false


## 체력이 0이 되면 판 전체를 처음(1-1)으로
func _reset_run() -> void:
	_t("reset", {"best": best})
	run_no += 1
	runs.append({"best": best, "time": time - run_start})
	run_start = time
	units.clear()
	levels = {}
	_start_hero() # 원작처럼 시작 유물은 아래에서 유물을 비우기 전에 받아서 사라져요
	skills.clear()
	pads = {}
	gold = JS.num(C.get("startGold"))
	mana = 0
	xp = 0
	mimic_xp = 0
	plv = 1
	stage = 0
	best = 0
	tries = 0
	streak = 0
	bell_paid_n = 0
	life = int(LF.max)
	stood = false
	last_hp = 0.0
	crys = JS.orv(Rules.crystal_start(d, rnd), [])
	crys_cells = Rules.crystal_cells(d, rnd)
	shop = Rules.roll_shop(d, rnd, 1, skills, null, -1)
	shop_h = roll_shop_heroes(d, rnd, 1, 0)
	eq_bag.clear()
	shop_e = Rules.roll_shop_equip(d, rnd, 1, 0)
	_t("start", {"heroes": _ids(units)})


## 행동 기록용 전투 상세: 영웅마다 [id, 레벨, 티어, 장비, 체력 배율, 공격 배율, 남은 체력%] / 우리 편은 배율 자리에 준 피해
func _battle_det(st: Dictionary, res: Dictionary) -> Dictionary:
	var RA := []
	var RE := []
	for x in res.units:
		if x.side == "A":
			RA.append(x)
		elif x.side == "E":
			RE.append(x)
	var eqs := func(eq) -> Array:
		var out := []
		for q in JS.orv(eq, []):
			if q != null:
				out.append(str(JS.orv(JS.g(GameDB.equip_def(d, q.id), "name"), q.id)) + str(q.grade))
		return out
	var left := func(r):
		return JS.jround(maxf(0.0, float(r.hp) if r.alive else 0.0) / float(JS.orv(r.get("maxHp"), 1)) * 100) if r != null else null
	var foe := []
	for i in st.team.size():
		var u: Dictionary = st.team[i]
		var M: Dictionary = JS.orv(u.get("mul"), {})
		foe.append([u.id, u.level, Rules.hero_grade_at(d, u.id, JS.orv(u.get("star"), 1)), eqs.call(u.get("eq")), JS.jround(float(JS.orv(M.get("hp"), 1)) * 100) / 100,
			JS.jround(float(JS.orv(M.get("atk"), 1)) * 100) / 100, left.call(JS.idx(RE, i))])
	var my := []
	for i in team.size():
		var u: Dictionary = team[i]
		var r = null
		for x in RA:
			if x.tuid == u.uid:
				r = x
				break
		if r == null:
			r = JS.idx(RA, i)
		my.append([u.id, u.level, Rules.hero_grade_at(d, u.id, JS.orv(u.get("star"), 1)), eqs.call(u.get("eq")), JS.jround(JS.num(r.get("dealt"))) if r != null else 0, left.call(r)])
	return {"foe": foe, "my": my, "rel": _ids(st.skills), "myRel": _ids(skills)}


# ───────────────────────── 힘 곡선 표 (engine.js powerCurve) ─────────────────────────
## 봇을 runs판 돌려 스테이지마다 { 적 전투력, 내 전투력, 클리어율, 첫 판 승률, 평균 도전 수, 남은 체력, 플레이어 레벨 } 평균. 첫 판(1-1로 돌아가기 전)만 봐요
static func power_curve(data: Dictionary, p_opts: Dictionary = {}) -> Array:
	var nruns := int(JS.orv(p_opts.get("runs"), 20))
	var n := int(JS.orv(data.campaign.get("perChapter"), 10))
	var rows := []
	for i in n:
		rows.append({"stage": i, "name": Rules.stage_name(data, i), "boss": Rules.is_boss(data, i), "cleared": 0, "first": 0, "tries": 0, "myPow": 0, "foePow": 0, "hpLeft": 0.0, "plv": 0})
	for r in range(1, nruns + 1):
		var res := Bot.campaign(data, {"seed": r, "meta": p_opts.get("meta"), "firstRun": true})
		var last := -1
		for e in res.log:
			if int(e.stage) <= last:
				break
			last = int(e.stage)
			if int(e.stage) >= rows.size():
				continue
			var w: Dictionary = rows[int(e.stage)]
			w.cleared += 1
			if int(JS.orv(e.get("tries"), 0)) <= 1:
				w.first += 1
			w.tries += int(JS.orv(e.get("tries"), 1))
			w.myPow += JS.num(e.get("myPow"))
			w.foePow += JS.num(e.get("foePow"))
			w.hpLeft += JS.num(e.get("hpLeft"))
			w.plv += JS.num(e.get("plv"))
	var out := []
	for w in rows:
		var c := maxi(1, int(w.cleared))
		out.append({"stage": w.stage, "name": w.name, "boss": w.boss, "clearRate": float(w.cleared) / nruns, "firstWin": float(w.first) / w.cleared if w.cleared > 0 else 0.0,
			"tries": float(w.tries) / c, "myPow": JS.jround(w.myPow / c), "foePow": JS.jround(w.foePow / c),
			"ratio": JS.jround(float(w.myPow) / w.foePow * 100) / 100 if JS.truthy(w.foePow) else 0.0, "hpLeft": JS.jround(w.hpLeft / c * 100), "plv": JS.jround(float(w.plv) / c * 10) / 10})
	return out


# ───────────────────────── 봇이 쓰는 규칙 (engine.js 같은 이름) ─────────────────────────
## 안정 정렬 뒤 [0]과 같아요: key가 가장 작은 것 중 첫째
static func _first_min(list: Array, key: Callable):
	var m = null
	var mk := 0.0
	for x in list:
		var k := float(key.call(x))
		if m == null or k < mk:
			m = x
			mk = k
	return m


static func campfire_at_start(d: Dictionary) -> bool:
	var CF = JS.g(d.get("events"), "campfire")
	return CF is Dictionary and JS.truthy(CF.get("atStart")) and not Rules._arr(d.events.get("off")).has("campfire")


## 시작 덤 영웅: recruit.startExtra명, 레벨 1 등급 확률로(have와 겹치지 않게)
static func start_extras(d: Dictionary, rnd: Callable, have: Array, stars: Array) -> Array:
	var out := []
	for _i in int(JS.num(d.recruit.get("startExtra"))):
		var xo := {}
		out.append(Rules.pick_hero_by_grade(d, rnd, 1, have + out, "", xo))
		stars.append(xo.star)
	return out


## 상점 영웅 칸: [{ id, star, price }] shop.heroes개
static func roll_shop_heroes(d: Dictionary, rnd: Callable, plv: int, n: int) -> Array:
	var S: Dictionary = d.shop
	var out := []
	var got := []
	for _i in int(JS.num(S.get("heroes"))):
		var so := {}
		var id := Rules.pick_hero_by_grade(d, rnd, Rules.grade_lv_of(d, n, plv), got, "", so)
		if id == "":
			break
		got.append(id)
		out.append({"id": id, "star": so.star, "price": int(JS.jround(float(JS.orv(S.get("heroPrice"), 110)) * Rules.hero_grade_at(d, id, so.star) * pow(float(S.priceGrowth), n)))})
	return out


static func sell_skill(owned: Array, id):
	for i in owned.size():
		if owned[i].id == id:
			return owned.pop_at(i)
	return null


static func power(d: Dictionary, id, lv, star) -> float:
	var h: Dictionary = Rules.hero(d, id)
	var g := 1.0 + float(d.growth.perLevel) * (float(lv) - 1.0)
	var gr = JS.orv(h.get("grade"), 1)
	var s := GameDB.star_mul(d, star, gr)
	var sa := GameDB.star_arr(d, star, "atkMul", gr)
	return sqrt(float(h.hp) * g * s * float(h.atk) * g * sa / float(h.interval))


static func effect_levels(d: Dictionary, id) -> Dictionary:
	var GE: Dictionary = JS.orv(d.get("gradeEffects"), {})
	var b: Dictionary = JS.orv(GE.get(str(Rules.hero_grade(d, id))), {"ult": 1, "pas": 0})
	var h = GameDB.hero_by_id(d, id)
	return {"ult": b.get("ult"), "pas": b.get("pas") if h != null and JS.truthy(h.get("passive")) else 0}


## 화면용 전투력(정수): 능력치 힘 × 스킬 배율
static func unit_power(d: Dictionary, u: Dictionary, lv) -> int:
	var per := float(JS.orv(JS.g(d.get("gradeEffects"), "ultPer"), 0.3))
	var sk := Rules.unit_skills(d, u)
	var base := float(JS.orv(effect_levels(d, u.id).ult, 1))
	var ex := 0.0
	for i in range(1, sk.size()):
		ex += per * float(sk[i].lv)
	var mul := 1.0 + per * (float(sk[0].lv) - base) + ex
	return int(JS.jround(power(d, u.id, JS.orv(lv, d.startLevel), JS.orv(u.get("star"), 1)) * mul))


## 전투력에 곱할 유물 배율: 1 + 지금 등급 × powerPerGrade 합
## shortcut: 원작처럼 유물 종류·조건을 안 따지는 어림값, 원작이 종류별 기대값으로 바뀌면 같이
static func relic_power_mul(d: Dictionary, owned) -> float:
	var p := JS.num(d.skills.get("powerPerGrade"))
	var s := 0.0 # 원작처럼 0부터 더한 뒤 1을 더해요(순서가 다르면 반올림이 1 어긋나요)
	for x in JS.orv(owned, []):
		s += p * Rules.skill_grade_now(d, x)
	return 1.0 + s


## 한쪽 전투력: 우리 편 = unitPower 합 × 유물 배율, 적 = unitPower × √(체력·공격 배율) 합 × 유물 배율. 몹은 뺌
static func side_power(d: Dictionary, team_: Array, owned, side: String) -> int:
	var p := 0.0
	for x in team_:
		var h = GameDB.hero_by_id(d, x.id)
		if h == null or JS.truthy(h.get("mob")):
			continue
		var M: Dictionary = JS.orv(x.get("mul"), {})
		var m := sqrt(float(JS.orv(M.get("hp"), 1)) * float(JS.orv(M.get("atk"), 1))) if side == "E" else 1.0
		p += unit_power(d, {"id": x.id, "star": JS.orv(x.get("star"), 1), "ultLv": x.get("ultLv"), "pasLv": x.get("pasLv"), "extra": x.get("extra")}, x.get("level")) * m
	return int(JS.jround(p * relic_power_mul(d, owned)))


static func cost_cap(d: Dictionary, cleared: int) -> int:
	var c: Dictionary = d.recruit.costCap
	if c.get("enabled") == false:
		return 999
	return mini(int(c.max), int(c.start) + int(floor(float(cleared) / float(c.every))))


static func _front(d: Dictionary, id) -> bool:
	var r = Rules.hero(d, id).get("role")
	return r == "tank" or r == "warrior"


## 칸 정하기: 탱커·전사는 앞열부터, 나머지는 뒷열부터
static func place_slots(d: Dictionary, list: Array) -> Array:
	var used := []
	var out := []
	var lines := JS.truthy(d.battle.arena.get("lines"))
	for x in JS.jsort(list.duplicate(), func(a, b): return int(_front(d, b.id)) - int(_front(d, a.id))):
		var order: Array
		if lines:
			order = [0, 1, 2, 3, 4, 5, 6, 7, 8] if _front(d, x.id) else [6, 7, 8, 3, 4, 5, 0, 1, 2]
		else:
			order = [0, 1, 2, 3, 4] if _front(d, x.id) else [2, 3, 4, 0, 1]
		var s = null
		for i in order:
			if not used.has(i):
				s = i
				break
		used.append(s)
		out.append({"id": x.id, "slot": s, "ref": x})
	return out


## 봇의 편성: 힘 센 순서로, 코스트 상한과 전장 칸 안에서 채워요
static func auto_formation(d: Dictionary, roster: Array, cap: int, field: int) -> Array:
	if field <= 0:
		field = int(d.recruit.fieldSlots)
	var list := JS.jsort(roster.duplicate(), func(a, b): return power(d, b.id, b.level, JS.orv(b.get("star"), 1)) - power(d, a.id, a.level, JS.orv(a.get("star"), 1)))
	var pick := []
	var used := 0
	for r in list:
		var c := int(Rules.hero(d, r.id).cost)
		if pick.size() < field and used + c <= cap:
			pick.append(r)
			used += c
	var out := []
	for p in place_slots(d, pick):
		var r: Dictionary = p.ref
		var gr := int(JS.orv(r.get("star"), 1))
		var hg := Rules.hero_grade(d, p.id)
		# 원작처럼 rk·alt·keep은 전투로 안 넘겨요
		out.append({"uid": r.uid, "id": p.id, "level": r.level, "star": gr, "grade": hg, "slot": p.slot, "mul": {"hp": GameDB.star_mul(d, gr, hg), "atk": GameDB.star_arr(d, gr, "atkMul", hg)},
			"ultLv": r.get("ultLv"), "extra": r.get("extra"), "eq": r.get("eq")})
	return out


## 합칠 수 있는 짝을 모두 합쳐요. 반환: 합성 횟수
static func auto_merge(d: Dictionary, units_: Array, bag) -> int:
	var n := 0
	var again := true
	while again:
		again = false
		for i in units_.size():
			if again:
				break
			for j in range(i + 1, units_.size()):
				if Rules.can_merge(d, units_[i], units_[j]):
					Rules.merge_units(d, units_, units_[i].uid, units_[j].uid, bag)
					n += 1
					again = true
					break
	return n


## 전투용: roster 항목에 넣을 { ultLv, extra, rk, alt, keep, eq }
static func unit_battle_spec(d: Dictionary, u: Dictionary) -> Dictionary:
	var sk := Rules.unit_skills(d, u)
	var extra := []
	for i in range(1, sk.size()):
		extra.append({"from": sk[i].from, "lv": sk[i].lv})
	return {"ultLv": sk[0].lv, "extra": extra, "rk": u.get("rk"), "alt": JS.truthy(u.get("alt")), "keep": u.get("keep"), "eq": u.get("eq")}


## 쌓인 공격력(keep)이 판이 끝나도 남게: 전투 결과를 영웅·유물에 적어요
static func apply_keep(units_: Array, res: Dictionary) -> Dictionary:
	for r in JS.orv(res.get("units"), []):
		if r.side != "A" or not JS.truthy(r.get("keep")):
			continue
		var u = Rules._unit(units_, r.tuid)
		if u != null:
			u.keep = r.keep
	for r in JS.orv(res.get("relics"), []):
		if r.side == "A" and JS.truthy(r.get("keep")) and r.get("src") is Dictionary:
			r.src.keep = r.keep
	return res


## 발판: 그 칸에 선 영웅은 'r:종족'이면 종족, 아니면 속성이 더해져요
static func pad_team(team_: Array, pads_: Dictionary) -> Array:
	var out := []
	for x in team_:
		var el = pads_.get(int(x.slot))
		if not JS.truthy(el):
			out.append(x)
			continue
		var y: Dictionary = x.duplicate()
		if str(el).begins_with("r:"):
			y.race2 = str(el).substr(2)
		else:
			y.el2 = el
		out.append(y)
	return out


static func _chest_grade(d: Dictionary, plv: int):
	var P = d.get("player")
	var CH: Dictionary = d.events.chest
	if not JS.truthy(CH.get("grades")) or not (P is Dictionary) or not JS.truthy(P.get("chestGrade")):
		return null
	return clampi(int(P.chestGrade[clampi(plv - 1, 0, P.chestGrade.size() - 1)]), 1, CH.grades.size())


## 보물상자 보상: frac = 입힌 피해 비율(0~1). { tier, gold, mana, scroll, next, tiers }
static func chest_reward(d: Dictionary, n: int, bell: int, frac: float, plv: int) -> Dictionary:
	var CH: Dictionary = d.events.chest
	var CB: Dictionary = JS.orv(CH.get("bell"), {})
	var G = _chest_grade(d, plv)
	var mul := 1.0 if G != null else 1.0 + JS.num(CB.get("reward")) * bell
	var base := float(Rules.stage_reward(d, n, 0))
	var out := {"tier": 0, "gold": 0.0, "mana": 0, "scroll": 0, "next": null, "tiers": 0}
	var TT: Array = CH.grades[G - 1].tiers if G != null else CH.tiers
	out.tiers = TT.size()
	for T in TT:
		if frac + 1e-9 >= float(T.at):
			out.tier += 1
			out.gold += JS.num(T.get("gold")) * base * mul
			if JS.truthy(T.get("mana")):
				out.mana += maxi(int(T.mana), int(floor(float(T.mana) * mul)))
			if JS.truthy(T.get("scroll")):
				out.scroll += maxi(int(T.scroll), int(floor(float(T.scroll) * mul)))
		elif out.next == null:
			out.next = T.at
	out.gold = JS.jround(out.gold)
	return out


## 클리어 골드(종을 울린 만큼 늘어요). Rules.stage_reward에 종 배율을 더한 것
static func stage_reward(d: Dictionary, n: int, bell: int, ev, plv: int) -> float:
	var CG: float = Rules.perk(d, plv).clearGold if plv > 0 else 0.0
	var Rw: Dictionary = d.campaign.reward
	bell = clampi(bell, 0, Rules.bell_max(d, n, ev))
	var bg := JS.num(d.bell.get("gold")) * bell if d.get("bell") is Dictionary else 0.0
	return JS.jround((CG if CG != 0 else float(Rw.base) * pow(float(Rw.growth), n)) * (1.0 + bg))


static func level_cost(d: Dictionary, lv: int) -> int:
	return int(JS.jround(float(d.levelCost.base) * pow(float(d.levelCost.growth), lv - 1)))


## 레벨업 보상 종류: 새 레벨마다 levelPick을 번갈아 1개. 후보가 없으면 다른 종류, 둘 다 없으면 null
static func level_pick_kind(d: Dictionary, lv: int, units_: Array, owned: Array):
	var P: Array = JS.orv(d.player.get("levelPick"), [])
	for i in P.size():
		var k = P[(lv + i) % P.size()]
		if level_pick_roll(d, func() -> float: return 0.0, k, units_, owned) != null:
			return k
	return null


static func level_pick_roll(d: Dictionary, rnd: Callable, kind, units_: Array, owned: Array):
	var L := []
	if kind == "hero":
		for u in units_:
			if not JS.truthy(Rules.hero(d, u.id).get("mob")):
				L.append(u.id)
	elif kind == "skill":
		var mx := int(JS.orv(JS.g(d.get("transcend"), "maxLv"), 5))
		for u in units_:
			if int(Rules.unit_skills(d, u)[0].lv) < mx:
				L.append(u.uid)
	else:
		for s in owned:
			if Rules.can_take(d, owned, s.id, 999):
				L.append(s.id)
	return L[int(floor(rnd.call() * L.size()))] if L.size() > 0 else null


## 캐릭터 강화: 그 개체의 기본 스킬 레벨 +1 (u.tr[자기 id])
static func skill_up(units_: Array, uid) -> bool:
	var u = Rules._unit(units_, uid)
	if u == null:
		return false
	if not (u.get("tr") is Dictionary):
		u.tr = {}
	u.tr[u.id] = int(JS.num(u.tr.get(u.id))) + 1
	return true
