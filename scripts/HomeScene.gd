extends Node3D
class_name HomeScene

## "我们的家" — Cozy Standalone 3D Miniature Dollhouse Home (2 Bedrooms, 2 Bathrooms [Sitting + Squat],
## Living Room w/ Keepsake Shelf, L-Kitchen, Scenic Balcony) + Sculpted 3D Dachshund + Partner Daily AI!
## Entered directly by clicking the fairytale cottage in Main Menu's 3D forest diorama.

signal back_to_select

const HOME_MIN_X := -9.65
const HOME_MAX_X := 9.65
const HOME_MIN_Z := -7.15
const HOME_MAX_Z := 7.05

var player_role: String = "boy"
var partner_role: String = "girl"

var clock: float = 0.0
var is_settings_open: bool = false

# Camera state (oblique dollhouse camera with smooth scroll zoom & right-drag orbit!)
var cam: Camera3D
var cam_dist: float = 15.2
var cam_target_dist: float = 15.2
var cam_yaw: float = 0.0
var cam_target_yaw: float = 0.0
var cam_pitch_deg: float = 44.0
var cam_target_pitch_deg: float = 44.0
var cam_focus: Vector3 = Vector3(-1.0, 0.85, 0.8)
var is_orbit_dragging: bool = false
var _fp_free_cursor := false
var _window_focused := true
var front_wall := Node3D.new()
var hallway_wall := Node3D.new()
var _wall_parent: Node3D
var _kitchen_back := Node3D.new()
var _lintels: Array[MeshInstance3D] = []
var _saved_msaa: Viewport.MSAA
var preview_cam_override: bool = false
var is_first_person: bool = false
var fp_yaw: float = 0.0
var fp_pitch_deg: float = -6.0
var fp_blend: float = 0.0
var fp_bob_t: float = 0.0
var fp_btn: Button = null
var fp_crosshair: Control = null
var hint_label: Label = null

# Collision AABBs for walls & bulky furniture (XZ Rect2)
var wall_aabbs: Array[Rect2] = []
var solid_aabbs: Array[Rect2] = []

# Characters & Pet
var player_model: Chibi3D
var partner_model: Chibi3D
var dog: Dachshund3D

var p_pos: Vector3 = Vector3(-1.2, 0.0, 1.0)
var p_vel: Vector3 = Vector3.ZERO
var p_yaw: float = 0.0
var p_grounded: bool = true
var p_step_cd: float = 0.0
var p_sitting_spot: String = "" # "" | "sofa" | "balcony"

# Partner autonomous daily life AI
var ta_pos: Vector3 = Vector3(2.2, 0.0, 1.2)
var ta_yaw: float = -0.6
var ta_state: String = "walk" # walk | idle | sit_with_player
var ta_timer: float = 4.5
var ta_target: Vector3 = Vector3(4.2, 0.0, 4.8)
var ta_spots: Array[Dictionary] = []

# Fetch Red Ball physics
var red_ball: MeshInstance3D = null
var ball_pos: Vector3 = Vector3(-2.6, 0.14, 1.5)
var ball_vel: Vector3 = Vector3.ZERO
var ball_active: bool = false

# Interactive Objects & Dynamic References
var interactables: Array[Dictionary] = [] # {id, pos, radius, label, action}
var active_interactable: Dictionary = {}
var furniture_refs: Dictionary = {}
const TV_CLIPS := ["背噜妹", "喂噜妹", "野餐噜妹", "洗澡噜妹", "摇篮噜妹"]
var tv_player: VideoStreamPlayer
var tv_closeup := false
var tv_picker: VBoxContainer
var dog_closeup := false
var tv_channel: int = 0
var living_lamp_on: bool = true
var bedroom_lamps_on: bool = true
var sit_lid_wobble: float = 0.0
var pot_lid_lift: float = 0.0
var kitchen_steam: Array[Dictionary] = []
var swaying_clothes: Array[Node3D] = []
var fireflies: Array[Dictionary] = []
var ambient_hearts: Array[Dictionary] = []

var mood_idx: int = 0 # 0: 暮光 Twilight | 1: 暖阳 Sunny | 2: 星夜 Amber
var mood_btn: Button = null
var sky_mat_ref: ProceduralSkyMaterial
var env_ref: Environment
var sky_dir_ref: DirectionalLight3D
var warm_fill_ref: DirectionalLight3D
var bal_light_ref: OmniLight3D
var shower_on: bool = false
var shower_cd: float = 0.0
var vinyl_playing: bool = false
var vinyl_track_idx: int = 0
var vinyl_note_cd: float = 0.0
var study_screen_alt: bool = false
var player_has_iced_tea: bool = false

# Anti-Slop Floating HUD
var ui_layer: CanvasLayer
var room_label: Label
var interact_prompt: Label
var toast_panel: Control
var toast_label: Label
var toast_timer: float = 0.0
var cur_room_name: String = ""


func init_role(role: String) -> void:
	player_role = role
	partner_role = "girl" if role == "boy" else "boy"


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_saved_msaa = get_viewport().msaa_3d
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_setup_environment_and_lights()
	_build_floors_and_twilight_exterior()
	_build_walls_doors_and_windows()
	_build_all_room_furniture()
	_setup_tv()
	_spawn_characters_and_dachshund()
	for bounds in solid_aabbs:
		var center := bounds.get_center()
		var y := .046 if center.x < -4.0 and center.y < 3.0 else .026
		var contact := HomeFurniture3D.contact(self,Vector3(center.x,y,center.y),bounds.size*1.34+Vector2(.46,.46),.41,4.0)
		if bounds.has_point(Vector2(-1.48,3.96)):
			contact.reparent(furniture_refs["fridge"])
	HomeFurniture3D.contact(dog,Vector3(0,.005,-.015),Vector2(.64,1.38),.53)
	HomeFurniture3D.contact(player_model,Vector3(0,.052,0),Vector2(1.08,.89),.41)
	HomeFurniture3D.contact(partner_model,Vector3(0,.052,0),Vector2(1.08,.89),.41)
	_update_cutaway(1.0)
	_register_interactables()
	_build_hud()
	SoundFX.play("door_open", -6.0)
	_show_toast("欢迎回家！小腊肠在等你，靠近它按 F 看看吧。", 4.6)


func _exit_tree() -> void:
	get_viewport().msaa_3d = _saved_msaa
	is_orbit_dragging = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _fp_looking() -> bool:
	return is_first_person and _window_focused and not (_fp_free_cursor or is_settings_open or dog_closeup or tv_closeup)


func _sync_home_pointer() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var looking := _fp_looking()
	if fp_crosshair:
		fp_crosshair.visible = looking
	if is_first_person and hint_label:
		hint_label.text = "按 Tab 恢复鼠标环顾  ·  V 俯视" if _fp_free_cursor else "WASD 移动  ·  Shift 疾跑  ·  鼠标环顾  ·  左键/E 互动  ·  Tab 显示光标  ·  V 俯视"
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if looking else Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		is_orbit_dragging = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		is_orbit_dragging = false
		_window_focused = false
		_sync_home_pointer()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_window_focused = true
		# The main menu restores its cursor on focus. Apply the home camera mode afterwards.
		_sync_home_pointer.call_deferred()


func _input(event: InputEvent) -> void:
	# Catch Tab before UI focus traversal. Other views keep their normal controls.
	if not is_first_person or is_settings_open or dog_closeup or tv_closeup:
		return
	if event is InputEventKey and event.keycode == KEY_TAB and event.pressed:
		if not event.echo:
			_fp_free_cursor = not _fp_free_cursor
			_sync_home_pointer()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if not is_settings_open:
				is_settings_open = true
				is_orbit_dragging = false
				_sync_home_pointer()
				var sui := SettingsUI.open(self, true)
				sui.back_to_menu_requested.connect(func():
					back_to_select.emit()
				)
				sui.restart_requested.connect(func():
					if dog_closeup:
						_set_dog_closeup(false)
					_stand_up_from_seat()
					p_pos = Vector3(-1.2, 0.0, 1.0)
					p_vel = Vector3.ZERO
					_show_toast("已回到温馨玄关门前~", 2.0)
				)
				sui.tree_exited.connect(func():
					is_settings_open = false
					_sync_home_pointer.call_deferred()
				)
			get_viewport().set_input_as_handled()
		elif tv_closeup and not is_settings_open and event.keycode >= KEY_1 and event.keycode < KEY_1 + TV_CLIPS.size():
			_play_tv_clip(event.keycode - KEY_1)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F and not is_settings_open and p_sitting_spot.is_empty():
			if dog_closeup:
				_set_dog_closeup(false)
			elif dog and dog.ai_state.begins_with("fetch"):
				_show_toast("等小腊肠把球叼回来吧", 1.8)
			elif dog and dog.position.distance_to(p_pos) <= 2.35:
				_set_dog_closeup(true)
			else:
				_show_toast("靠近小腊肠后，按 F 看看它吧", 1.8)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_V:
			set_first_person(not is_first_person)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_L:
			_cycle_lighting_mood()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("telepathy"): # E / H interact!
			_trigger_nearby_interaction()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("attack"): # J throw fetch ball!
			throw_fetch_ball()
			get_viewport().set_input_as_handled()

	elif event is InputEventMouseButton:
		if dog_closeup:
			if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not is_settings_open:
				_execute_interaction("pet_dog")
			return
		if tv_closeup:
			if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not is_settings_open:
				_show_tv_picker()
			return
		if is_first_person:
			if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not is_settings_open:
				if _fp_looking():
					_trigger_fp_aim_or_nearby_interaction()
				elif _fp_free_cursor:
					_trigger_fp_aim_or_nearby_interaction(event.position)
			return
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			cam_target_dist = clampf(cam_target_dist - 1.35, 8.8, 22.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			cam_target_dist = clampf(cam_target_dist + 1.35, 8.8, 22.5)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			is_orbit_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_handle_mouse_click_interact(event.position)

	elif event is InputEventMouseMotion:
		if _fp_looking():
			# Read relative travel while the pointer is locked to the reticle.
			var rel: Vector2 = event.screen_relative
			if rel.is_zero_approx():
				rel = event.relative
			fp_yaw = wrapf(fp_yaw - rel.x * .0037, -PI, PI)
			fp_pitch_deg = clampf(fp_pitch_deg - rel.y * .17, -68.0, 68.0)
			if p_sitting_spot.is_empty():
				p_yaw = fp_yaw + PI
		elif is_orbit_dragging:
			var rel: Vector2 = event.relative
			cam_target_yaw = clampf(cam_target_yaw - rel.x * 0.0055, -0.68, 0.68)
			cam_target_pitch_deg = clampf(cam_target_pitch_deg + rel.y * 0.14, 30.0, 58.0)


# ==============================================================================
# 1. CINEMATIC MULTI-LIGHT WARM/COOL ATMOSPHERE
# ==============================================================================
func _setup_environment_and_lights() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.06, 0.13, 0.22)
	smat.sky_horizon_color = Color(0.18, 0.34, 0.44)
	smat.ground_bottom_color = Color(0.05, 0.09, 0.11)
	smat.ground_horizon_color = Color(0.12, 0.22, 0.26)
	sky.sky_material = smat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.59, 0.59, 0.63)
	env.ambient_light_energy = 0.41
	env.tonemap_mode = Environment.TONE_MAPPER_ACES

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Cool twilight-blue evening skylight streaming gently in from the balcony side (+Z -> -Z)!
	var sky_dir := DirectionalLight3D.new()
	sky_dir.light_color = Color(0.78, 0.865, 1.0)
	sky_dir.light_energy = 0.36
	sky_dir.shadow_enabled = true
	sky_dir.shadow_blur = 2.2
	sky_dir.shadow_opacity = 0.60
	sky_dir.directional_shadow_max_distance = 38.0
	sky_dir.rotation_degrees = Vector3(-52.0, 22.0, 0.0)
	add_child(sky_dir)

	# Subtle warm golden interior fill opposing cool twilight sky!
	var warm_fill := DirectionalLight3D.new()
	warm_fill.light_color = Color(1.0, 0.86, 0.64)
	warm_fill.light_energy = 0.18
	warm_fill.rotation_degrees = Vector3(-42.0, -145.0, 0.0)
	add_child(warm_fill)

	# Balcony warm twilight ambient pool
	var bal_light := OmniLight3D.new()
	bal_light.light_color = Color(1.0, 0.84, 0.54)
	bal_light.light_energy = 0.39
	bal_light.omni_range = 10.0
	bal_light.position = Vector3(4.8, 2.55, 5.4)
	add_child(bal_light)

	sky_mat_ref = smat
	env_ref = env
	sky_dir_ref = sky_dir
	warm_fill_ref = warm_fill
	bal_light_ref = bal_light

	cam = Camera3D.new()
	cam.fov = 44.0
	cam.near = 0.2
	cam.far = 110.0
	add_child(cam)
	_apply_camera_transform()


# ==============================================================================
# 2. DISTINCT ROOM FLOORS & TWILIGHT FOREST EXTERIOR SURROUND
# ==============================================================================
func _build_floors_and_twilight_exterior() -> void:
	# Exterior dark twilight forest hill plateau surrounding our miniature house!
	var ground := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(58.0, 1.2, 46.0)
	ground.mesh = gm
	ground.material_override = VisualPolish.make_terrain_mat(
		Color(0.11, 0.25, 0.19), Color(0.20, 0.36, 0.22), Color(0.05, 0.12, 0.16), 0.38
	)
	ground.position = Vector3(0.0, -0.78, 2.0)
	add_child(ground)

	# Architectural Foundation Plinth cleanly recessed below y = -0.045 (ZERO Z-fighting with room floors!)
	HomeFurniture3D.box(self, Vector3(0.0, -0.19, -0.05), Vector3(20.6, 0.28, 15.6), HomeFurniture3D.mat(Color(0.24, 0.22, 0.22), 0.85))

	# 1. Warm Honey-Oak Hardwood Floors: Master Bed + Living Room + Second Bed (top cleanly at y = 0.0!)
	var oak_floor := HomeFurniture3D.surface(Color("ae8264"), HomeFurniture3D.Finish.PLANKS)
	HomeFurniture3D.box(self, Vector3(-6.3, -0.02, -4.65), Vector3(7.4, 0.04, 5.7), oak_floor)
	HomeFurniture3D.box(self, Vector3(6.3, -0.02, -4.65), Vector3(7.4, 0.04, 5.7), oak_floor)
	HomeFurniture3D.box(self, Vector3(-2.3, -0.02, 0.70), Vector3(15.4, 0.04, 5.0), oak_floor)

	# 2. Kitchen Warm Limestone-Cream Tile Floor (-10.0..-0.6, +3.2..+7.4) with subtle grid grout!
	var kit_a := HomeFurniture3D.mat(Color("cfbba0"), 0.57)
	var kit_b := HomeFurniture3D.mat(Color("c6b49d"), 0.54)
	HomeFurniture3D.box(self, Vector3(-5.3, -0.025, 5.30), Vector3(9.4, 0.04, 4.2), HomeFurniture3D.mat(Color(0.62, 0.58, 0.52), 0.7))
	for ix in range(10):
		for iz in range(5):
			var tx := -10.0 + (float(ix) + 0.5) * (9.4 / 10.0)
			var tz := 3.2 + (float(iz) + 0.5) * (4.2 / 5.0)
			HomeFurniture3D.box(self, Vector3(tx, -0.002, tz), Vector3(9.4 / 10.0 - 0.022, 0.012, 4.2 / 5.0 - 0.022), kit_a if (ix + iz) % 2 == 0 else kit_b)

	# 3. Bathroom 1 (Sitting Toilet) Rich Champagne-Ivory & Dusty Powder-Blue Checkered Ceramic Tiles!
	var b1_a := HomeFurniture3D.mat(Color(0.84, 0.82, 0.76), 0.24)
	var b1_b := HomeFurniture3D.mat(Color("88a89f"), 0.24)
	HomeFurniture3D.box(self, Vector3(0.0, -0.025, -4.65), Vector3(5.2, 0.04, 5.7), HomeFurniture3D.mat(Color(0.54, 0.60, 0.66), 0.65))
	for ix in range(8):
		for iz in range(9):
			var tx := -2.6 + (float(ix) + 0.5) * (5.2 / 8.0)
			var tz := -7.5 + (float(iz) + 0.5) * (5.7 / 9.0)
			HomeFurniture3D.box(self, Vector3(tx, -0.002, tz), Vector3(5.2 / 8.0 - 0.025, 0.012, 5.7 / 9.0 - 0.025), b1_a if (ix + iz) % 2 == 0 else b1_b)

	# 4. Bathroom 2 (Squat Toilet) Clean Dove-Grey & Warm Alabaster Small Ceramic Square Tiles!
	var b2_a := HomeFurniture3D.mat(Color(0.84, 0.87, 0.89), 0.24)
	var b2_b := HomeFurniture3D.mat(Color(0.70, 0.75, 0.80), 0.26)
	HomeFurniture3D.box(self, Vector3(7.7, -0.025, 0.70), Vector3(4.6, 0.04, 5.0), HomeFurniture3D.mat(Color(0.52, 0.56, 0.62), 0.65))
	for ix in range(7):
		for iz in range(8):
			var tx := 5.4 + (float(ix) + 0.5) * (4.6 / 7.0)
			var tz := -1.8 + (float(iz) + 0.5) * (5.0 / 8.0)
			HomeFurniture3D.box(self, Vector3(tx, -0.002, tz), Vector3(4.6 / 7.0 - 0.025, 0.012, 5.0 / 8.0 - 0.025), b2_a if (ix + iz) % 2 == 0 else b2_b)

	# 5. Scenic Balcony Slatted Cedar Wood Decking! (-0.6..+10.0, +3.2..+7.4)
	HomeFurniture3D.box(self, Vector3(4.7, -0.03, 5.30), Vector3(10.6, 0.04, 4.2), HomeFurniture3D.mat(Color(0.20, 0.14, 0.10), 0.85))
	var deck_a := HomeFurniture3D.wood_mat(Color(0.60, 0.40, 0.24), 2.2)
	var deck_b := HomeFurniture3D.wood_mat(Color(0.54, 0.36, 0.21), 2.2)
	for bi in range(11):
		var bz := 3.2 + (float(bi) + 0.5) * (4.2 / 11.0)
		HomeFurniture3D.box(self, Vector3(4.7, -0.002, bz), Vector3(10.52, 0.022, 4.2 / 11.0 - 0.032), deck_a if bi % 2 == 0 else deck_b)

	# 6. Twilight Enchanted Pines & Drifting Golden Fireflies visible outside the Balcony!
	var pine_m := HomeFurniture3D.mat(Color(0.12, 0.34, 0.24), 0.86)
	var trunk_m := HomeFurniture3D.mat(Color(0.32, 0.20, 0.12), 0.90)
	for tpos in [
		Vector3(-13.8, -0.2, 4.5), Vector3(-13.2, -0.2, -3.5), Vector3(-11.8, -0.2, 10.5),
		Vector3(13.8, -0.2, 3.8), Vector3(13.4, -0.2, -4.2), Vector3(12.2, -0.2, 10.2),
		Vector3(-4.5, -0.2, 12.8), Vector3(2.2, -0.2, 13.4), Vector3(7.6, -0.2, 12.6),
		Vector3(-8.5, -0.2, -12.0), Vector3(0.5, -0.2, -12.6), Vector3(8.5, -0.2, -11.8),
	]:
		var tr := Node3D.new()
		tr.position = tpos
		tr.scale = Vector3.ONE * 1.45
		add_child(tr)
		HomeFurniture3D.cyl(tr, Vector3(0, 0.8, 0), 0.20, 0.32, 1.6, trunk_m, Vector3.ZERO, 7)
		for ti in range(3):
			HomeFurniture3D.cyl(tr, Vector3(0, 1.85 + float(ti) * 0.85, 0), 0.0, 1.25 - float(ti) * 0.26, 1.5, pine_m, Vector3.ZERO, 7)

	var ff_mat := HomeFurniture3D.mat(Color(1.0, 0.90, 0.46), 0.2, 0.0, Color(1.0, 0.86, 0.38), 1.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202609
	for i in range(18):
		var fx := rng.randf_range(-11.5, 11.5)
		var fz := rng.randf_range(8.2, 12.5) if i < 12 else rng.randf_range(-11.0, -8.5)
		var fy := rng.randf_range(0.8, 3.6)
		var fmi := HomeFurniture3D.sphere(self, Vector3(fx, fy, fz), Vector3(0.11, 0.11, 0.11), ff_mat, 8, 6)
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fireflies.append({"node": fmi, "base": Vector3(fx, fy, fz), "phase": rng.randf_range(0.0, TAU)})


# ==============================================================================
# 3. ARCHITECTURAL WALLS WITH BASEBOARDS, DOOR FRAMES, WINDOWS & BALCONY GLASS
# ==============================================================================
func _add_wall_seg(p0: Vector2, p1: Vector2, h: float, thick: float, col: Color, add_cap: bool = true, register_col: bool = true) -> void:
	var mid := (p0 + p1) * 0.5
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.02:
		return
	var is_x := absf(diff.x) >= absf(diff.y)
	var sz := Vector3(length, h, thick) if is_x else Vector3(thick, h, length)
	# Warm smooth matte interior plaster (clean cozy architectural finish, zero blotchy blue tint!)
	var wall_m := HomeFurniture3D.surface(col, HomeFurniture3D.Finish.PLASTER)
	HomeFurniture3D.box(_wall_parent, Vector3(mid.x, h * 0.5, mid.y), sz, wall_m)

	# Architectural crisp ivory baseboard trim (踢脚线) + lower wainscot chair-rail accent!
	var trim_m := HomeFurniture3D.mat(Color(0.92, 0.89, 0.83), 0.52)
	var bsz := Vector3(length + 0.01, 0.16, thick + 0.048) if is_x else Vector3(thick + 0.048, 0.16, length + 0.01)
	HomeFurniture3D.box(_wall_parent, Vector3(mid.x, 0.08, mid.y), bsz, trim_m)

	if is_x and h > 2.0 and _wall_parent in [hallway_wall,self]:
		var sage_panel := HomeFurniture3D.mat(Color("879889"),.80)
		HomeFurniture3D.box(_wall_parent,Vector3(mid.x,.452,mid.y),Vector3(length,.59,thick+.021),sage_panel)
		HomeFurniture3D.box(_wall_parent,Vector3(mid.x,.755,mid.y),Vector3(length,.059,thick+.075),trim_m)
		var count := maxi(1,roundi(length/.52))
		for i in range(count):
			var x := mid.x - length*.5 + (i+.5)*length/count
			HomeFurniture3D.box(_wall_parent,Vector3(x,.452,mid.y),Vector3(.027,.59,thick+.046),sage_panel)
	# Dollhouse walnut top cross-section cap on cutaway walls!
	if add_cap:
		var cap_m := HomeFurniture3D.wood_mat(Color(0.38, 0.24, 0.15), 2.0)
		var csz := Vector3(length + 0.04, 0.06, thick + 0.05) if is_x else Vector3(thick + 0.05, 0.06, length + 0.04)
		HomeFurniture3D.box(_wall_parent, Vector3(mid.x, h + 0.02, mid.y), csz, cap_m)

	if register_col:
		var rx := mid.x - sz.x * 0.5
		var rz := mid.y - sz.z * 0.5
		wall_aabbs.append(Rect2(rx, rz, sz.x, sz.z))


func _add_door_frame(center_xz: Vector2, width: float, along_x: bool, frame_h: float = 2.26) -> void:
	var fm := HomeFurniture3D.wood_mat(Color(0.50, 0.33, 0.20), 2.2)
	var hw := width * 0.5
	if along_x:
		HomeFurniture3D.box(_wall_parent, Vector3(center_xz.x - hw, frame_h * 0.5, center_xz.y), Vector3(0.10, frame_h, 0.28), fm)
		HomeFurniture3D.box(_wall_parent, Vector3(center_xz.x + hw, frame_h * 0.5, center_xz.y), Vector3(0.10, frame_h, 0.28), fm)
		_lintels.append(HomeFurniture3D.box(_wall_parent, Vector3(center_xz.x, frame_h, center_xz.y), Vector3(width + 0.14, 0.12, 0.30), fm))
	else:
		HomeFurniture3D.box(_wall_parent, Vector3(center_xz.x, frame_h * 0.5, center_xz.y - hw), Vector3(0.28, frame_h, 0.10), fm)
		HomeFurniture3D.box(_wall_parent, Vector3(center_xz.x, frame_h * 0.5, center_xz.y + hw), Vector3(0.28, frame_h, 0.10), fm)
		HomeFurniture3D.box(_wall_parent, Vector3(center_xz.x, frame_h, center_xz.y), Vector3(0.30, 0.12, width + 0.14), fm)


func _add_mullioned_window(pos: Vector3, w: float, h: float, rot_y_deg: float, with_curtains: bool = true) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	add_child(g)
	var wm := HomeFurniture3D.wood_mat(Color("c2af8a"), 2.0)
	# Twilight blue glowing window glass pane!
	var pane_m := HomeFurniture3D.mat(Color("466689"), 0.33, 0.1, Color("689abc"), 0.56)
	HomeFurniture3D.box(g, Vector3(0.0, 0.0, 0.0), Vector3(w, h, 0.05), pane_m)
	# Outer frame & mullion grid bars + windowsill
	HomeFurniture3D.box(g, Vector3(0.0, h * 0.5, 0.03), Vector3(w + 0.12, 0.09, 0.12), wm)
	HomeFurniture3D.box(g, Vector3(0.0, -h * 0.5, 0.06), Vector3(w + 0.18, 0.10, 0.22), wm) # Sill
	HomeFurniture3D.box(g, Vector3(-w * 0.5, 0.0, 0.03), Vector3(0.09, h, 0.12), wm)
	HomeFurniture3D.box(g, Vector3(w * 0.5, 0.0, 0.03), Vector3(0.09, h, 0.12), wm)
	HomeFurniture3D.box(g, Vector3(0.0, 0.0, 0.03), Vector3(0.055, h, 0.09), wm)
	HomeFurniture3D.box(g, Vector3(0.0, 0.05, 0.03), Vector3(w, 0.055, 0.09), wm)
	if with_curtains:
		HomeFurniture3D.cyl(g, Vector3(0.0, h * 0.5 + 0.14, 0.12), 0.022, 0.022, w + 0.65, HomeFurniture3D.brass_mat(), Vector3(0, 0, 90))
		var cur_m := HomeFurniture3D.fabric_mat(Color("b67c55"))
		for side in [-1.0, 1.0]:
			for fold in range(5):
				var dx: float = side*(w*.5-.095+.076*fold)
				HomeFurniture3D.add_cushion(g,Vector3(dx,-.12,.144+.036*cos(fold*PI)),Vector3(.118,h+.48,.086),cur_m,Vector3.ZERO,.016)
				HomeFurniture3D.cyl(g,Vector3(dx,h*.5+.112,.12),.027,.026,.079,HomeFurniture3D.brass_mat(),Vector3.ZERO,10)
			HomeFurniture3D.box(g,Vector3(side*(w*.5+.056),-.31,.224),Vector3(.42,.057,.024),HomeFurniture3D.brass_mat())


func _build_walls_doors_and_windows() -> void:
	add_child(front_wall)
	add_child(_kitchen_back)
	add_child(hallway_wall)
	_wall_parent = self
	var cream_w := Color(0.86, 0.795, 0.69)
	var sage_w := Color(0.78, 0.84, 0.79)
	var tile_w := Color(0.81, 0.85, 0.88)
	var th := 0.22
	var back_h := 3.25
	var mid_h := 2.32

	# 1. FULL-HEIGHT OUTER BACK & SIDE SHELL (North z=-7.5, West x=-10.0, East x=+10.0)
	_add_wall_seg(Vector2(-10.0, -7.5), Vector2(10.0, -7.5), back_h, th, cream_w, true)
	_add_wall_seg(Vector2(-10.0, -7.5), Vector2(-10.0, 7.4), back_h, th, cream_w, true)
	_add_wall_seg(Vector2(10.0, -7.5), Vector2(10.0, 3.2), back_h, th, cream_w, true)
	# Balcony right side rail-wall (lower height so twilight forest opens up!)
	_add_wall_seg(Vector2(10.0, 3.2), Vector2(10.0, 7.4), 1.15, 0.18, Color(0.86, 0.82, 0.74), true)

	# Multi-pane twilight windows along North outer wall (Bath 1 clerestory spaced cleanly above halo mirror!)
	_add_mullioned_window(Vector3(-8.4, 2.05, -7.36), 1.55, 1.35, 0.0, true)
	_add_mullioned_window(Vector3(0.18, 2.72, -7.36), 1.40, 0.48, 0.0, false)
	_add_mullioned_window(Vector3(6.6, 2.05, -7.36), 1.65, 1.35, 0.0, true)

	# White Subway-Tile Backsplash accent panel along Kitchen West Wall!
	HomeFurniture3D.box(self, Vector3(-9.86, 1.55, 5.28), Vector3(0.04, 1.24, 3.84), HomeFurniture3D.mat(Color(0.97, 0.97, 0.96), 0.20))

	# 2. BACK-ROW ROOM DIVIDERS (x = -2.6 between Master Bed & Bath 1; x = +2.6 between Bath 1 & Bed 2)
	_add_wall_seg(Vector2(-2.6, -7.5), Vector2(-2.6, -1.8), mid_h, th, tile_w, true)
	_add_wall_seg(Vector2(2.6, -7.5), Vector2(2.6, -1.8), mid_h, th, tile_w, true)

	_wall_parent = hallway_wall
	# 3. NORTH LIVING ROOM WALL (z = -1.8) with 3 generous framed doorways!
	# Master Bed door: x ∈ [-4.9 .. -3.1] | Bath 1 door: x ∈ [-0.85 .. +0.85] | Bed 2 door: x ∈ [+3.3 .. +5.1]
	_add_wall_seg(Vector2(-10.0, -1.8), Vector2(-4.9, -1.8), mid_h, th, cream_w, true)
	_add_wall_seg(Vector2(-3.1, -1.8), Vector2(-0.85, -1.8), mid_h, th, cream_w, true)
	_add_wall_seg(Vector2(0.85, -1.8), Vector2(3.3, -1.8), mid_h, th, cream_w, true)
	_add_wall_seg(Vector2(5.1, -1.8), Vector2(10.0, -1.8), mid_h, th, sage_w, true)
	_add_door_frame(Vector2(-4.0, -1.8), 1.80, true)
	_add_door_frame(Vector2(0.0, -1.8), 1.70, true)
	_add_door_frame(Vector2(4.2, -1.8), 1.80, true)

	_wall_parent = self
	# 4. BATHROOM 2 (SQUAT TOILET) WEST WALL (x = +5.4, z ∈ [-1.8 .. +3.2]) with doorway z ∈ [-0.85 .. +0.85]!
	_add_wall_seg(Vector2(5.4, -1.8), Vector2(5.4, -0.85), mid_h, th, tile_w, true)
	_add_wall_seg(Vector2(5.4, 0.85), Vector2(5.4, 3.2), mid_h, th, tile_w, true)
	_add_door_frame(Vector2(5.4, 0.0), 1.70, false)
	_wall_parent = front_wall
	# Wall between Bath 2 & Balcony (z = +3.2, x ∈ [+5.4 .. +10.0])
	_add_wall_seg(Vector2(5.4, 3.2), Vector2(10.0, 3.2), mid_h, th, tile_w, true)

	# 5. KITCHEN DIVIDER WALL (z = +3.2, x ∈ [-10.0 .. -0.6]) with wide open 3.0m Kitchen Archway (x ∈ [-5.2 .. -2.2])!
	_wall_parent = _kitchen_back
	_add_wall_seg(Vector2(-10.0, 3.2), Vector2(-5.2, 3.2), mid_h, th, cream_w, true)
	_wall_parent = front_wall
	_add_wall_seg(Vector2(-2.2, 3.2), Vector2(-0.6, 3.2), mid_h, th, cream_w, true)
	_add_door_frame(Vector2(-3.7, 3.2), 3.00, true)
	_wall_parent = self
	# Wall dividing Kitchen & Balcony (x = -0.6, z ∈ [+3.2 .. +7.4]) — sleek low cutaway + frosted window partition!
	_add_wall_seg(Vector2(-0.6, 3.2), Vector2(-0.6, 7.4), 1.15, th, cream_w, true)

	# 6. TRANSLUCENT SLIDING GLASS PATIO DOOR between Living Room & Balcony (z = +3.2, x ∈ [-0.6 .. +5.4])!
	# Wide open walkable center opening: x ∈ [+1.1 .. +3.7] (2.6m wide!)
	var frame_dark := HomeFurniture3D.mat(Color(0.16, 0.18, 0.22), 0.36, 0.55)
	var gl_m := HomeFurniture3D.glass_mat(Color(0.76, 0.90, 0.96), 0.26)
	# Left glass panel (-0.6 .. +1.1)
	HomeFurniture3D.box(front_wall, Vector3(0.25, 1.16, 3.2), Vector3(1.66, 2.22, 0.04), gl_m)
	HomeFurniture3D.box(front_wall, Vector3(0.25, 2.28, 3.2), Vector3(1.74, 0.08, 0.10), frame_dark)
	HomeFurniture3D.box(front_wall, Vector3(1.10, 1.16, 3.2), Vector3(0.08, 2.28, 0.10), frame_dark)
	wall_aabbs.append(Rect2(-0.6, 3.08, 1.72, 0.24))
	# Right glass panel (+3.7 .. +5.4)
	HomeFurniture3D.box(front_wall, Vector3(4.55, 1.16, 3.2), Vector3(1.66, 2.22, 0.04), gl_m)
	HomeFurniture3D.box(front_wall, Vector3(4.55, 2.28, 3.2), Vector3(1.74, 0.08, 0.10), frame_dark)
	HomeFurniture3D.box(front_wall, Vector3(3.70, 1.16, 3.2), Vector3(0.08, 2.28, 0.10), frame_dark)
	wall_aabbs.append(Rect2(3.68, 3.08, 1.72, 0.24))
	# Top sliding track header across full 6.0m glass span!
	_lintels.append(HomeFurniture3D.box(front_wall, Vector3(2.40, 2.34, 3.2), Vector3(6.08, 0.10, 0.14), frame_dark))

	# 7. FRONT CUTAWAY KITCHEN WALL (low 0.38m architectural trim) + SCENIC BALCONY GLASS BALUSTRADE!
	_add_wall_seg(Vector2(-10.0, 7.4), Vector2(-0.6, 7.4), 0.38, th, cream_w, true)
	# Transparent Balcony Railing (z = +7.4, x ∈ [-0.6 .. +10.0])!
	HomeFurniture3D.box(self, Vector3(4.7, 0.08, 7.4), Vector3(10.7, 0.16, 0.20), HomeFurniture3D.mat(Color(0.76, 0.74, 0.70), 0.65))
	HomeFurniture3D.box(self, Vector3(4.7, 0.60, 7.4), Vector3(10.4, 0.90, 0.045), gl_m)
	HomeFurniture3D.box(self, Vector3(4.7, 1.08, 7.4), Vector3(10.7, 0.075, 0.12), HomeFurniture3D.wood_mat(Color(0.56, 0.36, 0.20), 2.0))
	for px in [-0.55, 2.0, 4.7, 7.35, 9.95]:
		HomeFurniture3D.box(self, Vector3(px, 0.60, 7.4), Vector3(0.08, 1.04, 0.10), frame_dark)
	# Warm glowing fairy bulbs along the balcony handrail!
	var bulb_m := HomeFurniture3D.mat(Color(1.0, 0.90, 0.60), 0.2, 0.0, Color(1.0, 0.84, 0.45), 2.2)
	for bi in range(11):
		var bx := lerpf(-0.1, 9.5, float(bi) / 10.0)
		HomeFurniture3D.sphere(self, Vector3(bx, 1.00, 7.50), Vector3(0.09, 0.09, 0.09), bulb_m, 8, 6)
	wall_aabbs.append(Rect2(-0.6, 7.28, 10.7, 0.24))


# ==============================================================================
# 4. FURNISH ALL 7 ROOMS & REGISTER COLLIDERS
# ==============================================================================
func _build_all_room_furniture() -> void:
	furniture_refs.merge(HomeFurniture3D.build_living_room(self))
	furniture_refs.merge(HomeFurniture3D.build_master_bedroom(self))
	furniture_refs.merge(HomeFurniture3D.build_second_bedroom(self))
	furniture_refs.merge(HomeFurniture3D.build_bath1_sitting_toilet(self))
	furniture_refs.merge(HomeFurniture3D.build_bath2_squat_toilet(self))
	furniture_refs.merge(HomeFurniture3D.build_kitchen(self))
	furniture_refs.merge(HomeFurniture3D.build_balcony(self))

	if furniture_refs.has("swaying_clothes"):
		swaying_clothes = furniture_refs["swaying_clothes"]

	# Rising gentle soup steam wisps above the Kitchen Pot!
	var st_m := HomeFurniture3D.mat(Color(1.0, 0.98, 0.95), 0.9, 0.0, Color(0.95, 0.92, 0.88), 0.25, 0.28)
	var pot_p: Vector3 = furniture_refs.get("pot_world_pos", Vector3(-9.30, 1.38, 4.24))
	for i in range(4):
		var sw := HomeFurniture3D.sphere(self, pot_p, Vector3(0.22, 0.28, 0.22), st_m, 10, 6)
		sw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kitchen_steam.append({"node": sw, "base": pot_p, "phase": float(i) * 0.25})

	# Register tight furniture AABBs (zero oversized air-walls; walk-in shower, squat toilet deck & doorways stay open!)
	solid_aabbs = [
		Rect2(1.12,-1.65,1.86,.56),  # Entry cabinet
		Rect2(-2.77,-1.29,.62,.60),  # Fig tree
		Rect2(-9.68, -0.94, 0.66, 3.18),  # Living TV Console
		Rect2(-7.30, -0.22, 1.30, 2.20),  # Living Coffee Table
		Rect2(-5.08, -0.52, 1.06, 2.80),  # Living Sofa (wide north aisle into Master Bedroom!)
		Rect2(-7.96, 2.34, 0.42, 0.42),   # Relocated Living Floor Lamp base
		Rect2(-8.52, -1.62, 2.34, 0.50),  # Keepsake Shelf
		Rect2(-7.84, -7.12, 2.88, 2.66),  # Master King Bed
		Rect2(-9.74, -5.35, 0.78, 2.20),  # Master Wardrobe
		Rect2(-3.56, -5.33, 0.68, 1.56),  # Master Vanity
		Rect2(7.24, -7.15, 1.84, 2.58),   # Second Single Bed
		Rect2(3.68, -7.20, 2.36, 0.96),   # Second Study Desk
		Rect2(9.20, -4.18, 0.50, 1.65),   # Second Bookcase
		Rect2(-1.98, -7.08, 0.72, 0.46),  # Bath 1 Toilet back cistern (approach bowl freely!)
		Rect2(-0.52, -7.26, 1.40, 0.76),  # Bath 1 Vanity
		Rect2(0.86, -7.35, 0.12, 2.38),   # Bath 1 Shower glass partition only (walkable shower interior!)
		Rect2(9.50, -0.82, 0.42, 0.94),   # Bath 2 Squat Toilet rear cistern only (step onto ceramic pan deck!)
		Rect2(8.48, 1.66, 0.72, 0.88),    # Bath 2 Pedestal Sink
		Rect2(-9.86, 3.32, 1.02, 3.92),   # Kitchen West Counter
		Rect2(-8.84, 3.32, 3.36, 0.98),   # Kitchen North Counter
		Rect2(-2.06, 3.44, 1.18, 1.04),   # Kitchen Fridge
		Rect2(-5.78, 5.15, 1.86, 1.22),   # Kitchen Dining Table
		Rect2(-0.18, 5.75, 1.50, 1.05),   # Balcony Plant Rack
		Rect2(3.52, 5.22, 2.96, 0.98),    # Balcony Rattan Chairs & Table
	]


# ==============================================================================
# 5. SPAWN PLAYER, PARTNER DAILY AI, DACHSHUND & FETCH BALL
# ==============================================================================
func _spawn_characters_and_dachshund() -> void:
	player_model = Chibi3D.create(player_role)
	player_model.scale = Vector3.ONE * 0.88
	p_pos = Vector3(-1.4, 0.0, 0.95)
	p_yaw = 0.25
	player_model.position = p_pos
	player_model.rotation.y = p_yaw
	add_child(player_model)

	partner_model = Chibi3D.create(partner_role)
	partner_model.scale = Vector3.ONE * 0.88
	ta_pos = Vector3(1.15, 0.0, 1.45)
	ta_yaw = -0.8
	partner_model.position = ta_pos
	partner_model.rotation.y = ta_yaw
	add_child(partner_model)

	# Partner's cozy daily living routine spots!
	ta_spots = [
		{"pos": Vector3(-5.25, 0.0, 2.25), "yaw": -1.4, "name": "看电视"},
		{"pos": Vector3(2.35, 0.0, 5.05), "yaw": 0.4, "name": "阳台赏花"},
		{"pos": Vector3(-7.45, 0.0, 5.15), "yaw": -1.5, "name": "厨房看汤锅"},
		{"pos": Vector3(-5.55, 0.0, -3.15), "yaw": -2.5, "name": "主卧整理"},
		{"pos": Vector3(4.85, 0.0, -4.65), "yaw": PI, "name": "次卧看电脑"},
		{"pos": Vector3(1.15, 0.0, 1.05), "yaw": -0.6, "name": "客厅漫步"},
	]
	ta_target = ta_spots[1]["pos"]
	ta_state = "walk"
	ta_timer = 7.0

	# Greet the player on the round entry rug.
	dog = Dachshund3D.create()
	dog.scale = Vector3.ONE * 1.12
	dog.position = Vector3(-0.10, .021, .47)
	dog.rotation.y = -1.08
	add_child(dog)
	var dog_wps: Array[Vector3] = [
		Vector3(-1.4, 0.0, 1.6),
		Vector3(2.2, 0.0, 0.4),
		Vector3(2.4, 0.0, 4.8),
		Vector3(6.6, 0.0, 4.4),
		Vector3(-3.6, 0.0, 4.5),
		Vector3(-4.2, 0.0, -3.2),
		Vector3(4.4, 0.0, -3.4),
		Vector3(-5.6, 0.0, 2.4),
	]
	var dog_naps: Array[Vector3] = [
		furniture_refs.get("dog_bed_pos", Vector3(7.95, 0.0, 4.65)),
		Vector3(2.2, 0.0, 5.4),
		Vector3(-5.8, 0.0, 2.1),
	]
	dog.setup_home_ai(dog_wps, dog_naps, furniture_refs.get("dog_bowl_pos", Vector3(6.95, 0.0, 4.95)), Callable(self, "_resolve_walk_pos"))
	# Pause for a greeting before the first patrol.
	dog.ai_state = "follow"
	dog.state_timer = 7.0
	dog.ball_picked_up.connect(func():
		ball_active = false
	)
	dog.fetched_ball_returned.connect(func():
		ball_pos = red_ball.position
		_show_toast("小腊肠摇着尾巴把小红球叼回你脚边啦！真棒！♥", 2.8)
	)

	# Glossy Bouncy Red Fetch Ball!
	red_ball = HomeFurniture3D.sphere(self, Vector3(-2.6, 0.14, 1.85), Vector3(0.28, 0.28, 0.28), HomeFurniture3D.mat(Color(0.95, 0.24, 0.28), 0.24, 0.05, Color(0.92, 0.20, 0.24), 0.18), 16, 10)
	ball_pos = red_ball.position


func _register_interactables() -> void:
	interactables = [
		{"id": "sit_toilet", "pos": Vector3(-1.62, 0.5, -6.20), "radius": 1.85, "label": "[E] 坐上坐便器"},
		{"id": "squat_toilet", "pos": Vector3(8.85, 0.4, -0.35), "radius": 2.00, "label": "[E] 蹲上蹲便器"},
		{"id": "tv", "pos": Vector3(-8.45, 1.0, 0.65), "radius": 1.85, "label": "[E] 坐下选片"},
		{"id": "living_lamp", "pos": Vector3(-7.75, 1.0, 2.40), "radius": 1.65, "label": "[E] 开关客厅落地灯"},
		{"id": "sofa", "pos": Vector3(-4.10, 0.5, 0.88), "radius": 2.15, "label": "[E] 和 TA 坐沙发看电视"},
		{"id": "keepsake_shelf", "pos": Vector3(-7.35, 1.0, -0.85), "radius": 1.65, "label": "[E] 欣赏旅途信物展示架"},
		{"id": "master_bed", "pos": Vector3(-6.40, 0.6, -5.05), "radius": 2.65, "label": "[E] 和 TA 躺上主卧大床睡觉"},
		{"id": "single_bed", "pos": Vector3(8.15, 0.6, -5.45), "radius": 2.25, "label": "[E] 躺上次卧小床小憩"},
		{"id": "bedroom_lamp", "pos": Vector3(-4.25, 0.8, -6.15), "radius": 1.55, "label": "[E] 开关主卧暖光床头灯"},
		{"id": "study_desk", "pos": Vector3(4.85, 0.8, -5.55), "radius": 1.65, "label": "[E] 看看次卧迷你电脑与机械键盘"},
		{"id": "soup_pot", "pos": Vector3(-8.45, 0.9, 4.24), "radius": 1.65, "label": "[E] 掀开厨房汤锅盖闻香味"},
		{"id": "balcony_chairs", "pos": Vector3(5.0, 0.6, 5.15), "radius": 2.20, "label": "[E] 和 TA 坐阳台藤椅吹晚风"},
		{"id": "shower", "pos": Vector3(1.65, 0.6, -5.75), "radius": 2.15, "label": "[E] 开关主卫雨淋花洒"},
		{"id": "fridge", "pos": Vector3(-1.48, 0.8, 4.95), "radius": 1.75, "label": "[E] 打开薄荷冰箱拿咸奶绿"},
		{"id": "vinyl", "pos": Vector3(-8.45, 0.7, -0.58), "radius": 1.65, "label": "[E] 播放/切换黑胶唱片"},
		{"id": "dining_table", "pos": Vector3(-4.85, 0.6, 5.45), "radius": 2.35, "label": "[E] 和 TA 坐餐桌共享甜品"},
	]


# ==============================================================================
# 6. ANTI-SLOP FLOATING HUD (ZERO ROUNDED CARDS!)
# ==============================================================================
func _build_hud() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(root)

	# Top-edge soft directional scrim (full width so there is zero rectangular box cutoff!)
	var top_vig := GameUI.build_edge_vignette(Vector2(0.0, 0.0), Vector2(0.0, 1.0), Color(0.02, 0.04, 0.07, 0.72), Vector2(640, 104))
	top_vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	top_vig.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_vig.offset_left = 0
	top_vig.offset_right = 0
	top_vig.offset_top = 0
	top_vig.offset_bottom = 104
	root.add_child(top_vig)

	var hud_wrap := Control.new()
	hud_wrap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud_wrap.offset_left = 24
	hud_wrap.offset_top = 18
	hud_wrap.offset_right = 640
	hud_wrap.offset_bottom = 72
	hud_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud_wrap)

	var pip := Polygon2D.new()
	pip.polygon = PackedVector2Array([Vector2(0, -5), Vector2(5, 0), Vector2(0, 5), Vector2(-5, 0)])
	pip.color = Color(1.0, 0.84, 0.48)
	pip.position = Vector2(5, 14)
	hud_wrap.add_child(pip)

	room_label = Label.new()
	room_label.position = Vector2(16, 0)
	GameUI.style_floating_label(room_label, 18, Color(1.0, 0.96, 0.88), 5)
	hud_wrap.add_child(room_label)

	var rule := ColorRect.new()
	rule.color = Color(0.98, 0.84, 0.50, 0.60)
	rule.position = Vector2(0, 32)
	rule.size = Vector2(400, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_wrap.add_child(rule)

	var hint_lbl := Label.new()
	hint_lbl.text = "WASD 移动  ·  Shift 疾跑  ·  E/左键 互动  ·  V 第一人称  ·  J 丢红球  ·  滚轮缩放"
	hint_lbl.position = Vector2(2, 40)
	GameUI.style_floating_label(hint_lbl, 12, Color(0.92, 0.96, 0.94, 0.98), 5)
	hud_wrap.add_child(hint_lbl)
	hint_label = hint_lbl

	# Top-right chamfered action blades!
	var right_row := HBoxContainer.new()
	right_row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right_row.offset_right = -18
	right_row.offset_top = 16
	right_row.add_theme_constant_override("separation", 6)
	root.add_child(right_row)

	var ball_btn := GameUI.make_blade_button("丢红球 [J]", false, Vector2(96, 34), 12)
	ball_btn.pressed.connect(throw_fetch_ball)
	right_row.add_child(ball_btn)

	var call_btn := GameUI.make_blade_button("叫小腊肠", false, Vector2(86, 34), 12)
	call_btn.pressed.connect(func():
		if dog:
			dog.summon_to(p_pos)
			_show_toast("“小腊肠，过来~” 小短腿哒哒哒朝你跑来啦！", 2.4)
	)
	right_row.add_child(call_btn)

	mood_btn = GameUI.make_blade_button("暮光 [L]", false, Vector2(90, 34), 12)
	mood_btn.pressed.connect(_cycle_lighting_mood)
	right_row.add_child(mood_btn)

	fp_btn = GameUI.make_blade_button("第一人称 [V]", false, Vector2(106, 34), 12)
	fp_btn.pressed.connect(func(): set_first_person(not is_first_person))
	right_row.add_child(fp_btn)

	var back_btn := GameUI.make_blade_button("回主菜单", true, Vector2(92, 34), 12)
	back_btn.pressed.connect(func():
		if DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		SoundFX.play("door_open", -8.0)
		back_to_select.emit()
	)
	right_row.add_child(back_btn)

	# High-contrast circular center reticle (visible only in First-Person View!)
	fp_crosshair = Control.new()
	fp_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	fp_crosshair.offset_left = -8
	fp_crosshair.offset_right = 8
	fp_crosshair.offset_top = -8
	fp_crosshair.offset_bottom = 8
	fp_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fp_crosshair.visible = false
	root.add_child(fp_crosshair)
	var ch_dot := Panel.new()
	ch_dot.position = Vector2(3, 3)
	ch_dot.size = Vector2(10, 10)
	ch_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ch_sb := StyleBoxFlat.new()
	ch_sb.bg_color = Color(1.0, 0.96, 0.84, 0.98)
	ch_sb.border_color = Color(0.04, 0.03, 0.03, 0.94)
	ch_sb.set_border_width_all(2)
	ch_sb.set_corner_radius_all(5)
	ch_dot.add_theme_stylebox_override("panel", ch_sb)
	fp_crosshair.add_child(ch_dot)

	# Floating centered interaction prompt (borderless high-contrast typography!)
	interact_prompt = Label.new()
	interact_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	interact_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	interact_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	interact_prompt.offset_left = -260
	interact_prompt.offset_right = 260
	interact_prompt.offset_top = -142
	interact_prompt.offset_bottom = -104
	interact_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameUI.style_floating_label(interact_prompt, 19, Color(1.0, 0.94, 0.56), 6)
	interact_prompt.visible = false
	root.add_child(interact_prompt)

	# Bottom subtitle toast veil
	var toast_holder := Control.new()
	toast_holder.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_holder.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_holder.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_holder.offset_left = -420
	toast_holder.offset_right = 420
	toast_holder.offset_top = -98
	toast_holder.offset_bottom = -14
	toast_holder.custom_minimum_size = Vector2(840, 84)
	toast_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_holder)

	var bot_vig := GameUI.build_edge_vignette(Vector2(0.5, 1.0), Vector2(0.5, 0.0), Color(0.02, 0.05, 0.07, 0.80), Vector2(840, 84))
	bot_vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	toast_holder.add_child(bot_vig)

	toast_label = Label.new()
	toast_label.position = Vector2(40, 18)
	toast_label.size = Vector2(760, 56)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	GameUI.style_floating_label(toast_label, 17, Color(1.0, 0.97, 0.90), 5)
	toast_holder.add_child(toast_label)
	toast_panel = toast_holder
	toast_panel.visible = false


func _show_toast(msg: String, dur: float = 3.2) -> void:
	if dog_closeup:
		return
	if toast_label == null or toast_panel == null:
		return
	toast_label.text = msg
	toast_timer = dur
	GameUI.animate_toast_in(toast_panel)


func get_room_name_at(pos: Vector3) -> String:
	if pos.z < -1.8:
		if pos.x < -2.6:
			return "主卧"
		elif pos.x < 2.6:
			return "卫生间（坐便）"
		else:
			return "次卧 · 书房"
	elif pos.z < 3.2:
		if pos.x >= 5.4:
			return "卫生间（蹲便）"
		else:
			return "客厅"
	else:
		if pos.x < -0.6:
			return "厨房"
		else:
			return "观景阳台"


# ==============================================================================
# 7. MAIN UPDATE LOOP: COLLISION, PARTNER AI, DACHSHUND, FETCH BALL & INTERACTIONS
# ==============================================================================
func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	clock += dt

	if toast_timer > 0.0:
		toast_timer -= dt
		if toast_timer <= 0.0 and toast_panel:
			toast_timer = 0.0
			GameUI.animate_toast_out(toast_panel)

	_step_player(dt)
	_step_partner_ai(dt)
	if dog:
		if dog_closeup:
			if dog.ai_state == "patrol":
				dog.ai_state = "follow"
			if dog.ai_state == "follow":
				dog.state_timer = maxf(1.0, dog.state_timer)
		dog.update_dog(dt, p_pos, ta_pos)
		var floor_height := _get_floor_y_at(dog.position)
		if Vector2(dog.position.x,dog.position.z).distance_to(Vector2(7.95,4.65)) < .55:
			floor_height = .15
		dog.position.y = lerpf(dog.position.y,floor_height+.003,minf(1.,dt*19.))
	_step_fetch_ball(dt)
	_animate_home_details(dt)
	_update_nearest_interactable()
	_update_room_hud()
	_update_camera(dt)


func _resolve_walk_pos(old_pos: Vector3, new_pos: Vector3, radius: float) -> Vector3:
	var out := Vector3(clampf(new_pos.x, HOME_MIN_X, HOME_MAX_X), new_pos.y, clampf(new_pos.z, HOME_MIN_Z, HOME_MAX_Z))
	# Resolve X axis then Z axis cleanly against all walls & solid furniture AABBs!
	var test_x := Vector2(out.x, old_pos.z)
	if _hits_any_aabb(test_x, radius):
		out.x = old_pos.x
	var test_z := Vector2(out.x, out.z)
	if _hits_any_aabb(test_z, radius):
		out.z = old_pos.z
	return out


func _hits_any_aabb(p: Vector2, r: float) -> bool:
	for box_r in wall_aabbs:
		if p.x + r > box_r.position.x and p.x - r < box_r.end.x and p.y + r > box_r.position.y and p.y - r < box_r.end.y:
			return true
	for box_r in solid_aabbs:
		if p.x + r > box_r.position.x and p.x - r < box_r.end.x and p.y + r > box_r.position.y and p.y - r < box_r.end.y:
			return true
	return false


func _step_player(dt: float) -> void:
	var mv := Vector2.ZERO
	if Input.is_action_pressed("move_left"):
		mv.x -= 1.0
	if Input.is_action_pressed("move_right"):
		mv.x += 1.0
	if Input.is_action_pressed("move_up"):
		mv.y -= 1.0
	if Input.is_action_pressed("move_down"):
		mv.y += 1.0

	if dog_closeup and (mv.length_squared() > 0.0 or Input.is_action_just_pressed("jump")):
		_set_dog_closeup(false)
	if p_sitting_spot != "":
		if mv.length_squared() > 0.05 or Input.is_action_just_pressed("jump"):
			_stand_up_from_seat()
		else:
			if player_model:
				player_model.update_anim(false, false, dt)
			return

	# Align WASD smoothly with either First-Person look yaw or Oblique camera orbit yaw!
	var ctrl_yaw := fp_yaw if is_first_person else cam_yaw
	if mv.length_squared() > 0.01:
		mv = mv.normalized().rotated(-ctrl_yaw)
		var move_speed := 5.2 * (PlayerController.RUN_FACTOR if PlayerController.sprint_held() else 1.0)
		p_vel.x = move_toward(p_vel.x, mv.x * move_speed, 34.0 * dt)
		p_vel.z = move_toward(p_vel.z, mv.y * move_speed, 34.0 * dt)
		if is_first_person:
			p_yaw = fp_yaw + PI
		else:
			p_yaw = lerp_angle(p_yaw, atan2(mv.x, mv.y), minf(1.0, dt * 14.0))
	else:
		p_vel.x = move_toward(p_vel.x, 0.0, 30.0 * dt)
		p_vel.z = move_toward(p_vel.z, 0.0, 30.0 * dt)

	if p_grounded and Input.is_action_just_pressed("jump"):
		p_vel.y = 6.2
		p_grounded = false
		SoundFX.play("jump", -11.5)

	if not p_grounded:
		p_vel.y -= 22.0 * dt

	var cand := p_pos + Vector3(p_vel.x, 0.0, p_vel.z) * dt
	cand = _resolve_walk_pos(p_pos, cand, 0.26)
	var floor_y := _get_floor_y_at(cand)
	cand.y = p_pos.y + p_vel.y * dt
	if p_grounded and floor_y >= p_pos.y - 0.05:
		cand.y = lerpf(p_pos.y, floor_y, minf(1.0, dt * 18.0))
		p_vel.y = 0.0
		p_grounded = true
	elif cand.y <= floor_y:
		cand.y = floor_y
		p_vel.y = 0.0
		p_grounded = true
	p_pos = cand

	var walking := p_grounded and Vector2(p_vel.x, p_vel.z).length() > 0.35
	if walking:
		fp_bob_t += dt * 11.2
		p_step_cd -= dt
		if p_step_cd <= 0.0:
			p_step_cd = .18 if PlayerController.sprint_held() else .28
			SoundFX.play("step", -19.0)
	else:
		fp_bob_t = 0.0

	if player_model:
		player_model.position = p_pos
		player_model.rotation.y = p_yaw
		player_model.update_anim(walking, not p_grounded, dt * (1.38 if walking and PlayerController.sprint_held() else 1.0))


func _step_partner_ai(dt: float) -> void:
	if partner_model == null:
		return
	if ta_state == "sit_with_player":
		partner_model.update_anim(false, false, dt)
		return

	ta_timer -= dt
	var walking := false
	if ta_state == "walk":
		var diff := ta_target - ta_pos
		diff.y = 0.0
		if diff.length() < 0.45 or ta_timer <= 0.0:
			ta_state = "idle"
			ta_timer = randf_range(3.5, 6.8)
		else:
			var dir := diff.normalized()
			var cand := _resolve_walk_pos(ta_pos, ta_pos + dir * 2.15 * dt, 0.36)
			if cand.distance_to(ta_pos) < 0.002:
				ta_state = "idle"
				ta_timer = 1.8
			else:
				ta_pos = cand
				ta_yaw = lerp_angle(ta_yaw, atan2(dir.x, dir.z), minf(1.0, dt * 8.0))
				walking = true
	else:
		# Gently wave toward player if player walks close!
		var to_p := p_pos - ta_pos
		to_p.y = 0.0
		if to_p.length() < 2.8:
			ta_yaw = lerp_angle(ta_yaw, atan2(to_p.x, to_p.z), minf(1.0, dt * 6.0))
			partner_model.set_waving(1)
		else:
			partner_model.set_waving(0)
		if ta_timer <= 0.0 and not ta_spots.is_empty():
			var next_s: Dictionary = ta_spots[randi() % ta_spots.size()]
			ta_target = next_s["pos"]
			ta_state = "walk"
			ta_timer = 9.5
			partner_model.set_waving(0)

	partner_model.position = ta_pos
	partner_model.rotation.y = ta_yaw
	partner_model.update_anim(walking, false, dt)


func throw_fetch_ball() -> void:
	if dog_closeup:
		_set_dog_closeup(false)
	if red_ball == null or dog == null:
		return
	if p_sitting_spot != "":
		_stand_up_from_seat()
	# Aim playfully toward the spacious open center of Living Room / Balcony!
	var throw_dir := Vector3(sin(p_yaw), 0.0, cos(p_yaw))
	var living_center := Vector3(-0.6, 0.0, 0.9) - p_pos
	living_center.y = 0.0
	if living_center.length() > 1.8:
		throw_dir = throw_dir.lerp(living_center.normalized(), 0.55).normalized()
	ball_pos = p_pos + Vector3(0.0, 0.95, 0.0) + throw_dir * 0.45
	ball_vel = throw_dir * 6.8 + Vector3(0.0, 4.4, 0.0)
	red_ball.position = ball_pos
	red_ball.visible = true
	ball_active = true
	SoundFX.play("ball_bounce", -7.5)
	dog.command_fetch_ball(red_ball)
	_show_toast("丢出弹跳小红球！小腊肠撒开小短腿飞奔去捡球啦！", 2.4)


func _step_fetch_ball(dt: float) -> void:
	if not ball_active or red_ball == null or not red_ball.visible:
		return
	ball_vel.y -= 16.5 * dt
	var next_p := ball_pos + ball_vel * dt
	var res := _resolve_walk_pos(ball_pos, Vector3(next_p.x, 0.0, next_p.z), 0.16)
	if absf(res.x - next_p.x) > 0.005:
		ball_vel.x = -ball_vel.x * 0.65
	if absf(res.z - next_p.z) > 0.005:
		ball_vel.z = -ball_vel.z * 0.65
	ball_pos.x = res.x
	ball_pos.z = res.z
	ball_pos.y = next_p.y
	if ball_pos.y <= 0.14:
		ball_pos.y = 0.14
		if absf(ball_vel.y) > 1.1:
			ball_vel.y = -ball_vel.y * 0.58
			SoundFX.play("ball_bounce", -13.0)
		else:
			ball_vel.y = 0.0
		ball_vel.x *= (1.0 - 2.6 * dt)
		ball_vel.z *= (1.0 - 2.6 * dt)
		if Vector2(ball_vel.x, ball_vel.z).length() < 0.08 and ball_vel.y == 0.0:
			ball_active = false
	red_ball.position = ball_pos


func _get_floor_y_at(pos: Vector3) -> float:
	var xz := Vector2(pos.x,pos.z)
	if xz.distance_to(Vector2(-.28,.83)) < 1.82:
		return .019
	if Rect2(-9.55,-.7,5.6,3.1).has_point(xz) or Rect2(-8.7,-6.85,4.6,3.6).has_point(xz):
		return .029
	# Walk seamlessly up onto Bath 1 Shower Tray (0.10m) and Bath 2 Squat Toilet Ceramic Deck (0.20m)!
	if pos.x >= 0.96 and pos.x <= 2.52 and pos.z >= -7.30 and pos.z <= -4.98:
		return 0.10
	if pos.x >= 8.34 and pos.x <= 9.88 and pos.z >= -1.12 and pos.z <= 0.42:
		return 0.20
	return 0.0


func _update_nearest_interactable() -> void:
	if dog_closeup:
		if dog.position.distance_to(p_pos) > 2.6 or not p_sitting_spot.is_empty():
			_set_dog_closeup(false)
		else:
			active_interactable = {"id": "pet_dog", "label": "[E] 摸摸小腊肠    [F] 返回"}
			interact_prompt.text = active_interactable["label"]
			interact_prompt.visible = true
			return
	if p_sitting_spot != "":
		if p_sitting_spot == "sofa":
			var msg := "点击片名或按 1–5 选片    [WASD / 空格] 起身"
			if tv_player.is_playing():
				msg = "《%s》   [E] 重新选片   [WASD / 空格] 起身" % TV_CLIPS[tv_channel]
			active_interactable = {"id": "tv", "label": msg}
		elif p_sitting_spot == "sit_toilet":
			active_interactable = {"id": "sit_toilet_flush", "label": "[E] 冲水（WASD / 空格 起身）"}
		elif p_sitting_spot == "squat_toilet":
			active_interactable = {"id": "squat_toilet_flush", "label": "[E] 冲水（WASD / 空格 站起）"}
		elif p_sitting_spot == "master_bed" or p_sitting_spot == "single_bed":
			active_interactable = {"id": "stand_up", "label": "安心酣睡中 Zzz...（按 E / WASD / 空格 下床）"}
		else:
			active_interactable = {"id": "stand_up", "label": "惬意坐着休息 ♥（按 E / WASD / 空格 起身）"}
		if interact_prompt:
			interact_prompt.text = str(active_interactable["label"])
			interact_prompt.visible = true
		return

	var best: Dictionary = {}
	var best_d := 999.0

	# Check Dachshund & Partner TA first (highest emotional priority!)
	if dog:
		var dd := p_pos.distance_to(dog.position)
		if dd < 1.75 and dd < best_d:
			best_d = dd
			best = {"id": "pet_dog", "label": "[E] 摸摸小腊肠   [F] 看近景   [J] 丢球"}
	if partner_model and p_sitting_spot == "":
		var dt_p := p_pos.distance_to(ta_pos)
		if dt_p < 1.85 and dt_p < best_d:
			best_d = dt_p
			best = {"id": "cuddle_ta", "label": "[E] 和 TA 招手贴贴"}

	for it in interactables:
		var d := Vector2(p_pos.x, p_pos.z).distance_to(Vector2(it["pos"].x, it["pos"].z))
		if d < float(it["radius"]) and d < best_d:
			best_d = d
			best = it

	active_interactable = best
	if interact_prompt:
		if p_sitting_spot != "":
			interact_prompt.text = "按 WASD 或 Space 起身继续逛逛"
			interact_prompt.visible = true
		elif not best.is_empty():
			interact_prompt.text = str(best["label"])
			interact_prompt.visible = true
		else:
			interact_prompt.visible = false


func _handle_mouse_click_interact(mouse_pos: Vector2) -> void:
	if cam == null or is_settings_open:
		return
	var ray_o := cam.project_ray_origin(mouse_pos)
	var ray_d := cam.project_ray_normal(mouse_pos)
	if absf(ray_d.y) < 0.001:
		return
	# Intersect ray with floor/waist plane y = 0.55
	var t_hit := (0.55 - ray_o.y) / ray_d.y
	if t_hit <= 0.0:
		return
	var hit := ray_o + ray_d * t_hit

	if dog and hit.distance_to(dog.position + Vector3(0, 0.3, 0)) < 1.25:
		_execute_interaction("pet_dog")
		return
	if partner_model and hit.distance_to(ta_pos + Vector3(0, 0.7, 0)) < 1.25:
		_execute_interaction("cuddle_ta")
		return
	for it in interactables:
		if hit.distance_to(it["pos"]) < maxf(1.35, float(it["radius"]) * 0.92):
			var iid := str(it["id"])
			if p_sitting_spot == iid:
				if iid == "sit_toilet":
					_execute_interaction("sit_toilet_flush")
				elif iid == "squat_toilet":
					_execute_interaction("squat_toilet_flush")
				else:
					_stand_up_from_seat()
			else:
				_execute_interaction(iid)
			return


func _trigger_nearby_interaction() -> void:
	if active_interactable.is_empty():
		return
	_execute_interaction(str(active_interactable["id"]))


func _execute_interaction(id: String) -> void:
	match id:
		"pet_dog":
			if dog:
				dog.trigger_pet()
				var trk := dog.get_last_pet_trick()
				if trk == 1:
					_show_toast("小腊肠坐起身前爪拜拜作揖！软耳朵一抖一抖超撒娇~ 汪♥", 2.8)
				elif trk == 2:
					_show_toast("小腊肠开心地在柔软地毯上来了个 360° 翻滚！铃铛叮当响~ ♥", 2.8)
				else:
					_show_toast("摸了摸小腊肠柔顺的大长耳朵！它开心地原地蹦跶摇尾巴~ 汪呜♥", 2.8)
		"cuddle_ta":
			SoundFX.play("cozy_hug", -5.5)
			if partner_model:
				partner_model.celebrate_time = 2.4
			if player_model:
				player_model.celebrate_time = 1.6
			_spawn_ambient_hearts((p_pos + ta_pos) * 0.5 + Vector3(0, 1.5, 0), 6)
			_show_toast("和 TA 贴贴转圈圈~ 有你在的每个房间都亮晶晶暖乎乎的！♥", 3.0)
		"sit_toilet":
			_sit_together_at("sit_toilet")
		"sit_toilet_flush":
			SoundFX.play("toilet_flush", -6.0)
			sit_lid_wobble = 1.0
			GameJuice.spawn_splash(self, Vector3(-1.62, 0.52, -6.38), Color(0.56, 0.88, 1.0), 10, 0.55, false)
			_show_toast("哗啦啦——冲水干净啦！", 2.0)
		"squat_toilet":
			_sit_together_at("squat_toilet")
		"squat_toilet_flush":
			SoundFX.play("toilet_flush", -6.0)
			GameJuice.spawn_splash(self, Vector3(8.98, 0.26, -0.35), Color(0.56, 0.88, 1.0), 10, 0.55, false)
			_show_toast("脚踏冲水成功——清清爽爽！", 2.0)
		"stand_up":
			_stand_up_from_seat()
		"tv":
			if tv_closeup:
				_show_tv_picker()
			else:
				_sit_together_at("sofa")
		"living_lamp":
			SoundFX.play("switch_click", -7.0)
			living_lamp_on = not living_lamp_on
			var ll: OmniLight3D = furniture_refs.get("living_lamp_light", null)
			var lm: StandardMaterial3D = furniture_refs.get("living_lamp_mat", null)
			if ll:
				ll.light_energy = 0.47 if living_lamp_on else 0.0
			if lm:
				lm.emission_energy_multiplier = 0.45 if living_lamp_on else 0.0
			_show_toast("客厅暖光落地灯已%s" % ("点亮，暖意融融~" if living_lamp_on else "关闭"), 2.0)
		"bedroom_lamp":
			SoundFX.play("switch_click", -7.0)
			bedroom_lamps_on = not bedroom_lamps_on
			for bl in furniture_refs.get("bedroom_lamp_lights", []):
				bl.light_energy = 0.33 if bedroom_lamps_on else 0.0
			for bm in furniture_refs.get("bedroom_lamp_mats", []):
				bm.emission_energy_multiplier = 0.45 if bedroom_lamps_on else 0.0
			_show_toast("主卧床头小夜灯已%s" % ("打开，准备看睡前书啦~" if bedroom_lamps_on else "熄灯，晚安好梦~"), 2.2)
		"sofa":
			_sit_together_at("sofa")
		"balcony_chairs":
			_sit_together_at("balcony")
		"soup_pot":
			SoundFX.play("pot_simmer", -6.5)
			pot_lid_lift = 1.0
			_show_toast("掀开锅盖香气扑鼻！今晚熬了热腾腾的奶白菌菇老鸭汤~", 2.8)
		"keepsake_shelf":
			SoundFX.play("keepsake", -8.0)
			_spawn_ambient_hearts(Vector3(-7.35, 1.85, -1.2), 5)
			_show_toast("旅途纪念架上摆满了 8 关回忆：微光蘑菇、咸奶绿、像素拼豆、鹿茸菇帽与次元爱心键帽！", 3.6)
		"master_bed":
			_sit_together_at("master_bed")
		"single_bed":
			_sit_together_at("single_bed")
		"study_desk":
			SoundFX.play("key_thock_down", -7.5)
			study_screen_alt = not study_screen_alt
			var smat: StandardMaterial3D = furniture_refs.get("study_screen_mat", null)
			if smat:
				smat.albedo_color = Color(0.98, 0.52, 0.76) if study_screen_alt else Color(0.38, 0.76, 0.96)
				smat.emission = smat.albedo_color
				smat.emission_energy_multiplier = 1.25 if study_screen_alt else 0.85
			_show_toast("迷你显示器切到了第 8 关%s画面~ 键盘还闪着粉色微光！" % ("粉色重逢" if study_screen_alt else "复古草原"), 3.0)
		"shower":
			shower_on = not shower_on
			var sp: Node3D = furniture_refs.get("shower_spray", null)
			if sp:
				sp.visible = shower_on
			if shower_on:
				SoundFX.play("shower_rush", -6.5)
				GameJuice.spawn_splash(self, Vector3(1.90, 0.35, -6.15), Color(0.68, 0.94, 1.0), 12, 0.55, false)
				_show_toast("哗啦啦——雨淋花洒洒下暖乎乎的热水雾，冲走一整天的疲惫~", 2.8)
			else:
				SoundFX.play("switch_click", -7.5)
				_show_toast("关好雨淋花洒，浴垫软软地吸干脚底水珠~", 2.2)
		"fridge":
			SoundFX.play("fridge_open", -6.0)
			player_has_iced_tea = not player_has_iced_tea
			if player_model:
				player_model.set_holding_milktea(player_has_iced_tea)
			GameJuice.spawn_splash(self, Vector3(-1.48, 1.35, 4.48), Color(0.76, 0.96, 0.88), 8, 0.45, false)
			if player_has_iced_tea:
				_show_toast("从薄荷小冰箱拿出一杯冰凉凉的「藏青盐咸奶绿」+ 满杯椰果！♥", 3.0)
			else:
				_show_toast("把喝完的空杯收好放回厨房操作台啦~", 2.2)
		"vinyl":
			SoundFX.play("vinyl_spin", -6.5)
			var themes := ["our_home", "cozy_craft", "forest"]
			var names := ["《温馨居家夜曲》", "《手作微光甜品圆舞曲》", "《森林萤火晚风》"]
			if not vinyl_playing:
				vinyl_playing = true
				vinyl_track_idx = 0
			elif vinyl_track_idx < themes.size() - 1:
				vinyl_track_idx += 1
			else:
				vinyl_playing = false
				SoundFX.play_bgm_theme("our_home")
			var arm: Node3D = furniture_refs.get("vinyl_arm", null)
			if arm:
				arm.rotation_degrees.y = -24.0 if vinyl_playing else 0.0
			var vled: StandardMaterial3D = furniture_refs.get("vinyl_led_mat", null)
			if vled:
				vled.emission_energy_multiplier = 2.4 if vinyl_playing else 0.85
			if vinyl_playing:
				SoundFX.play_bgm_theme(themes[vinyl_track_idx])
				_spawn_ambient_hearts(Vector3(-9.15, 0.95, -0.58), 4)
				_show_toast("黑胶唱针轻轻落下~ 正在播放：%s" % names[vinyl_track_idx], 2.8)
			else:
				_show_toast("收起黑胶唱针，客厅回归宁静温馨的背景乐~", 2.2)
		"dining_table":
			_sit_together_at("dining")


func _setup_tv() -> void:
	tv_player = VideoStreamPlayer.new()
	# Keep decoding active while only the 3D screen displays the texture.
	tv_player.expand = true
	tv_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv_player.volume_db = -4.0
	add_child(tv_player)
	tv_player.finished.connect(_show_tv_picker, CONNECT_DEFERRED)


func _show_tv_picker() -> void:
	if not tv_closeup:
		return
	_stop_tv()
	if not tv_picker:
		tv_picker = VBoxContainer.new()
		interact_prompt.get_parent().add_child(tv_picker)
		tv_picker.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		tv_picker.grow_horizontal = Control.GROW_DIRECTION_BOTH
		tv_picker.grow_vertical = Control.GROW_DIRECTION_BOTH
		tv_picker.add_theme_constant_override("separation", 8)
		var title := Label.new()
		title.text = "今晚一起看哪一段？"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		GameUI.style_floating_label(title, 23, Color("ffe7ae"), 3)
		tv_picker.add_child(title)
		for i in TV_CLIPS.size():
			var btn := GameUI.make_blade_button("  %d    ·    %s  " % [i + 1, TV_CLIPS[i]], false, Vector2(302, 44), 19)
			btn.focus_mode = Control.FOCUS_NONE
			btn.pressed.connect(_play_tv_clip.bind(i))
			tv_picker.add_child(btn)
	tv_picker.show()
	var screen: StandardMaterial3D = furniture_refs["tv_screen_mat"]
	screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen.albedo_color = Color("10212b")
	furniture_refs["tv_light"].visible = true
	_update_nearest_interactable()


func _play_tv_clip(index: int) -> void:
	if not tv_closeup or is_settings_open or index < 0 or index >= TV_CLIPS.size():
		return
	tv_player.stop()
	tv_channel = index
	tv_player.stream = load("res://assets/tv/%s.ogv" % TV_CLIPS[tv_channel])
	if tv_player.stream == null:
		_show_tv_picker()
		_show_toast("暂时无法播放《%s》" % TV_CLIPS[tv_channel], 2.0)
		return
	tv_picker.hide()
	tv_player.play()
	_update_nearest_interactable()
	var screen: StandardMaterial3D = furniture_refs["tv_screen_mat"]
	screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen.albedo_color = Color.WHITE
	screen.albedo_texture = tv_player.get_video_texture()
	furniture_refs["tv_light"].visible = true


func _stop_tv() -> void:
	if tv_picker:
		tv_picker.hide()
	tv_player.stop()
	tv_player.stream = null
	var screen: StandardMaterial3D = furniture_refs["tv_screen_mat"]
	screen.albedo_texture = null
	screen.albedo_color = Color("14191e")
	screen.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	furniture_refs["tv_light"].visible = false


func _set_tv_closeup(enabled: bool) -> void:
	tv_closeup = enabled
	_set_closeup_hud(enabled)


func _set_closeup_hud(enabled: bool) -> void:
	is_orbit_dragging = false
	_sync_home_pointer()
	hint_label.visible = not enabled
	interact_prompt.offset_top = -68 if enabled else -142
	interact_prompt.offset_bottom = -30 if enabled else -104


func _sit_together_at(spot: String) -> void:
	if dog_closeup:
		_set_dog_closeup(false)
	if p_sitting_spot == "sofa" and spot != "sofa":
		_stand_up_from_seat()
	p_sitting_spot = spot
	p_vel = Vector3.ZERO
	if spot == "sofa":
		SoundFX.play("cozy_hug", -6.5)
		ta_state = "sit_with_player"
		p_pos = Vector3(-4.62, 0.53, 0.42)
		p_yaw = -PI * 0.5
		ta_pos = Vector3(-4.62, 0.53, 1.28)
		ta_yaw = -PI * 0.5
		if player_model:
			player_model.set_sitting(true)
			player_model.position = p_pos
			player_model.rotation.y = p_yaw
		if partner_model:
			partner_model.set_sitting(true)
			partner_model.position = ta_pos
			partner_model.rotation.y = ta_yaw
		_spawn_ambient_hearts((p_pos + ta_pos) * 0.5 + Vector3(0, 1.2, 0), 6)
		_set_tv_closeup(true)
		_show_tv_picker()
		_update_nearest_interactable()
		toast_timer = 0.01
	elif spot == "dining":
		SoundFX.play("cozy_hug", -6.5)
		ta_state = "sit_with_player"
		p_pos = Vector3(-6.13, 0.50, 5.75)
		p_yaw = PI * 0.5
		ta_pos = Vector3(-3.57, 0.50, 5.75)
		ta_yaw = -PI * 0.5
		if player_model:
			player_model.set_sitting(true)
			player_model.position = p_pos
			player_model.rotation.y = p_yaw
		if partner_model:
			partner_model.set_sitting(true)
			partner_model.position = ta_pos
			partner_model.rotation.y = ta_yaw
		_spawn_ambient_hearts((p_pos + ta_pos) * 0.5 + Vector3(0, 1.2, 0), 6)
		_show_toast("和 TA 面对面坐在暖木餐桌旁分享鲜果与奶白老鸭汤~ ♥（按 WASD/空格 起身）", 3.6)
	elif spot == "sit_toilet":
		SoundFX.play("switch_click", -8.0)
		p_pos = Vector3(-1.62, 0.50, -6.34)
		p_yaw = 0.0
		if player_model:
			player_model.set_sitting(true)
			player_model.position = p_pos
			player_model.rotation.y = p_yaw
		_show_toast("稳稳坐在坐便器上刷手机啦~ （按 E 冲水，按 WASD/空格 起身）", 3.4)
	elif spot == "squat_toilet":
		SoundFX.play("switch_click", -8.0)
		p_pos = Vector3(9.38, 0.45, -0.35)
		p_yaw = -PI * 0.5
		if player_model:
			player_model.set_squatting(true)
			player_model.position = p_pos
			player_model.rotation.y = p_yaw
		_show_toast("踏上防滑脚踏稳稳蹲好！经典蹲便就是畅快~ （按 E 冲水，按 WASD/空格 站起）", 3.4)
	elif spot == "master_bed":
		SoundFX.play("cozy_hug", -6.5)
		ta_state = "sit_with_player"
		p_pos = Vector3(-7.13, 0.66, -5.27)
		p_yaw = 0.0
		ta_pos = Vector3(-5.67, 0.66, -5.27)
		ta_yaw = 0.0
		if player_model:
			player_model.set_lying(true)
			player_model.position = p_pos
			player_model.rotation.y = p_yaw
		if partner_model:
			partner_model.set_lying(true)
			partner_model.position = ta_pos
			partner_model.rotation.y = ta_yaw
		_spawn_ambient_hearts(Vector3(-6.40, 1.35, -5.85), 6)
		_show_toast("和 TA 一起躺进主卧软绵绵大棉被里睡觉 Zzz~ ♥（按 WASD/空格 下床）", 3.8)
	elif spot == "single_bed":
		SoundFX.play("cozy_hug", -7.5)
		p_pos = Vector3(8.15, 0.63, -5.45)
		p_yaw = 0.0
		if player_model:
			player_model.set_lying(true)
			player_model.position = p_pos
			player_model.rotation.y = p_yaw
		_spawn_ambient_hearts(Vector3(8.15, 1.35, -5.95), 4)
		_show_toast("在次卧暖木小床上舒服地平躺小憩 Zzz~ （按 WASD/空格 下床）", 3.6)
	else:
		SoundFX.play("cozy_hug", -6.5)
		ta_state = "sit_with_player"
		p_pos = Vector3(3.85, 0.48, 5.65)
		p_yaw = 0.45
		ta_pos = Vector3(6.15, 0.48, 5.65)
		ta_yaw = -0.45
		if player_model:
			player_model.set_sitting(true)
			player_model.position = p_pos
			player_model.rotation.y = p_yaw
		if partner_model:
			partner_model.set_sitting(true)
			partner_model.position = ta_pos
			partner_model.rotation.y = ta_yaw
		_spawn_ambient_hearts((p_pos + ta_pos) * 0.5 + Vector3(0, 1.2, 0), 6)
		_show_toast("和 TA 坐在观景阳台藤椅上吹着微光森林的晚风~ ♥（按 WASD/空格 起身）", 3.6)
	if is_first_person:
		fp_yaw = wrapf(p_yaw - PI, -PI, PI)
		fp_pitch_deg = 10.0 if (spot == "master_bed" or spot == "single_bed") else -5.0


func _stand_up_from_seat() -> void:
	if p_sitting_spot == "sofa":
		_set_tv_closeup(false)
		_stop_tv()
		p_pos = Vector3(-3.45, 0.0, 0.45)
		ta_pos = Vector3(-3.45, 0.0, 1.25)
	elif p_sitting_spot == "dining":
		p_pos = Vector3(-6.15, 0.0, 4.75)
		ta_pos = Vector3(-3.55, 0.0, 4.75)
	elif p_sitting_spot == "balcony":
		p_pos = Vector3(4.15, 0.0, 4.55)
		ta_pos = Vector3(5.85, 0.0, 4.55)
	elif p_sitting_spot == "sit_toilet":
		SoundFX.play("toilet_flush", -7.5)
		sit_lid_wobble = 1.0
		GameJuice.spawn_splash(self, Vector3(-1.62, 0.52, -6.38), Color(0.56, 0.88, 1.0), 8, 0.45, false)
		p_pos = Vector3(-1.62, 0.0, -5.45)
	elif p_sitting_spot == "squat_toilet":
		SoundFX.play("toilet_flush", -7.5)
		GameJuice.spawn_splash(self, Vector3(8.98, 0.26, -0.35), Color(0.56, 0.88, 1.0), 8, 0.45, false)
		p_pos = Vector3(7.90, 0.0, -0.35)
	elif p_sitting_spot == "master_bed":
		p_pos = Vector3(-6.80, 0.0, -3.95)
		ta_pos = Vector3(-5.90, 0.0, -3.95)
	elif p_sitting_spot == "single_bed":
		p_pos = Vector3(6.65, 0.0, -5.25)
	p_sitting_spot = ""
	if ta_state == "sit_with_player":
		ta_state = "idle"
		ta_timer = 3.2
	if player_model:
		player_model.set_sitting(false)
		player_model.set_squatting(false)
		player_model.set_lying(false)
		player_model.position = p_pos
	if partner_model:
		partner_model.set_sitting(false)
		partner_model.set_squatting(false)
		partner_model.set_lying(false)
		partner_model.position = ta_pos


func _cycle_lighting_mood() -> void:
	mood_idx = (mood_idx + 1) % 3
	var mood_names := ["暮光 [L]", "暖阳 [L]", "星夜 [L]"]
	var mood_toasts := [
		"切换到「微蓝暮光」时段：傍晚清风吹进温馨的小屋~",
		"切换到「暖阳午后」时段：阳光洒满木地板与阳台盆栽！",
		"切换到「星夜琥珀」时段：万籁俱寂，室内每一盏暖灯都闪着柔光~",
	]
	SoundFX.play("switch_click", -8.0)
	if mood_btn:
		mood_btn.text = mood_names[mood_idx]
	if sky_mat_ref and env_ref and sky_dir_ref and warm_fill_ref and bal_light_ref:
		var tw := create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		if mood_idx == 1:
			tw.tween_property(sky_mat_ref, "sky_top_color", Color(0.24, 0.56, 0.88), 0.75)
			tw.tween_property(sky_mat_ref, "sky_horizon_color", Color(0.66, 0.86, 0.96), 0.75)
			tw.tween_property(env_ref, "ambient_light_color", Color(0.84, 0.79, 0.72), 0.75)
			tw.tween_property(env_ref, "ambient_light_energy", 0.43, 0.75)
			tw.tween_property(sky_dir_ref, "light_color", Color(1.0, 0.93, 0.76), 0.75)
			tw.tween_property(sky_dir_ref, "light_energy", 0.40, 0.75)
			tw.tween_property(warm_fill_ref, "light_energy", 0.16, 0.75)
			tw.tween_property(bal_light_ref, "light_energy", 0.38, 0.75)
		elif mood_idx == 2:
			tw.tween_property(sky_mat_ref, "sky_top_color", Color(0.02, 0.04, 0.10), 0.75)
			tw.tween_property(sky_mat_ref, "sky_horizon_color", Color(0.07, 0.12, 0.22), 0.75)
			tw.tween_property(env_ref, "ambient_light_color", Color(0.48, 0.49, 0.65), 0.75)
			tw.tween_property(env_ref, "ambient_light_energy", 0.29, 0.75)
			tw.tween_property(sky_dir_ref, "light_color", Color(0.32, 0.44, 0.82), 0.75)
			tw.tween_property(sky_dir_ref, "light_energy", 0.20, 0.75)
			tw.tween_property(warm_fill_ref, "light_energy", 0.34, 0.75)
			tw.tween_property(bal_light_ref, "light_energy", 0.55, 0.75)
		else:
			tw.tween_property(sky_mat_ref, "sky_top_color", Color(0.06, 0.13, 0.22), 0.75)
			tw.tween_property(sky_mat_ref, "sky_horizon_color", Color(0.18, 0.34, 0.44), 0.75)
			tw.tween_property(env_ref, "ambient_light_color", Color(0.59, 0.59, 0.63), 0.75)
			tw.tween_property(env_ref, "ambient_light_energy", 0.41, 0.75)
			tw.tween_property(sky_dir_ref, "light_color", Color(0.78, 0.865, 1.0), 0.75)
			tw.tween_property(sky_dir_ref, "light_energy", 0.36, 0.75)
			tw.tween_property(warm_fill_ref, "light_energy", 0.18, 0.75)
			tw.tween_property(bal_light_ref, "light_energy", 0.39, 0.75)
	_show_toast(mood_toasts[mood_idx], 2.8)


func _spawn_ambient_hearts(origin: Vector3, count: int) -> void:
	var cols := [Color(1.0, 0.42, 0.64), Color(1.0, 0.72, 0.84), Color(1.0, 0.86, 0.46)]
	for i in range(count):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts: Array[Vector3] = []
		for j in range(16):
			var a := float(j) / 16.0 * TAU
			pts.append(Vector3(16.0 * pow(sin(a), 3.0) * 0.011, (13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) * 0.011, 0.0))
		for j in range(pts.size()):
			var nx := (j + 1) % pts.size()
			st.add_vertex(Vector3(0, 0.01, 0.04)); st.add_vertex(pts[nx]); st.add_vertex(pts[j])
			st.add_vertex(Vector3(0, 0.01, -0.04)); st.add_vertex(pts[j]); st.add_vertex(pts[nx])
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		var c: Color = cols[i % cols.size()]
		mi.material_override = HomeFurniture3D.mat(c, 0.22, 0.0, c, 1.35)
		mi.position = origin + Vector3(randf_range(-0.6, 0.6), randf_range(-0.1, 0.4), randf_range(-0.4, 0.4))
		add_child(mi)
		ambient_hearts.append({"node": mi, "age": 0.0, "life": 1.6 + randf_range(0.0, 0.4), "vx": randf_range(-0.25, 0.25)})


func _animate_home_details(dt: float) -> void:
	# Gentle breeze swaying Boy & Girl's hoodies on the balcony clothesline!
	for i in range(swaying_clothes.size()):
		var cl := swaying_clothes[i]
		if is_instance_valid(cl):
			cl.rotation.z = sin(clock * 1.9 + float(i) * 1.3) * 0.095
			cl.rotation.x = cos(clock * 1.4 + float(i) * 0.9) * 0.045

	# Rising soup steam wisps above Kitchen Pot!
	for sw in kitchen_steam:
		var wn: MeshInstance3D = sw["node"]
		if not is_instance_valid(wn):
			continue
		var cyc := fmod(clock * 0.42 + float(sw["phase"]), 1.0)
		var b: Vector3 = sw["base"]
		wn.position = b + Vector3(sin(clock * 1.8 + float(sw["phase"]) * 8.0) * 0.14, cyc * 1.15, cos(clock * 1.4 + float(sw["phase"]) * 6.0) * 0.12)
		wn.scale = Vector3.ONE * maxf(0.02, sin(cyc * PI) * (0.55 + cyc * 0.75))

	# Animated lid bounce on Sitting Toilet & Kitchen Soup Pot!
	if sit_lid_wobble > 0.0:
		sit_lid_wobble = maxf(0.0, sit_lid_wobble - dt * 1.5)
		var lid: Node3D = furniture_refs.get("sit_toilet_lid", null)
		if lid and is_instance_valid(lid):
			lid.rotation_degrees.x = -84.0 + sin(sit_lid_wobble * PI * 3.0) * 18.0 * sit_lid_wobble
	if pot_lid_lift > 0.0:
		pot_lid_lift = maxf(0.0, pot_lid_lift - dt * 1.1)
		var plid: Node3D = furniture_refs.get("pot_lid", null)
		if plid and is_instance_valid(plid):
			plid.position.y = 0.26 + sin(pot_lid_lift * PI) * 0.26
			plid.rotation_degrees.z = sin(pot_lid_lift * PI * 2.0) * 12.0

	# Drifting golden twilight fireflies outside balcony!
	for ff in fireflies:
		var fn: MeshInstance3D = ff["node"]
		if not is_instance_valid(fn):
			continue
		var b: Vector3 = ff["base"]
		var ph: float = float(ff["phase"])
		fn.position = b + Vector3(sin(clock * 0.9 + ph) * 0.45, sin(clock * 1.5 + ph) * 0.30, cos(clock * 0.8 + ph) * 0.38)

	# Floating 3D celebration hearts
	if vinyl_playing:
		var vdisc: Node3D = furniture_refs.get("vinyl_disc", null)
		if vdisc and is_instance_valid(vdisc):
			vdisc.rotation.y -= dt * 2.4
		vinyl_note_cd -= dt
		if vinyl_note_cd <= 0.0:
			vinyl_note_cd = 1.65
			_spawn_ambient_hearts(Vector3(-9.21, 0.90, -0.61), 1)
	if shower_on:
		var ssp: Node3D = furniture_refs.get("shower_spray", null)
		if ssp and is_instance_valid(ssp):
			ssp.position.y = 2.26 + sin(clock * 28.0) * 0.04
		shower_cd -= dt
		if shower_cd <= 0.0:
			shower_cd = 0.28
			GameJuice.spawn_splash(self, Vector3(1.90 + randf_range(-0.18, 0.18), 0.16, -6.15 + randf_range(-0.18, 0.18)), Color(0.72, 0.94, 1.0), 3, 0.35, false)
	for i in range(ambient_hearts.size() - 1, -1, -1):
		var h: Dictionary = ambient_hearts[i]
		var hn: MeshInstance3D = h["node"]
		if not is_instance_valid(hn):
			ambient_hearts.remove_at(i)
			continue
		h["age"] += dt
		var u := float(h["age"]) / float(h["life"])
		if u >= 1.0:
			hn.queue_free()
			ambient_hearts.remove_at(i)
			continue
		hn.position.y += 0.72 * dt
		hn.position.x += float(h["vx"]) * dt
		hn.rotation.y += 2.0 * dt
		hn.scale = Vector3.ONE * sin(u * PI) * 1.15


func _update_room_hud() -> void:
	var rname := get_room_name_at(p_pos)
	if rname != cur_room_name:
		cur_room_name = rname
		if room_label:
			room_label.text = "我们的家  ·  %s" % cur_room_name
			GameUI.pulse_hud(room_label)


func set_first_person(enabled: bool) -> void:
	if dog_closeup:
		_set_dog_closeup(false)
	if is_first_person == enabled:
		return
	if tv_closeup:
		_stand_up_from_seat()
	is_first_person = enabled
	is_orbit_dragging = false
	_fp_free_cursor = false
	_sync_home_pointer()
	if is_first_person:
		fp_yaw = wrapf(p_yaw - PI, -PI, PI)
		fp_pitch_deg = 12.0 if (p_sitting_spot == "master_bed" or p_sitting_spot == "single_bed") else -5.0
		if player_model:
			player_model.visible = false
		if fp_btn:
			fp_btn.text = "俯视视角 [V]"
		SoundFX.play("switch_click", -7.5, 1.12)
		_show_toast("移动鼠标环顾房间，左键互动。按 Tab 可以使用光标。", 3.2)
	else:
		if player_model:
			player_model.visible = true
		if p_sitting_spot == "":
			p_yaw = fp_yaw + PI
		if fp_btn:
			fp_btn.text = "第一人称 [V]"
		if hint_label:
			hint_label.text = "WASD 移动  ·  Shift 疾跑  ·  E/左键 互动  ·  V 第一人称  ·  J 丢红球  ·  滚轮缩放"
		SoundFX.play("switch_click", -7.5, 0.94)
		_show_toast("已切回微缩屋全景俯视视角~", 2.2)


func _trigger_fp_aim_or_nearby_interaction(mouse_pos: Vector2 = Vector2(-1.0, -1.0)) -> void:
	if p_sitting_spot != "":
		if mouse_pos.x >= 0.0 and cam:
			_handle_mouse_click_interact(mouse_pos)
			return
		_trigger_nearby_interaction()
		return
	if cam:
		var eye := cam.global_position
		var fwd := -cam.global_transform.basis.z
		if mouse_pos.x >= 0.0:
			eye = cam.project_ray_origin(mouse_pos)
			fwd = cam.project_ray_normal(mouse_pos)
		if dog:
			var to_d := (dog.position + Vector3(0, 0.30, 0)) - eye
			var proj := to_d.dot(fwd)
			if proj > 0.2 and proj < 4.8 and (to_d - fwd * proj).length() < 0.72:
				_execute_interaction("pet_dog")
				return
		if partner_model:
			var to_t := (ta_pos + Vector3(0, 0.72, 0)) - eye
			var proj := to_t.dot(fwd)
			if proj > 0.2 and proj < 4.8 and (to_t - fwd * proj).length() < 0.72:
				_execute_interaction("cuddle_ta")
				return
		var best_id := ""
		var best_score := 999.0
		for it in interactables:
			var ipos: Vector3 = it["pos"]
			var to_i := ipos - eye
			var proj := to_i.dot(fwd)
			if proj > 0.2 and proj < 5.0:
				var perp := (to_i - fwd * proj).length()
				if perp < maxf(0.85, float(it["radius"]) * 0.55) and perp < best_score:
					best_score = perp
					best_id = str(it["id"])
		if best_id != "":
			_execute_interaction(best_id)
			return
	_trigger_nearby_interaction()


# Lower only the near partitions in the dollhouse view. Their collision
# rectangles stay in place, and the room remains intact at eye level.
func _update_cutaway(dt: float) -> void:
	var overhead := not (is_first_person or tv_closeup or dog_closeup)
	var cut_front := overhead and p_pos.z < 3.19
	var cut_hall := overhead and p_pos.z < -1.8
	var blend := minf(1.0, dt * 14.0)
	for bar in _lintels:
		bar.visible = not (cut_front if bar.get_parent() == front_wall else cut_hall)
	_kitchen_back.position.y = lerpf(_kitchen_back.position.y,-1.26 if cut_front else 0.0,blend)
	front_wall.position.y = lerpf(front_wall.position.y,-2.03 if cut_front else 0.0,blend)
	hallway_wall.position.y = lerpf(hallway_wall.position.y,-2.03 if cut_hall else 0.0,blend)
	furniture_refs["fridge"].visible = not cut_front
	for key in ["shelf", "entry", "dog_print", "fig_tree"]:
		furniture_refs[key].visible = not cut_hall


func _set_dog_closeup(enabled: bool) -> void:
	dog_closeup = enabled
	dog.portrait_direction = Vector3.ZERO
	is_orbit_dragging = false
	player_model.visible = not is_first_person and not enabled
	_set_closeup_hud(enabled)
	if enabled:
		toast_timer = .01
		if dog.ai_state == "patrol":
			dog.summon_to(p_pos)
	_update_cutaway(1.0)


func _dog_camera_position(center: Vector3) -> Vector3:
	# Keep the portrait close to frontal, shifting only to clear furniture and walls.
	var toward := p_pos - dog.position
	toward.y = 0
	if toward.length_squared() < .01:
		toward = dog.basis.z
	for angle in [.11, -.11, .48, -.48, 0.0, 1.18, -1.18]:
		var offset := toward.normalized().rotated(Vector3.UP,angle) * 1.63
		var clear := true
		for step in range(1, 8):
			var point := center + offset * (step / 7.0)
			if _hits_any_aabb(Vector2(point.x,point.z),.14) or point.distance_to(ta_pos+Vector3.UP*.5) < .47:
				clear = false
				break
		if clear:
			return center + offset + Vector3.UP*.52
	return center + toward.normalized()*.62 + Vector3.UP*1.44


func _update_camera(dt: float) -> void:
	_update_cutaway(dt)
	if preview_cam_override:
		return
	if dog_closeup:
		var center := dog.position + Vector3.UP * .368 + dog.basis.z * .105
		cam.fov = 45.0
		cam.near = .06
		var eye := _dog_camera_position(center)
		dog.portrait_direction = eye - center
		cam.look_at_from_position(eye, center, Vector3.UP)
		return
	if tv_closeup:
		var screen: MeshInstance3D = furniture_refs["tv_screen"]
		var center := screen.global_position
		cam.fov = 44.0
		cam.look_at_from_position(center + screen.global_basis.z * 2.72, center, Vector3.UP)
		return
	if is_first_person:
		cam.fov = lerpf(cam.fov, 68.0, minf(1.0, dt * 10.0))
		cam.near = 0.08
		_apply_first_person_camera()
		return
	cam.fov = lerpf(cam.fov, 44.0, minf(1.0, dt * 8.0))
	cam.near = 0.2
	cam_dist = lerpf(cam_dist, cam_target_dist, minf(1.0, dt * 7.5))
	cam_yaw = lerpf(cam_yaw, cam_target_yaw, minf(1.0, dt * 8.5))
	cam_pitch_deg = lerpf(cam_pitch_deg, cam_target_pitch_deg, minf(1.0, dt * 8.5))
	# Smoothly track player while blending softly toward house center at wider zoom levels!
	var center_blend := clampf((cam_dist - 11.0) / 14.0, 0.0, 0.55)
	var desired_focus := Vector3(p_pos.x, 0.85, p_pos.z).lerp(Vector3(0.0, 0.80, 0.2), center_blend)
	cam_focus = cam_focus.lerp(desired_focus, minf(1.0, dt * 5.2))
	_apply_camera_transform()


func _apply_first_person_camera() -> void:
	if cam == null:
		return
	var eye := p_pos + Vector3(0.0, 1.12, 0.0)
	if p_sitting_spot == "master_bed" or p_sitting_spot == "single_bed":
		eye = p_pos + Vector3(0.0, 0.44, -0.88)
	elif p_sitting_spot == "squat_toilet":
		eye = p_pos + Vector3(0.0, 0.48, 0.0)
	elif p_sitting_spot != "":
		eye = p_pos + Vector3(0.0, 0.72, 0.0)
	elif Vector2(p_vel.x, p_vel.z).length() > 0.35 and p_grounded:
		eye.y += sin(fp_bob_t) * 0.022
	var pr := deg_to_rad(fp_pitch_deg)
	var look_dir := Vector3(-sin(fp_yaw) * cos(pr), sin(pr), -cos(fp_yaw) * cos(pr))
	cam.look_at_from_position(eye, eye + look_dir, Vector3.UP)
	GameJuice.apply_camera_shake(cam, 0.08, 0.06)


func _apply_camera_transform() -> void:
	if cam == null:
		return
	var pitch_rad := deg_to_rad(cam_pitch_deg)
	var horiz := cos(pitch_rad) * cam_dist
	var vert := sin(pitch_rad) * cam_dist
	var cam_pos := cam_focus + Vector3(sin(cam_yaw) * horiz, vert, cos(cam_yaw) * horiz)
	cam.look_at_from_position(cam_pos, cam_focus, Vector3.UP)
	GameJuice.apply_camera_shake(cam, 0.14, 0.10)
