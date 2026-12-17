class_name Battle
extends RefCounted
## 실시간 자동 전투 한 판. 원래 engine.js의 createBattle을 줄 단위로 옮겼어요.
## 같은 시드·같은 편성이면 웹 버전과 같은 결과(승패·시간·피해·기록)가 나와요.
##
## 쓰는 법:
##   var b := Battle.new(GameDB.data(), ally, enemy, {"seed": 7, "record": true})
##   while b.result == null: b.step()
##   var res := b.finish()
## ally/enemy: [{ id, level, slot(0~8), star?, mul?: {hp, atk}, eq?, rk?, alt?, ... }]

const SELF_ULT := {"coral": 1, "seeds": 1, "taunt": 1, "teamShield": 1, "healAll": 1, "haste": 1, "shieldOne": 1, "selfShield": 1, "selfHeal": 1, "defUp": 1, "teamDefUp": 1, "healPctAll": 1, "revive1": 1, "reviveAll": 1, "stone": 1, "buff": 1, "selfHaste": 1, "chillAll": 1, "dash": 1, "tide": 1, "chillEnergy": 1}
const TIMER_FIELDS := ["taunt", "defT", "disarm", "slow", "haste", "buffT", "stun", "stealth", "root", "blind", "burnAmp", "winT", "markT", "tbT", "drumT", "coralT", "linkT", "tideT", "petCd"]
const NTH_KINDS := {"nthChain": 1, "nthBolt": 1, "nthDouble": 1, "nthPierce": 1, "nthSplash": 1, "nthAll": 1}

var data: Dictionary
var B: Dictionary
var AR: Dictionary
var SK: Dictionary
var EFX: Dictionary
var GE: Dictionary
var opts: Dictionary
var rng: JS.Rng
var mods: Dictionary
var rec := false

var EN: Dictionary
var TG := ""
var EL: Dictionary
var SY_pick := ""
var SY_o: Dictionary
var HD_pick := ""
var HD_o: Dictionary
var SE: Dictionary

var t := 0.0
var log := []
var _uid := 0
var A: Array = []
var E: Array = []

var magic := false
var burning := false
var inLink := false
var noFeed := false
var shSrc = null
var ultSrc = null
var ultEl = null
var ultHit := false
var relHit := false
var ultHpB := false
var relicNow = null

var result = null
var fieldFx: Array = []
var skills: Array = []
var enemySkills: Array = []
var allSkills: Array = []
var status := {"A": {"burn": 0, "slow": 0, "stun": 0}, "E": {"burn": 0, "slow": 0, "stun": 0}}
var potionLog: Array = []
var CRY = null


# ───────────────────────── 만들기 ─────────────────────────
func _init(p_data: Dictionary, ally: Array, enemy: Array, p_opts: Dictionary = {}) -> void:
	data = p_data
	opts = p_opts
	B = data.battle
	AR = B.arena
	rng = JS.make_rng(JS.orv(opts.get("seed"), 1))
	mods = JS.orv(opts.get("modules"), {})
	rec = JS.truthy(opts.get("record"))
	EN = _mod("energy").o
	TG = _mod("targeting").pick
	EL = _mod("element").o
	var sy := _mod("synergy")
	SY_pick = sy.pick
	SY_o = sy.o
	var hd := _mod("healDecay")
	HD_pick = hd.pick
	HD_o = hd.o
	SE = _mod("startEnergy").o
	EFX = JS.orv(data.get("elementFx"), {})
	SK = data.skills

	for s in ally:
		var x := _make_unit(s, "A")
		x.tuid = s.get("tuid") if s.get("tuid") != null else s.get("uid")
		if JS.truthy(s.get("keep")):
			x.keepN = JS.num(s.keep.get("n"))
			x.keepAtk = JS.num(s.keep.get("atk"))
			x.stkAtk = x.stkAtk + x.keepAtk
		A.append(x)
	for s in enemy:
		E.append(_make_unit(s, "E"))

	GE = JS.orv(data.get("gradeEffects"), {"1": {"ult": 1, "pas": 1}, "ultPer": 0.25, "pasPer": 0.5, "maxLv": 5})
	var all0 := A + E
	for i in all0.size():
		_init_effects(all0[i], ally[i] if i < A.size() else enemy[i - A.size()])
	for u in A + E:
		_start_passive(u)

	if SY_pick == "on":
		for L in [A, E]:
			var cnt := {}
			for u in L:
				cnt[u.el] = JS.num(cnt.get(u.el)) + 1
				if JS.truthy(u.el2):
					cnt[u.el2] = JS.num(cnt.get(u.el2)) + 1
			for u in L:
				var c := maxf(JS.num(cnt.get(u.el)), JS.num(cnt.get(u.el2)) if JS.truthy(u.el2) else 0.0)
				if c >= 5:
					u.atk *= 1 + float(SY_o.at5)
				elif c >= 3:
					u.atk *= 1 + float(SY_o.at3)

	skills = _mk_skills(opts.get("skills"), "A")
	enemySkills = _mk_skills(opts.get("enemySkills"), "E")
	allSkills = skills + enemySkills
	for sk in allSkills:
		sk.stats = {"dealt": 0.0, "healed": 0.0, "shield": 0.0, "casts": 0}
		if JS.truthy(sk.kn) and sk.def.get("kind") == "stack":
			var kT: Array = E if sk.side == "E" else A
			var kok := _tag_match(sk.def.get("tag"), kT)
			for x in kT:
				if kok.call(x):
					x.stkAtk = x.stkAtk + sk.kn * float(sk.def.amount) * sk.mul
	_line_relics()
	for u in A + E:
		u.b0 = {"hp": u.maxHp, "atk": u.atk, "iv": u.interval}
	_apply_potions()
	_apply_crystal()


func _mod(key: String) -> Dictionary:
	var m: Dictionary = data.modules[key]
	var p = JS.orv(mods.get(key), m.pick)
	return {"pick": p, "o": m.options[p]}


func _hb(HB, job, s: String) -> float:
	if HB == null:
		return 0.0
	return JS.num(JS.g(JS.orv(HB.get(job), {}), s)) + JS.num(JS.g(JS.orv(HB.get("all"), {}), s))


func _en_cost(h: Dictionary) -> float:
	return JS.num(JS.orv(JS.orv(h.get("ultCost"), JS.g(B.get("energyCost"), h.get("job"))), B.energyMax))


func _make_unit(spec: Dictionary, p_side: String) -> BattleUnit:
	var h = GameDB.hero_by_id(data, spec.get("id"))
	var alt0 := false
	if spec.get("alt") != null:
		alt0 = JS.truthy(spec.alt)
	elif p_side == "E" and h != null and not JS.truthy(h.get("mob")) and JS.truthy(h.get("ult2")):
		alt0 = rand() < 0.5
	var rk0 = spec.get("rk")
	if not JS.truthy(rk0):
		if p_side == "E" and h != null and not JS.truthy(h.get("mob")) and JS.truthy(h.get("ult")) and JS.truthy(h.ult.get("ranks")):
			var st0 = JS.orv(spec.get("star"), 1)
			rk0 = GameDB.rank_random(data, {"id": h.id, "uid": JS.num(spec.get("slot")) + 1, "star": st0, "alt": alt0}, int(JS.num(JS.orv(h.get("grade"), 1))) - 1 + int(JS.num(st0)) - 1)
		else:
			rk0 = null
	if h != null and ((JS.truthy(rk0) and JS.truthy(h.get("ult")) and JS.truthy(h.ult.get("ranks"))) or (alt0 and JS.truthy(h.get("ult2")))):
		var h1: Dictionary = h.duplicate(false)
		h1["ult"] = GameDB.ranked_ult(data, h, rk0, alt0)
		if alt0 and JS.truthy(h.get("ult2")):
			h1["ultName"] = h.ult2.get("name")
		h = h1
	var lv := JS.num(JS.orv(spec.get("level"), 1))
	var gmul := 1.0 + float(data.growth.perLevel) * (lv - 1.0)
	var m: Dictionary = JS.orv(spec.get("mul"), {})
	var eqS := GameDB.equip_stats(data, spec.get("eq"))
	var HB = data.get("heroBoost") if p_side == "A" and JS.truthy(data.get("heroBoost")) else null
	var hp_: float = float(h.hp) * gmul * JS.num(JS.orv(m.get("hp"), 1)) * (1.0 + _hb(HB, h.get("job"), "hp")) * (1.0 if JS.truthy(h.get("mob")) else JS.num(JS.orv(B.get("heroHp"), 1))) * (1.0 + eqS.hp)
	var slot_: int = int(spec.slot)
	var p0 = JS.orv(JS.idx(AR.pos, slot_), AR.pos[0])
	var u := BattleUnit.new()
	_uid += 1
	u.uid = _uid
	u.id = h.id
	u.name = String(JS.orv(h.get("name"), ""))
	u.h = h
	u.side = p_side
	u.slot = slot_
	u.star = int(JS.num(JS.orv(spec.get("star"), 1)))
	if JS.truthy(AR.get("lines")):
		u.line = int(JS.num(JS.orv(JS.idx(AR.lines, slot_), 0)))
	else:
		u.line = 0 if slot_ < 2 else 1
	var front0: bool = (int(JS.num(JS.orv(JS.idx(AR.lines, slot_), 0))) == 0) if JS.truthy(AR.get("lines")) else slot_ < 2
	u.front = front0 or h.get("mob") == "goblin" or h.get("mob") == "chest"
	u.level = int(lv)
	u.x = float(spec.x) if spec.get("x") != null else (float(p0[0]) if p_side == "A" else float(AR.w) - float(p0[0]))
	u.y = float(spec.y) if spec.get("y") != null else float(p0[1])
	u.face = 1.0 if p_side == "A" else -1.0
	u.moving = false
	u.tgt = null
	u.reach = JS.num(AR.reach.get(h.get("range")))
	u.spd = JS.num(AR.speed.get(h.get("range")))
	u.maxHp = hp_
	u.hp = hp_
	u.atk = float(h.atk) * gmul * JS.num(JS.orv(m.get("atk"), 1)) * (1.0 + _hb(HB, h.get("job"), "atk")) * (1.0 + eqS.atk)
	u.def = float(h.def) * gmul * GameDB.star_arr(data, spec.get("star"), "defMul", h.get("grade")) * (1.0 + _hb(HB, h.get("job"), "def")) * (1.0 + eqS.def)
	u.interval = float(h.interval) / JS.num(JS.orv(spec.get("spd"), 1)) / (1.0 + eqS.spd)
	u.range = String(JS.orv(h.get("range"), ""))
	u.swampV = JS.num(spec.get("swamp"))
	u.swampE = JS.num(spec.get("swampE"))
	u.race2 = spec.race2 if JS.truthy(spec.get("race2")) and spec.race2 != h.get("race") else null
	u.el = JS.orv(spec.get("el"), h.get("el"))
	u.el2 = spec.el2 if JS.truthy(spec.get("el2")) and spec.el2 != JS.orv(spec.get("el"), h.get("el")) else null
	var cost := _en_cost(h)
	u.enMax = cost
	var ult = h.get("ult")
	if JS.truthy(ult) and JS.truthy(ult.get("trig")):
		u.energy = cost if ult.trig.get("kind") == "start" else 0.0
	else:
		u.energy = minf(cost, JS.num(SE.get("value")) + JS.num(spec.get("energy")))
	u.trig = ult.trig if JS.truthy(ult) and JS.truthy(ult.get("trig")) else null
	u.timer = rand() * JS.num(B.get("startJitter"))
	u.alive = true
	u.grade = int(JS.num(JS.orv(h.get("grade"), 1)))
	u.crit = GameDB.crit_chance(data, h) + _hb(HB, h.get("job"), "crit")
	u.rk = rk0 if JS.truthy(rk0) else null
	u.alt = alt0
	u.boss = JS.truthy(spec.get("boss"))
	u.merc = JS.truthy(spec.get("merc"))
	u.blue = JS.truthy(spec.get("blue"))
	u.endureOnce = JS.truthy(spec.get("endure"))
	u.stats = {"dealt": 0.0, "taken": 0.0, "healed": 0.0, "ults": 0, "shield": 0.0}
	return u


func _init_effects(u: BattleUnit, spec: Dictionary) -> void:
	var base = JS.orv(JS.orv(GE.get(str(u.grade)), GE.get("1")), {"ult": 1, "pas": 0})
	var TRD: Dictionary = JS.orv(data.get("transcend"), {})
	var lvCap := maxf(JS.num(JS.orv(GE.get("maxLv"), 5)), JS.num(JS.orv(TRD.get("maxLv"), 5)) if JS.truthy(TRD.get("enabled")) else 0.0)
	u.ultLv = minf(lvCap, JS.num(JS.orv(spec.get("ultLv"), base.ult)))
	var ext := []
	for e in JS.orv(spec.get("extra"), []):
		var hh = GameDB.hero_by_id(data, e.get("from"))
		if hh != null and JS.truthy(hh.get("ult")):
			var kr := 1.0 + JS.num(GE.get("ultPer")) * (minf(lvCap, float(e.lv)) - 1.0)
			ext.append({"from": e.from, "ult": hh.ult, "el": hh.get("el"), "lv": e.lv, "kr": kr, "k": kr * JS.num(JS.orv(JS.g(B.get("ultPower"), hh.get("job")), 1)) * JS.num(JS.orv(hh.get("ultPow"), 1))})
	u.extra = ext
	var PO = GE.get("passiveOn")
	var pas0: float
	if JS.truthy(PO) and JS.truthy(PO.get("off")):
		pas0 = 0.0
	elif JS.truthy(PO):
		var star_ := JS.num(JS.orv(spec.get("star"), 1))
		var merge = JS.g(data.recruit, "merge")
		var gnow := float(u.grade) + (star_ - 1.0 if JS.truthy(merge) and JS.truthy(merge.get("byGrade")) else 0.0)
		pas0 = 1.0 if star_ >= JS.num(JS.orv(PO.get("star"), 1)) and gnow >= JS.num(PO.get("grade")) else JS.num(base.get("pas"))
	else:
		pas0 = JS.num(base.get("pas"))
	if JS.truthy(u.h.get("passive")):
		u.pasLv = minf(JS.num(JS.orv(GE.get("maxLv"), 5)), JS.num(spec.pasLv) if spec.get("pasLv") != null else pas0)
	else:
		u.pasLv = 0.0
	u.ukLv = 1.0 + JS.num(GE.get("ultPer")) * (u.ultLv - 1.0)
	u.uk = (1.0 + JS.num(GE.get("ultPer")) * (u.ultLv - 1.0)) * JS.num(JS.orv(JS.g(B.get("ultPower"), u.h.get("job")), 1)) * JS.num(JS.orv(u.h.get("ultPow"), 1))
	u.noUlt = JS.truthy(spec.get("noUlt"))
	u.noPas = JS.truthy(spec.get("noPas"))
	if JS.truthy(opts.get("statsOnly")) or u.noUlt:
		u.extra = []
	if u.pasLv > 0 and not JS.truthy(opts.get("statsOnly")) and not u.noPas:
		if JS.truthy(u.h.get("pasPow")):
			var pp: Dictionary = u.h.passive.duplicate(false)
			pp["v"] = float(u.h.passive.v) * float(u.h.pasPow)
			u.pas = pp
		else:
			u.pas = u.h.passive
		var v := float(u.pas.v) * (1.0 + JS.num(GE.get("pasPer")) * (u.pasLv - 1.0))
		u.pv0 = v
		u.pv = v


func _start_passive(u: BattleUnit) -> void:
	if u.pas == null:
		return
	var k = u.pas.get("kind")
	var mine: Array = A if u.side == "A" else E
	var opp: Array = E if u.side == "A" else A
	if k == "shieldAlly":
		var others := mine.filter(func(x): return x != u)
		JS.jsort(others, func(a, b): return dist(a, u) - dist(b, u))
		var na: BattleUnit = others[0] if others.size() > 0 else u
		na.shield += na.maxHp * u.pv
	elif k == "openHaste":
		u.haste = JS.num(PP(u).get("dur"))
		u.hasteAmt = u.pv
	elif k == "teamEnergyStart":
		for x in mine:
			x.energy = minf(x.enMax, x.energy + u.pv)
	elif k == "ambush":
		u.stealth = u.pv
	elif k == "dive" and opp.size() > 0:
		var bk: BattleUnit = JS.pick(opp, func(x, m): return absf(x.x - u.x) > absf(m.x - u.x))
		u.x = bk.x - u.face * 40.0
		u.y = bk.y
	if k == "shieldStart":
		u.shield += u.maxHp * u.pv
	elif k == "energyStart":
		u.energy = minf(u.enMax, u.energy + u.pv)
	elif k == "haste":
		u.interval /= 1.0 + u.pv
	elif k == "auraAtk":
		for x in (A if u.side == "A" else E):
			x.atk *= 1.0 + u.pv


func _mk_skills(list, p_side: String) -> Array:
	var out := []
	for s in JS.orv(list, []):
		var df = GameDB.skill_by_id(data, s.get("id"))
		var lv := JS.num(JS.orv(s.get("level"), 1))
		var per := JS.num(SK.get("perGrade")) if JS.truthy(SK.get("gradeUp")) else JS.num(SK.get("perLevel"))
		var kn := 0.0
		if JS.truthy(df.get("keep")) and JS.truthy(s.get("keep")):
			kn = minf(JS.num(JS.orv(s.keep.get("n"), 0)), JS.num(df.get("max")))
		out.append({"def": df, "side": p_side, "lv": lv, "mul": 1.0 + per * (lv - 1.0), "timer": JS.num(df.get("cd")) * JS.num(SK.get("firstAt")), "fired": 0, "src": s, "kn": kn})
	return out


func _line_relics() -> void:
	for sk in allSkills:
		var d: Dictionary = sk.def
		if d.get("trigger") != "line":
			continue
		var T: Array = team(sk.side)
		var v: float = float(d.amount) * sk.mul
		var hitU := []
		var cnt := {}
		var starSum := 0.0
		for x in T:
			if not JS.truthy(x.h.get("mob")):
				starSum += float(x.star)
		for x in T:
			cnt[x.line] = JS.num(cnt.get(x.line)) + 1
		var tmL := _tag_match(d.get("tag"), T)
		for x in T:
			if d.get("line") != null and x.line != int(d.line):
				continue
			if JS.truthy(d.get("tag")) and (JS.truthy(x.h.get("mob")) or not tmL.call(x)):
				continue
			if JS.truthy(d.get("alone")) and JS.num(cnt.get(x.line)) != 1.0:
				continue
			if JS.truthy(d.get("full")) and JS.num(cnt.get(x.line)) < float(d.full):
				continue
			var kd = d.get("kind")
			if kd == "lineGuard":
				x.lineDR = x.lineDR + v
			elif kd == "lineThorns":
				x.lineTh = x.lineTh + v
			elif kd == "lineEnergy":
				x.energy = minf(x.enMax, x.energy + v)
			elif kd == "lineCare":
				x.lineCare = x.lineCare + v
			elif kd == "lineHaste":
				x.interval /= 1.0 + v
			elif kd == "lineHide":
				x.stealth = maxf(x.stealth, v)
			elif kd == "lineAtk":
				x.atk *= 1.0 + v
			elif kd == "starCrown":
				x.atk *= 1.0 + v * starSum
			elif kd == "lineDef":
				x.def += v
			elif kd == "lineBurn":
				x.relBurn = {"dur": maxf(float(d.dur), x.relBurn.dur if x.relBurn != null else 0.0), "mul": maxf(v, x.relBurn.mul if x.relBurn != null else 0.0)}
			hitU.append(x.uid)
		sk.fired += 1
		if rec and hitU.size() > 0:
			log.append({"t": t, "kind": "relicLine", "id": d.id, "side": sk.side, "uids": hitU})


func _apply_potions() -> void:
	for pt in JS.orv(opts.get("potions"), []):
		var P = GameDB.potion_by_id(data, pt.get("id"))
		if P == null:
			continue
		var T: Array = alive(A).filter(func(x): return not JS.truthy(x.h.get("mob")))
		if T.is_empty():
			continue
		if P.get("target") == "rand":
			var cand := T.filter(func(x): return pt.get("slot") != null and x.slot == int(pt.slot))
			var one: BattleUnit = cand[0] if cand.size() > 0 else T[int(floor(rand() * T.size()))]
			T = [one]
		for x in T:
			var v := float(P.amount)
			var k = P.kind
			if k == "swamp":
				x.swampV = x.swampV + v
				if JS.truthy(P.get("every")):
					x.swampE = float(P.every)
			elif k == "lineGuard":
				x.lineDR = x.lineDR + v
			elif k == "lineThorns":
				x.lineTh = x.lineTh + v
			elif k == "lineEnergy":
				x.energy = minf(x.enMax, x.energy + v)
			elif k == "lineCare":
				x.lineCare = x.lineCare + v
			elif k == "lineHaste":
				x.interval /= 1.0 + v
			elif k == "lineHide":
				x.stealth = maxf(x.stealth, v)
			elif k == "lineAtk":
				x.atk *= 1.0 + v
		potionLog.append({"id": P.id, "uids": T.map(func(x): return x.uid), "slots": T.map(func(x): return x.slot)})


const RC := [52.0, 100.0, 150.0, 210.0, 262.0, 314.0, 366.0]


func _apply_crystal() -> void:
	var OC = opts.get("crystal")
	if not JS.truthy(OC) or not JS.truthy(OC.get("cells")):
		return
	var cL := []
	for id in JS.orv(OC.get("ids"), []):
		var c = GameDB.crystal_by_id(data, id)
		if c != null:
			cL.append(c)
	if cL.is_empty():
		return
	var mU = _on_cell(OC.cells[0])
	var pU = _on_cell(OC.cells[1])
	var more := JS.num(OC.get("more"))
	if mU != null:
		_cry_app(cL, more, mU, "minus", 1)
	if mU != null and pU != null:
		_cry_app(cL, more, pU, "plus", 1)
		CRY = {"m": mU, "p": pU, "on": true, "cL": cL, "more": more}


func _on_cell(sl) -> BattleUnit:
	for x in A:
		if sl != null and x.slot == int(sl) and not JS.truthy(x.h.get("mob")):
			return x
	return null


func _cry_app(cL: Array, more: float, u: BattleUnit, key: String, sgn: int) -> void:
	for c in cL:
		var v := JS.num(c.get(key)) - (more if key == "minus" else 0.0)
		var f := 1.0 + v
		var s = c.get("stat")
		if sgn < 0:
			f = 1.0 / f
			v = -v
		if s == "hp":
			u.maxHp *= f
			u.hp *= f
		elif s == "atk":
			u.atk *= f
		elif s == "def":
			u.def *= f
		elif s == "aspd":
			u.interval /= f
		elif s == "crit":
			u.crit *= f
		elif s == "move":
			u.spd *= f
		elif s == "energy":
			u.enMul = JS.num(JS.orv(u.enMul, 1)) * f
		elif s == "care":
			u.lineCare = u.lineCare + v
		elif s == "reach":
			var ci := 0
			for i in RC.size():
				if absf(RC[i] - u.reach) < absf(RC[ci] - u.reach):
					ci = i
			u.reach = RC[clampi(ci + int(JS.jround(v)), 0, RC.size() - 1)]


# ───────────────────────── 기본 도우미 ─────────────────────────
func rand() -> float:
	return rng.next()


func team(p_side: String) -> Array:
	return A if p_side == "A" else E


func foes(u: BattleUnit) -> Array:
	return E if u.side == "A" else A


func JP(u) -> Dictionary:
	if u != null and JS.truthy(B.get("jobPassive")):
		var v = B.jobPassive.get(u.h.get("job"))
		if JS.truthy(v):
			return v
	return {}


func alive(list: Array) -> Array:
	return list.filter(func(x): return x.alive)


func on(u: BattleUnit, k: String) -> bool:
	u._k = k
	return (u.pas != null and u.pas.get("kind") == k) or (u.winT > 0 and u.win != null and u.win.get("kind") == k)


func has(u, k: String) -> bool:
	return u != null and u.alive and on(u, k)


func holders(p_side: String, k: String) -> Array:
	return alive(team(p_side)).filter(func(x): return on(x, k))


## 지금 켜진 효과의 값들
func PP(u: BattleUnit) -> Dictionary:
	if u.winT > 0 and u.win != null and (u.pas == null or u.win.get("kind") == u._k):
		return u.win
	return u.pas if u.pas != null else {}


func ppn(u: BattleUnit, key: String, def: float) -> float:
	return JS.num(JS.orv(PP(u).get(key), def))


func dist(a, b) -> float:
	var dx: float = a.x - b.x
	var dy: float = a.y - b.y
	return sqrt(dx * dx + dy * dy)


func lowest_ratio(list: Array):
	return JS.pick(list, func(x, m): return x.hp / x.maxHp < m.hp / m.maxHp)


func sorted_by(list: Array, keyf: Callable) -> Array:
	return JS.jsort(list, func(a, b): return keyf.call(a) - keyf.call(b))


func _push(e: Dictionary) -> void:
	log.append(e)


func reviveU(src: BattleUnit, d: BattleUnit, pct: float) -> void:
	d.alive = true
	d.hp = d.maxHp * pct
	d.shield = 0.0
	d.burn = null
	d.burns = []
	d.stun = 0.0
	if rec:
		_push({"t": t, "kind": "heal", "from": src.uid, "to": d.uid, "amt": JS.jround(d.hp)})


func addShield(x: BattleUnit, amt: float) -> void:
	if not x.alive or amt <= 0:
		return
	if JS.truthy(x.lineCare):
		amt *= 1.0 + x.lineCare
	if x.side == "A" and JS.truthy(opts.get("curse")):
		amt *= 1.0 - float(opts.curse)
	x.shield += amt
	trig("shield", x)
	if rec:
		var e := {"t": t, "kind": "shield", "to": x.uid, "amt": JS.jround(amt)}
		if shSrc != null:
			e["from"] = shSrc.uid
		_push(e)
	if shSrc != null:
		shSrc.stats.shield += amt
	for l in holders(x.side, "shieldRally"):
		if l.rallyN < ppn(l, "max", 10):
			l.rallyN += 1
			l.stkAtk = l.stkAtk + l.pv


func trigFill(L: Array, kind: String) -> void:
	for x in L:
		if x.alive and x.trig != null and x.trig.get("kind") == kind:
			x.energy = minf(x.enMax, x.energy + x.enMax / JS.num(JS.orv(x.trig.get("n"), 1)))
			if JS.truthy(x.trig.get("now")) and x.energy >= x.enMax and not x.noUlt and not JS.truthy(opts.get("statsOnly")):
				x.energy = 0.0
				var pm1 := magic
				ultimate(x)
				magic = pm1


func gainEnergy(x: BattleUnit, n: float) -> void:
	if x.alive and not (x.trig != null and x.trig.get("kind") != "start"):
		x.energy = minf(x.enMax, x.energy + n * JS.num(JS.orv(x.enMul, 1)))


func lifestealHeal(u: BattleUnit, amt: float) -> void:
	if amt <= 0:
		return
	heal(u, u, amt)
	for d in holders(u.side, "lifestealEnergy"):
		gainEnergy(d, d.pv)


# ───────────────────────── 쓰러짐 ─────────────────────────
func die(dst: BattleUnit, src) -> void:
	var nunL := holders(dst.side, "endure").filter(func(x): return x.winT > 0 or not x.pUsed)
	if nunL.size() > 0:
		var nun: BattleUnit = nunL[0]
		if not (nun.winT > 0):
			nun.pUsed = true
		dst.hp = 1.0
		return
	if dst.endureOnce:
		dst.endureOnce = false
		dst.hp = 1.0
		return
	if on(dst, "rebirth") and not dst.pUsed:
		dst.pUsed = true
		dst.hp = dst.maxHp * minf(1.0, JS.num(JS.orv(PP(dst).get("hp"), dst.pv)))
		var rb := PP(dst)
		var rpv := dst.pv
		if JS.truthy(rb.get("blast")):
			for x in alive(foes(dst)):
				if dist(x, dst) <= JS.num(JS.orv(rb.get("r"), 90)):
					hurt(dst, x, float(rb.blast) if JS.truthy(rb.get("teamAtk")) else float(rb.blast) * rpv)
		if JS.truthy(rb.get("teamAtk")):
			for x in alive(team(dst.side)):
				x.stkAtk = x.stkAtk + rpv
		for x in alive(foes(dst)):
			if dist(x, dst) <= ppn(dst, "r", 90):
				addBurn(x, dst, "rebirth", JS.num(JS.orv(JS.g(EFX.get("fire"), "dur"), 4)))
		return
	var srL := holders(dst.side, "reviveAlly").filter(func(x): return x != dst and not x.pUsed)
	if srL.size() > 0 and not JS.truthy(dst.h.get("mob")):
		var sr: BattleUnit = srL[0]
		sr.pUsed = true
		dst.hp = dst.maxHp * sr.pv
		if rec:
			_push({"t": t, "kind": "heal", "from": sr.uid, "to": dst.uid, "amt": JS.jround(dst.hp)})
		return
	dst.hp = 0.0
	dst.alive = false
	if rec:
		_push({"t": t, "kind": "die", "uid": dst.uid})
	trigFill(alive(foes(dst)), "kill")
	trigFill(alive(team(dst.side)), "allyDeath")
	if src != null and magic and ultSrc == src and has(src, "ultKillEnergy"):
		gainEnergy(src, src.pv)
	if not JS.truthy(dst.h.get("mob")):
		for x in alive(team(dst.side)):
			var v = JP(x).get("allyDeathAtk")
			if JS.truthy(v):
				x.atk *= 1.0 + float(v)
	if not JS.truthy(dst.h.get("mob")) and dst.star <= 2:
		for sk in allSkills:
			if sk.def.get("kind") != "starStep" or sk.side != dst.side:
				continue
			var L := alive(team(dst.side)).filter(func(x): return x.line == dst.line)
			if L.is_empty():
				continue
			gainEnergy(JS.pick(L, func(x, m): return x.star > m.star), float(sk.def.amount) * sk.mul)
			sk.fired += 1
	if dst.markT > 0:
		for hh in holders("E" if dst.side == "A" else "A", "markKillEnergy"):
			gainEnergy(hh, float(hh.pas.v))
	if src != null and src.side != dst.side and src.pas != null and src.pas.get("kind") == "killAtkStack" and src.alive:
		src.kStk = minf(JS.num(JS.orv(src.pas.get("max"), 5)), src.kStk + 1)
	if src != null and src.side != dst.side:
		if JS.truthy(EN.get("onKill")):
			gainEnergy(src, float(EN.onKill))
		if has(src, "killRush"):
			src.timer = 0.0
		if has(src, "killEnergy"):
			gainEnergy(src, src.pv)
		if has(src, "killStealth"):
			src.stealth = src.pv
		if has(src, "killBurn"):
			src.nextBurn = true
	for n in holders("E" if dst.side == "A" else "A", "deathEnergy"):
		gainEnergy(n, n.pv)
	for n in holders(dst.side, "deathEnergy"):
		if JS.truthy(PP(n).get("ally")):
			gainEnergy(n, n.pv)
	for n in holders("A", "deathEnergy") + holders("E", "deathEnergy"):
		var nv: float = n.pv
		if JS.truthy(PP(n).get("team")):
			for x in alive(team(n.side)):
				if x != n:
					gainEnergy(x, nv)
	if src != null and src.side != dst.side and has(src, "killTeamAtk") and src.ktaN < ppn(src, "max", 5):
		src.ktaN += 1
		var kv: float = src.pv
		for x in alive(team(src.side)):
			x.stkAtk = x.stkAtk + kv
	if dst.burn != null:
		for f in holders("E" if dst.side == "A" else "A", "burnBlast"):
			for x in alive(team(dst.side)):
				if dist(x, dst) <= ppn(f, "r", 90):
					skillHurt(x, atkOf(f) * f.pv, f)
	if not JS.truthy(dst.h.get("mob")):
		for m in holders(dst.side, "martyr"):
			m.atk *= 1.0 + m.pv
			var add: float = m.maxHp * m.pv
			m.maxHp += add
			m.hp += add


func guardOf(dst: BattleUnit):
	var gl := holders(dst.side, "guardShare").filter(func(x): return x != dst)
	if gl.is_empty():
		return null
	var lo = lowest_ratio(alive(team(dst.side)))
	return gl[0] if lo == dst else null


func elemMul(a: BattleUnit, d: BattleUnit) -> float:
	var beats: Dictionary = data.elements.beats
	if beats.get(a.el) == d.el:
		return float(EL.adv)
	if beats.get(d.el) == a.el and not (a.el == "light" or a.el == "dark"):
		return float(EL.dis)
	return 1.0


func atkOf(u: BattleUnit) -> float:
	var a := u.atk
	var stA = null
	for x in alive(team(u.side)):
		if x.pas != null and x.pas.get("kind") == "stealthTeamAtk" and x.stealth > 0:
			stA = x
			break
	if stA != null:
		a *= 1.0 + stA.pv
	if JS.truthy(u.swampV):
		a *= 1.0 + u.swampV * (floor(t / u.swampE) if JS.truthy(u.swampE) else t)
	if JS.truthy(u.kStk):
		a *= 1.0 + float(u.pas.v) * u.kStk
	if u.pas != null and u.pas.get("kind") == "rage" and u.hp / u.maxHp < 0.5:
		a *= 1.0 + u.pv
	if u.buffT > 0:
		a *= 1.0 + u.buffAmt
	if JS.truthy(u.stkAtk):
		a *= 1.0 + u.stkAtk
	if u.drumT > 0:
		a *= 1.0 + u.drumA
	else:
		u.drumA = 0.0
	if u.pas != null and u.pas.get("kind") == "burnRally":
		var nb := 0
		for x in alive(foes(u)):
			if x.burn != null:
				nb += 1
		a *= 1.0 + u.pv * nb
	return a


func nearGoblin(u: BattleUnit, F = null):
	var L: Array = F if F != null else alive(foes(u))
	for x in L:
		if x.h.get("mob") == "goblin" and dist(u, x) <= u.reach * 1.2:
			return x
	return null


func _crowd_score(u: BattleUnit, x: BattleUnit, cpen: float, mates: Array) -> float:
	var n := 0
	if cpen != 0.0:
		for y in mates:
			if y.tgt == x and dist(y, x) <= y.reach + 8:
				n += 1
	return dist(u, x) + cpen * n


func F0hack(u: BattleUnit, list: Array):
	var CW: Dictionary = JS.orv(B.get("crowd"), {})
	var cpen := JS.num(CW.get("pen")) if u.range == "melee" else 0.0
	var mates := alive(team(u.side)).filter(func(y): return y != u and y.tgt != null)
	# JavaScript 원본은 cpen이 0이어도 mates를 세지만 결과는 같아요(0 × 개수)
	return JS.pick(list, func(x, m): return _crowd_score(u, x, cpen, mates) < _crowd_score(u, m, cpen, mates))


func pickTarget(u: BattleUnit, skip = null):
	var F0 := alive(foes(u)).filter(func(x): return x != skip)
	if F0.is_empty():
		return null
	var F := F0.filter(func(x): return not (x.stealth > 0))
	if F.is_empty():
		F = F0
	if skip == null:
		for x in F:
			if tauntsMe(x, u):
				return x
	var gob = nearGoblin(u, F)
	if gob != null:
		return gob
	var JT = JS.g(B.get("jobTarget"), u.h.get("job")) if JS.truthy(B.get("jobTarget")) else null
	if JT == "far":
		return JS.pick(F, func(x, m): return dist(u, x) > dist(u, m))
	if JT == "lowHp":
		return JS.pick(F, func(x, m): return x.hp + x.shield < m.hp + m.shield)
	if TG == "near":
		var CW: Dictionary = JS.orv(B.get("crowd"), {})
		var cpen := JS.num(CW.get("pen")) if u.range == "melee" else 0.0
		var mates := alive(team(u.side)).filter(func(y): return y != u and y.tgt != null) if cpen != 0.0 else []
		return JS.pick(F, func(x, m): return _crowd_score(u, x, cpen, mates) < _crowd_score(u, m, cpen, mates))
	if TG == "lowest":
		return lowest_ratio(F)
	if TG == "random":
		return F[int(floor(rand() * F.size()))]
	var front := F.filter(func(x): return x.front)
	var pool := front if front.size() > 0 else F
	if TG == "lane":
		var same := pool.filter(func(x): return (x.slot % 3 == u.slot % 3) if JS.truthy(AR.get("lines")) else (x.slot == u.slot or (u.slot >= 2 and x.slot == u.slot - 2)))
		if same.size() > 0:
			return same[0]
	return JS.pick(pool, func(x, m): return x.slot < m.slot)


# ───────────────────────── 피해 ─────────────────────────
func hurt(src: BattleUnit, dst: BattleUnit, mul: float) -> float:
	var quiet := noFeed
	noFeed = false
	if not dst.alive or dst.stone > 0:
		return 0.0
	var basic := not magic and not burning
	if basic and src.blind > 0 and rand() < src.blindAmt:
		return 0.0
	var crit := false
	if not burning:
		var cc := src.crit + (src.pv if src.pas != null and src.pas.get("kind") == "crit" else 0.0)
		if dst.burn != null and has(src, "burnCrit"):
			cc += src.pv
		crit = rand() < cc
	if basic and has(src, "dmgStack"):
		mul *= 1.0 + src.pv * src.dStk
		src.dStk = minf(ppn(src, "max", 5), src.dStk + 1)
	if basic and JS.truthy(src.nextHitMul):
		mul *= src.nextHitMul
		src.nextHitMul = 0.0
	if src.forceCrit and not burning:
		src.forceCrit = false
		crit = true
	if crit:
		mul *= JS.num(JS.orv(JS.g(data.get("crit"), "mul"), 2))
	if basic and has(src, "firstStrike") and not src.pUsed:
		src.pUsed = true
		mul *= src.pv
		dst.stun = maxf(dst.stun, ppn(src, "stun", 0.5))
	if basic and src.charged and has(src, "chargeHit"):
		src.charged = false
		mul *= src.pv
	if has(src, "vsSlow") and (dst.slow > 0 or dst.chill > 0):
		mul *= 1.0 + src.pv
	if has(src, "vsBurn") and dst.burn != null:
		mul *= 1.0 + src.pv
	var vha = src if has(src, "vsHighAtk") else JS.idx(holders(src.side, "teamVsHighAtk"), 0)
	if vha != null:
		var ad := atkOf(dst)
		var all_ok := true
		for x in alive(foes(src)):
			if not (atkOf(x) <= ad):
				all_ok = false
				break
		if all_ok:
			mul *= 1.0 + vha.pv
	if has(src, "executeScale"):
		mul *= 1.0 + src.pv * (1.0 - dst.hp / dst.maxHp)
	if has(src, "vsBack") and not dst.front:
		mul *= 1.0 + src.pv
	if has(src, "atkChill") and (dst.slow > 0 or dst.chill > 0):
		mul *= 1.0 + src.pv
	if basic and src.hid and (has(src, "stealthCrit") or has(src, "ambush")):
		src.hid = false
		crit = true
		if has(src, "stealthCrit"):
			mul *= 1.0 + src.pv
	if has(src, "execute") and dst.hp / dst.maxHp < ppn(src, "below", 0.3):
		mul *= 1.0 + src.pv
	if has(src, "farShot"):
		mul *= 1.0 + src.pv * minf(1.0, dist(src, dst) / 210.0)
	if not burning and src.pact and has(src, "bloodPact"):
		src.pact = false
		mul *= 1.0 + src.pv
	if magic and ultSrc == src and JS.truthy(src.ultStk):
		mul *= 1.0 + src.pv * src.ultStk
	if magic and ultSrc == src and has(src, "ultAmp"):
		mul *= 1.0 + src.pv
	if magic and ultSrc == src and has(src, "ultExecute"):
		mul *= 1.0 + src.pv * (1.0 - dst.hp / dst.maxHp)
	if JS.truthy(B.get("enrage")) and t > float(B.enrage.at):
		mul *= 1.0 + float(B.enrage.perSec) * (t - float(B.enrage.at))
	var dfE := dst.def * ((1.0 + dst.defAmt) if dst.defT > 0 else 1.0)
	var basev := src.maxHp if (magic and ultSrc == src and ultHpB) else atkOf(src)
	var dmg := basev * mul * (1.0 - dfE / (dfE + float(B.defK))) * elemMul(src, dst)
	if dst.markT > 0:
		dmg *= 1.0 + dst.markV
	if dst.root > 0 and JS.truthy(dst.rootV):
		dmg *= 1.0 + dst.rootV
	if JS.truthy(dst.lineDR):
		dmg *= 1.0 - minf(0.8, dst.lineDR)
	if dst.coralT > 0:
		dmg *= 1.0 - dst.coralDR
	if dst.shield > 0:
		var sgL := holders(dst.side, "shieldGuard")
		if sgL.size() > 0:
			dmg *= 1.0 - minf(0.8, sgL[0].pv)
	if dst.taunt > 0 and has(dst, "tauntDR"):
		dmg *= 1.0 - minf(0.8, dst.pv)
	if dst.shield > 0 and has(dst, "shieldedDR"):
		dmg *= 1.0 - minf(0.8, dst.pv)
	var tdrL := holders(dst.side, "teamDR")
	if tdrL.size() > 0:
		dmg *= 1.0 - minf(0.8, tdrL[0].pv)
	var gd = guardOf(dst)
	if gd != null:
		var share: float = dmg * gd.pv
		dmg -= share
		var ga := minf(gd.shield, share)
		gd.shield -= ga
		gd.hp -= share - ga
		gd.stats.taken += share
		if gd.hp <= 0:
			die(gd, src)
	var hadSh := dst.shield > 0
	var absorbed := minf(dst.shield, dmg)
	dst.shield -= absorbed
	dmg -= absorbed
	dst.hp -= dmg
	if dst.hp > 0:
		for x in alive(foes(dst)):
			if x.trig != null and x.trig.get("kind") == "lowHp" and dst.hp < dst.maxHp * JS.num(JS.orv(x.trig.get("v"), 0.3)):
				if dst.lowBy == null:
					dst.lowBy = {}
				if not dst.lowBy.get(x.uid, false):
					dst.lowBy[x.uid] = true
					x.energy = x.enMax
					x.lowTgt = dst
	src.stats.dealt += dmg + absorbed
	dst.stats.taken += dmg + absorbed
	if quiet:
		pass
	elif dst.trig != null:
		if dst.trig.get("kind") == "struck" and basic:
			dst.energy = minf(dst.enMax, dst.energy + dst.enMax / float(dst.trig.n))
	elif JS.truthy(JP(dst).get("hitFlat")):
		if not burning and dmg + absorbed > 0:
			dst.energy = minf(dst.enMax, dst.energy + float(JP(dst).hitFlat) * JS.num(JS.orv(dst.enMul, 1)))
	elif JS.truthy(EN.get("onHitScale")):
		dst.energy = minf(dst.enMax, dst.energy + (dmg / dst.maxHp) * float(EN.onHitScale) * JS.num(JS.orv(JP(dst).get("hitEnergy"), 1)) * JS.num(JS.orv(dst.enMul, 1)))
	if rec:
		var e := {"t": t, "kind": "hit", "from": src.uid, "to": dst.uid, "amt": JS.jround(dmg + absorbed)}
		if crit:
			e["crit"] = true
		if magic:
			e["mag"] = true
		if burning:
			e["burn"] = true
		_push(e)
	if dst.linkT > 0 and dst.linkTo != null and dst.linkTo.alive and dst.linkTo.linkT > 0 and not inLink and dmg + absorbed > 0:
		inLink = true
		var lk: BattleUnit = dst.linkTo
		var la := (dmg + absorbed) * dst.linkV
		var lsrc: BattleUnit = dst.linkSrc if dst.linkSrc != null else src
		lk.hp -= la
		lsrc.stats.dealt += la
		lk.stats.taken += la
		if rec:
			_push({"t": t, "kind": "skillHit", "to": lk.uid, "amt": JS.jround(la), "link": true})
		if lk.hp <= 0:
			die(lk, lsrc)
		for lx in JS.orv(dst.linkX, []):
			if lx.alive and lx.linkT > 0:
				lx.hp -= la
				lsrc.stats.dealt += la
				lx.stats.taken += la
				if rec:
					_push({"t": t, "kind": "skillHit", "to": lx.uid, "amt": JS.jround(la), "link": true})
				if lx.hp <= 0:
					die(lx, lsrc)
		inLink = false
	if dst.hp <= 0:
		die(dst, src)
	if hadSh and dst.shield <= 0:
		for h in holders(dst.side, "shieldBreakHeal"):
			heal(h, dst, dst.maxHp * h.pv)
	if hadSh and dst.shield <= 0 and has(dst, "shieldBreakStun"):
		for x in alive(foes(dst)):
			if dist(x, dst) <= ppn(dst, "r", 90):
				x.stun = maxf(x.stun, dst.pv)
	# 때린 쪽 특성
	if src.alive and dmg > 0:
		var ls := 0.0
		if on(src, "lifesteal"):
			ls += dmg * src.pv
		for d in holders(src.side, "teamLifesteal"):
			ls += dmg * d.pv
		if has(src, "lowLifesteal"):
			ls += dmg * src.pv * (1.0 if src.hp / src.maxHp < ppn(src, "below", 0.3) else JS.num(JS.orv(PP(src).get("always"), 0)))
		if magic and ultSrc == src and has(src, "ultDrain"):
			ls += dmg * src.pv
		if ls != 0.0:
			lifestealHeal(src, ls)
	if magic and ultSrc == src and not burning and dst.alive:
		if has(src, "ultStun"):
			dst.stun = maxf(dst.stun, src.pv)
		if has(src, "ultMark"):
			dst.markT = maxf(dst.markT, ppn(src, "dur", 4))
			dst.markV = maxf(dst.markV, src.pv)
		if has(src, "ultHitHaste"):
			src.uhN += 1
		if has(src, "ultSlow"):
			addChill(dst, ppn(src, "dur", 2), src)
	if magic and ultSrc == src and not burning:
		if has(src, "ultBurnAmp"):
			dst.burnAmp = ppn(src, "dur", 4)
			dst.burnAmpV = src.pv
		if has(src, "ultBlind"):
			dst.blind = ppn(src, "dur", 2)
			dst.blindAmt = src.pv
	if crit and basic and has(src, "critFollow") and not src.inFollow and dst.alive:
		src.inFollow = true
		hurt(src, dst, src.pv)
		src.inFollow = false
	# 맞은 쪽 특성
	if dmg + absorbed > 0 and dst.alive:
		if has(dst, "hitHeal"):
			heal(dst, dst, dst.maxHp * dst.pv)
		if has(dst, "hitSlow") and src.alive:
			addChill(src, ppn(dst, "dur", 1), dst)
		if has(dst, "tauntDrain") and dst.taunt > 0 and src.alive:
			var st := minf(src.energy, dst.pv)
			src.energy -= st
			gainEnergy(dst, st)
		if has(dst, "hitShield"):
			dst.hitC += 1
			if fmod(float(dst.hitC), ppn(dst, "n", 10)) == 0.0:
				var hsv := dst.pv
				for x in (alive(team(dst.side)) if JS.truthy(PP(dst).get("team")) else [dst]):
					addShield(x, x.maxHp * hsv)
		if has(dst, "hitHealAlly"):
			var hhv := dst.pv
			var lo2: BattleUnit = lowest_ratio(alive(team(dst.side)))
			heal(dst, lo2, lo2.maxHp * hhv)
		if has(dst, "hitNova"):
			dst.hitC += 1
			if fmod(float(dst.hitC), ppn(dst, "n", 8)) == 0.0:
				var pm := magic
				magic = true
				for x in alive(foes(dst)):
					if dist(x, dst) <= ppn(dst, "r", 90):
						hurt(dst, x, dst.pv)
				magic = pm
		if has(dst, "petrify") and not (dst.petCd > 0) and not dst.pUsed and dst.hp / dst.maxHp < 0.5:
			if JS.truthy(PP(dst).get("cd")):
				dst.petCd = float(PP(dst).cd)
			else:
				dst.pUsed = true
			dst.stone = ppn(dst, "dur", 3)
			dst.stoneHeal = dst.pv0
			if JS.truthy(PP(dst).get("taunt")):
				tauntOn(dst, dst.stone)
	if JS.truthy(dst.lineTh) and src.alive and dmg + absorbed > 0:
		var rl := (dmg + absorbed) * dst.lineTh
		src.hp -= rl
		dst.stats.dealt += rl
		src.stats.taken += rl
		if rec:
			_push({"t": t, "kind": "skillHit", "to": src.uid, "amt": JS.jround(rl), "thorns": true})
		if src.hp <= 0:
			die(src, dst)
	if dst.coralT > 0 and src.alive and dmg + absorbed > 0 and not burning:
		var cr2 := (dmg + absorbed) * dst.coralTh
		src.hp -= cr2
		dst.stats.dealt += cr2
		src.stats.taken += cr2
		if rec:
			_push({"t": t, "kind": "skillHit", "to": src.uid, "amt": JS.jround(cr2), "thorns": true})
		if src.hp <= 0:
			die(src, dst)
	if src.alive and on(dst, "thorns") and (src.range == "melee" or JS.truthy(PP(dst).get("all"))) and src.alive and dmg + absorbed > 0:
		var rf := (dmg + absorbed) * dst.pv
		src.hp -= rf
		dst.stats.dealt += rf
		src.stats.taken += rf
		if rec:
			_push({"t": t, "kind": "skillHit", "to": src.uid, "amt": JS.jround(rf), "thorns": true})
		if src.hp <= 0:
			die(src, dst)
	if ultSrc == src and JS.truthy(ultEl) and not burning:
		ultHit = true
		elemHit(src, dst, dmg, ultEl)
	if ultSrc == src and src.relBurn != null and not burning:
		relHit = true
		addBurn(dst, src, "rb", 1.0 / JS.num(JS.orv(JS.g(EFX.get("fire"), "decay"), 0.1)), false, src.relBurn.mul)
	return dmg


func extraHit(u: BattleUnit, x: BattleUnit) -> void:
	noFeed = true
	hurt(u, x, u.pv)


func heal(src: BattleUnit, dst: BattleUnit, amt: float) -> void:
	if not dst.alive:
		return
	if dst.linkT > 0 and dst.linkNoHeal:
		return
	if JS.truthy(dst.lineCare):
		amt *= 1.0 + dst.lineCare
	if HD_pick == "on":
		amt *= maxf(float(HD_o.minMul), 1.0 - (t / float(B.timeLimit)) * (1.0 - float(HD_o.minMul)))
	if dst.side == "A" and JS.truthy(opts.get("curse")):
		amt *= 1.0 - float(opts.curse)
	var real := minf(amt, dst.maxHp - dst.hp)
	dst.hp += real
	src.stats.healed += real
	if real > 0 and src.side == dst.side:
		trig("shield", dst)
	if has(src, "overhealShield") and amt > real:
		addShield(dst, (amt - real) * src.pv)
	if has(src, "healHaste") and real > 0 and not (dst.haste > 0 and dst.hasteAmt > src.pv):
		dst.haste = ppn(src, "dur", 2)
		dst.hasteAmt = src.pv
	if rec:
		_push({"t": t, "kind": "heal", "from": src.uid, "to": dst.uid, "amt": JS.jround(real)})


# ───────────────────────── 궁극기 ─────────────────────────
func ultimate(u: BattleUnit, ult0 = null, k0 = null, el = null, kr0 = null) -> void:
	var ps = ultSrc
	var pe = ultEl
	var ph := ultHit
	var pr := relHit
	var pb := ultHpB
	relHit = false
	ultSrc = u
	var UU = ult0 if JS.truthy(ult0) else JS.orv(u.h.get("ult"), {})
	ultHpB = UU.get("base") == "hp"
	if B.get("elemOnUlt") == false or JS.truthy(UU.get("noElem")):
		ultEl = null
	else:
		ultEl = JS.orv(el, u.el)
	ultHit = false
	ultimate0(u, ult0, k0, kr0)
	if JS.truthy(ultEl) and not ultHit and u.alive:
		var e0 = ultEl
		if e0 == "forest" or e0 == "light":
			elemHit(u, null, atkOf(u), e0)
		else:
			var nt = pickTarget(u)
			if nt != null:
				elemHit(u, nt, atkOf(u), e0)
	if not relHit and u.alive and u.relBurn != null:
		var rbT = pickTarget(u)
		if rbT != null:
			addBurn(rbT, u, "rb", u.relBurn.dur, false, u.relBurn.mul)
	ultSrc = ps
	ultEl = pe
	ultHit = ph
	relHit = pr
	ultHpB = pb


func tauntOn(u: BattleUnit, dur, r = null) -> Array:
	var n := 0
	if JS.truthy(B.get("tauntN")):
		n = int(JS.num(JS.idx(B.tauntN, u.grade - 1)))
	u.taunt = maxf(u.taunt, JS.num(dur))
	r = JS.orv(r, B.get("tauntR"))
	var near := alive(foes(u)).filter(func(x): return not JS.truthy(r) or dist(x, u) <= float(r))
	JS.jsort(near, func(a, b): return dist(a, u) - dist(b, u))
	var tset: Array = near.slice(0, n) if n != 0 else near
	var got := tset.filter(func(x): return not JS.truthy(x.h.get("mob")))
	if JS.truthy(B.get("tauntInstant")):
		for x in got:
			x.tgt = u
			x.stuckT = 0.0
			x.lastD = null
			x.tbT = 0.0
		u.set_meta("tauntSet", [])
	else:
		u.set_meta("tauntSet", tset)
	return got


func tauntHold(x) -> bool:
	return not JS.truthy(B.get("tauntInstant")) and x.taunt > 0


func tauntsMe(x: BattleUnit, u: BattleUnit) -> bool:
	if JS.truthy(B.get("tauntInstant")) or not (x.taunt > 0):
		return false
	var ts = x.get_meta("tauntSet", null)
	return ts == null or ts.has(u)


func _kmul(U: Dictionary, key: String, k: float) -> void:
	if JS.truthy(U.get(key)):
		U[key] = float(U[key]) * k


func ultimate0(u: BattleUnit, ult0, k0, kr0) -> void:
	magic = true
	var U0: Dictionary = ult0 if JS.truthy(ult0) else u.h.ult
	var k := JS.num(JS.orv(JS.orv(k0, u.uk), 1))
	var kr := JS.num(JS.orv(JS.orv(JS.orv(kr0, k0), u.ukLv), 1))
	var U: Dictionary = U0.duplicate(false)
	for key in ["mul", "shieldPct", "tick", "blast", "thorns", "hitMul", "nearMul", "tauntMul", "healPct", "defPct", "aoeMul", "follow"]:
		_kmul(U, key, k)
	if JS.truthy(U.get("amount")):
		U["amount"] = float(U.amount) * (k if U.get("kind") == "seeds" else kr)
	if JS.truthy(U.get("dr")):
		U["dr"] = minf(0.8, float(U.dr) * kr)
	if JS.truthy(U.get("share")):
		U["share"] = minf(1.0, float(U.share) * kr)
	var F := alive(foes(u))
	var T := alive(team(u.side))
	if JS.truthy(U.get("targets")):
		JS.jsort(F, func(a, b): return dist(u, a) - dist(u, b))
		F = F.slice(0, int(U.targets))
	u.stats.ults += 1
	var cnt0: bool = not (u.trig != null and u.trig.get("kind") in ["enemyUlt", "allyUlt", "hitBurn"])
	if cnt0:
		trigFill(alive(foes(u)), "enemyUlt")
	if cnt0:
		trigFill(alive(team(u.side)).filter(func(x): return x != u), "allyUlt")
	if JS.truthy(JP(u).get("ultEnergy")) and u.trig == null:
		for x in T:
			if x != u:
				gainEnergy(x, float(JP(u).ultEnergy))
	if JS.truthy(U0.get("win")):
		u.win = U0.win
		u.winT = JS.num(JS.orv(U0.win.get("t"), 0.5))
		u.pv = JS.num(U0.win.get("v")) * kr
		u.pvWin = true
		if JS.truthy(U0.win.get("every")):
			u.evT = 0.0
		if U0.win.get("kind") == "comboN":
			u.atkC2 = 0
		if U0.win.get("kind") == "hasteStack":
			u.dStk = 0.0
	if rec:
		_push({"t": t, "kind": "ult", "uid": u.uid, "ult": U.get("kind")})
	match U.get("kind"):
		"taunt":
			var tGot := tauntOn(u, U.get("dur"), U.get("r"))
			if JS.truthy(U.get("tauntMul")):
				for x in tGot:
					hurt(u, x, float(U.tauntMul))
			if JS.truthy(U.get("shieldPct")):
				addShield(u, u.maxHp * float(U.shieldPct))
			if JS.truthy(U.get("nearMul")):
				for x in F:
					if dist(x, u) <= JS.num(JS.orv(U.get("nearR"), 100)):
						hurt(u, x, float(U.nearMul))
		"teamShield":
			var L: Array = T
			if JS.truthy(U.get("n")):
				L = JS.jsort(T.duplicate(), func(a, b): return dist(a, u) - dist(b, u)).slice(0, int(U.n))
			for x in L:
				addShield(x, x.maxHp * float(U.shieldPct) if JS.truthy(U.get("shieldPct")) else (u.maxHp if U.get("base") == "hp" else atkOf(u)) * float(U.mul))
			if JS.truthy(U.get("rally")):
				u.stkAtk = u.stkAtk + float(U.rally) * T.size()
		"strike":
			var tg = pickTarget(u)
			if tg != null:
				if JS.truthy(U.get("crit")):
					u.forceCrit = true
				hurt(u, tg, float(U.mul))
				var hi := 1
				while hi < JS.num(JS.orv(U.get("hits"), 1)) and tg.alive:
					hurt(u, tg, float(U.mul))
					hi += 1
				if JS.truthy(U.get("follow")) and tg.alive:
					hurt(u, tg, float(U.follow))
				if JS.truthy(U.get("burn")) and tg.alive:
					addBurn(tg, u, "ult", float(U.burn))
				if JS.num(U.get("tgN")) > 1:
					var others := alive(foes(u)).filter(func(x): return x != tg)
					JS.jsort(others, func(a, b): return dist(a, tg) - dist(b, tg))
					for x in others.slice(0, int(U.tgN) - 1):
						if JS.truthy(U.get("crit")):
							u.forceCrit = true
						hurt(u, x, float(U.mul))
						if JS.truthy(U.get("burn")) and x.alive:
							addBurn(x, u, "ult", float(U.burn))
				if JS.truthy(U.get("root")) and tg.alive:
					tg.root = float(U.root)
					if has(u, "rootVuln"):
						tg.rootV = u.pv
					if has(u, "ultRootNear"):
						for x in alive(foes(u)):
							if x != tg and dist(x, tg) <= ppn(u, "r", 80):
								x.root = maxf(x.root, u.pv)
				if JS.truthy(U.get("disarm")) and tg.alive:
					tg.disarm = maxf(tg.disarm, float(U.disarm))
					if has(u, "ultDisarmNear"):
						for x in alive(foes(u)):
							if x != tg and dist(x, tg) <= ppn(u, "r", 80):
								x.disarm = maxf(x.disarm, u.pv)
			if JS.truthy(U.get("boost")) or JS.truthy(U.get("boostBurn")):
				u.boostN = JS.num(JS.orv(U.get("boostN"), 3))
				u.boostV = JS.num(U.get("boost"))
				u.boostBurn = JS.num(U.get("boostBurn"))
		"multi":
			var mm := float(U.mul)
			if JS.truthy(U.get("useStk")):
				u.useC += 1
				mm *= 1.0 + float(U.useStk) * minf(JS.num(JS.orv(U.get("useMax"), 5)), u.useC - 1)
			if U.get("scale") == "missing":
				mm *= 1.0 + (JS.num(JS.orv(U.get("scaleMax"), 2)) - 1.0) * (1.0 - u.hp / u.maxHp)
			if U.get("scale") == "low" and u.hp / u.maxHp < 0.3:
				mm *= 2.0
			for i in int(U.hits):
				var tg2 = pickTarget(u)
				if tg2 != null:
					var bm := 1.0
					if JS.truthy(U.get("biteStk")):
						u.biteC += 1
						bm = 1.0 + float(U.biteStk) * minf(JS.num(JS.orv(U.get("biteMax"), 20)), u.biteC - 1)
					hurt(u, tg2, mm * bm)
					if JS.truthy(U.get("biteSpd")):
						u.biteC += 1
						if u.biteC <= JS.num(JS.orv(U.get("biteMax"), 20)):
							u.stkSpd = u.stkSpd + float(U.biteSpd) * k
					if JS.truthy(U.get("chill")) and tg2.alive:
						addChill(tg2, float(U.chill), u)
					if has(u, "ultCleave"):
						var cl := alive(foes(u)).filter(func(x): return x != tg2 and dist(x, tg2) <= ppn(u, "r", 90))
						for x in cl:
							noFeed = true
							hurt(u, x, mm * u.pv)
		"zigzag":
			var Z := JS.jsort(F.duplicate(), func(_a, _b): return rand() - 0.5)
			for x in Z.slice(0, int(U.hits)):
				hurt(u, x, float(U.mul))
		"blink":
			var bx0 := u.x
			var by0 := u.y
			var bf0 := u.face
			var bHit := []
			var bc := 0
			while bc < JS.num(JS.orv(U.get("chain"), 1)):
				var BF := alive(foes(u)).filter(func(x): return not bHit.has(x))
				if BF.is_empty():
					break
				var bt0: BattleUnit
				if bc == 0 and JS.truthy(U.get("toLow")) and u.lowTgt != null and u.lowTgt.alive:
					bt0 = u.lowTgt
				else:
					bt0 = lowest_ratio(BF)
				bHit.append(bt0)
				u.x = bt0.x + u.face * 30.0
				u.y = bt0.y
				u.face = -u.face
				var bh := 0
				while bh < JS.num(JS.orv(U.get("hits"), 1)) and bt0.alive:
					var m1 := u.pv if (bc > 0 and has(u, "chainFree")) else 1.0
					var m2 := (1.0 + float(U.bonus)) if (JS.truthy(U.get("bonus")) and bt0.burn != null) else 1.0
					hurt(u, bt0, float(U.mul) * m1 * m2)
					bh += 1
				if bt0.alive and not has(u, "chainFree"):
					break
				bc += 1
			if JS.truthy(U.get("back")):
				u.x = bx0
				u.y = by0
				u.face = bf0
		"mark":
			var ML := JS.jsort(F.duplicate(), func(a, b): return atkOf(b) - atkOf(a))
			for mk in ML.slice(0, int(JS.num(JS.orv(U.get("n"), 1)))):
				hurt(u, mk, float(U.mul))
				if mk.alive:
					if JS.truthy(U.get("amount")):
						mk.markT = float(U.dur)
						mk.markV = float(U.amount)
					if JS.truthy(U.get("chill")):
						addChill(mk, float(U.chill), u)
		"barrage":
			if u.brgL == null:
				u.brgL = []
			u.brgL.append({"left": int(U.hits), "every": JS.num(JS.orv(U.get("every"), 0.4)), "t": 0.0, "mul": float(U.mul), "el": ultEl})
		"shieldOne":
			var others2 := T.filter(func(x): return x != u)
			JS.jsort(others2, func(a, b): return dist(a, u) - dist(b, u))
			var na: BattleUnit = others2[0] if others2.size() > 0 else u
			addShield(na, na.maxHp * float(U.shieldPct))
		"selfShield":
			addShield(u, u.maxHp * float(U.shieldPct))
		"selfHeal":
			heal(u, u, u.maxHp * float(U.healPct))
		"defUp":
			u.defT = JS.num(U.get("dur"))
			u.defAmt = JS.num(U.get("defPct"))
		"teamDefUp":
			for x in T:
				x.defT = JS.num(U.get("dur"))
				x.defAmt = JS.num(U.get("defPct"))
		"healPctAll":
			for x in T:
				heal(u, x, x.maxHp * float(U.healPct))
		"revive1":
			var dl := team(u.side).filter(func(x): return not x.alive and not x.escaped and not JS.truthy(x.h.get("mob")))
			if dl.size() > 0:
				reviveU(u, dl[0], float(U.pct))
			else:
				for x in T:
					addShield(x, atkOf(u) * JS.num(JS.orv(U.get("mul"), 1)))
		"reviveAll":
			var ds := team(u.side).filter(func(x): return not x.alive and not x.escaped and not JS.truthy(x.h.get("mob")))
			if ds.size() > 0:
				for x in ds:
					reviveU(u, x, float(U.pct))
			else:
				for x in T:
					heal(u, x, atkOf(u) * JS.num(JS.orv(U.get("mul"), 1.5)))
		"stone":
			u.stone = JS.num(U.get("dur"))
			tauntOn(u, U.get("dur"))
			u.stoneHeal = JS.num(U.get("heal")) * k
		"chillEnergy":
			var nC := 0
			for x in F:
				if x.alive and x.chill > 0:
					nC += 1
			for x in T:
				if x != u and x.alive:
					gainEnergy(x, float(U.per) * nC)
		"tide":
			for x in T:
				x.tideT = JS.num(U.get("dur"))
				x.tideV = JS.num(U.get("amount"))
		"rallyAtk":
			for x in ([u] if JS.truthy(U.get("self")) else T):
				var cn := "keepN" if JS.truthy(U.get("keep")) else "rlyN"
				if JS.num(x.get(cn)) < JS.num(JS.orv(U.get("max"), 5)):
					x.set(cn, JS.num(x.get(cn)) + 1)
					if JS.truthy(U.get("atkUp")):
						x.stkAtk = x.stkAtk + float(U.atkUp) * k
					if JS.truthy(U.get("keep")) and JS.truthy(U.get("atkUp")):
						x.keepAtk = x.keepAtk + float(U.atkUp) * k
					if JS.truthy(U.get("spdUp")):
						x.stkSpd = x.stkSpd + float(U.spdUp) * k
		"buff":
			pass
		"selfHaste":
			u.haste = JS.num(U.get("dur"))
			u.hasteAmt = JS.num(U.get("amount"))
		"chillAll":
			for x in F:
				addChill(x, JS.num(U.get("dur")), u)
		"nova":
			for x in F:
				if dist(x, u) <= JS.num(JS.orv(U.get("r"), 100)):
					hurt(u, x, float(U.mul))
					if JS.truthy(U.get("stun")):
						x.stun = maxf(x.stun, float(U.stun))
					if JS.truthy(U.get("burn")) and x.alive:
						addBurn(x, u, "ult", float(U.burn))
					if JS.truthy(U.get("chill")) and x.alive:
						addChill(x, float(U.chill), u)
		"dash":
			if F.size() > 0:
				var CPl := F.filter(func(x): return x.chill > 0) if JS.truthy(U.get("bonus")) else []
				var far: BattleUnit = JS.pick(CPl if CPl.size() > 0 else F, func(x, m): return dist(u, x) > dist(u, m))
				var farC := far.chill > 0
				var dx0 := u.x
				var dy0 := u.y
				var dfar := dist(u, far)
				u.x = far.x - u.face * 40.0
				u.y = far.y
				if rec:
					_push({"t": t, "kind": "dash", "uid": u.uid, "to": far.uid, "fx": dx0, "fy": dy0})
				var dm := float(U.mul) * ((1.0 + float(U.bonus)) if (farC and JS.truthy(U.get("bonus"))) else 1.0)
				dm *= (1.0 + u.pv * minf(1.0, dfar / 210.0)) if has(u, "dashFar") else 1.0
				hurt(u, far, dm)
				if JS.truthy(U.get("stun")) and far.alive:
					far.stun = maxf(far.stun, float(U.stun))
				if JS.num(U.get("tgN")) > 1:
					var nb := F.filter(func(x): return x != far and x.alive)
					JS.jsort(nb, func(a, b): return dist(a, far) - dist(b, far))
					for x in nb.slice(0, int(U.tgN) - 1):
						hurt(u, x, float(U.mul))
						if JS.truthy(U.get("stun")) and x.alive:
							x.stun = maxf(x.stun, float(U.stun))
		"bombard":
			if F.size() > 0:
				var rr := JS.num(JS.orv(U.get("r"), 90))
				var ctr = JS.pick(F, func(x, m): return _count_near(F, x, rr) > _count_near(F, m, rr))
				var bN := _count_near(F, ctr, rr)
				for x in F:
					if dist(x, ctr) <= rr:
						hurt(u, x, float(U.mul) * ((1.0 + u.pv * bN) if has(u, "bombCount") else 1.0))
						if JS.truthy(U.get("burn")) and x.alive:
							addBurn(x, u, "ult", float(U.burn))
		"pierce":
			for pk in int(JS.num(JS.orv(U.get("hits"), 1))):
				var pt = pickTarget(u)
				if pt != null:
					for x in alive(foes(u)):
						if x == pt or absf(x.y - pt.y) < 35:
							hurt(u, x, float(U.mul) * ((1.0 + float(U.bonus)) if (JS.truthy(U.get("bonus")) and x.chill > 0) else 1.0))
							if JS.truthy(U.get("stun")) and x.alive:
								x.stun = maxf(x.stun, float(U.stun))
		"backstab":
			if JS.truthy(U.get("crit")):
				u.forceCrit = true
			if JS.truthy(U.get("deadBonus")):
				var nd := 0
				for x in team(u.side):
					if not x.alive and not x.escaped:
						nd += 1
				U["mul"] = float(U.mul) * (1.0 + float(U.deadBonus) * nd)
			var back: Array
			if TG == "near":
				back = JS.jsort(F.duplicate(), func(a, b): return dist(u, b) - dist(u, a)).slice(0, maxi(1, F.size() - 2))
			else:
				back = F.filter(func(x): return not x.front)
			var pool: Array = back if back.size() > 0 else F
			if pool.size() > 0:
				var bsT: BattleUnit = JS.pick(pool, func(x, m): return x.hp < m.hp)
				hurt(u, bsT, float(U.mul))
				var bx := 0
				while bx < JS.num(U.get("next")) and not bsT.alive:
					var BL := alive(foes(u))
					if BL.is_empty():
						break
					bsT = JS.pick(BL, func(x, m): return x.hp < m.hp)
					if JS.truthy(U.get("crit")):
						u.forceCrit = true
					hurt(u, bsT, float(U.mul))
					bx += 1
			if JS.truthy(U.get("stealth")):
				u.stealth = float(U.stealth)
		"snipe":
			if F.size() > 0:
				var sn: BattleUnit = _snipe_pick(u, F, JS.truthy(U.get("far")))
				hurt(u, sn, float(U.mul))
				if JS.truthy(U.get("burn")) and sn.alive:
					addBurn(sn, u, "ult", float(U.burn))
				var sx := 0
				while sx < JS.num(U.get("next")) and not sn.alive:
					var SF := alive(foes(u))
					if SF.is_empty():
						break
					sn = _snipe_pick(u, SF, JS.truthy(U.get("far")))
					hurt(u, sn, float(U.mul))
					if JS.truthy(U.get("burn")) and sn.alive:
						addBurn(sn, u, "ult", float(U.burn))
					sx += 1
		"aoe":
			for x in F:
				hurt(u, x, float(U.mul))
				if JS.truthy(U.get("slow")):
					addChill(x, JS.num(U.get("slowDur")), u)
				if JS.truthy(U.get("burnMore")) and x.alive and x.burn != null:
					addBurn(x, u, "ult", float(U.burnMore))
				if JS.truthy(U.get("burnMul")) and x.alive and x.burn != null:
					x.burn.v = float(x.burn.v) * float(U.burnMul)
		"chain":
			for j in int(U.hits):
				var L2 := alive(foes(u))
				if L2.size() > 0:
					var cT: BattleUnit = L2[int(floor(rand() * L2.size()))]
					hurt(u, cT, float(U.mul))
					if JS.truthy(U.get("burn")) and cT.alive:
						addBurn(cT, u, "ult", float(U.burn))
		"healAll":
			var HL: Array = T
			if JS.truthy(U.get("n")):
				HL = JS.jsort(T.duplicate(), func(a, b): return a.hp / a.maxHp - b.hp / b.maxHp).slice(0, int(U.n))
			for x in HL:
				heal(u, x, (u.maxHp if U.get("base") == "hp" else atkOf(u)) * float(U.mul))
		"haste":
			for x in T:
				x.haste = JS.num(U.get("dur"))
				x.hasteAmt = JS.num(U.get("amount"))
		"coral":
			for x in T:
				x.coralT = JS.num(U.get("dur"))
				x.coralDR = JS.num(U.get("dr"))
				x.coralTh = JS.num(U.get("thorns"))
				if JS.truthy(U.get("shieldPct")):
					addShield(x, x.maxHp * float(U.shieldPct))
		"seeds":
			var SL := JS.jsort(T.duplicate(), func(a, b): return a.hp / a.maxHp - b.hp / b.maxHp)
			for x in SL.slice(0, int(JS.num(JS.orv(U.get("n"), 3)))):
				x.seed = {"t": JS.num(U.get("dur")), "heal": JS.num(U.get("amount")), "src": u, "noEarly": JS.truthy(U.get("noEarly")), "hpB": U.get("base") == "hp"}
		"link":
			var la0 = pickTarget(u)
			if la0 != null:
				hurt(u, la0, float(U.mul))
				var lbl := alive(foes(u)).filter(func(x): return x != la0)
				JS.jsort(lbl, func(a, b): return dist(a, la0) - dist(b, la0))
				var lb0 = lbl[0] if lbl.size() > 0 else null
				if JS.truthy(U.get("both")) and lb0 != null:
					hurt(u, lb0, float(U.mul))
				var lc0 = null
				if (has(u, "linkThree") or JS.num(JS.orv(U.get("tgN"), 2)) >= 3) and lb0 != null:
					var lcl := alive(foes(u)).filter(func(x): return x != la0 and x != lb0)
					JS.jsort(lcl, func(a, b): return dist(a, la0) - dist(b, la0))
					lc0 = lcl[0] if lcl.size() > 0 else null
				if lc0 != null:
					hurt(u, lc0, float(U.mul))
					if la0.alive and lb0.alive and lc0.alive:
						var G := [la0, lb0, lc0]
						for i in 3:
							var x: BattleUnit = G[i]
							x.linkTo = G[(i + 1) % 3]
							x.linkX = [G[(i + 2) % 3]]
							x.linkT = JS.num(U.get("dur"))
							x.linkV = JS.num(U.get("share")) * u.pv
							x.linkSrc = u
							x.linkNoHeal = has(u, "linkNoHeal")
						if rec:
							_push({"t": t, "kind": "link", "a": la0.uid, "b": lb0.uid, "dur": U.get("dur"), "uid": u.uid})
							_push({"t": t, "kind": "link", "a": lb0.uid, "b": lc0.uid, "dur": U.get("dur"), "uid": u.uid})
				elif la0.alive and lb0 != null and lb0.alive:
					for p in [[la0, lb0], [lb0, la0]]:
						p[0].linkTo = p[1]
						p[0].linkX = null
						p[0].linkT = JS.num(U.get("dur"))
						p[0].linkV = JS.num(U.get("share"))
						p[0].linkSrc = u
						p[0].linkNoHeal = has(u, "linkNoHeal")
					if rec:
						_push({"t": t, "kind": "link", "a": la0.uid, "b": lb0.uid, "dur": U.get("dur"), "uid": u.uid})
		"ember":
			if F.size() > 0:
				var eb: BattleUnit = lowest_ratio(F)
				var ex0 := u.x
				var ey0 := u.y
				var ef := 1.0 if eb.x >= u.x else -1.0
				if JS.truthy(U.get("mul")):
					u.x = eb.x + ef * 30.0
					u.y = eb.y
					u.face = -ef
					hurt(u, eb, float(U.mul))
				var rr3 := JS.num(JS.orv(U.get("r"), 80))
				var ec: BattleUnit = JS.pick(F, func(x, m): return _count_near(F, x, rr3) > _count_near(F, m, rr3)) if JS.truthy(U.get("cluster")) else eb
				fieldFx.append({"kind": "ember", "side": u.side, "x": ec.x, "y": ec.y, "r": rr3, "t": JS.num(JS.orv(U.get("delay"), 2)), "mul": U.get("blast"), "burn": U.get("burn"), "src": u})
				if rec and not JS.truthy(U.get("mul")):
					_push({"t": t, "kind": "emberDrop", "uid": u.uid, "ex": ec.x, "ey": ec.y, "r": rr3, "delay": JS.num(JS.orv(U.get("delay"), 2))})
				if rec and JS.truthy(U.get("mul")):
					_push({"t": t, "kind": "jobBlink", "uid": u.uid, "to": eb.uid, "fx": ex0, "fy": ey0, "ex": ec.x, "ey": ec.y})
		"thorn":
			if F.size() > 0:
				var rr2 := JS.num(JS.orv(U.get("r"), 70))
				var tf: BattleUnit
				if JS.truthy(U.get("cluster")):
					tf = JS.pick(F, func(x, m): return _count_near(F, x, rr2) > _count_near(F, m, rr2))
				else:
					tf = JS.pick(F, func(x, m): return dist(u, x) > dist(u, m))
				hurt(u, tf, float(U.mul))
				fieldFx.append({"kind": "thorn", "side": u.side, "x": tf.x, "y": tf.y, "r": rr2, "t": JS.num(JS.orv(U.get("dur"), 3)), "mul": U.get("tick"), "slow": U.get("slow"), "src": u})
				if rec:
					_push({"t": t, "kind": "thornZone", "x": tf.x, "y": tf.y, "r": rr2, "dur": JS.num(JS.orv(U.get("dur"), 3)), "uid": u.uid})
	if JS.truthy(U.get("hitMul")):
		var hmT = pickTarget(u)
		if hmT != null:
			hurt(u, hmT, float(U.hitMul))
	if JS.truthy(U.get("aoeMul")):
		var AL: Array = F.filter(func(x): return x.alive) if JS.truthy(U.get("targets")) else alive(foes(u))
		for x in AL:
			hurt(u, x, float(U.aoeMul))
	if JS.truthy(U.get("tauntDur")):
		tauntOn(u, U.tauntDur)
	if JS.truthy(U.get("teamEnergy")):
		for x in T:
			if x != u and (not JS.truthy(U.get("race")) or x.h.get("race") == U.race or x.race2 == U.race):
				gainEnergy(x, float(U.teamEnergy))
	if JS.truthy(U.get("energyPerSlow")):
		var ns := 0
		for x in F:
			if x.alive and x.chill > 0:
				ns += 1
		gainEnergy(u, float(U.energyPerSlow) * ns)
	if JS.truthy(U.get("forestHaste")):
		for x in T:
			if x.alive and x.el == "forest":
				elemHit(x, null, 0.0, "forest")
	if JS.truthy(U.get("burnAll")):
		for x in F:
			if x.alive:
				addBurn(x, u, "ult", float(U.burnAll))
	if JS.truthy(U.get("detonate")):
		for x in F:
			if x.alive and x.burn != null:
				var rest := float(x.burn.v) / JS.num(JS.orv(JS.g(EFX.get("fire"), "decay"), 0.1))
				x.burn = null
				skillHurt(x, rest, u)
	if JS.truthy(U.get("selfCost")):
		u.hp = maxf(1.0, u.hp - u.maxHp * float(U.selfCost))
	if JS.truthy(U.get("selfShield")):
		addShield(u, u.maxHp * float(U.selfShield) * k)
	for x in T:
		if x == u or not x.alive:
			continue
		if has(x, "allyUltPower"):
			x.nextHitMul = float(x.pas.v) if (x.pas != null and x.pas.get("kind") == "allyUltPower") else x.pv
		if has(x, "beastVolley") and (u.h.get("race") == "beast" or u.race2 == "beast"):
			x.volleyNext = true


func _count_near(F: Array, c, r: float) -> int:
	var n := 0
	for y in F:
		if dist(c, y) <= r:
			n += 1
	return n


func _snipe_pick(u: BattleUnit, L: Array, far: bool):
	if far:
		return JS.pick(L, func(x, m): return dist(u, x) > dist(u, m))
	return lowest_ratio(L)


# ───────────────────────── 유물(팀 스킬) ─────────────────────────
func _sum(L: Array, k: String) -> float:
	var s := 0.0
	for x in L:
		s += maxf(0.0, JS.num(x.get(k)))
	return s


func relicRun(sk: Dictionary) -> void:
	var mine: Array = E if sk.side == "E" else A
	var foe: Array = A if sk.side == "E" else E
	var f0 := _sum(foe, "hp") + _sum(foe, "shield")
	var h0 := _sum(mine, "hp")
	var s0 := _sum(mine, "shield")
	fireSkill(sk)
	sk.stats.casts += 1
	sk.stats.dealt += maxf(0.0, f0 - _sum(foe, "hp") - _sum(foe, "shield"))
	sk.stats.healed += maxf(0.0, _sum(mine, "hp") - h0)
	sk.stats.shield += maxf(0.0, _sum(mine, "shield") - s0)


func trig(kind: String, u: BattleUnit) -> void:
	for i in allSkills.size():
		var sk: Dictionary = allSkills[i]
		var d: Dictionary = sk.def
		if d.get("trigger") != kind or sk.side != u.side:
			continue
		var T := alive(team(u.side))
		var ok := _tag_match(d.get("tag"), T)
		if not ok.call(u):
			continue
		var tgts: Array = [u] if d.get("to") == "self" else T.filter(func(x): return ok.call(x))
		if JS.truthy(d.get("keep")):
			if sk.kn >= float(d.max):
				continue
			sk.kn += 1
			for x in tgts:
				x.stkAtk = x.stkAtk + float(d.amount) * sk.mul
				if rec:
					_push({"t": t, "kind": "relicStack", "id": d.id, "uid": x.uid, "n": sk.kn, "max": d.max})
			sk.fired += 1
			continue
		for x in tgts:
			if x.stk == null:
				x.stk = {}
			if JS.num(x.stk.get(d.id)) >= float(d.max):
				continue
			x.stk[d.id] = JS.num(x.stk.get(d.id)) + 1
			x.stkAtk = x.stkAtk + float(d.amount) * sk.mul
			if rec:
				_push({"t": t, "kind": "relicStack", "id": d.id, "uid": x.uid, "n": x.stk[d.id], "max": d.max})
		sk.fired += 1


func addBurn(x: BattleUnit, src: BattleUnit, _key: String, left: float, quiet := false, mul = null) -> void:
	var FF: Dictionary = JS.orv(EFX.get("fire"), {})
	var batL := holders(src.side, "burnAmpTeam")
	var bat = batL[0] if batL.size() > 0 else null
	var v: float = atkOf(src) * JS.num(JS.orv(mul, FF.get("mul"))) * left * JS.num(JS.orv(FF.get("decay"), 0.1)) * ((1.0 + bat.pv) if bat != null else 1.0) * ((1.0 + src.pv) if has(src, "burnPower") else 1.0)
	if not (v > 0) or not x.alive:
		return
	if x.burn == null:
		x.burn = {"v": 0.0, "tick": 1.0}
	var b: Dictionary = x.burn
	b.v = float(b.v) + v
	b.src = src
	if not quiet:
		b.loud = true


func addChill(x, sec: float, src = null) -> void:
	if x == null or not x.alive or not (sec > 0):
		return
	x.chill = x.chill + sec
	if src != null and src.side != x.side:
		trigFill(alive(team(src.side)), "chillN")
	x.chillAmt = JS.num(JS.orv(JS.g(EFX.get("water"), "slow"), 0.3))
	if rec:
		_push({"t": t, "kind": "fx", "fx": "chill", "uid": x.uid})
	if src != null and src.side != x.side:
		trig("chill", src)


func elemHit(u: BattleUnit, tg, dmg: float, el = null) -> void:
	el = JS.orv(el, u.el)
	var F = EFX.get(el)
	if not JS.truthy(F):
		return
	if tg == null and el != "forest" and el != "light":
		return
	if el == "fire":
		addBurn(tg, u, "el", float(F.dur))
	elif el == "forest":
		u.fst = minf(float(F.max), u.fst + 1)
		u.fstT = float(F.dur)
		trig("haste", u)
		for d in holders(u.side, "forestHeal"):
			heal(d, u, u.maxHp * d.pv)
	elif el == "water" and tg.alive:
		addChill(tg, float(F.dur), u)
	elif el == "light" and dmg > 0:
		var lo := JS.jsort(alive(team(u.side)), func(a, b): return a.hp / a.maxHp - b.hp / b.maxHp)
		if lo.size() > 0:
			addShield(lo[0], dmg * float(F.shield))
	elif el == "dark" and tg.alive:
		tg.markT = maxf(tg.markT, float(F.dur))
		tg.markV = maxf(tg.markV, float(F.mark))
		if rec:
			_push({"t": t, "kind": "fx", "fx": "mark", "uid": tg.uid})
		trig("mark", u)


func elemTick(x: BattleUnit) -> void:
	if x.burn != null:
		var bb: Dictionary = x.burn
		bb.tick = float(bb.tick) - float(B.dt)
		if bb.tick <= 0 and x.alive:
			bb.tick = float(bb.tick) + 1.0
			var bs: BattleUnit = bb.src
			var ak := atkOf(bs)
			magic = true
			burning = true
			noFeed = not JS.truthy(bb.get("loud"))
			if ak > 0:
				hurt(bs, x, float(bb.v) * ((JS.num(JS.orv(x.burnAmpV, 1))) if x.burnAmp > 0 else 1.0) / ak)
			magic = false
			burning = false
			if bs.alive:
				trig("burn", bs)
			for h in holders(bs.side, "burnEnergy"):
				for y in alive(team(bs.side)):
					gainEnergy(y, h.pv)
			bb.v = float(bb.v) * (1.0 - JS.num(JS.orv(JS.g(EFX.get("fire"), "decay"), 0.1)))
		if not x.alive or float(bb.v) < JS.num(JS.orv(JS.g(EFX.get("fire"), "min"), 1)):
			x.burn = null
	if x.fstT > 0:
		x.fstT -= float(B.dt)
		if x.fstT <= 0:
			x.fst = 0.0
	if x.chill > 0:
		x.chill = maxf(0.0, x.chill - float(B.dt))


func skillHurt(dst: BattleUnit, raw: float, src = null) -> void:
	if not dst.alive or dst.stone > 0:
		return
	var dmg := raw * (1.0 - dst.def / (dst.def + float(B.defK)))
	var ab := minf(dst.shield, dmg)
	dst.shield -= ab
	dmg -= ab
	dst.hp -= dmg
	dst.stats.taken += dmg + ab
	if rec:
		var e := {"t": t, "kind": "skillHit", "to": dst.uid, "amt": JS.jround(dmg + ab)}
		if JS.truthy(relicNow):
			e["relic"] = relicNow
		_push(e)
	if dst.hp <= 0:
		die(dst, src)


## 시너지 태그: { race | job | el: 값 또는 [값...] }. el: '*'은 가장 많은 같은 속성
func _tag_vals(k: String, x: BattleUnit) -> Array:
	if k == "el" and JS.truthy(x.el2):
		return [x.el, x.el2]
	if k == "race" and JS.truthy(x.race2):
		return [x.h.get("race"), x.race2]
	return [x.el if k == "el" else x.h.get(k)]


func _tag_match(tag, T: Array) -> Callable:
	if not JS.truthy(tag):
		return func(_x): return true
	var k := "race" if tag.get("race") != null else ("job" if tag.get("job") != null else "el")
	var v = tag.get(k)
	if v is String and v == "*":
		var c := {}
		for x in T:
			for q in _tag_vals(k, x):
				c[q] = JS.num(c.get(q)) + 1
		var best = null
		for b in c.keys():
			if c[b] > JS.num(c.get(best)) if best != null else c[b] > 0:
				best = b
		v = best
	var vs: Array = v if v is Array else [v]
	return func(x): return _tag_vals(k, x).any(func(q): return vs.has(q))


func fireSkill(sk: Dictionary) -> void:
	magic = true
	var d: Dictionary = sk.def
	var m: float = sk.mul
	var T := alive(E if sk.side == "E" else A)
	var F := alive(A if sk.side == "E" else E)
	if T.is_empty() or F.is_empty():
		return
	if JS.truthy(d.get("tag")):
		var ok := _tag_match(d.tag, T)
		var nT := T.filter(func(x): return ok.call(x)).size()
		if JS.truthy(d.get("only")):
			T = T.filter(func(x): return ok.call(x))
			if T.is_empty():
				return
		if JS.truthy(d.get("per")):
			m *= 1.0 + float(d.per) * nT
	var gm: float = (1.0 + float(d.grow) * sk.kn) if (JS.truthy(d.get("keep")) and JS.truthy(d.get("grow"))) else 1.0
	m *= gm
	if JS.truthy(d.get("keep")) and JS.truthy(d.get("grow")) and sk.kn < float(d.max):
		sk.kn += 1
	sk.fired += 1
	if rec:
		_push({"t": t, "kind": "skill", "id": d.id, "side": sk.side})
	relicNow = d.id
	match d.get("kind"):
		"atkBuff":
			for x in T:
				x.buffT = JS.num(d.get("dur"))
				x.buffAmt = float(d.amount) * m
		"healPct":
			for x in T:
				var real := minf(x.maxHp * float(d.amount) * m, x.maxHp - x.hp)
				x.hp += real
				if real > 0:
					trig("shield", x)
				if rec and real > 0:
					_push({"relic": d.id, "t": t, "kind": "heal", "to": x.uid, "amt": JS.jround(real)})
		"shieldPct":
			for x in T:
				addShield(x, x.maxHp * float(d.amount) * m)
		"nuke":
			var s2 := 0.0
			for x in T:
				s2 += atkOf(x)
			var avg := s2 / T.size()
			for x in F:
				skillHurt(x, avg * float(d.amount) * m)
				if JS.truthy(d.get("burn")):
					addBurn(x, T[0], "relic", JS.num(JS.orv(JS.g(EFX.get("fire"), "dur"), 4)), false, float(d.burn) * m)
		"slowAll":
			for x in F:
				addChill(x, float(d.dur) * gm, T[0])
		"hasteAll":
			for x in T:
				x.haste = JS.num(d.get("dur"))
				x.hasteAmt = float(d.amount) * m
		"execute":
			var top := -INF
			for x in T:
				top = maxf(top, atkOf(x))
			var low: BattleUnit = JS.pick(F, func(b, a): return b.hp < a.hp)
			skillHurt(low, top * float(d.amount) * m)
		"energyAll":
			for x in T:
				x.energy = minf(x.enMax, x.energy + float(d.amount) * m)
		"knockback":
			for x in F:
				if x.h.get("mob") == "chest":
					continue
				var dir := -1.0 if sk.side == "E" else 1.0
				x.x += dir * float(d.amount) * m
				x.stun = maxf(x.stun, JS.num(d.get("dur")))
				if rec:
					_push({"t": t, "kind": "knock", "uid": x.uid, "dx": dir * float(d.amount) * m})
		"volley":
			for x in T:
				var L2 := alive(A if sk.side == "E" else E)
				if L2.size() > 0:
					skillHurt(L2[int(floor(rand() * L2.size()))], atkOf(x) * float(d.amount) * m)
	relicNow = null


func afterUlt(u: BattleUnit, healed: float) -> void:
	var T := alive(team(u.side))
	if has(u, "ultRefund"):
		u.energy = minf(u.enMax, u.pv)
	if has(u, "ultStack"):
		u.ultStk = minf(ppn(u, "max", 5), u.ultStk + 1)
	if has(u, "ultTeamHeal"):
		for x in T:
			heal(u, x, x.maxHp * u.pv)
	if has(u, "ultTeamAtk"):
		var tad := ppn(u, "dur", 4)
		var tav := u.pv
		for x in T:
			x.buffT = maxf(x.buffT, tad)
			x.buffAmt = maxf(x.buffAmt if x.buffT > 0 else 0.0, tav)
	if JS.truthy(u.uhN):
		if has(u, "ultHitHaste"):
			u.haste = ppn(u, "dur", 3)
			u.hasteAmt = maxf(u.hasteAmt, u.pv * u.uhN)
		u.uhN = 0
	if has(u, "ultBeastEnergy"):
		for x in T:
			if x != u and (x.h.get("race") == "beast" or x.race2 == "beast"):
				gainEnergy(x, u.pv)
	if has(u, "ultHasteShielded"):
		for x in T:
			if x.shield > 0:
				x.haste = ppn(u, "dur", 3)
				x.hasteAmt = maxf(x.hasteAmt, u.pv)
	if has(u, "healSteal") and healed > 0:
		var F := alive(foes(u))
		if F.size() > 0:
			skillHurt(lowest_ratio(F), healed * u.pv, u)
	for a in holders(u.side, "allyUltEnergy"):
		if a != u:
			gainEnergy(a, a.pv)


func afterAttack(u: BattleUnit, tg) -> void:
	if not u.alive:
		return
	magic = false
	if has(u, "drumRally"):
		for x in alive(team(u.side)):
			x.drumA = (x.drumA if x.drumT > 0 else 0.0) + u.pv
			x.drumT = maxf(x.drumT, u.winT)
	if u.volleyNext:
		u.volleyNext = false
		var t3 = tg if (tg != null and tg.alive) else pickTarget(u)
		if t3 != null:
			hurt(u, t3, 1.0)
	if has(u, "attackShield"):
		u.shield = maxf(0.0, u.shield - u.bSh)
		u.bSh = u.maxHp * u.pv
		addShield(u, u.bSh)
		u.bShT = ppn(u, "dur", 1)
	if has(u, "hasteStack"):
		u.dStk = minf(ppn(u, "max", 10), u.dStk + 1)
	if has(u, "pierceChance") and rand() < u.pv:
		var bkl := alive(foes(u)).filter(func(x): return x != tg)
		JS.jsort(bkl, func(a, b): return dist(a, tg) - dist(b, tg))
		if bkl.size() > 0:
			hurt(u, bkl[0], 1.0)
	if has(u, "ultSplit") and u.winT > 0 and tg != null:
		var spl := alive(foes(u)).filter(func(x): return x != tg)
		JS.jsort(spl, func(a, b): return dist(a, tg) - dist(b, tg))
		for x in spl.slice(0, int(ppn(u, "n", 2))):
			noFeed = true
			hurt(u, x, u.pv)
	if has(u, "hasteDouble") and (u.haste > 0 or u.fst > 0 or u.winT > 0):
		var t2 = tg if (tg != null and tg.alive) else pickTarget(u)
		if t2 != null:
			hurt(u, t2, u.pv)
	if tg == null or not tg.alive:
		return
	if has(u, "rootHit"):
		tg.root = maxf(tg.root, u.pv)
	if has(u, "burnHit"):
		addBurn(tg, u, "burnHit", u.pv)
	if u.relBurn != null:
		addBurn(tg, u, "rb", 1.0 / JS.num(JS.orv(JS.g(EFX.get("fire"), "decay"), 0.1)), false, u.relBurn.mul)
	if has(u, "lowBurn") and tg.hp / tg.maxHp < u.pv:
		addBurn(tg, u, "lowBurn", JS.num(JS.orv(JS.g(EFX.get("fire"), "dur"), 4)))
	if u.nextBurn and has(u, "killBurn"):
		u.nextBurn = false
		addBurn(tg, u, "killBurn", u.pv)
	if has(u, "comboN"):
		u.atkC2 += 1
		if fmod(float(u.atkC2), ppn(u, "n", 4)) == 0.0:
			hurt(u, tg, u.pv)
	var NK = u.pas.get("kind") if (u.pas != null and NTH_KINDS.has(u.pas.get("kind"))) else null
	if NK != null:
		u.nthC += 1
		if fmod(float(u.nthC), JS.num(JS.orv(u.pas.get("n"), 3))) == 0.0:
			if NK == "nthSplash":
				for x in alive(foes(u)):
					if x != tg and dist(x, tg) <= JS.num(JS.orv(u.pas.get("r"), 80)):
						extraHit(u, x)
			elif NK == "nthAll":
				for x in alive(foes(u)):
					extraHit(u, x)
			else:
				var OF := alive(foes(u)).filter(func(x): return x != tg)
				var nt2 = null
				if NK == "nthDouble":
					nt2 = tg
				elif NK == "nthBolt":
					var AF := alive(foes(u))
					nt2 = AF[int(floor(rand() * alive(foes(u)).size()))] if true else null
				else:
					JS.jsort(OF, func(a, b): return dist(a, tg) - dist(b, tg))
					nt2 = OF[0] if OF.size() > 0 else null
				if nt2 != null and nt2.alive:
					extraHit(u, nt2)
	if has(u, "atkBlind") and tg.alive and rand() < u.pv:
		tg.blind = maxf(tg.blind, ppn(u, "dur", 2))
		tg.blindAmt = maxf(tg.blindAmt if tg.blind > 0 else 0.0, ppn(u, "amt", 0.5))
	if has(u, "atkHealAlly"):
		var hl: BattleUnit = lowest_ratio(alive(team(u.side)))
		heal(u, hl, atkOf(u) * u.pv)
	if has(u, "atkVuln") and tg.alive:
		var vk := u.pv
		var vd := ppn(u, "dur", 2)
		var near := alive(foes(u)).filter(func(x): return x != tg)
		JS.jsort(near, func(a, b): return dist(a, tg) - dist(b, tg))
		for x in [tg] + near.slice(0, int(ppn(u, "n", 1)) - 1):
			x.markT = maxf(x.markT, vd)
			x.markV = maxf(x.markV, vk)
	if has(u, "atkDrain") and tg.alive:
		var dr2 := minf(tg.energy, u.pv)
		tg.energy -= dr2
		gainEnergy(u, dr2)
	if has(u, "atkStack"):
		u.kStk = minf(JS.num(JS.orv(u.pas.get("max"), 10)), u.kStk + 1)
	if (has(u, "atkSlow") or has(u, "atkChill")) and tg.alive:
		addChill(tg, ppn(u, "dur", 1), u)
	if has(u, "burnCrit") and tg.alive:
		addBurn(tg, u, "burnCrit", ppn(u, "burn", 2))


# ───────────────────────── 겹침 풀기 ─────────────────────────
func separate(all: Array) -> void:
	for it in 3:
		for i in all.size():
			for j in range(i + 1, all.size()):
				var a: BattleUnit = all[i]
				var b: BattleUnit = all[j]
				if not a.alive or not b.alive:
					continue
				var need: float = float(AR.spacing) if a.side == b.side else JS.num(JS.orv(AR.get("spacingFoe"), float(AR.spacing) * 0.8))
				var d := dist(a, b)
				if d >= need:
					continue
				var nx := (a.x - b.x) / d if d > 0.01 else 0.0
				var ny := (a.y - b.y) / d if d > 0.01 else (1.0 if i % 2 != 0 else -1.0)
				var push := (need - d) / 2.0
				if a.side != b.side:
					var wa := 2.0 if (a.moving and not b.moving) else (1.0 if (a.moving and b.moving) else 0.0)
					var wb := 2.0 if (b.moving and not a.moving) else (1.0 if (a.moving and b.moving) else 0.0)
					a.x += nx * push * wa
					a.y += ny * push * wa
					b.x -= nx * push * wb
					b.y -= ny * push * wb
					continue
				if a.moving != b.moving:
					var mv: BattleUnit = a if a.moving else b
					var st: BattleUnit = b if mv == a else a
					var sy := JS.sign(mv.y - st.y) if absf(mv.y - st.y) > 0.5 else (1.0 if mv.uid % 2 != 0 else -1.0)
					mv.y += sy * push * 2.0
					continue
				a.x += nx * push
				a.y += ny * push
				b.x -= nx * push
				b.y -= ny * push
	for u in all:
		u.x = maxf(36.0, minf(float(AR.w) - 36.0, u.x))
		u.y = maxf(float(AR.yMin), minf(float(AR.yMax), u.y))


# ───────────────────────── 한 걸음(0.1초) ─────────────────────────
func _end_check() -> bool:
	if alive(E).is_empty():
		result = "win"
		return true
	if alive(A).is_empty():
		result = "lose"
		return true
	return false


func step() -> void:
	if result != null:
		return
	t += float(B.dt)
	if CRY != null and CRY.on and not CRY.m.alive:
		CRY.on = false
		if CRY.p.alive:
			_cry_app(CRY.cL, CRY.more, CRY.p, "plus", -1)
		if rec:
			_push({"t": t, "kind": "crystalOff", "uid": CRY.p.uid})
	var all := A + E
	shSrc = null
	for si in allSkills.size():
		var sk: Dictionary = allSkills[si]
		if JS.truthy(sk.def.get("trigger")):
			continue
		sk.timer = float(sk.timer) - float(B.dt)
		if sk.timer <= 0:
			sk.timer = float(sk.timer) + float(sk.def.cd)
			relicRun(sk)
	var zi := fieldFx.size() - 1
	while zi >= 0:
		var Z: Dictionary = fieldFx[zi]
		Z.t = float(Z.t) - float(B.dt)
		var ZF := alive(E if Z.side == "A" else A).filter(func(x): return sqrt((x.x - Z.x) * (x.x - Z.x) + (x.y - Z.y) * (x.y - Z.y)) <= Z.r)
		var pm0 := magic
		var us0 = ultSrc
		magic = true
		if Z.kind == "ember" and Z.t <= 0:
			ultSrc = null
			for x in ZF:
				hurt(Z.src, x, JS.num(Z.mul))
				if x.alive and JS.truthy(Z.burn):
					addBurn(x, Z.src, "ult", float(Z.burn))
			if rec:
				_push({"t": t, "kind": "emberBlast", "x": Z.x, "y": Z.y, "r": Z.r, "uid": Z.src.uid})
			fieldFx.remove_at(zi)
		elif Z.kind == "thorn":
			Z.tick = JS.num(Z.get("tick")) + float(B.dt)
			for x in ZF:
				x.chill = maxf(x.chill, 0.3)
				x.chillAmt = JS.num(JS.orv(JS.g(EFX.get("water"), "slow"), 0.3))
			if Z.tick >= 1:
				Z.tick = float(Z.tick) - 1.0
				ultSrc = null
				for x in ZF:
					hurt(Z.src, x, JS.num(Z.mul))
			if Z.t <= 0:
				fieldFx.remove_at(zi)
		magic = pm0
		ultSrc = us0
		zi -= 1
	if alive(E).is_empty():
		result = "win"
	elif alive(A).is_empty():
		result = "lose"
	var k := 0
	while k < all.size() and result == null:
		var u: BattleUnit = all[k]
		k += 1
		if not u.alive:
			continue
		if _unit_step(u):
			break
	separate(all)
	shSrc = null
	for u in all:
		var o := "E" if u.side == "A" else "A"
		var s: bool = u.alive and u.stun > 0
		var l: bool = u.alive and u.chill > 0
		var b: bool = u.alive and u.burn != null
		if s and not u._ps:
			status[o].stun += 1
		if l and not u._pl:
			status[o].slow += 1
		if b and not u._pb:
			status[o].burn += 1
		u._ps = s
		u._pl = l
		u._pb = b
	if result == null and t >= float(B.timeLimit):
		result = "timeout"


## 유닛 하나의 차례. 전투가 끝나 루프를 멈춰야 하면 true
func _unit_step(u: BattleUnit) -> bool:
	var dt := float(B.dt)
	shSrc = u
	var pS := JS.num(EN.get("perSec")) + JS.num(JP(u).get("perSec"))
	if u.trig != null and u.trig.get("kind") == "every":
		u.energy = minf(u.enMax, u.energy + u.enMax / float(u.trig.n) * dt)
	elif pS != 0.0 and u.trig == null:
		u.energy = minf(u.enMax, u.energy + pS * dt * JS.num(JS.orv(u.enMul, 1)))
	if u.pas != null and u.pas.get("kind") == "auraRegen":
		for x in alive(team(u.side)):
			if x.hp < x.maxHp:
				heal(u, x, x.maxHp * u.pv * dt)
	for f in TIMER_FIELDS:
		var cur: float = u.get(f)
		if cur > 0:
			u.set(f, maxf(0.0, cur - dt))
	if u.stealth > 0:
		u.hid = true
	if u.pvWin and not (u.winT > 0):
		u.pvWin = false
		u.pv = u.pv0
	if u.seed != null:
		u.seed.t = float(u.seed.t) - dt
		if u.seed.t <= 0 or (not JS.truthy(u.seed.get("noEarly")) and u.hp / u.maxHp < 0.5):
			var sd0: Dictionary = u.seed
			u.seed = null
			if sd0.get("src") != null:
				var ss: BattleUnit = sd0.src
				heal(ss, u, (ss.maxHp if JS.truthy(sd0.get("hpB")) else u.maxHp) * float(sd0.heal))
				if has(ss, "seedRoot"):
					for x in alive(foes(u)):
						if dist(x, u) <= 90:
							x.root = maxf(x.root, JS.num(JS.orv(ss.pv, 1)))
				if rec:
					_push({"t": t, "kind": "seedBloom", "uid": u.uid, "from": ss.uid})
	if u.stone > 0:
		u.stone -= dt
		if u.stone <= 0:
			u.stone = 0.0
			heal(u, u, u.maxHp * (float(u.stoneHeal) if u.stoneHeal != null else u.pv))
			u.stoneHeal = null
		u.moving = false
		return false
	if u.bShT > 0:
		u.bShT -= dt
		if u.bShT <= 0:
			u.shield = maxf(0.0, u.shield - u.bSh)
			u.bSh = 0.0
	if JS.truthy(PP(u).get("every")):
		var EP := PP(u)
		u.evT = u.evT + dt
		if u.evT >= float(EP.every):
			u.evT -= float(EP.every)
			var pk = EP.get("kind")
			var mt := alive(team(u.side))
			if pk == "teamShieldEvery":
				for x in mt:
					addShield(x, x.maxHp * u.pv)
			elif pk == "burnAllEvery":
				for x in alive(foes(u)):
					addBurn(x, u, "burnAllEvery", u.pv, true)
			elif pk == "slowAllEvery":
				for x in alive(foes(u)):
					addChill(x, JS.num(JS.orv(EP.get("dur"), 2)), u)
			elif pk == "stealthCrit":
				u.stealth = maxf(u.stealth, JS.num(JS.orv(EP.get("dur"), 1)))
			elif pk == "teamEnergyEvery":
				for x in mt:
					if x != u:
						gainEnergy(x, u.pv)
			elif pk == "teamHealEvery":
				for x in mt:
					heal(u, x, x.maxHp * u.pv)
			elif pk == "seedEvery":
				var sl := mt.filter(func(x): return x.seed == null)
				JS.jsort(sl, func(a, b): return a.hp / a.maxHp - b.hp / b.maxHp)
				if sl.size() > 0:
					sl[0].seed = {"t": JS.num(JS.orv(EP.get("dur"), 4)), "heal": u.pv, "src": u}
			elif pk == "shieldLowEvery" and mt.size() > 0:
				var lw: BattleUnit = lowest_ratio(mt)
				addShield(lw, lw.maxHp * u.pv)
			elif pk == "healEvery" and mt.size() > 0:
				var lo: BattleUnit = lowest_ratio(mt)
				heal(u, lo, lo.maxHp * u.pv)
			elif pk == "bloodPact" and not u.pact:
				u.hp = maxf(1.0, u.hp - u.maxHp * (float(EP.cost) if EP.get("cost") != null else 0.05))
				u.pact = true
			elif pk == "reviveEvery":
				var ddl := team(u.side).filter(func(x): return not x.alive and not x.escaped and not JS.truthy(x.h.get("mob")))
				if ddl.size() > 0:
					var dd: BattleUnit = ddl[0]
					dd.alive = true
					dd.hp = dd.maxHp * u.pv
					dd.shield = 0.0
					dd.burn = null
					dd.burns = []
					dd.stun = 0.0
					if rec:
						_push({"t": t, "kind": "heal", "from": u.uid, "to": dd.uid, "amt": JS.jround(dd.hp)})
	elemTick(u)
	if not u.alive:
		return _end_check()
	var speed := (1.0 + (u.hasteAmt if u.haste > 0 else 0.0) + u.stkSpd + (u.fst * float(EFX.forest.per) if JS.truthy(u.fst) else 0.0)) * (1.0 - (u.chillAmt if u.chill > 0 else 0.0))
	if has(u, "bloodHaste"):
		speed *= 1.0 + u.pv * (1.0 - u.hp / u.maxHp)
	if JS.truthy(u.dStk) and on(u, "hasteStack"):
		speed *= 1.0 + minf(u.dStk, ppn(u, "max", 10)) * u.pv
	for f in holders(u.side, "chillAura"):
		var nsl := 0
		for x in alive(foes(u)):
			if x.slow > 0 or x.chill > 0:
				nsl += 1
		if nsl >= ppn(f, "n", 3):
			speed *= 1.0 + f.pv
	if u.stun > 0 and u.h.get("mob") != "mimic":
		u.moving = false
		return false
	if u.brgL != null and u.brgL.size() > 0:
		var keep := []
		for bg in u.brgL:
			bg.t = float(bg.t) - dt
			if bg.t <= 0:
				bg.t = float(bg.t) + float(bg.every)
				var BF2 := alive(foes(u))
				if BF2.size() > 0:
					var ps2 = ultSrc
					var pe2 = ultEl
					ultSrc = u
					ultEl = JS.orv(bg.get("el"), u.el)
					magic = true
					hurt(u, BF2[int(floor(rand() * BF2.size()))], float(bg.mul))
					magic = false
					ultSrc = ps2
					ultEl = pe2
				bg.left = int(bg.left) - 1
			if int(bg.left) > 0:
				keep.append(bg)
		u.brgL = keep
	if u.brgL != null and u.brgL.size() > 0:
		if _end_check():
			return true
	if u.castT > 0:
		u.castT -= dt
		u.moving = false
		if u.castT <= 0:
			u.castT = 0.0
			var hc: float = u.stats.healed
			ultimate(u)
			for e in u.extra:
				if u.alive:
					ultimate(u, e.ult, e.k, e.el, e.kr)
			afterUlt(u, u.stats.healed - hc)
			if _end_check():
				return true
		return false
	if u.h.get("mob") == "mimic":
		return _mimic_step(u)
	if u.h.get("mob") == "chest":
		u.age += dt
		u.moving = false
		if u.age >= float(data.events.chest.dur):
			u.alive = false
			u.escaped = true
			if rec:
				_push({"t": t, "kind": "escape", "uid": u.uid})
			if alive(E).is_empty():
				result = "win"
				return true
		return false
	if u.h.get("mob") == "goblin":
		var GB: Dictionary = data.events.goblin
		u.age += dt
		if u.age >= float(GB.flee):
			u.alive = false
			u.escaped = true
			if rec:
				_push({"t": t, "kind": "escape", "uid": u.uid})
			if _end_check():
				return true
			return false
		if u.wp == null or absf(u.wp.x - u.x) + absf(u.wp.y - u.y) < 12:
			var wx := 80.0 + rand() * (float(AR.w) - 160.0)
			var wy := float(AR.yMin) + rand() * (float(AR.yMax) - float(AR.yMin))
			u.wp = {"x": wx, "y": wy}
		var gvx: float = u.wp.x - u.x
		var gvy: float = u.wp.y - u.y
		var nfl := alive(foes(u))
		JS.jsort(nfl, func(a, b): return dist(a, u) - dist(b, u))
		if nfl.size() > 0 and dist(nfl[0], u) < 45:
			gvx += (u.x - nfl[0].x) * 2.0
			gvy += (u.y - nfl[0].y) * 2.0
		var gl := sqrt(gvx * gvx + gvy * gvy)
		if not JS.truthy(gl):
			gl = 1.0
		var gv := float(GB.speed) * dt
		u.x += gvx / gl * gv
		u.y += gvy / gl * gv
		u.face = 1.0 if gvx >= 0 else -1.0
		u.moving = true
		return false
	# 대상: 없거나 죽었거나, 상대에 도발이 걸렸으면 다시 골라요
	var taunting := false
	for x in alive(foes(u)):
		if tauntsMe(x, u):
			taunting = true
			break
	if u.tgt == null or not u.tgt.alive or (taunting and not tauntsMe(u.tgt, u) and not (u.tbT > 0)) or (not taunting and u.tgt.h.get("mob") != "goblin" and nearGoblin(u) != null):
		u.tgt = pickTarget(u)
	if JS.truthy(JP(u).get("blinkTo")) and u.tgt != null and not u.blinkDone and t >= JS.num(JP(u).get("blinkAt")) and not (u.stats.dealt > 0) and not tauntHold(u.tgt) and not JS.truthy(u.tgt.h.get("mob")) and not (u.root > 0) and dist(u, u.tgt) > u.reach:
		u.blinkDone = true
		var jf := 1.0 if u.tgt.x >= u.x else -1.0
		var jx := u.x
		var jy := u.y
		u.x = u.tgt.x + jf * 30.0
		u.y = u.tgt.y
		u.face = -jf
		if rec:
			_push({"t": t, "kind": "jobBlink", "uid": u.uid, "to": u.tgt.uid, "fx": jx, "fy": jy})
	var tg = u.tgt
	if tg != null and dist(u, tg) > u.reach:
		var nr = null
		for x in alive(foes(u)):
			if dist(u, x) <= u.reach and x.h.get("mob") != "chest":
				nr = x
				break
		if nr != null and not tauntHold(tg) and not (JS.truthy(B.get("jobTarget")) and JS.truthy(B.jobTarget.get(u.h.get("job")))):
			u.tgt = nr
			tg = nr
	var CWd: Dictionary = JS.orv(B.get("crowd"), {})
	if tg != null and dist(u, tg) > u.reach and tg.h.get("mob") != "goblin" and JS.truthy(CWd.get("stuck")):
		var dNow := dist(u, tg)
		u.stuckT = (u.stuckT + dt) if (u.lastTg == tg and u.lastD != null and dNow >= float(u.lastD) - 0.5) else 0.0
		u.lastTg = tg
		u.lastD = dNow
		if u.stuckT >= float(B.crowd.stuck) and tauntHold(tg):
			var nr2 = null
			for x in alive(foes(u)):
				if x != tg and dist(u, x) <= u.reach and x.h.get("mob") != "chest" and not (x.stealth > 0):
					nr2 = x
					break
			if nr2 == null:
				nr2 = pickTarget(u, tg)
			if nr2 != null:
				u.tbT = JS.num(JS.orv(B.crowd.get("tauntWait"), 1.5))
				u.tgt = nr2
				tg = nr2
			u.stuckT = 0.0
			u.lastD = null
		elif u.stuckT >= float(B.crowd.stuck):
			var old = tg
			u.tgt = null
			var others := alive(foes(u)).filter(func(x): return x != old and not (x.stealth > 0))
			if others.size() > 0:
				var keepT = F0hack(u, others)
				u.tgt = keepT
				tg = keepT
			else:
				u.tgt = old
				tg = old
			u.stuckT = 0.0
			u.lastD = null
	if tg == null:
		var nearL := alive(foes(u))
		JS.jsort(nearL, func(a, b): return absf(a.x - u.x) - absf(b.x - u.x))
		if nearL.size() > 0:
			var dx: float = nearL[0].x - u.x
			u.face = 1.0 if dx >= 0 else -1.0
			u.moving = absf(dx) > 30
			if u.moving:
				u.x += JS.sign(dx) * minf(absf(dx) - 30.0, u.spd * dt)
		u.timer = maxf(0.0, u.timer - dt * speed)
		return false
	u.face = 1.0 if tg.x >= u.x else -1.0
	var d := dist(u, tg)
	var inReach := d <= u.reach
	u.moving = not inReach
	if not inReach and u.root > 0:
		u.moving = false
	elif not inReach:
		if has(u, "chargeHit"):
			u.charged = true
		var mv := minf(d - u.reach * 0.9, u.spd * dt)
		u.x += (tg.x - u.x) / d * mv
		u.y += (tg.y - u.y) / d * mv
	u.timer = maxf(0.0, u.timer - dt * speed)
	if u.timer > 0:
		return false
	if u.disarm > 0:
		return false
	var ult = u.h.get("ult")
	var ultReady: bool = not JS.truthy(opts.get("statsOnly")) and not u.noUlt and JS.truthy(ult) and u.energy >= u.enMax and not u.trigDone
	if ultReady and u.trig != null and u.trig.get("kind") == "start":
		u.trigDone = true
	if not inReach and not (ultReady and (SELF_ULT.has(ult.get("kind")) or (ult.get("kind") == "ember" and not JS.truthy(ult.get("mul"))))):
		return false
	u.timer += u.interval
	if ultReady and JS.truthy(ult.get("cast")) and not has(u, "noCast"):
		u.energy = 0.0
		u.castT = float(ult.cast)
		u.moving = false
		if rec:
			_push({"t": t, "kind": "cast", "uid": u.uid, "dur": ult.cast})
		return false
	if ultReady:
		u.energy = 0.0
		var hb: float = u.stats.healed
		ultimate(u)
		for e in u.extra:
			if u.alive:
				ultimate(u, e.ult, e.k, e.el, e.kr)
		afterUlt(u, u.stats.healed - hb)
	if not ultReady or (JS.truthy(ult) and JS.truthy(ult.get("onTop"))):
		if TG == "lowest" or TG == "random":
			var nt = pickTarget(u)
			if nt != null and dist(u, nt) <= u.reach:
				u.tgt = nt
				tg = nt
		magic = false
		var am := 1.0
		if u.boostN > 0:
			am *= 1.0 + u.boostV
			u.boostN -= 1
			if JS.truthy(u.boostBurn) and tg.alive:
				addBurn(tg, u, "boost", u.boostBurn)
		if has(u, "secondHit"):
			u.atkC += 1
			if u.atkC % 2 == 0:
				am *= 1.0 + u.pv
		hurt(u, tg, am)
		trig("attack", u)
		var hb1 := 0.0
		if u.trig != null and u.trig.get("kind") == "hitBurn":
			hb1 = 1.0 if (tg.alive and tg.burn != null) else JS.num(u.trig.get("own"))
		if JS.truthy(hb1) and not u.noUlt and not JS.truthy(opts.get("statsOnly")):
			u.hbC = u.hbC + hb1
			if u.hbC >= JS.num(JS.orv(u.trig.get("n"), 1)):
				u.hbC -= JS.num(JS.orv(u.trig.get("n"), 1))
				ultimate(u)
				magic = false
		var gainE: float
		if u.trig != null:
			if u.trig.get("kind") == "hits":
				gainE = u.enMax / float(u.trig.n)
			elif JS.truthy(u.trig.get("own")) and u.trig.get("kind") != "hitBurn":
				gainE = u.enMax / float(u.trig.n) * float(u.trig.own)
			else:
				gainE = 0.0
		else:
			gainE = JS.num(EN.get("onAttack")) + JS.num(JP(u).get("attackEnergy"))
		u.energy = minf(u.enMax, u.energy + gainE + (u.tideV if u.tideT > 0 else 0.0))
		afterAttack(u, tg)
		if u.pas != null and u.pas.get("kind") == "splash":
			for x in alive(foes(u)):
				if x != tg and dist(x, tg) <= JS.num(JS.orv(u.pas.get("r"), 70)):
					extraHit(u, x)
	return _end_check()


func _mimic_step(u: BattleUnit) -> bool:
	var dt := float(B.dt)
	var MM: Dictionary = JS.orv(data.events.get("mimic"), {})
	u.age += dt
	u.moving = false
	if t >= JS.num(JS.orv(MM.get("dur"), 20)):
		u.alive = false
		u.escaped = true
		if rec:
			_push({"t": t, "kind": "escape", "uid": u.uid})
		if alive(E).is_empty():
			result = "win"
			return true
		return false
	if u.stun > 0:
		return false
	u.mt = (rand() * 0.5 if u.mt == null else float(u.mt)) + dt
	var mrc: float
	if u.blue:
		var br = MM.get("blueRange")
		var v = br if (typeof(br) == TYPE_FLOAT or typeof(br) == TYPE_INT) else B.arena.reach.get(JS.orv(br, "mid"))
		mrc = JS.num(JS.orv(v, u.reach))
	else:
		mrc = u.reach
	if u.mt >= u.interval:
		u.mt = float(u.mt) - u.interval
		var MF := alive(foes(u)).filter(func(x): return dist(u, x) <= mrc)
		if MF.size() > 0:
			var mt2: BattleUnit = JS.pick(MF, func(x, m): return dist(u, x) < dist(u, m))
			if JS.truthy(MM.get("dmg")):
				var dm := float(MM.dmg)
				var mab := minf(mt2.shield, dm)
				mt2.shield -= mab
				mt2.hp -= dm - mab
				u.stats.dealt += dm
				mt2.stats.taken += dm
				if rec:
					_push({"t": t, "kind": "hit", "from": u.uid, "to": mt2.uid, "amt": MM.dmg, "mm": "spit" if (u.blue or JS.truthy(u.h.get("king"))) else "bite"})
				if mt2.hp <= 0:
					die(mt2, u)
			u.energy = minf(float(B.energyMax), u.energy + JS.num(EN.get("onAttack")))
			if u.energy >= float(B.energyMax) and mt2.alive:
				u.energy = 0.0
				var mv2 := mt2
				if JS.truthy(u.h.get("king")):
					var kdx := (-1.0 if mv2.side == "A" else 1.0) * JS.num(JS.orv(MM.get("knock"), 40))
					mv2.x += kdx
					mv2.stun = maxf(mv2.stun, JS.num(JS.orv(MM.get("knockStun"), 0.4)))
					if rec:
						_push({"t": t, "kind": "knock", "uid": mv2.uid, "dx": kdx})
						_push({"t": t, "kind": "mimicFx", "uid": u.uid, "to": mv2.uid, "fx": "knock"})
				elif u.blue:
					mv2.blind = maxf(mv2.blind, JS.num(JS.orv(MM.get("blindDur"), 2)))
					mv2.blindAmt = maxf(mv2.blindAmt, JS.num(JS.orv(MM.get("blindAmt"), 0.5)))
					if rec:
						_push({"t": t, "kind": "mimicFx", "uid": u.uid, "to": mv2.uid, "fx": "blind"})
				else:
					addChill(mv2, JS.num(JS.orv(MM.get("slowDur"), 2)))
					if rec:
						_push({"t": t, "kind": "mimicFx", "uid": u.uid, "to": mv2.uid, "fx": "slow"})
	return false


# ───────────────────────── 결과 ─────────────────────────
func finish() -> Dictionary:
	var hs := 0.0
	var hm := 0.0
	for x in A:
		hs += x.hp
		hm += x.maxHp
	var es := 0.0
	var em := 0.0
	for x in E:
		es += x.hp
		em += x.maxHp
	var units := []
	for x in A + E:
		units.append({"side": x.side, "id": x.id, "name": x.name, "slot": x.slot, "level": x.level, "alive": x.alive, "ultLv": x.ultLv, "pasLv": x.pasLv, "escaped": x.escaped, "tuid": x.tuid,
			"keep": {"n": x.keepN, "atk": x.keepAtk} if JS.truthy(x.keepN) else null, "mob": JS.orv(x.h.get("mob"), null), "merc": x.merc, "boss": x.boss,
			"maxHp": JS.jround(x.maxHp), "hp": JS.jround(maxf(0.0, x.hp)), "dealt": JS.jround(x.stats.dealt), "taken": JS.jround(x.stats.taken), "healed": JS.jround(x.stats.healed), "ults": x.stats.ults, "shield": JS.jround(x.stats.shield)})
	var relics := []
	for sk in allSkills:
		relics.append({"side": sk.side, "id": sk.def.id, "keep": {"n": sk.kn} if JS.truthy(sk.def.get("keep")) else null, "src": sk.src, "dealt": JS.jround(sk.stats.dealt), "healed": JS.jround(sk.stats.healed), "shield": JS.jround(sk.stats.shield), "casts": sk.stats.casts})
	return {"result": result, "win": result == "win", "time": JS.jround(t * 10.0) / 10.0, "hpLeft": hs / hm, "enemyLeft": es / em, "units": units, "relics": relics, "status": status, "log": log if rec else null}


## 전투를 끝까지 돌려 결과만 받기
static func run(p_data: Dictionary, ally: Array, enemy: Array, p_opts: Dictionary = {}) -> Dictionary:
	var b := Battle.new(p_data, ally, enemy, p_opts)
	while b.result == null:
		b.step()
	return b.finish()
