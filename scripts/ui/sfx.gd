class_name Sfx
extends Node
## Placeholder sound effects synthesised in code (GDD §16.4: placeholder
## animations and sounds; no audio files yet). Volume follows the profile's
## "master_volume" setting (0 = muted).

const MIX_RATE := 22050
const NAMES: Array[StringName] = [&"click", &"drop", &"scrape", &"crack", &"coin", &"fine", &"fanfare", &"fail", &"perk",
	&"stamp", &"tap", &"glow", &"tug", &"chip", &"bell", &"whoosh", &"streak"]

static var _cache: Dictionary[StringName, AudioStreamWAV] = {}

var _players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


static func volume() -> float:
	var settings: Dictionary = SaveManager.profile.settings if SaveManager.profile != null else {}
	return clampf(float(settings.get("master_volume", 1.0)), 0.0, 1.0)


## `pitch` > 1 plays higher (used by the hot streak).
func play(sound: StringName, pitch: float = 1.0) -> void:
	var vol := volume()
	if vol <= 0.0 or _players.is_empty():
		return
	var stream := stream_for(sound)
	if stream == null:
		return
	var player := _players[0]
	for p in _players:
		if not p.playing:
			player = p
			break
	player.stream = stream
	player.pitch_scale = pitch * randf_range(0.97, 1.03)
	player.volume_db = linear_to_db(vol * 0.6)
	player.play()


static func stream_for(sound: StringName) -> AudioStreamWAV:
	if not NAMES.has(sound):
		return null
	if not _cache.has(sound):
		_cache[sound] = _make(sound)
	return _cache[sound]


static func _make(sound: StringName) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	match sound:
		&"click":
			_tone(s, 900.0, 900.0, 0.04, 0.4)
		&"drop":
			_mix(s, 0.0, 170.0, 60.0, 0.2, 0.75)
			_hiss(s, 0.0, 0.07, 0.35, 0.25)
			_mix(s, 0.13, 130.0, 60.0, 0.1, 0.3)
		&"scrape":
			_hiss(s, 0.0, 0.2, 0.4, 0.5)
			_hiss(s, 0.24, 0.2, 0.4, 0.6)
		&"crack":
			_hiss(s, 0.0, 0.05, 0.8, 0.9)
			_mix(s, 0.0, 320.0, 80.0, 0.16, 0.5)
			for i in 5:
				_hiss(s, 0.06 + i * 0.035, 0.03, 0.35 - i * 0.05, 0.9)
		&"coin":
			_tone(s, 1320.0, 1320.0, 0.06, 0.5)
			_tone(s, 1760.0, 1760.0, 0.14, 0.5)
		&"fine":
			_tone(s, 220.0, 150.0, 0.3, 0.6)
		&"fanfare":
			for f in [523.0, 659.0, 784.0, 1046.0]:
				_tone(s, f, f, 0.12, 0.5)
		&"fail":
			for f in [392.0, 330.0, 262.0]:
				_tone(s, f, f * 0.97, 0.18, 0.5)
		&"perk":
			for i in 4:
				_mix(s, i * 0.05, 620.0 * pow(1.26, i), 640.0 * pow(1.26, i), 0.25, 0.25)
		&"stamp":
			_mix(s, 0.0, 120.0, 45.0, 0.26, 0.95)
			_hiss(s, 0.0, 0.06, 0.6, 0.3)
		&"tap":
			_mix(s, 0.0, 420.0, 180.0, 0.09, 0.7)
			_hiss(s, 0.0, 0.04, 0.6, 0.7)
		&"glow":
			_mix(s, 0.0, 210.0, 440.0, 0.5, 0.3)
			_mix(s, 0.0, 316.0, 662.0, 0.5, 0.2)
		&"tug":
			_mix(s, 0.0, 90.0, 240.0, 0.16, 0.5)
			_mix(s, 0.17, 520.0, 500.0, 0.08, 0.4)
		&"chip":
			_mix(s, 0.0, 1500.0, 1480.0, 0.09, 0.4)
			_mix(s, 0.07, 2100.0, 2080.0, 0.16, 0.4)
		&"bell":
			_mix(s, 0.0, 1175.0, 1175.0, 0.5, 0.35)
			_mix(s, 0.0, 2820.0, 2820.0, 0.3, 0.15)
			_mix(s, 0.16, 1568.0, 1568.0, 0.6, 0.35)
		&"whoosh":
			_hiss(s, 0.0, 0.24, 0.35, 0.2)
		&"streak":
			_mix(s, 0.0, 660.0, 680.0, 0.12, 0.35)
			_mix(s, 0.06, 990.0, 1000.0, 0.14, 0.3)
	var data := PackedByteArray()
	data.resize(s.size() * 2)
	for i in s.size():
		data.encode_s16(i * 2, int(clampf(s[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = MIX_RATE
	w.stereo = false
	w.data = data
	return w


## Appends a sine sweep with a quick attack and exponential decay.
static func _tone(out: PackedFloat32Array, f0: float, f1: float, seconds: float, amp: float) -> void:
	var n := int(seconds * MIX_RATE)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		phase += TAU * lerpf(f0, f1, t) / MIX_RATE
		var env := minf(1.0, i / 80.0) * exp(-4.0 * t)
		out.append(sin(phase) * amp * env)


## Mixes a tone in at `at` seconds, with a soft octave on top.
static func _mix(out: PackedFloat32Array, at: float, f0: float, f1: float, seconds: float, amp: float) -> void:
	var from := int(at * MIX_RATE)
	var n := int(seconds * MIX_RATE)
	if out.size() < from + n:
		out.resize(from + n)
	var phase := 0.0
	for i in n:
		var t := float(i) / n
		phase += TAU * lerpf(f0, f1, t) / MIX_RATE
		out[from + i] += (sin(phase) + 0.22 * sin(phase * 2.0)) * amp * minf(1.0, i / 60.0) * exp(-4.2 * t) * (1.0 - t)


## Mixes in noise; `bright` 0..1 opens the filter from dull thud to sharp hiss.
static func _hiss(out: PackedFloat32Array, at: float, seconds: float, amp: float, bright: float) -> void:
	var from := int(at * MIX_RATE)
	var n := int(seconds * MIX_RATE)
	if out.size() < from + n:
		out.resize(from + n)
	var rng := RandomNumberGenerator.new()
	rng.seed = n + from
	var low := 0.0
	for i in n:
		var t := float(i) / n
		low = lerpf(low, rng.randf_range(-1.0, 1.0), bright)
		out[from + i] += low * amp * minf(1.0, i / 40.0) * exp(-3.5 * t) * (1.0 - t)
