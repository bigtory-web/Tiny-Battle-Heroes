class_name BattleUnit
extends RefCounted
## 전투 중인 유닛 하나(아군·적 공통). 원래 engine.js의 makeUnit 이 만들던 객체예요.
## 값이 없을 때는 JavaScript의 undefined처럼 0·false·null로 시작해요.

var uid := 0
var id := ""
var name := ""
var h: Dictionary = {}
var side := "A"
var slot := 0
var star := 1
var line := 0
var front := false
var level := 1
var x := 0.0
var y := 0.0
var face := 1.0
var moving := false
var tgt = null
var reach := 0.0
var spd := 0.0
var maxHp := 0.0
var hp := 0.0
var atk := 0.0
var def := 0.0
var interval := 1.0
var range := ""
var swampV := 0.0
var swampE := 0.0
var race2 = null
var el = null
var el2 = null
var enMax := 100.0
var energy := 0.0
var trig = null
var timer := 0.0
var alive := true
var shield := 0.0
var taunt := 0.0
var slow := 0.0
var slowAmt := 0.0
var haste := 0.0
var hasteAmt := 0.0
var grade := 1
var ultLv := 0.0
var pasLv := 0.0
var uk := 1.0
var ukLv := 1.0
var pas = null
var pv0 := 0.0
var _pvW = 0.0
var crit := 0.0
var rk = null
var alt := false
var boss := false
var merc := false
var blue := false
var endureOnce := false
var stats := {"dealt": 0.0, "taken": 0.0, "healed": 0.0, "ults": 0, "shield": 0.0}
var tuid = null
var extra := []
var noUlt := false
var noPas := false
var keepN := 0.0
var keepAtk := 0.0
var stkAtk := 0.0
var stkSpd := 0.0
var b0 = null

# 패시브·궁극기 창
var _k = null
var win = null
var winT := 0.0
var pvWin := false
var evT := 0.0

# 상태(시간)
var defT := 0.0
var defAmt := 0.0
var disarm := 0.0
var buffT := 0.0
var buffAmt := 0.0
var stun := 0.0
var stealth := 0.0
var root := 0.0
var rootV := 0.0
var blind := 0.0
var blindAmt := 0.0
var burnAmp := 0.0
var burnAmpV := 0.0
var markT := 0.0
var markV := 0.0
var tbT := 0.0
var drumT := 0.0
var drumA := 0.0
var coralT := 0.0
var coralDR := 0.0
var coralTh := 0.0
var linkT := 0.0
var linkTo = null
var linkX = null
var linkV := 0.0
var linkSrc = null
var linkNoHeal := false
var tideT := 0.0
var tideV := 0.0
var petCd := 0.0
var stone := 0.0
var stoneHeal = null
var chill := 0.0
var chillAmt := 0.0
var burn = null
var burns := []
var fst := 0.0
var fstT := 0.0
var castT := 0.0
var seed = null
var bShT := 0.0
var bSh := 0.0

# 쌓기·횟수
var kStk := 0.0
var dStk := 0.0
var ultStk := 0.0
var atkC := 0
var atkC2 := 0
var hitC := 0
var nthC := 0
var hbC := 0.0
var useC := 0
var biteC := 0
var uhN := 0
var rallyN := 0
var rlyN := 0.0
var ktaN := 0
var boostN := 0.0
var boostV := 0.0
var boostBurn := 0.0
var nextHitMul := 0.0
var stk = null
var brgL = null

# 깃발
var hid := false
var charged := false
var pUsed := false
var pact := false
var forceCrit := false
var inFollow := false
var nextBurn := false
var volleyNext := false
var trigDone := false
var blinkDone := false
var escaped := false
var enMul := 0.0
var lineDR := 0.0
var lineTh := 0.0
var lineCare := 0.0
var relBurn = null
var lowBy = null
var lowTgt = null

# 움직임
var stuckT := 0.0
var lastD = null
var lastTg = null
var wp = null
var age := 0.0
var mt = null
var _ps := false
var _pl := false
var _pb := false

## u.pv: 궁극기 창이 켜져 있고 마지막으로 확인한 특성(_k)이 창 종류면 창 값, 아니면 패시브 값
var pv: float:
	get:
		if winT > 0.0 and win != null and JS.g(win, "kind") == _k:
			return JS.num(_pvW)
		return pv0
	set(v):
		_pvW = v


func gv(key: String):
	return get(key)


func sv(key: String, v) -> void:
	set(key, v)
