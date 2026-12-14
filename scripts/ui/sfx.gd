class_name Sfx
extends Node
## Placeholder sound effects synthesised in code (GDD §16.4: placeholder
## animations and sounds; no audio files yet). Volume follows the profile's
## "master_volume" setting (0 = muted).

const MIX_RATE := 22050
const NAMES: Array[StringName] = [&"click", &"drop", &"scrape", &"crack", &"coin", &"fine", &"fanfare", &"fail", &"perk"]

static var _cache: Dictionary[StringName, AudioStreamWAV] = {}

var _players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	for i in 4:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


static func volume() -> float:
	var settings: Dictionary = SaveManager.profile.settings if SaveManager.profile != null else {}
	return clampf(float(settings.get("master_volume", 1.0)), 0.0, 1.0)


func play(sound: StringName) -> void:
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
			_tone(s, 160.0, 70.0, 0.18, 0.9)
			_noise(s, 0.05, 0.3)
		&"scrape":
			_noise(s, 0.22, 0.35)
		&"crack":
			_noise(s, 0.03, 0.9)
			_tone(s, 300.0, 90.0, 0.12, 0.6)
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
			_tone(s, 600.0, 1200.0, 0.2, 0.5)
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


static func _noise(out: PackedFloat32Array, seconds: float, amp: float) -> void:
	var n := int(seconds * MIX_RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	for i in n:
		var env := exp(-5.0 * float(i) / n)
		out.append(rng.randf_range(-1.0, 1.0) * amp * env)
