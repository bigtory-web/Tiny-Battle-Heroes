class_name JS
extends RefCounted
## 원래 웹 버전(JavaScript)과 계산이 똑같이 나오게 하는 도우미 모음.
## 난수, 반올림, 정렬, 참·거짓 판정을 JavaScript와 같은 규칙으로 맞춰요.


# ───── 32비트 정수 연산 (JavaScript의 |0, >>>, Math.imul) ─────
static func i32(x: int) -> int:
	x = x & 0xFFFFFFFF
	return x - 0x100000000 if x >= 0x80000000 else x


static func u32(x: int) -> int:
	return x & 0xFFFFFFFF


static func imul(a: int, b: int) -> int:
	a = a & 0xFFFFFFFF
	b = b & 0xFFFFFFFF
	var ah := (a >> 16) & 0xFFFF
	var al := a & 0xFFFF
	var bh := (b >> 16) & 0xFFFF
	var bl := b & 0xFFFF
	return i32(((((ah * bl + al * bh) & 0xFFFF) << 16) + al * bl))


## JavaScript의 ToUint32(숫자) — 시드가 소수여도 같은 값을 만들어요.
static func to_u32(v) -> int:
	var f := float(v)
	if is_nan(f) or is_inf(f):
		return 0
	var n := int(f) # 0 쪽으로 버림
	return n & 0xFFFFFFFF


# ───── 난수 (원래 makeRng 와 똑같은 수열) ─────
class Rng:
	extends RefCounted
	var a: int

	func _init(seed) -> void:
		a = JS.to_u32(seed)
		if a == 0:
			a = 1
		a = JS.i32(a)

	func next() -> float:
		a = JS.i32(a + 0x6D2B79F5)
		var t := JS.imul(a ^ (JS.u32(a) >> 15), 1 | a)
		t = JS.i32(t + JS.imul(t ^ (JS.u32(t) >> 7), 61 | t)) ^ t
		return float(JS.u32(t ^ (JS.u32(t) >> 14))) / 4294967296.0


static func make_rng(seed) -> Rng:
	return Rng.new(seed)


# ───── 값 판정 (JavaScript의 참·거짓, ||) ─────
static func truthy(v) -> bool:
	match typeof(v):
		TYPE_NIL:
			return false
		TYPE_BOOL:
			return v
		TYPE_INT:
			return v != 0
		TYPE_FLOAT:
			return v != 0.0 and not is_nan(v)
		TYPE_STRING, TYPE_STRING_NAME:
			return v != ""
		_:
			return true


## a || b (b는 미리 계산돼 있어야 해요)
static func orv(a, b):
	return a if truthy(a) else b


## (v || 0) 처럼 숫자로 읽기
static func num(v) -> float:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			var f := float(v)
			return 0.0 if is_nan(f) else f
		TYPE_BOOL:
			return 1.0 if v else 0.0
		_:
			return 0.0


## 딕셔너리에서 꺼내기. d가 null이거나 딕셔너리가 아니면 def
static func g(d, k, def = null):
	if d is Dictionary:
		return d.get(k, def)
	if d is Object and d != null:
		var v = d.get(k)
		return def if v == null else v
	return def


## Math.round (0.5는 위로)
static func jround(x: float) -> float:
	var r := floorf(x)
	if x - r >= 0.5:
		r += 1.0
	return r


static func sign(x: float) -> float:
	if x > 0.0:
		return 1.0
	if x < 0.0:
		return -1.0
	return x


# ───── 정렬: V8(크롬·Node)의 Array.prototype.sort와 같은 순서 ─────
## cmp(a, b)는 숫자(음수·0·양수)를 돌려줘요. 무작위 비교 함수여도 같은 결과가 나와요.
static func jsort(arr: Array, cmp: Callable) -> Array:
	var n := arr.size()
	if n < 2:
		return arr
	var min_run := _min_run(n)
	var low := 0
	var remaining := n
	var runs := []
	while remaining != 0:
		var run_len := _count_and_make_run(arr, low, low + remaining, cmp)
		if run_len < min_run:
			var forced := mini(min_run, remaining)
			_binary_insertion_sort(arr, low, low + run_len, low + forced, cmp)
			run_len = forced
		runs.append([low, run_len])
		low += run_len
		remaining -= run_len
	if runs.size() > 1:
		# 64개 넘는 배열은 거의 없지만, 안정 병합으로 이어 붙여요(비교 함수가 일관되면 V8과 같은 결과).
		var merged: Array = arr.slice(runs[0][0], runs[0][0] + runs[0][1])
		for ri in range(1, runs.size()):
			var r: Array = runs[ri]
			merged = _merge(merged, arr.slice(r[0], r[0] + r[1]), cmp)
		for i in n:
			arr[i] = merged[i]
	return arr


static func _min_run(n: int) -> int:
	var r := 0
	while n >= 64:
		r |= n & 1
		n >>= 1
	return n + r


static func _count_and_make_run(arr: Array, low_arg: int, high: int, cmp: Callable) -> int:
	var low := low_arg + 1
	if low == high:
		return 1
	var run_len := 2
	var element_low = arr[low]
	var element_low_pre = arr[low - 1]
	var order := float(cmp.call(element_low, element_low_pre))
	var desc := order < 0.0
	var prev = element_low
	var idx := low + 1
	while idx < high:
		var cur = arr[idx]
		order = float(cmp.call(cur, prev))
		if desc:
			if order >= 0.0:
				break
		else:
			if order < 0.0:
				break
		prev = cur
		run_len += 1
		idx += 1
	if desc:
		var lo := low_arg
		var hi := low_arg + run_len - 1
		while lo < hi:
			var tmp = arr[lo]
			arr[lo] = arr[hi]
			arr[hi] = tmp
			lo += 1
			hi -= 1
	return run_len


static func _binary_insertion_sort(arr: Array, low: int, start_arg: int, high: int, cmp: Callable) -> void:
	var start := start_arg + 1 if low == start_arg else start_arg
	while start < high:
		var left := low
		var right := start
		var pivot = arr[start]
		while left < right:
			var mid := left + ((right - left) >> 1)
			var order := float(cmp.call(pivot, arr[mid]))
			if order < 0.0:
				right = mid
			else:
				left = mid + 1
		var p := start
		while p > left:
			arr[p] = arr[p - 1]
			p -= 1
		arr[left] = pivot
		start += 1


static func _merge(a: Array, b: Array, cmp: Callable) -> Array:
	var out := []
	var i := 0
	var j := 0
	while i < a.size() and j < b.size():
		if float(cmp.call(b[j], a[i])) < 0.0:
			out.append(b[j])
			j += 1
		else:
			out.append(a[i])
			i += 1
	while i < a.size():
		out.append(a[i])
		i += 1
	while j < b.size():
		out.append(b[j])
		j += 1
	return out


## list.reduce(function (m, x) { return better(x, m) ? x : m; }) — 빈 배열이면 null
static func pick(list: Array, better: Callable):
	if list.is_empty():
		return null
	var m = list[0]
	for i in range(1, list.size()):
		var x = list[i]
		if better.call(x, m):
			m = x
	return m


## 문자열을 JavaScript JSON.stringify에 가까운 꼴로(테스트 비교용)
static func idx(arr, i):
	if arr is Array and i != null:
		var k := int(i)
		if k >= 0 and k < arr.size():
			return arr[k]
	return null
