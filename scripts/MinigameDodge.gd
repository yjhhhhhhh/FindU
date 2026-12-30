extends Node3D
class_name MinigameDodgeScene

## Standalone Endless 3D Obstacle-Dodging Minigame: 极速走位挑战 (Starlight Glade Arena)
## Outside story Levels 1-5: escalating perimeter hazards (boulders, fireballs, curving spinners,
## crystal volleys, and sky-drop meteors) with fair rim telegraphing, graze juice, dash cooldown,
## persistent best survival record, and zero-slop chamfered HUD.

signal back_to_select
signal restart_level
signal record_updated(best_time: float)

const ARENA_RADIUS := 10.4
const PLAYER_BOUND_R := 9.55
const PLAYER_HIT_R := 0.35

const MAX_SPEED := 8.5
const ACCEL := 64.0
const TURN_ACCEL := 112.0
const DECEL := 50.0

const DASH_SPEED := 19.2
const DASH_DURATION := 0.16
const DASH_IFRAMES := 0.17
const DASH_COOLDOWN := 2.35
const DASH_BUFFER_MAX := 0.14

var role: String = "boy"
var best_time: float = 0.0

# State: "ready" -> "playing" -> "hit_pause" -> "gameover"
var state: String = "playing"
var elapsed_time: float = 0.0
var threat_level: int = 1
var obstacles_dodged: int = 0
var graze_count: int = 0
var is_new_record: bool = false
var spawn_timer: float = 0.75
var meteor_timer: float = 12.0
var end_delay_t: float = 0.0

# Player kinematics
var player_root: Node3D
var player_model: Chibi3D
var player_pos := Vector2.ZERO
var player_vel := Vector2.ZERO
var player_yaw: float = 0.0
var foot_ring: MeshInstance3D
var foot_ring_mat: StandardMaterial3D
var dash_timer: float = 0.0
var dash_cd_timer: float = 0.0
var dash_iframes: float = 0.0
var dash_buffer: float = 0.0
var dash_was_cooling: bool = false
var dash_dir := Vector2(0.0, 1.0)
var dust_timer: float = 0.0
var ghost_timer: float = 0.0

# World & Camera
var camera: Camera3D
var sway_nodes: Array[Dictionary] = []
var fireflies: Array[Dictionary] = []

# Active hazards & telegraphs
var telegraphs: Array[Dictionary] = []
var obstacles: Array[Dictionary] = []
var meteors: Array[Dictionary] = []
var active_afterimages: Array[Dictionary] = []

# Shared meshes & materials (performance discipline: allocate once!)
var mat_boulder: ShaderMaterial
var mat_fire_core: StandardMaterial3D
var mat_fire_halo: StandardMaterial3D
var mat_spinner_body: StandardMaterial3D
var mat_spinner_blade: StandardMaterial3D
var mat_shard: StandardMaterial3D
var mat_warn_rim: StandardMaterial3D
var mat_meteor_rock: StandardMaterial3D
var mesh_boulder: SphereMesh
var mesh_fire_core: SphereMesh
var mesh_fire_halo: SphereMesh
var mesh_shard: CylinderMesh
var mesh_warn_cone: CylinderMesh

# HUD & Game Over UI
var ui_layer: CanvasLayer
var result_layer: CanvasLayer
var timer_lbl: Label
var hud_info_lbl: Label
var graze_popup_lbl: Label
var graze_popup_t: float = 0.0
var dash_fill: ColorRect
var dash_lbl: Label
var toast_panel: Control
var toast_label: Label
var toast_timer: float = 0.0


func init_role(p_role: String, p_best_time: float = 0.0) -> void:
	role = p_role
	best_time = p_best_time


func _ready() -> void:
	_init_shared_assets()
	_build_sky_and_lighting()
	_build_arena()
	_build_player_and_camera()
	_build_hud()
	_show_toast("极速走位挑战开始！WASD / 方向键灵活走位，Space / Shift 短距冲刺，尽量躲避越来越多的障碍物！", 4.6)


func _mat(col: Color, rough: float = 0.72, metal: float = 0.0, emit_col: Color = Color.BLACK, emit_e: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = metal
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m


func _init_shared_assets() -> void:
	mat_boulder = VisualPolish.make_organic_mat(Color(0.45, 0.50, 0.54), 2.4, 0.78, 0.96)
	mat_fire_core = _mat(Color(1.0, 0.88, 0.42), 0.15, 0.0, Color(1.0, 0.52, 0.14), 1.85)
	mat_fire_halo = _mat(Color(1.0, 0.34, 0.12), 0.25, 0.0, Color(1.0, 0.28, 0.08), 1.35, 0.55)
	mat_spinner_body = _mat(Color(0.22, 0.24, 0.30), 0.32, 0.72)
	mat_spinner_blade = _mat(Color(0.96, 0.26, 0.36), 0.22, 0.35, Color(0.96, 0.18, 0.28), 0.95)
	mat_shard = _mat(Color(0.68, 0.36, 1.0), 0.14, 0.22, Color(0.64, 0.28, 1.0), 1.45)
	mat_warn_rim = _mat(Color(1.0, 0.32, 0.24), 0.18, 0.0, Color(1.0, 0.24, 0.16), 2.0, 0.92)
	mat_meteor_rock = _mat(Color(0.36, 0.16, 0.14), 0.65, 0.15, Color(1.0, 0.36, 0.12), 0.72)

	mesh_boulder = SphereMesh.new()
	mesh_boulder.radius = 0.62; mesh_boulder.height = 1.20; mesh_boulder.radial_segments = 8; mesh_boulder.rings = 5

	mesh_fire_core = SphereMesh.new()
	mesh_fire_core.radius = 0.36; mesh_fire_core.height = 0.72; mesh_fire_core.radial_segments = 12; mesh_fire_core.rings = 8

	mesh_fire_halo = SphereMesh.new()
	mesh_fire_halo.radius = 0.50; mesh_fire_halo.height = 1.00; mesh_fire_halo.radial_segments = 10; mesh_fire_halo.rings = 6

	mesh_shard = CylinderMesh.new()
	mesh_shard.top_radius = 0.02; mesh_shard.bottom_radius = 0.32; mesh_shard.height = 1.15; mesh_shard.radial_segments = 5

	mesh_warn_cone = CylinderMesh.new()
	mesh_warn_cone.top_radius = 0.02; mesh_warn_cone.bottom_radius = 0.34; mesh_warn_cone.height = 0.85; mesh_warn_cone.radial_segments = 4


func _build_sky_and_lighting() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.05, 0.11, 0.20)
	smat.sky_horizon_color = Color(0.14, 0.29, 0.34)
	smat.ground_bottom_color = Color(0.04, 0.09, 0.10)
	smat.ground_horizon_color = Color(0.10, 0.22, 0.22)
	sky.sky_material = smat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.40, 0.48)
	env.ambient_light_energy = 0.62
	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.24, 0.29)
	env.fog_density = 0.014
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.90, 0.72)
	sun.light_energy = 0.88
	CraftMesh.stage_shadows(sun,40.)
	sun.rotation_degrees = Vector3(-56, -28, 0)
	add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.38, 0.70, 1.0)
	rim.light_energy = 0.34
	rim.rotation_degrees = Vector3(-24, 145, 0)
	add_child(rim)


func _build_arena() -> void:
	# Outer dark forest ground beneath the elevated circular stone clearing
	var outer_g := MeshInstance3D.new()
	var ogm := BoxMesh.new()
	ogm.size = Vector3(58.0, 0.8, 58.0)
	outer_g.mesh = ogm
	outer_g.material_override = VisualPolish.make_terrain_mat(
		Color(0.10, 0.24, 0.17), Color(0.20, 0.35, 0.20), Color(0.05, 0.12, 0.16), 0.48
	)
	outer_g.position = Vector3(0, -0.55, 0)
	add_child(outer_g)

	# Circular mossy twilight stone arena disc (10.4m radius)
	var disc := MeshInstance3D.new()
	var dcm := CylinderMesh.new()
	dcm.top_radius = ARENA_RADIUS
	dcm.bottom_radius = ARENA_RADIUS + 0.35
	dcm.height = 0.32
	dcm.radial_segments = 48
	disc.mesh = dcm
	disc.material_override = VisualPolish.make_terrain_mat(
		Color(0.18, 0.36, 0.26), Color(0.32, 0.48, 0.30), Color(0.08, 0.18, 0.22), 0.52
	)
	disc.position = Vector3(0, -0.16, 0)
	add_child(disc)

	# Carved brass & glowing jade concentric distance rings (razor-sharp spatial reference for dodging!)
	var rim_brass := _mat(Color(0.88, 0.76, 0.44), 0.28, 0.65, Color(0.82, 0.68, 0.34), 0.25)
	var rim_jade := _mat(Color(0.38, 0.88, 0.72), 0.22, 0.15, Color(0.28, 0.82, 0.66), 0.55, 0.72)
	for r_cfg in [
		[ARENA_RADIUS - 0.12, 0.14, rim_brass],
		[6.4, 0.055, rim_jade],
		[3.2, 0.045, rim_jade],
	]:
		var rr: float = float(r_cfg[0])
		var thick: float = float(r_cfg[1])
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = rr - thick
		tm.outer_radius = rr + thick
		tm.rings = 48
		tm.ring_segments = 8
		ring.mesh = tm
		ring.material_override = r_cfg[2]
		ring.position = Vector3(0, 0.015, 0)
		add_child(ring)

	# Flat engraved scale and compass lilies leave the dodge lanes uncluttered.
	var border := CraftMesh.new()
	var flowers := [[],[],[],[],[],[]]
	var scatter_rng := RandomNumberGenerator.new()
	scatter_rng.seed = 7913
	for i in range(96):
		var a := i*TAU/96.
		var v := Vector3(cos(a),0,sin(a))
		var w := v.cross(Vector3.UP)
		var mark := v*(ARENA_RADIUS-.394)+Vector3.UP*.023
		var shade := Color("edc475") if i%4==0 else Color("94b499")
		var reach := .38 if i%4==0 else .174
		border.quad(mark+w*.074,mark-v*reach,mark-w*.074,mark+v*.079,shade,Vector3.UP)
		if i%8==0:
			for sign_v in [-1.,1.]:
				var mid: Vector3 = mark-v*.157+w*sign_v*.167
				border.quad(mid-v*.033,mid+w*sign_v*.294,mid+v*.062,mid-w*sign_v*.074,shade,Vector3.UP)
		for j in range(6):
			var pos := v*(ARENA_RADIUS+scatter_rng.randf_range(.46,2.49))+w*scatter_rng.randf_range(-.46,.46)
			Woodland._place(flowers,scatter_rng,[0,0,1,3,0,2][j],pos,scatter_rng.randf_range(1.18,1.94))
	CraftMesh.put(self,border.mesh())
	Woodland._scatter(self,flowers,false)
	# 12 Carved Stone Boundary Pillars + Warm Lantern Orbs ringing the clearing!
	var stone_mat := HomeFurniture3D.surface(Color("556166"),HomeFurniture3D.Finish.STONE)
	var cap_mat := _mat(Color("245650"),.43,.36)
	var orb_mat := _mat(Color(1.0, 0.88, 0.54), 0.15, 0.0, Color(1.0, 0.78, 0.36), 1.65)
	for i in range(12):
		var a := float(i) / 12.0 * TAU
		var ppos := Vector3(cos(a) * (ARENA_RADIUS + 0.55), 0.0, sin(a) * (ARENA_RADIUS + 0.55))
		var pil := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.26; pm.bottom_radius = 0.36; pm.height = 1.45; pm.radial_segments = 6
		pil.mesh = pm; pil.material_override = stone_mat
		pil.position = ppos + Vector3(0, 0.65, 0)
		pil.rotation.y = a
		add_child(pil)

		var orb := MeshInstance3D.new()
		var om := SphereMesh.new()
		om.radius = 0.18; om.height = 0.36; om.radial_segments = 10; om.rings = 6
		orb.mesh = om; orb.material_override = orb_mat
		orb.position = ppos + Vector3(0, 1.54, 0)
		add_child(orb)
		for style in [[.13,.411,.49,.22,stone_mat],[.31,.37,.39,.06,rim_brass],[1.21,.302,.29,.06,rim_brass],[1.32,.384,.295,.12,cap_mat],[1.796,.092,.442,.245,cap_mat],[1.696,.437,.458,.047,rim_brass],[1.963,.018,.105,.11,rim_brass]]:
			HomeFurniture3D.cyl(self,ppos+Vector3.UP*style[0],style[1],style[2],style[3],style[4],Vector3.ZERO,8)
		for j in range(4):
			var n := Vector3(cos(j*PI*.5),0,sin(j*PI*.5))
			HomeFurniture3D.cyl(self,ppos+Vector3.UP*1.54+n*.239,.026,.027,.34,rim_brass,Vector3.ZERO,6)

		if i % 3 == 0:
			var pl := OmniLight3D.new()
			pl.light_color = Color(1.0, 0.82, 0.44)
			pl.light_energy = 1.15
			pl.omni_range = 7.0
			pl.position = ppos + Vector3(0, 1.75, 0)
			add_child(pl)

	# Scenic pine & round twilight trees encircling the outer perimeter (pure atmosphere, clear sightlines!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90915
	for i in range(22):
		var a := float(i) / 22.0 * TAU + rng.randf_range(-0.08, 0.08)
		var dist := rng.randf_range(13.6, 18.8)
		# Keep southern camera corridor clean so trees never block camera view!
		var tpos := Vector3(cos(a) * dist, 0.0, sin(a) * dist)
		if tpos.z > 8.5 and absf(tpos.x) < 7.5:
			continue
		_spawn_scenic_tree(tpos, rng.randf_range(1.15, 1.65), i % 2 == 0)

	# Drifting golden fireflies framing the glade
	var ff_mat := _mat(Color(0.92, 1.0, 0.48), 0.2, 0.0, Color(0.86, 1.0, 0.42), 1.7)
	for i in range(26):
		var ff := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.075; fm.height = 0.15
		ff.mesh = fm; ff.material_override = ff_mat
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(8.5, 14.5)
		var base := Vector3(cos(ang) * rad, rng.randf_range(0.8, 3.0), sin(ang) * rad)
		ff.position = base
		add_child(ff)
		fireflies.append({"node": ff, "base": base, "phase": rng.randf_range(0.0, TAU)})


func _spawn_scenic_tree(pos: Vector3, sc: float, is_pine: bool) -> void:
	var tree := Node3D.new()
	tree.position = pos
	tree.scale = Vector3.ONE * sc
	tree.rotation.y = fmod(absf(pos.x * 1.9 + pos.z * 2.7), TAU)

	var canopy := Woodland.tree(tree,is_pine,Color("327858"))
	add_child(tree)
	sway_nodes.append({"node": canopy, "phase": pos.x * 0.4 + pos.z * 0.3, "amp": 0.032})


func _build_player_and_camera() -> void:
	player_root = Node3D.new()
	add_child(player_root)

	player_model = Chibi3D.create(role)
	player_model.scale = Vector3.ONE * 0.86
	player_root.add_child(player_model)

	# Warm lantern key light following the player
	var pl := OmniLight3D.new()
	pl.light_color = Color(1.0, 0.88, 0.62)
	pl.light_energy = 0.95
	pl.omni_range = 6.5
	pl.position = Vector3(0, 1.65, 0.2)
	player_root.add_child(pl)

	# Forgiving hitbox clarity ring on ground directly under player feet!
	foot_ring_mat = _mat(Color(0.98, 0.90, 0.54), 0.2, 0.0, Color(1.0, 0.86, 0.42), 1.2, 0.82)
	foot_ring = MeshInstance3D.new()
	var fm := TorusMesh.new()
	fm.inner_radius = PLAYER_HIT_R - 0.045
	fm.outer_radius = PLAYER_HIT_R + 0.035
	fm.rings = 24
	fm.ring_segments = 6
	foot_ring.mesh = fm
	foot_ring.material_override = foot_ring_mat
	foot_ring.position = Vector3(0, 0.03, 0)
	player_root.add_child(foot_ring)

	camera = Camera3D.new()
	camera.fov = 44.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 15.8, 12.2), Vector3(0.0, 0.2, 0.4), Vector3.UP)


func _build_hud() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 1
	add_child(ui_layer)

	var hud_parts := GameUI.build_level_hud(ui_layer, Color(0.98, 0.82, 0.42), _open_settings)
	hud_parts["hint_label"].text = "WASD 走位  ·  Space / Shift 冲刺  ·  R 重开  ·  ESC 设置"
	hud_info_lbl = hud_parts["hud_label"]
	hud_info_lbl.add_theme_font_size_override("font_size", 15)
	toast_panel = hud_parts["toast_panel"]
	toast_label = hud_parts["toast_label"]

	# Trim top-left accent hairlines so top-center stopwatch has generous breathing room
	var hud_wrap: Control = hud_parts["hud_wrap"]
	for ch in hud_wrap.get_children():
		if ch is ColorRect:
			var cr := ch as ColorRect
			if cr.size.x > 360.0:
				cr.size.x = 340.0
			elif cr.size.x > 220.0:
				cr.size.x = 210.0

	# Keep bottom-center toast narrower so bottom-left dash gauge never overlaps!
	toast_panel.offset_left = -310
	toast_panel.offset_right = 310
	toast_panel.custom_minimum_size = Vector2(620, 94)
	toast_label.position = Vector2(24, 22)
	toast_label.size = Vector2(572, 64)
	toast_label.add_theme_font_size_override("font_size", 16)
	for ch in toast_panel.get_children():
		if ch is ColorRect:
			var cr := ch as ColorRect
			if cr.position.x < 300.0:
				cr.position.x = 56.0
				cr.size.x = 224.0
			else:
				cr.position.x = 340.0
				cr.size.x = 224.0
		elif ch is Polygon2D:
			(ch as Polygon2D).position.x = 310.0

	var root_ctrl: Control = hud_parts["root"]

	# Focal Top-Center Floating Survival Stopwatch (Anti-Slop: borderless bold typography + brass underline!)
	var top_vig := GameUI.build_edge_vignette(
		Vector2(0.5, 0.0), Vector2(0.5, 1.0),
		Color(0.02, 0.06, 0.09, 0.68), Vector2(360, 108)
	)
	top_vig.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top_vig.offset_left = -180; top_vig.offset_right = 180
	top_vig.offset_top = 0; top_vig.offset_bottom = 108
	root_ctrl.add_child(top_vig)

	timer_lbl = Label.new()
	timer_lbl.text = "00:00.00"
	timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timer_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	timer_lbl.offset_left = -160; timer_lbl.offset_right = 160
	timer_lbl.offset_top = 12; timer_lbl.offset_bottom = 72
	GameUI.style_floating_label(timer_lbl, 42, Color(1.0, 0.95, 0.80), 6)
	root_ctrl.add_child(timer_lbl)

	var t_rule := ColorRect.new()
	t_rule.color = Color(0.98, 0.84, 0.46, 0.72)
	t_rule.set_anchors_preset(Control.PRESET_CENTER_TOP)
	t_rule.offset_left = -88; t_rule.offset_right = 88
	t_rule.offset_top = 68; t_rule.offset_bottom = 70
	t_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(t_rule)

	# Floating Graze feedback label beneath stopwatch
	graze_popup_lbl = Label.new()
	graze_popup_lbl.text = ""
	graze_popup_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	graze_popup_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	graze_popup_lbl.offset_left = -140; graze_popup_lbl.offset_right = 140
	graze_popup_lbl.offset_top = 74; graze_popup_lbl.offset_bottom = 104
	GameUI.style_floating_label(graze_popup_lbl, 17, Color(1.0, 0.90, 0.44), 4)
	graze_popup_lbl.visible = false
	root_ctrl.add_child(graze_popup_lbl)

	# Bottom-Left Chamfered Dash Cooldown Gauge (zero rounded pill, cleanly separated from bottom-center toast!)
	var dash_box := PanelContainer.new()
	dash_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	dash_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dash_box.offset_left = 20; dash_box.offset_bottom = -18
	dash_box.offset_right = 232; dash_box.offset_top = -74
	dash_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dash_box.add_theme_stylebox_override("panel", GameUI.make_chamfer_stylebox(
		Color(0.05, 0.11, 0.13, 0.88), Color(0.86, 0.76, 0.48, 0.85), Color(0.86, 0.76, 0.48, 0.24),
		8, 3, Color(0.98, 0.86, 0.50, 0.95), 11, 7
	))
	root_ctrl.add_child(dash_box)

	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 5)
	dvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dash_box.add_child(dvb)

	dash_lbl = Label.new()
	dash_lbl.text = "极速冲刺 [Space] · 就绪"
	GameUI.style_floating_label(dash_lbl, 12, Color(0.96, 0.94, 0.84), 3)
	dvb.add_child(dash_lbl)

	var bar_bg := ColorRect.new()
	bar_bg.custom_minimum_size = Vector2(180, 9)
	bar_bg.color = Color(0.10, 0.18, 0.20, 0.95)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dvb.add_child(bar_bg)

	dash_fill = ColorRect.new()
	dash_fill.position = Vector2.ZERO
	dash_fill.size = Vector2(180, 9)
	dash_fill.color = Color(0.42, 0.94, 0.72, 1.0)
	dash_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(dash_fill)

	_refresh_hud()


func _format_time(sec: float) -> String:
	var mins := int(sec / 60.0)
	var rem := sec - float(mins * 60)
	return "%02d:%05.2f" % [mins, rem]


func _refresh_hud() -> void:
	if timer_lbl:
		timer_lbl.text = _format_time(elapsed_time)
	if hud_info_lbl:
		var best_str := _format_time(maxf(best_time, elapsed_time))
		hud_info_lbl.text = "极速躲避  ·  Lv.%d  ·  障碍 %d  ·  最佳 %s" % [
			threat_level, obstacles.size() + meteors.size(), best_str
		]


func _show_toast(msg: String, duration: float = 3.5) -> void:
	if toast_label == null:
		return
	toast_label.text = msg
	toast_timer = duration
	GameUI.animate_toast_in(toast_panel)


func _open_settings() -> void:
	if state == "gameover":
		return
	var sui := SettingsUI.open(self, true)
	sui.restart_requested.connect(func(): restart_level.emit())
	sui.back_to_menu_requested.connect(func(): back_to_select.emit())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if state == "gameover":
				back_to_select.emit()
			else:
				_open_settings()
			return
		elif event.keycode == KEY_R:
			restart_level.emit()
			return
		elif event.keycode == KEY_M:
			var m := SoundFX.toggle_mute()
			_show_toast("音效与背景音乐已静音" if m else "音效与背景音乐已开启~", 2.0)
			return
		elif state == "gameover" and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
			restart_level.emit()
			return

	if state == "playing":
		if event.is_action_pressed("jump") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SHIFT):
			dash_buffer = DASH_BUFFER_MAX


func _process(delta: float) -> void:
	var real_dt := minf(delta / maxf(Engine.time_scale, 0.001), 0.05)
	var t := Time.get_ticks_msec() * 0.001

	# Ambient world sway & fireflies
	for item in sway_nodes:
		item["node"].rotation.z = sin(t * 1.6 + item["phase"]) * item["amp"]
	for ff in fireflies:
		var fn: Node3D = ff["node"]
		var b: Vector3 = ff["base"]
		var ph: float = ff["phase"]
		fn.position = b + Vector3(sin(t * 1.2 + ph) * 0.55, sin(t * 2.0 + ph) * 0.30, cos(t * 1.0 + ph) * 0.55)

	# Fade dash afterimages
	for i in range(active_afterimages.size() - 1, -1, -1):
		var ag: Dictionary = active_afterimages[i]
		ag["life"] = float(ag["life"]) - real_dt
		var n: MeshInstance3D = ag["node"]
		if ag["life"] <= 0.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			active_afterimages.remove_at(i)
		else:
			var mat: StandardMaterial3D = ag["mat"]
			mat.albedo_color.a = clampf(float(ag["life"]) / 0.22, 0.0, 1.0) * 0.45

	if toast_timer > 0.0:
		toast_timer -= real_dt
		if toast_timer <= 0.0 and toast_panel:
			GameUI.animate_toast_out(toast_panel)

	if graze_popup_t > 0.0:
		graze_popup_t -= real_dt
		if graze_popup_t <= 0.0 and graze_popup_lbl:
			graze_popup_lbl.visible = false

	if state == "playing":
		_update_playing(delta, real_dt, t)
	elif state == "hit_pause":
		end_delay_t -= real_dt
		if player_model:
			player_model.update_anim(false, false, delta)
		if end_delay_t <= 0.0:
			_show_gameover_overlay()

	# Smooth tactical overhead camera tracking player gently with trauma shake
	if camera:
		var look_pt := Vector3(player_pos.x * 0.26, 0.25, player_pos.y * 0.26)
		var desired_cam := Vector3(player_pos.x * 0.22, 15.8, 12.2 + player_pos.y * 0.22)
		camera.position = camera.position.lerp(desired_cam, minf(1.0, real_dt * 6.5))
		camera.look_at(look_pt, Vector3.UP)
		GameJuice.apply_camera_shake(camera)


func _update_playing(delta: float, real_dt: float, t: float) -> void:
	elapsed_time += delta
	var new_threat := 1 + int(elapsed_time / 10.0)
	if new_threat > threat_level:
		threat_level = new_threat
		SoundFX.play("quiz_pop", -7.0, clampf(0.95 + float(threat_level) * 0.04, 0.95, 1.35))
		GameUI.pulse_hud(hud_info_lbl)
		if threat_level == 2:
			_show_toast("危险度提升至 Lv.2！高速赤焰火球开始袭来！", 2.8)
		elif threat_level == 3:
			_show_toast("危险度提升至 Lv.3！曲线旋转陀螺加入战场！", 2.8)
		elif threat_level == 4:
			_show_toast("危险度提升至 Lv.4！多路结晶齐射来袭，注意走位！", 2.8)
		elif threat_level == 5:
			_show_toast("危险度提升至 Lv.5！天降落石开启，四周障碍全面加速！", 3.0)
		else:
			_show_toast("危险度 Lv.%d！障碍密度持续攀升，稳住身法！" % threat_level, 2.2)

	# 1. Player Movement & Buffered Dash
	if dash_buffer > 0.0:
		dash_buffer = maxf(0.0, dash_buffer - real_dt)
	if dash_cd_timer > 0.0:
		dash_cd_timer = maxf(0.0, dash_cd_timer - real_dt)
	if dash_iframes > 0.0:
		dash_iframes = maxf(0.0, dash_iframes - real_dt)

	var ix := Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var iz := Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	var move_in := Vector2(ix, iz)
	var has_input := move_in.length() > 0.05
	if has_input:
		move_in = move_in.normalized()

	if dash_buffer > 0.0 and dash_cd_timer <= 0.0 and dash_timer <= 0.0:
		dash_buffer = 0.0
		dash_timer = DASH_DURATION
		dash_iframes = DASH_IFRAMES
		dash_cd_timer = DASH_COOLDOWN
		dash_dir = move_in if has_input else Vector2(sin(player_yaw), cos(player_yaw))
		SoundFX.play("dodge_dash", -5.5)
		GameJuice.add_trauma(0.14)
		GameJuice.spawn_splash(self, Vector3(player_pos.x, 0.3, player_pos.y), Color(0.52, 0.96, 0.84), 8, 0.72, false)

	if dash_timer > 0.0:
		dash_timer = maxf(0.0, dash_timer - delta)
		player_vel = dash_dir * DASH_SPEED
		ghost_timer -= delta
		if ghost_timer <= 0.0:
			ghost_timer = 0.036
			_spawn_dash_afterimage()
	elif has_input:
		var target_v := move_in * MAX_SPEED
		var reversing := player_vel.length() > 0.8 and player_vel.normalized().dot(move_in) < -0.15
		var acc := TURN_ACCEL if reversing else ACCEL
		player_vel = player_vel.move_toward(target_v, acc * delta)
	else:
		player_vel = player_vel.move_toward(Vector2.ZERO, DECEL * delta)

	player_pos += player_vel * delta
	if player_pos.length() > PLAYER_BOUND_R:
		player_pos = player_pos.normalized() * PLAYER_BOUND_R
		# Remove outward velocity component for buttery circular wall sliding!
		var n_out := player_pos.normalized()
		var vn := player_vel.dot(n_out)
		if vn > 0.0:
			player_vel -= n_out * vn

	player_root.position = Vector3(player_pos.x, 0.0, player_pos.y)
	var spd := player_vel.length()
	if spd > 0.35:
		var tgt_yaw := atan2(player_vel.x, player_vel.y)
		player_yaw = lerp_angle(player_yaw, tgt_yaw, minf(1.0, delta * 18.0))
		player_model.rotation.y = player_yaw
		player_model.body_pivot.rotation.x = lerpf(player_model.body_pivot.rotation.x, 0.14 * clampf(spd / MAX_SPEED, 0.0, 1.4), minf(1.0, delta * 14.0))
		dust_timer += delta
		if dust_timer >= 0.24 and dash_timer <= 0.0:
			dust_timer = 0.0
			SoundFX.play("step", -21.0)
			GameJuice.spawn_splash(self, Vector3(player_pos.x, 0.06, player_pos.y), Color(0.84, 0.94, 0.80), 3, 0.34, false)
	else:
		player_model.body_pivot.rotation.x = lerpf(player_model.body_pivot.rotation.x, 0.0, minf(1.0, delta * 12.0))

	player_model.update_anim(spd > 0.35, dash_timer > 0.0, delta)

	# Visual feedback on player foot hitbox ring (turns radiant cyan during dash i-frames!)
	if dash_iframes > 0.0:
		foot_ring_mat.albedo_color = Color(0.45, 0.98, 1.0, 0.95)
		foot_ring_mat.emission = Color(0.32, 0.94, 1.0)
		foot_ring_mat.emission_energy_multiplier = 2.0
		foot_ring.scale = Vector3.ONE * 1.15
	else:
		foot_ring_mat.albedo_color = Color(0.98, 0.90, 0.54, 0.82)
		foot_ring_mat.emission = Color(1.0, 0.86, 0.42)
		foot_ring_mat.emission_energy_multiplier = 1.15
		foot_ring.scale = Vector3.ONE

	# Update Dash Cooldown HUD Bar + recharge chime pulse
	var ready_ratio := 1.0 - clampf(dash_cd_timer / DASH_COOLDOWN, 0.0, 1.0)
	dash_fill.size.x = 180.0 * ready_ratio
	if dash_cd_timer <= 0.0:
		dash_fill.color = Color(0.42, 0.94, 0.72, 1.0)
		dash_lbl.text = "极速冲刺 [Space] · 就绪"
		if dash_was_cooling:
			dash_was_cooling = false
			SoundFX.play("ui_hover", -13.0, 1.24)
			GameUI.pulse_hud(dash_lbl)
	else:
		dash_was_cooling = true
		dash_fill.color = Color(0.96, 0.76, 0.36, 0.90)
		dash_lbl.text = "冲刺冷却中 · %.1fs" % dash_cd_timer

	# 2. Escalating Hazard Spawner (Continuously ramps density, multi-spawns & speed!)
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		_spawn_wave()
		# Smooth exponential ramp from 1.18s down to 0.25s floor
		var base_cd := maxf(0.25, 1.18 * pow(0.90, elapsed_time / 5.5))
		spawn_timer = base_cd * randf_range(0.84, 1.16)

	# Sky-drop meteors join once threat_level >= 5 (after 40s)
	if elapsed_time >= 38.0:
		meteor_timer -= delta
		if meteor_timer <= 0.0:
			_spawn_meteor_warning()
			meteor_timer = maxf(2.4, 5.2 - (elapsed_time - 38.0) * 0.045)

	# 3. Update Rim Telegraphs -> Launch Obstacles
	for i in range(telegraphs.size() - 1, -1, -1):
		var tg: Dictionary = telegraphs[i]
		tg["t"] = float(tg["t"]) - delta
		var marker: Node3D = tg["node"]
		if is_instance_valid(marker):
			var pulse := 1.0 + 0.24 * sin(t * 28.0)
			marker.scale = Vector3(pulse, 1.0, pulse)
		if float(tg["t"]) <= 0.0:
			if is_instance_valid(marker):
				marker.queue_free()
			_launch_obstacle(tg)
			telegraphs.remove_at(i)

	# 4. Update Active Obstacles + Fair Hitbox & Graze Detection
	for i in range(obstacles.size() - 1, -1, -1):
		var ob: Dictionary = obstacles[i]
		var node: Node3D = ob["node"]
		var otype: String = ob["type"]
		var pos2: Vector2 = ob["pos"]
		var vel2: Vector2 = ob["vel"]
		var rad: float = float(ob["rad"])
		ob["age"] = float(ob["age"]) + delta

		if otype == "spinner":
			# Curves gently perpendicular to travel direction for dynamic dodging!
			var base_v: Vector2 = ob["base_vel"]
			var perp := Vector2(-base_v.y, base_v.x).normalized()
			vel2 = base_v + perp * sin(float(ob["age"]) * 3.4 + float(ob["phase"])) * 2.85
			ob["vel"] = vel2
			node.rotation.y += delta * 9.5
		elif otype == "boulder":
			var roll_axis := Vector3(vel2.y, 0.0, -vel2.x).normalized()
			if roll_axis.length() > 0.01:
				node.rotate(roll_axis, vel2.length() * delta / maxf(rad, 0.2))
		elif otype == "fireball":
			node.rotation.y += delta * 5.0
			var sc := 1.0 + 0.09 * sin(t * 18.0 + float(ob["phase"]))
			node.scale = Vector3.ONE * sc
		elif otype == "shard":
			node.rotation.z += delta * 6.5

		pos2 += vel2 * delta
		ob["pos"] = pos2
		node.position = Vector3(pos2.x, float(ob["y"]), pos2.y)

		# Check collision & graze against player
		var dist := pos2.distance_to(player_pos)
		var hit_r := PLAYER_HIT_R + rad * 0.84
		if dist < hit_r and dash_iframes <= 0.0:
			_trigger_hit(pos2)
			return
		elif not bool(ob["grazed"]) and dist < hit_r + 0.62:
			ob["grazed"] = true
			_on_graze(pos2)

		# Clean exit outside outer perimeter
		if pos2.length() > ARENA_RADIUS + 3.2 and float(ob["age"]) > 0.8:
			node.queue_free()
			obstacles.remove_at(i)
			obstacles_dodged += 1

	# 5. Update Sky-Drop Meteors
	for i in range(meteors.size() - 1, -1, -1):
		var mt: Dictionary = meteors[i]
		var mpos: Vector2 = mt["pos"]
		var mrad: float = float(mt["rad"])
		var mstate: String = mt["state"]
		mt["t"] = float(mt["t"]) - delta
		var ring_n: MeshInstance3D = mt["ring"]
		var rock_n: MeshInstance3D = mt["rock"]

		if mstate == "warn":
			var prog := 1.0 - clampf(float(mt["t"]) / float(mt["warn_dur"]), 0.0, 1.0)
			if is_instance_valid(ring_n):
				ring_n.scale = Vector3.ONE * lerpf(0.35, 1.0, prog)
			if is_instance_valid(rock_n):
				rock_n.position = Vector3(mpos.x, lerpf(16.0, 0.68, prog * prog), mpos.y)
				rock_n.rotation.x += delta * 6.0
				rock_n.rotation.z += delta * 4.5
			if float(mt["t"]) <= 0.0:
				mt["state"] = "impact"
				mt["t"] = 0.34
				SoundFX.play("waterfall_hit", -6.0, randf_range(0.85, 1.05))
				GameJuice.add_trauma(0.28)
				GameJuice.spawn_splash(self, Vector3(mpos.x, 0.25, mpos.y), Color(1.0, 0.52, 0.24), 14, 0.95, false)
				var d_m := mpos.distance_to(player_pos)
				if d_m < PLAYER_HIT_R + mrad * 0.88 and dash_iframes <= 0.0:
					_trigger_hit(mpos)
					return
				elif d_m < PLAYER_HIT_R + mrad + 0.65:
					_on_graze(mpos)
		else:
			if is_instance_valid(rock_n):
				var fade := clampf(float(mt["t"]) / 0.34, 0.0, 1.0)
				rock_n.scale = Vector3.ONE * fade
			if is_instance_valid(ring_n):
				ring_n.visible = false
			if float(mt["t"]) <= 0.0:
				if is_instance_valid(ring_n):
					ring_n.queue_free()
				if is_instance_valid(rock_n):
					rock_n.queue_free()
				meteors.remove_at(i)
				obstacles_dodged += 1

	_refresh_hud()


func _spawn_dash_afterimage() -> void:
	var g := MeshInstance3D.new()
	var sm := CapsuleMesh.new()
	sm.radius = 0.28; sm.height = 1.12; sm.radial_segments = 8
	g.mesh = sm
	var gmat := _mat(Color(0.45, 0.94, 0.96), 0.2, 0.0, Color(0.32, 0.88, 0.95), 0.9, 0.45)
	g.material_override = gmat
	g.position = Vector3(player_pos.x, 0.65, player_pos.y)
	add_child(g)
	active_afterimages.append({"node": g, "mat": gmat, "life": 0.22})


func _spawn_wave() -> void:
	var speed_mult := 1.0 + minf(0.88, elapsed_time * 0.0115)
	# Number of simultaneous obstacles increases steadily with time!
	var burst_count := 1
	if elapsed_time >= 14.0 and randf() < clampf((elapsed_time - 10.0) * 0.022, 0.15, 0.72):
		burst_count = 2
	if elapsed_time >= 32.0 and randf() < clampf((elapsed_time - 28.0) * 0.018, 0.12, 0.55):
		burst_count = 3
	if elapsed_time >= 55.0 and randf() < 0.35:
		burst_count = 4

	# Occasional synchronized fan volley once elapsed_time >= 26s
	if elapsed_time >= 26.0 and randf() < 0.22:
		var base_ang := randf_range(0.0, TAU)
		var fan_n := 3 if elapsed_time < 48.0 else 4
		for k in range(fan_n):
			var spread := (float(k) - float(fan_n - 1) * 0.5) * 0.26
			_queue_telegraph("shard", base_ang + spread, speed_mult, true)
		return

	for _k in range(burst_count):
		var otype := _pick_obstacle_type()
		var ang := randf_range(0.0, TAU)
		_queue_telegraph(otype, ang, speed_mult, false)


func _pick_obstacle_type() -> String:
	var roll := randf()
	if elapsed_time < 8.0:
		return "boulder"
	elif elapsed_time < 18.0:
		return "fireball" if roll < 0.42 else "boulder"
	elif elapsed_time < 28.0:
		if roll < 0.30:
			return "spinner"
		elif roll < 0.66:
			return "fireball"
		return "boulder"
	else:
		if roll < 0.24:
			return "shard"
		elif roll < 0.50:
			return "spinner"
		elif roll < 0.78:
			return "fireball"
		return "boulder"


func _queue_telegraph(otype: String, spawn_ang: float, speed_mult: float, aim_center: bool) -> void:
	var spawn_r := ARENA_RADIUS + 0.55
	var spos := Vector2(cos(spawn_ang), sin(spawn_ang)) * spawn_r

	# Aim toward player's vicinity (with fair jitter so player can read & weave!)
	var target_pt := Vector2.ZERO if aim_center else (player_pos + Vector2(randf_range(-2.6, 2.6), randf_range(-2.6, 2.6)))
	if target_pt.length() > PLAYER_BOUND_R * 0.85:
		target_pt = target_pt.normalized() * (PLAYER_BOUND_R * 0.85)
	var dir := (target_pt - spos).normalized()

	var warn_node := MeshInstance3D.new()
	warn_node.mesh = mesh_warn_cone
	warn_node.material_override = mat_warn_rim
	var edge_p := Vector2(cos(spawn_ang), sin(spawn_ang)) * (ARENA_RADIUS - 0.15)
	warn_node.position = Vector3(edge_p.x, 0.52, edge_p.y)
	# Point warning chevron inward toward travel direction (-Z is look_at forward; -90 deg X maps +Y tip -> -Z)
	warn_node.look_at_from_position(Vector3(edge_p.x, 0.52, edge_p.y), Vector3(edge_p.x + dir.x, 0.52, edge_p.y + dir.y), Vector3.UP)
	warn_node.rotate_object_local(Vector3.RIGHT, -PI * 0.5)
	add_child(warn_node)

	var warn_dur := maxf(0.40, 0.62 - elapsed_time * 0.0025)
	SoundFX.play("dodge_warn", -15.5)
	telegraphs.append({
		"type": otype,
		"pos": spos,
		"dir": dir,
		"speed_mult": speed_mult,
		"t": warn_dur,
		"node": warn_node,
	})


func _launch_obstacle(tg: Dictionary) -> void:
	var otype: String = tg["type"]
	var spos: Vector2 = tg["pos"]
	var dir: Vector2 = tg["dir"]
	var smult: float = float(tg["speed_mult"])

	var node := Node3D.new()
	var rad := 0.58
	var speed := 5.6 * smult
	var y_h := 0.62

	if otype == "boulder":
		rad = 0.62
		speed = randf_range(5.2, 6.4) * smult
		y_h = 0.62
		var m := MeshInstance3D.new()
		m.mesh = mesh_boulder
		m.material_override = mat_boulder
		node.add_child(m)
		var sub_b := MeshInstance3D.new()
		sub_b.mesh = mesh_boulder
		sub_b.material_override = mat_boulder
		sub_b.position = Vector3(0.28, 0.14, 0.22)
		sub_b.scale = Vector3.ONE * 0.56
		node.add_child(sub_b)
	elif otype == "fireball":
		rad = 0.46
		speed = randf_range(7.4, 8.8) * smult
		y_h = 0.58
		var c := MeshInstance3D.new()
		c.mesh = mesh_fire_core
		c.material_override = mat_fire_core
		node.add_child(c)
		var h := MeshInstance3D.new()
		h.mesh = mesh_fire_halo
		h.material_override = mat_fire_halo
		node.add_child(h)
	elif otype == "spinner":
		rad = 0.66
		speed = randf_range(4.8, 5.8) * smult
		y_h = 0.46
		var hub := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.30; hm.bottom_radius = 0.34; hm.height = 0.36; hm.radial_segments = 10
		hub.mesh = hm; hub.material_override = mat_spinner_body
		node.add_child(hub)
		for k in range(4):
			var ba := float(k) * PI * 0.5
			var bl := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.16, 0.14, 0.58)
			bl.mesh = bm; bl.material_override = mat_spinner_blade
			bl.position = Vector3(sin(ba) * 0.42, 0.0, cos(ba) * 0.42)
			bl.rotation.y = ba
			node.add_child(bl)
	else:  # "shard"
		rad = 0.40
		speed = randf_range(8.2, 9.6) * smult
		y_h = 0.58
		var sh := MeshInstance3D.new()
		sh.mesh = mesh_shard
		sh.material_override = mat_shard
		sh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		node.add_child(sh)
		node.rotation.y = atan2(dir.x, dir.y)

	node.position = Vector3(spos.x, y_h, spos.y)
	add_child(node)
	obstacles.append({
		"type": otype,
		"node": node,
		"pos": spos,
		"vel": dir * speed,
		"base_vel": dir * speed,
		"rad": rad,
		"y": y_h,
		"age": 0.0,
		"phase": randf_range(0.0, TAU),
		"grazed": false,
	})


func _spawn_meteor_warning() -> void:
	var offset := Vector2(randf_range(-3.0, 3.0), randf_range(-3.0, 3.0))
	var mpos := player_pos + offset
	if mpos.length() > PLAYER_BOUND_R - 1.0:
		mpos = mpos.normalized() * (PLAYER_BOUND_R - 1.0)
	var mrad := 1.25
	var warn_dur := 1.12

	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = mrad - 0.12
	rm.outer_radius = mrad + 0.04
	rm.rings = 28; rm.ring_segments = 6
	ring.mesh = rm
	ring.material_override = mat_warn_rim
	ring.position = Vector3(mpos.x, 0.04, mpos.y)
	ring.scale = Vector3.ONE * 0.35
	add_child(ring)

	var rock := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = mrad * 0.72; sm.height = mrad * 1.44; sm.radial_segments = 8; sm.rings = 5
	rock.mesh = sm
	rock.material_override = mat_meteor_rock
	rock.position = Vector3(mpos.x, 16.0, mpos.y)
	add_child(rock)

	SoundFX.play("warn", -8.0)
	meteors.append({
		"pos": mpos,
		"rad": mrad,
		"state": "warn",
		"t": warn_dur,
		"warn_dur": warn_dur,
		"ring": ring,
		"rock": rock,
	})


func _on_graze(ob_pos: Vector2) -> void:
	graze_count += 1
	var mid := (player_pos + ob_pos) * 0.5
	var pitch := clampf(0.96 + float(graze_count % 10) * 0.04, 0.96, 1.38)
	SoundFX.play("dodge_graze", -9.0, pitch)
	GameJuice.spawn_splash(self, Vector3(mid.x, 0.55, mid.y), Color(1.0, 0.90, 0.44), 6, 0.65, false)
	if graze_popup_lbl:
		graze_popup_lbl.text = "✦ 擦身险过 × %d" % graze_count
		graze_popup_lbl.visible = true
		graze_popup_t = 1.15
		GameUI.pulse_hud(graze_popup_lbl)


func _trigger_hit(hit_pos: Vector2) -> void:
	state = "hit_pause"
	end_delay_t = 0.62

	if elapsed_time > best_time:
		best_time = elapsed_time
		is_new_record = true
		record_updated.emit(best_time)

	SoundFX.play("waterfall_hit", -3.5)
	SoundFX.play("bonk", -5.5)
	GameJuice.hitstop(0.11, 0.05)
	GameJuice.add_trauma(0.78)
	GameJuice.spawn_splash(self, Vector3(player_pos.x, 0.65, player_pos.y), Color(1.0, 0.48, 0.36), 24, 1.15, true)

	# Knockback tilt visual on Chibi3D
	var knock := (player_pos - hit_pos).normalized()
	if knock.length() > 0.05:
		player_model.rotation.y = atan2(-knock.x, -knock.y)
		player_model.body_pivot.rotation.x = -0.45


func _get_rank_title(sec: float) -> Dictionary:
	if sec >= 90.0:
		return {"name": "绝境身法宗师", "col": Color(1.0, 0.86, 0.38)}
	elif sec >= 60.0:
		return {"name": "疾风幻影舞者", "col": Color(0.54, 0.96, 1.0)}
	elif sec >= 35.0:
		return {"name": "林间灵巧飞燕", "col": Color(0.56, 0.98, 0.68)}
	elif sec >= 18.0:
		return {"name": "敏捷走位达人", "col": Color(1.0, 0.80, 0.62)}
	return {"name": "初试林间身法", "col": Color(0.86, 0.90, 0.92)}


func _show_gameover_overlay() -> void:
	state = "gameover"
	if ui_layer:
		ui_layer.visible = false
	if is_new_record:
		SoundFX.play("victory", -5.0)

	result_layer = CanvasLayer.new()
	result_layer.layer = 100
	add_child(result_layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.07, 0.10, 0.82)
	result_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_layer.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 415)
	card.add_theme_stylebox_override("panel", GameUI.make_chamfer_panel_style(
		Color(0.06, 0.12, 0.14, 0.98), Color(0.96, 0.84, 0.50, 0.96), 16, 28
	))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "极速躲避挑战 · 本局结算"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameUI.style_floating_label(hdr, 28, Color(1.0, 0.94, 0.78), 5)
	vb.add_child(hdr)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.92, 0.80, 0.48, 0.45)
	vb.add_child(rule)

	var time_big := Label.new()
	time_big.text = "%.2f 秒" % elapsed_time
	time_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameUI.style_floating_label(time_big, 52, Color(1.0, 0.90, 0.46), 6)
	vb.add_child(time_big)

	var rank_info := _get_rank_title(elapsed_time)
	var badge_lbl := Label.new()
	var rec_tag := "   ★ 刷新历史最佳纪录！" if is_new_record else "   ·   历史最佳 %.2f 秒" % best_time
	badge_lbl.text = "称号：%s%s" % [str(rank_info["name"]), rec_tag]
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameUI.style_floating_label(badge_lbl, 17, rank_info["col"], 4)
	vb.add_child(badge_lbl)

	var stats_lbl := Label.new()
	stats_lbl.text = "最终危险度 Lv.%d    |    躲过障碍 %d 个    |    擦身险过 %d 次" % [
		threat_level, obstacles_dodged, graze_count
	]
	stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameUI.style_floating_label(stats_lbl, 15, Color(0.84, 0.90, 0.90), 3)
	vb.add_child(stats_lbl)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 8)
	vb.add_child(sp)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 18)
	vb.add_child(btns)

	var retry_btn := GameUI.make_blade_button("再来一局 [R]", true, Vector2(186, 46), 18)
	retry_btn.pressed.connect(func(): restart_level.emit())
	btns.add_child(retry_btn)

	var menu_btn := GameUI.make_blade_button("返回主菜单 [ESC]", false, Vector2(186, 46), 18)
	menu_btn.pressed.connect(func(): back_to_select.emit())
	btns.add_child(menu_btn)

	retry_btn.grab_focus()
	card.pivot_offset = card.custom_minimum_size * 0.5
	card.scale = Vector2(0.90, 0.90)
	card.modulate.a = 0.0
	var tw := card.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(card, "scale", Vector2.ONE, 0.26)
	tw.parallel().tween_property(card, "modulate:a", 1.0, 0.20)
