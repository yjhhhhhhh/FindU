extends Node3D
class_name Level6Scene

## Level 6: 微光甜品夜（五件套手作晚餐）— Boutique Freeform Craft & 360° Showcase Edition
## 1. 唐沫「清柠」: Pour luminous citrus-gold tea & ice -> freely place lime slices ANYWHERE inside
##    the cup (bottom, middle, top, 360° around!) -> 360° Showcase!
## 2. 唐沫「馥苏」: Pour ruby perilla-peach tea -> swirl flush zero-gap ivory cheese foam -> 360° Showcase!
## 3. 芒果薄脆白玉绵绵冰: Overhead ice shaver cascades real snow flakes bottom-up -> freely place any number
##    of Mango, Cornflakes & White Mochi (no count limits, no auto-switch, complete anytime!) -> 360° Showcase!
## 4. 红心芭乐芒果双拼绵绵冰: Overhead ice shaver -> freely place Red-Heart Guava, Mango, glossy Hawthorn
##    cubes (小块山楂) & fresh Mint sprigs (翠绿薄荷) -> 360° Showcase!
## 5. 开心果巴斯克蛋糕: Place photo-accurate non-lava Pistachio Basque wedge -> freely place Chamomile
##    Mini Daisy & pistachio crumbs anywhere on top -> 360° Showcase!
## Finale: Every dish preserves YOUR custom placements on the walnut dining table, framed by soft
## low-opacity floating 3D hearts, welcoming TA through the wind-chime door for dinner!

signal level_cleared(stats: Dictionary)
signal back_to_select
signal restart_level

const DISH_NAMES := [
	"唐沫 · 清柠",
	"唐沫 · 馥苏",
	"芒果薄脆白玉绵绵冰",
	"红心芭乐芒果双拼绵绵冰",
	"开心果巴斯克蛋糕",
]

var role: String = "boy"
var partner_role: String = "girl"

# Phases: "intro" -> "craft" -> "dish_showcase" -> ... -> "plating" -> "reunion" -> "done"
var phase: String = "intro"
var intro_t: float = 0.0
var intro_stage: int = 0
var dish_idx: int = 0
var sub_step: int = 0
var elapsed_time: float = 0.0
var finish_time: float = 0.0
var cleared: bool = false

# Precision tracking
var score_sum: float = 0.0
var score_steps: int = 0
var craft_score: float = 100.0

# Interactive cooking state
var meter_val: float = 0.0
var meter_dir: float = 1.0
var is_holding: bool = false
var hold_sfx_cd: float = 0.0
var shave_progress: float = 0.0
var last_mouse_pos := Vector2.ZERO
var step_lock_t: float = 0.0

# 360-degree Orbital Camera Control + Smooth Scroll-Wheel Zoom (crafting, placement & showcase!)
var orbit_enabled: bool = false
var orbit_dragging: bool = false
var orbit_drag_last := Vector2.ZERO
var orbit_yaw: float = 0.0
var orbit_pitch: float = 0.42
var orbit_dist: float = 1.85
var orbit_pivot := Vector3(0.0, 1.316, 0.0)
var cam_zoom: float = 1.0

# Freeform Unlimited Custom Placement Mode (zero required counts, zero auto-switch!)
var placement_mode: bool = false
var active_tool_idx: int = 0
var tool_count: int = 0
var placed_counts: Array[int] = []
var ghost_preview: Node3D = null
var ghost_valid: bool = false
var ghost_local_pos := Vector3.ZERO
var ghost_local_rot := Vector3.ZERO

# Per-Dish 360° Showcase state
var showcase_light: OmniLight3D
var showcase_sparkles: Array[Dictionary] = []
var showcase_auto_rot: bool = true

# Falling shaved-ice snowflakes
var falling_flakes: Array[Dictionary] = []
var flake_mesh: SphereMesh
var flake_mat: StandardMaterial3D
var flake_spawn_cd: float = 0.0

# 3D Scene References
var camera: Camera3D
var cam_pos_target := Vector3(0.0, 1.88, 2.12)
var cam_look_target := Vector3(0.0, 1.18, 0.0)
var cam_look_curr := Vector3(0.0, 1.18, 0.0)

var player_model: Chibi3D
var partner_model: Chibi3D
var door_pivot: Node3D
var door_chime_node: Node3D
var chime_ring_t: float = 0.0

var prep_anchor: Node3D
var current_dish_data: Dictionary = {}
const POUR_LIP_Y := .726
var pour_stream_node: Node3D
var flow_material: ShaderMaterial
var pour_drops: Array[MeshInstance3D] = []
var pour_stream_mat: StandardMaterial3D
var shaver_node: Node3D
var shaver_crank: Node3D
var plating_targets: Array[Vector3] = []
var finished_dishes: Array[Node3D] = []
var floating_hearts: Array[Dictionary] = []

# Reunion state
var plating_t: float = 0.0
var reunion_t: float = 0.0
var reunion_stage: int = 0
var mood_badge: Node3D
var mood_tier: int = 1
var mood_name: String = "星星眼超心动"
var mood_quote: String = ""

# HUD Nodes
var ui_layer: CanvasLayer
var hud_label: Label
var hint_label: Label
var toast_panel: Control
var toast_label: Label
var toast_timer: float = 0.0

var action_panel: PanelContainer
var step_title_lbl: Label
var step_sub_lbl: Label
var bar_wrap: Control
var bar_bg: ColorRect
var bar_zone: ColorRect
var bar_fill: ColorRect
var bar_needle: ColorRect
var tool_row: HBoxContainer
var tool_btns: Array[Button] = []
var done_place_btn: Button
var primary_action_btn: Button
var showcase_next_btn: Button


func init_role(p_role: String) -> void:
	role = p_role
	partner_role = "girl" if role == "boy" else "boy"


func _ready() -> void:
	flake_mesh = SphereMesh.new()
	flake_mesh.radius = 0.032; flake_mesh.height = 0.064; flake_mesh.radial_segments = 6; flake_mesh.rings = 4
	flake_mat = _mat(Color(0.99, 0.98, 0.94), 0.65, 0.0, Color(0.95, 0.95, 0.92), 0.18)

	_build_sky_and_lighting()
	_build_cafe_world()
	_build_characters_and_tools()
	_build_camera()
	_build_hud()
	_start_intro()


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
	mi.mesh = CraftMesh.rounded(sz,.022)
	mi.material_override = mat
	mi.position = pos; mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, pos: Vector3, tr: float, br: float, h: float, mat: Material, seg: int = 20, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = tr; cm.bottom_radius = br; cm.height = h; cm.radial_segments = seg
	mi.mesh = cm; mi.material_override = mat
	mi.position = pos; mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, pos: Vector3, sc: Vector3, mat: Material, seg: int = 12, rings: int = 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5; sm.height = 1.0; sm.radial_segments = seg; sm.rings = rings
	mi.mesh = sm; mi.material_override = mat
	mi.position = pos; mi.scale = sc
	parent.add_child(mi)
	return mi


func _make_3d_heart_mesh(col: Color, alpha: float = 0.34) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	for i in range(20):
		var a := float(i) / 20.0 * TAU
		var hx := 16.0 * pow(sin(a), 3.0) * 0.0085
		var hy := (13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) * 0.0085
		pts.append(Vector3(hx, hy, 0.0))
	var cf := Vector3(0, 0.014, 0.036)
	var cb := Vector3(0, 0.014, -0.036)
	for i in range(pts.size()):
		var n := (i + 1) % pts.size()
		st.add_vertex(cf); st.add_vertex(pts[i]); st.add_vertex(pts[n])
		st.add_vertex(cb); st.add_vertex(pts[n]); st.add_vertex(pts[i])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _mat(col, 0.25, 0.0, col, 0.38, alpha)
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = m
	return mi


func _build_sky_and_lighting() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.04, 0.07, 0.16)
	smat.sky_horizon_color = Color(0.11, 0.17, 0.30)
	smat.ground_bottom_color = Color(0.04, 0.06, 0.12)
	smat.ground_horizon_color = Color(0.08, 0.12, 0.22)
	sky.sky_material = smat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.43, 0.40)
	env.ambient_light_energy = 0.44
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var warm_key := DirectionalLight3D.new()
	warm_key.light_color = Color(1.0, 0.90, 0.76)
	warm_key.light_energy = .43
	CraftMesh.stage_shadows(warm_key,14.)
	warm_key.rotation_degrees = Vector3(-48, 26, 0)
	add_child(warm_key)

	var cool_rim := DirectionalLight3D.new()
	cool_rim.light_color = Color(0.48, 0.68, 0.98)
	cool_rim.light_energy = 0.30
	cool_rim.rotation_degrees = Vector3(-22, -148, 0)
	add_child(cool_rim)


func _build_cafe_world() -> void:
	var floor_wood := HomeFurniture3D.surface(Color("96634c"),HomeFurniture3D.Finish.PLANKS)
	var wall_cream := HomeFurniture3D.surface(Color("e8cfaf"),HomeFurniture3D.Finish.PLASTER)
	var walnut_bar := HomeFurniture3D.wood_mat(Color("643b2e"))
	var walnut_table := HomeFurniture3D.wood_mat(Color("9a5e41"))
	Atelier.street(self,Vector3(0,0,-10.5),0.)
	Atelier.street(self,Vector3(11.5,0,1.),-PI*.5)
	Atelier.panel(self,Vector3(-1.4,0,-3.2),6.8,1.28,Color("346259"))
	Atelier.panel(self,Vector3(4.71,0,-3.265),1.7,1.28,Color("346259"))
	Atelier.garland(self,Vector3(-3.85,3.22,-2.88),5.5)
	HomeFurniture3D.add_wall_painting(self,Vector3(1.44,2.03,-3.19),Vector2(.776,1.034),0,preload("res://assets/home/fern.svg"))
	HomeFurniture3D.add_wall_painting(self,Vector3(4.74,2.17,-3.19),Vector2(1.33,1.1),0,preload("res://assets/home/moon_river.svg"))
	HomeFurniture3D.add_potted_plant(self,Vector3(4.58,0,-2.61),1.49,Color("b66648"),Color("397454"),true)
	HomeFurniture3D.add_potted_plant(self,Vector3(1.41,0,-2.63),1.06)
	HomeFurniture3D.add_potted_plant(self,Vector3(-1.38,.935,-.28),.568,Color("fffadc"),Color("537f42"),true)
	for i in range(3):
		Atelier.canister(self,Vector3(-1.43+i*.287,.935,.19),[Color("346964"),Color("b55d43"),Color("d39b49")][i],.94-i*.129)
	var brass_mat := _mat(Color(0.92, 0.78, 0.42), 0.24, 0.80, Color(0.88, 0.72, 0.34), 0.15)
	var glass_mat := _mat(Color(0.76, 0.88, 0.98), 0.08, 0.08, Color(0.30, 0.46, 0.66), 0.08, 0.22)
	var lamp_glow := _mat(Color(1.0, 0.90, 0.62), 0.18, 0.0, Color(1.0, 0.82, 0.44), 2.2)

	_box(self, Vector3(0.5, -0.1, 0.0), Vector3(11.5, 0.2, 9.5), floor_wood)
	_box(self, Vector3(-1.4, 2.2, -3.4), Vector3(6.8, 4.4, 0.24), wall_cream)
	_box(self, Vector3(-1.4, 0.65, -3.26), Vector3(6.8, 1.3, 0.08), walnut_bar)
	_box(self, Vector3(-4.6, 2.2, 0.0), Vector3(0.24, 4.4, 9.0), wall_cream)

	# Right wall with large night window
	_box(self, Vector3(5.6, 0.55, 0.0), Vector3(0.24, 1.1, 9.0), walnut_bar)
	_box(self, Vector3(5.6, 3.65, 0.0), Vector3(0.24, 1.5, 9.0), wall_cream)
	_box(self, Vector3(5.55, 2.0, 0.0), Vector3(0.06, 1.85, 6.2), glass_mat)
	for wz in [-3.1, -1.0, 1.1, 3.1]:
		_box(self, Vector3(5.52, 2.0, wz), Vector3(0.14, 1.95, 0.12), walnut_bar)

	# Evening street outside windows
	var night_road := _mat(Color(0.10, 0.12, 0.18), 0.88)
	_box(self, Vector3(7.6, -0.15, -3.0), Vector3(6.0, 0.2, 14.0), night_road)
	for lp in [Vector3(7.2, 2.6, -2.5), Vector3(7.5, 2.5, 1.6), Vector3(3.4, 2.7, -5.8)]:
		_cyl(self, Vector3(lp.x, 1.3, lp.z), 0.07, 0.09, 2.6, _mat(Color(0.18, 0.20, 0.24), 0.5, 0.6), 8)
		_sphere(self, lp, Vector3(0.36, 0.36, 0.36), lamp_glow, 10, 6)

	# Wide 1.80m Glass Café Entrance Door + Brass Wind Chime
	_box(self, Vector3(4.76, 2.2, -3.4), Vector3(1.84, 4.4, 0.24), wall_cream)
	_box(self, Vector3(2.95, 3.45, -3.4), Vector3(1.90, 1.9, 0.24), wall_cream)
	door_pivot = Node3D.new()
	door_pivot.position = Vector3(2.05, 0.0, -3.32)
	add_child(door_pivot)
	_box(door_pivot, Vector3(0.88, 1.28, 0.0), Vector3(1.66, 2.48, 0.06), glass_mat)
	_box(door_pivot, Vector3(0.06, 1.28, 0.0), Vector3(0.12, 2.52, 0.10), walnut_bar)
	_box(door_pivot, Vector3(1.70, 1.28, 0.0), Vector3(0.12, 2.52, 0.10), walnut_bar)
	_box(door_pivot, Vector3(0.88, 2.48, 0.0), Vector3(1.76, 0.12, 0.10), walnut_bar)
	_box(door_pivot, Vector3(0.88, 0.25, 0.0), Vector3(1.76, 0.50, 0.10), walnut_bar)
	_cyl(door_pivot, Vector3(1.52, 1.15, 0.09), 0.025, 0.025, 0.32, brass_mat, 10)

	door_chime_node = Node3D.new()
	door_chime_node.position = Vector3(2.90, 2.62, -3.18)
	add_child(door_chime_node)
	_cyl(door_chime_node, Vector3(0, 0, 0), 0.09, 0.09, 0.03, walnut_bar, 12)
	for ci in range(4):
		var ca := float(ci) / 4.0 * TAU
		_cyl(door_chime_node, Vector3(cos(ca) * 0.055, -0.14, sin(ca) * 0.055), 0.011, 0.011, 0.24, brass_mat, 8)

	# Rear Wooden Shelf & Decorative Jars
	for sy in [1.55, 2.28]:
		_box(self, Vector3(-1.2, sy, -3.14), Vector3(4.2, 0.08, 0.36), walnut_bar)
	var jar_cols := [Color(0.96, 0.78, 0.42), Color(0.82, 0.24, 0.34), Color(0.68, 0.84, 0.52), Color(0.94, 0.90, 0.80)]
	for ji in range(6):
		var jx := -2.85 + float(ji) * 0.64
		Atelier.canister(self,Vector3(jx,1.59,-3.12),jar_cols[ji%4].darkened(.21),1.0+.17*sin(ji*4.))
		if ji%3==0:
			HomeFurniture3D.add_potted_plant(self,Vector3(jx,2.32,-3.12),.54)
		else:
			Atelier.canister(self,Vector3(jx,2.32,-3.12),jar_cols[(ji+2)%4].darkened(.17),.91)

	# Prep Bar Counter & Warm Oatmeal Linen Prep Mat (clean clearance from left dining chair at x=0.99!)
	_box(self, Vector3(-0.45, 0.44, 0.0), Vector3(2.44, 0.88, 1.18), walnut_bar)
	_box(self, Vector3(-0.45, 0.90, 0.0), Vector3(2.54, 0.07, 1.28), walnut_table)
	_box(self, Vector3(0.0, 0.942, 0.0), Vector3(1.18, 0.012, 0.92), HomeFurniture3D.surface(Color("dfbc8e"),HomeFurniture3D.Finish.PLAID,2.))
	prep_anchor = Node3D.new()
	prep_anchor.position = Vector3(0.0, 0.95, 0.0)
	add_child(prep_anchor)

	# Round Walnut Dining Table & Two Wooden Chairs
	var tbl_pos := Vector3(2.65, 0.0, 0.28)
	_cyl(self, tbl_pos + Vector3(0, 0.78, 0), 1.18, 1.18, 0.08, walnut_table, 40)
	_cyl(self, tbl_pos + Vector3(0, 0.39, 0), 0.14, 0.22, 0.76, walnut_bar, 16)
	_cyl(self, tbl_pos + Vector3(0, 0.04, 0), 0.56, 0.62, 0.08, walnut_bar, 24)
	_build_cafe_chair(tbl_pos + Vector3(-1.42, 0.0, 0.05), 90.0, walnut_bar)
	_build_cafe_chair(tbl_pos + Vector3(1.42, 0.0, -0.05), -90.0, walnut_bar)

	_cyl(self,tbl_pos+Vector3.UP*.742,1.182,1.17,.026,brass_mat,64)
	_cyl(self,tbl_pos+Vector3.UP*.699,1.131,1.11,.079,walnut_bar,64)
	_box(self,Vector3(2.65,.821,.03),Vector3(.45,.005,1.91),HomeFurniture3D.surface(Color("588982"),HomeFurniture3D.Finish.LINEN))
	var tray := DessertModels3D.build_walnut_tray_and_cutlery()
	tray.position = tbl_pos + Vector3(0.0, 0.822, 0.26)
	tray.scale = Vector3.ONE * 0.80
	add_child(tray)

	var ty := tbl_pos.y + 0.822
	plating_targets = [
		tbl_pos + Vector3(-0.60, ty, -0.42),
		tbl_pos + Vector3(-0.08, ty, -0.46),
		tbl_pos + Vector3(-0.34, ty + 0.036, 0.26),
		tbl_pos + Vector3(0.54, ty, -0.40),
		tbl_pos + Vector3(0.30, ty + 0.036, 0.10),
	]

	# Two Warm Brass Pendant Lamps
	for lpos in [Vector3(0.0, 2.55, 0.0), tbl_pos + Vector3(0.0, 2.55, 0.0)]:
		_cyl(self, lpos + Vector3(0, 0.85, 0), 0.014, 0.014, 1.7, brass_mat, 8)
		_cyl(self, lpos + Vector3(0, 0.06, 0), 0.14, 0.34, 0.22, brass_mat, 18)
		_sphere(self, lpos + Vector3(0, -0.04, 0), Vector3(0.22, 0.20, 0.22), lamp_glow, 12, 8)
		var pl := OmniLight3D.new()
		pl.light_color = Color(1.0, 0.85, 0.58)
		pl.light_energy = .316
		pl.omni_range = 6.2
		pl.position = lpos + Vector3(0, -0.18, 0)
		add_child(pl)

	# Dedicated warm spotlight that brightens smoothly during per-dish 360° Showcase!
	showcase_light = OmniLight3D.new()
	showcase_light.light_color = Color(1.0, 0.94, 0.78)
	showcase_light.light_energy = 0.0
	showcase_light.omni_range = 3.2
	showcase_light.position = Vector3(0.0, 1.85, 0.65)
	add_child(showcase_light)


func _build_cafe_chair(pos: Vector3, yaw_deg: float, wood_mat: Material) -> void:
	var ch := Node3D.new()
	ch.position = pos
	ch.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	add_child(ch)
	var cushion := _mat(Color(0.86, 0.74, 0.58), 0.86)
	_box(ch, Vector3(0, 0.44, 0), Vector3(0.56, 0.07, 0.54), wood_mat)
	_box(ch, Vector3(0, 0.49, 0), Vector3(0.48, 0.05, 0.46), cushion)
	_box(ch, Vector3(0, 0.86, -0.24), Vector3(0.56, 0.46, 0.06), wood_mat)
	for lx in [-0.23, 0.23]:
		for lz in [-0.22, 0.22]:
			_cyl(ch, Vector3(lx, 0.22, lz), 0.032, 0.026, 0.44, wood_mat, 8)


func _build_characters_and_tools() -> void:
	player_model = Chibi3D.create(role)
	player_model.position = Vector3(-.99,0.,-1.22)
	player_model.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	player_model.scale = Vector3.ONE * 0.94
	add_child(player_model)

	partner_model = Chibi3D.create(partner_role)
	partner_model.position = Vector3(2.90, 0.0, -4.45)
	partner_model.rotation_degrees = Vector3(0.0, 0.0, 0.0)
	partner_model.scale = Vector3.ONE * 0.94
	partner_model.visible = false
	add_child(partner_model)

	_build_pour()

	# Overhead Vintage Hand-Crank Shaved-Ice Machine positioned RIGHT ABOVE the bingsu bowl!
	shaver_node = Node3D.new()
	shaver_node.position = Vector3(0.0, 0.0, 0.0)
	shaver_node.visible = false
	prep_anchor.add_child(shaver_node)
	var retro_mint := _mat(Color(0.54, 0.80, 0.72), 0.28, 0.22)
	var chrome_m := _mat(Color(0.90, 0.92, 0.95), 0.16, 0.88)
	var ice_block_m := _mat(Color(0.92, 0.98, 1.0), 0.08, 0.04, Color.BLACK, 0.0, 0.72)
	_cyl(shaver_node, Vector3(0.0, 0.04, -0.46), 0.22, 0.26, 0.08, retro_mint, 16)
	_cyl(shaver_node, Vector3(0.0, 0.48, -0.46), 0.055, 0.068, 0.86, retro_mint, 12)
	_box(shaver_node, Vector3(0.0, 0.92, -0.22), Vector3(0.24, 0.14, 0.56), retro_mint)
	_cyl(shaver_node, Vector3(0.0, 1.04, 0.0), 0.16, 0.16, 0.24, chrome_m, 18)
	_cyl(shaver_node, Vector3(0.0, 1.06, 0.0), 0.13, 0.13, 0.20, ice_block_m, 14)
	_cyl(shaver_node, Vector3(0.0, 0.83, 0.0), 0.14, 0.09, 0.10, chrome_m, 16)
	shaver_crank = Node3D.new()
	shaver_crank.position = Vector3(0.15, 0.94, -0.02)
	shaver_node.add_child(shaver_crank)
	_cyl(shaver_crank, Vector3(0.02, 0.12, 0.0), 0.016, 0.016, 0.24, chrome_m, 10)
	_sphere(shaver_crank, Vector3(0.06, 0.24, 0.0), Vector3(0.08, 0.08, 0.08), _mat(Color(0.92, 0.40, 0.34), 0.32), 10, 6)


func _build_pour() -> void:
	pour_stream_node = Node3D.new()
	pour_stream_node.hide()
	prep_anchor.add_child(pour_stream_node)
	var profile := []
	for i in 41:
		profile.append(Vector2(1, i / 40.0))
	flow_material = ShaderMaterial.new()
	flow_material.shader = preload("res://assets/shaders/tea_flow.gdshader")
	var stream := CraftMesh.put(pour_stream_node, HomeFurniture3D.lathed_mesh(profile, 16), Vector3.UP * POUR_LIP_Y, flow_material)
	stream.extra_cull_margin = 1.0
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pour_stream_mat = _mat(Color.WHITE, .15)
	for i in 6:
		pour_drops.append(_sphere(pour_stream_node, Vector3.ZERO, Vector3.ONE*.012, pour_stream_mat))
	# A glazed porcelain pitcher with the lip centered on the outlet.
	var pitcher := Node3D.new()
	pour_stream_node.add_child(pitcher)
	pitcher.rotation.z = deg_to_rad(57)
	pitcher.position = Vector3(.14, POUR_LIP_Y, 0) - pitcher.basis * Vector3(-.235,.139,0)
	var glaze := _mat(Color("417978"), .23, .12)
	var gold := _mat(Color("d79a44"), .27, .56)
	var porcelain := _mat(Color("f5e4cb"), .27)
	var body := [Vector2(.002,-.14),Vector2(.115,-.14),Vector2(.147,-.116),Vector2(.154,-.077),Vector2(.14,.034),Vector2(.12,.115),Vector2(.127,.136),Vector2(.114,.136),Vector2(.108,.11),Vector2(.12,.04)]
	CraftMesh.put(pitcher, HomeFurniture3D.lathed_mesh(body), Vector3.ZERO, glaze)
	_cyl(pitcher, Vector3.UP * .136, .127, .127, .009, gold, 32)
	_cyl(pitcher, Vector3.DOWN * .094, .156, .153, .018, porcelain, 32)
	var spout: Array[Vector3] = [Vector3(-.106,.014,0),Vector3(-.162,.064,0),Vector3(-.193,.117,0),Vector3(-.235,.139,0)]
	CraftMesh.put(pitcher, HomeFurniture3D.swept_tube(spout,.036), Vector3.ZERO, glaze)
	_cyl(pitcher, spout[-1], .038, .037, .012, gold, 24, Vector3(0,0,62))
	_cyl(pitcher, spout[-1]+Vector3(-.007,.004,0), .029, .029, .006, pour_stream_mat, 20, Vector3(0,0,62))
	var handle: Array[Vector3] = []
	for i in 15:
		var a := PI*i/14.0
		handle.append(Vector3(.124+.097*sin(a), .008+.086*cos(a),0))
	CraftMesh.put(pitcher, HomeFurniture3D.swept_tube(handle,.019), Vector3.ZERO, gold)


func _fill_tea(fraction: float, tea: Node3D, full_height: float) -> void:
	# Raise the two tapered sections independently. Their outer edges stay inside the glass.
	var fill := full_height * fraction
	for i in 2:
		var segment := tea.get_child(i) as MeshInstance3D
		var base := .09 * i
		var h := minf(fill,.09) if i == 0 else fill-base
		segment.visible = h > .0001
		if segment.visible:
			var shape := segment.mesh as CylinderMesh
			shape.height = h
			shape.top_radius = DessertModels3D.cup_inner_radius_at_y(.02 + base + h)
			segment.position.y = base + h * .5


func _update_pour(tea: Node3D) -> void:
	var fraction := maxf(.04, meter_val)
	var full_height := .486 if dish_idx == 0 else .378
	_fill_tea(fraction, tea, full_height)
	var surface := tea.position.y + fraction * full_height
	pour_stream_node.transform = (current_dish_data["root"] as Node3D).transform
	flow_material.set_shader_parameter("tea_color", pour_stream_mat.albedo_color)
	flow_material.set_shader_parameter("fall", POUR_LIP_Y - surface + .005)
	for i in pour_drops.size():
		var drop := pour_drops[i]
		var t := fmod(elapsed_time * (3.2 + .13*i) + i * .37, 1.0)
		var a := i * 2.4 + elapsed_time * .52
		var r := .014 + .059 * t
		drop.position = Vector3(-.021 + cos(a)*r, surface + .124*t*(1.0-t), sin(a)*r)
		drop.scale = Vector3(.010,.015,.010) * (.25+.75*sin(t*PI))


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 38.0
	add_child(camera)
	cam_pos_target = Vector3(0.0, 1.88, 2.12)
	cam_look_target = Vector3(0.0, 1.18, 0.0)
	cam_look_curr = cam_look_target
	camera.look_at_from_position(cam_pos_target, cam_look_target, Vector3.UP)


func _build_hud() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 1
	add_child(ui_layer)

	var hud_parts := GameUI.build_level_hud(ui_layer, Color(1.0, 0.82, 0.48), _open_settings)
	hud_label = hud_parts["hud_label"]
	hint_label = hud_parts["hint_label"]
	hint_label.text = "左键制作/摆盘  ·  右键/Q/E 旋转  ·  滚轮缩放  ·  ESC"
	toast_panel = hud_parts["toast_panel"]
	toast_label = hud_parts["toast_label"]
	toast_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	toast_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	toast_panel.grow_vertical = Control.GROW_DIRECTION_END
	toast_panel.custom_minimum_size = Vector2(400, 82)
	toast_panel.offset_left = -420
	toast_panel.offset_right = -20
	toast_panel.offset_top = 62
	toast_panel.offset_bottom = 144
	toast_label.position = Vector2(20, 8)
	toast_label.size = Vector2(360, 66)
	toast_panel.visible = false

	var root_ctrl: Control = hud_parts["root"]

	action_panel = PanelContainer.new()
	action_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	action_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	action_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	action_panel.offset_left = -410; action_panel.offset_right = 410
	action_panel.offset_top = -156; action_panel.offset_bottom = -14
	action_panel.add_theme_stylebox_override("panel", GameUI.make_chamfer_panel_style(
		Color(0.07, 0.11, 0.13, 0.94), Color(0.94, 0.80, 0.48, 0.92), 12, 14
	))
	root_ctrl.add_child(action_panel)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 7)
	action_panel.add_child(vb)

	step_title_lbl = Label.new()
	step_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameUI.style_floating_label(step_title_lbl, 19, Color(1.0, 0.94, 0.76), 4)
	vb.add_child(step_title_lbl)

	step_sub_lbl = Label.new()
	step_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	GameUI.style_floating_label(step_sub_lbl, 13, Color(0.84, 0.90, 0.88), 3)
	vb.add_child(step_sub_lbl)

	# Precision Timing / Pour / Shave Gauge
	bar_wrap = Control.new()
	bar_wrap.custom_minimum_size = Vector2(540, 22)
	bar_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(bar_wrap)

	bar_bg = ColorRect.new()
	bar_bg.size = Vector2(540, 18); bar_bg.position = Vector2(0, 2)
	bar_bg.color = Color(0.12, 0.18, 0.20, 0.95)
	bar_wrap.add_child(bar_bg)

	bar_zone = ColorRect.new()
	bar_zone.size = Vector2(108, 18); bar_zone.position = Vector2(216, 2)
	bar_zone.color = Color(0.32, 0.86, 0.56, 0.55)
	bar_wrap.add_child(bar_zone)

	bar_fill = ColorRect.new()
	bar_fill.size = Vector2(0, 14); bar_fill.position = Vector2(0, 4)
	bar_fill.color = Color(0.98, 0.82, 0.36, 0.95)
	bar_wrap.add_child(bar_fill)

	bar_needle = ColorRect.new()
	bar_needle.size = Vector2(6, 22); bar_needle.position = Vector2(0, 0)
	bar_needle.color = Color(1.0, 0.98, 0.86, 1.0)
	bar_wrap.add_child(bar_needle)

	# Freeform Unlimited Placement Toolbar (ALWAYS allows finishing anytime!)
	tool_row = HBoxContainer.new()
	tool_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tool_row.add_theme_constant_override("separation", 8)
	tool_row.visible = false
	vb.add_child(tool_row)
	for i in range(4):
		var tb := GameUI.make_blade_button("", false, Vector2(146, 38), 13)
		var idx := i
		tb.pressed.connect(func(): _select_placement_tool(idx))
		tool_row.add_child(tb)
		tool_btns.append(tb)

	done_place_btn = GameUI.make_blade_button("完成摆盘 [Enter]", true, Vector2(148, 38), 14)
	done_place_btn.pressed.connect(_finish_placement_stage)
	tool_row.add_child(done_place_btn)

	# Primary Hold / Click Action Button
	primary_action_btn = GameUI.make_blade_button("按住或点击制作 [Space]", true, Vector2(290, 36), 15)
	primary_action_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	primary_action_btn.button_down.connect(_on_action_press)
	primary_action_btn.button_up.connect(_on_action_release)
	vb.add_child(primary_action_btn)

	# Per-Dish 360° Showcase Continue Button
	showcase_next_btn = GameUI.make_blade_button("制作下一道 [Space / Enter]", true, Vector2(280, 40), 16)
	showcase_next_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	showcase_next_btn.visible = false
	showcase_next_btn.pressed.connect(_exit_dish_showcase)
	vb.add_child(showcase_next_btn)

	_refresh_hud()


func _refresh_hud() -> void:
	if hud_label == null:
		return
	var d_name: String = DISH_NAMES[mini(dish_idx, 4)]
	var mins := int(elapsed_time / 60.0)
	var secs := elapsed_time - float(mins * 60)
	if phase == "intro":
		hud_label.text = "第 6 关 · 微光甜品夜   ◆ 温馨开场   ◆ 准备制作五件套甜品"
	elif phase == "craft":
		hud_label.text = "第 6 关 · 微光甜品夜   ◆ 第 %d/5 道：%s   ◆ %02d:%04.1f   ◆ 精致度 %d%%" % [
			dish_idx + 1, d_name, mins, secs, roundi(craft_score)
		]
	elif phase == "dish_showcase":
		hud_label.text = "第 6 关 · 成品 360° 展示   ◆ 第 %d/5 道：%s   ◆ %02d:%04.1f" % [
			dish_idx + 1, d_name, mins, secs
		]
	else:
		hud_label.text = "第 6 关 · 微光甜品夜   ◆ 五件套完成！   ◆ 耗时 %.1fs   ◆ 精致度 %d%%" % [
			finish_time, roundi(craft_score)
		]


func _show_toast(msg: String, duration: float = 2.8) -> void:
	if toast_label == null:
		return
	toast_label.text = msg
	toast_timer = duration
	GameUI.animate_toast_in(toast_panel)


func _record_step_precision(val: float, feedback: String = "") -> void:
	score_sum += clampf(val, 55.0, 100.0)
	score_steps += 1
	craft_score = score_sum / float(score_steps)
	GameUI.pulse_hud(hud_label)
	if feedback != "":
		_show_toast(feedback, 2.2)


func _pop_part(part: Node3D, dur: float = 0.28) -> void:
	part.visible = true
	part.scale = Vector3(0.15, 0.15, 0.15)
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(part, "scale", Vector3.ONE, dur)


func _clear_ghost_preview() -> void:
	if ghost_preview and is_instance_valid(ghost_preview):
		ghost_preview.queue_free()
	ghost_preview = null
	ghost_valid = false


func _clear_showcase_sparkles() -> void:
	for sp in showcase_sparkles:
		var sn: Node3D = sp["node"]
		if is_instance_valid(sn):
			sn.queue_free()
	showcase_sparkles.clear()
	if showcase_light:
		showcase_light.light_energy = 0.0


func _make_translucent_ghost(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.material_override is StandardMaterial3D:
			var dup := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			dup.albedo_color.a = minf(dup.albedo_color.a, 0.56)
			dup.emission_enabled = true
			dup.emission = Color(1.0, 0.96, 0.72)
			dup.emission_energy_multiplier = 0.24
			mi.material_override = dup
	for ch in node.get_children():
		_make_translucent_ghost(ch)


func _apply_orbit_camera_target() -> void:
	var cos_p := cos(orbit_pitch)
	var sin_p := sin(orbit_pitch)
	var dist := orbit_dist * cam_zoom
	cam_look_target = orbit_pivot
	cam_pos_target = orbit_pivot + Vector3(
		sin(orbit_yaw) * cos_p * dist,
		sin_p * dist,
		cos(orbit_yaw) * cos_p * dist
	)


func _adjust_zoom(step: float) -> void:
	cam_zoom = clampf(cam_zoom + step, 0.56, 1.55)
	if orbit_enabled:
		_apply_orbit_camera_target()
	if placement_mode:
		_update_ghost_from_screen_pos(get_viewport().get_mouse_position())


## ============================================================================
## Opening Cutscene: Entering the Warm Dessert Café -> Walking to the Prep Bar
## ============================================================================
func _start_intro() -> void:
	phase = "intro"
	intro_t = 0.0
	intro_stage = 0
	elapsed_time = 0.0
	orbit_enabled = false
	orbit_dragging = false
	placement_mode = false
	cam_zoom = 1.0

	if action_panel:
		action_panel.visible = false
	if toast_panel:
		toast_panel.offset_top = -124
		toast_panel.offset_bottom = -34
	if hint_label:
		hint_label.text = "开场剧情中  ·  按 [Space / Enter / 左键] 可跳过开场  ·  ESC 设置"

	# Protagonist steps in through the glass door as the brass wind chime softly rings
	if player_model:
		player_model.position = Vector3(2.90, 0.0, -2.62)
		player_model.rotation_degrees = Vector3(0.0, 0.0, 0.0)
		player_model.head_target_yaw = 0.0
	if door_pivot:
		door_pivot.rotation_degrees.y = 52.0
		var dtw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		dtw.tween_property(door_pivot, "rotation_degrees:y", 0.0, 1.05)
	chime_ring_t = 1.25
	SoundFX.play("door_chime", -6.5)

	cam_pos_target = Vector3(1.62, 2.26, 3.82)
	cam_look_target = Vector3(1.92, 1.12, -0.78)
	cam_look_curr = cam_look_target
	if camera:
		camera.look_at_from_position(cam_pos_target, cam_look_curr, Vector3.UP)

	_refresh_hud()
	_show_toast("叮咚——推开微光甜品小馆的木门，暖灯已亮起，胡桃木圆桌还空着，TA 还在路上呢~", 3.2)


func _finish_intro_and_start_craft() -> void:
	if phase != "intro":
		return
	if door_pivot:
		door_pivot.rotation_degrees.y = 0.0
	if player_model:
		player_model.position = Vector3(-.99,0.,-1.22)
		player_model.rotation_degrees = Vector3(0.,27.,0.)
		player_model.head_target_yaw = 0.0
	if action_panel:
		action_panel.visible = true
	if toast_panel:
		toast_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		toast_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		toast_panel.grow_vertical = Control.GROW_DIRECTION_END
		toast_panel.custom_minimum_size = Vector2(400, 82)
		toast_panel.offset_left = -420
		toast_panel.offset_right = -20
		toast_panel.offset_top = 62
		toast_panel.offset_bottom = 144
	if hint_label:
		hint_label.text = "左键制作/摆盘  ·  右键/Q/E 旋转  ·  滚轮缩放  ·  ESC"
	elapsed_time = 0.0
	_begin_dish(0)


func _process_intro(delta: float, _t: float) -> void:
	intro_t += delta
	var p_door := Vector3(2.90, 0.0, -2.62)
	var p_stand := Vector3(2.75, 0.0, -1.98)
	var cam_wide_0 := Vector3(1.62, 2.26, 3.82)
	var cam_wide_1 := Vector3(1.16, 2.12, 3.38)
	var look_wide_0 := Vector3(1.92, 1.12, -0.78)
	var look_wide_1 := Vector3(1.64, 1.12, -0.70)

	if intro_t < 2.45:
		# Stage 0: Step inside the warm café, then look toward the empty walnut table & twilight window
		if intro_t < 0.85:
			var step_u := clampf(intro_t / 0.85, 0.0, 1.0)
			var ease_s := step_u * step_u * (3.0 - 2.0 * step_u)
			player_model.position = p_door.lerp(p_stand, ease_s)
			player_model.rotation_degrees = Vector3(0.0, lerpf(0.0, -10.0, ease_s), 0.0)
			player_model.head_target_yaw = 0.0
			player_model.update_anim(true, false, delta)
		else:
			var look_t := intro_t - 0.85
			player_model.position = p_stand
			player_model.rotation_degrees = Vector3(0.0, -10.0 + sin(look_t * 2.7) * 32.0, 0.0)
			player_model.head_target_yaw = sin(look_t * 3.2) * 0.52
			player_model.update_anim(false, false, delta)

		var pan_u := clampf(intro_t / 2.45, 0.0, 1.0)
		var ease_p := pan_u * pan_u * (3.0 - 2.0 * pan_u)
		cam_pos_target = cam_wide_0.lerp(cam_wide_1, ease_p)
		cam_look_curr = look_wide_0.lerp(look_wide_1, ease_p)
		if camera:
			camera.look_at_from_position(cam_pos_target, cam_look_curr, Vector3.UP)

	elif intro_t < 5.45:
		# Stage 1: Inspired idea! Walk cleanly behind the dining table & behind the prep bar (zero clipping)
		if intro_stage == 0:
			intro_stage = 1
			SoundFX.play("mushroom", -6.0, 1.12)
			_show_toast("趁 TA 还没到，先去吧台亲手做好 TA 最爱的五件套甜品，用满屋香气迎接 TA 吧！", 3.4)

		var u := clampf((intro_t - 2.45) / 2.45, 0.0, 1.0)
		var prev_pos := player_model.position
		var p1 := Vector3(1.38, 0.0, -1.65)
		var p2 := Vector3(-.99,0.,-1.22)
		var next_pos := p2
		if u < 0.48:
			next_pos = p_stand.lerp(p1, u / 0.48)
		else:
			next_pos = p1.lerp(p2, (u - 0.48) / 0.52)
		player_model.position = next_pos
		var step_v := next_pos - prev_pos
		if u < 0.96 and Vector2(step_v.x, step_v.z).length() > 0.001:
			var walk_yaw := atan2(step_v.x, step_v.z)
			player_model.rotation.y = lerp_angle(player_model.rotation.y, walk_yaw, minf(1.0, delta * 12.0))
		else:
			# Turn cleanly to face +Z toward the prep mat & Dish 1 cup!
			player_model.rotation.y = lerp_angle(player_model.rotation.y,.47,minf(1.,delta*10.))
		player_model.head_target_yaw = 0.0
		player_model.update_anim(u < 0.95, false, delta)

		var cam_u := clampf((intro_t - 2.75) / 2.65, 0.0, 1.0)
		var ease_u := cam_u * cam_u * (3.0 - 2.0 * cam_u)
		cam_pos_target = cam_wide_1.lerp(Vector3(0.0, 2.04, 2.53), ease_u)
		cam_look_curr = look_wide_1.lerp(Vector3(0.0, 1.316, 0.0), ease_u)
		if camera:
			camera.look_at_from_position(cam_pos_target, cam_look_curr, Vector3.UP)
	else:
		_finish_intro_and_start_craft()


## ============================================================================
## Five-Dish Interactive Craft Flow
## ============================================================================
func _begin_dish(idx: int) -> void:
	phase = "craft"
	dish_idx = idx
	sub_step = 0
	meter_val = 0.0
	meter_dir = 1.0
	is_holding = false
	shave_progress = 0.0
	step_lock_t = 0.25
	placement_mode = false
	orbit_enabled = false
	orbit_dragging = false
	orbit_yaw = 0.0
	cam_zoom = 1.0
	_clear_ghost_preview()
	_clear_showcase_sparkles()

	pour_stream_node.visible = false
	shaver_node.visible = false

	if current_dish_data.has("root"):
		var old_r: Node3D = current_dish_data["root"]
		if is_instance_valid(old_r) and old_r.get_parent() == prep_anchor:
			old_r.queue_free()

	if idx == 0:
		current_dish_data = DessertModels3D.build_qingning_tea(false)
	elif idx == 1:
		current_dish_data = DessertModels3D.build_fusu_tea()
	elif idx == 2:
		current_dish_data = DessertModels3D.build_mango_bingsu(false)
	elif idx == 3:
		current_dish_data = DessertModels3D.build_guava_mango_bingsu(false)
	else:
		current_dish_data = DessertModels3D.build_pistachio_basque(false)

	var droot: Node3D = current_dish_data["root"]
	droot.position = Vector3(-0.65, 0.0, 0.0)
	droot.rotation = Vector3.ZERO
	droot.scale = Vector3.ONE * 1.12
	prep_anchor.add_child(droot)

	var parts: Dictionary = current_dish_data["parts"]
	for k in parts.keys():
		if k not in ["cup", "bowl", "plate", "custom_limes", "custom_toppings", "custom_garnish"]:
			(parts[k] as Node3D).visible = false
	if current_dish_data.has("snow_layers"):
		for sl in current_dish_data["snow_layers"]:
			(sl as Node3D).visible = false

	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(droot, "position:x", 0.0, 0.34)

	_configure_substep_ui()
	_refresh_hud()


func _configure_substep_ui() -> void:
	is_holding = false
	placement_mode = false
	orbit_enabled = false
	orbit_dragging = false
	_clear_ghost_preview()
	pour_stream_node.visible = false
	shaver_node.visible = false
	bar_wrap.visible = false
	tool_row.visible = false
	showcase_next_btn.visible = false
	primary_action_btn.visible = true

	# Dish 1: 唐沫 · 清柠
	if dish_idx == 0:
		if sub_step == 0:
			cam_pos_target = Vector3(0.0, 2.04, 2.53)
			cam_look_target = Vector3(0.0, 1.316, 0.0)
			step_title_lbl.text = "第 1 道 · 唐沫「清柠」（注入清香茶底与冰块）"
			step_sub_lbl.text = "按住 [左键 / Space] 注入清亮柠檬蜜黄茶汤，到达金色刻度线松手~"
			bar_wrap.visible = true
			bar_zone.position.x = 405.0; bar_zone.size.x = 95.0
			bar_zone.color = Color(0.96, 0.82, 0.34, 0.62)
			bar_fill.color = Color(0.95, 0.92, 0.30, 0.96)
			bar_fill.size.x = 0.0
			bar_needle.visible = false
			meter_val = 0.0
			primary_action_btn.text = "按住注入清柠茶底 [左键 / Space]"
		else:
			_enter_placement_mode(
				"第 1 道 · 唐沫「清柠」（自由摆放青柠片 · 全杯身可选）",
				"鼠标上下左右移动可在杯底/杯中/杯口任意放青柠！右键拖动或 Q/E 360° 旋转视角，随时可点「完成摆盘」",
				["[1] 鲜切青柠片"],
				Vector3(0.0, 1.28, 0.0), 1.62, 0.28
			)

	# Dish 2: 唐沫 · 馥苏
	elif dish_idx == 1:
		cam_pos_target = Vector3(0.0, 2.04, 2.53)
		cam_look_target = Vector3(0.0, 1.316, 0.0)
		if sub_step == 0:
			step_title_lbl.text = "第 2 道 · 唐沫「馥苏」（注入紫苏蜜桃茶底）"
			step_sub_lbl.text = "按住 [左键 / Space] 注入浓郁宝石红紫苏蜜桃茶汤，到达金色刻度线松手~"
			bar_wrap.visible = true
			bar_zone.position.x = 405.0; bar_zone.size.x = 95.0
			bar_zone.color = Color(0.96, 0.82, 0.34, 0.62)
			bar_fill.color = Color(0.70, 0.14, 0.24, 0.96)
			bar_fill.size.x = 0.0
			bar_needle.visible = false
			meter_val = 0.0
			primary_action_btn.text = "按住注入紫苏蜜桃茶 [左键 / Space]"
		else:
			step_title_lbl.text = "第 2 道 · 唐沫「馥苏」（无缝铺上厚芝士奶盖）"
			step_sub_lbl.text = "按住 [左键画圈 / Space] 贴合杯口铺上厚实鹅黄白奶盖，到金色区间松手封口！"
			bar_wrap.visible = true
			bar_zone.position.x = 410.0; bar_zone.size.x = 95.0
			bar_zone.color = Color(0.96, 0.82, 0.34, 0.62)
			bar_fill.color = Color(0.97, 0.94, 0.84, 0.96)
			bar_fill.size.x = 0.0
			bar_needle.visible = false
			meter_val = 0.0
			primary_action_btn.text = "按住铺上厚奶盖 [左键 / Space]"

	# Dish 3: 芒果薄脆白玉绵绵冰
	elif dish_idx == 2:
		if sub_step == 0:
			shaver_node.visible = true
			cam_pos_target = Vector3(0.0, 1.98, 2.25)
			cam_look_target = Vector3(0.0, 1.32, 0.0)
			step_title_lbl.text = "第 3 道 · 芒果薄脆白玉绵绵冰（刨冰机掉冰沙）"
			step_sub_lbl.text = "按住鼠标拖动/长按，或连点 [A / D / Space] 摇动刨冰机，让细雪冰沙落满瓷碗！"
			bar_wrap.visible = true
			bar_zone.position.x = 480.0; bar_zone.size.x = 60.0
			bar_zone.color = Color(0.45, 0.90, 0.82, 0.45)
			bar_fill.color = Color(0.96, 0.94, 0.84, 0.96)
			bar_fill.size.x = 0.0
			bar_needle.visible = false
			shave_progress = 0.0
			primary_action_btn.text = "摇动刨冰机落雪 [按住 / A·D·Space]"
		else:
			_enter_placement_mode(
				"第 3 道 · 芒果薄脆白玉绵绵冰（无限自由摆盘）",
				"按 [1~3] 切换配料、左键自由点放（想放几个放几个！）；右键拖动或 Q/E 360° 旋转视角",
				["[1] 芒果丁", "[2] 麦片薄脆", "[3] 白玉丸子"],
				Vector3(0.0, 1.316, 0.0), 1.66, 0.56
			)

	# Dish 4: 红心芭乐芒果双拼绵绵冰 (Guava + Mango + Hawthorn Cubes + Fresh Mint!)
	elif dish_idx == 3:
		if sub_step == 0:
			shaver_node.visible = true
			cam_pos_target = Vector3(0.0, 1.98, 2.25)
			cam_look_target = Vector3(0.0, 1.32, 0.0)
			step_title_lbl.text = "第 4 道 · 红心芭乐芒果双拼绵绵冰（刨冰机掉冰沙）"
			step_sub_lbl.text = "按住鼠标拖动/长按，或连点 [A / D / Space] 摇动刨冰机，铺满细密绵绵冰底！"
			bar_wrap.visible = true
			bar_zone.position.x = 480.0; bar_zone.size.x = 60.0
			bar_zone.color = Color(0.45, 0.90, 0.82, 0.45)
			bar_fill.color = Color(0.96, 0.93, 0.86, 0.96)
			bar_fill.size.x = 0.0
			bar_needle.visible = false
			shave_progress = 0.0
			primary_action_btn.text = "摇动刨冰机落雪 [按住 / A·D·Space]"
		else:
			_enter_placement_mode(
				"第 4 道 · 红心芭乐芒果双拼绵绵冰（无限自由双拼）",
				"按 [1~4] 切换配料、左键自由点放（不限个数，随时可完成）；右键拖动或 Q/E 360° 旋转视角",
				["[1] 红心芭乐", "[2] 金黄芒果", "[3] 小块山楂", "[4] 翠绿薄荷"],
				Vector3(0.0, 1.316, 0.0), 1.66, 0.56
			)

	# Dish 5: 开心果巴斯克蛋糕
	else:
		if sub_step == 0:
			cam_pos_target = Vector3(0.0, 1.86, 1.94)
			cam_look_target = Vector3(0.0, 1.14, 0.0)
			var cake_p: Node3D = current_dish_data["parts"]["cake_slice"]
			cake_p.visible = true
			step_title_lbl.text = "第 5 道 · 开心果巴斯克蛋糕（切块稳稳落盘）"
			step_sub_lbl.text = "巴斯克切块滑至白瓷盘中央（绿区）时点击或按 [Space] 稳稳落下！"
			bar_wrap.visible = true
			bar_zone.position.x = 200.0; bar_zone.size.x = 140.0
			bar_zone.color = Color(0.56, 0.84, 0.36, 0.60)
			bar_fill.size.x = 0.0
			bar_needle.visible = true
			meter_val = 0.0; meter_dir = 1.0
			primary_action_btn.text = "稳稳放上瓷盘 [左键 / Space]"
		else:
			_enter_placement_mode(
				"第 5 道 · 开心果巴斯克蛋糕（自定义摆放小雏菊）",
				"移动鼠标在蛋糕顶面自由摆放小雏菊与开心果碎（不限个数）；右键拖动或 Q/E 360° 旋转视角",
				["[1] 白色小雏菊", "[2] 碎开心果仁"],
				Vector3(0.0, 1.18, 0.0), 1.50, 0.58
			)


func _enter_placement_mode(
	title_txt: String,
	sub_txt: String,
	labels: Array,
	pivot: Vector3,
	dist: float,
	pitch: float
) -> void:
	placement_mode = true
	orbit_enabled = true
	orbit_dragging = false
	orbit_yaw = 0.0
	orbit_pitch = pitch
	orbit_dist = dist
	orbit_pivot = pivot
	_apply_orbit_camera_target()

	active_tool_idx = 0
	tool_count = labels.size()
	placed_counts.clear()
	for _i in range(tool_count):
		placed_counts.append(0)

	step_title_lbl.text = title_txt
	step_sub_lbl.text = sub_txt
	primary_action_btn.visible = false
	showcase_next_btn.visible = false
	tool_row.visible = true

	for i in range(4):
		if i < tool_count:
			tool_btns[i].visible = true
			tool_btns[i].set_meta("base_label", str(labels[i]))
		else:
			tool_btns[i].visible = false

	# ALWAYS enabled — player can place 0, 1, or 30 items and finish whenever they like!
	done_place_btn.disabled = false
	done_place_btn.modulate = Color.WHITE
	_refresh_placement_toolbar()
	_rebuild_ghost_preview()


func _select_placement_tool(idx: int) -> void:
	if not placement_mode or idx < 0 or idx >= tool_count:
		return
	active_tool_idx = idx
	SoundFX.play("ui_hover", -12.0, 1.04)
	_refresh_placement_toolbar()
	_rebuild_ghost_preview()


func _refresh_placement_toolbar() -> void:
	if not placement_mode:
		return
	for i in range(tool_count):
		var base_l: String = str(tool_btns[i].get_meta("base_label", ""))
		var cur: int = placed_counts[i]
		var prefix := "▶ " if i == active_tool_idx else ""
		tool_btns[i].text = "%s%s (%d)" % [prefix, base_l, cur]
		tool_btns[i].modulate = Color(1.0, 0.96, 0.78) if i == active_tool_idx else Color(0.82, 0.86, 0.86)


func _build_item_for_active_tool() -> Node3D:
	if dish_idx == 0:
		return DessertModels3D.make_lime_slice(0.078)
	elif dish_idx == 2:
		if active_tool_idx == 0:
			return DessertModels3D.make_mango_chunk(placed_counts[0])
		elif active_tool_idx == 1:
			return DessertModels3D.make_cornflake_cluster()
		else:
			return DessertModels3D.make_mochi_ball()
	elif dish_idx == 3:
		if active_tool_idx == 0:
			return DessertModels3D.make_guava_slice(placed_counts[0])
		elif active_tool_idx == 1:
			return DessertModels3D.make_mango_chunk(placed_counts[1])
		elif active_tool_idx == 2:
			return DessertModels3D.make_hawthorn_cube(0.044)
		else:
			return DessertModels3D.make_mint_sprig()
	else:  # dish_idx == 4 (Basque Cake)
		if active_tool_idx == 0:
			return DessertModels3D.make_chamomile_daisy()
		else:
			return DessertModels3D.make_pistachio_crumb_cluster()


func _rebuild_ghost_preview() -> void:
	_clear_ghost_preview()
	if not placement_mode or not current_dish_data.has("root"):
		return
	var droot: Node3D = current_dish_data["root"]
	ghost_preview = _build_item_for_active_tool()
	_make_translucent_ghost(ghost_preview)
	ghost_preview.visible = false
	droot.add_child(ghost_preview)
	_update_ghost_from_screen_pos(get_viewport().get_mouse_position())


func _update_ghost_from_screen_pos(screen_pos: Vector2) -> void:
	if not placement_mode or ghost_preview == null or camera == null or not current_dish_data.has("root"):
		return
	var droot: Node3D = current_dish_data["root"]
	var ray_o := camera.project_ray_origin(screen_pos)
	var ray_d := camera.project_ray_normal(screen_pos)

	# =========================================================================
	# Dish 1 (清柠): Full-Range 3D Placement — Cup Bottom, Side Wall, AND High Above Waterline!
	# =========================================================================
	if dish_idx == 0:
		const LIME_R := 0.078
		var cam_to_cup := (droot.global_position - camera.global_position)
		var plane_nrm := Vector3(-cam_to_cup.x, 0.0, -cam_to_cup.z).normalized()
		if plane_nrm.length() < 0.01:
			plane_nrm = Vector3(0, 0, 1)
		var horiz_dir := Vector3(plane_nrm.z, 0.0, -plane_nrm.x).normalized()
		var side_hit: Variant = Plane(plane_nrm, droot.global_position).intersects_ray(ray_o, ray_d)

		if side_hit != null:
			var sh_loc: Vector3 = droot.to_local(side_hit as Vector3)
			var lat := sh_loc.dot(horiz_dir)

			# Zone A: High / Above-Water Surface & Rim Placement (y: 0.485 -> 0.585, clearly above waterline!)
			if sh_loc.y > 0.485 and sh_loc.y <= 0.66 and absf(lat) <= 0.30:
				var y_hi := clampf(sh_loc.y, 0.495, 0.585)
				var r_top := DessertModels3D.cup_inner_radius_at_y(0.535)
				var u_lat := clampf(lat / maxf(r_top, 0.05), -0.92, 0.92)
				# If aiming over the top opening, allow floating/perched flat or tilted above the water & ice!
				var top_plane_w := droot.to_global(Vector3(0, y_hi, 0)).y
				var top_hit: Variant = Plane(Vector3.UP, top_plane_w).intersects_ray(ray_o, ray_d)
				if top_hit != null and absf(u_lat) < 0.72:
					var th_loc: Vector3 = droot.to_local(top_hit as Vector3)
					var tr_v := Vector2(th_loc.x, th_loc.z)
					var max_top_r := r_top - LIME_R * 0.65
					if tr_v.length() > max_top_r:
						tr_v = tr_v.normalized() * max_top_r
					ghost_local_pos = Vector3(tr_v.x, y_hi, tr_v.y)
					# Slightly elevated limes tilt organically on the ice cubes / waterline!
					var tilt_x := lerpf(8.0, 34.0, clampf((y_hi - 0.505) / 0.075, 0.0, 1.0))
					ghost_local_rot = Vector3(tilt_x, rad_to_deg(atan2(tr_v.x, tr_v.y)), -10.0)
				else:
					# Perched high on the upper cup wall / peeking gracefully above the rim!
					var wall_r := r_top - 0.022
					var z_depth := sqrt(maxf(0.0, 1.0 - u_lat * u_lat))
					var local_nrm := (horiz_dir * u_lat + plane_nrm * z_depth).normalized()
					ghost_local_pos = Vector3(local_nrm.x * wall_r, minf(y_hi, 0.568), local_nrm.z * wall_r)
					var ang_y := atan2(local_nrm.x, local_nrm.z)
					ghost_local_rot = Vector3(96.0, rad_to_deg(ang_y), 0.0)
				ghost_valid = true
				ghost_preview.position = ghost_local_pos
				ghost_preview.rotation_degrees = ghost_local_rot
				ghost_preview.visible = true
				return

			# Zone B: Cup Bottom Placement (y: 0.036 -> 0.105 — place lime slices cleanly at the very bottom!)
			if sh_loc.y >= -0.04 and sh_loc.y < 0.105 and absf(lat) <= 0.26:
				var bot_y := clampf(sh_loc.y, 0.036, 0.095)
				var r_bot := DessertModels3D.cup_inner_radius_at_y(maxf(0.03, bot_y))
				var max_bot_r := maxf(0.02, r_bot - LIME_R - 0.006)
				var bot_plane_w := droot.to_global(Vector3(0, bot_y, 0)).y
				var bot_hit: Variant = Plane(Vector3.UP, bot_plane_w).intersects_ray(ray_o, ray_d)
				var bx := clampf(lat * 0.72, -max_bot_r, max_bot_r)
				var bz := max_bot_r * 0.35
				if bot_hit != null:
					var bh_loc: Vector3 = droot.to_local(bot_hit as Vector3)
					var bv := Vector2(bh_loc.x, bh_loc.z)
					if bv.length() > max_bot_r:
						bv = bv.normalized() * max_bot_r
					bx = bv.x
					bz = bv.y
				ghost_local_pos = Vector3(bx, bot_y, bz)
				# Rest flat on the cup floor or gently propped at the bottom!
				var floor_tilt := lerpf(6.0, 26.0, clampf((bot_y - 0.036) / 0.06, 0.0, 1.0))
				ghost_local_rot = Vector3(floor_tilt, rad_to_deg(atan2(bx, bz + 0.001)), 8.0)
				ghost_valid = true
				ghost_preview.position = ghost_local_pos
				ghost_preview.rotation_degrees = ghost_local_rot
				ghost_preview.visible = true
				return

			# Zone C: Mid-Cup Tapered Glass Wall Placement (y: 0.105 -> 0.485, exact chord clearance!)
			var y_clamped := clampf(sh_loc.y, 0.105, 0.485)
			var r_inner := DessertModels3D.cup_inner_radius_at_y(y_clamped)
			if absf(lat) <= r_inner + 0.12 and sh_loc.y >= -0.04 and sh_loc.y <= 0.66:
				var u_lat := clampf(lat / maxf(r_inner, 0.05), -0.90, 0.90)
				var r_safe := maxf(LIME_R + 0.020, r_inner - 0.010)
				var d_chord := sqrt(maxf(0.0001, r_safe * r_safe - LIME_R * LIME_R)) - 0.018
				var r_low := DessertModels3D.cup_inner_radius_at_y(maxf(0.04, y_clamped - LIME_R * 0.85)) - 0.022
				var wall_r := clampf(minf(d_chord, r_low), 0.04, r_inner - 0.034)
				var z_depth := sqrt(maxf(0.0, 1.0 - u_lat * u_lat))
				var local_nrm := (horiz_dir * u_lat + plane_nrm * z_depth).normalized()
				ghost_local_pos = Vector3(local_nrm.x * wall_r, y_clamped, local_nrm.z * wall_r)
				var ang_y := atan2(local_nrm.x, local_nrm.z)
				ghost_local_rot = Vector3(98.5, rad_to_deg(ang_y), 0.0)
				ghost_valid = true
				ghost_preview.position = ghost_local_pos
				ghost_preview.rotation_degrees = ghost_local_rot
				ghost_preview.visible = true
				return

		ghost_preview.visible = false
		ghost_valid = false
		return

	# =========================================================================
	# Aim at the curved ice itself, not a horizontal plane behind the mound.
	if dish_idx == 2 or dish_idx == 3:
		var origin := droot.to_local(ray_o)
		var dir := (droot.to_local(ray_o + ray_d) - origin).normalized()
		var hit: Variant = DessertModels3D.ice_hit(current_dish_data["snow_layers"], origin, dir, _topping_lift())
		if hit == null or Vector2(hit.x, hit.z).length() > .30:
			ghost_preview.hide()
			ghost_valid = false
			return
		ghost_local_pos = hit
		ghost_local_rot = _topping_rotation(ghost_local_pos)
		ghost_valid = true
	else:
		var plane_y := droot.to_global(Vector3.UP * .286).y
		var hit: Variant = Plane(Vector3.UP, plane_y).intersects_ray(ray_o, ray_d)
		if hit == null:
			ghost_preview.hide()
			ghost_valid = false
			return
		var hp_local := droot.to_local(hit)
		var r2 := Vector2(hp_local.x, hp_local.z)
		var dist := r2.length()
		if dist > .30:
			ghost_preview.hide()
			ghost_valid = false
			return
		var cx := clampf(hp_local.x, -0.16, 0.16)
		var cz := clampf(hp_local.z, -0.15, 0.13)
		ghost_local_pos = Vector3(cx, 0.286, cz)
		ghost_local_rot = Vector3(0.0, orbit_yaw * 180.0 / PI * 0.0, 0.0)
		ghost_valid = true

	ghost_preview.position = ghost_local_pos
	ghost_preview.rotation_degrees = ghost_local_rot
	ghost_preview.visible = true


func _topping_lift() -> float:
	var heights := [.028, .012, .033] if dish_idx == 2 else [.019, .028, .017, .002]
	return heights[active_tool_idx]


func _topping_rotation(pos: Vector3) -> Vector3:
	if dish_idx == 3 and active_tool_idx == 0:
		return DessertModels3D.guava_rotation(pos, placed_counts[0])
	if dish_idx == 3 and active_tool_idx == 3:
		return Vector3(0, rad_to_deg(atan2(pos.x, pos.z)), 0)
	var angle := 16.0 + 41.0 * placed_counts[active_tool_idx]
	return Vector3(pos.z * 98.0, fmod(angle, 360.0), -pos.x * 98.0)


func _place_active_item_at_ghost(auto_fallback: bool = false) -> void:
	if not placement_mode or step_lock_t > 0.0:
		return
	var cur: int = placed_counts[active_tool_idx]
	if cur >= 40:
		_show_toast("这一项已经摆得满满当当啦~", 1.6)
		return

	if not ghost_valid:
		if not auto_fallback:
			return
		var ang := float(cur) * 1.35 + float(active_tool_idx) * 2.1
		if dish_idx == 0:
			var y_rand := lerpf(0.14, 0.44, fmod(float(cur) * 0.31, 1.0))
			var ri := DessertModels3D.cup_inner_radius_at_y(y_rand) - 0.010
			var wr := maxf(0.04, sqrt(maxf(0.0001, ri * ri - 0.078 * 0.078)) - 0.018)
			ghost_local_pos = Vector3(cos(ang) * wr, y_rand, sin(ang) * wr)
			ghost_local_rot = Vector3(98.5, rad_to_deg(atan2(cos(ang), sin(ang))), 0.0)
		elif dish_idx == 2 or dish_idx == 3:
			# Alternate rings by total count so switching fruit can't reuse a previous slot.
			var slot := (current_dish_data["parts"]["custom_toppings"] as Node3D).get_child_count()
			var inner := slot % 3 == 1
			var rr := .102 if inner else .227
			var spoke := floori(slot / 3.0)
			ang = (spoke + .5) * TAU / 5 if inner else (2*spoke + (1 if slot%3==2 else 0)) * TAU / 10
			if dish_idx == 3 and active_tool_idx == 3:
				rr = .036
			var spot := Vector3(cos(ang) * rr, 0, sin(ang) * rr)
			ghost_local_pos = DessertModels3D.rest_on_ice(current_dish_data["snow_layers"], spot, _topping_lift())
			ghost_local_rot = _topping_rotation(ghost_local_pos)
		else:
			ghost_local_pos = Vector3(0.02 if active_tool_idx == 0 else randf_range(-0.10, 0.11), 0.286, -0.01 if active_tool_idx == 0 else randf_range(-0.07, 0.06))
			ghost_local_rot = Vector3.ZERO

	var target_key := "custom_limes" if dish_idx == 0 else ("custom_garnish" if dish_idx == 4 else "custom_toppings")
	var container: Node3D = current_dish_data["parts"][target_key]
	var item := _build_item_for_active_tool()
	item.position = ghost_local_pos
	item.rotation_degrees = ghost_local_rot
	container.add_child(item)
	_pop_part(item, 0.24)

	placed_counts[active_tool_idx] += 1
	var pitch := clampf(0.94 + float(placed_counts[active_tool_idx] % 10) * 0.035, 0.92, 1.32)
	SoundFX.play("topping_pop", -5.0, pitch)
	var splash_col := Color(0.76, 0.94, 0.32) if dish_idx == 0 else (Color(1.0, 0.94, 0.62) if dish_idx == 4 else Color(1.0, 0.78, 0.36))
	GameJuice.spawn_splash(self, current_dish_data["root"].to_global(ghost_local_pos), splash_col, 6, 0.42, false)

	_refresh_placement_toolbar()
	_rebuild_ghost_preview()
	if dish_idx == 2 or dish_idx == 3:
		# The next translucent cube should never obscure the piece just placed.
		ghost_preview.hide()
		ghost_valid = false


func _finish_placement_stage() -> void:
	if not placement_mode or step_lock_t > 0.0:
		return
	placement_mode = false
	_clear_ghost_preview()

	if dish_idx == 0:
		_pop_part(current_dish_data["parts"]["seal_lid"], 0.24)
		SoundFX.play("keepsake", -5.0)
		_record_step_precision(100.0, "专属定制的唐沫「清柠」完成！快 360° 欣赏一下吧~")
	elif dish_idx == 2:
		SoundFX.play("keepsake", -5.0)
		_record_step_precision(100.0, "芒果薄脆白玉绵绵冰摆盘完成！360° 欣赏一下吧~")
	elif dish_idx == 3:
		SoundFX.play("keepsake", -5.0)
		_record_step_precision(100.0, "红心芭乐芒果双拼绵绵冰摆盘完成！360° 欣赏一下吧~")
	else:
		SoundFX.play("feast_fanfare", -4.0)
		GameJuice.spawn_splash(self, prep_anchor.global_position + Vector3(0, 0.36, 0), Color(1.0, 0.92, 0.56), 18, 0.80, true)
		_record_step_precision(100.0, "小雏菊开心果巴斯克完成！先 360° 欣赏成品再上桌吧~")

	_enter_dish_showcase()


## ============================================================================
## Per-Dish 360° Showcase Stage (After EVERY Single Dish!)
## ============================================================================
func _enter_dish_showcase() -> void:
	phase = "dish_showcase"
	step_lock_t = 0.25
	is_holding = false
	placement_mode = false
	_clear_ghost_preview()
	pour_stream_node.visible = false
	shaver_node.visible = false

	orbit_enabled = true
	orbit_dragging = false
	showcase_auto_rot = true
	cam_zoom = 1.0
	orbit_yaw = 0.22
	orbit_pitch = 0.36
	orbit_dist = 1.48 if (dish_idx == 0 or dish_idx == 1 or dish_idx == 4) else 1.58
	orbit_pivot = Vector3(0.0, 1.24 if dish_idx <= 1 else (1.16 if dish_idx == 4 else 1.26), 0.0)
	_apply_orbit_camera_target()

	# Gentle warm pedestal spotlight + tiny delicate golden sparkle stars!
	_clear_showcase_sparkles()
	showcase_light.light_energy = 0.52
	var sp_mat := _mat(Color(1.0, 0.92, 0.58), 0.15, 0.0, Color(1.0, 0.88, 0.44), 1.4, 0.65)
	for i in range(6):
		var a := float(i) / 6.0 * TAU
		var sn := _sphere(self, orbit_pivot + Vector3(cos(a) * 0.58, 0.10, sin(a) * 0.58), Vector3(0.032, 0.032, 0.032), sp_mat, 8, 5)
		showcase_sparkles.append({"node": sn, "ang": a, "phase": float(i) * 1.1})

	bar_wrap.visible = false
	tool_row.visible = false
	primary_action_btn.visible = false
	showcase_next_btn.visible = true
	showcase_next_btn.text = ("五件套上桌迎 TA！ [Space / Enter]" if dish_idx == 4 else "制作下一道 [Space / Enter]")
	step_title_lbl.text = "✦ 第 %d/5 道成品展示 · %s" % [dish_idx + 1, DISH_NAMES[dish_idx]]
	step_sub_lbl.text = "左/右键拖动（或 Q/E）360° 旋转，鼠标滚轮缩放，欣赏你的专属成品！"
	_refresh_hud()


func _exit_dish_showcase() -> void:
	if phase != "dish_showcase" or step_lock_t > 0.0:
		return
	step_lock_t = 0.65
	orbit_enabled = false
	orbit_dragging = false
	_clear_showcase_sparkles()
	SoundFX.play("ui_click", -8.0)

	var droot: Node3D = current_dish_data["root"]
	var start_wp := droot.global_position
	prep_anchor.remove_child(droot)
	add_child(droot)
	droot.global_position = start_wp
	droot.rotation = Vector3.ZERO
	finished_dishes.append(droot)

	var target_wp: Vector3 = plating_targets[dish_idx]
	var mid_wp := start_wp.lerp(target_wp, 0.5) + Vector3(0.0, 0.68, 0.0)
	GameJuice.spawn_splash(self, start_wp + Vector3(0, 0.32, 0), Color(1.0, 0.90, 0.52), 14, 0.72, true)

	var tw := create_tween()
	tw.tween_property(droot, "global_position", mid_wp, 0.26).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(droot, "scale", Vector3.ONE * 0.84, 0.52)
	tw.tween_property(droot, "global_position", target_wp, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)

	var next_i := dish_idx + 1
	if next_i < 5:
		tw.tween_callback(func(): _begin_dish(next_i))
	else:
		tw.tween_callback(_enter_plating_finale)


## ============================================================================
## Pouring, Shaving & Drop Actions
## ============================================================================
func _on_action_press() -> void:
	if phase != "craft" or step_lock_t > 0.0 or placement_mode:
		return
	var parts: Dictionary = current_dish_data["parts"]

	if dish_idx == 0 and sub_step == 0:
		is_holding = true
		pour_stream_mat.albedo_color = Color(0.96, 0.93, 0.34, 0.82)
		pour_stream_mat.emission = Color(0.84, 0.88, 0.22)
		pour_stream_node.visible = true
		var tp: Node3D = parts["tea"]
		tp.visible = true
		_update_pour(tp)

	elif dish_idx == 1:
		if sub_step == 0:
			is_holding = true
			pour_stream_mat.albedo_color = Color(0.68, 0.12, 0.23, 0.92)
			pour_stream_mat.emission = Color(0.32, 0.04, 0.09)
			pour_stream_node.visible = true
			var tp: Node3D = parts["tea"]
			tp.visible = true
			_update_pour(tp)
		else:
			is_holding = true
			var fp: Node3D = parts["cheese_foam"]
			fp.visible = true
			# Scale ONLY Y so the cheese foam hugs the inner cup wall 100% flush with zero misalignment!
			fp.scale = Vector3(1.0, maxf(0.10, meter_val), 1.0)

	elif (dish_idx == 2 or dish_idx == 3) and sub_step == 0:
		is_holding = true
		_add_shave_progress(0.14)

	elif dish_idx == 4 and sub_step == 0:
		var dist_c := absf(meter_val - 0.50)
		var prec := 100.0 if dist_c <= 0.15 else (84.0 if dist_c <= 0.26 else 72.0)
		var cake_p: Node3D = parts["cake_slice"]
		var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)
		tw.tween_property(cake_p, "position", Vector3(0.02, 0.023, 0.02), 0.26)
		cake_p.scale = Vector3(1.08, 0.86, 1.08)
		var tw_sc := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
		tw_sc.tween_property(cake_p, "scale", Vector3.ONE, 0.34)
		GameJuice.spawn_splash(self, prep_anchor.global_position + Vector3(0.02, 0.10, 0.02), Color(0.94, 0.78, 0.38), 7, 0.45, false)
		SoundFX.play("land", -6.0)
		GameJuice.add_trauma(0.10)
		_record_step_precision(prec, "开心果巴斯克稳稳落盘！接下来把小雏菊摆到你喜欢的位置吧~")
		sub_step = 1
		step_lock_t = 0.28
		_configure_substep_ui()


func _on_action_release() -> void:
	if not is_holding:
		return
	is_holding = false
	pour_stream_node.visible = false
	if phase != "craft":
		return
	var parts: Dictionary = current_dish_data["parts"]

	if dish_idx == 0 and sub_step == 0 and meter_val >= 0.20:
		var prec := 100.0 if (meter_val >= 0.74 and meter_val <= 0.94) else (84.0 if meter_val >= 0.58 else 72.0)
		var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_method(_fill_tea.bind(parts["tea"], .486), meter_val, 1.0, 0.18)
		_pop_part(parts["ice"], 0.26)
		SoundFX.play("topping_pop", -5.0, 1.08)
		_record_step_precision(prec, "清亮茶底与冰块调好啦！现在全杯身任意位置自由放青柠吧~")
		sub_step = 1
		step_lock_t = 0.24
		_configure_substep_ui()

	elif dish_idx == 1 and sub_step == 0 and meter_val >= 0.20:
		var prec := 100.0 if (meter_val >= 0.74 and meter_val <= 0.94) else (84.0 if meter_val >= 0.58 else 72.0)
		# Settle ruby perilla tea flush to exact seam height (scale.y = 1.0 -> y = 0.402) so cheese foam aligns ZERO-GAP!
		var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_method(_fill_tea.bind(parts["tea"], .378), meter_val, 1.0, 0.16)
		SoundFX.play("topping_pop", -5.0, 0.96)
		_record_step_precision(prec, "紫苏蜜桃茶底倒好啦！接下来贴合铺上厚芝士奶盖~")
		sub_step = 1
		step_lock_t = 0.24
		_configure_substep_ui()

	elif dish_idx == 1 and sub_step == 1 and meter_val >= 0.20:
		var prec := 100.0 if (meter_val >= 0.75 and meter_val <= 0.96) else (84.0 if meter_val >= 0.60 else 72.0)
		# Keep X/Z = 1.0 flush against inner cup walls, settle Y smoothly to lush full cap height!
		var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(parts["cheese_foam"], "scale", Vector3(1.0, clampf(meter_val, 0.88, 1.02), 1.0), 0.16)
		_pop_part(parts["seal_lid"], 0.24)
		SoundFX.play("keepsake", -5.0)
		_record_step_precision(prec, "唐沫「馥苏」厚奶盖无缝封口！360° 欣赏一下成品吧~")
		_enter_dish_showcase()


func _spawn_falling_snow_flake() -> void:
	var fl := MeshInstance3D.new()
	fl.mesh = flake_mesh
	fl.material_override = flake_mat
	var start_p := prep_anchor.global_position + Vector3(randf_range(-0.07, 0.07), 0.78, randf_range(-0.07, 0.07))
	fl.position = start_p
	add_child(fl)
	var land_y := prep_anchor.global_position.y + lerpf(0.18, 0.46, shave_progress)
	falling_flakes.append({
		"node": fl,
		"vel": Vector3(randf_range(-0.22, 0.22), -randf_range(1.65, 2.25), randf_range(-0.22, 0.22)),
		"land_y": land_y,
	})


func _add_shave_progress(amt: float) -> void:
	if (dish_idx != 2 and dish_idx != 3) or sub_step != 0 or phase != "craft":
		return
	shave_progress = clampf(shave_progress + amt, 0.0, 1.0)
	if shaver_crank:
		shaver_crank.rotation.x -= amt * TAU * 1.5

	for _k in range(4):
		_spawn_falling_snow_flake()

	var snow_root: Node3D = current_dish_data["parts"]["snow_root"]
	snow_root.visible = true
	var layers: Array = current_dish_data["snow_layers"]
	for li in range(layers.size()):
		var layer_n: Node3D = layers[li]
		var lo := float(li) * 0.24
		var hi := lo + 0.28
		var lv := clampf((shave_progress - lo) / (hi - lo), 0.0, 1.0)
		if lv > 0.01:
			layer_n.visible = true
			layer_n.scale = Vector3(lerpf(0.76, 1.0, lv), lerpf(0.10, 1.0, lv), lerpf(0.76, 1.0, lv))
		else:
			layer_n.visible = false

	if hold_sfx_cd <= 0.0:
		hold_sfx_cd = 0.13
		SoundFX.play("ice_shave", -7.0, randf_range(0.92, 1.14))
	bar_fill.size.x = 540.0 * shave_progress

	if shave_progress >= 1.0:
		is_holding = false
		shaver_node.visible = false
		_record_step_precision(100.0, "冰沙铺满瓷碗啦！现在自由摆放配料，右键拖动可 360° 旋转视角~")
		sub_step = 1
		step_lock_t = 0.26
		_configure_substep_ui()


## ============================================================================
## Finale: Translucent Floating 3D Hearts Framing the Table -> TA Dinner Reunion!
## ============================================================================
func _enter_plating_finale() -> void:
	phase = "plating"
	finish_time = elapsed_time
	plating_t = 0.0
	orbit_enabled = false
	cam_zoom = 1.0
	action_panel.visible = false
	hint_label.text = "专属五件套甜品晚餐已上桌！甜蜜香气正飘向窗外……"
	_refresh_hud()
	_show_toast("你亲手定制的五件套甜品全部端上胡桃木餐桌啦！清柠、馥苏、双拼冰和小雏菊巴斯克香气四溢~", 3.6)

	var tbl_pos := Vector3(2.65, 0.82, 0.28)
	cam_pos_target = tbl_pos + Vector3(0.0, 1.50, 2.25)
	cam_look_target = tbl_pos + Vector3(0.0, 0.24, -0.04)

	var heart_cols := [Color(1.0, 0.56, 0.72), Color(1.0, 0.74, 0.78), Color(1.0, 0.84, 0.56)]
	for i in range(9):
		var a := float(i) / 9.0 * TAU + 0.35
		var rad := randf_range(0.70, 1.10)
		var base := tbl_pos + Vector3(cos(a) * rad, 0.54 + randf_range(0.0, 0.28), sin(a) * rad)
		var h := _make_3d_heart_mesh(heart_cols[i % heart_cols.size()], 0.34)
		h.position = base
		add_child(h)
		floating_hearts.append({"node": h, "base": base, "phase": float(i) * 0.68, "scale": randf_range(0.75, 1.05)})


func _start_reunion() -> void:
	phase = "reunion"
	reunion_t = 0.0
	reunion_stage = 0

	if finish_time <= 115.0 and craft_score >= 82.0:
		mood_tier = 1
		mood_name = "星星眼超心动"
		mood_quote = "天哪！唐沫清柠、馥苏、红心芭乐山楂双拼还有小雏菊开心果巴斯克全都是我最爱的！你简直是米其林甜品师！"
	elif finish_time <= 155.0 and craft_score >= 65.0:
		mood_tier = 2
		mood_name = "温柔开心"
		mood_quote = "绵绵冰配料摆得好用心，清柠和馥苏也超合我胃口，虽然等了一小会儿，但完全值得呀~"
	elif finish_time <= 195.0:
		mood_tier = 3
		mood_name = "小傲娇轻吐槽"
		mood_quote = "我肚子都咕咕叫啦，你是不是自己偷吃了一口芒果才摆盘这么慢？哼，看在小雏菊这么可爱的份上原谅你啦！"
	else:
		mood_tier = 4
		mood_name = "气鼓鼓瞬间治愈"
		mood_quote = "等得花都要谢啦！差点以为今天吃不到甜品晚餐了！……哇，连小雏菊和青柠片都摆得这么精致，快一起开动吧！"

	var tbl_pos := Vector3(2.65, 0.0, 0.28)
	player_model.position = tbl_pos + Vector3(-1.38, 0.34, 0.05)
	player_model.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	player_model.set_sitting(true)

	chime_ring_t = 1.6
	SoundFX.play("door_chime", -3.5)
	partner_model.visible = true
	partner_model.position = Vector3(2.90, 0.0, -4.10)
	partner_model.rotation_degrees = Vector3(0.0, 0.0, 0.0)

	var dtw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	dtw.tween_property(door_pivot, "rotation_degrees:y", 86.0, 0.72)

	cam_pos_target = tbl_pos + Vector3(0.0, 2.35, 4.15)
	cam_look_target = tbl_pos + Vector3(0.0, 1.05, -0.25)
	_show_toast("叮咚——风铃响起，TA 循着满屋甜品香气推门走进小馆啦！", 2.8)


func _build_mood_badge(tier: int) -> Node3D:
	var b := Node3D.new()
	b.position = Vector3(0.0, 2.08, 0.0)
	if tier <= 2:
		var heart_col := Color(1.0, 0.44, 0.64) if tier == 1 else Color(1.0, 0.68, 0.78)
		var hm := _mat(heart_col, 0.2, 0.0, heart_col, 1.25)
		_sphere(b, Vector3(-0.10, 0.06, 0), Vector3(0.22, 0.22, 0.16), hm, 10, 6)
		_sphere(b, Vector3(0.10, 0.06, 0), Vector3(0.22, 0.22, 0.16), hm, 10, 6)
		_cyl(b, Vector3(0, -0.06, 0), 0.18, 0.01, 0.22, hm, 10)
		if tier == 1:
			var star_m := _mat(Color(1.0, 0.90, 0.36), 0.15, 0.0, Color(1.0, 0.86, 0.32), 1.6)
			for sp in [Vector3(-0.30, 0.14, 0), Vector3(0.30, 0.12, 0)]:
				_sphere(b, sp, Vector3(0.11, 0.11, 0.11), star_m, 8, 5)
	elif tier == 3:
		var cloud_m := _mat(Color(0.86, 0.90, 0.96), 0.4, 0.0, Color(0.75, 0.82, 0.94), 0.6)
		_sphere(b, Vector3(-0.12, 0.0, 0), Vector3(0.20, 0.16, 0.16), cloud_m, 10, 6)
		_sphere(b, Vector3(0.10, 0.02, 0), Vector3(0.22, 0.18, 0.16), cloud_m, 10, 6)
		_sphere(b, Vector3(0.0, 0.09, 0), Vector3(0.22, 0.18, 0.16), cloud_m, 10, 6)
	else:
		var ang_m := _mat(Color(1.0, 0.24, 0.24), 0.2, 0.0, Color(1.0, 0.18, 0.18), 1.5)
		for rot_z in [45.0, -45.0]:
			_box(b, Vector3(0, 0, 0), Vector3(0.34, 0.08, 0.08), ang_m, Vector3(0, 0, rot_z))
	return b


func _open_settings() -> void:
	if cleared:
		return
	var sui := SettingsUI.open(self, true)
	sui.restart_requested.connect(func(): restart_level.emit())
	sui.back_to_menu_requested.connect(func(): back_to_select.emit())


func _unhandled_input(event: InputEvent) -> void:
	if cleared:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_open_settings()
			return
		elif event.keycode == KEY_R:
			restart_level.emit()
			return
		elif event.keycode == KEY_M:
			var m := SoundFX.toggle_mute()
			_show_toast("音效与背景音乐已静音" if m else "音效与背景音乐已开启~", 2.0)
			return

	# 0. Opening Cutscene Skip (Space / Enter / Left-click after brief 0.18s grace period)
	if phase == "intro":
		if intro_t >= 0.18:
			if event is InputEventKey and event.pressed and not event.echo:
				var kc_i := (event as InputEventKey).keycode
				if kc_i == KEY_SPACE or kc_i == KEY_ENTER or kc_i == KEY_KP_ENTER:
					_finish_intro_and_start_craft()
			elif event is InputEventMouseButton:
				var mb_i := event as InputEventMouseButton
				if mb_i.pressed and mb_i.button_index == MOUSE_BUTTON_LEFT:
					_finish_intro_and_start_craft()
		return

	# Global smooth Mouse Scroll-Wheel Zoom (works during crafting, freeform placement, AND 360° showcase!)
	if (phase == "craft" or phase == "dish_showcase") and event is InputEventMouseButton:
		var mb_z := event as InputEventMouseButton
		if mb_z.pressed and mb_z.button_index == MOUSE_BUTTON_WHEEL_UP:
			_adjust_zoom(-0.09)
			return
		elif mb_z.pressed and mb_z.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_adjust_zoom(0.09)
			return

	# 1. Per-Dish 360° Showcase Input (Left/Right drag to orbit, Space/Enter to proceed!)
	if phase == "dish_showcase":
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
				if mb.pressed and not action_panel.get_global_rect().has_point(mb.position):
					orbit_dragging = true
					showcase_auto_rot = false
					orbit_drag_last = mb.position
				elif not mb.pressed:
					orbit_dragging = false
		elif event is InputEventMouseMotion and orbit_dragging:
			var mm := event as InputEventMouseMotion
			var d := mm.position - orbit_drag_last
			orbit_drag_last = mm.position
			orbit_yaw -= d.x * 0.011
			orbit_pitch = clampf(orbit_pitch + d.y * 0.007, 0.14, 1.02)
			_apply_orbit_camera_target()
		elif event is InputEventKey and event.pressed and not event.echo:
			var kc := (event as InputEventKey).keycode
			if kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_KP_ENTER:
				_exit_dish_showcase()
		return

	if phase != "craft":
		return

	# 2. Freeform Custom Placement Input (Right-drag 360° orbit + Left-click place + 1~4 switch + Enter finish!)
	if placement_mode:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				if mb.pressed:
					orbit_dragging = true
					orbit_drag_last = mb.position
				else:
					orbit_dragging = false
			elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				if not action_panel.get_global_rect().has_point(mb.position):
					_update_ghost_from_screen_pos(mb.position)
					_place_active_item_at_ghost(false)
		elif event is InputEventMouseMotion:
			var mm := event as InputEventMouseMotion
			if orbit_dragging:
				var d := mm.position - orbit_drag_last
				orbit_drag_last = mm.position
				orbit_yaw -= d.x * 0.011
				orbit_pitch = clampf(orbit_pitch + d.y * 0.007, 0.12, 1.08)
				_apply_orbit_camera_target()
			_update_ghost_from_screen_pos(mm.position)
		elif event is InputEventKey and event.pressed and not event.echo:
			var kc := (event as InputEventKey).keycode
			if kc == KEY_1:
				_select_placement_tool(0)
			elif kc == KEY_2:
				_select_placement_tool(1)
			elif kc == KEY_3:
				_select_placement_tool(2)
			elif kc == KEY_4:
				_select_placement_tool(3)
			elif kc == KEY_SPACE:
				_place_active_item_at_ghost(true)
			elif kc == KEY_ENTER or kc == KEY_KP_ENTER:
				_finish_placement_stage()
		return

	# 3. Pouring / Shaving / Drop Input
	if event is InputEventKey:
		var ek := event as InputEventKey
		if ek.keycode == KEY_SPACE:
			if ek.pressed and not ek.echo:
				_on_action_press()
			elif not ek.pressed:
				_on_action_release()
		elif ek.pressed and not ek.echo:
			if (dish_idx == 2 or dish_idx == 3) and sub_step == 0 and (ek.keycode == KEY_A or ek.keycode == KEY_D or ek.keycode == KEY_LEFT or ek.keycode == KEY_RIGHT):
				_add_shave_progress(0.13)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				last_mouse_pos = mb.position
				if not primary_action_btn.get_global_rect().has_point(mb.position):
					_on_action_press()
			else:
				_on_action_release()
	elif event is InputEventMouseMotion and is_holding:
		var mm := event as InputEventMouseMotion
		var move_d: float = mm.position.distance_to(last_mouse_pos)
		last_mouse_pos = mm.position
		if (dish_idx == 2 or dish_idx == 3) and sub_step == 0:
			_add_shave_progress(move_d * 0.0011)
		elif dish_idx == 1 and sub_step == 1:
			meter_val = minf(1.0, meter_val + move_d * 0.00055)


func _process(delta: float) -> void:
	var real_dt := minf(delta / maxf(Engine.time_scale, 0.001), 0.05)
	var t := Time.get_ticks_msec() * 0.001

	if step_lock_t > 0.0:
		step_lock_t = maxf(0.0, step_lock_t - real_dt)
	if hold_sfx_cd > 0.0:
		hold_sfx_cd = maxf(0.0, hold_sfx_cd - real_dt)
	if flake_spawn_cd > 0.0:
		flake_spawn_cd = maxf(0.0, flake_spawn_cd - real_dt)
	if toast_timer > 0.0:
		toast_timer -= real_dt
		if toast_timer <= 0.0 and toast_panel:
			toast_timer = 0.0
			GameUI.animate_toast_out(toast_panel)

	# Keyboard Q/E or Left/Right smooth 360° camera rotation during placement & showcase!
	if orbit_enabled:
		var rot_in := 0.0
		if Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_LEFT):
			rot_in -= 1.0
		if Input.is_key_pressed(KEY_E) or Input.is_key_pressed(KEY_RIGHT):
			rot_in += 1.0
		if absf(rot_in) > 0.01:
			orbit_yaw += rot_in * 2.1 * real_dt
			showcase_auto_rot = false
			_apply_orbit_camera_target()
			if placement_mode:
				_update_ghost_from_screen_pos(get_viewport().get_mouse_position())
		elif phase == "dish_showcase" and showcase_auto_rot and not orbit_dragging:
			orbit_yaw += 0.65 * real_dt
			_apply_orbit_camera_target()

	# Update falling shaved-ice snowflakes!
	for i in range(falling_flakes.size() - 1, -1, -1):
		var fk: Dictionary = falling_flakes[i]
		var fn: MeshInstance3D = fk["node"]
		var fv: Vector3 = fk["vel"]
		fv.y -= 4.2 * delta
		fk["vel"] = fv
		if is_instance_valid(fn):
			fn.position += fv * delta
			if fn.position.y <= float(fk["land_y"]):
				fn.queue_free()
				falling_flakes.remove_at(i)
		else:
			falling_flakes.remove_at(i)

	# Animate per-dish showcase orbiting delicate mini-sparkles (keeps exact 0.032m micro size!)
	for sp in showcase_sparkles:
		var sn: Node3D = sp["node"]
		if is_instance_valid(sn):
			var a := float(sp["ang"]) + t * 1.15
			var ph := float(sp["phase"])
			sn.position = orbit_pivot + Vector3(cos(a) * 0.58, sin(t * 2.4 + ph) * 0.16, sin(a) * 0.58)
			var sc := (0.65 + 0.40 * sin(t * 5.0 + ph)) * 0.032
			sn.scale = Vector3.ONE * sc

	if chime_ring_t > 0.0 and door_chime_node:
		chime_ring_t = maxf(0.0, chime_ring_t - real_dt)
		door_chime_node.rotation.z = sin(t * 22.0) * 0.24 * (chime_ring_t / 1.6)

	for fh in floating_hearts:
		var hn: Node3D = fh["node"]
		var hb: Vector3 = fh["base"]
		var ph: float = float(fh["phase"])
		var hsc: float = float(fh["scale"])
		if is_instance_valid(hn):
			var cyc := fmod(t * 0.28 + ph, 1.0)
			hn.position = hb + Vector3(sin(t * 1.8 + ph * 3.0) * 0.08, cyc * 0.72, cos(t * 1.4 + ph * 2.0) * 0.06)
			hn.rotation.y = sin(t * 1.5 + ph) * 0.45
			hn.scale = Vector3.ONE * maxf(0.01, sin(cyc * PI) * hsc)

	if phase == "intro":
		_process_intro(delta, t)

	elif phase == "craft":
		elapsed_time += delta
		_process_craft_step(delta)
		_refresh_hud()
		if player_model:
			player_model.update_anim(false, false, delta)

	elif phase == "dish_showcase":
		if player_model:
			player_model.update_anim(false, false, delta)

	elif phase == "plating":
		plating_t += delta
		if player_model:
			player_model.update_anim(false, false, delta)
		if plating_t >= 2.45:
			_start_reunion()

	elif phase == "reunion":
		_process_reunion(delta, t)

	if camera and phase != "intro":
		var sway := Vector3(sin(t * 0.7) * 0.025, cos(t * 0.5) * 0.018, 0.0) if not orbit_enabled else Vector3.ZERO
		var desired_pos := cam_pos_target if orbit_enabled else (cam_look_target + (cam_pos_target - cam_look_target) * cam_zoom)
		var lerp_spd := 10.0 if orbit_enabled else 6.0
		camera.position = camera.position.lerp(desired_pos + sway, minf(1.0, real_dt * lerp_spd))
		cam_look_curr = cam_look_curr.lerp(cam_look_target, minf(1.0, real_dt * 8.0))
		camera.look_at(cam_look_curr, Vector3.UP)
		GameJuice.apply_camera_shake(camera)


func _process_craft_step(delta: float) -> void:
	if placement_mode:
		return
	var parts: Dictionary = current_dish_data["parts"]

	if dish_idx == 4 and sub_step == 0:
		meter_val += meter_dir * 1.02 * delta
		if meter_val >= 1.0:
			meter_val = 1.0; meter_dir = -1.0
		elif meter_val <= 0.0:
			meter_val = 0.0; meter_dir = 1.0
		bar_needle.position.x = meter_val * 534.0
		var cake_p: Node3D = parts["cake_slice"]
		cake_p.position = Vector3(lerpf(-0.34, 0.38, meter_val), 0.24, 0.02)

	elif is_holding:
		if (dish_idx == 0 and sub_step == 0) or (dish_idx == 1):
			meter_val = minf(1.0, meter_val + delta * 0.56)
			bar_fill.size.x = 540.0 * meter_val
			if dish_idx == 0:
				_update_pour(parts["tea"])
				if hold_sfx_cd <= 0.0:
					hold_sfx_cd = 0.20; SoundFX.play("liquid_pour", -7.5, lerpf(0.90, 1.24, meter_val))
			elif dish_idx == 1 and sub_step == 0:
				_update_pour(parts["tea"])
				if hold_sfx_cd <= 0.0:
					hold_sfx_cd = 0.20; SoundFX.play("liquid_pour", -7.5, lerpf(0.86, 1.18, meter_val))
			elif dish_idx == 1 and sub_step == 1:
				var fp: Node3D = parts["cheese_foam"]
				# Keep X/Z flush with inner cup wall at 1.0 while smoothly raising cheese foam height!
				fp.scale = Vector3(1.0, maxf(0.10, meter_val), 1.0)
				fp.rotation.y += delta * 4.5
				if hold_sfx_cd <= 0.0:
					hold_sfx_cd = 0.16; SoundFX.play("cream_pipe", -6.5, lerpf(0.92, 1.18, meter_val))
			if meter_val >= 1.0:
				_on_action_release()
		elif (dish_idx == 2 or dish_idx == 3) and sub_step == 0:
			if flake_spawn_cd <= 0.0:
				flake_spawn_cd = 0.055
				_add_shave_progress(0.026)


func _process_reunion(delta: float, t: float) -> void:
	reunion_t += delta
	var tbl_pos := Vector3(2.65, 0.0, 0.28)
	var seat_pos := tbl_pos + Vector3(1.38, 0.0, -0.05)

	if player_model:
		player_model.update_anim(false, false, delta)

	if reunion_stage == 0:
		var walk_t := clampf(reunion_t / 2.2, 0.0, 1.0)
		var wp0 := Vector3(2.90, 0.0, -4.10)
		var wp1 := Vector3(3.95, 0.0, -1.60)
		var cur_p := wp0.lerp(wp1, walk_t * 2.0) if walk_t < 0.5 else wp1.lerp(seat_pos, (walk_t - 0.5) * 2.0)
		var dir_v := (cur_p - partner_model.position)
		if dir_v.length() > 0.002:
			partner_model.rotation.y = lerp_angle(partner_model.rotation.y, atan2(dir_v.x, dir_v.z), minf(1.0, delta * 10.0))
		partner_model.position = cur_p
		partner_model.update_anim(true, false, delta)
		if walk_t >= 1.0:
			reunion_stage = 1
			reunion_t = 0.0
			partner_model.rotation_degrees = Vector3(0.0, -90.0, 0.0)
			if mood_tier == 4:
				partner_model.position = seat_pos
				partner_model.trigger_angry()
				SoundFX.play("angry", -5.0)
			else:
				partner_model.position = seat_pos + Vector3(0.0, 0.34, 0.0)
				partner_model.set_sitting(true)
				partner_model.trigger_celebrate()
				SoundFX.play("victory", -5.0)
			mood_badge = _build_mood_badge(mood_tier)
			partner_model.add_child(mood_badge)
			_show_toast("TA（%s）：『%s』" % [mood_name, mood_quote], 4.8)

	elif reunion_stage == 1:
		partner_model.update_anim(false, false, delta)
		if mood_badge and is_instance_valid(mood_badge):
			mood_badge.position.y = 2.08 + sin(t * 4.5) * 0.08
			mood_badge.rotation.y += delta * 1.8
		if mood_tier == 4 and reunion_t >= 2.0 and not partner_model.is_sitting:
			partner_model.position = seat_pos + Vector3(0.0, 0.34, 0.0)
			partner_model.set_sitting(true)
			partner_model.trigger_celebrate()
			if mood_badge and is_instance_valid(mood_badge):
				mood_badge.queue_free()
			mood_badge = _build_mood_badge(2)
			partner_model.add_child(mood_badge)
			SoundFX.play("victory", -4.5)
			GameJuice.spawn_splash(self, tbl_pos + Vector3(0, 1.35, 0), Color(1.0, 0.64, 0.80), 18, 0.90, true)
		if reunion_t >= 4.4 and not cleared:
			cleared = true
			phase = "done"
			player_model.trigger_celebrate()
			partner_model.trigger_celebrate()
			var stats := {
				"level": 6,
				"role": role,
				"time": finish_time,
				"craft_score": roundi(craft_score),
				"mood_name": mood_name,
				"mood_quote": mood_quote,
			}
			level_cleared.emit(stats)
