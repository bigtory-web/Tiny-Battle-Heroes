class_name SfxPlayer
extends Node
## 효과음: assets/sfx/*.wav (tools/gen_sfx.py로 만든 CC0 소리)
## 같은 소리가 한꺼번에 몰리면(빠른 전투) 짧은 간격으로 걸러요.

const GAP := 0.05          # 같은 소리 사이 최소 간격(초)
const VOICES := 10         # 동시에 나는 소리 수

var mute := false
var streams := {}
var last := {}
var pool: Array[AudioStreamPlayer] = []
var next := 0


func _ready() -> void:
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)


func play(name: String, vol_db := 0.0, pitch := 1.0) -> void:
	if mute or pool.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(last.get(name, -1.0)) < GAP:
		return
	last[name] = now
	if not streams.has(name):
		var path := "res://assets/sfx/%s.wav" % name
		streams[name] = load(path) if ResourceLoader.exists(path) else null
	var s: AudioStream = streams[name]
	if s == null:
		return
	var p := pool[next]
	next = (next + 1) % pool.size()
	p.stream = s
	p.volume_db = vol_db
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.play()
