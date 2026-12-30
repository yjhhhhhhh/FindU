extends Node

const SAVE_PATH := "user://save_progress.cfg"

var select_layer: CanvasLayer
var modal_layer: CanvasLayer
var victory_layer: CanvasLayer
var current_level: Node = null

var chosen_level: int = 1
var chosen_role: String = "boy"
var cleared_levels: Dictionary = {}
var dodge_best_time: float = 0.0

var role_btn: Button
var level_btn: Button
var wardrobe_btn: Button
var minigame_btn: Button
var sound_pill_btn: Button

var menu_couple: Array[Chibi3D] = []
var menu_fireflies: Array[Dictionary] = []
var menu_hearts_3d: Array[Dictionary] = []
var menu_sway_trees: Array[Dictionary] = []
var preview_models: Array[Chibi3D] = []
var rising_hearts: Array[Dictionary] = []

# Interactive Fairytale Forest Cottage ("我们的家") on Main Menu Diorama
var menu_diorama_vp: SubViewport = null
var menu_diorama_cam: Camera3D = null
var menu_left_box: Control = null
var menu_cottage_node: Node3D = null
var menu_cottage_window_mats: Array[StandardMaterial3D] = []
var menu_cottage_light: OmniLight3D = null
var menu_cottage_lantern: Node3D = null
var menu_cottage_smoke: Array[Dictionary] = []
var menu_cottage_label: Label = null
var menu_cottage_hovered: bool = false
var menu_cottage_hover_blend: float = 0.0
var is_entering_home: bool = false
var enter_home_t: float = 0.0
var enter_home_fade: ColorRect = null
var menu_diorama_dog: Dachshund3D = null
const COTTAGE_POS := Vector3(3.75, 0.18, -3.45)


func _ready() -> void:
	_ensure_cursor_visible()
	var app_theme := Theme.new()
	app_theme.default_font = load("res://assets/fonts/SourceHanSerifCN-Medium.otf")
	get_tree().root.theme = app_theme
	add_child(SoundFX.new())
	add_child(GameJuice.new())
	SettingsUI.load_saved_keybinds()
	WardrobeData.load_wardrobe()
	_load_progress()
	_show_select_screen()


func _load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		for i in [1, 2, 3, 4, 5, 6, 7, 8]:
			cleared_levels[i] = cfg.get_value("progress", "level_%d" % i, false)
		chosen_role = str(cfg.get_value("progress", "role", "boy"))
		dodge_best_time = maxf(0.0, float(cfg.get_value("minigame", "dodge_best_time", 0.0)))


func _save_progress(lvl_num: int) -> void:
	if lvl_num > 0:
		cleared_levels[lvl_num] = true
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	for i in [1, 2, 3, 4, 5, 6, 7, 8]:
		cfg.set_value("progress", "level_%d" % i, cleared_levels.get(i, false))
	cfg.set_value("progress", "role", chosen_role)
	cfg.set_value("minigame", "dodge_best_time", dodge_best_time)
	cfg.save(SAVE_PATH)


func _ensure_cursor_visible() -> void:
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_ensure_cursor_visible()


func _unhandled_input(event: InputEvent) -> void:
	if current_level == null and not is_entering_home:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_M:
				SoundFX.toggle_mute()
				_refresh_sound_pill()
			elif event.keycode == KEY_ESCAPE and modal_layer and is_instance_valid(modal_layer):
				_close_modal()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if modal_layer == null and menu_cottage_hovered:
				_begin_enter_home_transition()
				get_viewport().set_input_as_handled()


func _begin_enter_home_transition() -> void:
	if is_entering_home:
		return
	is_entering_home = true
	enter_home_t = 0.0
	DisplayServer.cursor_set_shape(DisplayServer.CURSOR_ARROW)
	SoundFX.play("door_open", -5.0)
	if menu_cottage_label and is_instance_valid(menu_cottage_label):
		menu_cottage_label.visible = false
	if select_layer and is_instance_valid(select_layer):
		enter_home_fade = ColorRect.new()
		enter_home_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		enter_home_fade.color = Color(0.05, 0.07, 0.09, 0.0)
		enter_home_fade.mouse_filter = Control.MOUSE_FILTER_STOP
		select_layer.add_child(enter_home_fade)


func _start_home_scene() -> void:
	_clear_all()
	SoundFX.play_bgm_theme("our_home")
	var home := HomeScene.new()
	home.init_role(chosen_role)
	home.back_to_select.connect(_show_select_screen)
	current_level = home
	add_child(current_level)


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001

	for i in range(menu_couple.size()):
		var m := menu_couple[i]
		if is_instance_valid(m):
			m.update_anim(false, false, delta)

	for item in menu_sway_trees:
		var n: Node3D = item["node"]
		if is_instance_valid(n):
			n.rotation.z = sin(t * 1.4 + item["phase"]) * item["amp"]

	for ff in menu_fireflies:
		var n: Node3D = ff["node"]
		if is_instance_valid(n):
			var base: Vector3 = ff["base"]
			var ph: float = ff["phase"]
			n.position = base + Vector3(sin(t * 1.2 + ph) * 0.35, sin(t * 1.9 + ph) * 0.25, cos(t * 1.0 + ph) * 0.30)

	for h3 in menu_hearts_3d:
		var hn: Node3D = h3["node"]
		if is_instance_valid(hn):
			var ph: float = h3["phase"]
			var cycle := fmod(t * 0.32 + ph, 1.0)
			var base: Vector3 = h3["base"]
			hn.position = base + Vector3(sin(t * 2.0 + ph * 4.0) * 0.16, cycle * 1.35, 0.0)
			var sc: float = sin(cycle * PI) * float(h3["scale"])
			hn.scale = Vector3.ONE * maxf(0.01, sc)

	for i in range(preview_models.size()):
		var m := preview_models[i]
		if is_instance_valid(m):
			m.update_anim(false, false, delta)
			m.rotation.y = sin(t * 1.1 + float(i) * 1.5) * 0.28

	for h in rising_hearts:
		var hn2: Polygon2D = h["node"]
		if is_instance_valid(hn2):
			hn2.position.y -= h["speed"] * delta
			hn2.position.x = h["base_x"] + sin(t * 2.2 + h["phase"]) * 12.0
			if hn2.position.y < -20.0:
				hn2.position.y = 320.0
			var life_t := clampf((320.0 - hn2.position.y) / 340.0, 0.0, 1.0)
			hn2.modulate.a = sin(life_t * PI) * 0.92

	# Animate Fairytale Forest Cottage smoke, swaying porch lantern, hover glow & zoom-in transition!
	_update_menu_cottage(delta, t)


func _update_menu_cottage(delta: float, t: float) -> void:
	if menu_cottage_lantern and is_instance_valid(menu_cottage_lantern):
		menu_cottage_lantern.rotation.z = sin(t * 2.1) * 0.11
		menu_cottage_lantern.rotation.x = cos(t * 1.5) * 0.05
	for sm in menu_cottage_smoke:
		var sn: MeshInstance3D = sm["node"]
		if is_instance_valid(sn):
			var cyc := fmod(t * 0.28 + float(sm["phase"]), 1.0)
			var b: Vector3 = sm["base"]
			sn.position = b + Vector3(sin(t * 1.4 + float(sm["phase"]) * 8.0) * 0.16 + cyc * 0.35, cyc * 1.65, cos(t * 1.1 + float(sm["phase"]) * 6.0) * 0.12)
			var sc := sin(cyc * PI) * (0.45 + cyc * 0.95)
			sn.scale = Vector3.ONE * maxf(0.02, sc)

	if menu_diorama_dog and is_instance_valid(menu_diorama_dog):
		menu_diorama_dog.update_dog(delta, menu_diorama_dog.position, menu_diorama_dog.position)

	if current_level != null or menu_diorama_cam == null or not is_instance_valid(menu_diorama_cam):
		return

	if is_entering_home:
		enter_home_t += delta
		var u := clampf(enter_home_t / 0.68, 0.0, 1.0)
		var e := ease(u, 2.2)
		var from_p := Vector3(-0.45, 3.95, 10.4)
		var to_p := COTTAGE_POS + Vector3(-0.75, 1.25, 2.45)
		var from_l := Vector3(-0.55, 1.32, 0.35)
		var to_l := COTTAGE_POS + Vector3(0.0, 0.95, 0.0)
		menu_diorama_cam.look_at_from_position(from_p.lerp(to_p, e), from_l.lerp(to_l, e), Vector3.UP)
		if menu_left_box and is_instance_valid(menu_left_box):
			menu_left_box.modulate.a = clampf(1.0 - u * 2.6, 0.0, 1.0)
		if enter_home_fade and is_instance_valid(enter_home_fade):
			enter_home_fade.color.a = clampf((u - 0.38) / 0.62, 0.0, 1.0)
		if u >= 1.0:
			is_entering_home = false
			_start_home_scene()
		return

	# Raycast mouse onto the 3D Fairytale Cottage when no modal is blocking!
	var hovered := false
	if modal_layer == null and menu_diorama_vp and is_instance_valid(menu_diorama_vp):
		var win_sz := get_viewport().get_visible_rect().size
		var mpos := get_viewport().get_mouse_position()
		var over_ui := (mpos.x < 390.0) or (mpos.x > win_sz.x - 190.0 and mpos.y > win_sz.y - 68.0)
		if not over_ui and win_sz.x > 1.0 and win_sz.y > 1.0:
			var vp_pt := mpos * (Vector2(menu_diorama_vp.size) / win_sz)
			var ro := menu_diorama_cam.project_ray_origin(vp_pt)
			var rd := menu_diorama_cam.project_ray_normal(vp_pt)
			var hit_c := COTTAGE_POS + Vector3(0.0, 1.35, 0.0)
			var oc := ro - hit_c
			var b := oc.dot(rd)
			var c := oc.dot(oc) - 2.15 * 2.15
			if (b * b - c) >= 0.0 and -b > 0.0:
				hovered = true

	if hovered != menu_cottage_hovered:
		menu_cottage_hovered = hovered
		DisplayServer.cursor_set_shape(DisplayServer.CURSOR_POINTING_HAND if hovered else DisplayServer.CURSOR_ARROW)
		if hovered:
			SoundFX.play("ui_hover", -15.0, 1.04)

	menu_cottage_hover_blend = move_toward(menu_cottage_hover_blend, 1.0 if hovered else 0.0, delta * 5.2)
	for wm in menu_cottage_window_mats:
		if is_instance_valid(wm):
			wm.emission_energy_multiplier = lerpf(.79, 1.92, menu_cottage_hover_blend)
	if menu_cottage_light and is_instance_valid(menu_cottage_light):
		menu_cottage_light.light_energy = lerpf(.49, 1.05, menu_cottage_hover_blend)
	if menu_cottage_node and is_instance_valid(menu_cottage_node):
		var sc := lerpf(1.0, 1.032, menu_cottage_hover_blend)
		menu_cottage_node.scale = Vector3.ONE * sc
	if menu_cottage_label and is_instance_valid(menu_cottage_label) and menu_diorama_vp and is_instance_valid(menu_diorama_vp):
		var win_sz := get_viewport().get_visible_rect().size
		var sp := menu_diorama_cam.unproject_position(COTTAGE_POS + Vector3(0.0, 3.35, 0.0))
		var scr_pt := sp * (win_sz / Vector2(maxi(1, menu_diorama_vp.size.x), maxi(1, menu_diorama_vp.size.y)))
		var bob := sin(t * 2.6) * 4.0
		menu_cottage_label.position = Vector2(scr_pt.x - 135.0, scr_pt.y - 26.0 + bob)
		if menu_cottage_hovered:
			menu_cottage_label.text = "✦ 点击进入 · 我们的家 ✦"
			menu_cottage_label.modulate = Color(1.0, 0.96, 0.72, 1.0)
		else:
			menu_cottage_label.text = "我们的家"
			menu_cottage_label.modulate = Color(0.98, 0.92, 0.76, 0.72)
		menu_cottage_label.visible = (modal_layer == null)

	if modal_layer == null and get_viewport():
		var wsz := get_viewport().get_visible_rect().size
		if wsz.x > 1.0 and wsz.y > 1.0:
			var mp := get_viewport().get_mouse_position()
			var nx := clampf((mp.x / wsz.x - 0.5) * 2.0, -1.0, 1.0)
			var ny := clampf((mp.y / wsz.y - 0.5) * 2.0, -1.0, 1.0)
			var cam_tgt := Vector3(-0.45 + nx * 0.22 + sin(t * 0.45) * 0.06, 3.95 - ny * 0.12, 10.4)
			var look_tgt := Vector3(-0.55 + nx * 0.08, 1.32 - ny * 0.04, 0.35)
			menu_diorama_cam.position = menu_diorama_cam.position.lerp(cam_tgt, minf(1.0, delta * 4.5))
			menu_diorama_cam.look_at(look_tgt, Vector3.UP)


func _mat3d(col: Color, rough: float = 0.85, emit_col: Color = Color.BLACK, emit_e: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic_specular = 0.14 if rough > 0.45 else 0.38
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m


func _make_3d_heart_mesh(col: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	for i in range(20):
		var a := float(i) / 20.0 * TAU
		var hx := 16.0 * pow(sin(a), 3.0) * 0.012
		var hy := (13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) * 0.012
		pts.append(Vector3(hx, hy, 0.0))
	var cf := Vector3(0, 0.02, 0.055)
	var cb := Vector3(0, 0.02, -0.055)
	for i in range(pts.size()):
		var n := (i + 1) % pts.size()
		st.add_vertex(cf); st.add_vertex(pts[i]); st.add_vertex(pts[n])
		st.add_vertex(cb); st.add_vertex(pts[n]); st.add_vertex(pts[i])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat3d(col, 0.25, col, 1.15)
	return mi


func _build_menu_diorama_stage() -> SubViewportContainer:
	var svc := SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var vp := SubViewport.new()
	vp.size = Vector2i(1152, 720)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(vp)
	menu_diorama_vp = vp

	# Dreamy Twilight Emerald-Teal Forest Sky & Soft Mist (Plan B atmosphere!)
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.06, 0.17, 0.22)
	smat.sky_horizon_color = Color(0.18, 0.42, 0.44)
	smat.ground_bottom_color = Color(0.06, 0.14, 0.14)
	smat.ground_horizon_color = Color(0.14, 0.30, 0.30)
	sky.sky_material = smat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.46, 0.48)
	env.ambient_light_energy = 0.65
	env.fog_enabled = true
	env.fog_light_color = Color(0.15, 0.36, 0.38)
	env.fog_density = 0.032

	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.88, 0.68)
	sun.light_energy = 0.74
	CraftMesh.stage_shadows(sun,22.)
	sun.rotation_degrees = Vector3(-42, -32, 0)
	vp.add_child(sun)

	# Cool twilight moon-rim fill opposing warm key light (shader-visual-polish cold/warm contrast!)
	var moon_rim := DirectionalLight3D.new()
	moon_rim.light_color = Color(0.36, 0.62, 0.90)
	moon_rim.light_energy = 0.30
	moon_rim.rotation_degrees = Vector3(-28, 148, 0)
	vp.add_child(moon_rim)

	# Camera frames the arched bridge, waving couple, fairytale forest cottage & cozy lantern bench cleanly!
	var cam := Camera3D.new()
	cam.fov = 36.5
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(-0.45, 3.95, 10.4), Vector3(-0.55, 1.32, 0.35), Vector3.UP)
	menu_diorama_cam = cam

	# Lush twilight emerald forest floor with multi-octave fBm moss & roughness breakup
	var floor_m := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(36.0, 0.6, 30.0)
	floor_m.mesh = fm
	floor_m.material_override = VisualPolish.make_terrain_mat(
		Color(0.16, 0.35, 0.22), Color(0.33, 0.50, 0.26), Color(0.07, 0.17, 0.20), 0.58
	)
	floor_m.position = Vector3(0, -0.32, 0)
	vp.add_child(floor_m)

	# Glowing Turquoise Forest Brook with animated caustic ripples & shoreline foam!
	var brook := MeshInstance3D.new()
	var bm := PlaneMesh.new()
	bm.subdivide_depth = 56
	bm.subdivide_width = 12
	bm.size = Vector2(2.25,18.)
	brook.mesh = bm
	brook.material_override = VisualPolish.make_water_mat(
		Color(0.05, 0.25, 0.38), Color(0.15, 0.66, 0.72), Vector2(0.0, 1.0), 0.52
	)
	brook.position = Vector3(0.05, 0.035, 1.3)
	brook.rotation_degrees = Vector3(0, 34, 0)
	vp.add_child(brook)

	var brook_light := OmniLight3D.new()
	brook_light.light_color = Color(0.28, 0.88, 0.92)
	brook_light.light_energy = .41
	brook_light.omni_range = 5.5
	brook_light.position = Vector3(0.35, 0.55, 1.6)
	vp.add_child(brook_light)

	# Warm winding tan forest path with procedural pebble/soil grain
	var path_mat := VisualPolish.make_organic_mat(Color(0.56, 0.44, 0.31), 1.85, 0.78, 0.98)
	for pcfg in [
		[Vector3(-2.6, 0.02, -0.5), Vector3(1.8, 0.05, 1.6), 12.0],
		[Vector3(3.3, 0.02, 1.5), Vector3(2.2, 0.05, 1.8), -22.0],
		[Vector3(4.1, 0.02, 3.3), Vector3(1.8, 0.05, 2.2), 18.0],
		[Vector3(2.4, 0.02, 4.6), Vector3(2.4, 0.05, 1.6), -30.0],
	]:
		var p := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.85; pm.bottom_radius = 0.95; pm.height = 0.06; pm.radial_segments = 10
		p.mesh = pm
		p.material_override = path_mat
		p.position = pcfg[0]
		p.scale = pcfg[1]
		p.rotation_degrees = Vector3(0, pcfg[2], 0)
		vp.add_child(p)

	# Arched Wooden Footbridge centered right over the glowing brook!
	var bridge := Node3D.new()
	bridge.position = Vector3(1.05, 0.0, 0.35)
	bridge.rotation_degrees = Vector3(0, -14, 0)
	vp.add_child(bridge)

	var cedar := HomeFurniture3D.wood_mat(Color("b87949"),2.)
	var dark_wood := HomeFurniture3D.wood_mat(Color("643829"),1.5)
	var gold := HomeFurniture3D.mat(Color("e6ac51"),.34,.51)
	var ink := HomeFurniture3D.mat(Color("233035"),.35,.55)
	var lamp := HomeFurniture3D.mat(Color("ffdf8a"),.48,0.,Color("ffb345"),1.6)
	var frame := CraftMesh.new()
	for i in range(11):
		var u := i*.1
		var x := lerpf(-1.95,1.95,u)
		var y := .16+sin(u*PI)*.46
		CraftMesh.block(bridge,Vector3(x,y,0),Vector3(.384,.118,1.86),cedar,.022).rotation.z = atan(.371*cos(u*PI))
		for d in [-1.,1.]:
			frame.lobe(Vector3(x,y+.057,.71*d),Vector3(.031,.015,.031),Color("3a3025"),6,3)
	for side in [-1.,1.]:
		var z: float = .875*side
		for i in range(5):
			var u := float(i)/4.
			var foot := Vector3(lerpf(-1.85,1.85,u),.073+sin(u*PI)*.456,z)
			var high := .81 if i==0 or i==4 else .736
			var top := foot+Vector3.UP*high
			CraftMesh.block(bridge,(foot+top)*.5,Vector3(.143,high,.143),dark_wood,.014)
			for level in [.085,high-.052]:
				CraftMesh.block(bridge,foot+Vector3.UP*level,Vector3(.166,.052,.166),ink,.009)
			CraftMesh.block(bridge,top,Vector3(.181,.043,.181),gold,.012)
			if i==0 or i==4:
				HomeFurniture3D.cyl(bridge,top+Vector3.UP*.122,.106,.08,.218,lamp,Vector3.ZERO,8)
				HomeFurniture3D.cyl(bridge,top+Vector3.UP*.273,.035,.153,.103,ink,Vector3.ZERO,8)
				frame.lobe(top+Vector3.UP*.341,Vector3.ONE*.043,Color("cf9551"))
			else:
				HomeFurniture3D.sphere(bridge,top+Vector3.UP*.061,Vector3(.13,.108,.13),gold)
		for i in range(24):
			var u := i/24.
			var v := (i+1)/24.
			var a := Vector3(lerpf(-1.85,1.85,u),.73+.456*sin(u*PI),z)
			var b := Vector3(lerpf(-1.85,1.85,v),.73+.456*sin(v*PI),z)
			frame.tube(a,b,.06,.06,Color("9b5c38"),9)
			frame.tube(a-Vector3.UP*.67,b-Vector3.UP*.67,.09,.09,Color("58322a"))
			var sag_a := .15+.14*sin(i%6*PI/6.)
			var sag_b := .15+.14*sin((i+1)%6*PI/6.)
			frame.tube(a-Vector3.UP*sag_a,b-Vector3.UP*sag_b,.016,.016,Color("60442c"),5)
			if i%6 != 0:
				var pt := a-Vector3.UP*sag_a
				frame.leaf(pt,Vector3(.103,-.116,.081*side),.063,.043,Color("608038"))
				frame.leaf(pt,Vector3(-.107,-.071,.06*side),.046,.031,Color("90a643"))
				if i%2:
					frame.lobe(pt+Vector3(0,-.082,.086*side),Vector3.ONE*.04,Color("ef9f49"),7,4)
	CraftMesh.put(bridge,frame.mesh())

	# Boy & Girl standing warmly together on the arched bridge waving (Plan B: Boy shows green dual-leaf pin!)
	var boy_m := Chibi3D.create("boy")
	boy_m.position = Vector3(-0.55, 0.65, 0.05)
	boy_m.rotation_degrees = Vector3(0, 10, 0)
	boy_m.scale = Vector3.ONE * 0.96
	boy_m.set_waving(-1)
	bridge.add_child(boy_m)
	menu_couple.append(boy_m)

	var girl_m := Chibi3D.create("girl")
	girl_m.position = Vector3(0.55, 0.65, 0.05)
	girl_m.rotation_degrees = Vector3(0, -10, 0)
	girl_m.scale = Vector3.ONE * 0.96
	girl_m.set_waving(1)
	bridge.add_child(girl_m)
	menu_couple.append(girl_m)

	var couple_light := OmniLight3D.new()
	couple_light.light_color = Color(1.0, 0.92, 0.80)
	couple_light.light_energy = .36
	couple_light.omni_range = 5.5
	couple_light.position = Vector3(0.0, 2.3, 2.3)
	bridge.add_child(couple_light)

	# Rising glowing golden hearts above the couple
	for i in range(4):
		var h := _make_3d_heart_mesh(Color(1.0, 0.84, 0.44) if i % 2 == 0 else Color(1.0, 0.68, 0.78))
		var hb := Vector3(1.1 + float(i - 1.5) * 0.52, 2.55, 0.25)
		h.position = hb
		vp.add_child(h)
		menu_hearts_3d.append({"node": h, "base": hb, "phase": float(i) * 0.27, "scale": 0.65 + float(i % 2) * 0.22})

	# Glowing Purple Spotted Mushrooms (left of bridge & foreground right)
	for mcfg in [
		[Vector3(-0.75, 0.0, -0.85), 1.05],
		[Vector3(-1.35, 0.0, -0.10), 0.58],
		[Vector3(3.08, 0.0, 3.28), 0.53],
	]:
		_spawn_diorama_mushroom(vp, mcfg[0], mcfg[1])

	# Cute Sculpted 3D Sleeping Hedgehog nestled on the right mossy bank + Graceful Butterfly3D!
	_spawn_diorama_hedgehog(vp, Vector3(-1.046, 0.0, 2.94))
	var bf := Butterfly3D.create(0.72, 9.5)
	bf.position = Vector3(1.55, 0.64, 2.75)
	bf.rotation_degrees = Vector3(14, 52, 0)
	vp.add_child(bf)

	# Cozy Wooden Park Bench + Warm Glowing Forest Lantern on right!
	_spawn_diorama_bench_and_lantern(vp, Vector3(3.80, 0.0, 1.35))

	Woodland.banks(brook,2.25,18.,-.21)
	for i in range(14):
		_spawn_diorama_tree(vp,Vector3(-9.+i*1.43,0,-10.+sin(i*2.)*1.62),1.4+.33*sin(i*4.),"pine",Color("17413d"))

	# Sculpted Fairytale 3D Couple's Forest Cottage ("我们的家") on the warm sunlit knoll behind the bridge!
	_spawn_diorama_cottage(vp, COTTAGE_POS)

	# Friendly Miniature Dachshund sitting unobstructed in the open foreground meadow beside the hedgehog & bridge!
	var m_dog := Dachshund3D.create()
	m_dog.position = Vector3(2.49, .045, 2.21)
	m_dog.rotation.y = -.49
	m_dog.scale = Vector3.ONE * 1.16
	m_dog.ai_state = "follow"
	m_dog.state_timer = 100000.0
	vp.add_child(m_dog)
	menu_diorama_dog = m_dog

	# Low-poly Pine & Round Forest Trees (framing left behind menu + flanking our fairytale cottage cleanly!)
	for tcfg in [
		[Vector3(-3.8, 0, 1.2), 1.35, "pine", Color(0.16, 0.42, 0.24)],
		[Vector3(-2.4, 0, -2.5), 1.45, "pine", Color(0.15, 0.38, 0.23)],
		[Vector3(-4.8, 0, -1.8), 1.55, "pine", Color(0.12, 0.32, 0.21)],
		[Vector3(-0.6, 0, -4.4), 1.60, "round", Color(0.18, 0.46, 0.28)],
		[Vector3(6.65, 0, -4.1), 1.48, "round", Color(0.76, 0.52, 0.18)],
		[Vector3(6.25, 0, -0.9), 1.25, "pine", Color(0.16, 0.42, 0.25)],
		[Vector3(1.10, 0, -5.8), 1.38, "pine", Color(0.15, 0.38, 0.26)],
		[Vector3(-5.6, 0, 2.8), 1.25, "pine", Color(0.12, 0.30, 0.20)],
	]:
		_spawn_diorama_tree(vp, tcfg[0], tcfg[1], tcfg[2], tcfg[3])

	# Floating golden fireflies across the twilight forest!
	var rng := RandomNumberGenerator.new()
	rng.seed = 202607
	var ff_mat := _mat3d(Color(1.0, 0.90, 0.45), 0.2, Color(1.0, 0.86, 0.38), 1.8)
	for i in range(28):
		var ff := MeshInstance3D.new()
		var ffm := SphereMesh.new()
		ffm.radius = .021; ffm.height = .042
		ff.mesh = ffm
		ff.material_override = ff_mat
		var b := Vector3(rng.randf_range(-4.5, 4.8), rng.randf_range(0.45, 3.2), rng.randf_range(-2.5, 4.2))
		ff.position = b
		vp.add_child(ff)
		menu_fireflies.append({"node": ff, "base": b, "phase": rng.randf_range(0, TAU)})

	return svc


func _spawn_diorama_cottage(parent: Node, pos: Vector3) -> void:
	## Fairytale 3D Couple's Forest Cottage ("我们的家") with pitched shingled roof, half-timber beams,
	## glowing mullioned windows + flower boxes, swaying porch lantern, brick chimney w/ smoke & stepping stones!
	var cot := Node3D.new()
	cot.position = pos
	cot.rotation_degrees = Vector3(0.0, -26.0, 0.0)
	parent.add_child(cot)
	menu_cottage_node = cot

	var plaster := HomeFurniture3D.surface(Color("e1c396"),HomeFurniture3D.Finish.PLASTER)
	var stone := HomeFurniture3D.surface(Color("826b60"),HomeFurniture3D.Finish.STONE)
	var timber := HomeFurniture3D.wood_mat(Color("633425"))
	var roof_tile := _mat3d(Color("873929"),.76)
	var brick := HomeFurniture3D.surface(Color("a9593b"),HomeFurniture3D.Finish.STONE)
	var door_w := HomeFurniture3D.wood_mat(Color("38554c"),2.)
	var brass := _mat3d(Color(0.92, 0.76, 0.34), 0.24)
	var win_glow := StandardMaterial3D.new()
	win_glow.albedo_color = Color(1.0, 0.92, 0.62)
	win_glow.roughness = 0.2
	win_glow.emission_enabled = true
	win_glow.emission = Color(1.0, 0.82, 0.42)
	win_glow.emission_energy_multiplier = .79
	menu_cottage_window_mats.append(win_glow)

	# 1. Gentle mossy knoll & rustic stone plinth foundation
	HomeFurniture3D.cyl(cot, Vector3(0.0, 0.05, 0.0), 2.45, 2.95, 0.24, VisualPolish.make_organic_mat(Color(0.20, 0.42, 0.25), 1.6, 0.82, 0.96), Vector3.ZERO, 20)
	HomeFurniture3D.box(cot, Vector3(0.0, 0.30, 0.0), Vector3(2.86, 0.34, 2.38), stone)

	# 2. Creamy half-timbered cottage main walls & exposed walnut framing posts!
	HomeFurniture3D.box(cot, Vector3(0.0, 1.16, 0.0), Vector3(2.68, 1.42, 2.20), plaster)
	for sx in [-1.34, 0.0, 1.34]:
		for sz in [-1.10, 1.10]:
			if sx == 0.0 and sz > 0.0:
				continue
			HomeFurniture3D.box(cot, Vector3(sx, 1.16, sz), Vector3(0.14, 1.46, 0.14), timber)
	# Horizontal half-timber beams & diagonal braces
	HomeFurniture3D.box(cot, Vector3(0.0, 1.84, 1.11), Vector3(2.80, 0.12, 0.12), timber)
	HomeFurniture3D.box(cot, Vector3(0.0, 0.50, 1.11), Vector3(2.80, 0.10, 0.12), timber)

	# 3. Sculpted Steeply Pitched Layered Gable Roof + Overhanging Eaves + Shingle Slats!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rw := 1.68
	var rd := 1.46
	var y_eave := 1.78
	var y_ridge := 3.12
	# Front & Back creamy gable wall triangles
	var gl_f := Vector3(-1.34, 1.86, 1.10); var gr_f := Vector3(1.34, 1.86, 1.10); var gt_f := Vector3(0.0, 2.98, 1.10)
	var gl_b := Vector3(-1.34, 1.86, -1.10); var gr_b := Vector3(1.34, 1.86, -1.10); var gt_b := Vector3(0.0, 2.98, -1.10)
	st.add_vertex(gl_f); st.add_vertex(gt_f); st.add_vertex(gr_f)
	st.add_vertex(gr_b); st.add_vertex(gt_b); st.add_vertex(gl_b)
	st.generate_normals()
	var gab_mi := MeshInstance3D.new()
	gab_mi.mesh = st.commit()
	gab_mi.material_override = plaster
	cot.add_child(gab_mi)

	# Left & Right sloped tiled roof slabs with layered eaves!
	var slope_len := Vector2(rw, y_ridge - y_eave).length() + 0.12
	var slope_ang := rad_to_deg(atan2(y_ridge - y_eave, rw))
	for side in [-1.0, 1.0]:
		var rp := Vector3(side * rw * 0.5, (y_eave + y_ridge) * 0.5, 0.0)
		HomeFurniture3D.box(cot, rp, Vector3(slope_len, 0.14, rd * 2.0), roof_tile, Vector3(0.0, 0.0, -side * slope_ang))
		# Each overlapping shingle has a curved lip casting a short shadow.
		var shingle := CraftMesh.new()
		for course in range(7):
			for row in range(10):
				var tile: Color = [Color("a54a33"),Color("b75938"),Color("bd6245"),Color("93412f")][(course*7+row*row+row/3)%4]
				var start := Vector3(side*(course*.302-1.088),.083,(row-4.5)*.288)
				for j in range(6):
					var k := j*PI/6.
					var l := (j+1)*PI/6.
					var a := start+Vector3(0,0,-.142*cos(k))
					var b := start+Vector3(0,0,-.142*cos(l))
					var c := b+Vector3(side*(.309+.061*sin(l)),.046,0.)
					var e := a+Vector3(side*(.309+.061*sin(k)),.046,0.)
					shingle.quad(a,b,c,e,tile,Vector3.UP)
					shingle.quad(e,c,c-Vector3.UP*.048,e-Vector3.UP*.048,tile.darkened(.39),Vector3.RIGHT*side)
		CraftMesh.put(cot,shingle.mesh(),rp).rotation_degrees.z = -side*slope_ang
		# Heavy exposed timber bargeboards along front overhang!
		HomeFurniture3D.box(cot, rp + Vector3(0, -0.04, rd - 0.04), Vector3(slope_len + 0.06, 0.18, 0.10), timber, Vector3(0.0, 0.0, -side * slope_ang))
	# Ridge beam cap
	HomeFurniture3D.box(cot, Vector3(0.0, y_ridge + 0.05, 0.0), Vector3(0.24, 0.18, rd * 2.06), timber)

	# 4. Red-Brick Chimney + Drifting Translucent Smoke Puffs!
	HomeFurniture3D.box(cot, Vector3(0.86, 2.95, -0.45), Vector3(0.44, 1.15, 0.44), brick)
	HomeFurniture3D.box(cot, Vector3(0.86, 3.54, -0.45), Vector3(0.54, 0.10, 0.54), stone)
	var smoke_m := HomeFurniture3D.mat(Color(0.96, 0.94, 0.90), 0.9, 0.0, Color(0.90, 0.88, 0.84), 0.22, 0.34)
	for si in range(5):
		var smi := HomeFurniture3D.sphere(cot, Vector3(0.86, 3.65, -0.45), Vector3(0.24, 0.24, 0.24), smoke_m, 10, 6)
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		menu_cottage_smoke.append({"node": smi, "base": Vector3(0.86, 3.65, -0.45), "phase": float(si) / 5.0})

	# 5. Arched Timber Front Door + Porch Canopy + Swaying Warm Golden Porch Lantern!
	HomeFurniture3D.box(cot, Vector3(0.0, 0.98, 1.12), Vector3(0.66, 1.06, 0.08), door_w)
	HomeFurniture3D.cyl(cot, Vector3(0.0, 1.50, 1.12), 0.33, 0.33, 0.08, door_w, Vector3(90, 0, 0), 16)
	HomeFurniture3D.sphere(cot, Vector3(0.21, 0.98, 1.19), Vector3(0.08, 0.08, 0.08), brass)
	# Brass door furniture, plank reveals, a portlight and a leafy wreath.
	var details := CraftMesh.new()
	for i in range(-2,3):
		var x := i*.123
		var h := sqrt(.312*.312-x*x)+1.051
		CraftMesh.block(cot,Vector3(x,.47+h*.5,1.161),Vector3(.116,h,.035),door_w,.009)
	for sx in [-.345,.345]:
		CraftMesh.block(cot,Vector3(sx,1.,1.16),Vector3(.066,1.1,.114),timber)
	for y in [.679,1.27]:
		CraftMesh.block(cot,Vector3(-.229,y,1.188),Vector3(.172,.046,.036),brass,.009)
	for i in range(32):
		var a := TAU*i/32.
		var n := Vector3(cos(a),sin(a),0)
		var m := Vector3(cos(a+PI/16.),sin(a+PI/16.),0)
		var attic := Vector3(0,2.38,1.156)
		details.tube(attic+n*.274,attic+m*.274,.038,.038,Color("693825"),7)
		if i<16:
			var head := Vector3(0,1.514,1.162)
			details.tube(head+n*.343,head+m*.343,.038,.038,Color("55301d"),7)
		var p := Vector3(0,1.268,1.215)+n*.121
		details.lobe(p,Vector3(.041,.042,.023),Color("47622d") if i%2 else Color("6f984b"),6,4)
		if i%4==0:
			details.lobe(p+Vector3.BACK*.025,Vector3.ONE*.023,Color("d34b2b"),6,4)
	CraftMesh.put(cot,details.mesh())
	# Porch stone step + overhanging timber awning + side timber posts
	CraftMesh.block(cot,Vector3(0,.353,1.427),Vector3(1.18,.194,.542),stone)
	CraftMesh.block(cot,Vector3(0,.218,1.717),Vector3(1.29,.151,.474),stone)
	for d in [-1.,1.]:
		HomeFurniture3D.add_potted_plant(cot,Vector3(.976*d,.179,1.656),.529,Color("ab5538"),Color("527b36"),true)
	HomeFurniture3D.box(cot, Vector3(0.0, 1.88, 1.44), Vector3(1.24, 0.10, 0.68), roof_tile, Vector3(16.0, 0.0, 0.0))
	for sx in [-0.54, 0.54]:
		HomeFurniture3D.box(cot, Vector3(sx, 1.08, 1.66), Vector3(0.09, 1.54, 0.09), timber)
	# Swaying Golden Porch Lantern hanging right under porch awning!
	menu_cottage_lantern = Node3D.new()
	menu_cottage_lantern.position = Vector3(0.42, 1.78, 1.56)
	cot.add_child(menu_cottage_lantern)
	HomeFurniture3D.cyl(menu_cottage_lantern, Vector3(0, -0.07, 0), 0.014, 0.014, 0.14, brass)
	HomeFurniture3D.box(menu_cottage_lantern, Vector3(0, -0.22, 0), Vector3(0.16, 0.22, 0.16), win_glow)
	HomeFurniture3D.cyl(menu_cottage_lantern, Vector3(0, -0.10, 0), 0.02, 0.14, 0.09, timber, Vector3.ZERO, 4)

	# 6. Glowing Warm Multi-Pane Windows + Wooden Flower Boxes + Attic Round Window!
	for sx in [-0.84, 0.84]:
		HomeFurniture3D.box(cot, Vector3(sx, 1.16, 1.12), Vector3(0.56, 0.58, 0.06), win_glow)
		HomeFurniture3D.box(cot, Vector3(sx, 1.16, 1.15), Vector3(0.045, 0.60, 0.04), timber)
		HomeFurniture3D.box(cot, Vector3(sx, 1.16, 1.15), Vector3(0.58, 0.045, 0.04), timber)
		HomeFurniture3D.box(cot, Vector3(sx, 1.46, 1.14), Vector3(0.66, 0.06, 0.08), timber)
		# Window flower box bursting with blossoms!
		HomeFurniture3D.box(cot, Vector3(sx, 0.82, 1.20), Vector3(0.64, 0.14, 0.18), timber)
		var box := CraftMesh.new()
		for j in range(6):
			var bud := Vector3(sx-.246+j*.099,.967+.034*sin(j*4.),1.289)
			box.leaf(bud-Vector3.UP*.085,Vector3(.081,.027,.101),.043,.041,Color("759333"))
			box.leaf(bud-Vector3.UP*.085,Vector3(-.078,.025,.073),.044,.057,Color("426d3e"))
			for i in range(5):
				var t := i*TAU/5.
				box.lobe(bud+Vector3(.04*cos(t),.04*sin(t),0),Vector3.ONE*.031,Color("ffc69c") if j%2 else Color("e26d6a"),6,4)
			box.lobe(bud+Vector3.BACK*.022,Vector3.ONE*.024,Color("ffc55b"),6,4)
		CraftMesh.put(cot,box.mesh())
	# Cute Glowing Round Attic Gable Window!
	HomeFurniture3D.cyl(cot, Vector3(0.0, 2.38, 1.12), 0.26, 0.26, 0.06, win_glow, Vector3(90, 0, 0), 18)
	HomeFurniture3D.box(cot, Vector3(0.0, 2.38, 1.16), Vector3(0.50, 0.04, 0.04), timber)
	HomeFurniture3D.box(cot, Vector3(0.0, 2.38, 1.16), Vector3(0.04, 0.50, 0.04), timber)
	# Side glowing window facing left toward the couple on the bridge!
	HomeFurniture3D.box(cot, Vector3(-1.35, 1.16, 0.0), Vector3(0.06, 0.58, 0.68), win_glow)
	HomeFurniture3D.box(cot, Vector3(-1.38, 1.16, 0.0), Vector3(0.04, 0.60, 0.05), timber)
	HomeFurniture3D.box(cot, Vector3(-1.38, 1.16, 0.0), Vector3(0.04, 0.05, 0.70), timber)

	# 7. Low Split-Rail Wooden Garden Fence + Cobblestone Stepping Path toward Bridge!
	for fside in [-1.0, 1.0]:
		for pi in range(3):
			var fx: float = float(fside) * (1.05 + float(pi) * 0.48)
			HomeFurniture3D.box(cot, Vector3(fx, 0.26, 1.88), Vector3(0.08, 0.48, 0.08), timber)
		HomeFurniture3D.box(cot, Vector3(float(fside) * 1.52, 0.36, 1.88), Vector3(1.12, 0.06, 0.05), timber)
		HomeFurniture3D.box(cot, Vector3(float(fside) * 1.52, 0.20, 1.88), Vector3(1.12, 0.06, 0.05), timber)
	for si in range(4):
		var sz := 1.98 + float(si) * 0.48
		var sx := sin(float(si) * 0.9) * 0.16
		HomeFurniture3D.cyl(cot, Vector3(sx, 0.06, sz), 0.24, 0.27, 0.06, stone, Vector3.ZERO, 10)

	# Warm golden ambient hearth glow radiating from cottage windows & porch!
	menu_cottage_light = OmniLight3D.new()
	menu_cottage_light.light_color = Color(1.0, 0.80, 0.42)
	menu_cottage_light.light_energy = .49
	menu_cottage_light.omni_range = 7.5
	menu_cottage_light.position = Vector3(0.0, 1.45, 1.85)
	cot.add_child(menu_cottage_light)


func _spawn_diorama_tree(parent: Node, pos: Vector3, sc: float, style: String, leaf_col: Color) -> void:
	var tree := Node3D.new()
	tree.position = pos
	tree.scale = Vector3.ONE * sc
	parent.add_child(tree)

	var canopy := Woodland.tree(tree,style == "pine",leaf_col)
	menu_sway_trees.append({"node": canopy, "phase": pos.x * 0.5 + pos.z * 0.3, "amp": 0.028})


func _spawn_diorama_mushroom(parent: Node, pos: Vector3, sc: float) -> void:
	var mushroom := ObstacleBuilder.build_glowing_mushroom(parent,pos,Color("ffc388"))
	mushroom.root.scale = Vector3.ONE*sc
	mushroom.mat.albedo_color = Color("984eae")
	mushroom.mat.emission = Color("903580")
	mushroom.mat.emission_energy_multiplier = .28
	mushroom.light.light_energy = .34*sc


func _spawn_diorama_hedgehog(parent: Node, pos: Vector3) -> void:
	var hh := Node3D.new()
	hh.position = pos
	hh.rotation_degrees = Vector3(0, 29, 0)
	hh.scale = Vector3.ONE * 0.85
	parent.add_child(hh)

	Woodland.hedgehog(hh)


func _spawn_diorama_bench_and_lantern(parent: Node, pos: Vector3) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees = Vector3(0, -34, 0)
	parent.add_child(g)

	var wood := HomeFurniture3D.wood_mat(Color("9c6343"),1.6)
	var iron := _mat3d(Color("252f35"),.42)
	var cap := _mat3d(Color("d8ae65"),.32)
	for i in range(3):
		CraftMesh.block(g,Vector3(0,.38,-.20+.20*i),Vector3(1.82,.083,.186),wood,.022)
		CraftMesh.block(g,Vector3(0,.517+.148*i,-.25-.024*i),Vector3(1.82,.136,.07),wood,.018).rotation.x=-.167
		for d in [-1.,1.]:
			HomeFurniture3D.sphere(g,Vector3(.78*d,.517+.148*i,-.213-.024*i),Vector3(.047,.047,.024),cap)
	for d in [-1.,1.]:
		CraftMesh.block(g,Vector3(.78*d,.602,-.316),Vector3(.072,.59,.064),iron).rotation.x=-.167
		CraftMesh.block(g,Vector3(.78*d,.584,.025),Vector3(.096,.066,.55),wood)
		CraftMesh.block(g,Vector3(.78*d,.492,.204),Vector3(.065,.22,.065),iron)

	for sx in [-0.78, 0.78]:
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.12, 0.38, 0.56)
		leg.mesh = lm; leg.material_override = iron; leg.position = Vector3(sx, 0.19, 0)
		g.add_child(leg)

	# Glowing warm forest lantern beside the bench!
	var lan := Node3D.new()
	lan.position = Vector3(-1.25, 0.0, 0.22)
	g.add_child(lan)
	var lbase := MeshInstance3D.new()
	var lbm := BoxMesh.new()
	lbm.size = Vector3(0.32, 0.08, 0.32)
	lbase.mesh = lbm; lbase.material_override = iron; lbase.position = Vector3(0, 0.04, 0)
	lan.add_child(lbase)
	var lglass := MeshInstance3D.new()
	var lgm := BoxMesh.new()
	lgm.size = Vector3(0.24, 0.34, 0.24)
	lglass.mesh = lgm
	lglass.material_override = _mat3d(Color(1.0, 0.88, 0.48), 0.15, Color(1.0, 0.78, 0.32), 2.2)
	lglass.position = Vector3(0, 0.25, 0)
	lan.add_child(lglass)
	var lcap := MeshInstance3D.new()
	var lcm := CylinderMesh.new()
	lcm.top_radius = 0.02; lcm.bottom_radius = 0.22; lcm.height = 0.16; lcm.radial_segments = 4
	lcap.mesh = lcm; lcap.material_override = iron; lcap.position = Vector3(0, 0.50, 0); lcap.rotation_degrees = Vector3(0, 45, 0)
	lan.add_child(lcap)

	var llight := OmniLight3D.new()
	llight.light_color = Color(1.0, 0.78, 0.36)
	llight.light_energy = .95
	llight.omni_range = 5.5
	llight.position = Vector3(0, 0.40, 0)
	lan.add_child(llight)


func _make_3d_preview_viewport(w: int, h: int, cam_pos: Vector3, look_target: Vector3) -> Dictionary:
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(w, h)
	svc.stretch = true

	var vp := SubViewport.new()
	vp.size = Vector2i(w, h)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(vp)

	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.78, 0.88)
	env.ambient_light_energy = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.96, 0.90)
	sun.light_energy = 1.1
	sun.rotation_degrees = Vector3(-40, -30, 0)
	vp.add_child(sun)

	var cam := Camera3D.new()
	cam.fov = 38.0
	vp.add_child(cam)
	cam.look_at_from_position(cam_pos, look_target, Vector3.UP)

	return {"container": svc, "viewport": vp}


func _make_menu_button(txt: String, is_primary: bool = false) -> Button:
	return GameUI.make_blade_button(txt, is_primary, Vector2(276, 44), 19)


func _show_select_screen() -> void:
	_clear_all()
	SoundFX.play_bgm_theme("forest")

	select_layer = CanvasLayer.new()
	add_child(select_layer)

	# 1. Full-screen Live 3D Twilight Forest Diorama
	select_layer.add_child(_build_menu_diorama_stage())

	# 2. Single-Edge Directional Dark-Pine Vignette Mask (NO rounded box!)
	var grad := Gradient.new()
	grad.set_color(0, Color(0.02, 0.07, 0.09, 0.84))
	grad.set_color(1, Color(0.02, 0.07, 0.09, 0.0))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.0, 0.5)
	gtex.fill_to = Vector2(0.54, 0.5)
	var vig := TextureRect.new()
	vig.texture = gtex
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	select_layer.add_child(vig)

	# 3. Left-Aligned Architectural Menu Stack ("Find U" + Chamfered Blade Buttons)
	var left_box := VBoxContainer.new()
	menu_left_box = left_box
	left_box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	left_box.offset_left = 68
	left_box.offset_right = 410
	left_box.offset_top = -290
	left_box.offset_bottom = 294
	left_box.alignment = BoxContainer.ALIGNMENT_CENTER
	left_box.add_theme_constant_override("separation", 10)
	select_layer.add_child(left_box)

	var logo_wrap := Control.new()
	logo_wrap.custom_minimum_size = Vector2(310, 112)
	left_box.add_child(logo_wrap)

	var title_lbl := Label.new()
	title_lbl.text = "Find U"
	title_lbl.position = Vector2(6, 0)
	title_lbl.add_theme_font_size_override("font_size", 76)
	title_lbl.add_theme_color_override("font_color", Color(0.99, 0.94, 0.78))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.06, 0.07, 0.96))
	title_lbl.add_theme_constant_override("outline_size", 6)
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.06, 0.07, 0.88))
	title_lbl.add_theme_constant_override("shadow_offset_x", 3)
	title_lbl.add_theme_constant_override("shadow_offset_y", 5)
	logo_wrap.add_child(title_lbl)

	var logo_heart := Polygon2D.new()
	logo_heart.polygon = _heart_pts(10.5)
	logo_heart.color = Color(0.99, 0.88, 0.56)
	logo_heart.position = Vector2(258, 22)
	logo_wrap.add_child(logo_heart)

	# Crisp double-hairline botanical brass rule under logo
	var logo_rule := ColorRect.new()
	logo_rule.color = Color(0.96, 0.84, 0.50, 0.72)
	logo_rule.position = Vector2(8, 96)
	logo_rule.size = Vector2(264, 2)
	logo_wrap.add_child(logo_rule)

	var logo_sub := Label.new()
	logo_sub.text = "寻找另一半  ·  微光森林物语"
	logo_sub.position = Vector2(10, 102)
	GameUI.style_floating_label(logo_sub, 13, Color(0.84, 0.90, 0.86, 0.92), 4)
	logo_wrap.add_child(logo_sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 4)
	left_box.add_child(spacer)

	var btn_col := VBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 9)
	left_box.add_child(btn_col)

	var start_btn := _make_menu_button("开始冒险", true)
	start_btn.pressed.connect(func(): _start_level(chosen_role, chosen_level))
	btn_col.add_child(start_btn)

	level_btn = _make_menu_button("选择关卡  ·  第 %d 关" % chosen_level)
	level_btn.pressed.connect(_open_level_modal)
	btn_col.add_child(level_btn)

	role_btn = _make_menu_button("切换角色  ·  %s" % ("男生" if chosen_role == "boy" else "女生"))
	role_btn.pressed.connect(_open_role_modal)
	btn_col.add_child(role_btn)

	var worn_cnt := WardrobeData.get_equipped("boy").size() + WardrobeData.get_equipped("girl").size()
	var ward_txt := ("信物收藏室  ·  已穿戴 %d 件" % worn_cnt) if worn_cnt > 0 else "信物收藏室  ·  典藏换装"
	wardrobe_btn = _make_menu_button(ward_txt)
	wardrobe_btn.pressed.connect(_start_keepsake_room)
	btn_col.add_child(wardrobe_btn)

	minigame_btn = _make_menu_button("小游戏")
	minigame_btn.pressed.connect(_open_minigame_modal)
	btn_col.add_child(minigame_btn)

	var settings_btn := _make_menu_button("游戏设置")
	settings_btn.pressed.connect(func():
		var sui := SettingsUI.open(self, false)
		sui.closed.connect(func():
			_refresh_sound_pill()
			if is_instance_valid(settings_btn):
				settings_btn.grab_focus()
		)
	)
	btn_col.add_child(settings_btn)

	var quit_btn := _make_menu_button("退出游戏")
	quit_btn.pressed.connect(func(): get_tree().quit())
	btn_col.add_child(quit_btn)

	# 4. Bottom-Right Sharp Chamfered Audio Blade (ZERO rounded pill!)
	sound_pill_btn = GameUI.make_blade_button("", false, Vector2(154, 34), 13)
	sound_pill_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	sound_pill_btn.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	sound_pill_btn.grow_vertical = Control.GROW_DIRECTION_BEGIN
	sound_pill_btn.offset_right = -22
	sound_pill_btn.offset_bottom = -18
	sound_pill_btn.pressed.connect(func():
		SoundFX.toggle_mute()
		_refresh_sound_pill()
	)
	select_layer.add_child(sound_pill_btn)
	_refresh_sound_pill()

	# 5. Borderless Floating Label above the clickable 3D Forest Cottage ("点击进入 · 我们的家")!
	menu_cottage_label = Label.new()
	menu_cottage_label.text = "我们的家"
	menu_cottage_label.size = Vector2(270, 34)
	menu_cottage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_cottage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameUI.style_floating_label(menu_cottage_label, 16, Color(1.0, 0.95, 0.78), 5)
	select_layer.add_child(menu_cottage_label)

	start_btn.grab_focus()


func _refresh_sound_pill() -> void:
	if sound_pill_btn and is_instance_valid(sound_pill_btn):
		var m: bool = SoundFX.instance.muted if SoundFX.instance else false
		sound_pill_btn.text = ("已静音 [M]  |  v2.0" if m else "声音开 [M]  |  v2.0")


func _close_modal() -> void:
	preview_models.clear()
	if modal_layer and is_instance_valid(modal_layer):
		modal_layer.queue_free()
		modal_layer = null


func _open_level_modal() -> void:
	_close_modal()
	modal_layer = CanvasLayer.new()
	modal_layer.layer = 30
	add_child(modal_layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.06, 0.08, 0.78)
	modal_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(620, 565)
	card.add_theme_stylebox_override("panel", GameUI.make_chamfer_panel_style(
		Color(0.06, 0.12, 0.14, 0.97), Color(0.88, 0.78, 0.50, 0.95), 14, 22
	))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "选择章节关卡"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameUI.style_floating_label(hdr, 26, Color(0.99, 0.94, 0.78), 4)
	vb.add_child(hdr)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.88, 0.78, 0.50, 0.42)
	vb.add_child(rule)

	var levels := [
		{"id": 1, "name": "第 1 关：微光蘑菇森林", "desc": "点亮发光蘑菇与音符石阶，拾取信物并跨过小溪重逢"},
		{"id": 2, "name": "第 2 关：萤火环林（小跳蛙）", "desc": "由外圈绕进森林中心，吓跑胆小鬼最怕的小跳蛙"},
		{"id": 3, "name": "第 3 关：炽热秋枫林（藏青盐咸奶绿）", "desc": "躲避火焰寻找TA最爱的藏青盐咸奶绿，在长凳上悄悄挪过去哄TA开心"},
		{"id": 4, "name": "第 4 关：云巅飞瀑（大鹈鹕大追击）", "desc": "离开森林纵身跃下悬崖瀑布，赶在TA气鼓鼓前追上大鹈鹕"},
		{"id": 5, "name": "第 5 关：微光拼豆屋（手作重逢）", "desc": "在温暖手作小店拼出TA的像素头像，顶住算术突袭熨烫赠礼"},
		{"id": 6, "name": "第 6 关：微光甜品夜（五件套手作晚餐）", "desc": "亲手制作唐沫清柠、馥苏、双拼绵绵冰与小雏菊开心果巴斯克共进晚餐"},
		{"id": 7, "name": "第 7 关：沸腾鸳鸯锅（鹿茸菇帽）", "desc": "畅游巨型太极鸳鸯锅，戴上鹿茸菇帽躲避天降漏勺，飞跃隔板与TA重逢"},
		{"id": 8, "name": "第 8 关：键帽大营救（突破次元壁）", "desc": "在巨型 3D 机械键盘上跑跳踩键，操控显示器里的 2D 像素 TA 闯关破屏重逢"},
	]

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(564, 412)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	var list_vb := VBoxContainer.new()
	list_vb.add_theme_constant_override("separation", 10)
	list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list_vb)

	var first_focus: Button = null
	for lv in levels:
		var lid: int = lv["id"]
		var is_cur := (lid == chosen_level)
		var star := "   ◆ 已通关" if cleared_levels.get(lid, false) else ""
		var row_btn := GameUI.make_blade_button(
			"%s%s\n%s" % [lv["name"], star, lv["desc"]],
			is_cur, Vector2(540, 66), 15
		)
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_btn.pressed.connect(func():
			chosen_level = lid
			if level_btn and is_instance_valid(level_btn):
				level_btn.text = "选择关卡  ·  第 %d 关" % chosen_level
			_close_modal()
			_start_level(chosen_role, chosen_level)
		)
		list_vb.add_child(row_btn)
		if is_cur or first_focus == null:
			first_focus = row_btn

	var close_btn := _make_menu_button("返回主菜单")
	close_btn.custom_minimum_size = Vector2(180, 42)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func():
		_close_modal()
		if level_btn and is_instance_valid(level_btn):
			level_btn.grab_focus()
	)
	vb.add_child(close_btn)
	if first_focus:
		first_focus.grab_focus()


func _open_minigame_modal() -> void:
	_close_modal()
	modal_layer = CanvasLayer.new()
	modal_layer.layer = 30
	add_child(modal_layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.06, 0.08, 0.78)
	modal_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(600, 348)
	card.add_theme_stylebox_override("panel", GameUI.make_chamfer_panel_style(
		Color(0.06, 0.12, 0.14, 0.97), Color(0.88, 0.78, 0.50, 0.95), 14, 26
	))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "独立小游戏"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameUI.style_floating_label(hdr, 27, Color(0.99, 0.94, 0.78), 4)
	vb.add_child(hdr)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.88, 0.78, 0.50, 0.42)
	vb.add_child(rule)

	var best_tag := "   ◆ 最佳纪录 %.1fs" % dodge_best_time if dodge_best_time > 0.0 else ""
	var dodge_btn := GameUI.make_blade_button(
		"极速躲避（星光林地生存）%s\n在不断涌现的障碍物与陨石间灵活走位、冲刺闪避，挑战最长坚持时间" % best_tag,
		false, Vector2(540, 74), 15
	)
	dodge_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	dodge_btn.pressed.connect(func():
		_close_modal()
		_start_dodge_minigame(chosen_role)
	)
	vb.add_child(dodge_btn)

	var squishy_entry := GameUI.make_blade_button(
		"脆皮捏捏屋（沉浸式白蜡 ASMR 解压）\n捏碎男女主角团子表面的酥脆白蜡外壳，享受纯享 ASMR 揉捏与随时重蘸白蜡",
		true, Vector2(540, 74), 15
	)
	squishy_entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
	squishy_entry.pressed.connect(func():
		_close_modal()
		_start_squishy_minigame(chosen_role)
	)
	vb.add_child(squishy_entry)

	var close_btn := _make_menu_button("返回主菜单")
	close_btn.custom_minimum_size = Vector2(180, 42)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func():
		_close_modal()
		if minigame_btn and is_instance_valid(minigame_btn):
			minigame_btn.grab_focus()
	)
	vb.add_child(close_btn)
	dodge_btn.grab_focus()


func _open_role_modal() -> void:
	_close_modal()
	modal_layer = CanvasLayer.new()
	modal_layer.layer = 30
	add_child(modal_layer)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.06, 0.08, 0.78)
	modal_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_layer.add_child(center)

	# Single Chamfered Stage Folio — NO nested inner cards! (impeccable craft-floor)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(690, 475)
	card.add_theme_stylebox_override("panel", GameUI.make_chamfer_panel_style(
		Color(0.06, 0.12, 0.14, 0.97), Color(0.88, 0.78, 0.50, 0.95), 14, 26
	))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var hdr := Label.new()
	hdr.text = "选择出发角色"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameUI.style_floating_label(hdr, 27, Color(0.99, 0.94, 0.78), 4)
	vb.add_child(hdr)

	var top_rule := ColorRect.new()
	top_rule.custom_minimum_size = Vector2(0, 1)
	top_rule.color = Color(0.88, 0.78, 0.50, 0.42)
	vb.add_child(top_rule)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 24)
	vb.add_child(hbox)

	var boy_col := _make_role_stage("boy", "扮演男生", "寻觅目标：女生", "蓬松短发 · 透明方框眼镜 · 双叶卫衣", Color(0.56, 0.86, 1.0))
	hbox.add_child(boy_col["root"])

	# Architectural vertical brass divider instead of nested card boxes
	var v_div := ColorRect.new()
	v_div.custom_minimum_size = Vector2(1, 290)
	v_div.color = Color(0.88, 0.78, 0.50, 0.34)
	hbox.add_child(v_div)

	var girl_col := _make_role_stage("girl", "扮演女生", "寻觅目标：男生", "低双马尾 · 金丝眼镜 · 蓝白连帽外套", Color(1.0, 0.72, 0.84))
	hbox.add_child(girl_col["root"])

	var close_btn := _make_menu_button("返回主菜单")
	close_btn.custom_minimum_size = Vector2(180, 42)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func():
		_close_modal()
		if role_btn and is_instance_valid(role_btn):
			role_btn.grab_focus()
	)
	vb.add_child(close_btn)

	if chosen_role == "boy":
		boy_col["btn"].grab_focus()
	else:
		girl_col["btn"].grab_focus()


func _make_role_stage(role: String, title_txt: String, target_txt: String, desc_txt: String, accent: Color) -> Dictionary:
	var vb := VBoxContainer.new()
	vb.custom_minimum_size = Vector2(285, 315)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 8)
	var is_cur := (role == chosen_role)

	var p3d := _make_3d_preview_viewport(210, 195, Vector3(0, 1.35, 3.6), Vector3(0, 1.05, 0))
	p3d["container"].size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var model := Chibi3D.create(role)
	p3d["viewport"].add_child(model)
	preview_models.append(model)
	vb.add_child(p3d["container"])

	var btn := GameUI.make_blade_button(title_txt + ("  ◆ 当前" if is_cur else ""), is_cur, Vector2(228, 42), 18)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(func():
		chosen_role = role
		_save_progress(0)
		if role_btn and is_instance_valid(role_btn):
			role_btn.text = "切换角色  ·  %s" % ("男生" if chosen_role == "boy" else "女生")
		_close_modal()
		if role_btn and is_instance_valid(role_btn):
			role_btn.grab_focus()
	)
	vb.add_child(btn)

	var tgt := Label.new()
	tgt.text = target_txt
	tgt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameUI.style_floating_label(tgt, 15, accent, 3)
	vb.add_child(tgt)

	var desc := Label.new()
	desc.text = desc_txt
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameUI.style_floating_label(desc, 12, Color(0.84, 0.88, 0.88), 3)
	vb.add_child(desc)

	return {"root": vb, "btn": btn}


func _start_level(role: String, lvl_num: int) -> void:
	_clear_all()
	chosen_role = role
	chosen_level = lvl_num
	if lvl_num <= 2:
		SoundFX.play_bgm_theme("forest")
	elif lvl_num <= 4:
		SoundFX.play_bgm_theme("chase")
	elif lvl_num <= 6:
		SoundFX.play_bgm_theme("cozy_craft")
	elif lvl_num == 7:
		SoundFX.play_bgm_theme("hotpot_festive")
	else:
		SoundFX.play_bgm_theme("retro_8bit")
	if lvl_num == 1:
		current_level = Level1Scene.new()
	elif lvl_num == 2:
		current_level = Level2Scene.new()
	elif lvl_num == 3:
		current_level = Level3Scene.new()
	elif lvl_num == 4:
		current_level = Level4Scene.new()
	elif lvl_num == 5:
		current_level = Level5Scene.new()
	elif lvl_num == 6:
		current_level = Level6Scene.new()
	elif lvl_num == 7:
		current_level = Level7Scene.new()
	else:
		current_level = Level8Scene.new()
	current_level.init_role(role)
	current_level.level_cleared.connect(_on_level_cleared)
	current_level.back_to_select.connect(_show_select_screen)
	current_level.restart_level.connect(func(): _start_level(role, lvl_num))
	add_child(current_level)


func _start_dodge_minigame(role: String) -> void:
	_clear_all()
	SoundFX.play_bgm_theme("chase")
	chosen_role = role
	var mg := MinigameDodgeScene.new()
	mg.init_role(role, dodge_best_time)
	mg.record_updated.connect(func(new_best: float):
		if new_best > dodge_best_time:
			dodge_best_time = new_best
			_save_progress(0)
	)
	mg.back_to_select.connect(_show_select_screen)
	mg.restart_level.connect(func(): _start_dodge_minigame(role))
	current_level = mg
	add_child(current_level)


func _start_squishy_minigame(role: String) -> void:
	_clear_all()
	chosen_role = role
	var sq := SquishyMiniGameScene.new()
	sq.init_role(role)
	sq.back_to_select.connect(_show_select_screen)
	sq.restart_level.connect(func(): _start_squishy_minigame(role))
	current_level = sq
	add_child(current_level)


func _start_keepsake_room() -> void:
	_clear_all()
	SoundFX.play_bgm_theme("cozy_craft")
	var room := KeepsakeRoomScene.new()
	room.init_room(chosen_role, cleared_levels)
	room.back_to_select.connect(_show_select_screen)
	current_level = room
	add_child(current_level)


func _heart_pts(sz: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(24):
		var a := float(i) / 24.0 * TAU
		var hx := 16.0 * pow(sin(a), 3.0)
		var hy := -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))
		pts.append(Vector2(hx, hy) * (sz / 16.0))
	return pts


func _on_level_cleared(stats: Dictionary) -> void:
	preview_models.clear()
	rising_hearts.clear()
	var lvl_num: int = stats.get("level", 1)
	_save_progress(lvl_num)

	victory_layer = CanvasLayer.new()
	victory_layer.layer = 100
	add_child(victory_layer)

	# Hide any in-level HUD CanvasLayers so nothing can block or overlap the victory screen
	if current_level and is_instance_valid(current_level):
		for child in current_level.get_children():
			if child is CanvasLayer:
				child.visible = false

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.06, 0.10, 0.14, 0.82)
	victory_layer.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	victory_layer.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(690, 565)
	card.pivot_offset = Vector2(345, 282)
	card.scale = Vector2(0.88, 0.88)
	card.modulate.a = 0.0
	card.add_theme_stylebox_override("panel", GameUI.make_chamfer_panel_style(
		Color(0.06, 0.13, 0.15, 0.98), Color(0.98, 0.86, 0.54, 0.96), 16, 26
	))
	center.add_child(card)
	var tw_card := create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw_card.tween_property(card, "scale", Vector2.ONE, 0.42)
	tw_card.tween_property(card, "modulate:a", 1.0, 0.28)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var title := Label.new()
	if lvl_num == 8:
		title.text = "第 8 关达成  ·  突破次元壁重逢"
	elif lvl_num == 7:
		title.text = "第 7 关达成  ·  沸腾鸳鸯锅重逢"
	elif lvl_num == 6:
		title.text = "第 6 关达成  ·  微光甜品夜"
	elif lvl_num == 5:
		title.text = "第 5 关达成  ·  手作重逢"
	elif lvl_num == 4:
		title.text = "第 4 关达成  ·  碧潭重逢"
	else:
		title.text = "第 %d 关达成  ·  林间重逢" % lvl_num
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameUI.style_floating_label(title, 32, Color(1.0, 0.94, 0.80), 5)
	vb.add_child(title)

	var stage := Control.new()
	stage.custom_minimum_size = Vector2(460, 310)
	stage.clip_contents = true
	vb.add_child(stage)

	var hearts_holder := Control.new()
	hearts_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.add_child(hearts_holder)

	var rng := RandomNumberGenerator.new()
	rng.seed = 5201314
	var heart_colors := [
		Color(1.0, 0.42, 0.62),
		Color(1.0, 0.58, 0.76),
		Color(1.0, 0.84, 0.48),
		Color(1.0, 0.72, 0.84),
	]
	for i in range(18):
		var h := Polygon2D.new()
		h.polygon = _heart_pts(rng.randf_range(11.0, 24.0))
		h.color = heart_colors[i % heart_colors.size()]
		var bx := rng.randf_range(35.0, 425.0)
		var by := rng.randf_range(10.0, 310.0)
		h.position = Vector2(bx, by)
		hearts_holder.add_child(h)
		rising_hearts.append({
			"node": h,
			"base_x": bx,
			"speed": rng.randf_range(36.0, 74.0),
			"phase": rng.randf_range(0.0, TAU),
		})

	var v3d := _make_3d_preview_viewport(460, 310, Vector3(0, 1.40, 4.9), Vector3(0, 1.05, 0))
	v3d["container"].set_anchors_preset(Control.PRESET_FULL_RECT)

	var boy_m := Chibi3D.create("boy")
	boy_m.position = Vector3(-0.60, 0, 0)
	boy_m.rotation.y = 0.22
	v3d["viewport"].add_child(boy_m)
	preview_models.append(boy_m)

	var girl_m := Chibi3D.create("girl")
	girl_m.position = Vector3(0.60, 0, 0)
	girl_m.rotation.y = -0.22
	v3d["viewport"].add_child(girl_m)
	preview_models.append(girl_m)

	if lvl_num == 7 and bool(stats.get("keepsake", true)):
		if stats.get("role", "boy") == "boy":
			boy_m.equip_deer_mushroom_hat()
		else:
			girl_m.equip_deer_mushroom_hat()

	# Mossy brass presentation plinth under the reunited couple + rotating chapter keepsake!
	var plinth := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 1.38; pm.bottom_radius = 1.48; pm.height = 0.14; pm.radial_segments = 28
	plinth.mesh = pm
	plinth.position = Vector3(0.0, -0.07, 0.0)
	plinth.material_override = _mat3d(Color(0.16, 0.36, 0.28), 0.72)
	v3d["viewport"].add_child(plinth)

	var keep_map := {
		1: "glow_mushroom", 2: "bamboo_leaf", 3: "milk_tea", 4: "pelican_pin",
		5: "perler_charm", 6: "basque_crown", 7: "deer_mushroom_hat", 8: "keycap_charm"
	}
	var kid := str(keep_map.get(lvl_num, ""))
	if kid != "" and (lvl_num != 7):
		var k_show := Keepsake3D.create_static_model(kid, false, stats.get("role", "boy"))
		k_show.position = Vector3(0.0, 2.02, -0.10)
		k_show.scale = Vector3.ONE * 0.56
		var vp3d: SubViewport = v3d["viewport"]
		vp3d.add_child(k_show)
		var tw_k := vp3d.create_tween().set_loops()
		tw_k.tween_property(k_show, "rotation:y", TAU, 4.2).from(0.0)

	stage.add_child(v3d["container"])

	var line := Label.new()
	if lvl_num == 8:
		line.text = "旗杆冲破屏幕的那一刻超酷！还好你在机械键盘下面稳稳接住我啦，整块粉色爱心 RGB 也太浪漫了~"
	elif lvl_num == 7:
		line.text = str(stats.get("mood_quote", "差点被巨型漏勺当成丸子捞走啦！还好头顶的鹿茸菇帽超可爱，终于在清汤里抱到你啦~"))
	elif lvl_num == 6:
		line.text = str(stats.get("mood_quote", "五件套甜品香气四溢，暖黄灯光下与TA共进最甜蜜的深夜晚餐！"))
	elif lvl_num == 5:
		line.text = str(stats.get("mood_quote", "推开风铃门收下亲手烫好的像素拼豆，温暖的微光洒满整间小店！"))
	elif lvl_num == 4:
		line.text = str(stats.get("mood_quote", "穿过云巅飞瀑，终于在山脚碧潭再次牵住你的手啦！"))
	elif lvl_num == 3:
		line.text = "喝到最爱的藏青盐咸奶绿，TA 终于破涕为笑原谅你啦！快一起走出森林吧！"
	elif lvl_num == 2:
		line.text = "小跳蛙全部被赶跑啦！有你在身边，黑漆漆的森林一点也不怕了~"
	else:
		line.text = (
			"终于找到你啦！这片森林的雾好大，还好有发光蘑菇指引我。"
			if stats["role"] == "boy"
			else "终于找到你啦！森林里的花花草草都在帮我指路呢。"
		)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", 18)
	line.add_theme_color_override("font_color", Color(1.0, 0.97, 0.92))
	vb.add_child(line)

	var stat_lbl := Label.new()
	if lvl_num == 8:
		stat_lbl.text = "总用时 %.1f 秒   |   踩键次数 %d 次   |   像素金币 %d 枚   |   2D 存档重生 %d 次" % [
			float(stats.get("time", 0.0)),
			int(stats.get("key_stomps", 0)),
			int(stats.get("coins", 0)),
			int(stats.get("respawns", 0))
		]
	elif lvl_num == 7:
		stat_lbl.text = "总用时 %.1f 秒   |   专属信物：鹿茸菇帽（%s）   |   被捞起 %d 次   |   麻辣爆表 %d 次" % [
			float(stats.get("time", 0.0)),
			"已佩戴" if bool(stats.get("keepsake", true)) else "未拾取",
			int(stats.get("ladle_catches", 0)),
			int(stats.get("spicy_bursts", 0))
		]
	elif lvl_num == 6:
		stat_lbl.text = "制作耗时 %.1f 秒   |   甜品精致度 %d%%   |   TA 态度：%s" % [
			float(stats.get("time", 0.0)),
			int(stats.get("craft_score", 100)),
			str(stats.get("mood_name", "星星眼超心动"))
		]
	elif lvl_num == 5:
		stat_lbl.text = "总用时 %.1f 秒   |   算术答对 %d 题 / 震板 %d 次   |   TA 态度：%s" % [
			float(stats.get("time", 0.0)),
			int(stats.get("quiz_right", 0)),
			int(stats.get("quiz_wrong", 0)),
			str(stats.get("mood_name", "惊喜心动"))
		]
	elif lvl_num == 4:
		stat_lbl.text = "下落用时 %.1f 秒   |   碰撞障碍 %d 次   |   加速水环 %d 个   |   TA 心情：%s" % [
			float(stats.get("time", 0.0)),
			int(stats.get("hits", 0)),
			int(stats.get("rings", 0)),
			str(stats.get("mood_name", "超开心"))
		]
	elif lvl_num == 3:
		stat_lbl.text = "点亮蘑菇 %d/4   |   藏青盐咸奶绿：已送达   |   被烤黑次数：%d 次" % [
			stats["mushrooms"],
			stats.get("burns", 0)
		]
	elif lvl_num == 2:
		stat_lbl.text = "点亮蘑菇 %d/5   |   赶跑小跳蛙 %d/6   |   专属信物：%s" % [
			stats["mushrooms"],
			stats.get("frogs", 6),
			"已拾取" if stats["keepsake"] else "未拾取"
		]
	else:
		stat_lbl.text = "点亮蘑菇 %d/4   |   专属信物：%s   |   小刺猬彩蛋：%s" % [
			stats["mushrooms"],
			"已拾取" if stats["keepsake"] else "未拾取",
			"已触发" if stats.get("egg", false) else "未触发"
		]
	stat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stat_lbl.add_theme_font_size_override("font_size", 15)
	stat_lbl.add_theme_color_override("font_color", Color(0.80, 0.88, 0.90))
	vb.add_child(stat_lbl)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 20)
	vb.add_child(btns)

	var focus_target: Button = null
	if lvl_num < 8:
		var next_btn := _make_menu_button("前往第 %d 关" % (lvl_num + 1), true)
		next_btn.custom_minimum_size = Vector2(184, 46)
		next_btn.add_theme_font_size_override("font_size", 18)
		next_btn.pressed.connect(func(): _start_level(stats["role"], lvl_num + 1))
		btns.add_child(next_btn)
		focus_target = next_btn
	else:
		var home_btn := _make_menu_button("回到我们的家", true)
		home_btn.custom_minimum_size = Vector2(184, 46)
		home_btn.add_theme_font_size_override("font_size", 18)
		home_btn.pressed.connect(_start_home_scene)
		btns.add_child(home_btn)
		focus_target = home_btn

	var replay_btn := _make_menu_button("返回主菜单", false)
	replay_btn.custom_minimum_size = Vector2(164, 46)
	replay_btn.add_theme_font_size_override("font_size", 18)
	replay_btn.pressed.connect(_show_select_screen)
	btns.add_child(replay_btn)
	if focus_target == null:
		focus_target = replay_btn

	var quit_btn := _make_menu_button("退出游戏")
	quit_btn.custom_minimum_size = Vector2(144, 46)
	quit_btn.add_theme_font_size_override("font_size", 18)
	quit_btn.pressed.connect(func(): get_tree().quit())
	btns.add_child(quit_btn)
	focus_target.grab_focus()


func _clear_all() -> void:
	_close_modal()
	SoundFX.set_bgm_suppressed(false)
	SoundFX.stop_waterfall_ambient()
	SoundFX.stop_hotpot_ambient()
	menu_couple.clear()
	menu_fireflies.clear()
	menu_hearts_3d.clear()
	menu_sway_trees.clear()
	preview_models.clear()
	rising_hearts.clear()
	menu_cottage_window_mats.clear()
	menu_cottage_smoke.clear()
	menu_diorama_dog = null
	menu_diorama_vp = null
	menu_diorama_cam = null
	menu_left_box = null
	menu_cottage_node = null
	menu_cottage_light = null
	menu_cottage_lantern = null
	menu_cottage_label = null
	menu_cottage_hovered = false
	menu_cottage_hover_blend = 0.0
	is_entering_home = false
	enter_home_fade = null
	_ensure_cursor_visible()
	if select_layer and is_instance_valid(select_layer):
		select_layer.queue_free()
		select_layer = null
	if victory_layer and is_instance_valid(victory_layer):
		victory_layer.queue_free()
		victory_layer = null
	if current_level and is_instance_valid(current_level):
		current_level.queue_free()
		current_level = null
