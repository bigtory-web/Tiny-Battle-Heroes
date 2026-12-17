extends SceneTree
## 밸런스 툴 하니스: 봇(Bot.campaign) 한 판을 돌려 공통 가이드의 표준 기록 글자로 내요. 서버(tools/balance-tool.js)가 이 글자를 읽어요.
## 실행(저장소 맨 위에서): godot --headless --path godot -s tools/harness.gd -- c=1 t=easy seed=1 hours=0.5 style=spender
##   c = 챕터(1~3), t = easy·normal·hard, hours = 봇 최대 시간, style = 봇 성향(spender 적극 투자 · saver 절약형 · core 핵심 루프 집중 · lazy 느긋함, 규칙은 bot.gd 맨 위)
##   check=3 → 시드 1~3을 돌려 기록 맞춤(갈래 합 = 수입−지출, 잔고 이어짐, 끝 골드 같음, 설명 못 한 골드 없음)만 확인하고 OK/FAIL
## 한 줄 = 한 판(run) 안의 한 스테이지(사건·도전 여러 번을 묶음). 형식:
##   S03 run=0 in=40 out=20 wallet=120 lo=80 name=1-3 boss=0 tries=2 first=0 win=1 hp=42 myPow=.. foePow=.. plv=2 life=9 hearts=1 owned=3 relics=2 | reward 30, kill 10, relic -20 | ev fairy
##   RESET run=0 best=7 lost=55 wallet=100   (체력이 0이 되어 1-1로. lost = 잃은 골드, wallet = 새로 시작하는 골드)
## 골드 갈래: 봇 기록(trace)의 g(그때 골드) 차이를 기록 종류로 나눠요. 금액이 안 적히는 것(미믹·몹·다시 돌리기·덤·종)은 차이로 채워요.

const STYLES := ["spender", "saver", "core", "lazy"]

# 기록 종류별 골드: [기록 전에 바뀜(pre)/기록 뒤에 바뀜(post), 갈래, 부호, 금액 칸]
const FLOW := {
	"gain": ["pre", "kill", 1, "gold"], "reward": ["pre", "reward", 1, "gold"], "goblin": ["pre", "goblin", 1, "gold"],
	"chest": ["pre", "chest", 1, "gold"], "lose": ["pre", "consolation", 1, "consolation"],
	"buyCrystal": ["pre", "crystal", -1, "price"], "buyPotion": ["pre", "potion", -1, "price"],
	"equip": ["pre", "equip", -1, "price"], "goldLevel": ["post", "level", -1, "price"],
	"refresh": ["post", "refresh", -1, "price"], "idle": ["post", "idle", 1, "gold"],
}


func _init() -> void:
	var a := {"c": "1", "t": "easy", "seed": "1", "hours": "48", "style": "spender", "check": "0"}
	for s in OS.get_cmdline_user_args():
		var i: int = s.find("=")
		if i > 0:
			a[s.substr(0, i)] = s.substr(i + 1)
	if not a.style in STYLES:
		printerr("성향은 %s만 돼요: %s" % [STYLES, a.style])
		quit(1)
		return
	var data: Dictionary = GameDB.load_json("res://data/base_c%s_%s.json" % [a.c, a.t])
	if data.is_empty():
		quit(1)
		return
	if int(a.check) > 0:
		quit(_check(data, a))
		return
	var res := _play(data, int(a.seed), float(a.hours), a.style)
	var out := _lines(data, res)
	print("STYLE ", a.style)
	print("COND c=%s t=%s seed=%s hours=%s style=%s wallet0=%d" % [a.c, a.t, a.seed, a.hours, a.style, _start_gold(data)])
	print("KINDS ", ",".join(_kinds(data)))
	for l in out.text:
		print(l)
	print("END cleared=%d total=%d runs=%d gold=%d plv=%d hours=%.2f" % [int(res.cleared), int(res.total), res.runs.size() + 1, int(JS.jround(res.gold)), int(res.plv), float(res.time) / 3600.0])
	quit(0)


func _play(data: Dictionary, sd: int, hours: float, style: String) -> Dictionary:
	return Bot.campaign(data, {"seed": sd, "meta": {"mode": "meta", "nodes": {}}, "trace": true, "maxHours": hours, "style": style})


func _start_gold(d: Dictionary) -> int:
	return int(JS.num(d.campaign.get("startGold")))


## 자기 확인: 시드 1~n. 0 = 통과
func _check(data: Dictionary, a: Dictionary) -> int:
	var bad := 0
	for sd in range(1, int(a.check) + 1):
		var res := _play(data, sd, float(a.hours), a.style)
		var out := _lines(data, res)
		var w := _start_gold(data)
		var n := 0
		for r in out.rows:
			if r.get("reset", false):
				if r.lost != w:
					bad += 1
					printerr("seed %d RESET 잃은 골드 %d ≠ 앞 잔고 %d" % [sd, r.lost, w])
				w = _start_gold(data)
				continue
			var s := _sum(r.ex)
			if r.w0 != w or w + s != r.wallet:
				bad += 1
				printerr("seed %d S%02d 잔고 안 이어짐: 앞 %d, 시작 %d, 갈래 합 %d, 끝 %d" % [sd, r.s + 1, w, r.w0, s, r.wallet])
			w = r.wallet
			n += 1
		if absi(w - int(JS.jround(res.gold))) > 1:
			bad += 1
			printerr("seed %d 끝 잔고 %d ≠ 봇 골드 %d" % [sd, w, int(JS.jround(res.gold))])
		if out.other != 0:
			bad += 1
			printerr("seed %d 설명 못 한 골드 %d (FLOW 표 확인)" % [sd, out.other])
		print("seed %d: 줄 %d개, 1-1로 %d번, 끝 골드 %d" % [sd, n, res.runs.size(), w])
	print("CHECK OK" if bad == 0 else "CHECK FAIL %d" % bad)
	return 0 if bad == 0 else 1


## 이 챕터·난이도에서 나올 수 있는 사건 종류(무게 > 0, 꺼짐 빼고, 고정·묶음 포함)
func _kinds(d: Dictionary) -> Array:
	var E: Dictionary = d.events
	var out := []
	var off: Array = JS.orv(E.get("off"), [])
	var W: Dictionary = JS.orv(E.get("weights"), {})
	for k in W:
		if float(W[k]) > 0 and not off.has(k) and not out.has(k):
			out.append(k)
	var F: Dictionary = JS.orv(E.get("fixed"), {})
	for k in F:
		if not out.has(F[k]):
			out.append(F[k])
	var G: Dictionary = JS.orv(E.get("groups"), {})
	for g in G:
		if out.has(g):
			for k in G[g]:
				if float(G[g][k]) > 0 and not out.has(k):
					out.append(k)
	return out


## 기록 하나가 밝힌 골드 [pre 갈래들, post 갈래들]
func _flow(e: Dictionary) -> Array:
	var pre := {}
	var post := {}
	var f = FLOW.get(e.k)
	if f != null:
		var v := int(JS.jround(JS.num(e.get(f[3]))))
		if v != 0:
			(pre if f[0] == "pre" else post)[f[1]] = v * f[2]
	elif e.k == "buy" or e.k == "buyHero":
		if e.get("cur", "gold") != "mana":
			var src: String = str(JS.orv(e.get("from"), ""))
			var key: String = src if src in ["merchant", "merc"] else ("relic" if e.k == "buy" else "hero")
			post[key] = -int(JS.jround(JS.num(e.price)))
	elif e.k == "loot" and e.type == "g":
		post["loot"] = int(JS.jround(JS.num(e.amt)))
	elif e.k == "sell":
		post["sell"] = int(JS.jround(JS.num(e.price)))
	return [pre, post]


func _sum(dct: Dictionary) -> int:
	var n := 0
	for k in dct:
		n += int(dct[k])
	return n


func _add(row: Dictionary, parts: Dictionary) -> void:
	for k in parts:
		row.ex[k] = int(row.ex.get(k, 0)) + int(parts[k])


## 기록(trace) → {rows: 줄 사전들(RESET은 {reset, lost}), text: 글자 줄, other: 설명 못 한 골드 합}
func _lines(d: Dictionary, res: Dictionary) -> Dictionary:
	var tr: Array = res.trace
	var LF = d.get("life") if JS.truthy(JS.g(d.get("life"), "enabled")) else null
	var life_max := int(LF.max) if LF != null else 0
	var rows := []
	var cur = null
	var W := 0 # 마지막 기록 때 골드
	var post := {} # 마지막 기록 뒤에 바뀔 골드(이미 그 줄에 넣음)
	var stash := {} # 팔기: 골드는 뒤따르는 사기 기록 뒤에 바뀌어요
	var bonus_ctx := false
	var logs: Array = res.log
	var win_i := 0
	var life := life_max
	var owned := 0
	var relics := 0
	var other := 0
	for e in tr:
		var g := int(JS.jround(e.g))
		var fl := _flow(e)
		if e.k == "start":
			# 처음이거나 1-1로 돌아감: 골드가 시작 골드로
			W = g
			post = {}
			life = life_max
			owned = JS.orv(e.get("heroes"), []).size()
			relics = 0
		elif cur != null and (e.r != cur.r or e.s != cur.s):
			cur.wallet = W + _sum(post) + _sum(stash)
			rows.append(cur)
			cur = null
		if cur == null:
			var w0 := W + _sum(post) + _sum(stash)
			cur = {"r": e.r, "s": e.s, "w0": w0, "ex": {}, "lo": w0, "tries": 0, "first": -1, "win": -1, "hp": -1, "myPow": 0, "foePow": 0,
				"name": "", "boss": 0, "hearts": 0, "ev": [], "plv": e.lv}
		if e.k != "start":
			# 앞 기록 뒤 바뀐 것은 앞 줄에 이미 넣음. 이번 기록 전에 바뀐 것과 설명 못 한 차이는 이번 줄
			var resid: int = g - W - _sum(post) - _sum(fl[0])
			_add(cur, fl[0])
			if resid != 0:
				var key := "other"
				if e.k == "mimic" or e.k == "mobs":
					key = e.k
				elif e.k == "loot" and int(JS.num(e.get("rerolls"))) > 0:
					key = "reroll"
				elif bonus_ctx:
					key = "bonus"
				elif e.k == "event" or e.k == "battle":
					key = "bell"
				if key == "other":
					other += resid
				_add(cur, {key: resid})
			if not e.k in ["merge", "drop", "transcend"]: # 영웅 얻기 안에서 찍히는 기록 뒤에 덤이 들어와요
				bonus_ctx = false
		W = g
		cur.lo = mini(cur.lo, g)
		cur.plv = e.lv
		post = fl[1].duplicate()
		if e.k == "sell":
			stash = post
			post = {}
		else:
			for k in stash:
				post[k] = int(post.get(k, 0)) + stash[k]
			stash = {}
		_add(cur, fl[1])
		match e.k:
			"event":
				cur.ev.append(e.kind)
			"hero":
				bonus_ctx = true
			"loot":
				bonus_ctx = e.type == "h"
			"battle":
				cur.tries += 1
				cur.name = str(e.name)
				cur.boss = 1 if JS.truthy(e.boss) else 0
				cur.win = 1 if JS.truthy(e.win) else 0
				cur.hp = int(round(JS.num(e.hp) * 100))
				relics = int(JS.num(e.get("relics")))
				if cur.first < 0:
					cur.first = cur.win
					cur.myPow = int(JS.num(e.myPow))
					cur.foePow = int(JS.num(e.foePow))
				if cur.win == 1:
					if win_i < logs.size():
						owned = int(logs[win_i].owned)
					win_i += 1
					if cur.boss == 1 and LF != null and JS.truthy(LF.get("recoverOnBoss")):
						life = maxi(life, life_max)
			"lose":
				cur.hearts += int(JS.num(e.heart))
				# shortcut: 마지막 버티기(0 → 1)를 판마다 한 번만 쓰는지는 안 따라가요(life는 참고), 체력으로 경고를 만들게 되면 trace에 life를 넣어요
				life = maxi(int(JS.num(e.life)), 1 if LF != null and JS.truthy(LF.get("lastStand")) else 0)
			"levelup":
				if LF != null:
					life += (int(e.to) - int(e.from)) * int(JS.num(LF.get("perLevel")))
		cur.life = life
		cur.owned = owned
		cur.relics = relics
		if e.k == "reset":
			cur.wallet = W + _sum(post)
			rows.append(cur)
			rows.append({"reset": true, "r": e.r, "best": int(e.best), "lost": cur.wallet})
			cur = null
	if cur != null:
		cur.wallet = W + _sum(post) + _sum(stash)
		rows.append(cur)
	var text := []
	for r in rows:
		if r.get("reset", false):
			text.append("RESET run=%d best=%d lost=%d wallet=%d" % [r.r, r.best, r.lost, _start_gold(d)])
		else:
			text.append(_row_text(r))
	return {"rows": rows, "text": text, "other": other}


func _row_text(r: Dictionary) -> String:
	var inc := 0
	var out := 0
	var ex := []
	for k in r.ex:
		var v := int(r.ex[k])
		if v == 0:
			continue
		if v > 0:
			inc += v
		else:
			out -= v
		ex.append("%s %d" % [k, v])
	return "S%02d run=%d in=%d out=%d wallet=%d lo=%d name=%s boss=%d tries=%d first=%s win=%s hp=%s myPow=%d foePow=%d plv=%d life=%d hearts=%d owned=%d relics=%d | %s | ev %s" % [
		int(r.s) + 1, int(r.r), inc, out, int(r.wallet), mini(int(r.lo), int(r.wallet)), str(r.name).replace(" ", "_") if r.name != "" else "-", r.boss, r.tries,
		"-" if r.first < 0 else str(r.first), "-" if r.win < 0 else str(r.win), "-" if r.hp < 0 else str(r.hp), r.myPow, r.foePow, int(r.plv), int(r.life),
		r.hearts, int(r.owned), int(r.relics), ", ".join(ex), ",".join(r.ev)]
