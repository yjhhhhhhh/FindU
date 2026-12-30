extends Node3D
class_name SquishyMiniGameScene

## Independent Relaxing ASMR Mini-Game: 「脆皮捏捏屋」(Crispy Wax Squishy House)
## - Pure ASMR mode (no BGM while inside; BGM resumes automatically on exit).
## - Left-click press/hold: progressive deeper squeeze; 4 slow-rising memory-foam dents with a soft rebound.
## - Space + Left-click drag: grab, lift high & drop with realistic progressive height-based pancake
##   compression, or press hard down onto the desk mat!
## - Right-click ON squishy: rotate that squishy (yaw + tilt inspection).
## - Right-click OUTSIDE squishy: orbit the entire 3D studio scene 360° around the desk!

signal back_to_select
signal restart_level

var display_mode: String = "boy"  # "boy" | "girl" | "both"
var squeeze_count: int = 0

# Audio & 3D Scene
var audio: SquishyAudio
var camera: Camera3D
var flake_root: Node3D
var boy_toy: SquishyToy3D
var girl_toy: SquishyToy3D
var active_toys: Array[SquishyToy3D] = []
var fairy_orbs: Array[Dictionary] = []

# 360° Scene Camera Orbit State
var scene_orbit_yaw: float = 0.0
var scene_orbit_yaw_target: float = 0.0
var cam_pitch: float = 0.28
var cam_pitch_target: float = 0.28
var cam_zoom: float = 1.0
var cam_zoom_target: float = 1.0
var cam_base_dist: float = 2.86
var cam_look_pos := Vector3(0.0, 0.56, 0.0)

# Pointer Squeeze & Dual-Context Right-Click State
var is_left_down: bool = false
var right_drag_mode: String = ""  # "" | "toy" | "scene"
var right_drag_toy: SquishyToy3D = null
var right_drag_last := Vector2.ZERO

var press_toy: SquishyToy3D = null
var press_start_time: float = 0.0
var press_start_screen := Vector2.ZERO
var press_drag_dist: float = 0.0
var press_depth := 1.0
var press_hold_time: float = 0.0
var last_hit_world := Vector3.ZERO
var last_hit_normal := Vector3(0, 0, 1)
var hold_crack_accum: float = 0.0

# Space + Left-Drag Grab / Lift / Table-Crush State
var grab_toy: SquishyToy3D = null
var grab_plane: Plane = Plane(Vector3(0, 0, 1), 0.0)
var grab_offset := Vector3.ZERO

# Minimalist Anti-Slop HUD
var ui_layer: CanvasLayer
var hud_label: Label
var hint_label: Label
var toast_panel: Control
var toast_label: Label
var toast_timer: float = 0.0
var integrity_fill: ColorRect
var mode_btns: Dictionary = {}
var hud_buttons: Array[Button] = []


func init_role(p_role: String) -> void:
	display_mode = "girl" if p_role == "girl" else "boy"


func _ready() -> void:
	SoundFX.set_bgm_suppressed(true)
	audio = SquishyAudio.new()
	add_child(audio)

	_build_lighting_and_env()
	_build_cozy_desk_studio()
	_build_toys()
	_build_camera()
	_build_hud()
	_apply_display_mode(display_mode, false)


func _mat(col: Color, rough: float = 0.65, metal: float = 0.0, emit_col: Color = Color.BLACK, emit_e: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = metal
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m


func _box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, pos: Vector3, tr: float, br: float, h: float, mat: Material, seg: int = 28, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = tr
	cm.bottom_radius = br
	cm.height = h
	cm.radial_segments = seg
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, pos: Vector3, sc: Vector3, mat: Material, seg: int = 16, rings: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = seg
	sm.rings = rings
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = sc
	parent.add_child(mi)
	return mi


func _build_lighting_and_env() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.08, 0.07, 0.11)
	smat.sky_horizon_color = Color(0.20, 0.15, 0.14)
	smat.ground_bottom_color = Color(0.08, 0.06, 0.06)
	smat.ground_horizon_color = Color(0.16, 0.12, 0.10)
	sky.sky_material = smat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.46, 0.42)
	env.ambient_light_energy = 0.46
	env.fog_enabled = true
	env.fog_light_color = Color(0.18, 0.13, 0.12)
	env.fog_density = 0.040
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var lamp_key := DirectionalLight3D.new()
	lamp_key.light_color = Color(1.0, 0.90, 0.76)
	lamp_key.light_energy = .455
	CraftMesh.stage_shadows(lamp_key,10.)
	lamp_key.rotation_degrees = Vector3(-44, 28, 0)
	add_child(lamp_key)

	var cool_rim := DirectionalLight3D.new()
	cool_rim.light_color = Color(0.54, 0.74, 0.98)
	cool_rim.light_energy = 0.28
	cool_rim.rotation_degrees = Vector3(-24, -142, 0)
	add_child(cool_rim)

	var desk_omni := OmniLight3D.new()
	desk_omni.light_color = Color(1.0, 0.87, 0.64)
	desk_omni.light_energy = .287
	desk_omni.omni_range = 7.0
	desk_omni.position = Vector3(-0.75, 2.25, 0.95)
	add_child(desk_omni)


func _build_cozy_desk_studio() -> void:
	# 360°-enclosed cozy warm workshop studio so orbiting the scene camera looks finished from EVERY angle!
	var wood_desk := HomeFurniture3D.wood_mat(Color("995e43"))
	var wood_dark := HomeFurniture3D.wood_mat(Color("5b382c"))
	var wall_warm := HomeFurniture3D.surface(Color("79645e"),HomeFurniture3D.Finish.PLASTER)
	Atelier.panel(self,Vector3(0.,-.14,-4.73),11.47,1.06,Color("405c57"))
	Atelier.garland(self,Vector3(-3.6,1.57,-4.36),7.2)
	for d in [-1.,1.]:
		HomeFurniture3D.add_potted_plant(self,Vector3(1.93*d,0.,-2.96),1.04,Color("528882") if d<0 else Color("c4835f"),Color("4d875c"),true)
		HomeFurniture3D.add_wall_painting(self,Vector3(2.66*d,.986,-4.534),Vector2(1.105,1.292),0,preload("res://assets/home/forest_walk.svg") if d<0 else preload("res://assets/home/moon_river.svg"))
		for j in range(3):
			Atelier.canister(self,Vector3(d*(1.08+.34*j),0,-2.19),[Color("cb8453"),Color("3b7973"),Color("d58d8a")][j],1.14-.13*j)
	_box(self, Vector3(0.0, -0.14, 0.0), Vector3(11.8, 0.28, 10.6), wood_desk)
	_box(self, Vector3(0.0, 2.4, -4.9), Vector3(12.6, 5.6, 0.25), wall_warm)
	_box(self, Vector3(0.0, 2.4, 5.2), Vector3(12.6, 5.6, 0.25), wall_warm)
	_box(self, Vector3(-5.8, 2.4, 0.15), Vector3(0.25, 5.6, 10.6), wall_warm)
	_box(self, Vector3(5.8, 2.4, 0.15), Vector3(0.25, 5.6, 10.6), wall_warm)

	# Soft Oatmeal-Rose Silicone Desk Mat
	var mat_pad := HomeFurniture3D.surface(Color("ba8882"),HomeFurniture3D.Finish.RUG,1.5)
	var mat_rim := _mat(Color(0.78, 0.70, 0.62), 0.58)
	_cyl(self, Vector3(0.0, 0.004, 0.0), 1.56, 1.60, 0.012, mat_rim, 48)
	_cyl(self, Vector3(0.0, 0.008, 0.0), 1.48, 1.50, 0.010, mat_pad, 48)

	# Warm Brass Desk Lamp on back-left corner
	var brass_mat := _mat(Color(0.90, 0.76, 0.42), 0.26, 0.78)
	var lamp_bulb := _mat(Color(1.0, 0.92, 0.68), 0.16, 0.0, Color(1.0, 0.86, 0.52), 2.2)
	var lamp_pos := Vector3(-1.71, 0.0, -1.62)
	_cyl(self, lamp_pos + Vector3(0, 0.04, 0), 0.22, 0.26, 0.08, brass_mat, 20)
	_cyl(self, lamp_pos + Vector3(0.08, 0.72, 0.06), 0.025, 0.032, 1.38, brass_mat, 12, Vector3(8, 0, -10))
	_cyl(self, lamp_pos + Vector3(0.32, 1.44, 0.22), 0.16, 0.34, 0.28, _mat(Color(0.96, 0.88, 0.72), 0.48), 20, Vector3(24, 0, -24))
	_sphere(self, lamp_pos + Vector3(0.36, 1.34, 0.26), Vector3(0.20, 0.20, 0.20), lamp_bulb, 12, 8)

	# Miniature Ceramic Warm Wax-Dipping Pot on back-right corner
	var pot_pos := Vector3(1.545, 0.0, -1.56)
	var ceramic_pot := _mat(Color(0.92, 0.87, 0.80), 0.26, 0.04)
	var molten_wax := _mat(Color(1.0, 0.97, 0.90), 0.14, 0.0, Color(1.0, 0.94, 0.76), 0.48)
	_cyl(self, pot_pos + Vector3(0, 0.22, 0), 0.30, 0.26, 0.44, ceramic_pot, 24)
	_cyl(self, pot_pos + Vector3(0, 0.42, 0), 0.26, 0.26, 0.04, molten_wax, 24)
	_cyl(self, pot_pos + Vector3(0.24, 0.48, 0.04), 0.018, 0.018, 0.46, wood_dark, 10, Vector3(0, 0, -34))

	_cyl(self,pot_pos+Vector3.UP*.264,.294,.29,.103,_mat(Color("447976")),24)
	for h in [.192,.33,.435]:
		_cyl(self,pot_pos+Vector3.UP*h,.303 if h>.4 else .298,.296,.013,brass_mat,28)
	for d in [-1.,1.]:
		var handle := TorusMesh.new()
		handle.inner_radius = .064
		handle.outer_radius = .092
		CraftMesh.put(self,handle,pot_pos+Vector3(.328*d,.312,0),ceramic_pot).rotation.x = PI*.5
	HomeFurniture3D.contact(self,pot_pos+Vector3.UP*.006,Vector2(.84,.76),.61)
	HomeFurniture3D.contact(self,lamp_pos+Vector3.UP*.006,Vector2(.72,.63),.52)
	# Rear Wooden Shelf & Ambient Bokeh Fairy Lights wrapping around the cozy room
	_box(self, Vector3(0.0, 1.65, -4.55), Vector3(6.4, 0.10, 0.42), wood_dark)
	var orb_cols := [
		Color(1.0, 0.84, 0.52, 0.55),
		Color(1.0, 0.74, 0.72, 0.48),
		Color(0.80, 0.94, 0.88, 0.46),
	]
	for i in range(16):
		var ang := float(i) / 16.0 * TAU + 0.2
		var rad := 4.15 + sin(float(i) * 2.1) * 0.25
		var ox := cos(ang) * rad
		var oz := sin(ang) * rad
		var oy := 1.35 + sin(float(i) * 1.3) * 0.45
		var oc: Color = orb_cols[i % orb_cols.size()]
		var om := _mat(oc, 0.2, 0.0, Color(oc.r, oc.g, oc.b), 1.65, oc.a)
		var sc := randf_range(0.12, 0.22)
		var orb := _sphere(self, Vector3(ox, oy, oz), Vector3.ONE * sc, om, 12, 8)
		fairy_orbs.append({"node": orb, "base": Vector3(ox, oy, oz), "phase": float(i) * 0.78, "scale": sc})

	flake_root = Node3D.new()
	add_child(flake_root)


func _build_toys() -> void:
	boy_toy = SquishyToy3D.create("boy", flake_root)
	boy_toy.process_priority = -1
	boy_toy.fully_cracked.connect(_on_toy_fully_cracked)
	boy_toy.landed_on_desk.connect(_on_toy_landed)
	add_child(boy_toy)

	girl_toy = SquishyToy3D.create("girl", flake_root)
	girl_toy.process_priority = -1
	girl_toy.fully_cracked.connect(_on_toy_fully_cracked)
	girl_toy.landed_on_desk.connect(_on_toy_landed)
	add_child(girl_toy)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 34.0
	add_child(camera)
	_update_camera_immediate()


func _update_camera_immediate() -> void:
	if camera == null:
		return
	var dist := cam_base_dist * cam_zoom
	var cp := cos(cam_pitch)
	var sp := sin(cam_pitch)
	var pos := cam_look_pos + Vector3(sin(scene_orbit_yaw) * cp * dist, sp * dist, cos(scene_orbit_yaw) * cp * dist)
	camera.look_at_from_position(pos, cam_look_pos, Vector3.UP)


func _register_hud_btn(btn: Button) -> void:
	# CRITICAL: FOCUS_NONE guarantees pressing Space to grab the squishy NEVER triggers a focused UI button!
	btn.focus_mode = Control.FOCUS_NONE
	hud_buttons.append(btn)


func _build_hud() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 2
	add_child(ui_layer)

	var hud_parts := GameUI.build_level_hud(ui_layer, Color(1.0, 0.86, 0.56), _open_settings)
	hud_label = hud_parts["hud_label"]
	hint_label = hud_parts["hint_label"]
	hint_label.text = "左键轻拍 · 长按压扁 · 拖动拉伸    Space + 左键提起 / 下压    右键旋转    滚轮缩放    R 重新裹蜡"
	toast_panel = hud_parts["toast_panel"]
	toast_label = hud_parts["toast_label"]
	toast_panel.offset_top = -172
	toast_panel.offset_bottom = -96
	toast_panel.visible = false

	var root_ctrl: Control = hud_parts["root"]
	# Ensure top-right Settings button also uses FOCUS_NONE and is tracked in hud_buttons
	for ch in root_ctrl.get_children():
		if ch is Button:
			_register_hud_btn(ch as Button)

	var bar_bg := ColorRect.new()
	bar_bg.position = Vector2(28, 88)
	bar_bg.size = Vector2(286, 6)
	bar_bg.color = Color(0.06, 0.09, 0.10, 0.78)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(bar_bg)

	integrity_fill = ColorRect.new()
	integrity_fill.position = Vector2(0, 0)
	integrity_fill.size = Vector2(286, 6)
	integrity_fill.color = Color(0.99, 0.94, 0.80, 0.96)
	integrity_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(integrity_fill)

	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_left = -390
	bar.offset_right = 390
	bar.offset_top = -64
	bar.offset_bottom = -16
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(bar)

	var b_boy := GameUI.make_blade_button("男生捏捏", false, Vector2(126, 42), 15)
	b_boy.pressed.connect(func(): _apply_display_mode("boy", true))
	_register_hud_btn(b_boy)
	bar.add_child(b_boy)
	mode_btns["boy"] = b_boy

	var b_girl := GameUI.make_blade_button("女生捏捏", false, Vector2(126, 42), 15)
	b_girl.pressed.connect(func(): _apply_display_mode("girl", true))
	_register_hud_btn(b_girl)
	bar.add_child(b_girl)
	mode_btns["girl"] = b_girl

	var b_both := GameUI.make_blade_button("双人同框", false, Vector2(126, 42), 15)
	b_both.pressed.connect(func(): _apply_display_mode("both", true))
	_register_hud_btn(b_both)
	bar.add_child(b_both)
	mode_btns["both"] = b_both

	var b_dip := GameUI.make_blade_button("重蘸白蜡 [R]", true, Vector2(148, 42), 15)
	b_dip.pressed.connect(_trigger_redip_all)
	_register_hud_btn(b_dip)
	bar.add_child(b_dip)

	var b_back := GameUI.make_blade_button("返回主菜单", false, Vector2(132, 42), 15)
	b_back.pressed.connect(func(): back_to_select.emit())
	_register_hud_btn(b_back)
	bar.add_child(b_back)

	_refresh_hud()


func _apply_display_mode(mode: String, with_toast: bool = true) -> void:
	display_mode = mode
	_release_all_interactions()

	active_toys.clear()
	if mode == "boy":
		boy_toy.visible = true
		boy_toy.position = Vector3(0.0, 0.0, 0.0)
		boy_toy.vel_world = Vector3.ZERO
		boy_toy.scale = Vector3.ONE * 1.00
		girl_toy.visible = false
		girl_toy.position = Vector3(0.0, -20.0, 0.0)
		active_toys.append(boy_toy)
		cam_base_dist = 2.86
		cam_look_pos = Vector3(0.0, 0.56, 0.0)
	elif mode == "girl":
		girl_toy.visible = true
		girl_toy.position = Vector3(0.0, 0.0, 0.0)
		girl_toy.vel_world = Vector3.ZERO
		girl_toy.scale = Vector3.ONE * 1.00
		boy_toy.visible = false
		boy_toy.position = Vector3(0.0, -20.0, 0.0)
		active_toys.append(girl_toy)
		cam_base_dist = 2.86
		cam_look_pos = Vector3(0.0, 0.56, 0.0)
	else:
		boy_toy.visible = true
		girl_toy.visible = true
		boy_toy.position = Vector3(-0.62, 0.0, 0.0)
		girl_toy.position = Vector3(0.62, 0.0, 0.0)
		boy_toy.vel_world = Vector3.ZERO
		girl_toy.vel_world = Vector3.ZERO
		boy_toy.supported_by_other = false
		girl_toy.supported_by_other = false
		boy_toy.scale = Vector3.ONE * 0.86
		girl_toy.scale = Vector3.ONE * 0.86
		active_toys.append(boy_toy)
		active_toys.append(girl_toy)
		cam_base_dist = 3.32
		cam_look_pos = Vector3(0.0, 0.52, 0.0)

	for k in mode_btns.keys():
		var btn: Button = mode_btns[k]
		var is_cur: bool = (k == display_mode)
		btn.modulate = Color(1.0, 0.96, 0.78) if is_cur else Color(0.80, 0.84, 0.84)

	_refresh_hud()
	if with_toast:
		var msg := "已切换为男生款脆皮捏捏~" if mode == "boy" else ("已切换为女生款脆皮捏捏~" if mode == "girl" else "双人并排模式开启！按住 Space+左键可分别提起或下压两个团子哦~")
		_show_toast(msg, 2.4)


func _release_all_interactions() -> void:
	is_left_down = false
	press_toy = null
	right_drag_mode = ""
	right_drag_toy = null
	if grab_toy != null:
		grab_toy.end_grab()
		grab_toy = null
	if boy_toy:
		boy_toy.release_press()
	if girl_toy:
		girl_toy.release_press()


func _get_combined_integrity() -> float:
	if active_toys.is_empty():
		return 1.0
	var s := 0.0
	for ty in active_toys:
		s += ty.wax_integrity
	return s / float(active_toys.size())


func _get_stage_name(integ: float) -> String:
	if integ >= 0.65:
		return "完整脆皮"
	elif integ >= 0.20:
		return "酥脆裂纹"
	elif integ > 0.01:
		return "慢回弹绵软"
	return "全碎慢回弹"


func _refresh_hud() -> void:
	if hud_label == null:
		return
	var integ := _get_combined_integrity()
	var pct := roundi(integ * 100.0)
	var stage_txt := _get_stage_name(integ)
	hud_label.text = "脆皮捏捏屋   ◆ 白蜡脆壳 %d%%（%s）   ◆ 已捏 %d 下" % [pct, stage_txt, squeeze_count]
	if integrity_fill:
		integrity_fill.size.x = 286.0 * clampf(integ, 0.0, 1.0)
		if integ >= 0.65:
			integrity_fill.color = Color(0.99, 0.95, 0.84, 0.96)
		elif integ >= 0.20:
			integrity_fill.color = Color(0.99, 0.82, 0.50, 0.96)
		else:
			integrity_fill.color = Color(0.62, 0.92, 0.84, 0.96)


func _show_toast(msg: String, duration: float = 2.6) -> void:
	if toast_label == null:
		return
	toast_label.text = msg
	toast_timer = duration
	GameUI.animate_toast_in(toast_panel)


func _on_toy_fully_cracked(toy: SquishyToy3D) -> void:
	SoundFX.play("keepsake", -6.5, 1.06)
	var nm := "男生款" if toy.role == "boy" else "女生款"
	_show_toast("%s白蜡脆壳已全部捏碎！现在是最治愈的慢回弹绵软捏捏，也可随时点击「重蘸白蜡」换新壳~" % nm, 3.8)
	GameUI.pulse_hud(hud_label)


func _on_toy_landed(toy: SquishyToy3D, impact_spd: float, cracked_amt: float) -> void:
	audio.play_land(toy.wax_integrity, impact_spd, cracked_amt)
	if impact_spd > 1.8 and cracked_amt <= 0.001:
		GameJuice.add_trauma(clampf(impact_spd * 0.018, 0.02, 0.09))
	_refresh_hud()


func _trigger_redip_all() -> void:
	_release_all_interactions()
	audio.play_dip_restore()
	for ty in active_toys:
		ty.start_redip_wax()
	_show_toast("温热白蜡重新裹上啦！崭新酥脆的白蜡外壳马上凝固~", 2.5)
	_refresh_hud()


func _open_settings() -> void:
	_release_all_interactions()
	var sui := SettingsUI.open(self, true)
	sui.restart_requested.connect(func(): _trigger_redip_all())
	sui.back_to_menu_requested.connect(func(): back_to_select.emit())


func _raycast_toy(screen_pos: Vector2) -> Dictionary:
	## Exact live analytical raycast against all visible squishies (zero physics-server lag, zero dead spots!)
	if camera == null:
		return {}
	var ro := camera.project_ray_origin(screen_pos)
	var rd := camera.project_ray_normal(screen_pos)
	var best_hit: Dictionary = {}
	var best_dist := 1e9
	for ty in active_toys:
		if not ty.visible:
			continue
		var h := ty.raycast_world(ro, rd)
		if not h.is_empty():
			var d: float = float(h["dist"])
			if d < best_dist:
				best_dist = d
				best_hit = h
	return best_hit


func _pick_nearest_toy_for_grab(screen_pos: Vector2) -> SquishyToy3D:
	var hit := _raycast_toy(screen_pos)
	if not hit.is_empty():
		return hit["toy"] as SquishyToy3D
	var best_t: SquishyToy3D = null
	var best_d := 220.0
	for ty in active_toys:
		if not ty.visible or camera == null:
			continue
		var sp := camera.unproject_position(ty.global_position + Vector3(0, 0.52, 0))
		var d := sp.distance_to(screen_pos)
		if d < best_d:
			best_d = d
			best_t = ty
	return best_t


func _project_on_grab_plane(screen_pos: Vector2) -> Variant:
	if camera == null:
		return null
	var ro := camera.project_ray_origin(screen_pos)
	var rd := camera.project_ray_normal(screen_pos)
	return grab_plane.intersects_ray(ro, rd)


func _start_grab_at(screen_pos: Vector2) -> bool:
	var target_toy := _pick_nearest_toy_for_grab(screen_pos)
	if target_toy == null or camera == null:
		return false
	if press_toy != null:
		press_toy.release_press()
		press_toy = null
	grab_toy = target_toy
	var plane_nrm := camera.global_transform.basis.z.normalized()
	grab_plane = Plane(plane_nrm, grab_toy.global_position + Vector3(0, 0.50, 0))
	var p_hit: Variant = _project_on_grab_plane(screen_pos)
	if p_hit != null:
		grab_offset = (p_hit as Vector3) - grab_toy.global_position
	else:
		grab_offset = Vector3(0, 0.50, 0)
	grab_toy.begin_grab(grab_toy.global_position)
	audio.play_pat(grab_toy.wax_integrity)
	return true


func _finish_grab() -> void:
	if grab_toy == null:
		return
	var released_crush := grab_toy.end_grab()
	if released_crush > 0.14:
		audio.play_rebound(grab_toy.wax_integrity, released_crush * 1.4)
	grab_toy = null


func _is_over_ui(screen_pos: Vector2) -> bool:
	for btn in hud_buttons:
		if is_instance_valid(btn) and btn.visible and btn.get_global_rect().has_point(screen_pos):
			return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_all_interactions()


func _input(event: InputEvent) -> void:
	# Releasing a stretched toy over a HUD button must also let it go.
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and is_left_down:
		_end_squeeze()
		get_viewport().set_input_as_handled()


func _end_squeeze() -> void:
	if grab_toy != null:
		_finish_grab()
	elif press_toy != null:
		var reb := press_toy.release_press()
		if Time.get_ticks_msec() * .001 - press_start_time < .16 and press_drag_dist < 15:
			press_toy.trigger_pat(last_hit_world, last_hit_normal)
			audio.play_pat(press_toy.wax_integrity)
		else:
			audio.play_rebound(press_toy.wax_integrity, reb)
	is_left_down = false
	press_toy = null
	_refresh_hud()


func _finger_pressure() -> float:
	return .63 + .47 * (1.0 - exp(-press_hold_time * 5.4))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ek := event as InputEventKey
		if ek.keycode == KEY_SPACE:
			if ek.pressed and not ek.echo and is_left_down and grab_toy == null:
				_start_grab_at(get_viewport().get_mouse_position())
			elif not ek.pressed and grab_toy != null:
				_finish_grab()
			return

		if ek.pressed and not ek.echo:
			if ek.keycode == KEY_ESCAPE:
				_open_settings()
				return
			elif ek.keycode == KEY_R:
				_trigger_redip_all()
				return
			elif ek.keycode == KEY_M:
				var m := SoundFX.toggle_mute()
				_show_toast("音效已静音" if m else "音效已开启~", 2.0)
				return
			elif ek.keycode == KEY_1:
				_apply_display_mode("boy", true)
				return
			elif ek.keycode == KEY_2:
				_apply_display_mode("girl", true)
				return
			elif ek.keycode == KEY_3:
				_apply_display_mode("both", true)
				return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			cam_zoom_target = clampf(cam_zoom_target - 0.08, 0.72, 1.42)
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			cam_zoom_target = clampf(cam_zoom_target + 0.08, 0.72, 1.42)
			return
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				right_drag_last = mb.position
				var r_hit := _raycast_toy(mb.position)
				if not r_hit.is_empty():
					# Right-click ON squishy -> rotate THAT squishy!
					right_drag_mode = "toy"
					right_drag_toy = r_hit["toy"] as SquishyToy3D
				else:
					# Right-click OUTSIDE squishy -> orbit the entire 3D scene!
					right_drag_mode = "scene"
					right_drag_toy = null
			else:
				right_drag_mode = ""
				right_drag_toy = null
			return
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _is_over_ui(mb.position):
					return
				is_left_down = true
				if Input.is_key_pressed(KEY_SPACE):
					if _start_grab_at(mb.position):
						squeeze_count += 1
						_refresh_hud()
					return

				var hit := _raycast_toy(mb.position)
				if not hit.is_empty():
					press_toy = hit["toy"] as SquishyToy3D
					last_hit_world = hit["rest"] as Vector3
					press_depth = -camera.to_local(hit["pos"]).z
					last_hit_normal = hit["rest_normal"] as Vector3
					press_start_time = Time.get_ticks_msec() * 0.001
					press_start_screen = mb.position
					press_drag_dist = 0.0
					press_hold_time = 0.0
					hold_crack_accum = 0.0
					squeeze_count += 1

					var cracked := press_toy.apply_press_world(last_hit_world, last_hit_normal, _finger_pressure(), .49, false)
					audio.play_press(press_toy.wax_integrity, .65, 1.0, cracked)
					if cracked > 0.025:
						GameJuice.add_trauma(0.05)
					_refresh_hud()
			else:
				_end_squeeze()
			return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if right_drag_mode != "":
			var d := mm.position - right_drag_last
			right_drag_last = mm.position
			if right_drag_mode == "toy" and right_drag_toy != null:
				right_drag_toy.toy_yaw_target += d.x * 0.012
				right_drag_toy.toy_pitch_target = clampf(right_drag_toy.toy_pitch_target + d.y * 0.007, -0.42, 0.48)
			elif right_drag_mode == "scene":
				scene_orbit_yaw_target -= d.x * 0.0095
				cam_pitch_target = clampf(cam_pitch_target + d.y * 0.007, 0.08, 1.15)
			return

		if is_left_down and grab_toy != null:
			var p_hit: Variant = _project_on_grab_plane(mm.position)
			if p_hit != null:
				var target_w: Vector3 = (p_hit as Vector3) - grab_offset
				var cracked_bot := grab_toy.update_grab(target_w)
				if target_w.y < -0.10:
					var crush_d := clampf(-target_w.y * 0.85, 0.2, 1.0)
					if cracked_bot > 0.015:
						audio.play_press(grab_toy.wax_integrity, crush_d, 1.0, cracked_bot)
						GameJuice.add_trauma(0.04)
						_refresh_hud()
					else:
						audio.play_knead_grain(grab_toy.wax_integrity, crush_d, mm.relative.length() * 0.025, 0.0)
			return

		if is_left_down and press_toy != null:
			var step_px := mm.relative.length()
			press_drag_dist += step_px
			var delta_world := camera.project_position(mm.position, press_depth) - camera.project_position(press_start_screen, press_depth)
			press_toy.pull_skin(delta_world)
			if step_px < .5:
				return
			var hit := _raycast_toy(mm.position)
			if not hit.is_empty() and hit["toy"] == press_toy:
				var new_p: Vector3 = hit["rest"]
				var new_n: Vector3 = hit["rest_normal"]
				var move_3d := new_p.distance_to(last_hit_world)
				last_hit_world = new_p
				last_hit_normal = new_n
				var vel_est := clampf(move_3d * 24.0 + step_px * 0.022, 0.0, 2.0)
				var depth_t := _finger_pressure()
				var crack_p := clampf(move_3d * 2.2, 0.0, 0.32)
				var cracked := press_toy.apply_press_world(new_p, new_n, depth_t, crack_p, true)
				audio.play_knead_grain(press_toy.wax_integrity, depth_t, vel_est, cracked)
				if cracked > 0.02:
					GameJuice.add_trauma(0.032)
				_refresh_hud()


func _clamp_toy_desk_bounds(ty: SquishyToy3D) -> void:
	ty.position.x = clampf(ty.position.x, -1.35, 1.35)
	ty.position.z = clampf(ty.position.z, -0.75, 0.75)
	ty.position.y = maxf(0.0, ty.position.y)


func _resolve_dual_toy_collision(dt: float) -> void:
	## Zero-clipping soft-body collision & stacking solver between Boy & Girl in Dual Mode!
	## Handles sideways pushing (sliding + mutual cheek squish), wall-clamping, and vertical
	## top-of-head stacking (weight compression + realistic roll-off when off-center).
	if display_mode != "both" or boy_toy == null or girl_toy == null:
		return
	if not boy_toy.visible or not girl_toy.visible:
		return

	boy_toy.supported_by_other = false
	girl_toy.supported_by_other = false
	var any_contact := false
	var peak_overlap := 0.0
	var peak_is_vert := false
	var peak_n_ab := Vector3(-1.0, 0.0, 0.0)
	var peak_closing := 0.0
	var peak_la_idx := 0
	var peak_lb_idx := 0
	var pre_rel_vel := boy_toy.vel_world - girl_toy.vel_world
	var pre_boy_vy := boy_toy.vel_world.y
	var pre_girl_vy := girl_toy.vel_world.y

	for _iter in range(4):
		var lobes_a := boy_toy.get_collision_lobes_world()
		var lobes_b := girl_toy.get_collision_lobes_world()
		var worst_overlap := 0.0
		var best_dir := Vector3(-1, 0, 0)
		var best_sep := Vector3.ZERO
		var best_la_i := 0
		var best_lb_i := 0

		for ia in range(lobes_a.size()):
			var la: Dictionary = lobes_a[ia]
			var ca: Vector3 = la["center"]
			var rxz_a: float = float(la["rxz"])
			var ry_a: float = float(la["ry"])
			for ib in range(lobes_b.size()):
				var lb: Dictionary = lobes_b[ib]
				var cb: Vector3 = lb["center"]
				var rxz_b: float = float(lb["rxz"])
				var ry_b: float = float(lb["ry"])
				var d := ca - cb
				var rxz := rxz_a + rxz_b
				var ry := ry_a + ry_b
				var nx := d.x / rxz
				var ny := d.y / ry
				var nz := d.z / rxz
				var ell_len := sqrt(nx * nx + ny * ny + nz * nz)
				if ell_len < 1.0:
					var ov := 1.0 - ell_len
					if ov > worst_overlap:
						worst_overlap = ov
						best_la_i = ia
						best_lb_i = ib
						if ell_len < 0.001:
							best_dir = Vector3(-1.0, 0.0, 0.0)
						else:
							best_dir = Vector3(nx, ny, nz) / ell_len
						best_sep = Vector3(best_dir.x * rxz, best_dir.y * ry, best_dir.z * rxz) * ov

		if worst_overlap <= 0.0005:
			break
		any_contact = true

		# Case A: Vertical Stacking / Head-Bonk Drop
		if absf(best_dir.y) > 0.58:
			var top_t: SquishyToy3D = boy_toy if boy_toy.position.y >= girl_toy.position.y else girl_toy
			var bot_t: SquishyToy3D = girl_toy if top_t == boy_toy else boy_toy
			var closing_v := maxf(0.0, (pre_girl_vy - pre_boy_vy) if top_t == boy_toy else (pre_boy_vy - pre_girl_vy))
			top_t.position.y += absf(best_sep.y) + 0.002
			_clamp_toy_desk_bounds(top_t)

			if worst_overlap > peak_overlap:
				peak_overlap = worst_overlap
				peak_is_vert = true
				peak_closing = closing_v
				peak_la_idx = best_la_i
				peak_lb_idx = best_lb_i

			var horiz_v := Vector3(top_t.position.x - bot_t.position.x, 0.0, top_t.position.z - bot_t.position.z)
			var horiz_d := horiz_v.length()
			if not top_t.is_grabbed:
				top_t.vel_world.y = maxf(0.0, top_t.vel_world.y)
				if horiz_d > 0.13:
					var slide_dir := horiz_v / horiz_d
					top_t.vel_world.x += slide_dir.x * 5.2 * dt
					top_t.vel_world.z += slide_dir.z * 5.2 * dt
					top_t.supported_by_other = true
				else:
					top_t.supported_by_other = true
					top_t.vel_world.x = lerpf(top_t.vel_world.x, 0.0, minf(1.0, dt * 8.0))
					top_t.vel_world.z = lerpf(top_t.vel_world.z, 0.0, minf(1.0, dt * 8.0))
		else:
			# Case B: Sideways Collision / Fast Slam
			var h_sep := Vector3(best_sep.x, 0.0, best_sep.z)
			if h_sep.length_squared() < 1e-6:
				h_sep = Vector3(-0.02, 0.0, 0.0)
			var n_ab := h_sep.normalized()  # points from Girl -> Boy
			var closing_spd := maxf(0.0, -pre_rel_vel.dot(n_ab))

			if worst_overlap > peak_overlap:
				peak_overlap = worst_overlap
				peak_is_vert = false
				peak_n_ab = n_ab
				peak_closing = closing_spd
				peak_la_idx = best_la_i
				peak_lb_idx = best_lb_i

			var wa := 0.5
			var wb := 0.5
			if boy_toy.is_grabbed and not girl_toy.is_grabbed:
				wa = 0.18; wb = 0.82
			elif girl_toy.is_grabbed and not boy_toy.is_grabbed:
				wa = 0.82; wb = 0.18

			var old_a := boy_toy.position
			var old_b := girl_toy.position
			boy_toy.position += h_sep * wa
			girl_toy.position -= h_sep * wb
			_clamp_toy_desk_bounds(boy_toy)
			_clamp_toy_desk_bounds(girl_toy)

			var moved_a := boy_toy.position - old_a
			var moved_b := girl_toy.position - old_b
			var rem := h_sep - (moved_a - moved_b)
			if rem.length() > 0.002:
				if boy_toy.is_grabbed:
					boy_toy.position += rem
					_clamp_toy_desk_bounds(boy_toy)
				elif girl_toy.is_grabbed:
					girl_toy.position -= rem
					_clamp_toy_desk_bounds(girl_toy)
				else:
					boy_toy.position += rem * 0.5
					girl_toy.position -= rem * 0.5
					_clamp_toy_desk_bounds(boy_toy)
					_clamp_toy_desk_bounds(girl_toy)

	# Apply velocity-scaled soft deformation, exact surface contact dents, momentum knockback & SFX ONCE per frame!
	if any_contact:
		var fin_a := boy_toy.get_collision_lobes_world()
		var fin_b := girl_toy.get_collision_lobes_world()
		var la_f: Dictionary = fin_a[peak_la_idx]
		var lb_f: Dictionary = fin_b[peak_lb_idx]
		if peak_is_vert:
			var top_t: SquishyToy3D = boy_toy if boy_toy.position.y >= girl_toy.position.y else girl_toy
			var bot_t: SquishyToy3D = girl_toy if top_t == boy_toy else boy_toy
			var top_l: Dictionary = la_f if top_t == boy_toy else lb_f
			var bot_l: Dictionary = lb_f if top_t == boy_toy else la_f
			var contact_bot: Vector3 = bot_l["center"] + Vector3(0.0, float(bot_l["ry"]) * 0.88, 0.0)
			var contact_top: Vector3 = top_l["center"] - Vector3(0.0, float(top_l["ry"]) * 0.84, 0.0)
			var load_strength := clampf(peak_overlap * 4.5 + 0.28 + peak_closing * 0.20, 0.24, 1.35)
			var cr_bot := bot_t.apply_soft_contact_from_other(contact_bot, Vector3(0, -1, 0), load_strength, peak_closing, true)
			var cr_top := top_t.apply_soft_contact_from_other(contact_top, Vector3(0, 1, 0), load_strength * 0.78, peak_closing * 0.85, true)
			if not top_t.is_grabbed and peak_closing > 0.85 and top_t.contact_sfx_cd <= 0.0:
				top_t.contact_sfx_cd = 0.22
				bot_t.contact_sfx_cd = 0.22
				audio.play_land(minf(bot_t.wax_integrity, top_t.wax_integrity), peak_closing, cr_bot + cr_top)
				if peak_closing > 1.6:
					GameJuice.add_trauma(clampf(peak_closing * 0.022, 0.03, 0.11))
		else:
			# Exact post-separation cheek/side contact points on each toy's own facing surface!
			var contact_a: Vector3 = la_f["center"] - peak_n_ab * (float(la_f["rxz"]) * 0.88)
			var contact_b: Vector3 = lb_f["center"] + peak_n_ab * (float(lb_f["rxz"]) * 0.88)
			if peak_closing > 0.75:
				if boy_toy.is_grabbed and not girl_toy.is_grabbed:
					girl_toy.vel_world -= peak_n_ab * clampf(peak_closing * 0.72, 0.0, 4.2)
				elif girl_toy.is_grabbed and not boy_toy.is_grabbed:
					boy_toy.vel_world += peak_n_ab * clampf(peak_closing * 0.72, 0.0, 4.2)
				elif not boy_toy.is_grabbed and not girl_toy.is_grabbed:
					boy_toy.vel_world += peak_n_ab * peak_closing * 0.35
					girl_toy.vel_world -= peak_n_ab * peak_closing * 0.35

			var bump_str := clampf(peak_overlap * 2.2, 0.12, 0.85)
			var cr_a := boy_toy.apply_soft_contact_from_other(contact_a, peak_n_ab, bump_str, peak_closing, false)
			var cr_b := girl_toy.apply_soft_contact_from_other(contact_b, -peak_n_ab, bump_str, peak_closing, false)
			if (bump_str > 0.25 or peak_closing > 0.9) and boy_toy.contact_sfx_cd <= 0.0:
				boy_toy.contact_sfx_cd = 0.24
				girl_toy.contact_sfx_cd = 0.24
				if peak_closing > 1.55 or (cr_a + cr_b) > 0.02:
					audio.play_land(minf(boy_toy.wax_integrity, girl_toy.wax_integrity), maxf(peak_closing, 1.8), cr_a + cr_b)
					GameJuice.add_trauma(clampf(peak_closing * 0.020, 0.025, 0.095))
				else:
					audio.play_pat(minf(boy_toy.wax_integrity, girl_toy.wax_integrity))

		boy_toy.sync_shader_transform()
		girl_toy.sync_shader_transform()


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var t := Time.get_ticks_msec() * 0.001

	_resolve_dual_toy_collision(dt)

	if toast_timer > 0.0:
		toast_timer -= dt
		if toast_timer <= 0.0 and toast_panel:
			toast_panel.visible = false

	# Keyboard Q/E or Left/Right orbits the scene camera smoothly
	var rot_in := 0.0
	if Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_LEFT):
		rot_in -= 1.0
	if Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_RIGHT):
		rot_in += 1.0
	if absf(rot_in) > 0.01:
		scene_orbit_yaw_target += rot_in * 2.0 * dt

	# Progressive hold-force: the longer you hold Left Mouse, the harder & deeper you press!
	if is_left_down and press_toy != null and grab_toy == null:
		press_hold_time += dt
		var deep_t := _finger_pressure()
		hold_crack_accum += dt
		if hold_crack_accum >= .185 and press_hold_time < .84 and press_toy.pull_goal.length() < .26:
			hold_crack_accum = 0.0
			var cracked := press_toy.apply_press_world(last_hit_world, last_hit_normal, deep_t, .23, true)
			if cracked > .008 or press_hold_time < .25:
				audio.play_press(press_toy.wax_integrity, deep_t, 0.95, cracked)
			if cracked > 0.02:
				GameJuice.add_trauma(0.042)
			_refresh_hud()
		else:
			press_toy.set_active_hold_target(deep_t)

	for fb in fairy_orbs:
		var n: Node3D = fb["node"]
		if is_instance_valid(n):
			var b: Vector3 = fb["base"]
			var ph: float = float(fb["phase"])
			n.position = b + Vector3(sin(t * 0.65 + ph) * 0.08, sin(t * 0.95 + ph) * 0.07, 0.0)

	# Smooth 360° Scene Camera Orbit + Lift Tracking + Macro Zoom
	scene_orbit_yaw = lerpf(scene_orbit_yaw, scene_orbit_yaw_target, minf(1.0, dt * 10.0))
	cam_pitch = lerpf(cam_pitch, cam_pitch_target, minf(1.0, dt * 10.0))
	cam_zoom = lerpf(cam_zoom, cam_zoom_target, minf(1.0, dt * 10.0))
	var max_lift := 0.0
	for ty in active_toys:
		max_lift = maxf(max_lift, ty.position.y)
	var base_ly := 0.52 if display_mode == "both" else 0.56
	cam_look_pos.y = lerpf(cam_look_pos.y, base_ly + max_lift * 0.52, minf(1.0, dt * 9.0))

	if camera:
		var dist := (cam_base_dist + max_lift * 0.72) * cam_zoom
		var cp := cos(cam_pitch)
		var sp := sin(cam_pitch)
		var sway := Vector3(sin(t * 0.55) * 0.010, cos(t * 0.45) * 0.008, 0.0) if right_drag_mode == "" else Vector3.ZERO
		var desired := cam_look_pos + Vector3(sin(scene_orbit_yaw) * cp * dist, sp * dist, cos(scene_orbit_yaw) * cp * dist) + sway
		camera.position = camera.position.lerp(desired, minf(1.0, dt * 11.0))
		camera.look_at(cam_look_pos, Vector3.UP)
		GameJuice.apply_camera_shake(camera, 0.08, 0.05)

	_refresh_hud()
