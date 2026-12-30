extends Node3D
class_name NotePad3D

var stone_mesh: MeshInstance3D
var stone_mat: StandardMaterial3D
var note_pivot: Node3D
var note_mat: StandardMaterial3D
var audio_player: AudioStreamPlayer

var revealed: bool = false
var lit: bool = false
var spin_time: float = 0.0
var freq_hz: float = 523.25


static func create(p_pos: Vector3, p_freq_hz: float = 523.25, biome: int = 1) -> NotePad3D:
	var np := NotePad3D.new()
	np.position = p_pos
	np.freq_hz = p_freq_hz
	np._build(biome)
	return np


func _mat(col: Color, rough: float = 0.72, emit_col: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m


func _swept_flag(parent: Node3D, points: Array[Vector3], radii_xy: Array[Vector2], mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[Array] = []
	var sides := 10
	var cnt := points.size()
	for i in range(cnt):
		var t: Vector3
		if i == 0:
			t = (points[1] - points[0]).normalized()
		elif i == cnt - 1:
			t = (points[i] - points[i - 1]).normalized()
		else:
			t = (points[i + 1] - points[i - 1]).normalized()
		var side_v := t.cross(Vector3.FORWARD).normalized()
		var fwd_v := Vector3.FORWARD
		var rxy: Vector2 = radii_xy[i]
		var ring: Array[Vector3] = []
		for s in range(sides):
			var a := float(s) / float(sides) * TAU
			ring.append(points[i] + side_v * (cos(a) * rxy.x) + fwd_v * (sin(a) * rxy.y))
		rings.append(ring)
	for i in range(cnt - 1):
		for s in range(sides):
			var sn := (s + 1) % sides
			st.add_vertex(rings[i][s]); st.add_vertex(rings[i + 1][s]); st.add_vertex(rings[i + 1][sn])
			st.add_vertex(rings[i][s]); st.add_vertex(rings[i + 1][sn]); st.add_vertex(rings[i][sn])
	for s in range(sides):
		var sn := (s + 1) % sides
		st.add_vertex(points[cnt - 1]); st.add_vertex(rings[cnt - 1][s]); st.add_vertex(rings[cnt - 1][sn])
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_beveled_stone_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 16
	var profile := [
		[0.00, 0.99],
		[0.07, 0.96],
		[0.21, 0.88],
		[0.27, 0.82],
		[0.28, 0.78],
	]
	var rings: Array[Array] = []
	for p in profile:
		var r_arr: Array[Vector3] = []
		for s in range(sides):
			var a := float(s) / float(sides) * TAU
			r_arr.append(Vector3(cos(a) * float(p[1]), float(p[0]), sin(a) * float(p[1])))
		rings.append(r_arr)
	for i in range(rings.size() - 1):
		for s in range(sides):
			var sn := (s + 1) % sides
			st.add_vertex(rings[i][s]); st.add_vertex(rings[i][sn]); st.add_vertex(rings[i + 1][sn])
			st.add_vertex(rings[i][s]); st.add_vertex(rings[i + 1][sn]); st.add_vertex(rings[i + 1][s])
	var c_top := Vector3(0, 0.285, 0)
	var rt: Array = rings[rings.size() - 1]
	for s in range(sides):
		var sn := (s + 1) % sides
		st.add_vertex(c_top); st.add_vertex(rt[s]); st.add_vertex(rt[sn])
	st.index()
	st.generate_normals()
	return st.commit()


func _build(biome: int) -> void:
	# 1. Raised 3D Beveled Stone Plinth with non-plastic weathered slate noise & rune rim
	stone_mesh = MeshInstance3D.new()
	stone_mesh.mesh = _build_beveled_stone_mesh()
	stone_mat = _mat(Color(0.50, 0.56, 0.66), 0.90)
	stone_mat.metallic_specular = 0.14
	# Pre-enable emission shader flag with 0 energy to avoid OpenGL shader recompilation hitch on step!
	stone_mat.emission_enabled = true
	stone_mat.emission = Color.BLACK
	stone_mat.emission_energy_multiplier = 0.0
	stone_mesh.material_override = stone_mat
	add_child(stone_mesh)

	# Carved stone inner ring + inlaid outer bevel trim
	var ring := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.66
	rm.bottom_radius = 0.68
	rm.height = 0.04
	rm.radial_segments = 16
	ring.mesh = rm
	ring.material_override = VisualPolish.make_organic_mat(Color(0.36, 0.42, 0.50), 2.8, 0.78, 0.96)
	ring.position = Vector3(0, 0.275, 0)
	stone_mesh.add_child(ring)

	var rune_trim := MeshInstance3D.new()
	var rtm := TorusMesh.new()
	rtm.inner_radius = 0.69; rtm.outer_radius = 0.74; rtm.rings = 24; rtm.ring_segments = 6
	rune_trim.mesh = rtm
	rune_trim.material_override = _mat(Color(0.42, 0.50, 0.60), 0.68)
	rune_trim.position = Vector3(0, 0.28, 0)
	stone_mesh.add_child(rune_trim)
	var star := CraftMesh.new()
	for i in range(32):
		var a := i*TAU/32.
		var n := Vector3(cos(a),0,sin(a))
		var t := n.cross(Vector3.UP)
		var p := n*.57+Vector3.UP*.299
		var c := Color("fad78b") if i%4==0 else Color("80b2b5")
		star.quad(p-t*.028,p+n*.073,p+t*.028,p-n*(.123 if i%4==0 else .049),c,Vector3.UP)
	# Small, uneven banks of foliage leave the playable surface clear.
	for a in [.36, 2.09, 3.56, 5.30]:
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP)
		var base := out * .904 + Vector3.UP * .046
		if biome == 3:
			for i in range(-2, 3):
				var blade := out.rotated(Vector3.UP, i * .59)
				star.leaf(base, blade * (.32 - .067 * absf(i)) + Vector3.UP * .07, .064, .032, Color("d85b28") if i%2 else Color("f79a34"))
		elif biome == 2:
			var stem := side * .37 + Vector3.UP * .13 + out * .09
			star.tube(base, base + stem, .014, .004, Color("477967"), 5)
			for j in 5:
				for sign_x in [-1,1]:
					var v: Vector3 = (out * .106 + Vector3.UP * .062) * sign_x + stem * .26
					star.leaf(base + stem * (.20 + j * .16), v * (1.32 - j * .14), .045, .041, Color("60ba91") if sign_x > 0 else Color("478e83"))
		else:
			for j in range(-2, 3):
				star.leaf(base, out * .18 + side * .113 * j + Vector3.UP * (.23 - absf(j) * .069), .064, .046, Color("589668") if j%2 else Color("8cbe76"))
			var tip := base + Vector3.UP * .22 + out * .122
			for j in 5:
				star.leaf(tip, out.rotated(Vector3.UP, TAU * j / 5) * .11 + Vector3.UP * .056, .044, .015, Color("cec0ff"))
	CraftMesh.put(stone_mesh,star.mesh())

	# 2. 3D Musical Note right in the center of the stone step (starts lying down!)
	note_pivot = Node3D.new()
	note_pivot.position = Vector3(0, 0.31, 0)
	# Resting tilted/lying flat on top of the stone before being stepped on
	note_pivot.rotation_degrees = Vector3(74, -20, 0)
	add_child(note_pivot)

	note_mat = _mat(Color(0.84, 0.88, 0.96), 0.28, Color(0.50, 0.58, 0.78), 0.30)

	# Note head (tilted oval)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.165
	hm.height = 0.22
	hm.radial_segments = 16
	hm.rings = 10
	head.mesh = hm
	head.material_override = note_mat
	head.position = Vector3(-0.08, 0.12, 0)
	head.scale = Vector3(1.25, 0.85, 0.65)
	head.rotation_degrees = Vector3(0, 0, 22)
	note_pivot.add_child(head)

	# Upright stem
	var stem := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.036
	sm.bottom_radius = 0.038
	sm.height = 0.54
	sm.radial_segments = 12
	stem.mesh = sm
	stem.material_override = note_mat
	stem.position = Vector3(0.06, 0.39, 0)
	note_pivot.add_child(stem)

	# Graceful swept calligraphy S-ribbon flag (ZERO boxy flag bricks!)
	_swept_flag(
		note_pivot,
		[
			Vector3(0.06, 0.65, 0.0),
			Vector3(0.15, 0.59, 0.015),
			Vector3(0.24, 0.48, 0.018),
			Vector3(0.25, 0.36, 0.006),
			Vector3(0.18, 0.28, -0.01),
		],
		[
			Vector2(0.052, 0.028),
			Vector2(0.048, 0.028),
			Vector2(0.042, 0.026),
			Vector2(0.030, 0.020),
			Vector2(0.012, 0.012),
		],
		note_mat
	)

	# 3. Synthesized warm wooden-marimba chime AudioStreamPlayer
	audio_player = AudioStreamPlayer.new()
	audio_player.stream = _make_chime_wav(freq_hz)
	audio_player.volume_db = -9.0
	add_child(audio_player)


func _make_chime_wav(hz: float) -> AudioStreamWAV:
	# Soft, warm kalimba/marimba resonance (one warm octave lower, smooth cosine attack, zero harsh harmonics!)
	var mix_rate := 22050
	var dur := 0.78
	var num_samples := int(float(mix_rate) * dur)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	var warm_hz := hz * 0.5

	for i in range(num_samples):
		var t := float(i) / float(mix_rate)
		var attack := 0.5 - 0.5 * cos(PI * minf(1.0, t / 0.028))
		var tail_fade := minf(1.0, (dur - t) / 0.08)
		var env := attack * exp(-t * 3.6) * tail_fade
		var wave := (
			sin(TAU * warm_hz * t) * 0.68
			+ sin(TAU * hz * t) * 0.26 * exp(-t * 5.0)
			+ sin(TAU * warm_hz * 1.5 * t) * 0.06 * exp(-t * 9.0)
		)
		var s := clampi(int(wave * env * 13500.0), -32767, 32767)
		data.encode_s16(i * 2, s)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav


func reveal() -> void:
	revealed = true
	visible = true


func activate() -> void:
	if lit:
		return
	lit = true

	# Stone depresses & glows golden (no emission_enabled toggle -> zero GLSL recompile hitch!)
	stone_mat.albedo_color = Color(1.0, 0.84, 0.32)
	stone_mat.emission = Color(1.0, 0.78, 0.25)
	stone_mat.emission_energy_multiplier = 0.55

	# Note glows warm gold
	note_mat.albedo_color = Color(1.0, 0.94, 0.45)
	note_mat.emission = Color(1.0, 0.84, 0.28)
	note_mat.emission_energy_multiplier = 1.15

	# Play warm chime with subtle micro-pitch variation respecting global SFX volume & mute!
	if audio_player and SoundFX.is_sfx_audible():
		audio_player.volume_db = SoundFX.get_sfx_volume_db(-9.0)
		audio_player.pitch_scale = randf_range(0.985, 1.02)
		audio_player.play()

	# Smooth silky tactile pulse without freezing frames (no hitstop stall on musical steps!)
	GameJuice.add_trauma(0.18)
	GameJuice.spawn_splash(get_parent(), global_position, Color(1.0, 0.88, 0.36), 14, 0.95, true)

	# Stand-up animation ("扶起来的动画")!
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(stone_mesh, "position:y", 0.06, 0.18)
	tw.parallel().tween_property(note_pivot, "rotation_degrees", Vector3(0, 0, 0), 0.45)
	tw.parallel().tween_property(note_pivot, "position:y", 0.72, 0.45)
	tw.parallel().tween_property(note_pivot, "scale", Vector3.ONE * 1.18, 0.35)


func _process(delta: float) -> void:
	if lit:
		spin_time += delta
		note_pivot.rotation.y += delta * 1.8
		note_pivot.position.y = 0.72 + sin(spin_time * 3.2) * 0.08
