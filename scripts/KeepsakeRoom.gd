extends Node3D
class_name KeepsakeRoomScene

## Interactive 3D Keepsake Collection & Dressing Room (信物收藏室).
## - Displays all 8 keepsakes across Levels 1-7 on an atmospheric walnut & brass turntable gallery.
## - Left half drag: free 360-degree yaw + pitch orbit of the selected keepsake.
## - Right half drag: free 360-degree yaw + pitch inspection of the live dressed character mannequin.
## - Scroll wheel / +/- buttons: smooth camera zoom in & out (context-aware toward cursor or focus target).
## - Wearing/removing any keepsake immediately updates the live 3D character AND saves persistently so
##   the character's new look carries into the Main Menu, Role Select, Victory screen, and all levels!

signal back_to_select

const PEDESTAL_LEFT_X := -1.35
const PEDESTAL_RIGHT_X := 1.35
const KEEPSAKE_ANCHOR_Y := 1.586
const CHAR_BASE_Y := 0.34

var active_role: String = "boy"
var cleared_levels: Dictionary = {}
var selected_idx: int = 0

var camera: Camera3D
var focus_mode: String = "dual"  # "dual", "keepsake", "character"
var zoom_level: float = 1.0      # 0.72 (wide) .. 2.55 (macro close-up)
var target_zoom: float = 1.0
var cam_cur_pos: Vector3 = Vector3(0.0, 2.05, 5.45)
var cam_cur_look: Vector3 = Vector3(0.0, 1.38, 0.0)

# Turntable & Mannequin interactive rotation states
var keepsake_turntable: Node3D
var keepsake_ring: MeshInstance3D
var keepsake_holder: Node3D
var keepsake_accent_light: OmniLight3D
var ks_yaw: float = 0.25
var ks_pitch: float = 0.08
var ks_yaw_vel: float = 0.0
var ks_pitch_vel: float = 0.0
var ks_auto_spin: bool = true

var char_turntable: Node3D
var char_ring: MeshInstance3D
var char_model: Chibi3D
var char_yaw: float = -0.26
var char_pitch: float = 0.0
var char_yaw_vel: float = 0.0
var char_pitch_vel: float = 0.0

var drag_target: String = ""  # "", "keepsake", "character"
var last_mouse_pos: Vector2 = Vector2.ZERO

var dust_motes: Array[Dictionary] = []
var sparkles: Array[Dictionary] = []

# UI References (Anti-Slop Floating Typography + Chamfered Blades)
var ui_layer: CanvasLayer
var item_title_lbl: Label
var item_meta_lbl: Label
var item_desc_lbl: Label
var role_status_lbl: Label
var zoom_lbl: Label
var equip_btn: Button
var role_btn: Button
var focus_dual_btn: Button
var focus_ks_btn: Button
var focus_char_btn: Button
var arrow_left_btn: Button
var arrow_right_btn: Button
var arrows_alpha: float = 0.0
var force_show_arrows_for_preview: bool = false
var toast_lbl: Label
var toast_timer: float = 0.0


func init_room(default_role: String = "boy", p_cleared_levels: Dictionary = {}) -> void:
	active_role = "boy" if default_role == "boy" else "girl"
	cleared_levels = p_cleared_levels.duplicate()


func _ready() -> void:
	WardrobeData.load_wardrobe()
	_build_environment_and_lights()
	_build_gallery_architecture()
	_build_pedestals()
	_build_camera()
	_build_ui()
	_rebuild_character(false)
	_select_keepsake(0, false)


func _mat(col: Color, rough: float = 0.78, metallic: float = 0.0, emit_col: Color = Color.BLACK, emit_e: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = metallic
	m.metallic_specular = 0.42 if metallic > 0.25 else (0.16 if rough > 0.5 else 0.34)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m


func _build_environment_and_lights() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.05, 0.10, 0.14)
	smat.sky_horizon_color = Color(0.14, 0.17, 0.20)
	smat.ground_bottom_color = Color(0.05, 0.04, 0.04)
	smat.ground_horizon_color = Color(0.10, 0.08, 0.07)
	sky.sky_material = smat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.42, 0.48)
	env.ambient_light_energy = 0.62
	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.13, 0.16)
	env.fog_density = 0.018
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.14

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Warm gallery key light from front-upper-right
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.93, 0.80)
	key.light_energy = .58
	CraftMesh.stage_shadows(key,12.)
	key.rotation_degrees = Vector3(-36.0, -24.0, 0.0)
	add_child(key)

	# Cool twilight sapphire-teal rim light from back-left for crisp silhouette separation
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.42, 0.72, 0.96)
	rim.light_energy = 0.42
	rim.rotation_degrees = Vector3(-20.0, 148.0, 0.0)
	add_child(rim)

	# Soft frontal fill light so Chibi faces & keepsake facets stay lively and balanced (no blown highlights!)
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.94, 0.86)
	fill.light_energy = .33
	fill.omni_range = 10.5
	fill.position = Vector3(0.0, 2.25, 3.8)
	add_child(fill)

	# Dedicated overhead warm museum spotlights for Left (Keepsake) and Right (Character)
	for sx in [PEDESTAL_LEFT_X, PEDESTAL_RIGHT_X]:
		var sp := SpotLight3D.new()
		sp.light_color = Color(1.0, 0.92, 0.78)
		sp.light_energy = .39 if sx == PEDESTAL_LEFT_X else .66
		sp.spot_range = 8.5
		sp.spot_angle = 36.0
		sp.spot_attenuation = 0.85
		sp.position = Vector3(sx, 4.45, 0.85)
		add_child(sp)
		sp.look_at(Vector3(sx, 1.35, 0.0), Vector3.UP)


func _build_gallery_architecture() -> void:
	# Textured warm walnut atelier floor (non-plastic multi-octave terrain shader)
	var floor_mi := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 12.0; fm.bottom_radius = 12.0; fm.height = 0.28; fm.radial_segments = 48
	floor_mi.mesh = fm
	floor_mi.material_override = HomeFurniture3D.surface(Color("774936"),HomeFurniture3D.Finish.PLANKS)
	floor_mi.position = Vector3(0.0, -0.14, 0.0)
	add_child(floor_mi)

	# Recessed brass floor medallion inlay linking both pedestals
	var brass := _mat(Color(0.84, 0.68, 0.34), 0.26, 0.86)
	var dark_walnut := VisualPolish.make_organic_mat(Color(0.15, 0.09, 0.06), 1.4, 0.72, 0.90)
	var teal_wall := VisualPolish.make_organic_mat(Color(0.06, 0.13, 0.15), 1.2, 0.78, 0.96)

	var inlay_ring := MeshInstance3D.new()
	var irm := TorusMesh.new()
	irm.inner_radius = 3.28; irm.outer_radius = 3.36; irm.rings = 48; irm.ring_segments = 8
	inlay_ring.mesh = irm; inlay_ring.material_override = brass
	inlay_ring.position = Vector3(0.0, 0.008, 0.0)
	add_child(inlay_ring)

	# Curved boutique museum apse behind the stage (semicircle of dark emerald-slate bays + brass pilasters)
	var back_r := 5.6
	for i in range(13):
		var a := lerpf(-PI * 0.86, -PI * 0.14, float(i) / 12.0)
		var px := cos(a) * back_r
		var pz := sin(a) * back_r
		if i < 12:
			var a_next := lerpf(-PI * 0.86, -PI * 0.14, float(i + 1) / 12.0)
			var am := (a + a_next) * 0.5
			var seg_w := back_r * absf(a_next - a) + 0.08
			var wall_seg := MeshInstance3D.new()
			var wbm := BoxMesh.new()
			wbm.size = Vector3(seg_w, 6.2, 0.28)
			wall_seg.mesh = wbm; wall_seg.material_override = teal_wall
			wall_seg.position = Vector3(cos(am) * back_r, 3.0, sin(am) * back_r)
			wall_seg.rotation.y = -am - PI * 0.5
			add_child(wall_seg)

			# Lower walnut wainscot band
			var wain := MeshInstance3D.new()
			var wnm := BoxMesh.new()
			wnm.size = Vector3(seg_w, 1.35, 0.34)
			wain.mesh = wnm; wain.material_override = dark_walnut
			wain.position = Vector3(cos(am) * (back_r - 0.05), 0.67, sin(am) * (back_r - 0.05))
			wain.rotation.y = -am - PI * 0.5
			add_child(wain)

			# Horizontal brass chair-rail trim
			var rail := MeshInstance3D.new()
			var rlm := BoxMesh.new()
			rlm.size = Vector3(seg_w, 0.06, 0.38)
			rail.mesh = rlm; rail.material_override = brass
			rail.position = Vector3(cos(am) * (back_r - 0.06), 1.37, sin(am) * (back_r - 0.06))
			rail.rotation.y = -am - PI * 0.5
			add_child(rail)

		# Vertical brass pilaster ribs + warm wall sconce lanterns every 3 bays
		var pil := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.055; pm.bottom_radius = 0.065; pm.height = 6.2; pm.radial_segments = 10
		pil.mesh = pm; pil.material_override = brass
		pil.position = Vector3(px * 0.985, 3.0, pz * 0.985)
		add_child(pil)

		if i == 3 or i == 6 or i == 9:
			var sconce := MeshInstance3D.new()
			var scm := SphereMesh.new()
			scm.radius = 0.13; scm.height = 0.24; scm.radial_segments = 12; scm.rings = 8
			sconce.mesh = scm
			sconce.material_override = _mat(Color(1.0, 0.90, 0.62), 0.15, 0.0, Color(1.0, 0.82, 0.44), 1.9)
			sconce.position = Vector3(px * 0.94, 2.72, pz * 0.94)
			add_child(sconce)
			var sl := OmniLight3D.new()
			sl.light_color = Color(1.0, 0.82, 0.48)
			sl.light_energy = 0.85
			sl.omni_range = 4.6
			sl.position = Vector3(px * 0.88, 2.72, pz * 0.88)
			add_child(sl)

	# Overhead brass gallery spotlight track bar
	var track := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.032; tm.bottom_radius = 0.032; tm.height = 4.6; tm.radial_segments = 10
	track.mesh = tm; track.material_override = brass
	track.position = Vector3(0.0, 4.62, 0.85)
	track.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	add_child(track)

	# Subtle warm drifting museum dust motes inside the light beams
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261201
	var mote_mat := _mat(Color(1.0, 0.92, 0.62, 0.82), 0.2, 0.0, Color(1.0, 0.86, 0.46), 1.6, 0.82)
	for i in range(26):
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var mr := rng.randf_range(0.016, 0.032)
		sm.radius = mr; sm.height = mr * 2.0; sm.radial_segments = 6; sm.rings = 4
		m.mesh = sm; m.material_override = mote_mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bp := Vector3(rng.randf_range(-3.2, 3.2), rng.randf_range(0.55, 3.35), rng.randf_range(-2.0, 1.8))
		m.position = bp
		add_child(m)
		dust_motes.append({"node": m, "base": bp, "phase": rng.randf_range(0.0, TAU), "spd": rng.randf_range(0.6, 1.3)})


func _build_single_pedestal(pos_x: float, top_y: float, rad: float, velvet_col: Color) -> MeshInstance3D:
	var p := Node3D.new()
	p.position = Vector3(pos_x, 0.0, 0.0)
	add_child(p)

	var walnut := HomeFurniture3D.wood_mat(Color("643a30"))
	var brass := _mat(Color(0.86, 0.70, 0.34), 0.22, 0.88)
	var velvet := HomeFurniture3D.surface(velvet_col,HomeFurniture3D.Finish.LINEN)

	# Stepped octagonal-feel circular museum base plinth
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = rad * 1.12; bm.bottom_radius = rad * 1.22; bm.height = 0.14; bm.radial_segments = 32
	base.mesh = bm; base.material_override = walnut
	base.position = Vector3(0.0, 0.07, 0.0)
	p.add_child(base)

	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = rad * 0.96; sm.bottom_radius = rad * 1.04; sm.height = maxf(0.16, top_y - 0.18); sm.radial_segments = 32
	shaft.mesh = sm; shaft.material_override = walnut
	shaft.position = Vector3(0.0, 0.14 + (top_y - 0.18) * 0.5, 0.0)
	p.add_child(shaft)

	# Fluted walnut drum with inset brass hoops and a stitched velvet border.
	var inlays := CraftMesh.new()
	for i in range(64):
		var a := i*TAU/64.
		var v := Vector3(cos(a),0,sin(a))
		var tangent := v.cross(Vector3.UP)
		var tip := v*rad*.82+Vector3.UP*(top_y+.014)
		inlays.tube(tip-tangent*.021,tip+tangent*.021,.005,.005,Color("dbb873"),4)
		if i%8==0:
			var center := tip-v*.07
			inlays.quad(center+v*.053,center+tangent*.026,center-v*.07,center-tangent*.026,Color("fbd384"),Vector3.UP)
		if top_y>.36:
			inlays.tube(v*rad*1.032+Vector3.UP*.148,v*rad*.965+Vector3.UP*(top_y-.089),.034,.028,Color("804537") if i%2 else Color("643329"))
	CraftMesh.put(p,inlays.mesh())
	for h in [.136,top_y-.084]:
		var r := rad*(1.098 if h==.136 else 1.013)
		HomeFurniture3D.cyl(p,Vector3.UP*h,r,r+.004,.024,brass,Vector3.ZERO,64)
	# Top brass bezel ring
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = rad * 0.90; rm.outer_radius = rad * 1.02; rm.rings = 32; rm.ring_segments = 10
	ring.mesh = rm; ring.material_override = brass
	ring.position = Vector3(0.0, top_y - 0.02, 0.0)
	p.add_child(ring)

	# Subtle tick studs around the brass turntable ring so rotation feels tactile!
	for i in range(8):
		var a := float(i) / 8.0 * TAU
		var stud := MeshInstance3D.new()
		var stm := SphereMesh.new()
		stm.radius = 0.026; stm.height = 0.036; stm.radial_segments = 8; stm.rings = 5
		stud.mesh = stm; stud.material_override = _mat(Color(0.98, 0.86, 0.52), 0.18, 0.92)
		stud.position = Vector3(cos(a) * rad * 0.96, 0.028, sin(a) * rad * 0.96)
		ring.add_child(stud)

	# Plush velvet top cushion
	var pad := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = rad * 0.91; pm.bottom_radius = rad * 0.93; pm.height = 0.06; pm.radial_segments = 32
	pad.mesh = pm; pad.material_override = velvet
	pad.position = Vector3(0.0, top_y - 0.02, 0.0)
	p.add_child(pad)

	return ring


func _build_pedestals() -> void:
	# 1. Left Hero Keepsake Pedestal (emerald velvet cushion + hovering turntable)
	keepsake_ring = _build_single_pedestal(PEDESTAL_LEFT_X, 0.72, 0.76, Color(0.07, 0.24, 0.22))

	keepsake_turntable = Node3D.new()
	keepsake_turntable.position = Vector3(PEDESTAL_LEFT_X, KEEPSAKE_ANCHOR_Y, 0.0)
	add_child(keepsake_turntable)

	keepsake_holder = Node3D.new()
	keepsake_turntable.add_child(keepsake_holder)

	# Soft tinted gallery glow beneath the showcased keepsake
	keepsake_accent_light = OmniLight3D.new()
	keepsake_accent_light.light_color = Color(1.0, 0.82, 0.62)
	keepsake_accent_light.light_energy = .087
	keepsake_accent_light.omni_range = 3.8
	keepsake_accent_light.position = Vector3(PEDESTAL_LEFT_X, 1.35, 0.75)
	add_child(keepsake_accent_light)

	# Subtle luminous halo disc on the velvet pad under the hovering keepsake
	var halo := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.42; hm.bottom_radius = 0.42; hm.height = 0.012; hm.radial_segments = 24
	halo.mesh = hm
	halo.material_override = _mat(Color(1.0, 0.90, 0.62, 0.26), 0.3, 0.0, Color(1.0, 0.86, 0.48), 0.9, 0.26)
	halo.position = Vector3(PEDESTAL_LEFT_X, 0.735, 0.0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)

	# 2. Right Live Dressing Mannequin Pedestal (warm burgundy-terracotta velvet plinth)
	char_ring = _build_single_pedestal(PEDESTAL_RIGHT_X, CHAR_BASE_Y, 0.92, Color(0.28, 0.14, 0.16))

	var char_halo_ring := MeshInstance3D.new()
	char_halo_ring.name = "CharHaloRing"
	var halo_torus := TorusMesh.new()
	halo_torus.inner_radius = 0.84
	halo_torus.outer_radius = 0.93
	halo_torus.rings = 48
	halo_torus.ring_segments = 12
	char_halo_ring.mesh = halo_torus
	char_halo_ring.scale = Vector3(1.0, 0.25, 1.0)
	char_halo_ring.position = Vector3(0.0, 0.015, 0.0)
	var halo_mat := StandardMaterial3D.new()
	halo_mat.albedo_color = Color(0.95, 0.68, 0.56, 0.72)
	halo_mat.roughness = 0.35
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.emission_enabled = true
	halo_mat.emission = Color(0.96, 0.58, 0.45)
	halo_mat.emission_energy_multiplier = 0.55
	char_halo_ring.material_override = halo_mat
	char_halo_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	char_ring.add_child(char_halo_ring)

	var char_accent_light := OmniLight3D.new()
	char_accent_light.name = "CharAccentLight"
	char_accent_light.position = Vector3(PEDESTAL_RIGHT_X + 0.35, CHAR_BASE_Y + 2.15, 1.35)
	char_accent_light.light_color = Color(1.0, 0.90, 0.80)
	char_accent_light.light_energy = .29
	char_accent_light.omni_range = 4.6
	char_accent_light.shadow_enabled = false
	add_child(char_accent_light)

	char_turntable = Node3D.new()
	char_turntable.position = Vector3(PEDESTAL_RIGHT_X, CHAR_BASE_Y + 0.01, 0.0)
	add_child(char_turntable)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 38.0
	add_child(camera)
	_apply_camera_immediate()


func _compute_camera_targets() -> Dictionary:
	var base_look := Vector3(0.0, 1.44, 0.0)
	var base_pos := Vector3(0.0, 2.02, 6.25)

	if focus_mode == "keepsake":
		base_look = Vector3(PEDESTAL_LEFT_X, KEEPSAKE_ANCHOR_Y - 0.02, 0.0)
		base_pos = Vector3(PEDESTAL_LEFT_X, KEEPSAKE_ANCHOR_Y + 0.24, 3.25)
	elif focus_mode == "character":
		base_look = Vector3(PEDESTAL_RIGHT_X, 1.48, 0.0)
		base_pos = Vector3(PEDESTAL_RIGHT_X, 1.84, 5.15)
	else:
		# Dual stage view: generous headroom even for tall Deer Mushroom Hat!
		base_look = Vector3(0.0, 1.46, 0.0)
		base_pos = Vector3(0.0, 1.98, 6.25)

	var dir := base_pos - base_look
	var scaled_dist := dir.length() / clampf(zoom_level, 0.70, 2.60)
	var final_pos := base_look + dir.normalized() * scaled_dist
	return {"pos": final_pos, "look": base_look}


func _apply_camera_immediate() -> void:
	var tgt := _compute_camera_targets()
	cam_cur_pos = tgt["pos"]
	cam_cur_look = tgt["look"]
	camera.look_at_from_position(cam_cur_pos, cam_cur_look, Vector3.UP)


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(root)

	# Top-Left Directional Vignette & Architectural Header (NO rounded box!)
	var top_vig := GameUI.build_edge_vignette(
		Vector2(0.0, 0.0), Vector2(0.75, 0.92),
		Color(0.03, 0.05, 0.07, 0.76), Vector2(680, 96)
	)
	top_vig.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top_vig.offset_right = 680
	top_vig.offset_bottom = 96
	root.add_child(top_vig)

	var hdr_wrap := Control.new()
	hdr_wrap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hdr_wrap.offset_left = 24
	hdr_wrap.offset_top = 16
	hdr_wrap.offset_right = 660
	hdr_wrap.offset_bottom = 86
	hdr_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hdr_wrap)

	var pip := Polygon2D.new()
	pip.polygon = PackedVector2Array([Vector2(0, -6), Vector2(6, 0), Vector2(0, 6), Vector2(-6, 0)])
	pip.color = Color(0.98, 0.86, 0.50)
	pip.position = Vector2(6, 17)
	hdr_wrap.add_child(pip)

	var title_lbl := Label.new()
	title_lbl.text = "信物收藏室  ·  全章节典藏与自由换装"
	title_lbl.position = Vector2(20, 2)
	GameUI.style_floating_label(title_lbl, 22, Color(0.99, 0.95, 0.82), 5)
	hdr_wrap.add_child(title_lbl)

	var rule := ColorRect.new()
	rule.color = Color(0.94, 0.82, 0.48, 0.65)
	rule.position = Vector2(0, 36)
	rule.size = Vector2(468, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr_wrap.add_child(rule)

	var hint_lbl := Label.new()
	hint_lbl.text = "左半区拖拽 360° 观赏信物 · 悬停信物滚轮/左右箭头切换 · 右侧拖拽旋转角色 · 滚轮/＋－缩放"
	hint_lbl.position = Vector2(2, 42)
	GameUI.style_floating_label(hint_lbl, 12, Color(0.84, 0.90, 0.88, 0.94), 4)
	hdr_wrap.add_child(hint_lbl)

	# Top-Right Tactical Camera & Exit Toolbar (Chamfered Blades!)
	var top_bar := HBoxContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_bar.offset_right = -18
	top_bar.offset_top = 14
	top_bar.add_theme_constant_override("separation", 6)
	root.add_child(top_bar)

	focus_dual_btn = GameUI.make_blade_button("双展", true, Vector2(62, 34), 13)
	focus_dual_btn.pressed.connect(func(): _set_focus_mode("dual"))
	top_bar.add_child(focus_dual_btn)

	focus_ks_btn = GameUI.make_blade_button("看信物", false, Vector2(72, 34), 13)
	focus_ks_btn.pressed.connect(func(): _set_focus_mode("keepsake"))
	top_bar.add_child(focus_ks_btn)

	focus_char_btn = GameUI.make_blade_button("看角色", false, Vector2(72, 34), 13)
	focus_char_btn.pressed.connect(func(): _set_focus_mode("character"))
	top_bar.add_child(focus_char_btn)

	var zoom_out_btn := GameUI.make_blade_button("－", false, Vector2(36, 34), 15)
	zoom_out_btn.pressed.connect(func(): _adjust_zoom(-0.22))
	top_bar.add_child(zoom_out_btn)

	zoom_lbl = Label.new()
	zoom_lbl.text = "100%"
	zoom_lbl.custom_minimum_size = Vector2(48, 34)
	zoom_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zoom_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	GameUI.style_floating_label(zoom_lbl, 13, Color(0.98, 0.92, 0.72), 4)
	top_bar.add_child(zoom_lbl)

	var zoom_in_btn := GameUI.make_blade_button("＋", false, Vector2(36, 34), 15)
	zoom_in_btn.pressed.connect(func(): _adjust_zoom(0.22))
	top_bar.add_child(zoom_in_btn)

	var reset_btn := GameUI.make_blade_button("重置 [R]", false, Vector2(82, 34), 13)
	reset_btn.pressed.connect(_reset_view)
	top_bar.add_child(reset_btn)

	var back_btn := GameUI.make_blade_button("返回主菜单 [ESC]", false, Vector2(138, 34), 13)
	back_btn.pressed.connect(func(): back_to_select.emit())
	top_bar.add_child(back_btn)

	# Transient Floating Toast Notice (centered above bottom controls, never overlapping top-left hint!)
	toast_lbl = Label.new()
	toast_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_lbl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_lbl.offset_left = -300
	toast_lbl.offset_right = 300
	toast_lbl.offset_top = -126
	toast_lbl.offset_bottom = -96
	toast_lbl.custom_minimum_size = Vector2(600, 30)
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.visible = false
	GameUI.style_floating_label(toast_lbl, 15, Color(1.0, 0.95, 0.76), 5)
	root.add_child(toast_lbl)

	# Bottom Directional Dark-Walnut Gradient Veil (airy unobstructed gallery stage!)
	var bot_vig := GameUI.build_edge_vignette(
		Vector2(0.5, 1.0), Vector2(0.5, 0.0),
		Color(0.03, 0.04, 0.06, 0.88), Vector2(1152, 168)
	)
	bot_vig.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_vig.offset_top = -164
	bot_vig.offset_bottom = 0
	root.add_child(bot_vig)

	# Bottom-Left Keepsake Info Plaque + Bottom-Right Streamlined Dressing Controls
	var info_band := Control.new()
	info_band.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	info_band.offset_left = 28
	info_band.offset_right = -28
	info_band.offset_top = -124
	info_band.offset_bottom = -16
	info_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(info_band)

	# Bottom-Left Info Column (borderless outlined typography + gold hairline)
	var title_row := HBoxContainer.new()
	title_row.position = Vector2(0, 12)
	title_row.add_theme_constant_override("separation", 12)
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_band.add_child(title_row)

	item_title_lbl = Label.new()
	GameUI.style_floating_label(item_title_lbl, 26, Color(1.0, 0.95, 0.80), 5)
	title_row.add_child(item_title_lbl)

	item_meta_lbl = Label.new()
	item_meta_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	GameUI.style_floating_label(item_meta_lbl, 13, Color(0.84, 0.92, 0.88), 4)
	title_row.add_child(item_meta_lbl)

	var desc_rule := ColorRect.new()
	desc_rule.color = Color(0.94, 0.82, 0.48, 0.45)
	desc_rule.position = Vector2(0, 49)
	desc_rule.size = Vector2(560, 1)
	desc_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_band.add_child(desc_rule)

	item_desc_lbl = Label.new()
	item_desc_lbl.position = Vector2(0, 56)
	item_desc_lbl.size = Vector2(580, 48)
	item_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GameUI.style_floating_label(item_desc_lbl, 13, Color(0.92, 0.94, 0.91, 0.96), 4)
	info_band.add_child(item_desc_lbl)

	# Bottom-Right Streamlined Dressing Controls (ONLY Equip/Unequip, Role Switch & Clear All!)
	var act_col := VBoxContainer.new()
	act_col.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	act_col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	act_col.offset_right = 0
	act_col.offset_top = 0
	act_col.add_theme_constant_override("separation", 7)
	info_band.add_child(act_col)

	role_status_lbl = Label.new()
	role_status_lbl.text = "◆ 男生实时试衣台 · 已穿戴 0/%d 件信物" % WardrobeData.ITEMS.size()
	role_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	GameUI.style_floating_label(role_status_lbl, 13, Color(0.76, 0.94, 0.98, 0.95), 4)
	act_col.add_child(role_status_lbl)

	var row1 := HBoxContainer.new()
	row1.alignment = BoxContainer.ALIGNMENT_END
	row1.add_theme_constant_override("separation", 8)
	act_col.add_child(row1)

	equip_btn = GameUI.make_blade_button("为男生穿戴此信物", true, Vector2(216, 40), 16)
	equip_btn.pressed.connect(_on_toggle_equip_selected)
	row1.add_child(equip_btn)

	role_btn = GameUI.make_blade_button("试穿角色：男生 ⇄ 女生", false, Vector2(188, 40), 14)
	role_btn.pressed.connect(_on_switch_role)
	row1.add_child(role_btn)

	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_END
	act_col.add_child(row2)

	var clear_btn := GameUI.make_blade_button("全部卸下", false, Vector2(124, 34), 14)
	clear_btn.pressed.connect(_on_clear_all)
	row2.add_child(clear_btn)

	# Floating Hover-Triggered Left / Right Keepsake Swap Arrows (appear smoothly when cursor is on keepsake side!)
	arrow_left_btn = GameUI.make_blade_button("‹", false, Vector2(46, 68), 32)
	arrow_left_btn.size = Vector2(46, 68)
	arrow_left_btn.modulate.a = 0.0
	arrow_left_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow_left_btn.pressed.connect(func(): _step_keepsake(-1))
	root.add_child(arrow_left_btn)

	arrow_right_btn = GameUI.make_blade_button("›", false, Vector2(46, 68), 32)
	arrow_right_btn.size = Vector2(46, 68)
	arrow_right_btn.modulate.a = 0.0
	arrow_right_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow_right_btn.pressed.connect(func(): _step_keepsake(1))
	root.add_child(arrow_right_btn)


func _step_keepsake(delta_idx: int) -> void:
	var n := WardrobeData.ITEMS.size()
	_select_keepsake((selected_idx + delta_idx + n) % n, true)


func _preview_bounds(root: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for node in root.find_children("*","MeshInstance3D",true,false):
		var part := node as MeshInstance3D
		if not part.mesh or not part.visible:
			continue
		var xform := part.transform
		var ancestor := part.get_parent() as Node3D
		while ancestor and ancestor != root:
			xform = ancestor.transform*xform
			ancestor = ancestor.get_parent() as Node3D
		var box := xform*part.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds


func _select_keepsake(idx: int, play_sfx: bool = true) -> void:
	selected_idx = clampi(idx, 0, WardrobeData.ITEMS.size() - 1)
	var info: Dictionary = WardrobeData.ITEMS[selected_idx]
	var iid: String = str(info["id"])

	for child in keepsake_holder.get_children():
		child.queue_free()

	var partner_var := "girl" if active_role == "boy" else "boy"
	var model := Keepsake3D.create_static_model(iid, false, partner_var)
	var sc: float = float(info.get("preview_scale", 1.5))
	# Fit the complete object, including chains and straps, around the
	# turntable pivot. Wearable offsets belong only to the character.
	var bounds := _preview_bounds(model)
	var longest := maxf(bounds.size.y,bounds.size.x)
	sc = minf(sc,1.419/maxf(longest,.01))
	model.scale = Vector3.ONE*sc
	model.position = -bounds.get_center()*sc
	keepsake_holder.add_child(model)

	# Pop-in tactile spring tween!
	keepsake_holder.scale = Vector3.ONE * 0.72
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(keepsake_holder, "scale", Vector3.ONE, 0.24)

	var acc: Color = info.get("accent", Color(1.0, 0.86, 0.56))
	keepsake_accent_light.light_color = acc
	ks_yaw = 0.28
	ks_pitch = 0.10
	ks_yaw_vel = 0.0
	ks_pitch_vel = 0.0
	ks_auto_spin = true

	if play_sfx:
		SoundFX.play("ui_click", -10.0, randf_range(0.95, 1.08))
		_spawn_sparkles(Vector3(PEDESTAL_LEFT_X, KEEPSAKE_ANCHOR_Y, 0.0), acc, 12)

	_refresh_ui()


func _rebuild_character(play_fx: bool = true) -> void:
	if char_model and is_instance_valid(char_model):
		char_model.queue_free()
		char_model = null

	char_model = Chibi3D.create(active_role, true)
	char_model.scale = Vector3.ONE * 1.06
	char_turntable.add_child(char_model)

	if play_fx:
		char_model.trigger_celebrate()
		var col := Color(0.56, 0.88, 1.0) if active_role == "boy" else Color(1.0, 0.72, 0.84)
		_spawn_sparkles(Vector3(PEDESTAL_RIGHT_X, 1.55, 0.0), col, 16)
		SoundFX.play("keepsake", -8.0, randf_range(0.96, 1.05))


func _on_toggle_equip_selected() -> void:
	var info: Dictionary = WardrobeData.ITEMS[selected_idx]
	var iid: String = str(info["id"])
	var now_on := WardrobeData.toggle_item(active_role, iid)
	if char_model and is_instance_valid(char_model):
		char_model.set_keepsake_equipped(iid, now_on)
		if now_on:
			char_model.trigger_celebrate()
			char_model.trigger_happy_expr()

	var role_cn := "男生" if active_role == "boy" else "女生"
	var acc: Color = info.get("accent", Color(1.0, 0.86, 0.56))
	if now_on:
		SoundFX.play("keepsake", -6.0, randf_range(0.98, 1.08))
		_spawn_sparkles(Vector3(PEDESTAL_RIGHT_X, 1.62, 0.0), acc, 18)
		_show_toast("已为%s穿戴「%s」，冒险关卡与主界面形象已同步更新！" % [role_cn, str(info["name"])])
	else:
		SoundFX.play("ui_click", -9.0, 0.86)
		_show_toast("已从%s身上卸下「%s」" % [role_cn, str(info["name"])])
	_refresh_ui()


func _on_switch_role() -> void:
	active_role = "girl" if active_role == "boy" else "boy"
	_rebuild_character(true)
	# If inspecting the Level 5 Perler portrait charm, also update to show the portrait crafted by this role!
	if str(WardrobeData.ITEMS[selected_idx]["id"]) == "perler_charm":
		_select_keepsake(selected_idx, false)
	var role_cn := "男生" if active_role == "boy" else "女生"
	_show_toast("已切换至「%s」试穿模型" % role_cn)
	_refresh_ui()


func _on_equip_all() -> void:
	WardrobeData.equip_all(active_role)
	if char_model and is_instance_valid(char_model):
		char_model.apply_wardrobe(WardrobeData.get_equipped(active_role))
		char_model.trigger_celebrate()
	SoundFX.play("victory", -8.0, 1.05)
	_spawn_sparkles(Vector3(PEDESTAL_RIGHT_X, 1.65, 0.0), Color(1.0, 0.90, 0.52), 26)
	var role_cn := "男生" if active_role == "boy" else "女生"
	_show_toast("已为%s穿戴全部 %d 件全章节专属信物！" % [role_cn, WardrobeData.ITEMS.size()])
	_refresh_ui()


func _on_clear_all() -> void:
	WardrobeData.clear_role(active_role)
	if char_model and is_instance_valid(char_model):
		char_model.apply_wardrobe([])
	SoundFX.play("ui_click", -9.0, 0.82)
	var role_cn := "男生" if active_role == "boy" else "女生"
	_show_toast("已卸下%s身上的全部信物，恢复经典初始装扮" % role_cn)
	_refresh_ui()


func _set_focus_mode(mode: String) -> void:
	focus_mode = mode
	if mode == "dual":
		target_zoom = 1.0
	elif mode == "keepsake":
		target_zoom = clampf(target_zoom, 1.05, 1.55)
	else:
		target_zoom = clampf(target_zoom, 0.95, 1.30)
	_refresh_ui()


func _adjust_zoom(delta_z: float) -> void:
	target_zoom = clampf(target_zoom + delta_z, 0.72, 2.55)
	_refresh_zoom_label()


func _reset_view() -> void:
	focus_mode = "dual"
	target_zoom = 1.0
	ks_yaw = 0.28
	ks_pitch = 0.10
	ks_yaw_vel = 0.0
	ks_pitch_vel = 0.0
	ks_auto_spin = true
	char_yaw = -0.26
	char_pitch = 0.0
	char_yaw_vel = 0.0
	char_pitch_vel = 0.0
	_refresh_ui()


func _show_toast(msg: String) -> void:
	if toast_lbl == null:
		return
	toast_lbl.text = msg
	toast_lbl.visible = true
	toast_lbl.modulate.a = 1.0
	toast_timer = 2.8


func _refresh_zoom_label() -> void:
	if zoom_lbl and is_instance_valid(zoom_lbl):
		zoom_lbl.text = "%d%%" % roundi(target_zoom * 100.0)


func _style_toggle_blade(btn: Button, active: bool) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	var sb_n: StyleBoxTexture
	var sb_h: StyleBoxTexture
	if active:
		sb_n = GameUI.make_chamfer_stylebox(
			Color(0.09, 0.36, 0.28, 0.96), Color(0.96, 0.84, 0.48, 0.98),
			Color(0.96, 0.84, 0.48, 0.35), 8, 4, Color(1.0, 0.90, 0.56, 1.0), 10, 6
		)
		sb_h = GameUI.make_chamfer_stylebox(
			Color(0.13, 0.46, 0.35, 0.99), Color(1.0, 0.93, 0.66, 1.0),
			Color(1.0, 0.93, 0.66, 0.52), 8, 5, Color(1.0, 0.95, 0.72, 1.0), 10, 6
		)
	else:
		sb_n = GameUI.make_chamfer_stylebox(
			Color(0.07, 0.14, 0.16, 0.90), Color(0.68, 0.66, 0.50, 0.82),
			Color(0.68, 0.66, 0.50, 0.22), 8, 3, Color(0.84, 0.76, 0.50, 0.80), 10, 6
		)
		sb_h = GameUI.make_chamfer_stylebox(
			Color(0.11, 0.23, 0.24, 0.96), Color(0.98, 0.88, 0.58, 0.98),
			Color(0.98, 0.88, 0.58, 0.42), 8, 4, Color(1.0, 0.92, 0.64, 1.0), 10, 6
		)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)


func _refresh_ui() -> void:
	var info: Dictionary = WardrobeData.ITEMS[selected_idx]
	var iid: String = str(info["id"])
	var role_cn := "男生" if active_role == "boy" else "女生"
	var equipped_list := WardrobeData.get_equipped(active_role)
	var is_on := equipped_list.has(iid)
	var cleared := bool(cleared_levels.get(int(info.get("level_num", 1)), false))
	var badge := "◆ 已通关收藏" if cleared else "◇ 典藏展品"

	item_title_lbl.text = str(info["name"])
	item_title_lbl.add_theme_color_override("font_color", (info.get("accent", Color(1.0, 0.94, 0.78)) as Color).lightened(0.28))
	var worn_tag := "  ·  ✦ 已穿戴" if is_on else ""
	item_meta_lbl.text = "(%d/%d)   [%s]   %s   ·   %s%s" % [
		selected_idx + 1, WardrobeData.ITEMS.size(), str(info["slot_label"]), str(info["chapter"]), badge, worn_tag
	]
	item_desc_lbl.text = str(info["desc"])

	role_status_lbl.text = "◆ %s实时试衣台  ·  已穿戴 %d / %d 件信物" % [role_cn, equipped_list.size(), WardrobeData.ITEMS.size()]
	var rc := Color(0.64, 0.90, 1.0) if active_role == "boy" else Color(1.0, 0.76, 0.88)
	role_status_lbl.add_theme_color_override("font_color", rc)

	equip_btn.text = ("从%s身上卸下" if is_on else "为%s穿戴此信物") % role_cn
	_style_toggle_blade(equip_btn, not is_on)

	role_btn.text = "试穿角色：%s ⇄ %s" % [role_cn, ("女生" if active_role == "boy" else "男生")]

	_style_toggle_blade(focus_dual_btn, focus_mode == "dual")
	_style_toggle_blade(focus_ks_btn, focus_mode == "keepsake")
	_style_toggle_blade(focus_char_btn, focus_mode == "character")
	_refresh_zoom_label()


func _spawn_sparkles(origin: Vector3, col: Color, count: int = 14) -> void:
	var mat := _mat(col.lightened(0.25), 0.15, 0.0, col, 2.2, 0.95)
	for i in range(count):
		var sp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var r := randf_range(0.024, 0.052)
		sm.radius = r; sm.height = r * 2.0; sm.radial_segments = 6; sm.rings = 4
		sp.mesh = sm; sp.material_override = mat.duplicate()
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.position = origin + Vector3(randf_range(-0.22, 0.22), randf_range(-0.25, 0.25), randf_range(-0.22, 0.22))
		add_child(sp)
		var a := randf_range(0.0, TAU)
		var spd := randf_range(0.65, 1.55)
		sparkles.append({
			"node": sp,
			"vel": Vector3(cos(a) * spd, randf_range(0.55, 1.55), sin(a) * spd),
			"t": 0.0,
			"life": randf_range(0.45, 0.80),
		})


func _is_mouse_on_keepsake_side(mpos: Vector2, vp_size: Vector2) -> bool:
	if focus_mode == "character":
		return false
	if mpos.y <= 58.0 or mpos.y >= vp_size.y - 122.0:
		return false
	if focus_mode == "keepsake":
		return true
	return mpos.x < vp_size.x * 0.50


func _is_mouse_over_keepsake_item(mpos: Vector2, vp_size: Vector2) -> bool:
	if focus_mode == "character" or camera == null or keepsake_turntable == null:
		return false
	if mpos.y <= 58.0 or mpos.y >= vp_size.y - 122.0:
		return false
	var center := camera.unproject_position(keepsake_turntable.global_position)
	var rad_x := (265.0 if focus_mode == "keepsake" else 185.0) * clampf(zoom_level, 0.85, 1.65)
	var rad_y := (240.0 if focus_mode == "keepsake" else 195.0) * clampf(zoom_level, 0.85, 1.65)
	var dx := (mpos.x - center.x) / maxf(rad_x, 1.0)
	var dy := (mpos.y - center.y) / maxf(rad_y, 1.0)
	return (dx * dx + dy * dy) <= 1.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				back_to_select.emit()
				get_viewport().set_input_as_handled()
			KEY_LEFT, KEY_A:
				_step_keepsake(-1)
				get_viewport().set_input_as_handled()
			KEY_RIGHT, KEY_D:
				_step_keepsake(1)
				get_viewport().set_input_as_handled()
			KEY_SPACE, KEY_ENTER:
				_on_toggle_equip_selected()
				get_viewport().set_input_as_handled()
			KEY_TAB:
				_on_switch_role()
				get_viewport().set_input_as_handled()
			KEY_R:
				_reset_view()
				get_viewport().set_input_as_handled()
			KEY_EQUAL, KEY_KP_ADD:
				_adjust_zoom(0.22)
				get_viewport().set_input_as_handled()
			KEY_MINUS, KEY_KP_SUBTRACT:
				_adjust_zoom(-0.22)
				get_viewport().set_input_as_handled()

	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		var vp_size := get_viewport().get_visible_rect().size
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				if mb.position.y > 58.0 and mb.position.y < vp_size.y - 122.0:
					last_mouse_pos = mb.position
					if focus_mode == "keepsake":
						drag_target = "keepsake"
					elif focus_mode == "character":
						drag_target = "character"
					else:
						drag_target = "keepsake" if mb.position.x < vp_size.x * 0.5 else "character"
					if drag_target == "keepsake":
						ks_auto_spin = false
			else:
				drag_target = ""
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			# Hovering over the keepsake item -> Wheel UP switches to Previous Keepsake!
			if not mb.ctrl_pressed and _is_mouse_over_keepsake_item(mb.position, vp_size):
				_step_keepsake(-1)
			else:
				if focus_mode == "dual" and target_zoom >= 1.25:
					focus_mode = "keepsake" if mb.position.x < vp_size.x * 0.5 else "character"
					_refresh_ui()
				_adjust_zoom(0.18)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			# Hovering over the keepsake item -> Wheel DOWN switches to Next Keepsake!
			if not mb.ctrl_pressed and _is_mouse_over_keepsake_item(mb.position, vp_size):
				_step_keepsake(1)
			else:
				_adjust_zoom(-0.18)
				if focus_mode != "dual" and target_zoom <= 0.98:
					focus_mode = "dual"
					_refresh_ui()

	elif event is InputEventMouseMotion and drag_target != "":
		var mm: InputEventMouseMotion = event
		var rel: Vector2 = mm.relative
		if drag_target == "keepsake":
			ks_yaw += rel.x * 0.0115
			ks_pitch = clampf(ks_pitch + rel.y * 0.0095, -1.42, 1.42)
			ks_yaw_vel = rel.x * 0.085
			ks_pitch_vel = rel.y * 0.055
		elif drag_target == "character":
			char_yaw += rel.x * 0.0115
			char_pitch = clampf(char_pitch + rel.y * 0.0065, -0.42, 0.58)
			char_yaw_vel = rel.x * 0.085
			char_pitch_vel = rel.y * 0.040


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var t := Time.get_ticks_msec() * 0.001

	# 1. Silky inertial damping + optional gentle turntable showcase spin
	if drag_target != "keepsake":
		if ks_auto_spin:
			ks_yaw += dt * 0.42
		else:
			ks_yaw += ks_yaw_vel * dt * 2.4
			ks_pitch = clampf(ks_pitch + ks_pitch_vel * dt * 2.0, -1.42, 1.42)
			ks_yaw_vel = lerpf(ks_yaw_vel, 0.0, minf(1.0, dt * 6.5))
			ks_pitch_vel = lerpf(ks_pitch_vel, 0.0, minf(1.0, dt * 7.5))

	if drag_target != "character":
		char_yaw += char_yaw_vel * dt * 2.4
		char_pitch = clampf(char_pitch + char_pitch_vel * dt * 2.0, -0.42, 0.58)
		char_yaw_vel = lerpf(char_yaw_vel, 0.0, minf(1.0, dt * 6.5))
		char_pitch_vel = lerpf(char_pitch_vel, 0.0, minf(1.0, dt * 7.5))

	if keepsake_turntable:
		keepsake_turntable.position.y = KEEPSAKE_ANCHOR_Y + sin(t * 2.2) * 0.045
		keepsake_turntable.rotation = Vector3(ks_pitch, ks_yaw, 0.0)
	if keepsake_ring:
		keepsake_ring.rotation.y = ks_yaw

	if char_turntable:
		char_turntable.rotation = Vector3(char_pitch, char_yaw, 0.0)
	if char_ring:
		char_ring.rotation.y = char_yaw

	if char_model and is_instance_valid(char_model):
		char_model.update_anim(false, false, dt)
		if char_model.head_node and is_instance_valid(char_model.head_node):
			var gaze_t := Time.get_ticks_msec() * 0.001
			var target_head_yaw := clampf(sin(gaze_t * 0.7) * 0.12 - char_turntable.rotation.y * 0.18, -0.26, 0.26)
			char_model.head_node.rotation.y = lerpf(char_model.head_node.rotation.y, target_head_yaw, minf(1.0, dt * 6.0))
	if char_ring and is_instance_valid(char_ring):
		var halo_ring := char_ring.get_node_or_null("CharHaloRing") as MeshInstance3D
		if halo_ring and halo_ring.material_override is StandardMaterial3D:
			var hm := halo_ring.material_override as StandardMaterial3D
			hm.emission_energy_multiplier = 0.55 + 0.22 * sin(Time.get_ticks_msec() * 0.0024)

	# 2. Smooth exponential camera zoom & focus glide
	zoom_level = lerpf(zoom_level, target_zoom, minf(1.0, dt * 9.0))
	var cam_tgt := _compute_camera_targets()
	cam_cur_pos = cam_cur_pos.lerp(cam_tgt["pos"], minf(1.0, dt * 8.5))
	cam_cur_look = cam_cur_look.lerp(cam_tgt["look"], minf(1.0, dt * 8.5))
	camera.look_at_from_position(cam_cur_pos, cam_cur_look, Vector3.UP)

	# 3. Drifting warm museum motes
	for dm in dust_motes:
		var n: Node3D = dm["node"]
		if is_instance_valid(n):
			var bp: Vector3 = dm["base"]
			var ph: float = float(dm["phase"])
			var sp: float = float(dm["spd"])
			n.position = bp + Vector3(sin(t * sp + ph) * 0.20, sin(t * sp * 1.3 + ph) * 0.16, cos(t * sp * 0.8 + ph) * 0.18)

	# 4. Equip / Switch Sparkle Bursts
	for i in range(sparkles.size() - 1, -1, -1):
		var sp: Dictionary = sparkles[i]
		var n: MeshInstance3D = sp["node"]
		sp["t"] = float(sp["t"]) + dt
		var u := float(sp["t"]) / float(sp["life"])
		if not is_instance_valid(n) or u >= 1.0:
			if is_instance_valid(n):
				n.queue_free()
			sparkles.remove_at(i)
		else:
			var vel: Vector3 = sp["vel"]
			vel.y -= 1.6 * dt
			sp["vel"] = vel
			n.position += vel * dt
			n.scale = Vector3.ONE * maxf(0.01, (1.0 - u) * 1.15)
			var mat: StandardMaterial3D = n.material_override
			if mat:
				mat.albedo_color.a = (1.0 - u) * 0.92

	# 5. Hover-triggered Left / Right Keepsake Swap Arrows positioned right beside the showcased keepsake!
	if arrow_left_btn and arrow_right_btn and camera and keepsake_turntable:
		var vp_size := get_viewport().get_visible_rect().size
		var mpos := get_viewport().get_mouse_position()
		var show_arrows := force_show_arrows_for_preview or _is_mouse_on_keepsake_side(mpos, vp_size)
		var target_a := 1.0 if (show_arrows and focus_mode != "character") else 0.0
		arrows_alpha = lerpf(arrows_alpha, target_a, minf(1.0, dt * 14.0))
		var ks_scr := camera.unproject_position(keepsake_turntable.global_position)
		var span_x := (285.0 if focus_mode == "keepsake" else 208.0) * clampf(zoom_level, 0.85, 1.45)
		var ay := clampf(ks_scr.y - 34.0, 96.0, vp_size.y - 210.0)
		var lx := clampf(ks_scr.x - span_x - 23.0, 18.0, vp_size.x * 0.45)
		var rx := clampf(ks_scr.x + span_x - 23.0, lx + 120.0, vp_size.x - 64.0)
		arrow_left_btn.position = Vector2(lx, ay)
		arrow_right_btn.position = Vector2(rx, ay)
		arrow_left_btn.modulate.a = arrows_alpha
		arrow_right_btn.modulate.a = arrows_alpha
		var interactive := arrows_alpha > 0.25
		arrow_left_btn.mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
		arrow_right_btn.mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE

	# 6. Toast fade
	if toast_timer > 0.0:
		toast_timer -= dt
		if toast_timer < 0.45 and toast_lbl:
			toast_lbl.modulate.a = clampf(toast_timer / 0.45, 0.0, 1.0)
		if toast_timer <= 0.0 and toast_lbl:
			toast_lbl.visible = false
