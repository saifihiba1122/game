extends Node

## Autoload "Sfx" -- saari awaazein chalte waqt code se banti hain,
## is liye project mein koi .wav file rakhne ki zaroorat nahi.

const RATE := 22050
const VOICES := 10

enum Wave { SINE, SQUARE, SAW, TRI, NOISE }

var _rng := RandomNumberGenerator.new()
var _sounds := {}
var _voices: Array[AudioStreamPlayer] = []
var _voice_index := 0
var _engine: AudioStreamPlayer
var _engine_running := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 20240607

	for i in VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		_voices.append(player)

	_engine = AudioStreamPlayer.new()
	_engine.bus = "Master"
	_engine.volume_db = -16.0
	add_child(_engine)

	_build_library()


# ------------------------------------------------------------------- public
func play(sound_name: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if not _sounds.has(sound_name):
		return
	var player := _voices[_voice_index]
	_voice_index = (_voice_index + 1) % _voices.size()
	player.stream = _sounds[sound_name]
	player.pitch_scale = clampf(pitch, 0.1, 4.0)
	player.volume_db = volume_db
	player.play()


func start_engine() -> void:
	if _engine_running:
		return
	_engine_running = true
	_engine.stream = _sounds.get("engine")
	if _engine.stream != null:
		_engine.play()


func stop_engine() -> void:
	_engine_running = false
	_engine.stop()


func update_engine(speed_ratio: float, throttle: float) -> void:
	## speed_ratio 0..1, throttle 0..1 -- pitch aur volume dono ko chalata hai.
	if not _engine_running:
		return
	var r := clampf(speed_ratio, 0.0, 1.0)
	_engine.pitch_scale = 0.55 + r * 1.75
	_engine.volume_db = lerpf(-26.0, -10.0, clampf(r * 0.7 + throttle * 0.4, 0.0, 1.0))


# ------------------------------------------------------------------ library
func _build_library() -> void:
	# Coin: do chhoti bright blips
	var coin := _tone(880.0, 880.0, 0.06, Wave.SQUARE, 1.6, 0.30)
	_append(coin, _tone(1320.0, 1320.0, 0.11, Wave.SQUARE, 2.2, 0.26))
	_sounds["coin"] = _stream(coin)

	# Crash: shor ka dhamaka + neechay se thud
	var crash := _tone(300.0, 90.0, 0.30, Wave.NOISE, 2.6, 0.45)
	_mix_into(crash, _tone(140.0, 55.0, 0.30, Wave.SINE, 2.0, 0.40))
	_sounds["crash"] = _stream(crash)

	# UI
	_sounds["click"] = _stream(_tone(520.0, 520.0, 0.05, Wave.SQUARE, 2.5, 0.18))
	_sounds["select"] = _stream(_tone(420.0, 700.0, 0.09, Wave.TRI, 2.0, 0.22))

	# Countdown beep aur GO
	_sounds["beep"] = _stream(_tone(600.0, 600.0, 0.12, Wave.SINE, 1.8, 0.28))
	_sounds["go"] = _stream(_tone(700.0, 1100.0, 0.26, Wave.TRI, 1.4, 0.32))

	# Level clear: charhti hui arpeggio
	var level := PackedFloat32Array()
	for f in [660.0, 880.0, 1100.0, 1320.0]:
		_append(level, _tone(f, f, 0.10, Wave.TRI, 1.6, 0.26))
	_sounds["level"] = _stream(level)

	# Win
	var win := PackedFloat32Array()
	for f in [523.0, 659.0, 784.0, 1047.0, 1319.0]:
		_append(win, _tone(f, f, 0.13, Wave.SQUARE, 1.3, 0.24))
	_sounds["win"] = _stream(win)

	# Lose: utarti hui
	var lose := PackedFloat32Array()
	for f in [440.0, 370.0, 294.0, 220.0]:
		_append(lose, _tone(f, f, 0.18, Wave.SAW, 1.5, 0.24))
	_sounds["lose"] = _stream(lose)

	# Time kam reh gaya
	_sounds["tick"] = _stream(_tone(900.0, 900.0, 0.06, Wave.SQUARE, 3.0, 0.20))

	# Near miss: paas se guzarti gaari ki "sooon"
	var whoosh := _tone(260.0, 1500.0, 0.13, Wave.NOISE, 1.1, 0.26)
	_append(whoosh, _tone(1500.0, 220.0, 0.17, Wave.NOISE, 1.9, 0.22))
	_sounds["whoosh"] = _stream(whoosh)

	# Horn: do suron ka bhonpu
	var horn := _tone(330.0, 330.0, 0.34, Wave.SAW, 0.35, 0.22)
	_mix_into(horn, _tone(415.0, 415.0, 0.34, Wave.SAW, 0.35, 0.18))
	_sounds["horn"] = _stream(horn)

	# Engine: seamless loop ke liye poore cycles generate karte hain
	_sounds["engine"] = _stream(_engine_loop(), true)


func _engine_loop() -> PackedFloat32Array:
	var base_freq := 70.0
	var period := int(round(float(RATE) / base_freq))
	var cycles := 24
	var count := period * cycles
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		var phase := float(i) / float(period)
		var saw := fmod(phase, 1.0) * 2.0 - 1.0
		var sub := sin(fmod(phase * 0.5, 1.0) * TAU)
		var rough := sin(fmod(phase * 2.03, 1.0) * TAU) * 0.35
		out[i] = clampf((saw * 0.55 + sub * 0.35 + rough) * 0.45, -1.0, 1.0)
	return out


# ------------------------------------------------------------------- synth
func _wave_value(kind: int, phase: float) -> float:
	match kind:
		Wave.SINE:
			return sin(fmod(phase, 1.0) * TAU)
		Wave.SQUARE:
			return 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
		Wave.SAW:
			return fmod(phase, 1.0) * 2.0 - 1.0
		Wave.TRI:
			var p := fmod(phase, 1.0)
			return (1.0 - absf(p - 0.5) * 4.0) if p < 0.5 else (absf(p - 0.5) * 4.0 - 1.0)
		Wave.NOISE:
			return _rng.randf_range(-1.0, 1.0)
	return 0.0


func _tone(freq_start: float, freq_end: float, duration: float, kind: int, decay: float, amp: float) -> PackedFloat32Array:
	var count := maxi(1, int(RATE * duration))
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	var attack_samples := maxf(1.0, RATE * 0.003)
	for i in count:
		var t := float(i) / float(count)
		var freq := lerpf(freq_start, freq_end, t)
		phase += freq / float(RATE)
		var env := pow(1.0 - t, decay)
		var attack := minf(1.0, float(i) / attack_samples)
		out[i] = _wave_value(kind, phase) * env * attack * amp
	return out


func _append(target: PackedFloat32Array, extra: PackedFloat32Array) -> void:
	var start := target.size()
	target.resize(start + extra.size())
	for i in extra.size():
		target[start + i] = extra[i]


func _mix_into(target: PackedFloat32Array, extra: PackedFloat32Array) -> void:
	if extra.size() > target.size():
		target.resize(extra.size())
	for i in extra.size():
		target[i] = clampf(target[i] + extra[i], -1.0, 1.0)


func _stream(samples: PackedFloat32Array, looping: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	if looping:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = maxi(1, samples.size() - 1)
	return stream
