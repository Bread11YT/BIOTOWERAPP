extends Node

const SAMPLE_RATE := 22050
const POOL_SIZE := 14
const SETTINGS_PATH := "user://nervy_settings.cfg"

var muted: bool = false
var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var _last_play: Dictionary = {}
var _pending: Array[Dictionary] = []

func _ready() -> void:
	_load_settings()
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		muted = bool(cfg.get_value("audio", "muted", false))

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "muted", muted)
	cfg.save(SETTINGS_PATH)

func toggle() -> bool:
	muted = not muted
	_save_settings()
	if not muted:
		sel()
	return muted

func _process(delta: float) -> void:
	if _pending.is_empty():
		return
	for i in range(_pending.size() - 1, -1, -1):
		_pending[i]["dl"] -= delta
		if _pending[i]["dl"] <= 0.0:
			var item: Dictionary = _pending[i]
			_pending.remove_at(i)
			if item["kind"] == "tn":
				_play_tone_now(item["f"], item["d"], item["ty"], item["v"], item["to"])
			else:
				_play_noise_now(item["d"], item["v"], item["f"], item["q"])

func _th(k: String, ms: int) -> bool:
	var now := Time.get_ticks_msec()
	var prev: int = int(_last_play.get(k, -999999))
	if now - prev < ms:
		return false
	_last_play[k] = now
	return true

func _r() -> float:
	return 1.0 + (randf() - 0.5) * 0.12

func _play_stream(stream: AudioStreamWAV) -> void:
	if muted:
		return
	var p := _players[_next_idx]
	_next_idx = (_next_idx + 1) % POOL_SIZE
	p.stream = stream
	p.play()

func _tn(f: float, d: float, ty: String = "sine", v: float = 0.12, to: float = 0.0, dl: float = 0.0) -> void:
	if muted:
		return
	if dl > 0.0:
		_pending.append({"kind": "tn", "f": f, "d": d, "ty": ty, "v": v, "to": to, "dl": dl})
	else:
		_play_tone_now(f, d, ty, v, to)

func _nz(d: float, v: float = 0.1, f: float = 800.0, dl: float = 0.0, q: float = 1.0) -> void:
	if muted:
		return
	if dl > 0.0:
		_pending.append({"kind": "nz", "d": d, "v": v, "f": f, "q": q, "dl": dl})
	else:
		_play_noise_now(d, v, f, q)

func _play_tone_now(f0: float, d: float, ty: String, v: float, to: float) -> void:
	var total := maxi(64, int(SAMPLE_RATE * (d + 0.025)))
	var data := PackedByteArray()
	data.resize(total * 2)
	var phase := 0.0
	var f1 := to if to > 0.0 else f0
	var atk := maxf(0.008, minf(0.02, d * 0.2))
	for i in range(total):
		var t := float(i) / float(SAMPLE_RATE)
		var u := clampf(t / maxf(0.001, d), 0.0, 1.0)
		var freq := f0 * pow(f1 / maxf(1.0, f0), u)
		phase += freq / float(SAMPLE_RATE)
		var p := phase - floorf(phase)
		var s := 0.0
		match ty:
			"sine":
				s = sin(p * TAU)
			"triangle":
				s = 1.0 - 4.0 * absf(p - 0.5)
			"square":
				s = 1.0 if p < 0.5 else -1.0
			"sawtooth":
				s = 2.0 * p - 1.0
			_:
				s = sin(p * TAU)
		var env := 0.0
		if t < d:
			if t < atk:
				env = t / atk
			else:
				env = pow(0.001, (t - atk) / maxf(0.001, d - atk))
		var sample := int(clampf(s * env * v * 2.2, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	_play_stream(wav)

func _play_noise_now(d: float, v: float, f: float, q: float) -> void:
	var total := maxi(64, int(SAMPLE_RATE * d))
	var data := PackedByteArray()
	data.resize(total * 2)
	# Simple 2-pole biquad bandpass filter
	var w0 := TAU * clampf(f, 60.0, float(SAMPLE_RATE) * 0.45) / float(SAMPLE_RATE)
	var alpha := sin(w0) / (2.0 * maxf(0.3, q))
	var b0 := alpha
	var b2 := -alpha
	var a0 := 1.0 + alpha
	var a1 := -2.0 * cos(w0)
	var a2 := 1.0 - alpha
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for i in range(total):
		var t := float(i) / float(SAMPLE_RATE)
		var x0 := randf() * 2.0 - 1.0
		var y0 := (b0 * x0 + b2 * x2 - a1 * y1 - a2 * y2) / a0
		x2 = x1
		x1 = x0
		y2 = y1
		y1 = y0
		var env := pow(0.001, t / maxf(0.001, d))
		var sample := int(clampf(y0 * env * v * 3.0, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.data = data
	_play_stream(wav)

func pick() -> void:
	if _th("pick", 40):
		_tn(520.0 * _r(), 0.09, "triangle", 0.10, 820.0)

func place() -> void:
	if _th("place", 40):
		_nz(0.12, 0.12, 420.0, 0.0, 0.8)
		_tn(240.0, 0.14, "sine", 0.16, 110.0)
		_tn(480.0, 0.06, "triangle", 0.07, 720.0, 0.02)

func remove() -> void:
	if _th("remove", 40):
		_nz(0.14, 0.10, 900.0, 0.0, 0.9)
		_tn(420.0, 0.16, "sine", 0.10, 140.0)

func err() -> void:
	if _th("err", 150):
		_tn(150.0, 0.16, "square", 0.07, 95.0)
		_tn(130.0, 0.16, "square", 0.06, 80.0, 0.1)

func sel() -> void:
	if _th("sel", 25):
		_tn(980.0 * _r(), 0.04, "sine", 0.06)

func open() -> void:
	if _th("open", 100):
		_tn(196.0, 0.22, "sine", 0.10, 262.0)
		_tn(294.0, 0.26, "sine", 0.07, 392.0, 0.06)
		_nz(0.18, 0.05, 300.0, 0.0, 0.7)

func close() -> void:
	if _th("close", 100):
		_tn(392.0, 0.18, "sine", 0.08, 196.0)
		_nz(0.10, 0.04, 500.0, 0.0, 0.7)

func nav() -> void:
	if _th("nav", 40):
		_tn(600.0, 0.05, "triangle", 0.08)
		_tn(760.0, 0.07, "triangle", 0.08, 0.0, 0.05)

func buy() -> void:
	if _th("buy", 60):
		_tn(784.0, 0.08, "square", 0.05)
		_tn(1175.0, 0.16, "square", 0.05, 0.0, 0.07)
		_tn(1175.0, 0.16, "sine", 0.09, 0.0, 0.07)

func sell() -> void:
	if _th("sell", 60):
		_tn(660.0, 0.10, "triangle", 0.09, 330.0)
		_tn(330.0, 0.18, "triangle", 0.08, 0.0, 0.09)

func gacha() -> void:
	if _th("gacha", 60):
		var fs := [523.0, 659.0, 784.0, 1047.0]
		for i in range(fs.size()):
			_tn(fs[i], 0.12, "triangle", 0.08, 0.0, float(i) * 0.06)

func gtick(p: float = 0.0) -> void:
	_tn(460.0 + p * 280.0, 0.028, "triangle", 0.065, 240.0)

func drop(r: int, lg: bool) -> void:
	if lg:
		var fs := [523.0, 659.0, 784.0, 1047.0, 1318.0]
		for i in range(fs.size()):
			_tn(fs[i], 0.24, "triangle", 0.11, 0.0, float(i) * 0.06)
		_tn(1047.0, 0.42, "sine", 0.10, 0.0, 0.22)
	elif r > 2:
		var fs := [440.0, 554.0, 659.0, 880.0]
		for i in range(fs.size()):
			_tn(fs[i], 0.20, "triangle", 0.10, 0.0, float(i) * 0.06)
	elif r > 1:
		var fs := [523.0, 659.0, 784.0]
		for i in range(fs.size()):
			_tn(fs[i], 0.16, "triangle", 0.09, 0.0, float(i) * 0.06)
	else:
		_tn(587.0, 0.12, "triangle", 0.08)
		_tn(880.0, 0.16, "sine", 0.07, 0.0, 0.05)

func adr() -> void:
	if _th("adr", 100):
		_tn(200.0, 0.40, "sawtooth", 0.06, 900.0)
		_nz(0.35, 0.06, 1500.0, 0.0, 0.6)

func wave() -> void:
	if _th("wave", 200):
		_tn(90.0, 0.35, "sine", 0.30, 45.0)
		_nz(0.25, 0.10, 180.0, 0.0, 0.8)
		_tn(220.0, 0.20, "triangle", 0.07, 0.0, 0.15)

func clear() -> void:
	if _th("clear", 200):
		var fs := [523.0, 659.0, 784.0]
		for i in range(fs.size()):
			_tn(fs[i], 0.20, "triangle", 0.09, 0.0, float(i) * 0.1)
		_tn(1047.0, 0.40, "sine", 0.08, 0.0, 0.3)

func hurt() -> void:
	if _th("hurt", 120):
		_nz(0.22, 0.18, 300.0, 0.0, 0.7)
		_tn(130.0, 0.30, "sawtooth", 0.10, 55.0)

func boss() -> void:
	if _th("boss", 300):
		var fs := [392.0, 330.0, 262.0, 196.0]
		for i in range(fs.size()):
			_tn(fs[i], 0.28, "triangle", 0.11, 0.0, float(i) * 0.12)
		_nz(0.40, 0.12, 200.0, 0.3, 0.7)

func fire() -> void:
	if _th("fire", 110):
		_tn(300.0 * _r(), 0.045, "triangle", 0.03, 180.0)
