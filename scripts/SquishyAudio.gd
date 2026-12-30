extends Node
class_name SquishyAudio

## 3-Stage Dry-Crisp & Memory-Foam ASMR Audio Engine for 「脆皮捏捏屋」:
##   Stage A (100% ~ 65%): Crisp dry thin white-wax shell cracking ("咔嚓 / 咔哒")
##   Stage B ( 65% ~ 20%): Crushed wax flakes & floral-foam/packed-snow granular crunch ("咔滋 / 沙沙")
##   Stage C ( 20% ~  0%): Dry velvety slow-rising memory-foam & fine wax-powder compression
##                         (ZERO wet slime / frog croak resonances!)

const SFX_DIR := "res://assets/sfx/squishy"
const VOICE_POOL_SIZE := 14

var banks: Dictionary = {
	"a_light": [],
	"a_deep": [],
	"b_crunch": [],
	"b_rub": [],
	"c_squish": [],
	"c_rebound": [],
	"c_pat": [],
	"dip": [],
}

var _voices: Array[AudioStreamPlayer] = []
var _voice_cursor: int = 0
var _last_idx: Dictionary = {}
var _knead_cd: float = 0.0
var _press_cd: float = 0.0
var _rebound_cd: float = 0.0


func _ready() -> void:
	for _i in range(VOICE_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voices.append(p)
	_load_or_synthesize_banks()


func _process(delta: float) -> void:
	if _knead_cd > 0.0:
		_knead_cd = maxf(0.0, _knead_cd - delta)
	if _press_cd > 0.0:
		_press_cd = maxf(0.0, _press_cd - delta)
	if _rebound_cd > 0.0:
		_rebound_cd = maxf(0.0, _rebound_cd - delta)


func _try_load_bank(bank_key: String, prefix: String, count: int) -> void:
	var arr: Array = banks[bank_key]
	for i in range(count):
		for ext in ["wav", "ogg"]:
			var path := "%s/%s_%d.%s" % [SFX_DIR, prefix, i, ext]
			if ResourceLoader.exists(path):
				var st := load(path) as AudioStream
				if st != null:
					arr.append(st)
					break


func _load_or_synthesize_banks() -> void:
	_try_load_bank("a_light", "stage_a_light", 5)
	_try_load_bank("a_deep", "stage_a_deep", 5)
	_try_load_bank("b_crunch", "stage_b_crunch", 6)
	_try_load_bank("b_rub", "stage_b_rub", 5)
	_try_load_bank("c_squish", "stage_c_squish", 5)
	_try_load_bank("c_rebound", "stage_c_rebound", 4)
	_try_load_bank("c_pat", "stage_c_pat", 4)

	for ext in ["wav", "ogg"]:
		var dp := "%s/dip_coat.%s" % [SFX_DIR, ext]
		if ResourceLoader.exists(dp):
			var dst := load(dp) as AudioStream
			if dst != null:
				banks["dip"].append(dst)
				break

	if banks["a_light"].is_empty():
		banks["a_light"].append(_synth_dry_crackle(0.09, 3))
	if banks["a_deep"].is_empty():
		banks["a_deep"].append(_synth_dry_crackle(0.20, 8))
	if banks["b_crunch"].is_empty():
		banks["b_crunch"].append(_synth_dry_crackle(0.24, 14))
	if banks["b_rub"].is_empty():
		banks["b_rub"].append(_synth_dry_crackle(0.15, 9))
	if banks["c_squish"].is_empty():
		banks["c_squish"].append(_synth_airy_foam(0.26))
	if banks["c_rebound"].is_empty():
		banks["c_rebound"].append(_synth_airy_foam(0.34))
	if banks["c_pat"].is_empty():
		banks["c_pat"].append(_synth_airy_foam(0.14))
	if banks["dip"].is_empty():
		banks["dip"].append(_synth_airy_foam(0.45))


func _pick_stream(bank_key: String) -> AudioStream:
	var arr: Array = banks.get(bank_key, [])
	if arr.is_empty():
		return null
	if arr.size() == 1:
		return arr[0] as AudioStream
	var prev: int = int(_last_idx.get(bank_key, -1))
	var idx: int = randi() % arr.size()
	if idx == prev:
		idx = (idx + 1 + (randi() % maxi(1, arr.size() - 1))) % arr.size()
	_last_idx[bank_key] = idx
	return arr[idx] as AudioStream


func _fire(bank_key: String, base_db: float, pitch: float) -> void:
	if not SoundFX.is_sfx_audible():
		return
	var stream := _pick_stream(bank_key)
	if stream == null or _voices.is_empty():
		return
	var v: AudioStreamPlayer = _voices[_voice_cursor]
	_voice_cursor = (_voice_cursor + 1) % _voices.size()
	v.stream = stream
	v.volume_db = SoundFX.get_sfx_volume_db(base_db)
	# Keep pitch strictly near natural 1.0x (0.95..1.10) so real foley NEVER warps into weird animal/frog sounds!
	v.pitch_scale = clampf(pitch, 0.94, 1.12)
	v.play()


## Called on initial press, progressive hold-crush, or table press-down
func play_press(integrity: float, depth: float, vel: float = 0.5, cracked_amt: float = 0.05) -> void:
	if _press_cd > 0.0:
		return
	_press_cd = 0.075
	var d := clampf(depth, 0.05, 1.0)
	var v := clampf(vel, 0.0, 2.0)
	var jitter := randf_range(-0.04, 0.05)

	if cracked_amt > 0.025 and integrity >= 0.45:
		# Fresh wax shell cracking under finger!
		if d < 0.40 and v < 0.85:
			_fire("a_light", lerpf(-4.0, -0.4, d * 2.0), 1.02 + jitter)
		else:
			_fire("a_deep", lerpf(-2.2, 1.0, d), 1.00 + jitter)
	elif cracked_amt > 0.008:
		# Crushing broken wax flakes & floral-foam/snow cellular texture
		_fire("b_crunch", lerpf(-3.2, 0.5, d), 1.00 + jitter)
		if integrity < 0.45:
			_fire("c_squish", lerpf(-8.0, -3.5, d), 1.00 + jitter * 0.6)
	else:
		# Pure soft dry memory-foam & fine powder-wax compression
		_fire("c_squish", lerpf(-3.8, 0.4, d), 1.00 + jitter)


## Called continuously while holding & dragging/kneading across the squishy surface
func play_knead_grain(integrity: float, depth: float, vel: float, cracked_amt: float = 0.0) -> void:
	if vel < 0.12 or _knead_cd > 0.0:
		return
	var v_norm := clampf((vel - 0.10) / 1.60, 0.0, 1.0)
	var d := clampf(depth, 0.1, 1.0)
	var jitter := randf_range(-0.04, 0.05)

	if cracked_amt > 0.022 and integrity >= 0.50:
		_knead_cd = lerpf(0.16, 0.08, v_norm)
		var bk := "a_deep" if (d > 0.58 and randf() < 0.5) else "a_light"
		_fire(bk, lerpf(-4.2, 0.2, v_norm * 0.7 + d * 0.3), 1.01 + jitter)
	elif cracked_amt > 0.005:
		_knead_cd = lerpf(0.14, 0.06, v_norm)
		var bk_b := "b_rub" if randf() < 0.75 else "b_crunch"
		_fire(bk_b, lerpf(-4.8, 0.2, v_norm), 1.01 + jitter)
	else:
		_knead_cd = lerpf(0.22, 0.11, v_norm)
		_fire("c_squish", lerpf(-5.5, -1.0, v_norm * 0.65 + d * 0.35), 1.00 + jitter)


## Called on quick light tap / playful pat
func play_pat(integrity: float) -> void:
	var jitter := randf_range(-0.04, 0.05)
	_fire("c_pat", -2.2, 1.01 + jitter)
	if integrity >= 0.50:
		_fire("a_light", -4.2, 1.03 + jitter)
	elif integrity >= 0.18:
		_fire("b_rub", -6.0, 1.03 + jitter)


## Called when dropped from mid-air onto the desk mat!
func play_land(integrity: float, impact_spd: float, cracked_amt: float) -> void:
	var k := clampf(impact_spd / 4.5, 0.15, 1.0)
	var jitter := randf_range(-0.04, 0.04)
	_fire("c_pat", lerpf(-6.5, 0.5, k), 0.98 + jitter)
	if cracked_amt > 0.02:
		_fire("a_deep" if impact_spd > 2.8 else "b_crunch", lerpf(-4.5, 0.8, k), 1.00 + jitter)


## Called on release during slow-rebound recovery
func play_rebound(integrity: float, rebound_depth: float) -> void:
	if _rebound_cd > 0.0 or rebound_depth < 0.24:
		return
	_rebound_cd = .18
	var jitter := randf_range(-0.03, 0.04)
	var strength := clampf(rebound_depth, .25, 1.0)
	var db := lerpf(-9.2, -3.6, strength) - integrity * 1.2
	if strength > .75:
		_fire("c_pat", -9.6, .95 + jitter)
	_fire("c_rebound", db, 1.00 + jitter)


## Called when triggering 「重蘸白蜡」 re-dip restoration
func play_dip_restore() -> void:
	_fire("dip", -1.5, randf_range(0.98, 1.03))


## ============================================================================
## Clean Noise-Only Fallbacks (zero tonal/froggy sweeps)
## ============================================================================
func _make_wav(samples: PackedFloat32Array, rate: int = 22050) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(clampf(samples[i], -1.0, 1.0) * 32767.0), -32768, 32767)
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


func _synth_dry_crackle(dur: float, bursts: int) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(dur * 10000.0) + bursts * 97
	for _b in range(bursts):
		var i0 := rng.randi_range(20, maxi(30, n - 450))
		var amp := rng.randf_range(0.3, 0.85)
		var prev := 0.0
		for k in range(mini(380, n - i0)):
			var tt := float(k) / float(rate)
			var w := rng.randf_range(-1.0, 1.0)
			var hp := w - prev
			prev = w
			out[i0 + k] = clampf(out[i0 + k] + hp * exp(-tt * 380.0) * amp, -1.0, 1.0)
	return _make_wav(out, rate)


func _synth_airy_foam(dur: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(dur * 5000.0) + 13
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(maxi(1, n - 1))
		lp = lp * 0.78 + rng.randf_range(-1.0, 1.0) * 0.22
		out[i] = lp * sin(u * PI) * 0.45
	return _make_wav(out, rate)
