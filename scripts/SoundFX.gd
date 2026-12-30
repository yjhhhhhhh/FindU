extends Node
class_name SoundFX

const CONFIG_PATH := "user://save_progress.cfg"

static var instance: SoundFX = null

var muted: bool = false
var bgm_suppressed: bool = false
var bgm_volume: float = 0.75
var sfx_volume: float = 0.75
var bgm_player: AudioStreamPlayer
var bgm_base_db: float = -14.0
var current_bgm_theme: String = "forest"
var bgm_themes: Dictionary = {}
var ambient_player: AudioStreamPlayer
var ambient_active: bool = false
var ambient_base_db: float = -16.0
var hotpot_player: AudioStreamPlayer
var hotpot_active: bool = false
var hotpot_base_db: float = -17.0
var sfx_streams: Dictionary = {}


func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_audio_settings()
	_init_audio()


func _load_audio_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		muted = bool(cfg.get_value("audio", "muted", false))
		bgm_volume = clampf(float(cfg.get_value("audio", "bgm_volume", 0.75)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.75)), 0.0, 1.0)


func save_audio_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(CONFIG_PATH)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("audio", "bgm_volume", bgm_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.save(CONFIG_PATH)


func _init_audio() -> void:
	bgm_player = AudioStreamPlayer.new()
	bgm_themes["forest"] = _make_forest_bgm()
	bgm_player.stream = bgm_themes["forest"]
	add_child(bgm_player)
	_apply_bgm_volume()
	bgm_player.play()
	bgm_player.stream_paused = muted or bgm_volume <= 0.001

	sfx_streams["jump"] = _make_sweep(235.0, 455.0, 0.13, 0.44)
	sfx_streams["land"] = _make_thud(145.0, 68.0, 0.10, 0.42)
	sfx_streams["step"] = _make_step()
	sfx_streams["ui_click"] = _make_thud(640.0, 420.0, 0.055, 0.34)
	sfx_streams["ui_hover"] = _make_thud(860.0, 740.0, 0.032, 0.22)
	sfx_streams["mushroom"] = _make_arp([392.0, 523.25], 0.10, 0.42)
	sfx_streams["keepsake"] = _make_arp([440.0, 554.37, 659.25], 0.095, 0.48)
	sfx_streams["gate"] = _make_arp([293.66, 392.0, 493.88, 587.33], 0.088, 0.58)
	sfx_streams["bonk"] = _make_bonk()
	sfx_streams["frog_croak"] = _make_frog_croak()
	sfx_streams["sizzle"] = _make_sizzle()
	sfx_streams["warn"] = _make_sweep(580.0, 660.0, 0.13, 0.42)
	sfx_streams["angry"] = _make_sweep(380.0, 210.0, 0.22, 0.52)
	sfx_streams["victory"] = _make_arp([392.0, 493.88, 587.33, 783.99], 0.13, 0.75)
	sfx_streams["waterfall_hit"] = _make_waterfall_hit()
	sfx_streams["water_ring"] = _make_arp([587.33, 783.99, 1046.50, 1318.51], 0.055, 0.30)
	sfx_streams["pelican_call"] = _make_pelican_call()
	sfx_streams["big_splash"] = _make_big_splash()
	sfx_streams["wind_whoosh"] = _make_wind_whoosh()
	sfx_streams["bead_place"] = _make_bead_place()
	sfx_streams["quiz_pop"] = _make_arp([523.25, 659.25], 0.055, 0.22)
	sfx_streams["quiz_ok"] = _make_arp([587.33, 739.99, 880.0], 0.058, 0.28)
	sfx_streams["bead_scatter"] = _make_bead_scatter()
	sfx_streams["iron_steam"] = _make_iron_steam()
	sfx_streams["door_chime"] = _make_arp([1046.50, 1318.51, 1567.98, 2093.0], 0.085, 0.56)
	sfx_streams["dodge_dash"] = _make_dodge_dash()
	sfx_streams["dodge_graze"] = _make_arp([880.0, 1318.51], 0.028, 0.14)
	sfx_streams["dodge_warn"] = _make_thud(520.0, 440.0, 0.065, 0.24)
	sfx_streams["lime_smash"] = _make_lime_smash()
	sfx_streams["liquid_pour"] = _make_liquid_pour()
	sfx_streams["ice_shave"] = _make_ice_shave()
	sfx_streams["topping_pop"] = _make_topping_pop()
	sfx_streams["cream_pipe"] = _make_cream_pipe()
	sfx_streams["feast_fanfare"] = _make_arp([523.25, 659.25, 783.99, 1046.50, 1318.51], 0.075, 0.65)
	sfx_streams["swim_stroke"] = _make_swim_stroke()
	sfx_streams["swim_dash"] = _make_swim_dash()
	sfx_streams["water_slap"] = _make_water_slap()
	sfx_streams["bubble_pop"] = _make_bubble_pop()
	sfx_streams["spicy_burst"] = _make_spicy_burst()
	sfx_streams["ladle_whoosh"] = _make_ladle_whoosh()
	sfx_streams["ladle_scoop"] = _make_ladle_scoop()
	sfx_streams["mushroom_hat"] = _make_arp([523.25, 659.25, 783.99, 1046.50, 1318.51], 0.068, 0.52)
	sfx_streams["geyser_launch"] = _make_geyser_launch()
	sfx_streams["valve_ding"] = _make_arp([440.0, 659.25, 880.0], 0.055, 0.34)
	sfx_streams["meatball_boing"] = _make_meatball_boing()
	# Level 8: Custom mechanical keyboard thock + 8-bit retro Mario-style chiptune SFX
	sfx_streams["key_thock_down"] = _make_key_thock_down()
	sfx_streams["key_thock_up"] = _make_key_thock_up()
	sfx_streams["spark_zap"] = _make_spark_zap()
	sfx_streams["retro_jump"] = _make_retro_jump()
	sfx_streams["retro_coin"] = _make_retro_coin()
	sfx_streams["retro_brick"] = _make_retro_brick()
	sfx_streams["retro_heart_shoot"] = _make_retro_heart_shoot()
	sfx_streams["retro_stomp"] = _make_retro_stomp()
	sfx_streams["retro_checkpoint"] = _make_retro_checkpoint()
	sfx_streams["retro_hurt"] = _make_retro_hurt()
	sfx_streams["retro_flag_fanfare"] = _make_retro_flag_fanfare()
	sfx_streams["screen_break"] = _make_screen_break()
	sfx_streams["catch_hug"] = _make_catch_hug()
	# Our Home ("我们的家") cozy interior & Dachshund procedural SFX
	sfx_streams["door_open"] = _make_door_open()
	sfx_streams["dog_bark"] = _make_dog_bark()
	sfx_streams["dog_happy"] = _make_dog_happy()
	sfx_streams["dog_step"] = _make_dog_step()
	sfx_streams["toilet_flush"] = _make_toilet_flush()
	sfx_streams["switch_click"] = _make_switch_click()
	sfx_streams["pot_simmer"] = _make_pot_simmer()
	sfx_streams["ball_bounce"] = _make_ball_bounce()
	sfx_streams["cozy_hug"] = _make_arp([392.0, 493.88, 587.33, 739.99, 783.99], 0.072, 0.56)
	sfx_streams["win"] = sfx_streams["victory"]
	sfx_streams["shower_rush"] = _make_shower_rush()
	sfx_streams["fridge_open"] = _make_arp([523.25, 659.25, 783.99], 0.045, 0.18)
	sfx_streams["vinyl_spin"] = _make_arp([392.00, 493.88, 587.33, 783.99], 0.055, 0.28)

	ambient_player = AudioStreamPlayer.new()
	ambient_player.stream = _make_waterfall_loop()
	add_child(ambient_player)
	ambient_player.volume_db = -80.0

	hotpot_player = AudioStreamPlayer.new()
	hotpot_player.stream = _make_hotpot_boil_loop()
	add_child(hotpot_player)
	hotpot_player.volume_db = -80.0


func _apply_ambient_volume() -> void:
	if ambient_player:
		if not ambient_active or muted or sfx_volume <= 0.001:
			ambient_player.stream_paused = true
			ambient_player.volume_db = -80.0
		else:
			if not ambient_player.playing:
				ambient_player.play()
			ambient_player.stream_paused = false
			ambient_player.volume_db = ambient_base_db + linear_to_db(sfx_volume)
	if hotpot_player:
		if not hotpot_active or muted or sfx_volume <= 0.001:
			hotpot_player.stream_paused = true
			hotpot_player.volume_db = -80.0
		else:
			if not hotpot_player.playing:
				hotpot_player.play()
			hotpot_player.stream_paused = false
			hotpot_player.volume_db = hotpot_base_db + linear_to_db(sfx_volume)


static func start_hotpot_ambient() -> void:
	if instance == null:
		return
	instance.hotpot_active = true
	instance.hotpot_base_db = -16.5
	instance._apply_ambient_volume()


static func set_hotpot_intensity(spicy_factor: float) -> void:
	if instance == null or not instance.hotpot_player or not instance.hotpot_active:
		return
	var k := clampf(spicy_factor, 0.0, 1.0)
	instance.hotpot_base_db = lerpf(-22.5, -14.0, k)
	instance.hotpot_player.pitch_scale = lerpf(0.84, 1.14, k)
	instance._apply_ambient_volume()


static func stop_hotpot_ambient() -> void:
	if instance == null:
		return
	instance.hotpot_active = false
	if instance.hotpot_player:
		instance.hotpot_player.stop()
		instance.hotpot_player.pitch_scale = 1.0


static func start_waterfall_ambient() -> void:
	if instance == null:
		return
	instance.ambient_active = true
	instance.ambient_base_db = -17.0
	instance._apply_ambient_volume()


static func set_waterfall_intensity(intensity: float) -> void:
	if instance == null or not instance.ambient_player or not instance.ambient_active:
		return
	var k := clampf(intensity, 0.0, 1.0)
	instance.ambient_base_db = lerpf(-21.0, -12.5, k)
	instance.ambient_player.pitch_scale = lerpf(0.86, 1.18, k)
	instance._apply_ambient_volume()


static func stop_waterfall_ambient() -> void:
	if instance == null:
		return
	instance.ambient_active = false
	if instance.ambient_player:
		instance.ambient_player.stop()
		instance.ambient_player.pitch_scale = 1.0


func _apply_bgm_volume() -> void:
	if not bgm_player:
		return
	if muted or bgm_suppressed or bgm_volume <= 0.001:
		bgm_player.stream_paused = true
		bgm_player.volume_db = -80.0
	else:
		bgm_player.stream_paused = false
		bgm_player.volume_db = bgm_base_db + linear_to_db(bgm_volume)


func _get_bgm_stream(theme_name: String) -> AudioStreamWAV:
	if bgm_themes.has(theme_name):
		return bgm_themes[theme_name]
	var st: AudioStreamWAV
	match theme_name:
		"chase":
			st = _make_chase_bgm()
		"cozy_craft":
			st = _make_cozy_craft_bgm()
		"hotpot_festive":
			st = _make_hotpot_festive_bgm()
		"retro_8bit":
			st = _make_retro_8bit_bgm()
		"our_home":
			st = _make_our_home_bgm()
		_:
			st = _make_forest_bgm()
	bgm_themes[theme_name] = st
	return st


static func play_bgm_theme(theme_name: String, force_restart: bool = false) -> void:
	if instance == null or instance.bgm_player == null:
		return
	var target := theme_name if theme_name in ["forest", "chase", "cozy_craft", "hotpot_festive", "retro_8bit", "our_home"] else "forest"
	match target:
		"retro_8bit":
			instance.bgm_base_db = -17.5
		"chase":
			instance.bgm_base_db = -15.5
		"hotpot_festive":
			instance.bgm_base_db = -15.0
		_:
			instance.bgm_base_db = -14.0
	if not force_restart and instance.current_bgm_theme == target and instance.bgm_player.stream != null:
		if not instance.bgm_player.playing:
			instance.bgm_player.play()
		instance._apply_bgm_volume()
		return
	instance.current_bgm_theme = target
	instance.bgm_player.stream = instance._get_bgm_stream(target)
	instance.bgm_player.play()
	instance._apply_bgm_volume()


static func set_bgm_suppressed(suppressed: bool) -> void:
	if instance == null:
		return
	instance.bgm_suppressed = suppressed
	instance._apply_bgm_volume()


static func set_muted(m: bool) -> void:
	if instance == null:
		return
	instance.muted = m
	instance._apply_bgm_volume()
	instance._apply_ambient_volume()
	instance.save_audio_settings()


static func toggle_mute() -> bool:
	if instance == null:
		return false
	set_muted(not instance.muted)
	return instance.muted


static func set_bgm_volume(vol: float) -> void:
	if instance == null:
		return
	instance.bgm_volume = clampf(vol, 0.0, 1.0)
	instance._apply_bgm_volume()
	instance.save_audio_settings()


static func set_sfx_volume(vol: float) -> void:
	if instance == null:
		return
	instance.sfx_volume = clampf(vol, 0.0, 1.0)
	instance._apply_ambient_volume()
	instance.save_audio_settings()


static func get_sfx_volume_db(base_db: float = -6.0) -> float:
	if instance == null:
		return base_db
	if instance.muted or instance.sfx_volume <= 0.001:
		return -80.0
	return base_db + linear_to_db(instance.sfx_volume)


static func is_sfx_audible() -> bool:
	if instance == null:
		return true
	return (not instance.muted) and instance.sfx_volume > 0.001


static func play(sfx_name: String, vol_db: float = -7.0, pitch_scale: float = -1.0) -> void:
	if instance == null or not is_sfx_audible():
		return
	if not instance.sfx_streams.has(sfx_name):
		return
	var p := AudioStreamPlayer.new()
	p.stream = instance.sfx_streams[sfx_name]
	p.volume_db = get_sfx_volume_db(vol_db)
	# Pitch micro-randomization (gamedev-craft: prevents mechanical audio fatigue!)
	if pitch_scale > 0.0:
		p.pitch_scale = pitch_scale
	elif sfx_name in ["victory", "gate", "keepsake", "mushroom_hat", "valve_ding", "retro_coin", "retro_checkpoint", "retro_flag_fanfare", "catch_hug", "screen_break", "door_open", "cozy_hug"]:
		p.pitch_scale = randf_range(0.985, 1.02)
	elif sfx_name in ["mushroom", "key_thock_down", "key_thock_up", "dog_bark", "dog_happy", "dog_step", "ball_bounce"]:
		p.pitch_scale = randf_range(0.93, 1.09)
	else:
		p.pitch_scale = randf_range(0.91, 1.10)
	instance.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _make_wav(samples: PackedInt32Array, mix_rate: int = 22050, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		data.encode_s16(i * 2, clampi(samples[i], -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _make_forest_bgm() -> AudioStreamWAV:
	var rate := 22050
	var notes := [
		392.00, 493.88, 587.33, 493.88,
		440.00, 493.88, 659.25, 587.33,
		392.00, 493.88, 587.33, 783.99,
		659.25, 587.33, 493.88, 440.00,
	]
	var pads := [196.00, 220.00, 196.00, 146.83]  # G3 -> A3 -> G3 -> D3
	var step_dur := 0.50
	var total := int(float(rate) * step_dur * float(notes.size()))
	var buf := PackedInt32Array()
	buf.resize(total)

	for n_idx in range(notes.size()):
		var hz: float = notes[n_idx]
		var start_i := int(float(n_idx) * step_dur * float(rate))
		var note_len := int(1.05 * float(rate))
		for j in range(note_len):
			var idx := (start_i + j) % total
			var t := float(j) / float(rate)
			var attack := 0.5 - 0.5 * cos(PI * minf(1.0, t / 0.022))
			var env := attack * exp(-t * 3.4)
			var w := sin(TAU * hz * t) * 0.72 + sin(TAU * hz * 2.0 * t) * 0.14 * exp(-t * 7.5)
			if n_idx % 4 == 0:
				var pad_hz: float = pads[n_idx / 4]
				w += (sin(TAU * pad_hz * t) * 0.28 + sin(TAU * pad_hz * 1.5 * t) * 0.14) * exp(-t * 1.35)
			buf[idx] += int(w * env * 8600.0)
	return _make_wav(buf, rate, true)


func _make_chase_bgm() -> AudioStreamWAV:
	## Energetic marimba + bouncy bass + soft shaker loop for Autumn Fire, Waterfall & Dodge!
	var rate := 22050
	var mel := [
		587.33, 0.0, 698.46, 880.00, 783.99, 698.46, 659.25, 587.33,
		523.25, 0.0, 659.25, 783.99, 698.46, 659.25, 587.33, 523.25,
		466.16, 587.33, 698.46, 880.00, 783.99, 698.46, 659.25, 587.33,
		523.25, 587.33, 659.25, 698.46, 880.00, 783.99, 698.46, 587.33,
	]
	var bass := [146.83, 130.81, 116.54, 130.81]  # D3 -> C3 -> Bb2 -> C3
	var step_dur := 0.21
	var total := int(float(rate) * step_dur * float(mel.size()))
	var buf := PackedInt32Array()
	buf.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202634
	for s_idx in range(mel.size()):
		var start_i := int(float(s_idx) * step_dur * float(rate))
		var hz: float = mel[s_idx]
		if hz > 1.0:
			var m_len := int(0.32 * float(rate))
			for j in range(m_len):
				var idx := (start_i + j) % total
				var t := float(j) / float(rate)
				var env := minf(1.0, t / 0.008) * exp(-t * 9.5)
				var m := sin(TAU * hz * t) * 0.72 + sin(TAU * hz * 4.0 * t) * 0.16 * exp(-t * 28.0)
				buf[idx] += int(m * env * 8800.0)
		if s_idx % 2 == 0:
			var bhz: float = bass[(s_idx / 8) % bass.size()] * (1.0 if (s_idx % 4 == 0) else 1.5)
			var b_len := int(0.26 * float(rate))
			for j in range(b_len):
				var idx := (start_i + j) % total
				var t := float(j) / float(rate)
				var env := minf(1.0, t / 0.012) * exp(-t * 6.8)
				buf[idx] += int(_tri_wave(TAU * bhz * t) * env * 4600.0)
		elif s_idx % 2 == 1:
			var sh_len := int(0.032 * float(rate))
			for j in range(sh_len):
				var idx := (start_i + j) % total
				var u := float(j) / float(sh_len)
				buf[idx] += int(rng.randf_range(-1.0, 1.0) * (1.0 - u) * (1.0 - u) * 1800.0)
	return _make_wav(buf, rate, true)


func _make_cozy_craft_bgm() -> AudioStreamWAV:
	## Warm 3/4 Maj7 music-box & Rhodes waltz for Perler Workshop, Dessert Night & Keepsake Room!
	var rate := 22050
	var mel := [
		659.25, 587.33, 523.25, 440.00, 523.25, 659.25,
		698.46, 659.25, 587.33, 523.25, 587.33, 698.46,
		783.99, 698.46, 659.25, 587.33, 523.25, 659.25,
		587.33, 523.25, 493.88, 523.25, 587.33, 659.25,
	]
	var chords := [
		[174.61, 220.00, 261.63, 329.63],  # Fmaj7
		[146.83, 220.00, 261.63, 329.63],  # Dm9
		[130.81, 196.00, 246.94, 329.63],  # Cmaj7
		[196.00, 246.94, 293.66, 349.23],  # G7
	]
	var step_dur := 0.36
	var total := int(float(rate) * step_dur * float(mel.size()))
	var buf := PackedInt32Array()
	buf.resize(total)
	for n_idx in range(mel.size()):
		var start_i := int(float(n_idx) * step_dur * float(rate))
		var hz: float = mel[n_idx]
		var n_len := int(0.88 * float(rate))
		for j in range(n_len):
			var idx := (start_i + j) % total
			var t := float(j) / float(rate)
			var env := minf(1.0, t / 0.016) * exp(-t * 3.8)
			var bell := sin(TAU * hz * t) * 0.72 + sin(TAU * hz * 2.0 * t) * 0.16 * exp(-t * 9.0)
			buf[idx] += int(bell * env * 6600.0)
		if n_idx % 6 == 0:
			var ch: Array = chords[(n_idx / 6) % chords.size()]
			var c_len := int(2.05 * float(rate))
			for j in range(c_len):
				var idx := (start_i + j) % total
				var t := float(j) / float(rate)
				var env := minf(1.0, t / 0.08) * exp(-t * 1.45)
				var p := 0.0
				for chz in ch:
					p += sin(TAU * float(chz) * t)
				buf[idx] += int((p / float(ch.size())) * env * 4400.0)
	return _make_wav(buf, rate, true)


func _make_hotpot_festive_bgm() -> AudioStreamWAV:
	## Bouncy pentatonic pizzicato + cheerful bouncy bass for Boiling Yin-Yang Hotpot!
	var rate := 22050
	var mel := [
		523.25, 659.25, 783.99, 659.25, 880.00, 783.99, 659.25, 587.33,
		523.25, 587.33, 659.25, 783.99, 880.00, 1046.50, 880.00, 783.99,
		659.25, 783.99, 880.00, 783.99, 659.25, 587.33, 523.25, 440.00,
		523.25, 587.33, 659.25, 880.00, 783.99, 659.25, 587.33, 523.25,
	]
	var step_dur := 0.24
	var total := int(float(rate) * step_dur * float(mel.size()))
	var buf := PackedInt32Array()
	buf.resize(total)
	for s_idx in range(mel.size()):
		var start_i := int(float(s_idx) * step_dur * float(rate))
		var hz: float = mel[s_idx]
		var n_len := int(0.34 * float(rate))
		for j in range(n_len):
			var idx := (start_i + j) % total
			var t := float(j) / float(rate)
			var env := minf(1.0, t / 0.008) * exp(-t * 7.8)
			var w := sin(TAU * hz * t) * 0.68 + _tri_wave(TAU * hz * t) * 0.24
			buf[idx] += int(w * env * 8000.0)
		if s_idx % 2 == 0:
			var bhz := 130.81 if (s_idx % 8 < 4) else 196.00
			if s_idx >= 16 and s_idx < 24:
				bhz = 164.81 if (s_idx % 4 == 0) else 110.00
			var b_len := int(0.28 * float(rate))
			for j in range(b_len):
				var idx := (start_i + j) % total
				var t := float(j) / float(rate)
				var env := minf(1.0, t / 0.010) * exp(-t * 6.2)
				buf[idx] += int(sin(TAU * bhz * t) * env * 5200.0)
	return _make_wav(buf, rate, true)


func _make_retro_8bit_bgm() -> AudioStreamWAV:
	## Upbeat cheerful Famicom-style chiptune melody + triangle bass + arpeggio sparkles!
	var rate := 22050
	var mel := [
		659.25, 659.25, 0.0, 659.25, 0.0, 523.25, 659.25, 0.0,
		783.99, 0.0, 0.0, 0.0, 392.00, 0.0, 0.0, 0.0,
		523.25, 0.0, 0.0, 392.00, 0.0, 0.0, 329.63, 0.0,
		440.00, 0.0, 493.88, 0.0, 466.16, 440.00, 0.0, 392.00,
	]
	var bass := [
		196.00, 196.00, 261.63, 196.00, 164.81, 164.81, 196.00, 246.94,
		196.00, 146.83, 164.81, 196.00, 130.81, 130.81, 146.83, 164.81,
	]
	var step_dur := 0.18
	var total := int(float(rate) * step_dur * float(mel.size()))
	var buf := PackedInt32Array()
	buf.resize(total)
	for s_idx in range(mel.size()):
		var start_i := int(float(s_idx) * step_dur * float(rate))
		var hz: float = mel[s_idx]
		if hz > 1.0:
			var n_len := int(0.165 * float(rate))
			var ph := 0.0
			for j in range(n_len):
				var idx := (start_i + j) % total
				var t := float(j) / float(rate)
				ph += TAU * hz / float(rate)
				var env := minf(1.0, t / 0.006) * exp(-t * 7.2)
				buf[idx] += int(_pulse_wave(ph, 0.25) * env * 6400.0)
		if s_idx % 2 == 0:
			var bhz: float = bass[(s_idx / 2) % bass.size()]
			var b_len := int(0.32 * float(rate))
			for j in range(b_len):
				var idx := (start_i + j) % total
				var t := float(j) / float(rate)
				var env := minf(1.0, t / 0.010) * exp(-t * 4.8)
				buf[idx] += int(_tri_wave(TAU * bhz * t) * env * 5800.0)
	return _make_wav(buf, rate, true)


func _make_our_home_bgm() -> AudioStreamWAV:
	## Tender acoustic fingerpicked guitar + delicate music-box bell theme for Our Home!
	var rate := 22050
	var arp_seq := [
		261.63, 329.63, 392.00, 523.25, 392.00, 329.63,  # Cmaj
		220.00, 261.63, 329.63, 440.00, 329.63, 261.63,  # Am
		174.61, 220.00, 261.63, 349.23, 261.63, 220.00,  # Fmaj
		196.00, 246.94, 293.66, 392.00, 293.66, 246.94,  # G
	]
	var top_mel := {0: 659.25, 3: 783.99, 6: 659.25, 9: 523.25, 12: 587.33, 15: 659.25, 18: 587.33, 21: 493.88}
	var step_dur := 0.42
	var total := int(float(rate) * step_dur * float(arp_seq.size()))
	var buf := PackedInt32Array()
	buf.resize(total)
	for s_idx in range(arp_seq.size()):
		var start_i := int(float(s_idx) * step_dur * float(rate))
		var hz: float = arp_seq[s_idx]
		var g_len := int(1.25 * float(rate))
		for j in range(g_len):
			var idx := (start_i + j) % total
			var t := float(j) / float(rate)
			var env := minf(1.0, t / 0.014) * exp(-t * 2.9)
			var pluck := sin(TAU * hz * t) * 0.68 + sin(TAU * hz * 2.0 * t) * 0.18 * exp(-t * 6.5) + sin(TAU * hz * 3.0 * t) * 0.06 * exp(-t * 14.0)
			buf[idx] += int(pluck * env * 5800.0)
		if top_mel.has(s_idx):
			var thz: float = float(top_mel[s_idx])
			var t_len := int(1.10 * float(rate))
			for j in range(t_len):
				var idx := (start_i + j) % total
				var t := float(j) / float(rate)
				var env := minf(1.0, t / 0.020) * exp(-t * 2.5)
				buf[idx] += int((sin(TAU * thz * t) * 0.78 + sin(TAU * thz * 2.0 * t) * 0.12 * exp(-t * 8.0)) * env * 5200.0)
	return _make_wav(buf, rate, true)


func _make_shower_rush() -> AudioStreamWAV:
	## Soft shimmering bathroom rainfall shower spray!
	var rate := 22050
	var n := int(float(rate) * 0.65)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9090
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var w := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, w, 0.28)
		var shimmer := (w - lp * 0.45) * sin(u * PI)
		buf[i] = int(clampf(shimmer * 11000.0, -28000.0, 28000.0))
	return _make_wav(buf, rate)


func _make_sweep(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * dur)
	var buf := PackedInt32Array()
	buf.resize(n)
	var phase := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(f0, f1, pow(u, 0.72))
		phase += TAU * f / float(rate)
		var env := minf(1.0, u / 0.10) * pow(1.0 - u, 1.35)
		buf[i] = int(sin(phase) * env * gain * 20000.0)
	return _make_wav(buf, rate)



func _make_thud(f0: float, f1: float, dur: float, gain: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * dur)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(f0, f1, pow(u, 0.55))
		ph += TAU * f / float(rate)
		var env := exp(-u * 6.2) * (1.0 - u)
		buf[i] = int(sin(ph) * env * gain * 19000.0)
	return _make_wav(buf, rate)



func _make_step() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.055)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 109
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph += TAU * lerpf(190.0, 95.0, u) / float(rate)
		var env := minf(1.0, u / 0.12) * exp(-u * 5.8)
		var moss := sin(ph) * 0.65 + rng.randf_range(-1.0, 1.0) * 0.35
		buf[i] = int(moss * env * 12000.0)
	return _make_wav(buf, rate)



func _make_arp(freqs: Array, step_s: float, tail_s: float) -> AudioStreamWAV:
	var rate := 22050
	var total := int(float(rate) * (step_s * float(freqs.size() - 1) + tail_s))
	var buf := PackedInt32Array()
	buf.resize(total)
	for k in range(freqs.size()):
		var hz: float = float(freqs[k])
		var s0 := int(float(k) * step_s * float(rate))
		var len_i := int(tail_s * float(rate))
		for j in range(len_i):
			if s0 + j >= total:
				break
			var t := float(j) / float(rate)
			var attack := 0.5 - 0.5 * cos(PI * minf(1.0, t / 0.020))
			var fade_out := minf(1.0, float(len_i - j) / (0.05 * float(rate)))
			var env := attack * exp(-t * 4.8) * fade_out
			var w := sin(TAU * hz * t) * 0.85 + sin(TAU * hz * 2.0 * t) * 0.12 * exp(-t * 9.0)
			buf[s0 + j] += int(w * env * 13000.0)
	return _make_wav(buf, rate)



func _make_bonk() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.20)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(340.0, 125.0, pow(u, 0.45))
		ph += TAU * f / float(rate)
		var env := exp(-u * 6.5)
		buf[i] = int(sin(ph) * env * 19500.0)
	return _make_wav(buf, rate)



func _make_frog_croak() -> AudioStreamWAV:
	var rate := 22050
	var buf := PackedInt32Array()
	buf.resize(int(rate * .49))
	# Two separate throat pulses. Let the attack transient pass before the first call.
	for call_idx in 2:
		var offset := int(rate * (.048 + .218 * call_idx))
		var n := int(rate * (.166 if call_idx == 0 else .207))
		var ph := 0.0
		var formant := 0.0
		for i in n:
			var t := float(i) / rate
			var u := float(i) / n
			var jaw := sin(PI * pow(u, .62))
			var trill := sin(TAU * (32.0 - 6.0 * u) * t)
			var pitch := 254.0 + 144.0 * jaw - 78.0 * u + 18.0 * trill
			ph += TAU * pitch * (1.08 if call_idx == 0 else .92) / rate
			formant += TAU * (606.0 + 440.0 * jaw + 37.0 * trill) / rate
			var env := smoothstep(0.0, .10, u) * (1.0 - smoothstep(.54, 1.0, u)) * (.76 + .24 * trill)
			var voice := .51 * sin(ph + .55 * sin(ph)) + .34 * sin(formant + .72 * sin(ph)) + .15 * sin(ph * 2.0)
			buf[offset+i] = int(31000.0 * env * voice)
	return _make_wav(buf, rate)



func _make_sizzle() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.35)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(n):
		var u := float(i) / float(n)
		var env := minf(1.0, u / 0.06) * exp(-u * 4.5)
		buf[i] = int(rng.randf_range(-1.0, 1.0) * env * 11000.0)
	return _make_wav(buf, rate)



func _make_waterfall_loop() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 2.0)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40404
	var lp1 := 0.0
	var lp2 := 0.0
	var raw: Array[float] = []
	raw.resize(n)
	for i in range(n):
		var w := rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, w, 0.14)
		lp2 = lerpf(lp2, lp1, 0.05)
		raw[i] = lp2 * 0.65 + (lp1 - lp2) * 0.55 + w * 0.08
	var xfade := int(float(rate) * 0.12)
	for i in range(xfade):
		var t := float(i) / float(xfade)
		raw[i] = lerpf(raw[n - xfade + i], raw[i], t)
	for i in range(n):
		var mod := 0.90 + 0.10 * sin(TAU * float(i) / float(n) * 2.0)
		buf[i] = int(clampf(raw[i] * mod * 11500.0, -30000.0, 30000.0))
	return _make_wav(buf, rate, true)


func _make_waterfall_hit() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.28)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 771
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph += TAU * lerpf(165.0, 58.0, pow(u, 0.5)) / float(rate)
		var thud := sin(ph) * exp(-u * 8.5) * 0.72
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.24)
		var splash := lp * minf(1.0, u / 0.08) * exp(-u * 4.8) * 0.52
		buf[i] = int((thud + splash) * 22000.0)
	return _make_wav(buf, rate)



func _make_pelican_call() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.42)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph1 := 0.0
	var ph2 := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var t := float(i) / float(rate)
		var f := 155.0 + 95.0 * sin(u * PI) - 30.0 * u
		ph1 += TAU * f / float(rate)
		ph2 += TAU * (f * 2.45) / float(rate)
		var rasp := 0.55 + 0.45 * sin(TAU * 28.0 * t)
		var env := minf(1.0, u / 0.08) * pow(1.0 - u, 0.72) * rasp
		var w := sin(ph1 + 0.9 * sin(ph1 * 0.5)) * 0.58 + sin(ph2) * 0.34
		buf[i] = int(w * env * 19500.0)
	return _make_wav(buf, rate)



func _make_big_splash() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.85)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph += TAU * lerpf(135.0, 44.0, pow(u, 0.4)) / float(rate)
		var plunge := sin(ph) * exp(-u * 9.0) * 0.68
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), lerpf(0.32, 0.12, u))
		var foam := lp * minf(1.0, u / 0.05) * exp(-u * 2.8) * 0.65
		buf[i] = int((plunge + foam) * 23500.0)
	return _make_wav(buf, rate)



func _make_wind_whoosh() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.30)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 313
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), lerpf(0.10, 0.28, sin(u * PI)))
		var env := sin(u * PI) * 0.9
		buf[i] = int(lp * env * 15000.0)
	return _make_wav(buf, rate)



func _make_bead_place() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.068)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph1 := 0.0
	var ph2 := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph1 += TAU * lerpf(920.0, 480.0, pow(u, 0.45)) / float(rate)
		ph2 += TAU * lerpf(1850.0, 1120.0, u) / float(rate)
		var env := minf(1.0, u / 0.04) * exp(-u * 9.5)
		var w := sin(ph1) * 0.65 + sin(ph2) * 0.35 * exp(-u * 14.0)
		buf[i] = int(w * env * 17500.0)
	return _make_wav(buf, rate)



func _make_bead_scatter() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.48
	var n := int(float(rate) * dur)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 50505
	# Low table shake thump + 11 crisp plastic bead clatters scattered across 0.45s
	for i in range(int(float(rate) * 0.14)):
		var u := float(i) / (float(rate) * 0.14)
		buf[i] += int(sin(TAU * lerpf(150.0, 58.0, u) * (float(i) / float(rate))) * exp(-u * 7.5) * 14000.0)
	for k in range(11):
		var start_i := int(rng.randf_range(0.02, 0.38) * float(rate))
		var click_len := int(0.036 * float(rate))
		var f0 := rng.randf_range(950.0, 2100.0)
		var amp := rng.randf_range(7500.0, 14500.0) * (1.0 - float(k) * 0.04)
		var ph := 0.0
		for j in range(click_len):
			if start_i + j >= n:
				break
			var u := float(j) / float(click_len)
			ph += TAU * lerpf(f0, f0 * 0.68, u) / float(rate)
			buf[start_i + j] += int(sin(ph) * exp(-u * 11.0) * amp)
	return _make_wav(buf, rate)



func _make_iron_steam() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.32)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 818
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var w := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, w, 0.35)
		var hp := w - lp * 0.65
		var env := sin(u * PI) * 0.85
		buf[i] = int(hp * env * 10500.0)
	return _make_wav(buf, rate)



func _make_dodge_dash() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.16)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 616
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph += TAU * lerpf(560.0, 210.0, pow(u, 0.55)) / float(rate)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.26)
		var env := minf(1.0, u / 0.08) * exp(-u * 4.8)
		var w := sin(ph) * 0.45 + lp * 0.55
		buf[i] = int(w * env * 16500.0)
	return _make_wav(buf, rate)



func _make_lime_smash() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.14)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 601
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph += TAU * lerpf(260.0, 82.0, pow(u, 0.48)) / float(rate)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.32)
		var env_t := minf(1.0, u / 0.05) * exp(-u * 7.2)
		var env_s := minf(1.0, u / 0.08) * exp(-u * 5.2)
		var w := sin(ph) * env_t * 0.65 + lp * env_s * 0.42
		buf[i] = int(w * 20000.0)
	return _make_wav(buf, rate)



func _make_liquid_pour() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.22)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 602
	var lp := 0.0
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var t := float(i) / float(rate)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.24)
		var bub_f := 420.0 + 180.0 * sin(TAU * 14.0 * t)
		ph += TAU * bub_f / float(rate)
		var env := sin(u * PI) * 0.88
		var w := lp * 0.55 + sin(ph) * 0.35 * (0.5 + 0.5 * sin(TAU * 22.0 * t))
		buf[i] = int(w * env * 13500.0)
	return _make_wav(buf, rate)



func _make_ice_shave() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.16)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 603
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var w := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, w, 0.28)
		var hp := w - lp * 0.72
		var env := sin(u * PI) * 0.90
		buf[i] = int(hp * env * 13000.0)
	return _make_wav(buf, rate)



func _make_topping_pop() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.095)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(420.0, 860.0, pow(u, 0.42))
		ph += TAU * f / float(rate)
		var env := minf(1.0, u / 0.08) * exp(-u * 7.8)
		buf[i] = int(sin(ph) * env * 18500.0)
	return _make_wav(buf, rate)



func _make_cream_pipe() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.18)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 605
	var lp1 := 0.0
	var lp2 := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var w := rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, w, 0.22)
		lp2 = lerpf(lp2, lp1, 0.10)
		var env := sin(u * PI) * 0.85
		buf[i] = int((lp1 - lp2 * 0.5) * env * 12500.0)
	return _make_wav(buf, rate)



func _make_hotpot_boil_loop() -> AudioStreamWAV:
	## Rich looping simmering hotpot broth: warm low-mid liquid simmer + scattered soft "gudu" bubble pops!
	var rate := 22050
	var dur := 2.4
	var n := int(float(rate) * dur)
	var raw: Array[float] = []
	raw.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 70707
	var lp1 := 0.0
	var lp2 := 0.0
	for i in range(n):
		var w := rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, w, 0.16)
		lp2 = lerpf(lp2, lp1, 0.045)
		raw[i] = (lp2 * 0.55 + (lp1 - lp2) * 0.42) * 0.55

	# Sprinkle 26 organic simmering "gudu" broth bubbles across the loop
	for _b in range(26):
		var start_i := rng.randi_range(0, n - 1)
		var b_dur := rng.randf_range(0.055, 0.115)
		var b_len := int(b_dur * float(rate))
		var f0 := rng.randf_range(160.0, 310.0)
		var f1 := f0 * rng.randf_range(1.65, 2.35)
		var amp := rng.randf_range(0.18, 0.42)
		var ph := 0.0
		for j in range(b_len):
			var idx := (start_i + j) % n
			var u := float(j) / float(b_len)
			ph += TAU * lerpf(f0, f1, pow(u, 0.65)) / float(rate)
			var env := sin(u * PI) * exp(-u * 1.8)
			raw[idx] += sin(ph) * env * amp

	var xfade := int(float(rate) * 0.14)
	for i in range(xfade):
		var t := float(i) / float(xfade)
		raw[i] = lerpf(raw[n - xfade + i], raw[i], t)

	var buf := PackedInt32Array()
	buf.resize(n)
	for i in range(n):
		buf[i] = int(clampf(raw[i] * 13000.0, -30000.0, 30000.0))
	return _make_wav(buf, rate, true)


func _make_swim_stroke() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.13)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 711
	var lp := 0.0
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), lerpf(0.28, 0.12, u))
		ph += TAU * lerpf(240.0, 120.0, u) / float(rate)
		var env := sin(u * PI) * pow(1.0 - u, 0.55)
		buf[i] = int((lp * 0.68 + sin(ph) * 0.32) * env * 14500.0)
	return _make_wav(buf, rate)



func _make_swim_dash() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.24)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 712
	var lp := 0.0
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), lerpf(0.36, 0.14, u))
		ph += TAU * lerpf(210.0, 540.0, pow(u, 0.58)) / float(rate)
		var env := minf(1.0, u / 0.08) * exp(-u * 3.8)
		buf[i] = int((lp * 0.58 + sin(ph) * 0.42) * env * 19000.0)
	return _make_wav(buf, rate)



func _make_water_slap() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.16)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 713
	var lp := 0.0
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.38)
		ph += TAU * lerpf(320.0, 110.0, pow(u, 0.45)) / float(rate)
		var env := minf(1.0, u / 0.04) * exp(-u * 6.4)
		buf[i] = int((lp * 0.62 + sin(ph) * 0.48) * env * 19500.0)
	return _make_wav(buf, rate)



func _make_bubble_pop() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.26)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 714
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(115.0, 440.0, pow(minf(1.0, u * 2.2), 0.65))
		ph += TAU * f / float(rate)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.34)
		var pop_env := minf(1.0, u / 0.06) * exp(-u * 8.0)
		var hiss_env := smoothstep(0.12, 0.28, u) * exp(-(u - 0.12) * 5.2)
		var w := sin(ph) * pop_env * 0.72 + lp * hiss_env * 0.52
		buf[i] = int(w * 21000.0)
	return _make_wav(buf, rate)



func _make_spicy_burst() -> AudioStreamWAV:
	## Comic spicy overheat: rising kettle-steam whistle + fiery chili whoosh!
	var rate := 22050
	var n := int(float(rate) * 0.48)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 715
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var t := float(i) / float(rate)
		var f := lerpf(420.0, 1180.0, pow(u, 0.52)) + sin(TAU * 22.0 * t) * 55.0
		ph += TAU * f / float(rate)
		var raw := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.25)
		var hp := raw - lp * 0.65
		var whistle_e := minf(1.0, u / 0.08) * exp(-u * 3.4)
		var steam_e := minf(1.0, u / 0.12) * pow(1.0 - u, 1.1)
		buf[i] = int((sin(ph) * whistle_e * 0.52 + hp * steam_e * 0.56) * 18500.0)
	return _make_wav(buf, rate)



func _make_ladle_whoosh() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.44)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 716
	var lp := 0.0
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), lerpf(0.08, 0.34, u))
		ph += TAU * lerpf(520.0, 170.0, pow(u, 0.72)) / float(rate)
		var env := sin(u * PI) * 0.92
		buf[i] = int((lp * 0.62 + sin(ph) * 0.38) * env * 17000.0)
	return _make_wav(buf, rate)



func _make_ladle_scoop() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.42)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 717
	var ph_lo := 0.0
	var ph_met := 0.0
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph_lo += TAU * lerpf(145.0, 52.0, pow(u, 0.45)) / float(rate)
		ph_met += TAU * lerpf(780.0, 620.0, u) / float(rate)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), lerpf(0.35, 0.14, u))
		var th := sin(ph_lo) * exp(-u * 7.5) * 0.65
		var clink := sin(ph_met) * exp(-u * 12.0) * 0.26
		var splash := lp * minf(1.0, u / 0.05) * exp(-u * 3.4) * 0.62
		buf[i] = int((th + clink + splash) * 21500.0)
	return _make_wav(buf, rate)



func _make_geyser_launch() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.60)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 718
	var ph := 0.0
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph += TAU * lerpf(160.0, 760.0, pow(u, 0.62)) / float(rate)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), lerpf(0.18, 0.42, sin(u * PI)))
		var env := minf(1.0, u / 0.06) * pow(1.0 - u, 0.82)
		buf[i] = int((sin(ph) * 0.46 + lp * 0.58) * env * 21000.0)
	return _make_wav(buf, rate)



func _make_meatball_boing() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.24)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var t := float(i) / float(rate)
		var f := lerpf(175.0, 480.0, pow(u, 0.48)) + sin(TAU * 28.0 * t) * 42.0 * (1.0 - u)
		ph += TAU * f / float(rate)
		var env := minf(1.0, u / 0.05) * exp(-u * 4.5)
		buf[i] = int(sin(ph) * env * 19500.0)
	return _make_wav(buf, rate)



func _pulse_wave(phase_rad: float, duty: float = 0.25) -> float:
	var frac := fposmod(phase_rad / TAU, 1.0)
	return 1.0 if frac < duty else -1.0


func _tri_wave(phase_rad: float) -> float:
	var frac := fposmod(phase_rad / TAU, 1.0)
	return 4.0 * absf(frac - 0.5) - 1.0


func _make_key_thock_down() -> AudioStreamWAV:
	# Authentic PBT custom mechanical switch: crisp tactile leaf click + warm hollow thock body
	var rate := 22050
	var n := int(float(rate) * 0.095)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 801
	var ph_body := 0.0
	var ph_click := 0.0
	var ph_sub := 0.0
	var lp := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph_body += TAU * lerpf(320.0, 142.0, pow(u, 0.42)) / float(rate)
		ph_sub += TAU * lerpf(165.0, 88.0, pow(u, 0.55)) / float(rate)
		ph_click += TAU * lerpf(2450.0, 1380.0, pow(u, 0.35)) / float(rate)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.45)
		var click_env := exp(-u * 52.0) * 0.48
		var body_env := minf(1.0, u / 0.03) * exp(-u * 13.5) * 0.78
		var sub_env := minf(1.0, u / 0.05) * exp(-u * 9.5) * 0.45
		var s := sin(ph_body) * body_env + sin(ph_sub) * sub_env + (sin(ph_click) * 0.55 + lp * 0.45) * click_env
		buf[i] = int(clampf(s, -1.0, 1.0) * 23500.0)
	return _make_wav(buf, rate)


func _make_key_thock_up() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.048)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph += TAU * lerpf(640.0, 360.0, pow(u, 0.5)) / float(rate)
		var env := minf(1.0, u / 0.06) * exp(-u * 18.0)
		buf[i] = int(sin(ph) * env * 14500.0)
	return _make_wav(buf, rate)


func _make_spark_zap() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.24)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 803
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(1450.0, 420.0, u) + (280.0 if (i / 180) % 2 == 0 else -180.0)
		ph += TAU * f / float(rate)
		var nz := rng.randf_range(-1.0, 1.0) * 0.28
		var env := minf(1.0, u / 0.04) * exp(-u * 4.8)
		buf[i] = int((_pulse_wave(ph, 0.25) * 0.55 + nz) * env * 15500.0)
	return _make_wav(buf, rate)


func _make_retro_jump() -> AudioStreamWAV:
	# Iconic crisp 8-bit upward square-wave jump
	var rate := 22050
	var n := int(float(rate) * 0.165)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(220.0, 640.0, pow(u, 0.72))
		ph += TAU * f / float(rate)
		var env := minf(1.0, u / 0.04) * (1.0 - pow(u, 2.2))
		buf[i] = int((_pulse_wave(ph, 0.25) * 0.68 + _tri_wave(ph * 0.5) * 0.26) * env * 14500.0)
	return _make_wav(buf, rate)


func _make_retro_coin() -> AudioStreamWAV:
	# Classic 8-bit 2-note B5 -> E6 chime
	var rate := 22050
	var n := int(float(rate) * 0.30)
	var buf := PackedInt32Array()
	buf.resize(n)
	var split := int(float(rate) * 0.072)
	var ph := 0.0
	for i in range(n):
		var is_second := i >= split
		var f := 1318.51 if is_second else 987.77
		ph += TAU * f / float(rate)
		var local_u := float(i - (split if is_second else 0)) / float((n - split) if is_second else split)
		var env := minf(1.0, local_u / 0.04) * (exp(-local_u * 3.8) if is_second else 0.92)
		buf[i] = int((_pulse_wave(ph, 0.25) * 0.62 + sin(ph) * 0.32) * env * 14500.0)
	return _make_wav(buf, rate)


func _make_retro_brick() -> AudioStreamWAV:
	# Solid block bump + sparkly 8-bit ?-block chime
	var rate := 22050
	var n := int(float(rate) * 0.28)
	var buf := PackedInt32Array()
	buf.resize(n)
	var notes := [523.25, 659.25, 783.99, 1046.50]
	var step := int(float(rate) * 0.052)
	var ph := 0.0
	var ph_bump := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph_bump += TAU * lerpf(190.0, 92.0, minf(1.0, u * 4.0)) / float(rate)
		var bump := sin(ph_bump) * exp(-u * 18.0) * 0.65
		var idx := mini(notes.size() - 1, i / maxi(1, step))
		ph += TAU * float(notes[idx]) / float(rate)
		var arp_env := minf(1.0, u / 0.05) * exp(-u * 3.6) * 0.56
		buf[i] = int(clampf(bump + _pulse_wave(ph, 0.25) * arp_env, -1.0, 1.0) * 16500.0)
	return _make_wav(buf, rate)


func _make_retro_heart_shoot() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.14)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(680.0, 1340.0, u) if u < 0.45 else lerpf(1340.0, 880.0, (u - 0.45) / 0.55)
		ph += TAU * f / float(rate)
		var env := minf(1.0, u / 0.05) * exp(-u * 5.2)
		buf[i] = int((_pulse_wave(ph, 0.25) * 0.62 + sin(ph) * 0.34) * env * 14500.0)
	return _make_wav(buf, rate)


func _make_retro_stomp() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.18)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(460.0, 165.0, u * 2.2) if u < 0.45 else lerpf(320.0, 740.0, (u - 0.45) / 0.55)
		ph += TAU * f / float(rate)
		var env := minf(1.0, u / 0.04) * exp(-u * 4.5)
		buf[i] = int((_pulse_wave(ph, 0.35) * 0.58 + _tri_wave(ph) * 0.36) * env * 16500.0)
	return _make_wav(buf, rate)


func _make_retro_checkpoint() -> AudioStreamWAV:
	var rate := 22050
	var notes := [523.25, 659.25, 783.99, 1046.50]
	var step := int(float(rate) * 0.085)
	var total := step * notes.size() + int(float(rate) * 0.22)
	var buf := PackedInt32Array()
	buf.resize(total)
	var ph := 0.0
	var ph_b := 0.0
	for i in range(total):
		var idx := mini(notes.size() - 1, i / step)
		var local_t := float(i - idx * step) / float(rate)
		var f: float = notes[idx]
		ph += TAU * f / float(rate)
		ph_b += TAU * (f * 0.5) / float(rate)
		var env := minf(1.0, local_t / 0.008) * exp(-local_t * (3.2 if idx == notes.size() - 1 else 6.0))
		buf[i] = int((_pulse_wave(ph, 0.25) * 0.54 + _tri_wave(ph_b) * 0.40) * env * 15500.0)
	return _make_wav(buf, rate)


func _make_retro_hurt() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.24)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(460.0, 185.0, pow(u, 0.85))
		ph += TAU * f / float(rate)
		var env := minf(1.0, u / 0.05) * (1.0 - pow(u, 1.8))
		buf[i] = int((_pulse_wave(ph, 0.5) * 0.52 + _tri_wave(ph * 0.5) * 0.35) * env * 14500.0)
	return _make_wav(buf, rate)


func _make_retro_flag_fanfare() -> AudioStreamWAV:
	# Joyful NES-style ascending flagpole victory fanfare
	var rate := 22050
	var mel := [
		[392.00, 0.11], [523.25, 0.11], [659.25, 0.11],
		[783.99, 0.14], [659.25, 0.10], [783.99, 0.14],
		[1046.50, 0.42],
	]
	var total_sec := 0.0
	for it in mel:
		total_sec += float(it[1])
	var total := int(float(rate) * (total_sec + 0.18))
	var buf := PackedInt32Array()
	buf.resize(total)
	var cur := 0
	for it in mel:
		var hz := float(it[0])
		var dur := float(it[1])
		var cnt := int(float(rate) * dur)
		var tail := int(float(rate) * 0.06)
		var ph := 0.0
		var ph_b := 0.0
		for j in range(cnt + tail):
			var idx := cur + j
			if idx >= total:
				break
			var t := float(j) / float(rate)
			ph += TAU * hz / float(rate)
			ph_b += TAU * (hz * 0.5) / float(rate)
			var env := minf(1.0, t / 0.008) * exp(-t * (2.6 if dur > 0.25 else 5.2))
			var s := (_pulse_wave(ph, 0.25) * 0.48 + _tri_wave(ph_b) * 0.38 + sin(ph * 2.0) * 0.12) * env
			buf[idx] = clampi(buf[idx] + int(s * 16000.0), -32000, 32000)
		cur += cnt
	return _make_wav(buf, rate)


func _make_screen_break() -> AudioStreamWAV:
	# Cross-dimensional pixel-glass burst + bass punch + glittering 8-bit riser
	var rate := 22050
	var n := int(float(rate) * 0.58)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 812
	var ph_lo := 0.0
	var ph_arp := 0.0
	var lp := 0.0
	var arp := [523.25, 783.99, 1046.50, 1318.51, 1567.98, 2093.00]
	for i in range(n):
		var u := float(i) / float(n)
		ph_lo += TAU * lerpf(180.0, 52.0, pow(u, 0.45)) / float(rate)
		var a_idx := mini(arp.size() - 1, int(u * 12.0) % arp.size())
		ph_arp += TAU * float(arp[a_idx]) / float(rate)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), lerpf(0.65, 0.18, u))
		var thump := sin(ph_lo) * exp(-u * 6.5) * 0.62
		var glass := lp * exp(-u * 4.8) * 0.48
		var sparkle := _pulse_wave(ph_arp, 0.25) * minf(1.0, u / 0.04) * exp(-u * 2.8) * 0.34
		buf[i] = int(clampf(thump + glass + sparkle, -1.0, 1.0) * 21500.0)
	return _make_wav(buf, rate)


func _make_catch_hug() -> AudioStreamWAV:
	# Warm glowing major-9th harp/chime bloom for catching TA safely!
	var rate := 22050
	var chord := [261.63, 392.00, 523.25, 587.33, 659.25, 987.77]
	var total := int(float(rate) * 0.95)
	var buf := PackedInt32Array()
	buf.resize(total)
	for c_idx in range(chord.size()):
		var hz: float = chord[c_idx]
		var start := int(float(c_idx) * 0.042 * float(rate))
		for j in range(total - start):
			var idx := start + j
			var t := float(j) / float(rate)
			var env := minf(1.0, t / 0.015) * exp(-t * 2.8)
			var w := sin(TAU * hz * t) * 0.68 + sin(TAU * hz * 2.0 * t) * 0.20 * exp(-t * 5.0)
			buf[idx] = clampi(buf[idx] + int(w * env * 6200.0), -32000, 32000)
	return _make_wav(buf, rate)


func _make_door_open() -> AudioStreamWAV:
	# Cozy wooden latch click + warm welcoming doorway chime
	var rate := 22050
	var n := int(float(rate) * 0.52)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph_lat := 0.0
	var ph_wood := 0.0
	var ph_c1 := 0.0
	var ph_c2 := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var t := float(i) / float(rate)
		ph_lat += TAU * lerpf(920.0, 420.0, minf(1.0, u * 12.0)) / float(rate)
		ph_wood += TAU * lerpf(165.0, 220.0, u) / float(rate)
		ph_c1 += TAU * 587.33 / float(rate)
		ph_c2 += TAU * 880.00 / float(rate)
		var latch := sin(ph_lat) * exp(-u * 42.0) * 0.45
		var wood := sin(ph_wood) * minf(1.0, u / 0.08) * exp(-u * 6.5) * 0.24
		var chime := 0.0
		if t > 0.10:
			var tc := t - 0.10
			chime = (sin(ph_c1) * 0.42 + sin(ph_c2) * 0.30) * minf(1.0, tc / 0.02) * exp(-tc * 4.5)
		buf[i] = int(clampf(latch + wood + chime, -1.0, 1.0) * 19500.0)
	return _make_wav(buf, rate)


func _make_dog_bark() -> AudioStreamWAV:
	# Cute upbeat small Dachshund double-yap ("Arf! Arf!")
	var rate := 22050
	var n := int(float(rate) * 0.36)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 901
	var lp := 0.0
	var ph := 0.0
	var ph2 := 0.0
	for i in range(n):
		var t := float(i) / float(rate)
		var s := 0.0
		for b_start in [0.0, 0.17]:
			var bt := t - float(b_start)
			if bt >= 0.0 and bt < 0.13:
				var u := bt / 0.13
				var f := lerpf(420.0, 660.0, sin(u * PI * 0.78)) if b_start == 0.0 else lerpf(470.0, 740.0, sin(u * PI * 0.78))
				ph += TAU * f / float(rate)
				ph2 += TAU * (f * 2.02) / float(rate)
				lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.26)
				var env := sin(u * PI) * pow(1.0 - u * 0.55, 1.3)
				var voice := sin(ph) * 0.62 + sin(ph2) * 0.26 + lp * 0.14
				s += voice * env
		buf[i] = int(clampf(s, -1.0, 1.0) * 17500.0)
	return _make_wav(buf, rate)


func _make_dog_happy() -> AudioStreamWAV:
	# Playful Dachshund happy yip + tiny shiny brass collar jingle bell!
	var rate := 22050
	var n := int(float(rate) * 0.42)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph := 0.0
	var pb1 := 0.0
	var pb2 := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		var f := lerpf(520.0, 880.0, sin(minf(1.0, u * 2.2) * PI * 0.65))
		ph += TAU * f / float(rate)
		pb1 += TAU * 2640.0 / float(rate)
		pb2 += TAU * 3980.0 / float(rate)
		var yip_env := minf(1.0, u / 0.04) * exp(-u * 6.5) * 0.55
		var bell_env := minf(1.0, maxf(0.0, u - 0.08) / 0.02) * exp(-maxf(0.0, u - 0.08) * 5.2) * 0.28
		var s := sin(ph) * yip_env + (sin(pb1) * 0.65 + sin(pb2) * 0.35) * bell_env
		buf[i] = int(clampf(s, -1.0, 1.0) * 18500.0)
	return _make_wav(buf, rate)


func _make_dog_step() -> AudioStreamWAV:
	# Tiny quick dachshund paw tap on wooden floor
	var rate := 22050
	var n := int(float(rate) * 0.036)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph += TAU * lerpf(580.0, 260.0, u) / float(rate)
		var env := minf(1.0, u / 0.08) * exp(-u * 14.0)
		buf[i] = int(sin(ph) * env * 10500.0)
	return _make_wav(buf, rate)


func _make_toilet_flush() -> AudioStreamWAV:
	# Ceramic handle click + realistic swirling water flush & gentle refill tail
	var rate := 22050
	var n := int(float(rate) * 1.15)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 905
	var lp := 0.0
	var lp2 := 0.0
	var ph_clk := 0.0
	var ph_sw := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph_clk += TAU * lerpf(1150.0, 520.0, minf(1.0, u * 25.0)) / float(rate)
		var click := sin(ph_clk) * exp(-u * 65.0) * 0.42
		var cutoff := lerpf(0.32, 0.09, pow(u, 0.7))
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), cutoff)
		lp2 = lerpf(lp2, lp, 0.25)
		ph_sw += TAU * lerpf(320.0, 115.0, u) / float(rate)
		var rush_env := minf(1.0, maxf(0.0, u - 0.04) / 0.14) * pow(1.0 - u, 0.85)
		var rush := (lp * 0.62 + lp2 * 0.30 + sin(ph_sw) * 0.16) * rush_env * 0.78
		buf[i] = int(clampf(click + rush, -1.0, 1.0) * 18500.0)
	return _make_wav(buf, rate)


func _make_switch_click() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.042)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph += TAU * lerpf(1650.0, 740.0, pow(u, 0.4)) / float(rate)
		var env := exp(-u * 26.0)
		buf[i] = int(sin(ph) * env * 16000.0)
	return _make_wav(buf, rate)


func _make_pot_simmer() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.48)
	var buf := PackedInt32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 907
	var lp := 0.0
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.22)
		ph += TAU * lerpf(240.0, 560.0, fmod(u * 4.0, 1.0)) / float(rate)
		var env := sin(u * PI) * 0.85
		buf[i] = int((lp * 0.58 + sin(ph) * 0.34) * env * 15500.0)
	return _make_wav(buf, rate)


func _make_ball_bounce() -> AudioStreamWAV:
	var rate := 22050
	var n := int(float(rate) * 0.15)
	var buf := PackedInt32Array()
	buf.resize(n)
	var ph := 0.0
	for i in range(n):
		var u := float(i) / float(n)
		ph += TAU * lerpf(185.0, 440.0, pow(u, 0.45)) / float(rate)
		var env := minf(1.0, u / 0.04) * exp(-u * 7.2)
		buf[i] = int(sin(ph) * env * 17500.0)
	return _make_wav(buf, rate)