# 用程式合成的簡單音效
extends Node

const RATE := 22050
var _cache := {}
var _players: Array[AudioStreamPlayer] = []
var _i := 0
var last_unit := 0

func _ready() -> void:
	for i in 10:
		var p = AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

func _wave(kind: String, ph: float) -> float:
	match kind:
		"square": return 1.0 if fmod(ph, 1.0) < 0.5 else -1.0
		"triangle": return 4.0 * absf(fmod(ph, 1.0) - 0.5) - 1.0
	return sin(ph * TAU)

# notes: [[f1, f2, dur, kind, vol, delay], ...]
func _make(notes: Array) -> AudioStreamWAV:
	var total = 0.0
	for n in notes:
		total = maxf(total, n[5] + n[2])
	var count = int(total * RATE) + 64
	var buf = PackedFloat32Array()
	buf.resize(count)
	for n in notes:
		var start = int(n[5] * RATE)
		var ln = int(n[2] * RATE)
		var ph = 0.0
		for i in ln:
			var t = float(i) / ln
			var f: float = n[0] * pow(n[1] / n[0], t)
			ph += f / RATE
			var env: float = n[4] * pow(0.001 / maxf(n[4], 0.002), t) if t > 0.02 else n[4] * t / 0.02
			buf[start + i] += _wave(n[3], ph) * env
	var data = PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var w = AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w

func play(key: String) -> void:
	if not G.s.opt.snd:
		return
	if key == "unit":
		var now = Time.get_ticks_msec()
		if now - last_unit < 180:
			return
		last_unit = now
	if not _cache.has(key):
		_cache[key] = _make(_notes(key))
	var p = _players[_i % _players.size()]
	_i += 1
	p.stream = _cache[key]
	p.volume_db = linear_to_db(float(G.s.opt.get("vol", 0.8)))
	p.pitch_scale = randf_range(0.96, 1.04) if key in ["catch", "unit", "swing", "type"] else 1.0
	p.play()

func _notes(key: String) -> Array:
	match key:
		"catch": return [[420.0, 900.0, 0.13, "triangle", 0.5, 0.0], [900.0, 1300.0, 0.08, "sine", 0.2, 0.06]]
		"hit": return [[240.0, 150.0, 0.09, "square", 0.18, 0.0]]
		"buy": return [[660.0, 661.0, 0.06, "square", 0.15, 0.0], [990.0, 991.0, 0.1, "square", 0.15, 0.06]]
		"gold": return [[523.0, 528.0, 0.18, "triangle", 0.35, 0.0], [659.0, 665.0, 0.18, "triangle", 0.35, 0.07], [784.0, 792.0, 0.18, "triangle", 0.35, 0.14], [1047.0, 1057.0, 0.22, "triangle", 0.35, 0.21]]
		"unit": return [[700.0, 1000.0, 0.06, "sine", 0.1, 0.0]]
		"area": return [[392.0, 393.0, 0.25, "triangle", 0.3, 0.0], [523.0, 524.0, 0.25, "triangle", 0.3, 0.1], [659.0, 660.0, 0.25, "triangle", 0.3, 0.2], [784.0, 785.0, 0.35, "triangle", 0.3, 0.3]]
		"swing": return [[300.0, 120.0, 0.15, "sine", 0.15, 0.0]]
		"type": return [[520.0, 530.0, 0.04, "sine", 0.08, 0.0]]
		"tip": return [[880.0, 1320.0, 0.12, "triangle", 0.18, 0.0]]
	return [[440.0, 440.0, 0.1, "sine", 0.1, 0.0]]
