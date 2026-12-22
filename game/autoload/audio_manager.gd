extends Node

## 程序化战斗合成音效管理器（白盒阶段无需外部音频素材即可拥有清晰打击感与弹反金鸣）

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 12

var _sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var enabled: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		_players.append(p)

	# 预合成全套暗黑骑士核心战斗/移动音效
	_sounds["slash"] = _gen_slash(0.11, 520.0, 180.0)
	_sounds["slash_heavy"] = _gen_slash(0.16, 360.0, 110.0)
	_sounds["hit"] = _gen_hit(0.12, 165.0)
	_sounds["parry"] = _gen_parry_clang(0.42)
	_sounds["guard"] = _gen_guard_block(0.15)
	_sounds["posture_break"] = _gen_posture_break(0.45)
	_sounds["execute"] = _gen_execution(0.38)
	_sounds["crimson_warn"] = _gen_crimson_warning(0.24)
	_sounds["jump"] = _gen_tone_sweep(0.11, 210.0, 420.0, 0.35)
	_sounds["double_jump"] = _gen_tone_sweep(0.14, 340.0, 740.0, 0.36)
	_sounds["wall_jump"] = _gen_tone_sweep(0.12, 260.0, 560.0, 0.34)
	_sounds["footstep"] = _gen_hit(0.038, 125.0)
	_sounds["land"] = _gen_hit(0.06, 95.0)
	_sounds["land_heavy"] = _gen_hit(0.11, 72.0)
	_sounds["dash"] = _gen_slash(0.13, 820.0, 260.0)
	_sounds["hurt"] = _gen_tone_sweep(0.19, 175.0, 72.0, 0.55)
	_sounds["heal"] = _gen_chime(0.42, [440.0, 554.37, 659.25, 880.0])


func play(sound_name: String, pitch_variance: float = 0.06, volume_offset_db: float = 0.0) -> void:
	if not enabled or not _sounds.has(sound_name):
		return
	var player: AudioStreamPlayer = _players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % POOL_SIZE
	player.stream = _sounds[sound_name]
	player.pitch_scale = randf_range(1.0 - pitch_variance, 1.0 + pitch_variance)
	player.volume_db = -6.0 + volume_offset_db
	player.play()


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var s: int = clampi(int(samples[i] * 32767.0), -32768, 32767)
		bytes.encode_s16(i * 2, s)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _gen_parry_clang(duration: float) -> AudioStreamWAV:
	# 金属谐波群 + 瞬态锋利击打：清脆有力的 "锵——!"
	var count: int = int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var freqs: Array[float] = [1320.0, 2093.0, 2940.0, 4186.0, 5620.0]
	var weights: Array[float] = [0.32, 0.28, 0.22, 0.14, 0.09]
	for i in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 8.5)
		var sharp: float = exp(-t * 55.0) * (randf() * 2.0 - 1.0) * 0.45
		var val: float = sharp
		for k in freqs.size():
			var decay: float = exp(-t * (6.5 + k * 2.4))
			val += sin(TAU * freqs[k] * t) * weights[k] * decay
		buf[i] = clampf(val * (0.4 + 0.6 * env), -1.0, 1.0)
	return _make_wav(buf)


func _gen_guard_block(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 24.0)
		var tone: float = sin(TAU * 340.0 * t) * 0.45 + sin(TAU * 520.0 * t) * 0.25
		var noise: float = (randf() * 2.0 - 1.0) * exp(-t * 40.0) * 0.35
		buf[i] = clampf((tone + noise) * env, -1.0, 1.0)
	return _make_wav(buf)


func _gen_slash(duration: float, f_start: float, f_end: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var lp: float = 0.0
	for i in count:
		var frac: float = float(i) / float(count)
		var env: float = sin(frac * PI) * (1.0 - frac * 0.4)
		var cutoff: float = lerpf(f_start, f_end, frac) / float(SAMPLE_RATE)
		var noise: float = randf() * 2.0 - 1.0
		lp = lp + clampf(cutoff * 4.0, 0.02, 0.85) * (noise - lp)
		buf[i] = clampf(lp * env * 1.15, -1.0, 1.0)
	return _make_wav(buf)


func _gen_hit(duration: float, base_freq: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 28.0)
		var freq: float = base_freq * exp(-t * 10.0)
		var punch: float = sin(TAU * freq * t) * 0.75
		var crunch: float = (randf() * 2.0 - 1.0) * exp(-t * 48.0) * 0.45
		buf[i] = clampf((punch + crunch) * env, -1.0, 1.0)
	return _make_wav(buf)


func _gen_posture_break(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var sub: float = sin(TAU * (110.0 - t * 40.0) * t) * exp(-t * 5.0) * 0.65
		var crack: float = sin(TAU * 980.0 * t) * exp(-t * 16.0) * 0.35 + sin(TAU * 1560.0 * t) * exp(-t * 12.0) * 0.25
		buf[i] = clampf(sub + crack, -1.0, 1.0)
	return _make_wav(buf)


func _gen_execution(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var bass: float = sin(TAU * (135.0 * exp(-t * 4.0)) * t) * exp(-t * 6.0) * 0.8
		var ring: float = sin(TAU * 1850.0 * t) * exp(-t * 9.0) * 0.3
		var burst: float = (randf() * 2.0 - 1.0) * exp(-t * 25.0) * 0.45
		buf[i] = clampf(bass + ring + burst, -1.0, 1.0)
	return _make_wav(buf)


func _gen_crimson_warning(duration: float) -> AudioStreamWAV:
	# 危险红光技提示音：紧迫双脉冲尖鸣
	var count: int = int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var pulse: float = 1.0 if (t < 0.085 or (t > 0.115 and t < 0.22)) else 0.1
		var env: float = exp(-t * 6.5) * pulse
		var f: float = 920.0 if t < 0.11 else 1240.0
		var s: float = (sin(TAU * f * t) + 0.35 * sin(TAU * f * 1.5 * t)) * 0.42
		buf[i] = clampf(s * env, -1.0, 1.0)
	return _make_wav(buf)


func _gen_tone_sweep(duration: float, f0: float, f1: float, amp: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	var phase: float = 0.0
	for i in count:
		var frac: float = float(i) / float(count)
		var f: float = lerpf(f0, f1, frac)
		phase += TAU * f / float(SAMPLE_RATE)
		var env: float = sin(frac * PI)
		buf[i] = clampf(sin(phase) * env * amp, -1.0, 1.0)
	return _make_wav(buf)


func _gen_chime(duration: float, notes: Array[float]) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var buf := PackedFloat32Array()
	buf.resize(count)
	for i in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var val: float = 0.0
		for idx in notes.size():
			var start_t: float = idx * 0.055
			if t >= start_t:
				var dt: float = t - start_t
				val += sin(TAU * notes[idx] * dt) * exp(-dt * 8.0) * 0.24
		buf[i] = clampf(val, -1.0, 1.0)
	return _make_wav(buf)
