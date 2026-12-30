extends Node3D
class_name Level8Scene

## Level 8: Keycap Rescue (键帽大营救 · 突破次元壁)
## Cross-dimensional dual-space stage:
##  - Foreground 3D sculpted 75% PBT custom mechanical keyboard on a warm twilight walnut desk
##    (complete with banker's lamp, coiled braided USB-C cable, ceramic mug & ergonomic mouse).
##  - Background giant 16:9 3D monitor live-rendering RetroPlatformer2D via SubViewport + ViewportTexture.
##  - 3D Chibi protagonist runs & jumps to physically stomp oversized hero keys (←, →, SPACE, ★),
##    guiding 2D pixel TA through a 3-segment retro Mario-style course.
##  - Finale: 2D pixel flagpole rockets UP through the 3D monitor bezel as a real 3D flagpole with
##    bursting pixel shards; TA transforms from 2D pixels into full 3D Chibi3D descending in gentle
##    slow-motion onto the keyboard where protagonist catches TA, lighting up a giant pink RGB heart!

signal level_cleared(stats: Dictionary)
signal back_to_select
signal restart_level

const KEY_TOP_Y := 0.64
const DECK_MIN_X := -5.85
const DECK_MAX_X := 5.85
const DECK_MIN_Z := 0.42
const DECK_MAX_Z := 4.78

const MONITOR_Z := -2.68
const MONITOR_W := 12.80
const MONITOR_H := 7.20
const MONITOR_CENTER_Y := 5.25
const MONITOR_TOP_Y := MONITOR_CENTER_Y + MONITOR_H * 0.5 + 0.36

var player_role: String = "boy"
var partner_role: String = "girl"

var phase: String = "playing" # playing | breakout_buildup | catch_fall | reunion | cleared
var elapsed_time: float = 0.0
var key_stomps: int = 0
var clock: float = 0.0
var is_settings_open: bool = false

var cam: Camera3D
var cam_base_pos := Vector3(0.0, 6.65, 14.40)
var cam_base_look := Vector3(0.0, 3.55, 0.35)
var cam_cur_pos := Vector3(0.0, 6.65, 14.40)
var cam_cur_look := Vector3(0.0, 3.55, 0.35)
var cam_cur_fov := 49.0

# 2D SubViewport + RetroPlatformer2D
var retro_vp: SubViewport
var retro_2d: RetroPlatformer2D
var screen_light: OmniLight3D

# 3D Characters
var player_model: Chibi3D
var partner_model: Chibi3D = null
var p_pos: Vector3 = Vector3(1.05, KEY_TOP_Y, 3.30)
var p_vel: Vector3 = Vector3.ZERO
var p_yaw: float = PI
var p_grounded: bool = true
var p_step_cd: float = 0.0
var current_key_idx: int = -1
var held_key_idx: int = -1
var heart_hold_cd: float = 0.0
var left_key_idx: int = -1
var right_key_idx: int = -1

# Mechanical Keyboard Data
var keycaps: Array[Dictionary] = [] # {node, top_mat, led_mat, base_y, y, vy, x, z, w, d, row, col, action, base_col, led_col, flash, heart_cell}
var underglow_mat: StandardMaterial3D
var rgb_wave_t: float = -10.0
var spark_flash_t: float = 0.0

# Ambient animated props
var steam_wisps: Array[Dictionary] = []
var dust_motes: Array[Dictionary] = []

# Breakout & Slow-Mo Catch Finale objects
var breakout_flag_node: Node3D = null
var breakout_flag_cloth: MeshInstance3D = null
var breakout_flag_target_y: float = 12.1
var pixel_shards: Array[Dictionary] = []
var catch_ring_node: Node3D = null
var catch_beacon_node: MeshInstance3D = null
var catch_ring_mat: StandardMaterial3D = null
var catch_beacon_mat: StandardMaterial3D = null
var catch_target_xz := Vector2(0.0, 2.70)
var fall_start_pos := Vector3(0.0, 8.95, -2.35)
var fall_t: float = 0.0
var fall_duration: float = 2.85
var catch_caught: bool = false
var reunion_t: float = 0.0
var reunion_hearts: Array[Dictionary] = []
var heart_rgb_blend: float = 0.0
var screen_flash_t: float = 0.0
var screen_flash_col := Color(0.45, 0.82, 1.0)

# UI References
var ui_layer: CanvasLayer
var hud_label: Label
var hint_label: Label
var toast_panel: Control
var toast_label: Label
var toast_timer: float = 0.0
var catch_banner: Label


func init_role(role: String) -> void:
	player_role = role
	partner_role = "girl" if role == "boy" else "boy"


func _ready() -> void:
	_setup_environment()
	_build_study_desk_and_props()
	_build_monitor_and_subviewport()
	_build_mechanical_keyboard()
	_build_coiled_usb_cable()
	_spawn_player()
	_build_catch_ring()
	_build_hud()
	_show_toast("TA 被吸进电脑里的横版游戏啦！按住 Space 踩在 ←/→ 键上持续移动（松开即停），起跳后空中按左右键可轻松越障！", 6.2)
	_refresh_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if not is_settings_open:
				is_settings_open = true
				var sui := SettingsUI.open(self, true)
				sui.tree_exited.connect(func(): is_settings_open = false)
			get_viewport().set_input_as_handled()


func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.06, 0.09, 0.16)
	smat.sky_horizon_color = Color(0.15, 0.16, 0.24)
	smat.ground_bottom_color = Color(0.06, 0.05, 0.07)
	smat.ground_horizon_color = Color(0.12, 0.11, 0.16)
	sky.sky_material = smat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.40, 0.50)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Warm overhead study key light
	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.89, 0.72)
	key_light.light_energy = .51
	CraftMesh.stage_shadows(key_light,33.)
	key_light.rotation_degrees = Vector3(-48, -28, 0)
	add_child(key_light)

	# Cool evening window rim fill from right-back (warm/cool dual light contrast!)
	var rim_light := DirectionalLight3D.new()
	rim_light.light_color = Color(0.42, 0.68, 0.98)
	rim_light.light_energy = 0.36
	rim_light.rotation_degrees = Vector3(-30, 145, 0)
	add_child(rim_light)

	# Warm desk lamp spot pool lighting left side of keyboard & walnut grain (balanced so PBT never clips white!)
	var lamp_spot := SpotLight3D.new()
	lamp_spot.light_color = Color(1.0, 0.80, 0.46)
	lamp_spot.light_energy = .62
	lamp_spot.spot_range = 18.0
	lamp_spot.spot_angle = 52.0
	lamp_spot.spot_attenuation = 1.25
	lamp_spot.position = Vector3(-7.6, 4.9, 1.3)
	lamp_spot.look_at_from_position(Vector3(-7.6, 4.9, 1.3), Vector3(-1.8, 0.5, 2.5), Vector3.UP)
	add_child(lamp_spot)

	# Cool screen bounce onto upper keycaps & desk mat
	screen_light = OmniLight3D.new()
	screen_light.light_color = Color(0.45, 0.82, 1.0)
	screen_light.light_energy = .31
	screen_light.omni_range = 13.0
	screen_light.position = Vector3(0.0, 4.4, -0.4)
	add_child(screen_light)

	cam = Camera3D.new()
	cam.fov = cam_cur_fov
	cam.near = 0.15
	cam.far = 90.0
	add_child(cam)
	cam.look_at_from_position(cam_cur_pos, cam_cur_look, Vector3.UP)


func _mat(col: Color, rough: float = 0.65, metal: float = 0.0, emit_col: Color = Color.BLACK, emit_e: float = 0.0, alpha: float = 1.0, pre_enable_emit: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.42 if rough < 0.35 else 0.16
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit_e > 0.0 or pre_enable_emit:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m


# ==============================================================================
# PROCEDURAL HIGH-CRAFT 3D GEOMETRY HELPERS (ZERO LAZY PRIMITIVES!)
# ==============================================================================
func _make_pbt_keycap_mesh(w: float, d: float, h: float) -> ArrayMesh:
	## Sculpted trapezoidal PBT mechanical keycap with beveled top rim & concave fingertip dish!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var bx := w * 0.5
	var bz := d * 0.5
	var bevel := minf(0.11, minf(w, d) * 0.14)
	var tx := bx - bevel
	var tz := bz - bevel
	var rim_y := h
	var dish_depth := 0.015

	# Bottom corners (CCW when viewed from +Y: BL -> BR -> FR -> FL -> Wait: check XZ winding!)
	# In Godot right-handed (+X right, +Y up, +Z toward viewer):
	# Looking from +Y down: (-X,-Z)=TL, (+X,-Z)=TR, (+X,+Z)=BR, (-X,+Z)=BL.
	# Counter-clockwise from +Y is TL -> BL -> BR -> TR.
	# So outward side wall from bottom edge (b0 -> b1 in CCW from +Y) to top (t0 -> t1):
	# cross(b1 - b0, t0 - b0) points OUTWARD! Let's verify:
	# Front face (+Z): b0=(-bx,+bz), b1=(+bx,+bz), t0=(-tx,+tz,h).
	# e1 = b1 - b0 = (+2bx, 0, 0); e2 = t0 - b0 = (+bevel, +h, -bevel).
	# cross(e1, e2) = (0, +2bx*bevel, +2bx*h) -> +Z & +Y OUTWARD! Exact!
	# Wait: Godot front-face winding is CLOCKWISE when looking at the outside of a triangle!
	# Wait: Let's verify Godot 4 SurfaceTool winding!
	# In Godot / Vulkan / OpenGL: FRONT FACE is CLOCKWISE in Godot (Engine reverses standard OGL)!
	# WAIT: Check Chibi3D / Keepsake3D verified winding:
	# In Keepsake3D verified outward XZ wall: st.add_vertex(a0); st.add_vertex(b1); st.add_vertex(b0) where a advances CW from +Y!
	# Let's check cross product directly: for a triangle (v0, v1, v2), Godot's front face normal is (v2 - v0).cross(v1 - v0) OR (v1 - v0).cross(v2 - v0)?
	# Godot doc: front faces are CLOCKWISE -> looking at front face from outside, v0 -> v1 -> v2 goes CLOCKWISE!
	# Let's verify on Front face (+Z, looking from +Z toward -Z):
	# Left-bottom=(-bx,0,+bz), Right-bottom=(+bx,0,+bz), Right-top=(+tx,h,+tz), Left-top=(-tx,h,+tz).
	# Looking from +Z: Left-bottom -> Left-top -> Right-top -> Right-bottom is CLOCKWISE!
	# Therefore triangles (LB, LT, RT) and (LB, RT, RB) face +Z OUTWARD!
	var b_fl := Vector3(-bx, 0.0, bz)
	var b_fr := Vector3(bx, 0.0, bz)
	var b_br := Vector3(bx, 0.0, -bz)
	var b_bl := Vector3(-bx, 0.0, -bz)

	var m_fl := Vector3(-tx - 0.015, rim_y - 0.03, tz + 0.015)
	var m_fr := Vector3(tx + 0.015, rim_y - 0.03, tz + 0.015)
	var m_br := Vector3(tx + 0.015, rim_y - 0.03, -tz - 0.015)
	var m_bl := Vector3(-tx - 0.015, rim_y - 0.03, -tz - 0.015)

	var t_fl := Vector3(-tx, rim_y, tz)
	var t_fr := Vector3(tx, rim_y, tz)
	var t_br := Vector3(tx, rim_y, -tz)
	var t_bl := Vector3(-tx, rim_y, -tz)

	var add_quad_cw := func(lb: Vector3, lt: Vector3, rt: Vector3, rb: Vector3):
		st.add_vertex(lb); st.add_vertex(lt); st.add_vertex(rt)
		st.add_vertex(lb); st.add_vertex(rt); st.add_vertex(rb)

	# 4 lower tapered skirts (each looking from outside: lb -> lt -> rt -> rb clockwise)
	add_quad_cw.call(b_fl, m_fl, m_fr, b_fr) # Front (+Z)
	add_quad_cw.call(b_fr, m_fr, m_br, b_br) # Right (+X)
	add_quad_cw.call(b_br, m_br, m_bl, b_bl) # Back (-Z)
	add_quad_cw.call(b_bl, m_bl, m_fl, b_fl) # Left (-X)

	# 4 upper beveled chamfer rims
	add_quad_cw.call(m_fl, t_fl, t_fr, m_fr)
	add_quad_cw.call(m_fr, t_fr, t_br, m_br)
	add_quad_cw.call(m_br, t_br, t_bl, m_bl)
	add_quad_cw.call(m_bl, t_bl, t_fl, m_fl)

	# Subdivided concave dished top surface (4x4 grid, CW when viewed from +Y!)
	# Looking from +Y: (-x, -z) -> (+x, -z) -> (+x, +z) -> (-x, +z) is CLOCKWISE!
	var grid_n := 4
	var top_pts: Array = []
	for iz in range(grid_n + 1):
		var row_pts: Array[Vector3] = []
		var vz := float(iz) / float(grid_n) # 0 = -tz (back), 1 = +tz (front)
		var pz := lerpf(-tz, tz, vz)
		var nz := (vz - 0.5) * 2.0
		for ix in range(grid_n + 1):
			var vx := float(ix) / float(grid_n) # 0 = -tx (left), 1 = +tx (right)
			var px := lerpf(-tx, tx, vx)
			var nx := (vx - 0.5) * 2.0
			var bowl := (1.0 - nx * nx) * (1.0 - nz * nz)
			var py := rim_y - bowl * dish_depth
			row_pts.append(Vector3(px, py, pz))
		top_pts.append(row_pts)

	for iz in range(grid_n):
		for ix in range(grid_n):
			var p00: Vector3 = top_pts[iz][ix]       # back-left
			var p10: Vector3 = top_pts[iz][ix + 1]   # back-right
			var p11: Vector3 = top_pts[iz + 1][ix + 1] # front-right
			var p01: Vector3 = top_pts[iz + 1][ix]   # front-left
			# CW from +Y: p00 -> p10 -> p11 -> p01
			st.add_vertex(p00); st.add_vertex(p10); st.add_vertex(p11)
			st.add_vertex(p00); st.add_vertex(p11); st.add_vertex(p01)

	st.generate_normals()
	return st.commit()


func _make_lathed_mesh(profile: Array, segs: int = 28) -> ArrayMesh:
	## Revolves Array of Vector2(radius, y) bottom-to-top into a smooth outward-facing ArrayMesh.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for pt in profile:
		var r: float = pt.x
		var y: float = pt.y
		var ring: Array[Vector3] = []
		for s in range(segs):
			var a := float(s) / float(segs) * TAU
			ring.append(Vector3(cos(a) * r, y, sin(a) * r))
		rings.append(ring)
	# As angle `a` increases 0..TAU in (cos a, sin a), viewed from +Y it goes CLOCKWISE.
	# Looking from outside a cylinder wall: left = s+1, right = s, bottom = i, top = i+1.
	# Clockwise from outside: (bottom-left -> top-left -> top-right -> bottom-right)
	# = rings[i][sn] -> rings[i+1][sn] -> rings[i+1][s] -> rings[i][s]
	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for s in range(segs):
			var sn := (s + 1) % segs
			st.add_vertex(r0[sn]); st.add_vertex(r1[sn]); st.add_vertex(r1[s])
			st.add_vertex(r0[sn]); st.add_vertex(r1[s]); st.add_vertex(r0[s])
	st.generate_normals()
	return st.commit()


func _make_swept_tube(pts: Array[Vector3], radius: float, segs: int = 10) -> ArrayMesh:
	## Rotation-minimizing parallel-transport swept tube (ZERO Frenet twist on vertical C-handles or coils!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var prev_side := Vector3.ZERO
	for i in range(pts.size()):
		var tang: Vector3
		if i == 0:
			tang = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			tang = (pts[i] - pts[i - 1]).normalized()
		else:
			tang = (pts[i + 1] - pts[i - 1]).normalized()
		var side: Vector3
		if i == 0:
			var up_ref := Vector3.FORWARD if absf(tang.dot(Vector3.FORWARD)) < 0.90 else Vector3.RIGHT
			side = tang.cross(up_ref).normalized()
		else:
			side = (prev_side - tang * prev_side.dot(tang))
			if side.length_squared() < 0.0001:
				var up_ref := Vector3.FORWARD if absf(tang.dot(Vector3.FORWARD)) < 0.90 else Vector3.RIGHT
				side = tang.cross(up_ref).normalized()
			else:
				side = side.normalized()
		prev_side = side
		var binorm := side.cross(tang).normalized()
		var ring: Array[Vector3] = []
		for s in range(segs):
			var a := float(s) / float(segs) * TAU
			ring.append(pts[i] + (side * cos(a) + binorm * sin(a)) * radius)
		rings.append(ring)
	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for s in range(segs):
			var sn := (s + 1) % segs
			st.add_vertex(r0[s]); st.add_vertex(r1[sn]); st.add_vertex(r1[s])
			st.add_vertex(r0[s]); st.add_vertex(r0[sn]); st.add_vertex(r1[sn])
	st.generate_normals()
	return st.commit()


func _box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = CraftMesh.rounded(sz,.052)
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, pos: Vector3, rt: float, rb: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


# ==============================================================================
# 1. COZY WALNUT STUDY DESK, WALL BACKDROP, BANKER'S LAMP, MUG & MOUSE
# ==============================================================================
func _build_study_desk_and_props() -> void:
	# Warm walnut wood desk surface (procedural multi-scale fBm wood tone via VisualPolish)
	var desk := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(36.0, 0.9, 22.0)
	desk.mesh = CraftMesh.rounded(dm.size,.146)
	desk.material_override = HomeFurniture3D.wood_mat(Color("905538"),.47)
	desk.position = Vector3(0.0, -0.45, 1.0)
	add_child(desk)

	# Dark woven charcoal stitched desk mat beneath keyboard & mouse
	var mat_pad := HomeFurniture3D.surface(Color("1f3138"),HomeFurniture3D.Finish.LINEN,.42)
	_box(self, Vector3(0.75, 0.015, 2.25), Vector3(17.8, 0.03, 8.6), mat_pad)
	# Subtle stitched champagne-gold border trim along mat edges
	var stitch_mat := _mat(Color(0.68, 0.58, 0.38), 0.72, 0.15)
	_box(self, Vector3(0.75, 0.032, 6.46), Vector3(17.5, 0.008, 0.045), stitch_mat)
	_box(self, Vector3(0.75, 0.032, -1.96), Vector3(17.5, 0.008, 0.045), stitch_mat)
	_box(self, Vector3(-8.04, 0.032, 2.25), Vector3(0.045, 0.008, 8.46), stitch_mat)
	_box(self, Vector3(9.54, 0.032, 2.25), Vector3(0.045, 0.008, 8.46), stitch_mat)

	# Twilight study wall backdrop + wooden baseboard + warm cozy bokeh string lights!
	var wall_mat := HomeFurniture3D.surface(Color("25334a"),HomeFurniture3D.Finish.PLASTER,.56)
	_box(self, Vector3(0.0, 9.5, -7.8), Vector3(44.0, 22.0, 0.6), wall_mat)
	# Floating wooden wall shelf high behind left/right sides with cozy hardcover books & mini potted succulent!
	var shelf_wood := HomeFurniture3D.wood_mat(Color("945b42"),.64)
	_box(self, Vector3(-9.6, 8.6, -7.1), Vector3(5.6, 0.24, 1.3), shelf_wood)
	_box(self, Vector3(9.6, 8.6, -7.1), Vector3(5.6, 0.24, 1.3), shelf_wood)
	# Cozy hardcover books on left shelf
	_box(self, Vector3(-11.2, 9.42, -7.05), Vector3(0.42, 1.40, 0.92), _mat(Color(0.68, 0.24, 0.26), 0.72))
	_box(self, Vector3(-10.72, 9.32, -7.05), Vector3(0.36, 1.20, 0.88), _mat(Color(0.22, 0.44, 0.48), 0.72))
	_box(self, Vector3(-10.22, 9.48, -7.05), Vector3(0.46, 1.52, 0.94), _mat(Color(0.78, 0.60, 0.28), 0.68))
	_box(self, Vector3(-9.55, 9.26, -7.05), Vector3(0.38, 1.12, 0.88), _mat(Color(0.30, 0.34, 0.46), 0.74), Vector3(0, 0, -14))
	# Cute potted succulent + retro game cartridge on right shelf
	HomeFurniture3D.add_potted_plant(self,Vector3(9.61,8.72,-6.93),1.71)
	HomeFurniture3D.add_wall_painting(self,Vector3(11.32,9.48,-6.99),Vector2(1.38,1.53),-16.,preload("res://assets/home/forest_walk.svg"))
	HomeFurniture3D.add_wall_painting(self,Vector3(10.91,5.47,-7.45),Vector2(3.36,4.13),0.,preload("res://assets/home/moon_river.svg"))
	HomeFurniture3D.add_potted_plant(self,Vector3(-7.12,0,-3.4),2.79,Color("476b6c"),Color("438859"),true)
	HomeFurniture3D.add_potted_plant(self,Vector3(8.81,0,-3.6),2.37,Color("a34130"),Color("629b59"))
	# Cloth-bound volumes with recessed page blocks, bands and bookmarks.
	var pages := _mat(Color("d5b38b"),.83)
	var gilt := _mat(Color("e8b456"),.34,.39)
	for i in range(3):
		var book := Node3D.new()
		book.position = Vector3(6.21,.045+.317*i,-1.28)
		book.rotation.y = .22*i-.218
		add_child(book)
		var cloth := HomeFurniture3D.surface([Color("8a3e2a"),Color("2b675f"),Color("c28b44")][i],HomeFurniture3D.Finish.LINEN)
		_box(book,Vector3.UP*.153,Vector3(2.23,.246,1.48),pages)
		for level in [.022,.291]:
			_box(book,Vector3.UP*level,Vector3(2.331,.047,1.579),cloth)
		_box(book,Vector3(0,.156,.764),Vector3(2.34,.313,.109),cloth)
		for x in [-.95,-.85,.85,.95]:
			_box(book,Vector3(x,.156,.814),Vector3(.048,.288,.016),gilt)
		_box(book,Vector3(0,.156,.822),Vector3(.39,.094,.023),gilt)

	var wire_pts: Array[Vector3] = []
	var bulb_mat := _mat(Color(1.0, 0.90, 0.62), 0.2, 0.0, Color(1.0, 0.82, 0.45), 2.1)
	for i in range(17):
		var u := float(i) / 16.0
		var wx := lerpf(-13.5, 13.5, u)
		var sag := sin(u * PI * 3.0)
		var wy := 11.4 - absf(sag) * 1.15
		var wp := Vector3(wx, wy, -7.28)
		wire_pts.append(wp)
		if i % 2 == 1:
			var bm := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.14; sp.height = 0.28
			bm.mesh = sp
			bm.material_override = bulb_mat
			bm.position = wp + Vector3(0, -0.14, 0.06)
			add_child(bm)
	var wire_mi := MeshInstance3D.new()
	wire_mi.mesh = _make_swept_tube(wire_pts, 0.028, 6)
	wire_mi.material_override = _mat(Color(0.18, 0.16, 0.15), 0.7)
	add_child(wire_mi)

	# Sculpted Brass Banker's Desk Lamp on Left!
	_build_bankers_lamp(Vector3(-8.9, 0.0, 0.75))

	# Sculpted Ceramic Espresso Mug + Coaster + Animated Steam Wisps on Right!
	_build_ceramic_mug(Vector3(8.15, 0.03, 0.95))

	# Sculpted Ergonomic Wireless Mouse on Right of Keyboard!
	_build_ergonomic_mouse(Vector3(7.95, 0.03, 3.45))

	# Floating golden warm dust motes drifting softly in lamp light
	var rng := RandomNumberGenerator.new()
	rng.seed = 8088
	var mote_mat := _mat(Color(1.0, 0.90, 0.62), 0.3, 0.0, Color(1.0, 0.85, 0.48), 1.4, 0.75)
	var mote_sm := SphereMesh.new()
	mote_sm.radius = 0.04; mote_sm.height = 0.08
	for i in range(22):
		var mi := MeshInstance3D.new()
		mi.mesh = mote_sm
		mi.material_override = mote_mat
		var b := Vector3(rng.randf_range(-9.0, 8.5), rng.randf_range(1.2, 8.5), rng.randf_range(-2.0, 5.2))
		mi.position = b
		add_child(mi)
		dust_motes.append({"node": mi, "base": b, "phase": rng.randf_range(0.0, TAU)})


func _build_bankers_lamp(pos: Vector3) -> void:
	var lamp := Node3D.new()
	lamp.position = pos
	lamp.rotation_degrees = Vector3(0.0, 26.0, 0.0)
	add_child(lamp)

	var brass := _mat(Color(0.84, 0.67, 0.32), 0.26, 0.86)
	var dark_brass := _mat(Color(0.52, 0.39, 0.18), 0.38, 0.78)
	var emerald_glass := _mat(Color(0.12, 0.56, 0.36), 0.18, 0.05, Color(0.24, 0.78, 0.42), 0.55)
	var bulb_glow := _mat(Color(1.0, 0.96, 0.80), 0.1, 0.0, Color(1.0, 0.88, 0.52), 3.0)

	# Lathed weighted stepped brass base
	var base_prof := [
		Vector2(1.15, 0.0), Vector2(1.15, 0.14), Vector2(0.96, 0.28),
		Vector2(0.82, 0.34), Vector2(0.45, 0.48), Vector2(0.24, 0.58), Vector2(0.01, 0.58)
	]
	var base_mi := MeshInstance3D.new()
	base_mi.mesh = _make_lathed_mesh(base_prof, 28)
	base_mi.material_override = brass
	lamp.add_child(base_mi)

	# Swept gracefully arched brass goose-neck arm
	var arm_pts: Array[Vector3] = []
	for i in range(14):
		var u := float(i) / 13.0
		var ax := sin(u * PI * 0.82) * 1.15 - (1.0 - u) * 0.2
		var ay := lerpf(0.52, 5.45, pow(u, 0.82)) + sin(u * PI) * 0.55
		arm_pts.append(Vector3(ax, ay, 0.0))
	var arm_mi := MeshInstance3D.new()
	arm_mi.mesh = _make_swept_tube(arm_pts, 0.11, 12)
	arm_mi.material_override = brass
	lamp.add_child(arm_mi)

	# Decorative joint knob
	_cyl(lamp, Vector3(0.45, 3.15, 0.0), 0.18, 0.18, 0.34, dark_brass, Vector3(90, 0, 0))

	# Iconic curved emerald-glass banker's shade tilted toward keyboard!
	var head := Node3D.new()
	head.position = Vector3(1.18, 5.25, 0.0)
	head.rotation_degrees = Vector3(0.0, 0.0, -24.0)
	lamp.add_child(head)

	var shade_prof := [
		Vector2(0.32, 0.56), Vector2(0.75, 0.46), Vector2(1.18, 0.16), Vector2(1.36, -0.22),
		Vector2(1.30, -0.24), Vector2(1.10, 0.12), Vector2(0.68, 0.40), Vector2(0.24, 0.48)
	]
	var shade_mi := MeshInstance3D.new()
	shade_mi.mesh = _make_lathed_mesh(shade_prof, 28)
	shade_mi.scale = Vector3(1.15, 1.0, 0.82)
	shade_mi.material_override = emerald_glass
	head.add_child(shade_mi)

	# Brass finial & glowing warm Edison bulb inside shade
	_cyl(head, Vector3(0.0, 0.60, 0.0), 0.18, 0.30, 0.24, brass)
	var bulb := MeshInstance3D.new()
	var bsm := SphereMesh.new()
	bsm.radius = 0.34; bsm.height = 0.52
	bulb.mesh = bsm
	bulb.material_override = bulb_glow
	bulb.position = Vector3(0.0, 0.12, 0.0)
	head.add_child(bulb)


func _build_ceramic_mug(pos: Vector3) -> void:
	var mug := Node3D.new()
	mug.position = pos
	mug.rotation_degrees = Vector3(0.0, -34.0, 0.0)
	add_child(mug)

	var cork := VisualPolish.make_organic_mat(Color(0.62, 0.45, 0.28), 3.0, 0.88, 0.98)
	var ceramic := _mat(Color(.84,.765,.668), .24, 0.04)
	var accent_band := _mat(Color(0.24, 0.50, 0.46), 0.28, 0.05)
	var coffee := _mat(Color(0.16, 0.08, 0.05), 0.14, 0.06)

	# Cork coaster
	_cyl(mug, Vector3(0.0, 0.04, 0.0), 1.08, 1.12, 0.08, cork, Vector3.ZERO, 24)

	# Lathed thick-walled hollow stoneware mug (outer wall -> rolled lip -> inner hollow wall)
	var mug_prof := [
		Vector2(0.01, 0.08), Vector2(0.84, 0.08), Vector2(0.90, 0.24),
		Vector2(0.94, 1.10), Vector2(0.96, 1.88), Vector2(0.92, 1.98),
		Vector2(0.84, 1.98), Vector2(0.82, 1.86), Vector2(0.78, 1.56), Vector2(0.01, 1.56)
	]
	var mug_mi := MeshInstance3D.new()
	mug_mi.mesh = _make_lathed_mesh(mug_prof, 30)
	mug_mi.material_override = ceramic
	mug.add_child(mug_mi)

	# Decorative teal ceramic glaze band around midsection
	var band_prof := [Vector2(0.955, 0.56), Vector2(0.968, 0.92)]
	var band_mi := MeshInstance3D.new()
	band_mi.mesh = _make_lathed_mesh(band_prof, 30)
	band_mi.material_override = accent_band
	mug.add_child(band_mi)
	var trim := CraftMesh.new()
	var gold := Color("d0933d")
	for j in range(48):
		var a := TAU*j/48.
		var b := a+TAU/48.
		var n := Vector3(sin(a),0,cos(a))
		var m := Vector3(sin(b),0,cos(b))
		for h in [.55,.93,1.96]:
			trim.tube(n*.96+Vector3.UP*h,m*.96+Vector3.UP*h,.014,.014,gold,5)
		var p := n*.977+Vector3.UP*.742
		if j%3==0:
			var tangent := n.cross(Vector3.UP)*.095
			trim.quad(p+Vector3.UP*.139,p+tangent,p-Vector3.UP*.139,p-tangent,Color("ffd4a3"),n)
	CraftMesh.put(mug,trim.mesh())

	# Glossy dark coffee surface with delicate cream latte heart spot!
	_cyl(mug, Vector3(0.0, 1.58, 0.0), 0.80, 0.78, 0.04, coffee, Vector3.ZERO, 24)
	var crema := CraftMesh.new()
	for i in range(60):
		var t := TAU*i/60.
		var u := TAU*(i+1)/60.
		var p := Vector3(0,1.611,0)
		var a := Vector3(16.*pow(sin(t),3.),0,-13.*cos(t)+5.*cos(2.*t)+2.*cos(3.*t)+cos(4.*t))*.023
		var b := Vector3(16.*pow(sin(u),3.),0,-13.*cos(u)+5.*cos(2.*u)+2.*cos(3.*u)+cos(4.*u))*.023
		crema.tri(p,p+a,p+b,Color("ffe4b6"),Vector3.UP)
	CraftMesh.put(mug,crema.mesh())

	# Swept ergonomic C-handle
	var h_pts: Array[Vector3] = []
	for i in range(11):
		var u := float(i) / 10.0
		var ang := lerpf(-PI * 0.44, PI * 0.44, u)
		h_pts.append(Vector3(0.90 + cos(ang) * 0.58, 1.06 + sin(ang) * 0.58, 0.0))
	var h_mi := MeshInstance3D.new()
	h_mi.mesh = _make_swept_tube(h_pts, 0.115, 12)
	h_mi.material_override = ceramic
	mug.add_child(h_mi)

	# Animated soft rising coffee steam wisps
	var steam_mat := _mat(Color(1.0, 0.98, 0.94), 0.9, 0.0, Color(0.95, 0.92, 0.85), 0.25, 0.28)
	var wisp_sm := SphereMesh.new()
	wisp_sm.radius = 0.22; wisp_sm.height = 0.36
	for i in range(4):
		var w := MeshInstance3D.new()
		w.mesh = wisp_sm
		w.material_override = steam_mat
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mug.add_child(w)
		steam_wisps.append({"node": w, "phase": float(i) * 0.25})


func _build_ergonomic_mouse(pos: Vector3) -> void:
	var mouse := Node3D.new()
	mouse.position = pos
	mouse.rotation_degrees = Vector3(0.0, -10.0, 0.0)
	add_child(mouse)

	var body_mat := _mat(Color(0.20, 0.22, 0.27), 0.36, 0.15)
	var trim_mat := _mat(Color(0.84, 0.68, 0.38), 0.28, 0.78)
	var led_mat := _mat(Color(0.35, 0.92, 1.0), 0.2, 0.0, Color(0.32, 0.88, 1.0), 1.8)

	# Smooth sculpted ergonomic oval mouse dome
	var shell := MeshInstance3D.new()
	var s_prof := [
		Vector2(0.01, 0.0), Vector2(0.82, 0.0), Vector2(0.88, 0.18),
		Vector2(0.84, 0.38), Vector2(0.64, 0.56), Vector2(0.34, 0.66), Vector2(0.01, 0.69)
	]
	shell.mesh = _make_lathed_mesh(s_prof, 24)
	shell.scale = Vector3(0.92, 1.0, 1.48)
	shell.material_override = body_mat
	mouse.add_child(shell)
	var seam := _mat(Color("111824"),.74)
	var stripe := CraftMesh.put(mouse,_make_lathed_mesh([Vector2(.875,.137),Vector2(.887,.176)],36),Vector3.ZERO,trim_mat)
	stripe.scale = shell.scale
	for i in range(10):
		var a := i*TAU/10.
		var n := Vector3(0,sin(a),cos(a))
		_box(mouse,Vector3(0,.618,-.52)+n*.131,Vector3(.127,.029,.036),seam,Vector3(-rad_to_deg(a),0,0))
	var points: Array[Vector3] = [Vector3(0,.686,-.143),Vector3(0,.659,-.517),Vector3(0,.558,-.952),Vector3(0,.382,-1.24)]
	CraftMesh.put(mouse,_make_swept_tube(points,.017),Vector3.ZERO,seam)

	# Crisp scroll wheel + center seam + cyan DPI pip
	_cyl(mouse, Vector3(0.0, 0.618, -0.52), 0.13, 0.13, 0.14, trim_mat, Vector3(0, 0, 90), 16)
	_box(mouse, Vector3(0.0, 0.49, -0.78), Vector3(0.025, 0.12, 0.92), _mat(Color(0.08, 0.09, 0.12), 0.8))
	_box(mouse, Vector3(0.0, 0.696, -0.18), Vector3(0.06, 0.05, 0.14), led_mat)


# ==============================================================================
# 2. GIANT 16:9 3D COMPUTER MONITOR + LIVE SUBVIEWPORT RETRO PLATFORMER
# ==============================================================================
func _build_monitor_and_subviewport() -> void:
	# Supersampled 1600x900 2D SubViewport rendering RetroPlatformer2D at crisp 2.5x native scale (zero GLES3 MSAA warning!)
	retro_vp = SubViewport.new()
	retro_vp.size = Vector2i(1600, 900)
	retro_vp.disable_3d = true
	retro_vp.transparent_bg = false
	retro_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	retro_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(retro_vp)

	retro_2d = RetroPlatformer2D.new()
	retro_2d.scale = Vector2(2.5, 2.5)
	retro_2d.init_partner(partner_role)
	retro_2d.question_hit.connect(_on_2d_question_hit)
	retro_2d.coin_collected.connect(_on_2d_coin_collected)
	retro_2d.enemy_defeated.connect(_on_2d_enemy_defeated)
	retro_2d.checkpoint_reached.connect(_on_2d_checkpoint_reached)
	retro_2d.player_respawned.connect(_on_2d_player_respawned)
	retro_2d.flag_grabbed.connect(_on_2d_flag_grabbed)
	retro_2d.breakout_top_reached.connect(_on_2d_breakout_top_reached)
	retro_vp.add_child(retro_2d)

	var mon := Node3D.new()
	mon.position = Vector3(0.0, 0.0, MONITOR_Z)
	add_child(mon)

	var bezel_mat := _mat(Color(0.13, 0.14, 0.18), 0.42, 0.34)
	var bezel_trim := _mat(Color(0.26, 0.29, 0.36), 0.34, 0.56)
	var stand_alu := _mat(Color(0.68, 0.71, 0.76), 0.28, 0.78)
	var chin_gold := _mat(Color(0.88, 0.74, 0.42), 0.28, 0.72)

	var sw := MONITOR_W
	var sh := MONITOR_H
	var cy := MONITOR_CENTER_Y

	# Rear sculpted housing + slim chamfered bezel frame
	_box(mon, Vector3(0.0, cy, -0.34), Vector3(sw + 0.72, sh + 0.84, 0.48), bezel_mat)
	_box(mon, Vector3(0.0, cy + 0.08, -0.58), Vector3(sw * 0.74, sh * 0.72, 0.28), bezel_trim)

	# Front raised matte bezels framing the screen cleanly (zero Z-fighting!)
	var rim_w := 0.36
	var chin_h := 0.56
	_box(mon, Vector3(0.0, cy + sh * 0.5 + rim_w * 0.5, -0.02), Vector3(sw + rim_w * 2.0, rim_w, 0.24), bezel_mat) # Top bezel
	_box(mon, Vector3(0.0, cy - sh * 0.5 - chin_h * 0.5, -0.02), Vector3(sw + rim_w * 2.0, chin_h, 0.26), bezel_mat) # Bottom chin
	_box(mon, Vector3(-sw * 0.5 - rim_w * 0.5, cy - 0.10, -0.02), Vector3(rim_w, sh + rim_w + chin_h - 0.10, 0.24), bezel_mat) # Left
	_box(mon, Vector3(sw * 0.5 + rim_w * 0.5, cy - 0.10, -0.02), Vector3(rim_w, sh + rim_w + chin_h - 0.10, 0.24), bezel_mat) # Right

	# Metallic gold micro-badge & glowing emerald power LED on bottom chin!
	_box(mon, Vector3(0.0, cy - sh * 0.5 - chin_h * 0.5, 0.12), Vector3(1.15, 0.14, 0.04), chin_gold)
	var pwr_led := _mat(Color(0.28, 1.0, 0.58), 0.15, 0.0, Color(0.24, 1.0, 0.54), 2.4)
	_box(mon, Vector3(sw * 0.5 - 0.55, cy - sh * 0.5 - chin_h * 0.5, 0.12), Vector3(0.20, 0.08, 0.04), pwr_led)

	# Ergonomic brushed aluminum monitor stand & weighted beveled base
	var neck_pts: Array[Vector3] = [
		Vector3(0.0, 0.16, -0.85),
		Vector3(0.0, 1.35, -1.10),
		Vector3(0.0, 3.20, -0.92),
		Vector3(0.0, 4.70, -0.68),
	]
	var neck_mi := MeshInstance3D.new()
	neck_mi.mesh = _make_swept_tube(neck_pts, 0.42, 14)
	neck_mi.scale = Vector3(1.35, 1.0, 0.62)
	neck_mi.material_override = stand_alu
	mon.add_child(neck_mi)
	_box(mon, Vector3(0.0, 0.10, -0.60), Vector3(4.60, 0.16, 2.35), stand_alu)
	_box(mon, Vector3(0.0, 0.02, -0.60), Vector3(4.78, 0.06, 2.50), bezel_mat)

	# Live HD 2D Screen Quad mapped with 1280x720 MSAA SubViewport ViewportTexture (silky crisp HD!)
	var scr_mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(sw, sh)
	scr_mi.mesh = qm
	scr_mi.position = Vector3(0.0, cy, 0.02)
	var scr_mat := StandardMaterial3D.new()
	scr_mat.albedo_texture = retro_vp.get_texture()
	scr_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	scr_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	scr_mi.material_override = scr_mat
	mon.add_child(scr_mi)


# ==============================================================================
# 3. BESPOKE 75% SCULPTED PBT MECHANICAL KEYBOARD + RGB MATRIX
# ==============================================================================
func _build_mechanical_keyboard() -> void:
	var kb := Node3D.new()
	kb.position = Vector3.ZERO
	add_child(kb)

	# Chamfered CNC dark-slate aluminum chassis (x: -6.3..+6.3, z: 0.0..5.2)
	var case_dark := _mat(Color(0.14, 0.16, 0.21), 0.36, 0.58)
	var plate_mat := _mat(Color(0.08, 0.09, 0.12), 0.48, 0.45)
	var brass_acc := _mat(Color(0.86, 0.70, 0.36), 0.24, 0.85)
	underglow_mat = _mat(Color(0.32, 0.78, 1.0), 0.22, 0.0, Color(0.28, 0.72, 1.0), 1.35, 1.0, true)

	# Lower beveled aluminum base + frosted RGB underglow perimeter strip + top bezel deck
	_box(kb, Vector3(0.0, 0.10, 2.60), Vector3(12.50, 0.16, 5.15), case_dark)
	_box(kb, Vector3(0.0, 0.19, 2.60), Vector3(12.64, 0.075, 5.28), underglow_mat)
	_box(kb, Vector3(0.0, 0.28, 2.60), Vector3(12.56, 0.16, 5.20), case_dark)
	# Recessed dark switch plate where all 52 keycaps nest cleanly!
	_box(kb, Vector3(0.0, 0.35, 2.60), Vector3(11.96, 0.04, 4.64), plate_mat)
	# Brushed brass CNC side accent rails & corner screws
	_box(kb, Vector3(-6.30, 0.28, 2.60), Vector3(0.08, 0.12, 4.70), brass_acc)
	_box(kb, Vector3(6.30, 0.28, 2.60), Vector3(0.08, 0.12, 4.70), brass_acc)
	_box(kb, Vector3(0.0, 0.37, 0.12), Vector3(2.20, 0.03, 0.14), brass_acc)

	# Pre-defined 5-row custom PBT keycap layout (flush 0..12U grid, uniform 0.09m gaps, crisp GMK artisan colorway!)
	var cream := Color(.71,.671,.576)
	var slate := Color(0.28, 0.32, 0.40)
	var coral := Color(0.86, 0.30, 0.30)
	var amber := Color(0.86, 0.62, 0.20)
	var hero_blue := Color(0.16, 0.52, 0.90)
	var hero_mint := Color(0.12, 0.70, 0.50)
	var hero_gold := Color(0.90, 0.66, 0.14)
	var hero_pink := Color(0.88, 0.26, 0.54)

	var add_unit_key := func(c0: float, c1: float, kz: float, kd: float, kh: float, row: int, col: int, action: String, col_c: Color, ml: String, sl: String):
		var kx := -5.76 + (c0 + c1) * 0.5 * 0.96
		var kw := (c1 - c0) * 0.96 - 0.09
		_add_keycap(kb, kx, kz, kw, kd, kh, row, col, action, col_c, ml, sl)

	# Row 0 (z = 0.66, d = 0.72): 12 F-row keys
	var r0_labels := ["ESC", "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "DEL"]
	for i in range(12):
		var col_c := coral if i == 0 else (amber if i == 11 else (slate if i >= 5 and i <= 8 else cream))
		add_unit_key.call(float(i), float(i + 1), 0.66, 0.72, 0.28, 0, i, "", col_c, r0_labels[i], "")

	# Row 1 (z = 1.48, d = 0.74): 12 Number keys
	var r1_labels := ["~", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "⌫"]
	for i in range(12):
		var col_c := slate if (i == 0 or i == 11) else cream
		add_unit_key.call(float(i), float(i + 1), 1.48, 0.74, 0.28, 1, i, "", col_c, r1_labels[i], "")

	# Row 2 (z = 2.32, d = 0.76): 12 QWERTY keys
	var r2_labels := ["TAB", "Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P", "★"]
	for i in range(12):
		var col_c := slate if (i == 0 or i == 11) else cream
		add_unit_key.call(float(i), float(i + 1), 2.32, 0.76, 0.28, 2, i, "", col_c, r2_labels[i], "")

	# Row 3 (z = 3.28, d = 0.94): HERO ACTION ROW (exact flush 0..12U span, uniform 0.09m gaps!)
	add_unit_key.call(0.0, 1.4, 3.28, 0.94, 0.28, 3, 0, "", slate, "SHIFT", "")
	add_unit_key.call(1.4, 3.7, 3.28, 0.96, 0.30, 3, 2, "left", hero_blue, "←", "按住左移")
	add_unit_key.call(3.7, 4.7, 3.28, 0.94, 0.28, 3, 4, "", slate, "·", "")
	add_unit_key.call(4.7, 7.2, 3.28, 0.96, 0.30, 3, 6, "right", hero_mint, "→", "按住右移")
	add_unit_key.call(7.2, 8.2, 3.28, 0.94, 0.28, 3, 8, "", slate, "·", "")
	add_unit_key.call(8.2, 11.0, 3.28, 0.96, 0.30, 3, 10, "heart", hero_pink, "★ ENTER", "发射爱心")
	add_unit_key.call(11.0, 12.0, 3.28, 0.94, 0.28, 3, 11, "", slate, "END", "")

	# Row 4 (z = 4.34, d = 0.96): FRONT JUMP ROW (Symmetrical 7U Golden SPACE Bar centered at x = 0.0!)
	add_unit_key.call(0.0, 1.25, 4.34, 0.96, 0.28, 4, 0, "", slate, "CTRL", "")
	add_unit_key.call(1.25, 2.50, 4.34, 0.96, 0.28, 4, 1, "", slate, "ALT", "")
	add_unit_key.call(2.50, 9.50, 4.34, 0.98, 0.30, 4, 5, "jump", hero_gold, "SPACE  ▲  跳跃", "")
	add_unit_key.call(9.50, 10.75, 4.34, 0.96, 0.28, 4, 10, "", slate, "FN", "")
	add_unit_key.call(10.75, 12.0, 4.34, 0.96, 0.28, 4, 11, "", slate, "CTRL", "")

	# Tag crisp 5-row Pink RGB Pixel Heart matrix & cache ← / → indices for live air-steer glow!
	for ki in range(keycaps.size()):
		var k: Dictionary = keycaps[ki]
		k["heart_cell"] = _is_in_keyboard_heart(int(k["row"]), int(k["col"]), float(k["x"]), float(k["z"]))
		if str(k["action"]) == "left":
			left_key_idx = ki
		elif str(k["action"]) == "right":
			right_key_idx = ki


func _is_in_keyboard_heart(row: int, col: int, _kx: float, _kz: float) -> bool:
	# Explicit crisp 5-row pixel-art heart across the 12-column mechanical keyboard:
	# Row 0 (top lobes): cols 3,4 and 7,8
	# Row 1 (wide upper heart): cols 2..9
	# Row 2 (full heart waist): cols 2..9
	# Row 3 (lower taper): left, spacer, right, spacer (cols 2,4,6,8 -> centered)
	# Row 4 (heart tip): SPACE bar (col 5)
	if row == 0:
		return col in [3, 4, 7, 8]
	elif row == 1:
		return col >= 2 and col <= 9
	elif row == 2:
		return col >= 3 and col <= 8
	elif row == 3:
		return col in [4, 6, 8]
	elif row == 4:
		return col == 5
	return false


func _add_keycap(
	parent: Node3D,
	kx: float,
	kz: float,
	kw: float,
	kd: float,
	kh: float,
	row: int,
	col: int,
	action: String,
	cap_col: Color,
	main_lbl: String,
	sub_lbl: String
) -> void:
	var is_hero := (action != "")
	var root := Node3D.new()
	var base_y := KEY_TOP_Y - kh
	root.position = Vector3(kx, base_y, kz)
	parent.add_child(root)

	# Glowing translucent RGB switch under-collar (pre-enable emission -> zero GLSL recompile lag!)
	var led_col := cap_col.lightened(0.18) if is_hero else Color(0.55, 0.80, 1.0)
	var idle_emit := 0.82 if is_hero else 0.14
	var led_mat := _mat(led_col, 0.25, 0.0, led_col, idle_emit, 1.0, true)
	var collar := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(kw + 0.04, 0.06, kd + 0.04)
	collar.mesh = CraftMesh.rounded(cm.size,.029)
	collar.material_override = led_mat
	collar.position = Vector3(0.0, 0.02, 0.0)
	collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(collar)

	# Sculpted concave trapezoidal PBT keycap body (matte tactile PBT, never clips white!)
	var top_mat := _mat(cap_col, 0.58 if is_hero else 0.64, 0.04, cap_col, 0.08 if is_hero else 0.0, 1.0, true)
	var cap_mi := MeshInstance3D.new()
	cap_mi.mesh = _make_pbt_keycap_mesh(kw, kd, kh)
	cap_mi.material_override = top_mat
	root.add_child(cap_mi)

	# Crisp double-shot legend seated cleanly above the subtle concave top dish (ZERO clipping!)
	if main_lbl != "":
		var lbl := Label3D.new()
		lbl.text = main_lbl
		lbl.font = load("res://assets/fonts/SourceHanSerifCN-Medium.otf")
		lbl.pixel_size = .0057 if is_hero else .0055
		lbl.font_size = 64 if is_hero else 42
		lbl.outline_size = 10 if is_hero else 3
		lbl.outline_modulate = Color(0.04, 0.06, 0.10, 0.94)
		lbl.modulate = Color(1.0, 0.99, 0.94) if (is_hero or cap_col.get_luminance() < 0.45) else Color(0.14, 0.17, 0.23)
		lbl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		lbl.position = Vector3(0.0, kh + .016, -0.14 if sub_lbl != "" else 0.0)
		lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lbl)

	if sub_lbl != "":
		var slbl := Label3D.new()
		slbl.text = sub_lbl
		slbl.font = load("res://assets/fonts/SourceHanSerifCN-Medium.otf")
		slbl.pixel_size = 0.0040
		slbl.font_size = 38
		slbl.outline_size = 8
		slbl.outline_modulate = Color(0.03, 0.05, 0.09, 0.96)
		slbl.modulate = Color(1.0, 0.98, 0.90)
		slbl.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		slbl.position = Vector3(0.0, kh + .016, 0.20)
		slbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(slbl)

	keycaps.append({
		"node": root,
		"top_mat": top_mat,
		"led_mat": led_mat,
		"base_y": base_y,
		"y": 0.0,
		"vy": 0.0,
		"x": kx,
		"z": kz,
		"w": kw,
		"d": kd,
		"row": row,
		"col": col,
		"action": action,
		"is_hero": is_hero,
		"base_col": cap_col,
		"led_col": led_col,
		"flash": 0.0,
		"heart_cell": false,
	})


func _build_coiled_usb_cable() -> void:
	## Authentic custom aviator coiled braided USB-C cable running from rear of keyboard to behind monitor!
	var cable_mat := _mat(Color(0.86, 0.72, 0.56), 0.58, 0.12)
	var metal_mat := _mat(Color(0.76, 0.79, 0.84), 0.22, 0.88)

	# Plug housing exiting keyboard rear center
	_box(self, Vector3(-1.4, 0.26, -0.14), Vector3(0.32, 0.18, 0.36), metal_mat)

	# Lead segment to left coil start
	var lead1: Array[Vector3] = [
		Vector3(-1.4, 0.24, -0.30),
		Vector3(-1.4, 0.18, -0.78),
		Vector3(-1.85, 0.16, -0.96),
		Vector3(-2.35, 0.20, -0.96),
	]
	var m1 := MeshInstance3D.new()
	m1.mesh = _make_swept_tube(lead1, 0.065, 8)
	m1.material_override = cable_mat
	add_child(m1)

	# Tight 12-turn custom braided coil running horizontally along desk!
	var coil_pts: Array[Vector3] = []
	var turns := 12
	var samples := turns * 10
	for i in range(samples + 1):
		var u := float(i) / float(samples)
		var ang := u * float(turns) * TAU
		var cx := lerpf(-2.35, -5.25, u)
		var cy := 0.22 + sin(ang) * 0.17
		var cz := -0.96 + cos(ang) * 0.17
		coil_pts.append(Vector3(cx, cy, cz))
	var m_coil := MeshInstance3D.new()
	m_coil.mesh = _make_swept_tube(coil_pts, 0.058, 8)
	m_coil.material_override = cable_mat
	add_child(m_coil)

	# Machined silver GX16 Aviator quick-disconnect cylinder
	_cyl(self, Vector3(-5.68, 0.17, -0.96), 0.125, 0.125, 0.76, metal_mat, Vector3(0, 0, 90), 16)

	# Tail curving smoothly behind the monitor stand (zero floating cable end!)
	var lead2: Array[Vector3] = [
		Vector3(-6.05, 0.16, -0.96),
		Vector3(-6.60, 0.14, -1.30),
		Vector3(-6.45, 0.12, -2.55),
		Vector3(-4.20, 0.12, -3.40),
		Vector3(-1.20, 0.12, -3.55),
	]
	var m2 := MeshInstance3D.new()
	m2.mesh = _make_swept_tube(lead2, 0.065, 8)
	m2.material_override = cable_mat
	add_child(m2)


# ==============================================================================
# 4. 3D PROTAGONIST, GOLDEN CATCH RING & ANTI-SLOP FLOATING HUD
# ==============================================================================
func _spawn_player() -> void:
	player_model = Chibi3D.create(player_role)
	player_model.scale = Vector3.ONE * 0.78
	p_pos = Vector3(0.28, KEY_TOP_Y, 3.30) # Starts right atop the emerald → key facing monitor!
	p_yaw = PI
	player_model.position = p_pos
	player_model.rotation.y = p_yaw
	add_child(player_model)


func _build_catch_ring() -> void:
	catch_ring_node = Node3D.new()
	catch_ring_node.position = Vector3(catch_target_xz.x, KEY_TOP_Y + 0.06, catch_target_xz.y)
	catch_ring_node.visible = false
	add_child(catch_ring_node)

	catch_ring_mat = _mat(Color(1.0, 0.72, 0.10), 0.22, 0.35, Color(1.0, 0.66, 0.08), 1.35, 0.94, true)
	var ring_mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.18
	tm.outer_radius = 1.44
	tm.rings = 28
	tm.ring_segments = 10
	ring_mi.mesh = tm
	ring_mi.material_override = catch_ring_mat
	catch_ring_node.add_child(ring_mi)

	# Translucent upward golden light beacon column
	catch_beacon_mat = _mat(Color(1.0, 0.76, 0.18), 0.2, 0.0, Color(1.0, 0.72, 0.16), 1.05, 0.20, true)
	catch_beacon_node = _cyl(catch_ring_node, Vector3(0.0, 2.2, 0.0), 1.25, 1.32, 4.4, catch_beacon_mat, Vector3.ZERO, 24)
	catch_beacon_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_hud() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	var hud := GameUI.build_level_hud(ui_layer, Color(0.42, 0.92, 0.82), func():
		if not is_settings_open:
			is_settings_open = true
			var sui := SettingsUI.open(self, true)
			sui.tree_exited.connect(func(): is_settings_open = false)
	)
	hud_label = hud["hud_label"]
	hint_label = hud["hint_label"]
	toast_panel = hud["toast_panel"]
	toast_label = hud["toast_label"]
	hint_label.text = "WASD 移动  ·  Shift 疾跑  ·  按住 Space 踩键（松开即停）  ·  空中按方向键可移动  ·  ESC 设置"

	# Floating urgent catch prompt positioned cleanly over the lower monitor edge (zero overlap with erupting flagpole!)
	catch_banner = Label.new()
	catch_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	catch_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	catch_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	catch_banner.offset_left = -380
	catch_banner.offset_right = 380
	catch_banner.offset_top = -100
	catch_banner.offset_bottom = -42
	catch_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	catch_banner.text = "★ TA 破屏而出！快跑到金色光环处接住 TA！ ★"
	GameUI.style_floating_label(catch_banner, 26, Color(1.0, 0.92, 0.40), 7)
	catch_banner.visible = false
	hud["root"].add_child(catch_banner)


func _show_toast(msg: String, dur: float = 3.4) -> void:
	if toast_label == null or toast_panel == null:
		return
	toast_label.text = msg
	toast_timer = dur
	GameUI.animate_toast_in(toast_panel)


func _refresh_hud() -> void:
	if hud_label == null:
		return
	var pct := int(round(retro_2d.get_progress_ratio() * 100.0)) if retro_2d else 0
	var c_cnt := retro_2d.coins if retro_2d else 0
	var status_tag := ""
	if retro_2d and retro_2d.is_airborne():
		status_tag = "  ◆ 空中转向中"
	elif held_key_idx >= 0 and held_key_idx < keycaps.size():
		var hact := str(keycaps[held_key_idx]["action"])
		if hact == "left":
			status_tag = "  ◆ 按住左移 ◀"
		elif hact == "right":
			status_tag = "  ◆ 按住右移 ▶"
	hud_label.text = "第 8 关：键帽大营救  ◆ 进度 %d%%  ◆ 金币 %d  ◆ 踩键 %d%s" % [pct, c_cnt, key_stomps, status_tag]


# ==============================================================================
# 5. GAMEPLAY LOOP, KEY STOMP PHYSICS & CROSS-DIMENSIONAL FINALE
# ==============================================================================
func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	clock += dt
	if phase == "playing" or phase == "breakout_buildup" or phase == "catch_fall":
		elapsed_time += dt

	if toast_timer > 0.0:
		toast_timer -= dt
		if toast_timer <= 0.0 and toast_panel:
			toast_timer = 0.0
			GameUI.animate_toast_out(toast_panel)

	_animate_desk_props(dt)
	_animate_pixel_shards(dt)
	_animate_reunion_hearts(dt)

	if phase == "playing":
		_step_player_on_keyboard(dt, true)
		_refresh_hud()
	elif phase == "breakout_buildup":
		_step_player_on_keyboard(dt, false)
	elif phase == "catch_fall":
		_step_player_on_keyboard(dt, false)
		_step_catch_finale(dt)
	elif phase == "reunion":
		_step_reunion(dt)

	_update_keycaps_physics_and_rgb(dt)
	_update_camera(dt)


func _step_player_on_keyboard(dt: float, allow_stomp: bool) -> void:
	var move_v := Vector2.ZERO
	if Input.is_action_pressed("move_left"):
		move_v.x -= 1.0
	if Input.is_action_pressed("move_right"):
		move_v.x += 1.0
	if Input.is_action_pressed("move_up"):
		move_v.y -= 1.0
	if Input.is_action_pressed("move_down"):
		move_v.y += 1.0

	var space_down := Input.is_action_pressed("jump")
	var space_just_pressed := Input.is_action_just_pressed("jump")
	var quick_stomp_pressed := Input.is_action_just_pressed("attack")

	# 1. Mid-air 2D directional steering: whenever 2D TA is airborne, pressing left/right IMMEDIATELY steers TA!
	if allow_stomp and retro_2d != null:
		if retro_2d.is_airborne():
			var steer_dir := int(signf(move_v.x))
			retro_2d.set_air_steer(steer_dir)
			if steer_dir < 0 and left_key_idx >= 0:
				keycaps[left_key_idx]["flash"] = maxf(float(keycaps[left_key_idx]["flash"]), 0.48)
			elif steer_dir > 0 and right_key_idx >= 0:
				keycaps[right_key_idx]["flash"] = maxf(float(keycaps[right_key_idx]["flash"]), 0.48)
		else:
			retro_2d.set_air_steer(0)

	# 2. Active Hold-Stomp State: Space is held down on a landed keycap!
	if allow_stomp and held_key_idx >= 0:
		if not space_down:
			release_held_key()
		else:
			var hk: Dictionary = keycaps[held_key_idx]
			var hact: String = str(hk["action"])
			hk["flash"] = maxf(float(hk["flash"]), 0.65)
			if retro_2d:
				if hact == "left":
					retro_2d.set_held_move(-1)
				elif hact == "right":
					retro_2d.set_held_move(1)
				elif hact == "heart":
					retro_2d.set_held_move(0)
					heart_hold_cd -= dt
					if heart_hold_cd <= 0.0:
						retro_2d.trigger_heart_input()
						heart_hold_cd = 0.44
				else:
					retro_2d.set_held_move(0)
			# Keep protagonist comfortably seated on the depressed keycap!
			# On the wide golden SPACE bar, allow gentle left/right leaning while steering 2D TA mid-air!
			if hact == "jump" and absf(move_v.x) > 0.1:
				var min_kx := float(hk["x"]) - float(hk["w"]) * 0.42
				var max_kx := float(hk["x"]) + float(hk["w"]) * 0.42
				p_pos.x = clampf(p_pos.x + move_v.x * 5.2 * dt, min_kx, max_kx)
				p_yaw = lerp_angle(p_yaw, atan2(move_v.x, -0.35), minf(1.0, dt * 14.0))
			else:
				p_pos.x = lerpf(p_pos.x, clampf(p_pos.x, float(hk["x"]) - float(hk["w"]) * 0.38, float(hk["x"]) + float(hk["w"]) * 0.38), minf(1.0, dt * 10.0))
				p_yaw = lerp_angle(p_yaw, PI, minf(1.0, dt * 12.0))
			p_vel = Vector3.ZERO
			p_grounded = true
			current_key_idx = held_key_idx
			p_pos.y = KEY_TOP_Y + float(hk["y"])
			if player_model:
				player_model.position = p_pos
				player_model.rotation.y = p_yaw
				player_model.update_anim(false, false, dt)
			return

	# 3. Free agile running & full mid-air steering on the 3D keyboard!
	var max_spd := 7.4 if phase == "playing" else 6.8
	if PlayerController.sprint_held():
		max_spd *= PlayerController.RUN_FACTOR
	if move_v.length_squared() > 0.01:
		move_v = move_v.normalized()
		var accel := 54.0 if p_grounded else 46.0
		p_vel.x = move_toward(p_vel.x, move_v.x * max_spd, accel * dt)
		p_vel.z = move_toward(p_vel.z, move_v.y * max_spd, accel * dt)
		var target_yaw := atan2(move_v.x, move_v.y)
		p_yaw = lerp_angle(p_yaw, target_yaw, minf(1.0, dt * 16.0))
	else:
		var decel := 46.0 if p_grounded else 18.0
		p_vel.x = move_toward(p_vel.x, 0.0, decel * dt)
		p_vel.z = move_toward(p_vel.z, 0.0, decel * dt)

	# Crisp, light, super-controllable 3D hop (0.31s hop, full WASD steering mid-air!)
	if p_grounded and allow_stomp:
		if space_just_pressed:
			p_vel.y = 5.45
			p_grounded = false
			SoundFX.play("jump", -11.0, randf_range(1.06, 1.18))
		elif quick_stomp_pressed and current_key_idx >= 0:
			stomp_key_index(current_key_idx)

	var prev_grounded := p_grounded
	if not p_grounded:
		p_vel.y -= 34.5 * dt

	p_pos.x = clampf(p_pos.x + p_vel.x * dt, DECK_MIN_X, DECK_MAX_X)
	p_pos.z = clampf(p_pos.z + p_vel.z * dt, DECK_MIN_Z, DECK_MAX_Z)
	p_pos.y += p_vel.y * dt

	current_key_idx = _find_key_under(p_pos.x, p_pos.z)
	var deck_y := KEY_TOP_Y
	if current_key_idx >= 0:
		deck_y = KEY_TOP_Y + float(keycaps[current_key_idx]["y"])

	if p_pos.y <= deck_y:
		p_pos.y = deck_y
		if not prev_grounded and p_vel.y < -1.2:
			p_grounded = true
			p_vel.y = 0.0
			if allow_stomp and current_key_idx >= 0:
				if space_down:
					press_and_hold_key(current_key_idx)
				else:
					stomp_key_index(current_key_idx)
		else:
			p_grounded = true
			p_vel.y = 0.0

	var is_walking := p_grounded and Vector2(p_vel.x, p_vel.z).length() > 0.35
	if is_walking:
		p_step_cd -= dt
		if p_step_cd <= 0.0:
			p_step_cd = 0.24
			SoundFX.play("step", -17.0, randf_range(1.05, 1.25))

	if player_model:
		player_model.position = p_pos
		player_model.rotation.y = p_yaw
		player_model.update_anim(is_walking, not p_grounded, dt * (1.38 if is_walking and p_grounded and PlayerController.sprint_held() else 1.0))


func _find_key_under(px: float, pz: float) -> int:
	var best_idx := -1
	var best_dist := 999.0
	for i in range(keycaps.size()):
		var k: Dictionary = keycaps[i]
		var dx := absf(px - float(k["x"]))
		var dz := absf(pz - float(k["z"]))
		# Slightly generous hero keycap landing margin so landing on ← / → / SPACE / ★ feels effortless!
		var margin := 0.60 if bool(k["is_hero"]) else 0.54
		if dx <= float(k["w"]) * margin and dz <= float(k["d"]) * margin:
			var d2 := dx * dx + dz * dz
			if d2 < best_dist:
				best_dist = d2
				best_idx = i
	return best_idx


func press_and_hold_key(idx: int) -> void:
	## Landed while holding Space -> locks keycap depressed & keeps walking/firing until Space is released!
	if idx < 0 or idx >= keycaps.size():
		return
	held_key_idx = idx
	var k: Dictionary = keycaps[idx]
	k["y"] = -0.22
	k["vy"] = -1.55
	k["flash"] = 1.0
	key_stomps += 1

	var act: String = str(k["action"])
	var is_hero: bool = bool(k["is_hero"])
	SoundFX.play("key_thock_down", -4.8 if is_hero else -8.5)
	GameJuice.add_trauma(0.10 if is_hero else 0.04)
	GameJuice.spawn_splash(self, Vector3(float(k["x"]), KEY_TOP_Y + 0.05, float(k["z"])), k["led_col"], 8 if is_hero else 4, 0.55, false)

	if retro_2d == null:
		return
	match act:
		"left":
			retro_2d.set_held_move(-1)
		"right":
			retro_2d.set_held_move(1)
		"jump":
			retro_2d.trigger_jump_input()
		"heart":
			retro_2d.trigger_heart_input()
			heart_hold_cd = 0.44


func release_held_key() -> void:
	## Called immediately when Space is released -> pops keycap up & stops 2D TA on a dime!
	if held_key_idx < 0:
		return
	held_key_idx = -1
	SoundFX.play("key_thock_up", -11.5)
	if retro_2d:
		retro_2d.set_held_move(0)


func stomp_key_index(idx: int) -> void:
	## Quick tap-stomp (when Space was already released before landing or via J/Left-Click).
	if idx < 0 or idx >= keycaps.size():
		return
	var k: Dictionary = keycaps[idx]
	k["y"] = -0.22
	k["vy"] = -1.65
	k["flash"] = 1.0
	key_stomps += 1

	var act: String = str(k["action"])
	var is_hero: bool = bool(k["is_hero"])
	SoundFX.play("key_thock_down", -4.8 if is_hero else -8.5)
	GameJuice.add_trauma(0.10 if is_hero else 0.04)
	GameJuice.spawn_splash(self, Vector3(float(k["x"]), KEY_TOP_Y + 0.05, float(k["z"])), k["led_col"], 8 if is_hero else 4, 0.55, false)

	if retro_2d == null:
		return
	match act:
		"left":
			retro_2d.trigger_tap_nudge(-1)
		"right":
			retro_2d.trigger_tap_nudge(1)
		"jump":
			retro_2d.trigger_jump_input()
		"heart":
			retro_2d.trigger_heart_input()


func _update_keycaps_physics_and_rgb(dt: float) -> void:
	var wave_active := (clock - rgb_wave_t) < 2.2
	var spark_active := spark_flash_t > 0.0
	if spark_active:
		spark_flash_t = maxf(0.0, spark_flash_t - dt)
	if phase == "reunion" or phase == "cleared":
		heart_rgb_blend = minf(1.0, heart_rgb_blend + dt * 1.45)

	# Underglow perimeter LED shifts rainbow during ?-block waves & romantic rose-pink during finale!
	if underglow_mat:
		if heart_rgb_blend > 0.05:
			var pcol := Color(1.0, 0.36, 0.66).lerp(Color(1.0, 0.68, 0.84), 0.5 + 0.5 * sin(clock * 4.5))
			underglow_mat.emission = pcol
			underglow_mat.albedo_color = pcol
			underglow_mat.emission_energy_multiplier = 2.0 + 0.5 * sin(clock * 5.0)
		elif wave_active:
			var hue := fposmod((clock - rgb_wave_t) * 0.75, 1.0)
			var rcol := Color.from_hsv(hue, 0.85, 1.0)
			underglow_mat.emission = rcol
			underglow_mat.emission_energy_multiplier = 2.2
		elif spark_active:
			underglow_mat.emission = Color(1.0, 0.86, 0.32)
			underglow_mat.emission_energy_multiplier = 2.4
		else:
			underglow_mat.emission = Color(0.28, 0.72, 1.0)
			underglow_mat.emission_energy_multiplier = 1.25

	for i in range(keycaps.size()):
		var k: Dictionary = keycaps[i]
		# Target rest height: deep plunge (-0.21) while Space is held on this keycap; subtle dip (-0.045) while standing!
		var rest_y := 0.0
		if i == held_key_idx and phase == "playing":
			rest_y = -0.21
		elif i == current_key_idx and p_grounded and (phase == "playing" or phase == "catch_fall"):
			rest_y = -0.045
		var y: float = float(k["y"])
		var vy: float = float(k["vy"])
		# Crisp damped spring rebound physics
		var prev_y := y
		var accel := (rest_y - y) * 145.0 - vy * 14.5
		vy += accel * dt
		y = clampf(y + vy * dt, -0.25, 0.04)
		if prev_y < -0.10 and y >= -0.05 and vy > 0.45:
			SoundFX.play("key_thock_up", -14.5)
		k["y"] = y
		k["vy"] = vy
		var knode: Node3D = k["node"]
		if absf(knode.position.y-(float(k["base_y"])+y))>.00001:
			knode.position.y = float(k["base_y"])+y

		# Decay stomp flash
		var fl: float = maxf(0.0, float(k["flash"]) - dt * 3.0)
		k["flash"] = fl

		var led_mat: StandardMaterial3D = k["led_mat"]
		var top_mat: StandardMaterial3D = k["top_mat"]
		var is_hero: bool = bool(k["is_hero"])
		var is_stood := (i == current_key_idx and phase == "playing")

		var emit_c: Color = k["led_col"]
		var emit_e: float = (0.72 if is_hero else 0.14) + (0.58 if is_stood else 0.0) + fl * 2.1
		var cap_e: float = (0.08 if is_hero else 0.0) + (0.14 if is_stood else 0.0) + fl * 0.52
		var cap_c: Color = k["base_col"]
		var cap_albedo: Color = k["base_col"]

		# Rainbow RGB ripple sweeping left-to-right when hitting a 2D '?' Question Block!
		if wave_active:
			var wt := (clock - rgb_wave_t)
			var norm_x := (float(k["x"]) + 6.0) / 12.0
			var dist := absf(norm_x - wt * 0.85)
			if dist < 0.28:
				var strength := 1.0 - dist / 0.28
				var r_col := Color.from_hsv(fposmod(norm_x * 1.1 + wt * 0.5, 1.0), 0.90, 1.0)
				emit_c = emit_c.lerp(r_col, strength)
				emit_e += strength * 2.0
				cap_c = cap_c.lerp(r_col, strength * 0.65)
				cap_albedo = cap_albedo.lerp(r_col, strength * 0.55)
				cap_e += strength * 0.48

		# Cute electric spark ripple when 2D TA respawns at checkpoint
		if spark_active and int(clock * 22.0 + float(i)) % 3 == 0:
			emit_c = Color(1.0, 0.90, 0.35)
			emit_e += 1.4

		# Finale: Giant Pulsing VIVID Rose-Pink RGB Pixel Heart across ALL 52 Keycaps (high 10:1 contrast, zero whiteout!)
		if heart_rgb_blend > 0.01:
			var pulse := 0.5 + 0.5 * sin(clock * 4.8 - Vector2(float(k["x"]), float(k["z"]) - 2.5).length() * 0.65)
			if bool(k["heart_cell"]):
				var h_pink := Color(0.98, 0.16, 0.52).lerp(Color(1.0, 0.38, 0.68), pulse)
				emit_c = emit_c.lerp(h_pink, heart_rgb_blend)
				emit_e = lerpf(emit_e, 1.85 + pulse * 0.65, heart_rgb_blend)
				cap_albedo = cap_albedo.lerp(h_pink, heart_rgb_blend)
				cap_c = cap_c.lerp(Color(1.0, 0.14, 0.48), heart_rgb_blend)
				cap_e = lerpf(cap_e, 0.46 + pulse * 0.24, heart_rgb_blend)
			else:
				var bg_v := Color(0.18, 0.10, 0.28)
				emit_c = emit_c.lerp(bg_v, heart_rgb_blend)
				emit_e = lerpf(emit_e, 0.24, heart_rgb_blend)
				cap_albedo = cap_albedo.lerp(Color(0.11, 0.10, 0.18), heart_rgb_blend * 0.92)
				cap_c = Color(0.14, 0.08, 0.22)
				cap_e = lerpf(cap_e, 0.02, heart_rgb_blend)

		# Most keys remain at rest. Leave their GPU uniforms untouched.
		if not led_mat.emission.is_equal_approx(emit_c):
			led_mat.emission = emit_c
			led_mat.albedo_color = emit_c
		if not is_equal_approx(led_mat.emission_energy_multiplier,emit_e):
			led_mat.emission_energy_multiplier = emit_e
		if not top_mat.albedo_color.is_equal_approx(cap_albedo):
			top_mat.albedo_color = cap_albedo
		if not top_mat.emission.is_equal_approx(cap_c):
			top_mat.emission = cap_c
		if not is_equal_approx(top_mat.emission_energy_multiplier,cap_e):
			top_mat.emission_energy_multiplier = cap_e


# ==============================================================================
# 6. 2D -> 3D CROSS-DIMENSIONAL EVENT HANDLERS & BREAKOUT FINALE
# ==============================================================================
func _on_2d_question_hit(_wx: float) -> void:
	rgb_wave_t = clock
	screen_flash_t = 0.36
	screen_flash_col = Color(1.0, 0.86, 0.36)
	GameJuice.add_trauma(0.16)
	_refresh_hud()
	GameUI.pulse_hud(hud_label)


func _on_2d_coin_collected(_total: int) -> void:
	_refresh_hud()


func _on_2d_enemy_defeated(_kind: String) -> void:
	screen_flash_t = 0.28
	screen_flash_col = Color(0.54, 1.0, 0.70)
	GameJuice.add_trauma(0.14)
	_show_toast("漂亮！击退了屏幕里的小怪！", 1.8)


func _on_2d_checkpoint_reached() -> void:
	rgb_wave_t = clock
	screen_flash_t = 0.45
	screen_flash_col = Color(1.0, 0.68, 0.86)
	GameJuice.add_trauma(0.20)
	_show_toast("★ 已激活存档小旗！前方是移动云台与终极旗杆！", 3.2)


func _on_2d_player_respawned(_cnt: int) -> void:
	spark_flash_t = 0.52
	screen_flash_t = 0.32
	screen_flash_col = Color(1.0, 0.72, 0.28)
	SoundFX.play("spark_zap", -7.5)
	GameJuice.add_trauma(0.18)
	GameJuice.spawn_splash(self, Vector3(p_pos.x, KEY_TOP_Y + 0.3, p_pos.z), Color(1.0, 0.88, 0.32), 10, 0.72, false)
	_show_toast("滋啦~ 键盘冒出小电花，TA 已安全回到存档点！", 2.4)


func _on_2d_flag_grabbed() -> void:
	held_key_idx = -1
	phase = "breakout_buildup"
	screen_flash_t = 0.40
	screen_flash_col = Color(1.0, 0.84, 0.42)
	_show_toast("抓到终极旗杆啦！等等——旗杆正带着 TA 冲破屏幕顶端！", 3.0)


func _on_2d_breakout_top_reached(screen_u: float) -> void:
	phase = "catch_fall"
	fall_t = 0.0
	catch_caught = false
	screen_flash_t = 0.65
	screen_flash_col = Color(1.0, 0.48, 0.84)
	SoundFX.play("screen_break", -4.0)
	GameJuice.add_trauma(0.54)

	var bx := lerpf(-MONITOR_W * 0.5, MONITOR_W * 0.5, screen_u)
	var by := MONITOR_TOP_Y - 0.10
	var bz := MONITOR_Z + 0.05

	# 1. Spawn the real 3D Pixel Flagpole erupting UP out of the monitor's top bezel!
	_spawn_3d_breakout_flagpole(Vector3(bx, by, bz))

	# 2. Burst 38 colorful glowing 3D pixel shards exploding out of the breached screen top!
	_spawn_breakout_pixel_shards(Vector3(bx, by + 0.25, bz + 0.15))

	# 3. Materialize full 3D Chibi3D Partner (inheriting saved WardrobeData outfits!) leaping out!
	partner_model = Chibi3D.create(partner_role)
	partner_model.scale = Vector3.ONE * 0.78
	fall_start_pos = Vector3(bx, by + 0.40, bz + 0.35)
	partner_model.position = fall_start_pos
	partner_model.set_waving(1)
	add_child(partner_model)

	# 4. Light up the Golden Catch Ring on the keyboard & show urgent joyful prompt (hide lower toast so zero duplicate text!)
	catch_target_xz = Vector2(clampf(bx * 0.32, -2.0, 2.0), 2.55)
	if catch_ring_node:
		catch_ring_node.position = Vector3(catch_target_xz.x, KEY_TOP_Y + 0.06, catch_target_xz.y)
		catch_ring_node.visible = true
	if toast_panel:
		toast_panel.visible = false
		toast_timer = 0.0
	if catch_banner:
		catch_banner.visible = true


func _spawn_3d_breakout_flagpole(origin: Vector3) -> void:
	if breakout_flag_node and is_instance_valid(breakout_flag_node):
		breakout_flag_node.queue_free()
	breakout_flag_node = Node3D.new()
	breakout_flag_node.position = origin - Vector3(0.0, 2.6, 0.0)
	breakout_flag_target_y = origin.y
	add_child(breakout_flag_node)

	var pole_mat := _mat(Color(0.95, 0.97, 1.0), 0.22, 0.55, Color(0.82, 0.92, 1.0), 0.35)
	var gold_mat := _mat(Color(1.0, 0.84, 0.24), 0.18, 0.75, Color(1.0, 0.82, 0.24), 0.95)
	var flag_mat := _mat(Color(1.0, 0.36, 0.60), 0.35, 0.05, Color(1.0, 0.34, 0.58), 0.75)
	var heart_mat := _mat(Color(1.0, 0.96, 0.88), 0.25, 0.0, Color(1.0, 0.95, 0.86), 0.95)

	# Sturdy 3D pixel flagpole shaft protruding 3.0m above the top bezel (fits cleanly inside top frame!)
	_box(breakout_flag_node, Vector3(0.0, 1.55, 0.0), Vector3(0.22, 3.2, 0.22), pole_mat)
	# Iconic chunky pixel golden finial cube-orb
	_box(breakout_flag_node, Vector3(0.0, 3.25, 0.0), Vector3(0.52, 0.52, 0.52), gold_mat)
	# Waving pixel flag banner + pixel heart emblem
	breakout_flag_cloth = _box(breakout_flag_node, Vector3(0.98, 2.52, 0.0), Vector3(1.82, 1.04, 0.14), flag_mat)
	_box(breakout_flag_node, Vector3(0.96, 2.52, 0.08), Vector3(0.46, 0.38, 0.06), heart_mat)
	_box(breakout_flag_node, Vector3(0.96, 2.52, -0.08), Vector3(0.46, 0.38, 0.06), heart_mat)

	# Glowing shattered pixel rim fragments hugging the monitor top breach
	var crack_mat := _mat(Color(0.45, 0.92, 1.0), 0.2, 0.0, Color(0.42, 0.92, 1.0), 2.1)
	for i in range(8):
		var a := float(i) / 8.0 * TAU
		_box(breakout_flag_node, Vector3(cos(a) * 0.55, 0.15, sin(a) * 0.22), Vector3(0.26, 0.26, 0.26), crack_mat, Vector3(i * 18, i * 25, i * 14))


func _spawn_breakout_pixel_shards(origin: Vector3) -> void:
	var cols := [
		Color(0.36, 0.88, 1.0),
		Color(1.0, 0.84, 0.26),
		Color(1.0, 0.42, 0.68),
		Color(0.36, 0.94, 0.62),
		Color(1.0, 0.98, 0.92),
	]
	var bm := BoxMesh.new()
	bm.size = Vector3(0.32, 0.32, 0.32)
	for i in range(38):
		var c: Color = cols[i % cols.size()]
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = _mat(c, 0.25, 0.1, c, 1.5)
		mi.position = origin + Vector3(randf_range(-0.6, 0.6), randf_range(-0.2, 0.5), randf_range(-0.2, 0.3))
		mi.scale = Vector3.ONE * randf_range(0.55, 1.35)
		add_child(mi)
		pixel_shards.append({
			"node": mi,
			"vel": Vector3(randf_range(-6.5, 6.5), randf_range(3.5, 9.5), randf_range(1.2, 7.2)),
			"rot_v": Vector3(randf_range(-7, 7), randf_range(-7, 7), randf_range(-7, 7)),
			"age": 0.0,
			"life": randf_range(1.8, 3.0),
		})


func _step_catch_finale(dt: float) -> void:
	fall_t += dt
	var u := clampf(fall_t / fall_duration, 0.0, 1.0)

	# Smooth rocket-up of 3D flagpole out of top bezel
	if breakout_flag_node and is_instance_valid(breakout_flag_node):
		breakout_flag_node.position.y = lerpf(breakout_flag_node.position.y, breakout_flag_target_y, minf(1.0, dt * 8.0))
	if breakout_flag_cloth and is_instance_valid(breakout_flag_cloth):
		breakout_flag_cloth.rotation.y = sin(clock * 8.5) * 0.18

	# Pulse golden catch ring & banner
	if catch_ring_node and is_instance_valid(catch_ring_node):
		var sc := 1.0 + sin(clock * 7.5) * 0.09
		catch_ring_node.scale = Vector3(sc, 1.0, sc)
		catch_ring_node.rotation.y += dt * 1.4
	if catch_banner and is_instance_valid(catch_banner):
		catch_banner.modulate = Color(1.0, 0.94, 0.52).lerp(Color(1.0, 0.72, 0.84), 0.5 + 0.5 * sin(clock * 8.0))

	# Friendly magnetic catch assist: if player is near the ring, smoothly pull landing target to player!
	var dist_to_ring := Vector2(p_pos.x, p_pos.z).distance_to(catch_target_xz)
	if u > 0.45 and dist_to_ring < 2.6:
		catch_target_xz = catch_target_xz.lerp(Vector2(p_pos.x, p_pos.z), minf(1.0, dt * 4.5))
		if catch_ring_node:
			catch_ring_node.position.x = catch_target_xz.x
			catch_ring_node.position.z = catch_target_xz.y
	elif u > 0.78 and dist_to_ring > 1.25:
		# Romantic zero-fail assist: protagonist eagerly dashes toward TA in the final moments!
		var to_ring := (catch_target_xz - Vector2(p_pos.x, p_pos.z)).normalized()
		p_pos.x += to_ring.x * 7.5 * dt
		p_pos.z += to_ring.y * 7.5 * dt
		p_yaw = lerp_angle(p_yaw, atan2(to_ring.x, to_ring.y), minf(1.0, dt * 12.0))
		if player_model:
			player_model.position = p_pos
			player_model.rotation.y = p_yaw

	# Graceful slow-motion parabolic arc of 3D Partner from monitor top down to keyboard!
	if partner_model and is_instance_valid(partner_model):
		var target_3d := Vector3(catch_target_xz.x, KEY_TOP_Y + 0.16, catch_target_xz.y)
		# Ease-in-out glide so TA hangs magically high first, then floats gently down into arms!
		var horiz_u := ease(u, -1.6)
		var px := lerpf(fall_start_pos.x, target_3d.x, horiz_u)
		var pz := lerpf(fall_start_pos.z, target_3d.z, horiz_u)
		var arc_h := sin(u * PI) * 2.95
		var py := lerpf(fall_start_pos.y, target_3d.y, pow(u, 1.35)) + arc_h
		partner_model.position = Vector3(px, py, pz)
		partner_model.rotation.y = sin(u * TAU) * 0.45
		partner_model.update_anim(false, true, dt)
		# Trail cute golden-pink pixels behind falling 3D TA!
		if randf() < 0.42:
			GameJuice.spawn_splash(self, partner_model.position + Vector3(0, 0.4, 0), Color(1.0, 0.62, 0.82), 1, 0.35, false)

	# Caught!!
	if u >= 1.0 and not catch_caught:
		_enter_reunion()


func _enter_reunion() -> void:
	catch_caught = true
	phase = "reunion"
	reunion_t = 0.0
	if catch_ring_node:
		catch_ring_node.visible = false
	if catch_banner:
		catch_banner.visible = false
	if retro_2d:
		retro_2d.set_reunion_complete()

	SoundFX.play("catch_hug", -3.8)
	SoundFX.play("victory", -5.8)
	GameJuice.add_trauma(0.28)

	# Position couple side-by-side in the heart center of the glowing pink mechanical keyboard!
	var cx := clampf(catch_target_xz.x, -1.5, 1.5)
	var cz := clampf(catch_target_xz.y, 2.0, 3.2)
	# Float rotating 3D Chapter-8 Keepsake ("keycap_charm") proudly above both characters!
	var prize := Keepsake3D.create_static_model("keycap_charm", false)
	prize.name = "ReunionKeycapCharm"
	prize.position = Vector3(cx, KEY_TOP_Y + 2.02, cz)
	prize.scale = Vector3.ONE * 0.78
	add_child(prize)
	var tw_p := create_tween().set_loops()
	tw_p.tween_property(prize, "rotation:y", TAU, 3.2).from(0.0)
	var tw_b := create_tween().set_loops()
	tw_b.tween_property(prize, "position:y", KEY_TOP_Y + 2.16, 0.9).set_trans(Tween.TRANS_SINE)
	tw_b.tween_property(prize, "position:y", KEY_TOP_Y + 1.98, 0.9).set_trans(Tween.TRANS_SINE)
	if partner_model == null:
		partner_model = Chibi3D.create(partner_role)
		partner_model.scale = Vector3.ONE * 0.78
		add_child(partner_model)
	if player_model:
		player_model.position = Vector3(cx - 0.56, KEY_TOP_Y, cz)
		player_model.rotation.y = 0.24
		player_model.celebrate_time = 6.5
	if partner_model:
		partner_model.position = Vector3(cx + 0.56, KEY_TOP_Y, cz)
		partner_model.rotation.y = -0.24
		partner_model.celebrate_time = 6.5

	# Spawn celebratory rising 3D glowing hearts above the keyboard!
	var heart_cols := [Color(1.0, 0.40, 0.64), Color(1.0, 0.72, 0.84), Color(1.0, 0.86, 0.42)]
	for i in range(12):
		var hm := _make_3d_heart_mesh(heart_cols[i % heart_cols.size()])
		var bx := cx + randf_range(-2.6, 2.6)
		var bz := cz + randf_range(-1.1, 1.1)
		hm.position = Vector3(bx, KEY_TOP_Y + 0.8, bz)
		add_child(hm)
		reunion_hearts.append({
			"node": hm,
			"base": Vector3(bx, KEY_TOP_Y + 0.8, bz),
			"phase": float(i) / 12.0,
			"sc": randf_range(0.65, 1.15),
		})

	_show_toast("稳稳接住啦！整块机械键盘为你点亮粉色爱心 RGB！♥", 4.5)


func _step_reunion(dt: float) -> void:
	reunion_t += dt
	if breakout_flag_cloth and is_instance_valid(breakout_flag_cloth):
		breakout_flag_cloth.rotation.y = sin(clock * 6.5) * 0.16
	if player_model:
		player_model.update_anim(false, false, dt)
	if partner_model:
		partner_model.update_anim(false, false, dt)
	if reunion_t >= 3.35 and phase == "reunion":
		phase = "cleared"
		level_cleared.emit({
			"level": 8,
			"role": player_role,
			"time": elapsed_time,
			"key_stomps": key_stomps,
			"coins": retro_2d.coins if retro_2d else 0,
			"respawns": retro_2d.respawns if retro_2d else 0,
			"keepsake": true,
		})


func _update_camera(dt: float) -> void:
	var target_pos := cam_base_pos
	var target_look := cam_base_look
	var target_fov := 49.0

	if phase == "playing":
		# Subtle living parallax following 3D protagonist horizontally across the keyboard
		target_pos = cam_base_pos + Vector3(p_pos.x * 0.14, 0.0, 0.0)
		target_look = cam_base_look + Vector3(p_pos.x * 0.08, 0.0, 0.0)
	elif phase == "breakout_buildup" or phase == "catch_fall":
		# Pull back wider to frame the erupting 3D flagpole above the monitor + 3D TA falling to keyboard!
		target_pos = Vector3(0.0, 7.60, 16.95)
		target_look = Vector3(0.0, 5.15, -0.25)
		target_fov = 52.0
	elif phase == "reunion" or phase == "cleared":
		# Pull higher & slightly back so BOTH glowing heart keyboard AND full STAGE CLEAR monitor clear top HUD!
		if hint_label:
			hint_label.visible = false
		var mid_x := player_model.position.x + 0.56 if player_model else 0.0
		target_pos = Vector3(mid_x * 0.25, 7.65, 16.20)
		target_look = Vector3(mid_x * 0.18, 3.65, 1.00)
		target_fov = 48.0

	cam_cur_pos = cam_cur_pos.lerp(target_pos, minf(1.0, dt * 3.8))
	cam_cur_look = cam_cur_look.lerp(target_look, minf(1.0, dt * 3.8))
	cam_cur_fov = lerpf(cam_cur_fov, target_fov, minf(1.0, dt * 3.8))
	cam.fov = cam_cur_fov
	cam.look_at_from_position(cam_cur_pos, cam_cur_look, Vector3.UP)
	GameJuice.apply_camera_shake(cam, 0.24, 0.18)


func _animate_desk_props(dt: float) -> void:
	for w in steam_wisps:
		var wn: MeshInstance3D = w["node"]
		if not is_instance_valid(wn):
			continue
		var cyc := fmod(clock * 0.36 + float(w["phase"]), 1.0)
		wn.position = Vector3(sin(clock * 1.6 + float(w["phase"]) * 8.0) * 0.16, 1.72 + cyc * 1.65, cos(clock * 1.3 + float(w["phase"]) * 6.0) * 0.12)
		var sc := sin(cyc * PI) * (0.55 + cyc * 0.65)
		wn.scale = Vector3.ONE * maxf(0.02, sc)

	for m in dust_motes:
		var mn: MeshInstance3D = m["node"]
		if not is_instance_valid(mn):
			continue
		var b: Vector3 = m["base"]
		var ph: float = float(m["phase"])
		mn.position = b + Vector3(sin(clock * 0.7 + ph) * 0.38, sin(clock * 1.1 + ph) * 0.24, cos(clock * 0.6 + ph) * 0.30)

	if screen_flash_t > 0.0:
		screen_flash_t = maxf(0.0, screen_flash_t - dt)
	if screen_light:
		if heart_rgb_blend > 0.1:
			screen_light.light_color = Color(1.0, 0.56, 0.78)
			screen_light.light_energy = 1.45
		elif screen_flash_t > 0.0:
			var fu := clampf(screen_flash_t / 0.35, 0.0, 1.0)
			screen_light.light_color = Color(0.45, 0.82, 1.0).lerp(screen_flash_col, fu)
			screen_light.light_energy = .31 + fu * 0.78
		else:
			screen_light.light_color = Color(0.45, 0.82, 1.0)
			screen_light.light_energy = .31 + sin(clock * 3.2) * 0.08


func _animate_pixel_shards(dt: float) -> void:
	for i in range(pixel_shards.size() - 1, -1, -1):
		var sh: Dictionary = pixel_shards[i]
		var n: MeshInstance3D = sh["node"]
		if not is_instance_valid(n):
			pixel_shards.remove_at(i)
			continue
		sh["age"] += dt
		if float(sh["age"]) >= float(sh["life"]):
			n.queue_free()
			pixel_shards.remove_at(i)
			continue
		var v: Vector3 = sh["vel"]
		v.y -= 14.5 * dt
		sh["vel"] = v
		n.position += v * dt
		if n.position.y < 0.22 and v.y < 0.0:
			n.position.y = 0.22
			sh["vel"].y = -v.y * 0.42
			sh["vel"].x *= 0.72
			sh["vel"].z *= 0.72
		n.rotation += sh["rot_v"] * dt
		var rem := 1.0 - pow(float(sh["age"]) / float(sh["life"]), 2.5)
		n.scale = Vector3.ONE * maxf(0.02, rem)


func _animate_reunion_hearts(_dt: float) -> void:
	for h in reunion_hearts:
		var hn: MeshInstance3D = h["node"]
		if not is_instance_valid(hn):
			continue
		var cyc := fmod(clock * 0.42 + float(h["phase"]), 1.0)
		var b: Vector3 = h["base"]
		hn.position = b + Vector3(sin(clock * 2.6 + float(h["phase"]) * 9.0) * 0.26, cyc * 2.8, 0.0)
		hn.rotation.y = clock * 1.4 + float(h["phase"]) * TAU
		hn.scale = Vector3.ONE * maxf(0.02, sin(cyc * PI) * float(h["sc"]))


func _make_3d_heart_mesh(col: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	for i in range(20):
		var a := float(i) / 20.0 * TAU
		var hx := 16.0 * pow(sin(a), 3.0) * 0.014
		var hy := (13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) * 0.014
		pts.append(Vector3(hx, hy, 0.0))
	var cf := Vector3(0.0, 0.02, 0.065)
	var cb := Vector3(0.0, 0.02, -0.065)
	for i in range(pts.size()):
		var nx := (i + 1) % pts.size()
		st.add_vertex(cf); st.add_vertex(pts[i]); st.add_vertex(pts[nx])
		st.add_vertex(cb); st.add_vertex(pts[nx]); st.add_vertex(pts[i])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat(col, 0.22, 0.0, col, 1.35)
	return mi
