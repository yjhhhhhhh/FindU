extends Node3D
class_name Level7Scene

signal level_cleared(stats: Dictionary)
signal back_to_select
signal restart_level

## Level 7: 沸腾鸳鸯锅（鹿茸菇帽奇遇）
## Miniature 3D adventure inside a giant steaming Taiji Yuanyang Hotpot!
## Stage 1 (Spicy Red Broth): Swim & island-hop while managing Spiciness, dodging boiling chili
##   bubbles, whirlpools, patrolling chilies, and giant sky ladle/chopsticks to find 「鹿茸菇帽」.
## Stage 2 (Taiji S-Divider): Activate 2 Glowing Mushroom Steam Valves beside the copper S-wall
##   to unleash the Grand Boiling Broth Geyser and soar cleanly over the divider into Clear Broth!
## Stage 3 (Creamy Clear Broth): Dash past bouncing giant meatballs, drifting scallions/radishes,
##   and a swirling broth current to reunite with TA on the Lotus-Corn Island!

const POT_RADIUS := 23.0
const S_AMP := 5.4
const WALL_HALF_THICK := 0.44
const WALL_TOP_Y := 3.15
const PLAYER_R := 0.46

const SWIM_ACCEL := 22.0
const SWIM_DRAG := 3.2
const SWIM_MAX_SPD := 7.4
const LAND_ACCEL := 38.0
const LAND_DECEL := 28.0
const LAND_MAX_SPD := 6.6

var role: String = "boy"
var partner_role: String = "girl"

# Phases: "intro" -> "play" -> "geyser_flight" -> "ladle_caught" -> "finale" -> "done"
var phase: String = "intro"
var intro_timer: float = 0.0
var elapsed_time: float = 0.0
var finale_timer: float = 0.0
var cleared: bool = false

# Player state
var player_root: Node3D
var player_model: Chibi3D
var p_pos: Vector3 = Vector3(-10.5, 0.56, 12.2)
var p_vel: Vector3 = Vector3.ZERO
var p_yaw: float = 0.0
var p_on_island: bool = true
var p_in_clear: bool = false
var p_anim_scale: Vector3 = Vector3.ONE
var p_scale_vel: Vector3 = Vector3.ZERO
var jump_buffer: float = 0.0
var attack_cd: float = 0.0
var swim_sfx_cd: float = 0.0
var wake_cd: float = 0.0
var numb_timer: float = 0.0
var invuln_timer: float = 0.0
var spicy_heat: float = 0.0
var spicy_overheat_count: int = 0
var ladle_caught_count: int = 0
var has_mushroom_hat: bool = false
var hat_shield_ready: bool = false
var hat_shield_cd: float = 0.0
var valves_lit: int = 0
var geyser_unlocked: bool = false

# Geyser parabolic flight state
var flight_t: float = 0.0
var flight_dur: float = 1.45
var flight_start: Vector3 = Vector3.ZERO
var flight_end: Vector3 = Vector3(3.8, 0.15, 0.2)

# Ladle / Chopsticks sky hazard state
var ladle_root: Node3D
var ladle_metal_mesh: Node3D
var ladle_chopsticks_mesh: Node3D
var ladle_chop_l: Node3D
var ladle_chop_r: Node3D
var ladle_shadow_ring: MeshInstance3D
var ladle_shadow_bars: Node3D
var ladle_mode: String = "ladle"  # "ladle" or "chopsticks"
var ladle_state: String = "idle"  # "idle" -> "warn" -> "plunge" -> "scoop_hold" -> "toss" -> "retract"
var ladle_timer: float = 7.2
var ladle_target: Vector3 = Vector3.ZERO
var ladle_plunge_y: float = -0.35
var ladle_shadow_y: float = 0.10
var ladle_warn_dur: float = 1.65
var ladle_toss_start: Vector3 = Vector3.ZERO
var ladle_toss_end: Vector3 = Vector3.ZERO
var ladle_toss_t: float = 0.0

# Telepathy ripple state
var telepathy_cd: float = 0.0
var telepathy_t: float = -1.0
var telepathy_origin: Vector2 = Vector2.ZERO
var telepathy_motes: Array[Dictionary] = []

# World references
var camera: Camera3D
var broth_mat: ShaderMaterial
var partner_root: Node3D
var partner_model: Chibi3D
var partner_pos: Vector3 = Vector3(14.2, 0.66, -6.4)
var hat_pickup_node: Node3D = null
var hat_pickup_pos: Vector3 = Vector3(-12.2, 0.60, -11.8)
var geyser_node: Node3D = null
var geyser_plume: Node3D = null
var geyser_core_mesh: Node3D = null
var geyser_crown_mesh: Node3D = null
var geyser_idle_bubbles: Array[Dictionary] = []
var geyser_drops: Array[Dictionary] = []
var geyser_base_foams: Array[Dictionary] = []
var geyser_pos: Vector3 = Vector3(-2.3, 0.0, 0.2)

# Entity collections
var food_islands: Array[Dictionary] = []
var push_tofus: Array[Dictionary] = []
var boiling_bubbles: Array[Dictionary] = []
var vortices: Array[Dictionary] = []
var chili_patrols: Array[Dictionary] = []
var steam_valves: Array[Dictionary] = []
var bouncing_balls: Array[Dictionary] = []
var clear_barriers: Array[Dictionary] = []
var current_chevrons: Array[Dictionary] = []
var steam_clouds: Array[Dictionary] = []
var wake_rings: Array[Dictionary] = []
var splash_drops: Array[Dictionary] = []
var slap_waves: Array[Dictionary] = []
var reunion_hearts: Array[Dictionary] = []

# HUD
var ui_layer: CanvasLayer
var hud_label: Label
var hint_label: Label
var toast_panel: Control
var toast_label: Label
var toast_timer: float = 0.0
var spicy_bar_fill: ColorRect
var spicy_bar_lbl: Label
var hat_badge_lbl: Label
var minimap: YuanyangMiniMap


## ============================================================================
## Custom Circular Taiji Yuanyang Hotpot MiniMap (anti-slop-game-ui)
## ============================================================================
class YuanyangMiniMap extends Control:
	var pot_r: float = 23.0
	var s_amp: float = 5.4
	var player_xz := Vector2.ZERO
	var player_yaw: float = 0.0
	var ta_xz := Vector2(14.2, -6.4)
	var hat_xz := Vector2(-12.2, -11.8)
	var hat_collected: bool = false
	var valves: Array[Dictionary] = []
	var geyser_xz := Vector2(-2.3, 0.2)
	var geyser_ready: bool = false
	var ladle_warn_active: bool = false
	var ladle_warn_xz := Vector2.ZERO
	var ladle_warn_prog: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(168, 168)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _to_map(xz: Vector2) -> Vector2:
		var c := size * 0.5
		var rad := minf(size.x, size.y) * 0.43
		return c + (xz / pot_r) * rad

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.43
		var t_now := Time.get_ticks_msec() * 0.001

		# Outer brushed copper hotpot handles (left & right lugs)
		draw_rect(Rect2(c.x - r - 11, c.y - 12, 10, 24), Color(0.84, 0.58, 0.30, 0.92))
		draw_rect(Rect2(c.x + r + 1, c.y - 12, 10, 24), Color(0.84, 0.58, 0.30, 0.92))

		# Outer dark brass shadow ring + metallic rim
		draw_circle(c, r + 6.0, Color(0.08, 0.05, 0.04, 0.88))
		draw_circle(c, r + 3.5, Color(0.86, 0.62, 0.34, 0.96))

		# Build exact Red (left) and White (right) polygons split along the Taiji S-curve!
		var s_pts := PackedVector2Array()
		var segs := 28
		for i in range(segs + 1):
			var u := float(i) / float(segs)
			var zn := lerpf(-1.0, 1.0, u)
			var sx_n := (s_amp / pot_r) * sin(zn * PI)
			s_pts.append(c + Vector2(sx_n, zn) * r)

		var red_poly := PackedVector2Array()
		for pt in s_pts:
			red_poly.append(pt)
		for i in range(1, segs):
			var a := lerpf(PI * 0.5, PI * 1.5, float(i) / float(segs))
			red_poly.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(red_poly, Color(0.56, 0.11, 0.06, 0.94))

		var white_poly := PackedVector2Array()
		for i in range(segs, -1, -1):
			white_poly.append(s_pts[i])
		for i in range(1, segs):
			var a := lerpf(-PI * 0.5, PI * 0.5, float(i) / float(segs))
			white_poly.append(c + Vector2(cos(a), sin(a)) * r)
		draw_colored_polygon(white_poly, Color(0.90, 0.85, 0.74, 0.94))

		# Copper S-divider line & inner rim highlight
		draw_polyline(s_pts, Color(0.94, 0.72, 0.38, 0.98), 3.0, true)
		draw_arc(c, r, 0.0, TAU, 48, Color(0.98, 0.80, 0.46, 0.96), 2.5, true)

		# 2 Steam valves along S-wall
		for v in valves:
			var vp := _to_map(v["xz"])
			var lit: bool = v["lit"]
			var vcol := Color(1.0, 0.92, 0.36) if lit else Color(0.96, 0.62, 0.30, 0.90)
			draw_circle(vp, 4.4 if lit else 3.4, Color(0.10, 0.06, 0.04, 0.85))
			draw_circle(vp, 3.2 if lit else 2.4, vcol)

		# Grand Boiling Red-Broth Fountain
		var gp := _to_map(geyser_xz)
		if geyser_ready:
			var pr := 5.5 + sin(t_now * 6.0) * 1.8
			draw_arc(gp, pr, 0.0, TAU, 18, Color(1.0, 0.76, 0.28, 0.96), 2.2, true)
			draw_circle(gp, 3.6, Color(1.0, 0.32, 0.10))
			draw_circle(gp, 1.8, Color(1.0, 0.88, 0.42))
		else:
			draw_circle(gp, 2.2, Color(1.0, 0.52, 0.22, 0.55))

		# Deer Mushroom Hat keepsake (when uncollected)
		if not hat_collected:
			var hp := _to_map(hat_xz)
			var pulse := 5.4 + sin(t_now * 5.0) * 1.4
			draw_arc(hp, pulse, 0.0, TAU, 16, Color(1.0, 0.88, 0.36, 0.92), 1.8, true)
			draw_circle(hp, 3.8, Color(0.94, 0.68, 0.32))
			draw_circle(hp, 1.8, Color(1.0, 0.96, 0.82))

		# Ladle / Chopsticks incoming drop warning zone!
		if ladle_warn_active:
			var lp := _to_map(ladle_warn_xz)
			var lr := lerpf(15.0, 6.5, clampf(ladle_warn_prog, 0.0, 1.0))
			draw_circle(lp, lr, Color(0.98, 0.18, 0.12, 0.28))
			draw_arc(lp, lr, 0.0, TAU, 20, Color(1.0, 0.26, 0.16, 0.96), 2.2, true)

		# TA beacon in Clear Broth
		var tp := _to_map(ta_xz)
		var tp_r := 6.0 + sin(t_now * 4.5) * 1.4
		draw_arc(tp, tp_r, 0.0, TAU, 16, Color(1.0, 0.36, 0.58, 0.86), 1.8, true)
		draw_circle(tp, 4.2, Color(1.0, 0.42, 0.64))
		draw_circle(tp, 1.8, Color(1.0, 0.94, 0.96))

		# Player marker + facing pointer
		var pp := _to_map(player_xz)
		var fwd := Vector2(sin(player_yaw), cos(player_yaw))
		draw_circle(pp, 5.2, Color(0.06, 0.08, 0.10, 0.92))
		draw_circle(pp, 3.6, Color(0.32, 0.96, 1.0))
		draw_line(pp, pp + fwd * 8.5, Color(1.0, 0.98, 0.84), 2.0, true)


## ============================================================================
## Lifecycle & Core Helpers
## ============================================================================
func init_role(p_role: String) -> void:
	role = p_role
	partner_role = "girl" if role == "boy" else "boy"


func _exit_tree() -> void:
	SoundFX.stop_hotpot_ambient()


static func divider_x(z_val: float) -> float:
	var zn := clampf(z_val / POT_RADIUS, -1.0, 1.0)
	return S_AMP * sin(zn * PI)


func _closest_s_wall_point(pos_xz: Vector2) -> Dictionary:
	## Exact closest point & normal on the Taiji S-curve (analytical local refinement).
	var best_z := clampf(pos_xz.y, -POT_RADIUS, POT_RADIUS)
	var best_d2 := 1e9
	# Coarse local window around pos_xz.y
	for i in range(-12, 13):
		var zc := clampf(pos_xz.y + float(i) * 0.55, -POT_RADIUS, POT_RADIUS)
		var xc := divider_x(zc)
		var d2 := pos_xz.distance_squared_to(Vector2(xc, zc))
		if d2 < best_d2:
			best_d2 = d2
			best_z = zc
	# Fine polish
	var step := 0.25
	for _k in range(5):
		for dir in [-1.0, 1.0]:
			var zc := clampf(best_z + dir * step, -POT_RADIUS, POT_RADIUS)
			var xc := divider_x(zc)
			var d2 := pos_xz.distance_squared_to(Vector2(xc, zc))
			if d2 < best_d2:
				best_d2 = d2
				best_z = zc
		step *= 0.5
	var wp := Vector2(divider_x(best_z), best_z)
	var diff := pos_xz - wp
	var dist := diff.length()
	var nrm := (diff / dist) if dist > 0.0005 else Vector2(-1.0 if pos_xz.x < wp.x else 1.0, 0.0)
	return {"point": wp, "dist": dist, "normal": nrm}


func _mat(col: Color, rough: float = 0.72, metallic: float = 0.0, emit_col: Color = Color.BLACK, emit_e: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = metallic
	m.metallic_specular = 0.58 if metallic > 0.2 else (0.18 if rough > 0.5 else 0.45)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m


func _ready() -> void:
	_setup_env_and_lighting()
	_build_outer_table_and_pot()
	_build_broth_and_s_divider()
	_build_red_broth_world()
	_build_clear_broth_world()
	_build_ladle_and_chopsticks()
	_build_player_and_partner()
	_build_hud()

	SoundFX.start_hotpot_ambient()
	SoundFX.set_hotpot_intensity(0.85)
	_show_toast("哇！我们掉进巨型沸腾鸳鸯锅啦！先在红汤寻觅「鹿茸菇帽」降温护体吧~（Space/Enter 跳过开场）", 3.2)


func _setup_env_and_lighting() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.16, 0.09, 0.06)
	smat.sky_horizon_color = Color(0.36, 0.20, 0.12)
	smat.ground_bottom_color = Color(0.10, 0.06, 0.04)
	smat.ground_horizon_color = Color(0.24, 0.14, 0.09)
	sky.sky_material = smat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.50, 0.42)
	env.ambient_light_energy = 0.68
	env.fog_enabled = true
	env.fog_light_color = Color(0.46, 0.29, 0.20)
	env.fog_density = 0.0085
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.05
	env.tonemap_mode = Environment.TONE_MAPPER_ACES

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Warm overhead restaurant pendant sun
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.93, 0.82)
	key.light_energy = .397
	key.shadow_enabled = true
	key.rotation_degrees = Vector3(-56, -24, 0)
	add_child(key)

	# Spicy Red Broth fiery warm glow (left side chromatic contrast)
	var red_glow := OmniLight3D.new()
	red_glow.light_color = Color(1.0, 0.36, 0.12)
	red_glow.light_energy = 1.04
	red_glow.omni_range = 26.0
	red_glow.position = Vector3(-11.0, 6.2, 0.0)
	add_child(red_glow)

	# Creamy Clear Broth warm ivory glow (right side contrast, restrained to keep lotus/radish details!)
	var white_glow := OmniLight3D.new()
	white_glow.light_color = Color(1.0, 0.96, 0.86)
	white_glow.light_energy = .235
	white_glow.omni_range = 26.0
	white_glow.position = Vector3(11.5, 6.4, -2.0)
	add_child(white_glow)

	camera = Camera3D.new()
	camera.fov = 43.0
	camera.far = 160.0
	add_child(camera)
	camera.look_at_from_position(partner_pos + Vector3(3.0, 8.8, 10.5), partner_pos + Vector3(0.0, 0.8, 0.0), Vector3.UP)


## ============================================================================
## Giant Miniature World: Copper Pot, S-Divider, Broth & Restaurant Table
## ============================================================================
func _build_outer_table_and_pot() -> void:
	# Giant warm dark-walnut hotpot dining table far below the rim
	var tbl := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(118.0, 2.0, 118.0)
	tbl.mesh = tm
	tbl.material_override = VisualPolish.make_terrain_mat(
		Color(0.32, 0.20, 0.12), Color(0.46, 0.30, 0.18), Color(0.18, 0.10, 0.07), 0.14, 0.56, 0.82, 0.22
	)
	tbl.position = Vector3(0.0, -3.4, 0.0)
	add_child(tbl)

	# Glowing induction-cooker crimson heat ring under the giant pot!
	var stove_ring := MeshInstance3D.new()
	var stm := TorusMesh.new()
	stm.inner_radius = POT_RADIUS + 0.8
	stm.outer_radius = POT_RADIUS + 2.6
	stm.rings = 48
	stm.ring_segments = 10
	stove_ring.mesh = stm
	stove_ring.material_override = _mat(Color(1.0, 0.30, 0.08), 0.25, 0.0, Color(1.0, 0.34, 0.08), 2.4)
	stove_ring.position = Vector3(0.0, -2.25, 0.0)
	add_child(stove_ring)

	# Towering Brushed Stainless/Copper Hotpot Outer Wall (curved circular cylinder shell!)
	var copper_in := _mat(Color(0.76, 0.56, 0.36), 0.26, 0.82)
	var copper_out := _mat(Color(0.68, 0.44, 0.24), 0.24, 0.86)
	var brass_rim := _mat(Color(0.92, 0.72, 0.40), 0.20, 0.90)

	for y in [.52,.75,4.78,5.16]:
		var band := TorusMesh.new()
		band.inner_radius = POT_RADIUS-.106
		band.outer_radius = POT_RADIUS+.069
		band.rings = 128
		band.ring_segments = 6
		CraftMesh.put(self,band,Vector3.UP*y,brass_rim)
	var wall_segs := 112
	var wall_h := 7.6
	var wall_y0 := -2.2
	var r_in := POT_RADIUS
	var r_out := POT_RADIUS + 1.15

	var st_in := SurfaceTool.new()
	st_in.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_out := SurfaceTool.new()
	st_out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(wall_segs):
		var a0 := float(i) / float(wall_segs) * TAU
		var a1 := float(i + 1) / float(wall_segs) * TAU
		var c0 := cos(a0); var s0 := sin(a0)
		var c1 := cos(a1); var s1 := sin(a1)
		# Inner curved wall facing pot center
		var i00 := Vector3(c0 * r_in, wall_y0, s0 * r_in)
		var i10 := Vector3(c1 * r_in, wall_y0, s1 * r_in)
		var i01 := Vector3(c0 * r_in, wall_y0 + wall_h, s0 * r_in)
		var i11 := Vector3(c1 * r_in, wall_y0 + wall_h, s1 * r_in)
		st_in.add_vertex(i00); st_in.add_vertex(i01); st_in.add_vertex(i11)
		st_in.add_vertex(i00); st_in.add_vertex(i11); st_in.add_vertex(i10)
		# Outer gleaming wall
		var o00 := Vector3(c0 * r_out, wall_y0, s0 * r_out)
		var o10 := Vector3(c1 * r_out, wall_y0, s1 * r_out)
		var o01 := Vector3(c0 * r_out, wall_y0 + wall_h, s0 * r_out)
		var o11 := Vector3(c1 * r_out, wall_y0 + wall_h, s1 * r_out)
		st_out.add_vertex(o00); st_out.add_vertex(o10); st_out.add_vertex(o11)
		st_out.add_vertex(o00); st_out.add_vertex(o11); st_out.add_vertex(o01)
	st_in.index(); st_in.generate_normals()
	var mi_in := MeshInstance3D.new()
	mi_in.mesh = st_in.commit()
	mi_in.material_override = copper_in
	add_child(mi_in)

	st_out.index(); st_out.generate_normals()
	var mi_out := MeshInstance3D.new()
	mi_out.mesh = st_out.commit()
	mi_out.material_override = copper_out
	add_child(mi_out)

	# Rolled gleaming brass pot lip & 2 giant curved ear handles
	var lip := MeshInstance3D.new()
	var lip_m := TorusMesh.new()
	lip_m.inner_radius = POT_RADIUS - 0.15
	lip_m.outer_radius = POT_RADIUS + 1.45
	lip_m.rings = 64
	lip_m.ring_segments = 14
	lip.mesh = lip_m
	lip.material_override = brass_rim
	lip.position = Vector3(0.0, wall_y0 + wall_h, 0.0)
	add_child(lip)

	for side in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		var em := TorusMesh.new()
		em.inner_radius = 2.6
		em.outer_radius = 3.55
		em.rings = 24
		em.ring_segments = 12
		ear.mesh = em
		ear.material_override = brass_rim
		ear.position = Vector3(side * (POT_RADIUS + 2.4), wall_y0 + wall_h - 1.4, 0.0)
		ear.rotation_degrees = Vector3(14.0, 0.0, side * 12.0)
		add_child(ear)

	# Giant Table Props outside the pot (reinforces awesome miniature scale!)
	var ceramic := _mat(Color(0.95, 0.92, 0.86), 0.22, 0.04)
	var sesame := _mat(Color(0.72, 0.48, 0.16), 0.14)
	var green_sc := _mat(Color(0.24, 0.68, 0.24), 0.55)
	for bpos in [Vector3(-31.5, -2.3, -15.0), Vector3(32.5, -2.3, -12.0)]:
		var bowl := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 5.6; bm.bottom_radius = 3.4; bm.height = 4.2; bm.radial_segments = 24
		bowl.mesh = bm; bowl.material_override = ceramic; bowl.position = bpos + Vector3(0, 2.1, 0)
		add_child(bowl)
		var dip := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = 5.0; dm.bottom_radius = 4.8; dm.height = 0.2; dm.radial_segments = 20
		dip.mesh = dm; dip.material_override = sesame; dip.position = bpos + Vector3(0, 3.8, 0)
		add_child(dip)
		for _sc in range(8):
			var bit := MeshInstance3D.new()
			var btm := CylinderMesh.new()
			btm.top_radius = 0.42; btm.bottom_radius = 0.42; btm.height = 0.18
			bit.mesh = btm; bit.material_override = green_sc
			bit.position = bpos + Vector3(randf_range(-3.0, 3.0), 3.98, randf_range(-3.0, 3.0))
			add_child(bit)

	# Giant resting chopsticks & warm pendant lanterns far above the table
	var wood_mat := _mat(Color(0.68, 0.45, 0.24), 0.52)
	for off_z in [-29.2, -31.0]:
		var chop := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.35; cm.bottom_radius = 0.72; cm.height = 38.0; cm.radial_segments = 10
		chop.mesh = cm; chop.material_override = wood_mat
		chop.position = Vector3(2.0, -1.5, off_z)
		chop.rotation_degrees = Vector3(0.0, 4.0, 90.0)
		add_child(chop)

	for lamp_p in [Vector3(-12.0, 22.0, -18.0), Vector3(13.0, 22.0, -18.0)]:
		var lshade := MeshInstance3D.new()
		var lsm := CylinderMesh.new()
		lsm.top_radius = 1.2; lsm.bottom_radius = 4.5; lsm.height = 2.8; lsm.radial_segments = 18
		lshade.mesh = lsm; lshade.material_override = copper_out; lshade.position = lamp_p
		add_child(lshade)
		var lbulb := MeshInstance3D.new()
		var lbm := SphereMesh.new()
		lbm.radius = 1.6; lbm.height = 2.4
		lbulb.mesh = lbm; lbulb.material_override = _mat(Color(1.0, 0.90, 0.62), 0.1, 0.0, Color(1.0, 0.86, 0.48), 3.0)
		lbulb.position = lamp_p + Vector3(0, -1.2, 0)
		add_child(lbulb)


func _build_broth_and_s_divider() -> void:
	# 1. Dense radial polar-grid broth disc so vertex boil waves & S-curve transition are silky smooth!
	broth_mat = VisualPolish.make_hotpot_broth_mat(POT_RADIUS, S_AMP)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 32
	var segs := 64
	var r_disc := POT_RADIUS + 0.05
	var grid: Array[Array] = []
	for ri in range(rings + 1):
		var rr := r_disc * (float(ri) / float(rings))
		var row: Array[Vector3] = []
		for si in range(segs):
			var a := float(si) / float(segs) * TAU
			row.append(Vector3(cos(a) * rr, 0.0, sin(a) * rr))
		grid.append(row)
	for ri in range(rings):
		for si in range(segs):
			var sn := (si + 1) % segs
			var a: Vector3 = grid[ri][si]
			var b: Vector3 = grid[ri][sn]
			var c: Vector3 = grid[ri + 1][sn]
			var d: Vector3 = grid[ri + 1][si]
			# Upward +Y outward-facing CCW winding!
			if ri == 0:
				st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(a)
				st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(d)
				st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(c)
			else:
				st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(a)
				st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(c)
				st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(b)
				st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(a)
				st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(d)
				st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(c)
	st.index()
	st.generate_normals()
	var broth_mi := MeshInstance3D.new()
	broth_mi.mesh = st.commit()
	broth_mi.material_override = broth_mat
	broth_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(broth_mi)

	# 2. Iconic S-Shaped Taiji Copper Divider Wall (rises WALL_TOP_Y = 3.15m above broth!)
	var div_mat := _mat(Color(0.84, 0.62, 0.36), 0.22, 0.88)
	var div_top_mat := _mat(Color(0.98, 0.80, 0.48), 0.18, 0.92, Color(0.95, 0.68, 0.28), 0.15)
	var st_w := SurfaceTool.new()
	st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 54
	var y_bot := -1.8
	var y_top := WALL_TOP_Y
	var left_bot: Array[Vector3] = []
	var right_bot: Array[Vector3] = []
	var left_top: Array[Vector3] = []
	var right_top: Array[Vector3] = []
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var zz := lerpf(-POT_RADIUS, POT_RADIUS, u)
		var xx := divider_x(zz)
		# Derivative dx/dz = S_AMP * (PI / POT_RADIUS) * cos(zz / POT_RADIUS * PI)
		var dxdz := S_AMP * (PI / POT_RADIUS) * cos((zz / POT_RADIUS) * PI)
		var tang := Vector2(dxdz, 1.0).normalized()
		var nrm := Vector2(tang.y, -tang.x)  # normal pointing toward +X
		var lp := Vector2(xx, zz) - nrm * WALL_HALF_THICK
		var rp := Vector2(xx, zz) + nrm * WALL_HALF_THICK
		left_bot.append(Vector3(lp.x, y_bot, lp.y))
		right_bot.append(Vector3(rp.x, y_bot, rp.y))
		left_top.append(Vector3(lp.x, y_top, lp.y))
		right_top.append(Vector3(rp.x, y_top, rp.y))

	for i in range(steps):
		# Red-facing side (-normal)
		st_w.add_vertex(left_bot[i]); st_w.add_vertex(left_bot[i + 1]); st_w.add_vertex(left_top[i + 1])
		st_w.add_vertex(left_bot[i]); st_w.add_vertex(left_top[i + 1]); st_w.add_vertex(left_top[i])
		# White-facing side (+normal)
		st_w.add_vertex(right_bot[i]); st_w.add_vertex(right_top[i + 1]); st_w.add_vertex(right_bot[i + 1])
		st_w.add_vertex(right_bot[i]); st_w.add_vertex(right_top[i]); st_w.add_vertex(right_top[i + 1])
		# Top cap
		st_w.add_vertex(left_top[i]); st_w.add_vertex(left_top[i + 1]); st_w.add_vertex(right_top[i + 1])
		st_w.add_vertex(left_top[i]); st_w.add_vertex(right_top[i + 1]); st_w.add_vertex(right_top[i])

	st_w.index()
	st_w.generate_normals()
	var wall_mi := MeshInstance3D.new()
	wall_mi.mesh = st_w.commit()
	wall_mi.material_override = div_mat
	add_child(wall_mi)

	# Continuous smooth rolled copper lip along top crest of S-divider!
	var st_lip := SurfaceTool.new()
	st_lip.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lip_sides := 10
	var lip_rings: Array[Array] = []
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var zz := lerpf(-POT_RADIUS, POT_RADIUS, u)
		var xx := divider_x(zz)
		var dxdz := S_AMP * (PI / POT_RADIUS) * cos((zz / POT_RADIUS) * PI)
		var tang := Vector3(dxdz, 0.0, 1.0).normalized()
		var nrm := Vector3(tang.z, 0.0, -tang.x)
		var center := Vector3(xx, y_top + 0.04, zz)
		var ring: Array[Vector3] = []
		for s in range(lip_sides):
			var ang := float(s) / float(lip_sides) * TAU
			ring.append(center + nrm * (cos(ang) * 0.52) + Vector3.UP * (sin(ang) * 0.24))
		lip_rings.append(ring)
	for i in range(steps):
		for s in range(lip_sides):
			var sn := (s + 1) % lip_sides
			st_lip.add_vertex(lip_rings[i][s]); st_lip.add_vertex(lip_rings[i + 1][sn]); st_lip.add_vertex(lip_rings[i][sn])
			st_lip.add_vertex(lip_rings[i][s]); st_lip.add_vertex(lip_rings[i + 1][s]); st_lip.add_vertex(lip_rings[i + 1][sn])
	st_lip.index(); st_lip.generate_normals()
	var s_lip_mi := MeshInstance3D.new()
	s_lip_mi.mesh = st_lip.commit()
	s_lip_mi.material_override = div_top_mat
	add_child(s_lip_mi)

	# Rising atmospheric steam plumes across both halves (unshaded airy mist, zero dark shadows!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7701
	for i in range(26):
		var ang := rng.randf_range(0.0, TAU)
		var rad := sqrt(rng.randf_range(0.08, 0.88)) * (POT_RADIUS - 2.0)
		var bx := cos(ang) * rad
		var bz := sin(ang) * rad
		var is_w := bx > divider_x(bz)
		var puff := MeshInstance3D.new()
		var pm := SphereMesh.new()
		pm.radius = rng.randf_range(0.75, 1.35); pm.height = pm.radius * 1.3; pm.radial_segments = 14; pm.rings = 8
		puff.mesh = pm
		var scol := Color(1.0, 0.98, 0.94, 0.055) if is_w else Color(1.0, 0.82, 0.68, 0.060)
		var smat_p := _mat(scol, 1.0, 0.0, Color.BLACK, 0.0, scol.a)
		smat_p.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material_override = smat_p
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.position = Vector3(bx, rng.randf_range(0.5, 5.5), bz)
		add_child(puff)
		steam_clouds.append({
			"node": puff, "base": Vector2(bx, bz),
			"phase": rng.randf_range(0.0, 1.0),
			"speed": rng.randf_range(0.16, 0.30),
			"max_a": scol.a,
		})


## ============================================================================
## 3D Hotpot Ingredients Builders (Tofu, Lotus, Corn, Radish, Chili, Star Anise, Meatball)
## ============================================================================
# An annular sector per seed chamber. Walk its four edges in the same
# order as the ellipse inside it. This leaves open holes down to the broth.
func _carve_lotus(root: Node3D, radius: float, h: float, gold: bool) -> void:
	var b := CraftMesh.new()
	var pulp := Color("e6bb75") if gold else Color("e3c69c")
	var rind := Color("b1723d") if gold else Color("bf845a")
	var inner := Color("9b5634")
	var y := Vector3.UP*h
	for i in range(7):
		var a := TAU*i/7.
		var x := Vector3(cos(a),0,sin(a))*radius
		var z := Vector3(-sin(a),0,cos(a))*radius
		var last: Array[Vector3] = []
		for k in range(33):
			var j := k%32
			var u := float(j%8)/8.
			var r: float = [.96,lerpf(.96,.114,u),.114,lerpf(.114,.96,u)][j/8]
			var theta: float = [-1.+2.*u,1.,1.-2.*u,-1.][j/8]*PI/7.
			var edge := (x*cos(theta)+z*sin(theta))*r
			var t := k*TAU/32.-PI*.25
			var c := x*.56
			var v := x*(.213*cos(t))+z*(.153*sin(t))*(1.+.159*cos(t))
			var row: Array[Vector3] = [edge+y,c+v*1.12+y,c+v+Vector3.UP*(h-.06),c+v*.957-Vector3.UP*.24]
			if k>0:
				var tint := pulp.lightened(.016*(i%3))
				b.quad(last[0],row[0],row[1],last[1],tint,Vector3.UP)
				b.quad(last[1],row[1],row[2],last[2],pulp.darkened(.17),Vector3.UP)
				b.quad(last[2],row[2],row[3],last[3],inner,-v)
				if k<=8 or (k>16 and k<=24):
					var o := last[0]-y
					var rim := 1.041 if k<=8 else .813
					var base := Vector3.UP*(h-.082)
					b.quad(last[0],row[0],edge*rim+base,o*rim+base,rind.lightened(.16),Vector3.UP)
					b.quad(o*rim+base,edge*rim+base,edge*rim-Vector3.UP*.34,o*rim-Vector3.UP*.34,rind,edge if k<=8 else -edge)
			last = row
		for j in range(3):
			var p := x*(.82+.034*j)+z*(.026*(i%3)-.08)+y
			b.lobe(p,Vector3(.019,.005,.024)*radius,pulp.darkened(.122),7,3)
	CraftMesh.put(root,b.mesh())


func _add_food_island(pos_xz: Vector2, rad: float, height: float, kind: String, is_clear: bool) -> Dictionary:
	var root := Node3D.new()
	root.position = Vector3(pos_xz.x, 0.0, pos_xz.y)
	add_child(root)

	if kind == "tofu":
		# Spongy golden-cream frozen tofu cube with braised chili-broth edges!
		var tofu_m := VisualPolish.make_organic_mat(Color(0.95, 0.86, 0.66), 4.2, 0.78, 0.96)
		var crust_m := _mat(Color(0.84, 0.44, 0.18), 0.72)
		var cube := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(rad * 1.72, height + 0.48, rad * 1.72)
		cube.mesh = CraftMesh.rounded(bm.size,.132); cube.material_override = tofu_m
		cube.position = Vector3(0.0, height * 0.5 - 0.24, 0.0)
		cube.rotation.y = randf_range(-0.35, 0.35)
		root.add_child(cube)
		# Porous sponge dimples on top of frozen tofu
		var pore_m := _mat(Color(0.76, 0.60, 0.38), 0.90)
		for _p in range(10):
			var pr := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.16; pm.bottom_radius = 0.12; pm.height = 0.05; pm.radial_segments = 8
			pr.mesh = pm; pr.material_override = pore_m
			pr.position = Vector3(randf_range(-rad * 0.55, rad * 0.55), height + 0.01, randf_range(-rad * 0.55, rad * 0.55))
			root.add_child(pr)
		var edge := MeshInstance3D.new()
		var ebm := BoxMesh.new()
		ebm.size = Vector3(rad * 1.78, 0.14, rad * 1.78)
		edge.mesh = CraftMesh.rounded(ebm.size,.063); edge.material_override = crust_m
		edge.position = Vector3(0.0, 0.06, 0.0); edge.rotation.y = cube.rotation.y
		root.add_child(edge)

	elif kind == "lotus" or kind == "lotus_gold":
		_carve_lotus(root,rad,height,kind=="lotus_gold")
	elif kind == "corn":
		# Plump sweet golden corn cob cross-section wheel!
		var cob_m := _mat(Color(.85,.689,.389), 0.78)
		var kern_m := _mat(Color(.94,.528,.057),.39)
		var core := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = rad * 0.76; cm.bottom_radius = rad * 0.78; cm.height = height + 0.45; cm.radial_segments = 20
		core.mesh = cm; core.material_override = cob_m
		core.position = Vector3(0.0, height * 0.5 - 0.22, 0.0)
		root.add_child(core)
		var ring_k := MeshInstance3D.new()
		var rkm := CylinderMesh.new()
		rkm.top_radius = rad; rkm.bottom_radius = rad; rkm.height = height + 0.36; rkm.radial_segments = 22
		ring_k.mesh = rkm; ring_k.material_override = kern_m
		ring_k.position = Vector3(0.0, height * 0.5 - 0.22, 0.0)
		root.add_child(ring_k)
		# Ring of plump golden kernels around circumference
		for ki in range(16):
			var a := float(ki) / 16.0 * TAU
			var kn := MeshInstance3D.new()
			var km := SphereMesh.new()
			km.radius = rad * .189; km.height = height * 1.14; km.radial_segments = 8; km.rings = 6
			kn.mesh = km; kn.material_override = kern_m
			kn.position = Vector3(cos(a) * rad * 0.86, height * 0.46, sin(a) * rad * 0.86)
			root.add_child(kn)

	else:
		# Translucent simmered White Radish (白萝卜) thick coin!
		var rad_m := VisualPolish.make_organic_mat(Color(0.96, 0.95, 0.89), 2.8, 0.34, 0.58)
		var skin_m := _mat(Color(0.86, 0.88, 0.78), 0.55)
		var coin := MeshInstance3D.new()
		var rcm := CylinderMesh.new()
		rcm.top_radius = rad; rcm.bottom_radius = rad * 1.02; rcm.height = height + 0.44; rcm.radial_segments = 24
		coin.mesh = rcm; coin.material_override = rad_m
		coin.position = Vector3(0.0, height * 0.5 - 0.22, 0.0)
		root.add_child(coin)
		var rind := MeshInstance3D.new()
		var rdm := TorusMesh.new()
		rdm.inner_radius = rad - 0.08; rdm.outer_radius = rad + 0.07; rdm.rings = 24; rdm.ring_segments = 8
		rind.mesh = rdm; rind.material_override = skin_m; rind.position = Vector3(0.0, height - 0.06, 0.0)
		root.add_child(rind)

	var entry := {
		"node": root,
		"pos": pos_xz,
		"rad": rad,
		"height": height,
		"kind": kind,
		"is_clear": is_clear,
		"bob_phase": randf_range(0.0, TAU),
		"vel": Vector2.ZERO,
		"sink_y": 0.0,
	}
	food_islands.append(entry)
	return entry


func _build_red_broth_world() -> void:
	# 1. Safe Floating Food Islands across Red Broth (cooling islands!)
	_add_food_island(Vector2(-10.5, 12.2), 2.55, 0.56, "tofu", false)       # Start Raft
	_add_food_island(Vector2(-5.2, 8.8), 2.15, 0.52, "lotus", false)        # South-Mid Lotus
	_add_food_island(Vector2(-14.6, 3.8), 2.20, 0.54, "tofu", false)        # West Tofu Island
	_add_food_island(Vector2(-8.4, 1.4), 1.95, 0.50, "lotus", false)        # Central-West Lotus
	_add_food_island(Vector2(-15.5, -5.2), 2.05, 0.55, "tofu", false)       # Pre-Reef Tofu
	_add_food_island(Vector2(-9.6, -6.8), 1.90, 0.50, "lotus", false)       # North-Central Lotus
	_add_food_island(Vector2(-12.2, -11.8), 2.40, 0.60, "lotus_gold", false)# Chili Reef Hat Pedestal!

	# 2. Movable/Slappable Mini Frozen Tofu Rafts (J / Left-Click pushes them!)
	for t_pos in [Vector2(-7.8, 5.2), Vector2(-11.4, -2.2), Vector2(-4.4, 2.8)]:
		var entry := _add_food_island(t_pos, 1.32, 0.46, "tofu", false)
		push_tofus.append(entry)

	# 3. Signature Collectible Keepsake: 「鹿茸菇帽」 resting atop the Chili Whirlpool Reef!
	hat_pickup_node = Node3D.new()
	hat_pickup_node.position = hat_pickup_pos + Vector3(0.0, 0.92, 0.0)
	add_child(hat_pickup_node)
	var hat_mesh := Chibi3D.build_deer_mushroom_hat_mesh()
	hat_mesh.scale = Vector3.ONE * 1.48
	hat_pickup_node.add_child(hat_mesh)

	var hat_light := OmniLight3D.new()
	hat_light.light_color = Color(0.85, 1.0, 0.86)
	hat_light.light_energy = 1.85
	hat_light.omni_range = 8.0
	hat_light.position = Vector3(0.0, 0.75, 0.0)
	hat_pickup_node.add_child(hat_light)

	# 4. Two Ornate Hotpot-Styled Switches: 「古风铜镂空火锅底料笼 + 十字花刀大香菇」!
	var copper_cage := _mat(Color(0.84, 0.58, 0.30), 0.24, 0.88)
	var copper_dark := _mat(Color(0.58, 0.34, 0.16), 0.32, 0.82)
	var shiitake_brown := VisualPolish.make_organic_mat(Color(0.42, 0.24, 0.13), 4.0, 0.56, 0.84)
	var valve_positions := [Vector2(0.8, 6.2), Vector2(-6.2, -4.8)]
	for vi in range(valve_positions.size()):
		var vp: Vector2 = valve_positions[vi]
		var vn := Node3D.new()
		vn.position = Vector3(vp.x, 0.0, vp.y)
		add_child(vn)

		# Antique brass spice-infuser basket rim & simmering broth core
		var core_mat := _mat(Color(0.95, 0.42, 0.14), 0.32, 0.0, Color(1.0, 0.46, 0.12), 0.95)
		var core := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.02; cm.bottom_radius = 0.94; cm.height = 0.64; cm.radial_segments = 18
		core.mesh = cm; core.material_override = core_mat; core.position = Vector3(0.0, 0.24, 0.0)
		vn.add_child(core)

		# Openwork copper cage rings + 8 arched vertical brass ribs + 2 miniature hotpot ear handles!
		for ry in [0.06, 0.46]:
			var hoop := MeshInstance3D.new()
			var hm := TorusMesh.new()
			hm.inner_radius = 1.06; hm.outer_radius = 1.24; hm.rings = 24; hm.ring_segments = 8
			hoop.mesh = hm; hoop.material_override = copper_cage; hoop.position = Vector3(0.0, ry, 0.0)
			vn.add_child(hoop)
		for ri in range(8):
			var a := float(ri) / 8.0 * TAU
			var rib := MeshInstance3D.new()
			var rm := CylinderMesh.new()
			rm.top_radius = 0.065; rm.bottom_radius = 0.065; rm.height = 0.52; rm.radial_segments = 8
			rib.mesh = rm; rib.material_override = copper_dark
			rib.position = Vector3(cos(a) * 1.15, 0.26, sin(a) * 1.15)
			vn.add_child(rib)
		for side in [-1.0, 1.0]:
			var ear := MeshInstance3D.new()
			var em := TorusMesh.new()
			em.inner_radius = 0.18; em.outer_radius = 0.27; em.rings = 14; em.ring_segments = 8
			ear.mesh = em; ear.material_override = copper_cage
			ear.position = Vector3(side * 1.34, 0.42, 0.0)
			ear.rotation_degrees = Vector3(90.0, 0.0, side * 14.0)
			vn.add_child(ear)

		# Topped with a plump carved Cross-Cut Shiitake Mushroom (十字花刀大香菇)!
		var lid_group := Node3D.new()
		lid_group.position = Vector3(0.0, 0.54, 0.0)
		vn.add_child(lid_group)

		var mush_cap := MeshInstance3D.new()
		var mcm := SphereMesh.new()
		mcm.radius = 1.08; mcm.height = 0.72; mcm.radial_segments = 20; mcm.rings = 10
		mush_cap.mesh = mcm; mush_cap.material_override = shiitake_brown
		mush_cap.position = Vector3(0.0, 0.14, 0.0)
		lid_group.add_child(mush_cap)

		# Classic 3D carved cream-ivory Cross-Star Cut (十字花刀) across the shiitake crown!
		var star_mat := _mat(Color(0.98, 0.90, 0.68), 0.36, 0.0, Color(1.0, 0.78, 0.34), 0.75)
		for rot_y in [0.0, 60.0, 120.0]:
			var cut := MeshInstance3D.new()
			var cbm := BoxMesh.new()
			cbm.size = Vector3(1.18, 0.12, 0.16)
			cut.mesh = cbm; cut.material_override = star_mat
			cut.position = Vector3(0.0, 0.46, 0.0)
			cut.rotation_degrees = Vector3(0.0, rot_y, 0.0)
			lid_group.add_child(cut)

		var ring_mat := _mat(Color(1.0, 0.68, 0.26, 0.72), 0.2, 0.0, Color(1.0, 0.62, 0.22), 1.1, 0.72)
		var vring := MeshInstance3D.new()
		var vrm := TorusMesh.new()
		vrm.inner_radius = 1.48; vrm.outer_radius = 1.62; vrm.rings = 24; vrm.ring_segments = 8
		vring.mesh = vrm; vring.material_override = ring_mat; vring.position = Vector3(0.0, 0.10, 0.0)
		vring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vn.add_child(vring)

		var vl := OmniLight3D.new()
		vl.light_color = Color(1.0, 0.66, 0.28)
		vl.light_energy = 1.15
		vl.omni_range = 6.0
		vl.position = Vector3(0.0, 1.3, 0.0)
		vn.add_child(vl)

		steam_valves.append({
			"node": vn, "cap": lid_group, "cap_mat": core_mat, "star_mat": star_mat,
			"ring_mat": ring_mat, "light": vl, "xz": vp, "lit": false, "warn_cd": 0.0,
		})

	# 5. Exquisite Organic Boiling Red-Broth Fountain (NO rings/circles underneath!)
	_build_red_broth_fountain()

	# 6. 3 Counter-Clockwise Spicy Whirlpools
	var vortex_specs := [
		Vector2(-13.8, -8.5),
		Vector2(-8.6, -11.4),
		Vector2(-9.6, 5.8),
	]
	for vp in vortex_specs:
		var vn := Node3D.new()
		vn.position = Vector3(vp.x, 0.05, vp.y)
		add_child(vn)
		var v_mat := _mat(Color(1.0, 0.44, 0.12, 0.72), 0.18, 0.0, Color(1.0, 0.34, 0.06), 1.35, 0.72)
		for ri in range(3):
			var arc := MeshInstance3D.new()
			var am := TorusMesh.new()
			am.inner_radius = 1.05 + float(ri) * 1.15
			am.outer_radius = 1.24 + float(ri) * 1.15
			am.rings = 24; am.ring_segments = 6
			arc.mesh = am; arc.material_override = v_mat
			arc.scale = Vector3(1.0, 0.35, 0.86)
			arc.rotation.y = float(ri) * 1.1
			vn.add_child(arc)
		vortices.append({"node": vn, "xz": vp, "rad": 4.5, "pull": 6.4, "spin": 5.8})

	# 7. 10 Lifelike Multi-Size Boiling Chili Bubble Vents (NO warning rings! Fizzing micro-bubbles -> Glossy swell -> Explosive burst!)
	_build_boiling_bubble_vents()

	# 8. 7 Patrolling Giant Red Chilies & Star Anise / Peppercorn Clusters (slappable!)
	var patrol_specs := [
		[Vector2(-7.5, 7.2), 2.6, 0.95, "chili"],
		[Vector2(-12.2, 5.2), 2.8, -1.05, "anise"],
		[Vector2(-5.4, -0.5), 2.3, 1.15, "chili"],
		[Vector2(-11.8, -4.6), 2.9, -1.10, "chili"],
		[Vector2(-14.6, -9.2), 2.2, 1.25, "pepper"],
		[Vector2(-8.8, -9.2), 2.4, -1.20, "chili"],
		[Vector2(-1.6, 5.0), 2.1, 1.10, "pepper"],
	]
	for ps in patrol_specs:
		var pn := _build_spicy_patrol_mesh(ps[3])
		var center_xz: Vector2 = ps[0]
		pn.position = Vector3(center_xz.x, 0.22, center_xz.y)
		add_child(pn)
		chili_patrols.append({
			"node": pn, "center": center_xz, "orbit_r": float(ps[1]),
			"ang": randf_range(0.0, TAU), "ang_spd": float(ps[2]),
			"pos": center_xz, "knock_vel": Vector2.ZERO, "stun_t": 0.0, "kind": ps[3],
		})

	# 9. Decorative floating Red Broth ingredients (wide vermicelli ribbons, tripe, garlic!)
	var noodle_m := _mat(Color(0.96, 0.91, 0.80, 0.78), 0.28, 0.0, Color.BLACK, 0.0, 0.78)
	var tripe_m := _mat(Color(0.28, 0.22, 0.19), 0.65)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7702
	for _i in range(12):
		var zx := rng.randf_range(-16.0, 14.0)
		var sx := divider_x(zx)
		var xx := rng.randf_range(-18.5, sx - 2.2)
		if Vector2(xx, zx).length() > POT_RADIUS - 2.5:
			continue
		var dec := MeshInstance3D.new()
		if _i % 2 == 0:
			var nm := BoxMesh.new()
			nm.size = Vector3(2.4, 0.07, 0.55)
			dec.mesh = nm; dec.material_override = noodle_m
		else:
			var tm := CylinderMesh.new()
			tm.top_radius = 0.95; tm.bottom_radius = 0.88; tm.height = 0.08; tm.radial_segments = 9
			dec.mesh = tm; dec.material_override = tripe_m
		dec.position = Vector3(xx, 0.05, zx)
		dec.rotation.y = rng.randf_range(0.0, TAU)
		add_child(dec)


func _make_glossy_bubble_mat(col: Color, emit_col: Color, emit_e: float, alpha: float = 0.86) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = 0.06
	m.metallic_specular = 0.78
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.05
	m.rim_enabled = true
	m.rim = 0.62
	m.rim_tint = 0.80
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m


func _build_red_broth_fountain() -> void:
	## Exquisite sculpted crimson-orange Boiling Red-Broth Fountain erupting directly out of the soup
	## (ZERO artificial circles or metal rings beneath!).
	geyser_node = Node3D.new()
	geyser_node.position = geyser_pos
	add_child(geyser_node)

	# 1. Dormant natural simmering spring bubbles (gentle hint before both spice baskets are lit!)
	var idle_mat := _make_glossy_bubble_mat(Color(0.95, 0.22, 0.05), Color(1.0, 0.36, 0.08), 0.55, 0.84)
	for i in range(7):
		var a := float(i) / 7.0 * TAU
		var r_off := 0.25 + float(i % 3) * 0.34
		var b_rad := lerpf(0.11, 0.24, float((i * 3) % 7) / 6.0)
		var sp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = b_rad; sm.height = b_rad * 1.85; sm.radial_segments = 12; sm.rings = 8
		sp.mesh = sm; sp.material_override = idle_mat
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.position = Vector3(cos(a) * r_off, 0.04, sin(a) * r_off)
		geyser_node.add_child(sp)
		geyser_idle_bubbles.append({
			"node": sp, "base": Vector2(cos(a) * r_off, sin(a) * r_off),
			"phase": float(i) / 7.0, "speed": 0.55 + float(i % 3) * 0.16,
		})

	# 2. Active Erupting Red-Broth Fountain Plume (unlocked once both spice baskets are activated!)
	geyser_plume = Node3D.new()
	geyser_plume.visible = false
	geyser_node.add_child(geyser_plume)

	# 2a. Sculpted Fluted Hourglass Red-Broth Column (vertex-colored deep ruby -> bright scarlet -> frothy orange-gold crest!)
	var jet_mat := StandardMaterial3D.new()
	jet_mat.vertex_color_use_as_albedo = true
	jet_mat.vertex_color_is_srgb = true
	jet_mat.roughness = 0.10
	jet_mat.metallic_specular = 0.72
	jet_mat.clearcoat_enabled = true
	jet_mat.clearcoat = 0.90
	jet_mat.clearcoat_roughness = 0.08
	jet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jet_mat.emission_enabled = true
	jet_mat.emission = Color(0.95, 0.24, 0.05)
	jet_mat.emission_energy_multiplier = 0.42
	jet_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v_steps := 18
	var r_segs := 28
	var rings: Array[Array] = []
	var r_cols: Array[Color] = []
	for vi in range(v_steps + 1):
		var u := float(vi) / float(v_steps)
		var yy := lerpf(-0.12, 5.15, u)
		# Graceful sculptural fountain silhouette: wide boiling base -> slender rushing waist -> blossoming frothy top!
		var base_flare := exp(-u * 5.8) * 0.88
		var top_blossom := exp(-pow((u - 0.86) / 0.17, 2.0)) * 0.62
		var cap_taper := smoothstep(1.0, 0.91, u)
		var rad := (0.62 + base_flare + top_blossom) * (0.28 + 0.72 * cap_taper)
		var col := Color(0.56, 0.05, 0.02, 0.92).lerp(Color(0.96, 0.18, 0.04, 0.86), smoothstep(0.0, 0.65, u))
		col = col.lerp(Color(1.0, 0.56, 0.18, 0.84), smoothstep(0.68, 1.0, u))
		r_cols.append(col)
		var row: Array[Vector3] = []
		for si in range(r_segs):
			var a := float(si) / float(r_segs) * TAU
			var flute := 1.0 + sin(a * 7.0 + u * 6.5) * (0.09 + 0.07 * u)
			row.append(Vector3(cos(a) * rad * flute, yy, sin(a) * rad * flute))
		rings.append(row)
	for vi in range(v_steps):
		for si in range(r_segs):
			var sn := (si + 1) % r_segs
			var a: Vector3 = rings[vi][si]; var b: Vector3 = rings[vi][sn]
			var c: Vector3 = rings[vi + 1][sn]; var d: Vector3 = rings[vi + 1][si]
			st.set_color(r_cols[vi]); st.add_vertex(a)
			st.set_color(r_cols[vi]); st.add_vertex(b)
			st.set_color(r_cols[vi + 1]); st.add_vertex(c)
			st.set_color(r_cols[vi]); st.add_vertex(a)
			st.set_color(r_cols[vi + 1]); st.add_vertex(c)
			st.set_color(r_cols[vi + 1]); st.add_vertex(d)
	st.index(); st.generate_normals()
	var col_mi := MeshInstance3D.new()
	col_mi.mesh = st.commit()
	col_mi.material_override = jet_mat
	col_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geyser_core_mesh = col_mi
	geyser_plume.add_child(col_mi)

	# 2b. Delicate Translucent Outer Mist Sheath + Foaming Broth Crown Rosette (ZERO tentacle tubes!)
	geyser_crown_mesh = Node3D.new()
	geyser_plume.add_child(geyser_crown_mesh)
	var veil_mat := _make_glossy_bubble_mat(Color(1.0, 0.34, 0.08), Color(1.0, 0.42, 0.12), 0.34, 0.34)
	veil_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st_v := SurfaceTool.new()
	st_v.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v_rings: Array[Array] = []
	for vi in range(21):
		var u := float(vi) / 20.0
		var yy := lerpf(0.08, 5.18, u)
		# Smooth rounded bell-tulip mist silhouette (zero sharp corners!)
		var waist := lerpf(1.18, 0.78, sin(u * PI * 0.68))
		var crest_swell := exp(-pow((u - 0.82) / 0.16, 2.0)) * 0.44
		var dome_close := sqrt(maxf(0.0, 1.0 - pow(maxf(0.0, (u - 0.84) / 0.16), 2.0)))
		var rr := (waist + crest_swell) * dome_close
		var row: Array[Vector3] = []
		for si in range(28):
			var a := float(si) / 28.0 * TAU
			var w := 1.0 + sin(a * 6.0 - u * 5.2) * 0.06
			row.append(Vector3(cos(a) * rr * w, yy, sin(a) * rr * w))
		v_rings.append(row)
	for vi in range(20):
		for si in range(28):
			var sn := (si + 1) % 28
			var a: Vector3 = v_rings[vi][si]; var b: Vector3 = v_rings[vi][sn]
			var c: Vector3 = v_rings[vi + 1][sn]; var d: Vector3 = v_rings[vi + 1][si]
			st_v.add_vertex(a); st_v.add_vertex(b); st_v.add_vertex(c)
			st_v.add_vertex(a); st_v.add_vertex(c); st_v.add_vertex(d)
	st_v.index(); st_v.generate_normals()
	var veil_mi := MeshInstance3D.new()
	veil_mi.mesh = st_v.commit()
	veil_mi.material_override = veil_mat
	veil_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geyser_crown_mesh.add_child(veil_mi)

	# Plump frothy red-amber crest foam rosette blossoming at the fountain apex (y = 4.65..5.35m)
	var crest_r := _make_glossy_bubble_mat(Color(0.96, 0.22, 0.05), Color(1.0, 0.36, 0.08), 0.38, 0.88)
	var crest_o := _make_glossy_bubble_mat(Color(1.0, 0.56, 0.18), Color(1.0, 0.50, 0.16), 0.44, 0.86)
	for ci in range(12):
		var a := float(ci) / 12.0 * TAU
		var r_c := 0.38 + float(ci % 3) * 0.28
		var c_rad := lerpf(0.22, 0.44, float((ci * 5) % 11) / 10.0)
		var cb := MeshInstance3D.new()
		var csm := SphereMesh.new()
		csm.radius = c_rad; csm.height = c_rad * 1.45; csm.radial_segments = 12; csm.rings = 8
		cb.mesh = csm; cb.material_override = crest_r if ci % 2 == 0 else crest_o
		cb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cb.position = Vector3(cos(a) * r_c, 4.72 + float(ci % 3) * 0.20, sin(a) * r_c)
		geyser_crown_mesh.add_child(cb)

	# 2c. Organic churning boiling-broth foam puffs right where the red fountain surges out of the soup!
	var foam_mat_r := _make_glossy_bubble_mat(Color(0.94, 0.18, 0.04), Color(1.0, 0.32, 0.08), 0.34, 0.88)
	var foam_mat_o := _make_glossy_bubble_mat(Color(1.0, 0.54, 0.16), Color(1.0, 0.48, 0.14), 0.40, 0.85)
	for fi in range(14):
		var a := float(fi) / 14.0 * TAU + 0.2
		var r_f := 0.62 + float(fi % 3) * 0.38
		var f_rad := lerpf(0.18, 0.44, float((fi * 5) % 11) / 10.0)
		var fm := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = f_rad; sm.height = f_rad * 1.45; sm.radial_segments = 12; sm.rings = 8
		fm.mesh = sm; fm.material_override = foam_mat_r if fi % 2 == 0 else foam_mat_o
		fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fm.position = Vector3(cos(a) * r_f, f_rad * 0.30, sin(a) * r_f)
		geyser_plume.add_child(fm)
		geyser_base_foams.append({"node": fm, "phase": float(fi) * 0.62, "base_y": f_rad * 0.30})

	# 2d. 44 Sparkling Ballistic Red-Broth & Golden Chili-Oil Spray Droplets fanning in 360° fountain arcs!
	var drop_mat_r := _make_glossy_bubble_mat(Color(0.92, 0.12, 0.03), Color(1.0, 0.26, 0.06), 0.38, 0.94)
	var drop_mat_s := _make_glossy_bubble_mat(Color(0.98, 0.28, 0.06), Color(1.0, 0.38, 0.08), 0.42, 0.90)
	var drop_mat_g := _make_glossy_bubble_mat(Color(1.0, 0.62, 0.18), Color(1.0, 0.54, 0.16), 0.46, 0.88)
	for di in range(44):
		var d := MeshInstance3D.new()
		var d_r := lerpf(0.065, 0.19, float((di * 7) % 17) / 16.0)
		var sm := SphereMesh.new()
		sm.radius = d_r; sm.height = d_r * 2.15; sm.radial_segments = 8; sm.rings = 6
		d.mesh = sm
		d.material_override = drop_mat_r if di % 3 == 0 else (drop_mat_s if di % 3 == 1 else drop_mat_g)
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geyser_plume.add_child(d)
		geyser_drops.append({
			"node": d,
			"ang": float(di) / 44.0 * TAU + randf_range(-0.14, 0.14),
			"phase": float(di) / 44.0,
			"speed": randf_range(0.75, 1.12),
			"reach": randf_range(1.25, 2.75),
			"apex": randf_range(4.9, 6.4),
		})

	var g_light := OmniLight3D.new()
	g_light.light_color = Color(1.0, 0.32, 0.10)
	g_light.light_energy = 1.85
	g_light.omni_range = 9.0
	g_light.position = Vector3(0.0, 2.8, 0.0)
	geyser_plume.add_child(g_light)


func _build_burst_crown_mesh() -> ArrayMesh:
	## Smooth flared open splashing-liquid collar when a boiling bubble ruptures (fluid wave lip, zero jagged paper teeth!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 32
	var v_steps := 4
	var rings: Array[Array] = []
	for vi in range(v_steps + 1):
		var u := float(vi) / float(v_steps)
		var row: Array[Vector3] = []
		for i in range(segs):
			var a := float(i) / float(segs) * TAU
			var wave := sin(a * 6.0) * 0.12 + cos(a * 9.0 + 1.2) * 0.06
			var rr := lerpf(0.78, 1.28 + wave * 0.35, pow(u, 0.78))
			var hh := sin(u * PI * 0.75) * (0.44 + wave * 0.55)
			row.append(Vector3(cos(a) * rr, hh, sin(a) * rr))
		rings.append(row)
	for vi in range(v_steps):
		for i in range(segs):
			var in_n := (i + 1) % segs
			var a: Vector3 = rings[vi][i]; var b: Vector3 = rings[vi][in_n]
			var c: Vector3 = rings[vi + 1][in_n]; var d: Vector3 = rings[vi + 1][i]
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)
	st.index(); st.generate_normals()
	return st.commit()


func _build_boiling_bubble_vents() -> void:
	## 10 Natural Multi-Size Boiling Chili Bubble Vents:
	## - NO fake warning circles! Precursor is a fizzing cluster of 10 varied micro-bubbles.
	## - Hero glossy translucent bubble dome + 3 smaller clinging satellite bubbles (varied sizes!).
	## - Authentic burst-open crown + flying chili-oil droplets & steam when popping!
	var bub_specs := [
		[Vector2(-7.8, 10.8), 0.78], [Vector2(-2.2, 8.2), 1.18], [Vector2(-12.2, 7.6), 0.90],
		[Vector2(-11.8, 1.8), 1.30], [Vector2(-5.2, 3.2), 0.72], [Vector2(-2.0, 3.4), 1.04],
		[Vector2(-13.2, -1.8), 1.24], [Vector2(-7.4, -2.6), 0.84], [Vector2(-11.2, -8.8), 1.16],
		[Vector2(-7.2, -9.8), 0.94],
	]
	var crown_mesh := _build_burst_crown_mesh()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7799

	for bi in range(bub_specs.size()):
		var bp: Vector2 = bub_specs[bi][0]
		var sz: float = float(bub_specs[bi][1])
		var bn := Node3D.new()
		bn.position = Vector3(bp.x, 0.04, bp.y)
		add_child(bn)

		# 1. Precursor fizzing cluster of 10 varied-size glossy micro-bubbles (replaces ugly warning torus!)
		var fizz_group := Node3D.new()
		fizz_group.visible = false
		bn.add_child(fizz_group)
		var fizz_mat := _make_glossy_bubble_mat(Color(1.0, 0.34, 0.07), Color(1.0, 0.44, 0.12), 0.65, 0.84)
		var fizz_list: Array[Dictionary] = []
		for fi in range(10):
			var fa := float(fi) / 10.0 * TAU + rng.randf_range(-0.25, 0.25)
			var fr := rng.randf_range(0.18, 1.38) * sz
			var b_rad := rng.randf_range(0.08, 0.23) * sz
			var fb := MeshInstance3D.new()
			var fm := SphereMesh.new()
			fm.radius = b_rad; fm.height = b_rad * 1.75; fm.radial_segments = 10; fm.rings = 7
			fb.mesh = fm; fb.material_override = fizz_mat
			fb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			fizz_group.add_child(fb)
			fizz_list.append({
				"node": fb, "base": Vector2(cos(fa) * fr, sin(fa) * fr),
				"phase": rng.randf_range(0.0, 1.0), "spd": rng.randf_range(1.6, 2.8),
			})

		# 2. Glossy Hero Bubble Dome + 3 varied smaller clinging side-bubbles!
		var dome_group := Node3D.new()
		dome_group.visible = false
		bn.add_child(dome_group)
		var dome_mat := _make_glossy_bubble_mat(Color(0.90, 0.14, 0.03), Color(1.0, 0.28, 0.06), 0.36, 0.80)
		var hero := MeshInstance3D.new()
		var hsm := SphereMesh.new()
		hsm.radius = 1.02 * sz; hsm.height = 1.55 * sz; hsm.radial_segments = 20; hsm.rings = 14
		hero.mesh = hsm; hero.material_override = dome_mat
		hero.position = Vector3(0.0, 0.22 * sz, 0.0)
		hero.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dome_group.add_child(hero)

		var sat_specs := [
			[Vector3(0.76 * sz, 0.14 * sz, 0.38 * sz), 0.42 * sz],
			[Vector3(-0.72 * sz, 0.12 * sz, 0.44 * sz), 0.31 * sz],
			[Vector3(0.12 * sz, 0.10 * sz, -0.82 * sz), 0.24 * sz],
		]
		for ss in sat_specs:
			var sat := MeshInstance3D.new()
			var ssm := SphereMesh.new()
			var sr: float = float(ss[1])
			ssm.radius = sr; ssm.height = sr * 1.65; ssm.radial_segments = 14; ssm.rings = 9
			sat.mesh = ssm; sat.material_override = dome_mat
			sat.position = ss[0]
			sat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dome_group.add_child(sat)

		# 3. Smooth Flared Burst-Open Membrane Collar (expands & dissolves cleanly on rupture!)
		var crown_mat := _make_glossy_bubble_mat(Color(0.96, 0.22, 0.05), Color(1.0, 0.34, 0.08), 0.42, 0.68)
		crown_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var crown := MeshInstance3D.new()
		crown.mesh = crown_mesh
		crown.material_override = crown_mat
		crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crown.visible = false
		bn.add_child(crown)

		boiling_bubbles.append({
			"node": bn,
			"fizz_group": fizz_group, "fizz_list": fizz_list,
			"dome_group": dome_group, "dome_mat": dome_mat,
			"crown": crown, "crown_mat": crown_mat,
			"xz": bp, "size_scale": sz, "rad": 1.80 * sz,
			"state": "cool",
			"timer": 0.9 + float(bi % 5) * 0.85,
			"hit_this_burst": false,
		})


func _spawn_bubble_burst_fx(pos_xz: Vector2, sz: float) -> void:
	## Explosive authentic boiling-bubble rupture: varied glossy red-amber broth droplets + wispy hotpot steam!
	var drop_mat_r := _make_glossy_bubble_mat(Color(0.98, 0.22, 0.05), Color(1.0, 0.36, 0.08), 0.58, 0.94)
	var drop_mat_o := _make_glossy_bubble_mat(Color(1.0, 0.58, 0.18), Color(1.0, 0.50, 0.14), 0.55, 0.88)
	var count := clampi(int(roundf(14.0 * sz)), 10, 20)
	for i in range(count):
		var d := MeshInstance3D.new()
		var d_r := randf_range(0.07, 0.22) * sz
		var sm := SphereMesh.new()
		sm.radius = d_r; sm.height = d_r * 1.9; sm.radial_segments = 8; sm.rings = 6
		d.mesh = sm; d.material_override = drop_mat_r if i % 3 != 0 else drop_mat_o
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := float(i) / float(count) * TAU + randf_range(-0.22, 0.22)
		var ring_r := randf_range(0.35, 0.92) * sz
		d.position = Vector3(pos_xz.x + cos(a) * ring_r, 0.36 * sz, pos_xz.y + sin(a) * ring_r)
		add_child(d)
		var out_spd := randf_range(2.6, 5.8) * sz
		splash_drops.append({
			"node": d,
			"vel": Vector3(cos(a) * out_spd, randf_range(3.8, 7.2) * sqrt(sz), sin(a) * out_spd),
			"t": 0.0,
		})
	# Subtle puff of warm steam rising from the ruptured bubble crater!
	for _s in range(2):
		var sp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.42 * sz; sm.height = 0.62 * sz; sm.radial_segments = 10; sm.rings = 6
		sp.mesh = sm
		var smat := _mat(Color(1.0, 0.88, 0.76, 0.32), 1.0, 0.0, Color.BLACK, 0.0, 0.32)
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sp.material_override = smat
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.position = Vector3(pos_xz.x + randf_range(-0.3, 0.3), 0.42, pos_xz.y + randf_range(-0.3, 0.3))
		add_child(sp)
		splash_drops.append({
			"node": sp, "vel": Vector3(randf_range(-0.55, 0.55), 2.5, randf_range(-0.55, 0.55)),
			"t": 0.0, "is_steam": true, "mat": smat,
		})


func _build_spicy_patrol_mesh(kind: String) -> Node3D:
	var root := Node3D.new()
	if kind == "chili":
		# Single continuous smooth curved glossy Sichuan red chili mesh (NO segmented spheres!)
		var chili_mat := StandardMaterial3D.new()
		chili_mat.vertex_color_use_as_albedo = true
		chili_mat.vertex_color_is_srgb = true
		chili_mat.roughness = 0.16
		chili_mat.metallic_specular = 0.52
		chili_mat.clearcoat_enabled = true
		chili_mat.clearcoat = 0.85
		chili_mat.clearcoat_roughness = 0.12
		chili_mat.emission_enabled = true
		chili_mat.emission = Color(0.68, 0.08, 0.02)
		chili_mat.emission_energy_multiplier = 0.24

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var slices := 22
		var sides := 16
		var spine_pts: Array[Vector3] = []
		var spine_rads: Array[float] = []
		var spine_cols: Array[Color] = []
		for i in range(slices + 1):
			var u := float(i) / float(slices)
			# Graceful crescent-curved chili axis from plump shoulder (u=0) to curled pointed tip (u=1)
			var px := sin(u * 2.25) * 0.44 - 0.16 * u + 0.10 * pow(u, 3.0)
			var py := 0.20 + sin(u * PI) * 0.24 - pow(u, 2.2) * 0.14
			var pz := lerpf(-0.92, 1.08, u)
			spine_pts.append(Vector3(px, py, pz))
			# Organic whole chili profile: rounded shoulder dome -> plump belly -> smooth pointed tip
			var r: float
			if u < 0.12:
				r = 0.35 * sin((u / 0.12) * PI * 0.5)
			else:
				var ut := (u - 0.12) / 0.88
				r = 0.35 * pow(maxf(0.0, 1.0 - ut), 0.78) * (1.0 + 0.08 * sin(ut * PI))
			spine_rads.append(maxf(0.008, r))
			var col := Color(0.74, 0.06, 0.03).lerp(Color(0.98, 0.14, 0.05), clampf(u * 1.15, 0.0, 1.0))
			spine_cols.append(col)

		var tangs: Array[Vector3] = []
		for i in range(spine_pts.size()):
			if i == 0:
				tangs.append((spine_pts[1] - spine_pts[0]).normalized())
			elif i == spine_pts.size() - 1:
				tangs.append((spine_pts[i] - spine_pts[i - 1]).normalized())
			else:
				tangs.append((spine_pts[i + 1] - spine_pts[i - 1]).normalized())

		var prev_u := tangs[0].cross(Vector3.UP).normalized()
		if prev_u.length() < 0.01:
			prev_u = Vector3.RIGHT
		var prev_v := prev_u.cross(tangs[0]).normalized()
		var rings: Array[Array] = []
		for i in range(spine_pts.size()):
			var tg := tangs[i]
			var bu := (prev_u - tg * prev_u.dot(tg))
			if bu.length() < 0.001:
				bu = prev_v.cross(tg)
			bu = bu.normalized()
			var bv := tg.cross(bu).normalized()
			prev_u = bu
			prev_v = bv
			var rr := spine_rads[i]
			var ring: Array[Vector3] = []
			for s in range(sides):
				var a := float(s) / float(sides) * TAU
				# Subtle 3-lobed organic chili flesh contour
				var lobe := 1.0 + 0.045 * cos(a * 3.0) * sin(float(i) / float(slices) * PI)
				ring.append(spine_pts[i] + (bu * cos(a) + bv * sin(a)) * rr * lobe)
			rings.append(ring)

		for i in range(rings.size() - 1):
			var r0: Array = rings[i]
			var r1: Array = rings[i + 1]
			var c0 := spine_cols[i]
			var c1 := spine_cols[i + 1]
			for s in range(sides):
				var sn := (s + 1) % sides
				st.set_color(c0); st.add_vertex(r0[s]); st.set_color(c1); st.add_vertex(r1[s]); st.set_color(c1); st.add_vertex(r1[sn])
				st.set_color(c0); st.add_vertex(r0[s]); st.set_color(c1); st.add_vertex(r1[sn]); st.set_color(c0); st.add_vertex(r0[sn])
		# Cap both ends cleanly
		for s in range(sides):
			var sn := (s + 1) % sides
			st.set_color(spine_cols[0]); st.add_vertex(spine_pts[0]); st.add_vertex(rings[0][sn]); st.add_vertex(rings[0][s])
			var last_i := rings.size() - 1
			st.set_color(spine_cols[last_i]); st.add_vertex(spine_pts[last_i]); st.add_vertex(rings[last_i][s]); st.add_vertex(rings[last_i][sn])

		st.index(); st.generate_normals()
		var chili_mi := MeshInstance3D.new()
		chili_mi.mesh = st.commit()
		chili_mi.material_override = chili_mat
		root.add_child(chili_mi)

		# Smooth green calyx cap + curved green pedicel stem flush against the chili shoulder!
		var stem_m := _mat(Color(0.24, 0.56, 0.16), 0.52)
		var calyx := MeshInstance3D.new()
		var cym := CylinderMesh.new()
		cym.top_radius = 0.14; cym.bottom_radius = 0.30; cym.height = 0.24; cym.radial_segments = 10
		calyx.mesh = cym; calyx.material_override = stem_m
		calyx.position = spine_pts[1] - tangs[1] * 0.12
		calyx.rotation_degrees = Vector3(-84.0, 22.0, 0.0)
		root.add_child(calyx)

		var st_s := SurfaceTool.new()
		st_s.begin(Mesh.PRIMITIVE_TRIANGLES)
		var s_pts: Array[Vector3] = [
			spine_pts[0] + Vector3(-0.02, 0.01, 0.04),
			spine_pts[0] + Vector3(-0.10, 0.08, -0.18),
			spine_pts[0] + Vector3(-0.22, 0.20, -0.34),
			spine_pts[0] + Vector3(-0.32, 0.36, -0.42),
		]
		var s_rads: Array[float] = [0.11, 0.075, 0.056, 0.045]
		var s_rings: Array[Array] = []
		for si in range(s_pts.size()):
			var stg := (s_pts[mini(si + 1, s_pts.size() - 1)] - s_pts[maxi(si - 1, 0)]).normalized()
			var su := stg.cross(Vector3.RIGHT).normalized()
			if su.length() < 0.01:
				su = stg.cross(Vector3.UP).normalized()
			var sv := stg.cross(su).normalized()
			var sr: Array[Vector3] = []
			for k in range(8):
				var ka := float(k) / 8.0 * TAU
				sr.append(s_pts[si] + (su * cos(ka) + sv * sin(ka)) * s_rads[si])
			s_rings.append(sr)
		for si in range(s_rings.size() - 1):
			for k in range(8):
				var kn := (k + 1) % 8
				st_s.add_vertex(s_rings[si][k]); st_s.add_vertex(s_rings[si + 1][k]); st_s.add_vertex(s_rings[si + 1][kn])
				st_s.add_vertex(s_rings[si][k]); st_s.add_vertex(s_rings[si + 1][kn]); st_s.add_vertex(s_rings[si][kn])
		st_s.index(); st_s.generate_normals()
		var stem_mi := MeshInstance3D.new()
		stem_mi.mesh = st_s.commit(); stem_mi.material_override = stem_m
		root.add_child(stem_mi)
	elif kind == "anise":
		# 8-pointed aromatic brown Star Anise (八角)
		var an_m := _mat(Color(0.42, 0.20, 0.08), 0.58, 0.0, Color(0.55, 0.24, 0.06), 0.22)
		for i in range(8):
			var a := float(i) / 8.0 * TAU
			var pod := MeshInstance3D.new()
			var pm := SphereMesh.new()
			pm.radius = 0.28; pm.height = 0.32; pm.radial_segments = 8; pm.rings = 6
			pod.mesh = pm; pod.material_override = an_m
			pod.scale = Vector3(0.65, 0.65, 1.85)
			pod.position = Vector3(sin(a) * 0.55, 0.16, cos(a) * 0.55)
			pod.rotation.y = a
			root.add_child(pod)
	else:
		# Numbing Sichuan Peppercorn Cluster (花椒团)
		var pp_m := _mat(Color(0.38, 0.44, 0.14), 0.48, 0.0, Color(0.65, 0.72, 0.16), 0.28)
		var seed_m := _mat(Color(0.08, 0.06, 0.06), 0.25)
		for off in [
			Vector3(0, 0.24, 0), Vector3(-0.34, 0.18, 0.22), Vector3(0.36, 0.20, 0.18),
			Vector3(-0.22, 0.18, -0.34), Vector3(0.28, 0.18, -0.28),
		]:
			var b := MeshInstance3D.new()
			var bm := SphereMesh.new()
			bm.radius = 0.30; bm.height = 0.58; bm.radial_segments = 10; bm.rings = 6
			b.mesh = bm; b.material_override = pp_m; b.position = off
			root.add_child(b)
			var sd := MeshInstance3D.new()
			var sdm := SphereMesh.new()
			sdm.radius = 0.12; sdm.height = 0.24
			sd.mesh = sdm; sd.material_override = seed_m; sd.position = off + Vector3(0, 0.22, 0.10)
			root.add_child(sd)
	return root


func _build_clear_broth_world() -> void:
	# 1. Floating Food Islands in Creamy Clear Broth
	_add_food_island(Vector2(6.6, 4.4), 2.10, 0.56, "corn", true)       # Welcome Corn Island
	_add_food_island(Vector2(11.8, 7.6), 2.15, 0.54, "radish", true)    # South-East Radish
	_add_food_island(Vector2(9.2, -1.0), 2.00, 0.56, "corn", true)      # Mid-Clear Corn
	_add_food_island(Vector2(6.0, -8.2), 2.10, 0.54, "radish", true)    # Pre-Current Radish Launch

	# 2. TA's Grand Reunion Island (Giant Lotus Root + Golden Corn Platter!)
	_add_food_island(Vector2(partner_pos.x, partner_pos.z), 3.45, partner_pos.y, "lotus_gold", true)
	# Warm celebratory side corn wheel tucked beside TA's island
	var deco_corn := _add_food_island(Vector2(partner_pos.x + 2.4, partner_pos.z - 2.0), 1.45, 0.62, "corn", true)
	deco_corn["is_clear"] = true

	# 3. 5 Bouncing Giant Q-Elastic Meatballs & Fishballs!
	var ball_specs := [
		[Vector2(7.6, 1.4), Vector2(12.2, 2.8), 1.12, true, 0.0],
		[Vector2(14.8, 2.2), Vector2(15.2, -2.0), 1.08, false, 1.2],
		[Vector2(10.4, -3.6), Vector2(6.8, -4.4), 1.12, true, 2.4],
		[Vector2(14.0, 5.2), Vector2(9.2, 6.2), 1.05, false, 3.6],
		[Vector2(4.4, -12.0), Vector2(9.8, -11.8), 1.10, true, 4.8],
	]
	for bs in ball_specs:
		var is_beef: bool = bs[3]
		var bn := Node3D.new()
		var p_a: Vector2 = bs[0]
		bn.position = Vector3(p_a.x, 0.6, p_a.y)
		add_child(bn)
		var b_col := Color(0.58, 0.36, 0.24) if is_beef else Color(0.97, 0.94, 0.86)
		var b_mat := _mat(b_col,.56)
		var sph := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = float(bs[2]); sm.height = float(bs[2]) * 2.0; sm.radial_segments = 18; sm.rings = 12
		sph.mesh = sm; sph.material_override = b_mat
		bn.add_child(sph)
		var garnish := CraftMesh.new()
		for j in range(59):
			var a := j*2.39996
			var y := 1.-(j+.5)/29.5
			var v := Vector3(cos(a)*sqrt(1.-y*y),y,sin(a)*sqrt(1.-y*y))
			var tint: Color = [Color("64823d"),Color("e0b480"),b_col.darkened(.22),b_col.lightened(.14)][j%4]
			garnish.lobe(v*sm.radius*.991,Vector3(.036,.03,.044)*sm.radius,tint,6,3)
		CraftMesh.put(sph,garnish.mesh())
		bouncing_balls.append({
			"node": bn, "mesh": sph, "a": p_a, "b": bs[1], "rad": float(bs[2]),
			"phase": float(bs[4]), "pos": p_a, "y": 0.6,
		})

	# 4. 3 Oscillating Giant Scallion Logs & Radish Barriers
	var bar_specs := [
		[Vector2(6.6, -1.8), Vector2(4.4, -5.6), 2.1, "scallion", 0.0],
		[Vector2(12.6, 0.6), Vector2(16.8, -0.4), 2.2, "scallion", 2.1],
		[Vector2(8.0, 8.6), Vector2(12.4, 11.0), 2.0, "scallion", 4.0],
	]
	var sc_green := VisualPolish.make_organic_mat(Color(0.24, 0.66, 0.26), 3.5, 0.42, 0.68)
	var sc_white := _mat(Color(0.95, 0.96, 0.88), 0.45)
	for br in bar_specs:
		var bn := Node3D.new()
		var pa: Vector2 = br[0]
		var pb: Vector2 = br[1]
		bn.position = Vector3(pa.x, 0.42, pa.y)
		add_child(bn)
		var log_m := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.62; lm.bottom_radius = 0.68; lm.height = float(br[2]) * 2.0; lm.radial_segments = 16
		log_m.mesh = lm; log_m.material_override = sc_green
		log_m.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		bn.add_child(log_m)
		var tip := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.64; tm.bottom_radius = 0.68; tm.height = 0.85; tm.radial_segments = 16
		tip.mesh = tm; tip.material_override = sc_white
		tip.position = Vector3(-float(br[2]) * 0.72, 0.0, 0.0)
		tip.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		bn.add_child(tip)
		var yaw := atan2(pb.x - pa.x, pb.y - pa.y) + PI * 0.5
		bn.rotation.y = yaw
		clear_barriers.append({
			"node": bn, "a": pa, "b": pb, "half_len": float(br[2]), "rad": 0.76,
			"phase": float(br[4]), "pos": pa, "nudge": Vector2.ZERO,
		})

	# 5. Clear Broth Current Channel visual chevrons (x in [8.2..12.4], z in [-11.0..-2.2], flowing +Z!)
	var chev_m := _mat(Color(0.44, 0.84, 0.76, 0.86), 0.18, 0.0, Color(0.36, 0.82, 0.74), 0.95, 0.86)
	for ci in range(8):
		var cn := Node3D.new()
		var cx := 9.2 + float(ci % 2) * 2.2
		var cz := lerpf(-11.0, -2.4, float(ci) / 7.0)
		cn.position = Vector3(cx, 0.08, cz)
		add_child(cn)
		for side in [-1.0, 1.0]:
			var bar := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.95, 0.06, 0.18)
			bar.mesh = bm; bar.material_override = chev_m
			bar.position = Vector3(side * 0.34, 0.0, 0.0)
			bar.rotation.y = side * 0.62
			cn.add_child(bar)
		current_chevrons.append({"node": cn, "x": cx, "z": cz})

	# 6. Decorative Clear Broth Red Dates (红枣), Goji Berries (枸杞), & Shiitake Caps
	var date_m := _mat(Color(0.62, 0.12, 0.10), 0.30)
	var goji_m := _mat(Color(0.94, 0.22, 0.08), 0.28, 0.0, Color(0.90, 0.20, 0.06), 0.22)
	var shii_m := _mat(Color(0.42, 0.28, 0.18), 0.68)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7703
	for i in range(18):
		var zz := rng.randf_range(-16.0, 15.0)
		var sx := divider_x(zz)
		var xx := rng.randf_range(sx + 2.2, 18.8)
		if Vector2(xx, zz).length() > POT_RADIUS - 2.4:
			continue
		if Vector2(xx, zz).distance_to(Vector2(partner_pos.x, partner_pos.z)) < 4.5:
			continue
		var d := MeshInstance3D.new()
		if i % 3 == 0:
			var sm := SphereMesh.new()
			sm.radius = 0.42; sm.height = 1.05; sm.radial_segments = 10; sm.rings = 6
			d.mesh = sm; d.material_override = date_m; d.rotation_degrees = Vector3(82, rng.randf_range(0, 360), 0)
		elif i % 3 == 1:
			var gm := SphereMesh.new()
			gm.radius = 0.18; gm.height = 0.46; gm.radial_segments = 8; gm.rings = 5
			d.mesh = gm; d.material_override = goji_m; d.rotation_degrees = Vector3(84, rng.randf_range(0, 360), 0)
		else:
			var shm := SphereMesh.new()
			shm.radius = 0.72; shm.height = 0.46; shm.radial_segments = 12; shm.rings = 6
			d.mesh = shm; d.material_override = shii_m
		d.position = Vector3(xx, 0.09, zz)
		add_child(d)


## ============================================================================
## Giant Sky Ladle (漏勺) & Giant Wooden Chopsticks (长筷子) Hazard
## ============================================================================
func _build_ladle_and_chopsticks() -> void:
	ladle_root = Node3D.new()
	ladle_root.position = Vector3(0.0, 26.0, 0.0)
	ladle_root.visible = false
	add_child(ladle_root)

	# 1. Giant gleaming perforated Stainless Metal Ladle (漏勺)
	ladle_metal_mesh = Node3D.new()
	ladle_root.add_child(ladle_metal_mesh)
	var steel := _mat(Color(0.84, 0.87, 0.90), 0.18, 0.94)
	var dark_hole := _mat(Color(0.10, 0.08, 0.08), 0.75)

	# Concave perforated ladle bowl (sleeker 2.20m radius so it weaves cleanly between islands!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 10
	var segs := 24
	var bowl_r := 2.20
	var bowl_d := 1.12
	var pts: Array[Array] = []
	for ri in range(rings + 1):
		var u := float(ri) / float(rings)
		var phi := u * PI * 0.5
		var rr := sin(phi) * bowl_r
		var yy := (1.0 - cos(phi)) * bowl_d
		var row: Array[Vector3] = []
		for si in range(segs):
			var a := float(si) / float(segs) * TAU
			row.append(Vector3(cos(a) * rr, yy, sin(a) * rr))
		pts.append(row)
	for ri in range(rings):
		for si in range(segs):
			var sn := (si + 1) % segs
			var a: Vector3 = pts[ri][si]; var b: Vector3 = pts[ri][sn]
			var c: Vector3 = pts[ri + 1][sn]; var d: Vector3 = pts[ri + 1][si]
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
			st.add_vertex(a); st.add_vertex(d); st.add_vertex(c)
	st.index(); st.generate_normals()
	var bowl_mi := MeshInstance3D.new()
	bowl_mi.mesh = st.commit(); bowl_mi.material_override = steel
	ladle_metal_mesh.add_child(bowl_mi)

	var bowl_rim := MeshInstance3D.new()
	var brm := TorusMesh.new()
	brm.inner_radius = bowl_r - 0.11; brm.outer_radius = bowl_r + 0.12; brm.rings = 28; brm.ring_segments = 10
	bowl_rim.mesh = brm; bowl_rim.material_override = steel; bowl_rim.position = Vector3(0.0, bowl_d, 0.0)
	ladle_metal_mesh.add_child(bowl_rim)

	# Skimmer drain holes patterned across the bowl interior
	for hi in range(12):
		var a := float(hi) / 12.0 * TAU
		var hr := 0.85 if hi < 5 else 1.48
		var hy := (1.0 - cos(asin(clampf(hr / bowl_r, 0.0, 0.95)))) * bowl_d + 0.04
		var hole := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.19; hm.bottom_radius = 0.19; hm.height = 0.09; hm.radial_segments = 10
		hole.mesh = hm; hole.material_override = dark_hole
		hole.position = Vector3(cos(a) * hr, hy, sin(a) * hr)
		ladle_metal_mesh.add_child(hole)

	# Seamless welded steel handle pivot anchored EXACTLY on the back rim (0, bowl_d, -bowl_r)!
	# Negative X rotation tilts the rising handle backward (-Z) so bottom stays 100% bolted to the rim!
	var handle_piv := Node3D.new()
	handle_piv.position = Vector3(0.0, bowl_d, -bowl_r)
	handle_piv.rotation_degrees = Vector3(-11.0, 0.0, 0.0)
	ladle_metal_mesh.add_child(handle_piv)

	# Forged neck bracket / rivet sleeve welding the handle solidly onto the ladle rim!
	var weld := MeshInstance3D.new()
	var wbm := BoxMesh.new()
	wbm.size = Vector3(0.54, 0.62, 0.42)
	weld.mesh = wbm; weld.material_override = steel
	weld.position = Vector3(0.0, 0.16, 0.06)
	handle_piv.add_child(weld)

	var handle := MeshInstance3D.new()
	var hdm := CylinderMesh.new()
	hdm.top_radius = 0.30; hdm.bottom_radius = 0.21; hdm.height = 17.5; hdm.radial_segments = 14
	handle.mesh = hdm; handle.material_override = steel
	handle.position = Vector3(0.0, 8.70, 0.0)
	handle_piv.add_child(handle)

	# 2. Giant Pair of Hotpot Bamboo Chopsticks (exact tip bottom = y 0.0 for ZERO clipping!)
	ladle_chopsticks_mesh = Node3D.new()
	ladle_chopsticks_mesh.visible = false
	ladle_root.add_child(ladle_chopsticks_mesh)
	var bamboo := _mat(Color(0.76, 0.54, 0.28), 0.48)
	var chop_tip := _mat(Color(0.56, 0.36, 0.18), 0.52)
	for side_idx in range(2):
		var s := -1.0 if side_idx == 0 else 1.0
		var piv := Node3D.new()
		piv.position = Vector3(s * 0.72, 16.8, 0.0)
		ladle_chopsticks_mesh.add_child(piv)
		var stick := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.48; sm.bottom_radius = 0.22; sm.height = 15.2; sm.radial_segments = 12
		stick.mesh = sm; stick.material_override = bamboo
		stick.position = Vector3(0.0, -7.6, 0.0)
		piv.add_child(stick)
		var tip := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.22; tm.bottom_radius = 0.17; tm.height = 1.6; tm.radial_segments = 10
		tip.mesh = tm; tip.material_override = chop_tip
		tip.position = Vector3(0.0, -16.0, 0.0)
		piv.add_child(tip)
		if side_idx == 0:
			ladle_chop_l = piv
		else:
			ladle_chop_r = piv

	# 3. Broth/Island Surface Warning Shadow (Circle for Ladle / Dual Parallel Bars for Chopsticks)
	ladle_shadow_ring = MeshInstance3D.new()
	var srm := CylinderMesh.new()
	srm.top_radius = 2.30; srm.bottom_radius = 2.30; srm.height = 0.05; srm.radial_segments = 28
	ladle_shadow_ring.mesh = srm
	ladle_shadow_ring.material_override = _mat(Color(0.08, 0.02, 0.02, 0.62), 0.9, 0.0, Color(1.0, 0.18, 0.08), 0.85, 0.62)
	ladle_shadow_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ladle_shadow_ring.visible = false
	add_child(ladle_shadow_ring)

	ladle_shadow_bars = Node3D.new()
	ladle_shadow_bars.visible = false
	add_child(ladle_shadow_bars)
	var bar_m := _mat(Color(0.08, 0.02, 0.02, 0.66), 0.9, 0.0, Color(1.0, 0.24, 0.10), 0.85, 0.66)
	for sx in [-0.95, 0.95]:
		var sb := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(0.62, 0.05, 4.2)
		sb.mesh = sbm; sb.material_override = bar_m; sb.position = Vector3(sx, 0.0, 0.0)
		sb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ladle_shadow_bars.add_child(sb)


## ============================================================================
## Player & Partner Setup
## ============================================================================
func _build_player_and_partner() -> void:
	player_root = Node3D.new()
	player_root.position = p_pos
	add_child(player_root)

	player_model = Chibi3D.create(role)
	# Keep Level 7's Deer Mushroom Hat quest earned in Red Broth while preserving all other worn keepsakes!
	player_model.set_keepsake_equipped("deer_mushroom_hat", false)
	player_model.scale = Vector3.ONE * 0.94
	player_root.add_child(player_model)

	var pl := OmniLight3D.new()
	pl.light_color = Color(1.0, 0.92, 0.72)
	pl.light_energy = .41
	pl.omni_range = 7.5
	pl.position = Vector3(0.0, 1.8, 0.2)
	player_root.add_child(pl)

	# Partner (TA) waiting eagerly on the Grand Clear Broth Lotus-Corn Island!
	partner_root = Node3D.new()
	partner_root.position = partner_pos
	add_child(partner_root)

	partner_model = Chibi3D.create(partner_role)
	partner_model.scale = Vector3.ONE * 0.96
	partner_model.rotation.y = -PI * 0.55
	partner_model.set_waving(1)
	partner_root.add_child(partner_model)

	var ta_light := OmniLight3D.new()
	ta_light.light_color = Color(1.0, 0.80, 0.86)
	ta_light.light_energy = 2.2
	ta_light.omni_range = 10.5
	ta_light.position = Vector3(0.0, 2.2, 0.0)
	partner_root.add_child(ta_light)


## ============================================================================
## Anti-Slop Floating HUD & Circular Taiji Yuanyang MiniMap
## ============================================================================
func _build_hud() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)

	var hud := GameUI.build_level_hud(ui_layer, Color(1.0, 0.62, 0.28), _open_settings)
	hud_label = hud["hud_label"]
	hint_label = hud["hint_label"]
	toast_panel = hud["toast_panel"]
	toast_label = hud["toast_label"]
	hint_label.text = "WASD 游泳  ·  Shift 岛上疾跑  ·  Space 跳跃  ·  J/左键 拍水推浪  ·  E/H 金波指路  ·  ESC 设置"

	var root_ui: Control = hud["root"]
	# Style the top-right Settings button in matching Chinese Copper-Lacquer Hotpot aesthetic!
	for ch in root_ui.get_children():
		if ch is Button:
			var sb_btn: Button = ch
			sb_btn.text = "火锅设置 [ESC]"
			sb_btn.custom_minimum_size = Vector2(138, 38)
			var hp_norm := GameUI.make_chamfer_stylebox(
				Color(0.24, 0.06, 0.04, 0.94), Color(0.92, 0.64, 0.30, 0.96),
				Color(1.0, 0.78, 0.38, 0.32), 9, 4, Color(1.0, 0.82, 0.42, 0.98), 14, 7
			)
			var hp_hov := GameUI.make_chamfer_stylebox(
				Color(0.36, 0.10, 0.05, 0.98), Color(1.0, 0.84, 0.46, 1.0),
				Color(1.0, 0.84, 0.46, 0.48), 9, 5, Color(1.0, 0.92, 0.58, 1.0), 14, 7
			)
			var hp_prs := GameUI.make_chamfer_stylebox(
				Color(0.16, 0.04, 0.03, 0.98), Color(0.84, 0.54, 0.24, 0.96),
				Color(0.84, 0.54, 0.24, 0.28), 9, 4, Color(0.92, 0.66, 0.32, 0.95), 14, 7
			)
			sb_btn.add_theme_stylebox_override("normal", hp_norm)
			sb_btn.add_theme_stylebox_override("hover", hp_hov)
			sb_btn.add_theme_stylebox_override("pressed", hp_prs)
			sb_btn.add_theme_color_override("font_color", Color(1.0, 0.94, 0.80))
			break

	# Top-Left Floating Spiciness Bar & Deer Mushroom Hat Badge (NO rounded cards!)
	var meter_box := Control.new()
	meter_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	meter_box.offset_left = 26
	meter_box.offset_top = 80
	meter_box.offset_right = 360
	meter_box.offset_bottom = 148
	meter_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(meter_box)

	spicy_bar_lbl = Label.new()
	spicy_bar_lbl.text = "红汤麻辣度  0%"
	spicy_bar_lbl.position = Vector2(0, 0)
	GameUI.style_floating_label(spicy_bar_lbl, 13, Color(1.0, 0.78, 0.56), 4)
	meter_box.add_child(spicy_bar_lbl)

	var sp_bg := ColorRect.new()
	sp_bg.position = Vector2(0, 22)
	sp_bg.size = Vector2(236, 8)
	sp_bg.color = Color(0.08, 0.04, 0.04, 0.78)
	sp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter_box.add_child(sp_bg)

	spicy_bar_fill = ColorRect.new()
	spicy_bar_fill.position = Vector2(1, 23)
	spicy_bar_fill.size = Vector2(0, 6)
	spicy_bar_fill.color = Color(1.0, 0.34, 0.14, 0.96)
	spicy_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meter_box.add_child(spicy_bar_fill)

	hat_badge_lbl = Label.new()
	hat_badge_lbl.text = "鹿茸菇帽：未寻获"
	hat_badge_lbl.position = Vector2(0, 38)
	GameUI.style_floating_label(hat_badge_lbl, 13, Color(0.92, 0.84, 0.68), 4)
	meter_box.add_child(hat_badge_lbl)

	# Top-Right Circular Taiji Yuanyang MiniMap directly under the Settings button!
	minimap = YuanyangMiniMap.new()
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	minimap.offset_right = -18
	minimap.offset_top = 64
	root_ui.add_child(minimap)

	_refresh_hud()


func _open_settings() -> void:
	if phase == "done":
		return
	var sui := SettingsUI.open(self, true)
	sui.restart_requested.connect(func(): restart_level.emit())
	sui.back_to_menu_requested.connect(func(): back_to_select.emit())


func _show_toast(msg: String, dur: float = 2.8) -> void:
	if toast_label == null:
		return
	toast_label.text = msg
	toast_timer = dur
	GameUI.animate_toast_in(toast_panel)


func _refresh_hud() -> void:
	if hud_label == null:
		return
	var goal_txt := ""
	if not has_mushroom_hat:
		goal_txt = "目标：穿越红汤寻找「鹿茸菇帽」"
	elif not geyser_unlocked:
		goal_txt = "目标：开启隔板边底料香菇笼 (%d/2)" % valves_lit
	elif not p_in_clear:
		goal_txt = "目标：游入「沸腾大喷泉」飞跃 S 形隔板！"
	else:
		goal_txt = "目标：穿越清汤障碍登上莲藕岛找 TA！"
	hud_label.text = "第 7 关：沸腾鸳鸯锅   ◆ %s   ◆ %.1fs" % [goal_txt, elapsed_time]

	if p_in_clear:
		spicy_bar_lbl.text = "清汤区 · 奶白菌菇高汤（清爽降温）"
		spicy_bar_lbl.add_theme_color_override("font_color", Color(0.76, 0.98, 0.88))
		spicy_bar_fill.size.x = 234.0
		spicy_bar_fill.color = Color(0.56, 0.94, 0.84, 0.92)
	else:
		var sp_pct := roundi(spicy_heat)
		var cool_tag := "（食材岛降温中）" if p_on_island else ""
		spicy_bar_lbl.text = "红汤麻辣度  %d%%%s" % [sp_pct, cool_tag]
		var sp_col := Color(1.0, 0.24, 0.14) if sp_pct >= 72 else Color(1.0, 0.68, 0.30)
		spicy_bar_lbl.add_theme_color_override("font_color", sp_col)
		spicy_bar_fill.size.x = 234.0 * clampf(spicy_heat / 100.0, 0.0, 1.0)
		spicy_bar_fill.color = Color(1.0, 0.16, 0.10, 0.98) if sp_pct >= 72 else Color(1.0, 0.44, 0.16, 0.96)

	if has_mushroom_hat:
		if hat_shield_ready:
			hat_badge_lbl.text = "鹿茸菇帽：已佩戴  ◆ 菌菇护盾就绪（耐辣减半）"
			hat_badge_lbl.add_theme_color_override("font_color", Color(0.64, 0.98, 0.84))
		else:
			hat_badge_lbl.text = "鹿茸菇帽：已佩戴  ◆ 护盾充能 %.1fs" % maxf(0.0, hat_shield_cd)
			hat_badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.56))
	else:
		hat_badge_lbl.text = "鹿茸菇帽：未寻获（藏在西北辣椒漩涡礁）"
		hat_badge_lbl.add_theme_color_override("font_color", Color(0.96, 0.78, 0.56))

	if minimap:
		minimap.player_xz = Vector2(p_pos.x, p_pos.z)
		minimap.player_yaw = p_yaw
		minimap.hat_collected = has_mushroom_hat
		minimap.geyser_ready = geyser_unlocked
		minimap.valves.clear()
		for v in steam_valves:
			minimap.valves.append({"xz": v["xz"], "lit": v["lit"]})
		minimap.ladle_warn_active = (ladle_state == "warn")
		minimap.ladle_warn_xz = Vector2(ladle_target.x, ladle_target.z)
		minimap.ladle_warn_prog = 1.0 - clampf(ladle_timer / maxf(ladle_warn_dur, 0.01), 0.0, 1.0)
		minimap.queue_redraw()


## ============================================================================
## Input Handling
## ============================================================================
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_open_settings()
			get_viewport().set_input_as_handled()
			return
		if phase == "intro" and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER):
			_finish_intro()
			get_viewport().set_input_as_handled()
			return

	if phase != "play":
		return
	if event.is_action_pressed("jump"):
		jump_buffer = 0.15
	elif event.is_action_pressed("attack"):
		_try_water_slap()
	elif event.is_action_pressed("telepathy"):
		_trigger_telepathy()


func _finish_intro() -> void:
	phase = "play"
	_show_toast("红汤越泡越辣，可跳上冻豆腐/藕片歇脚降温！快去西北角找「鹿茸菇帽」吧~", 3.4)


## ============================================================================
## Active Player Skills: Water Slap Wave & Telepathy Golden Ripple
## ============================================================================
func _try_water_slap() -> void:
	if attack_cd > 0.0 or numb_timer > 0.0:
		return
	attack_cd = 0.38
	player_model.trigger_attack()
	p_anim_scale = Vector3(1.14, 0.88, 1.14)
	SoundFX.play("water_slap", -6.5)

	var fwd := Vector2(sin(p_yaw), cos(p_yaw)).normalized()
	var origin_xz := Vector2(p_pos.x, p_pos.z)

	# Visual expanding crescent splash wave
	var wave := MeshInstance3D.new()
	var wm := TorusMesh.new()
	wm.inner_radius = 0.85; wm.outer_radius = 1.18; wm.rings = 18; wm.ring_segments = 6
	wave.mesh = wm
	var w_col := Color(0.98, 0.96, 0.86, 0.85) if p_in_clear else Color(1.0, 0.62, 0.24, 0.88)
	var wmat := _mat(w_col, 0.15, 0.0, w_col, 1.5, 0.85)
	wave.material_override = wmat
	wave.position = Vector3(p_pos.x + fwd.x * 1.1, 0.16, p_pos.z + fwd.y * 1.1)
	add_child(wave)
	slap_waves.append({"node": wave, "mat": wmat, "dir": fwd, "t": 0.0})

	var hit_any := false
	# 1. Slap away patrolling chilies, star anise & peppercorns!
	for cp in chili_patrols:
		var d: Vector2 = cp["pos"] - origin_xz
		if d.length() < 4.2 and (d.length() < 1.2 or d.normalized().dot(fwd) > 0.15):
			var push_dir := d.normalized() if d.length() > 0.1 else fwd
			cp["knock_vel"] = push_dir * 12.5
			cp["stun_t"] = 2.6
			hit_any = true

	# 2. Push movable mini tofu rafts forward!
	for tf in push_tofus:
		var d: Vector2 = tf["pos"] - origin_xz
		if d.length() < 4.0 and d.length() > 0.4 and d.normalized().dot(fwd) > 0.15:
			tf["vel"] = (tf["vel"] as Vector2) + fwd * 6.5
			hit_any = true

	# 3. Nudge Clear Broth scallion barriers aside!
	for br in clear_barriers:
		var d: Vector2 = br["pos"] - origin_xz
		if d.length() < 4.4:
			br["nudge"] = (br["nudge"] as Vector2) + fwd * 2.4
			hit_any = true

	# 4. Pop fizzing precursor chili bubbles harmlessly before they swell & burst!
	for bb in boiling_bubbles:
		if bb["state"] == "warn":
			var d: Vector2 = bb["xz"] - origin_xz
			if d.length() < 4.0:
				bb["state"] = "cool"
				bb["timer"] = 4.2
				(bb["fizz_group"] as Node3D).visible = false
				hit_any = true

	if hit_any:
		GameJuice.add_trauma(0.14)
		_spawn_splash(Vector3(p_pos.x + fwd.x * 1.8, 0.2, p_pos.z + fwd.y * 1.8), 10, p_in_clear)


func _trigger_telepathy() -> void:
	if telepathy_cd > 0.0:
		return
	telepathy_cd = 1.8
	telepathy_t = 0.0
	telepathy_origin = Vector2(p_pos.x, p_pos.z)
	SoundFX.play("keepsake", -10.0, 1.18)

	# Choose current objective waypoint for guiding golden motes
	var target_w := partner_pos
	var hint_msg := "金波正指向清汤深处的 TA~"
	if not has_mushroom_hat:
		target_w = hat_pickup_pos + Vector3(0, 1.0, 0)
		hint_msg = "金波正指向西北「辣椒漩涡礁」上的鹿茸菇帽~"
	elif not geyser_unlocked:
		for v in steam_valves:
			if not v["lit"]:
				target_w = Vector3(v["xz"].x, 0.9, v["xz"].y)
				break
		hint_msg = "金波正指向隔板边尚未点亮的蒸汽阀！"
	elif not p_in_clear:
		target_w = geyser_pos + Vector3(0, 1.6, 0)
		hint_msg = "金波正指向沸腾大喷泉，快冲进去飞跃 S 形隔板！"

	for i in range(3):
		var m := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.24; sm.height = 0.44
		m.mesh = sm
		m.material_override = _mat(Color(1.0, 0.92, 0.46), 0.1, 0.0, Color(1.0, 0.88, 0.38), 2.8)
		m.position = p_pos + Vector3(0.0, 1.2, 0.0)
		add_child(m)
		telepathy_motes.append({
			"node": m, "start": p_pos + Vector3(0.0, 1.2, 0.0),
			"target": target_w, "t": -float(i) * 0.14, "dur": 1.25,
		})
	_show_toast(hint_msg, 2.2)


## ============================================================================
## Main Loop
## ============================================================================
func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var real_dt := minf(delta / maxf(Engine.time_scale, 0.001), 0.05)
	var t := Time.get_ticks_msec() * 0.001

	if toast_timer > 0.0:
		toast_timer -= real_dt
		if toast_timer <= 0.0 and toast_panel:
			toast_timer = 0.0
			GameUI.animate_toast_out(toast_panel)

	_update_visual_fx(dt, t)

	if phase == "intro":
		intro_timer += dt
		partner_model.update_anim(false, false, dt)
		player_model.update_anim(false, false, dt)
		var u := clampf(intro_timer / 2.6, 0.0, 1.0)
		var ease_u := u * u * (3.0 - 2.0 * u)
		var cam_from := partner_pos + Vector3(2.8, 8.6, 10.2)
		var cam_to := p_pos + Vector3(0.0, 12.2, 13.8)
		var look_from := partner_pos + Vector3(0.0, 0.8, 0.0)
		var look_to := p_pos + Vector3(0.0, 0.8, 0.0)
		camera.look_at_from_position(cam_from.lerp(cam_to, ease_u), look_from.lerp(look_to, ease_u), Vector3.UP)
		if intro_timer >= 2.75:
			_finish_intro()
		return

	if phase == "done":
		partner_model.update_anim(false, false, dt)
		player_model.update_anim(false, false, dt)
		return

	if phase == "finale":
		finale_timer += dt
		partner_model.update_anim(false, false, dt)
		player_model.update_anim(false, false, dt)
		_update_reunion_hearts(dt, t)
		var cam_dest := partner_pos + Vector3(0.0, 4.4, 7.6)
		var look_dest := (p_pos + partner_pos) * 0.5 + Vector3(0.0, 1.1, 0.0)
		camera.position = camera.position.lerp(cam_dest, minf(1.0, dt * 4.5))
		camera.look_at(look_dest, Vector3.UP)
		if finale_timer >= 2.3 and not cleared:
			cleared = true
			phase = "done"
			SoundFX.stop_hotpot_ambient()
			SoundFX.play("victory", -5.0)
			var quote := ""
			if ladle_caught_count == 0 and spicy_overheat_count == 0:
				quote = "戴着鹿茸菇帽从沸腾红汤飞跃隔板来救我，连漏勺都没捞到你，太帅啦！"
			elif ladle_caught_count >= 2:
				quote = "哈哈你差点被巨型漏勺当成手打丸子捞走啦！还好鹿茸菇帽超可爱，快让我抱抱~"
			else:
				quote = "这顶鹿茸菇帽戴在你头上也太俏皮了！从麻辣红汤游到清汤来找我，辛苦啦~"
			level_cleared.emit({
				"level": 7,
				"role": role,
				"time": elapsed_time,
				"keepsake": has_mushroom_hat,
				"ladle_catches": ladle_caught_count,
				"spicy_bursts": spicy_overheat_count,
				"mood_quote": quote,
			})
		return

	elapsed_time += dt
	partner_model.update_anim(false, false, dt)

	# Decay timers
	if jump_buffer > 0.0:
		jump_buffer = maxf(0.0, jump_buffer - real_dt)
	if attack_cd > 0.0:
		attack_cd = maxf(0.0, attack_cd - real_dt)
	if telepathy_cd > 0.0:
		telepathy_cd = maxf(0.0, telepathy_cd - real_dt)
	if swim_sfx_cd > 0.0:
		swim_sfx_cd = maxf(0.0, swim_sfx_cd - dt)
	if wake_cd > 0.0:
		wake_cd = maxf(0.0, wake_cd - dt)
	if numb_timer > 0.0:
		numb_timer = maxf(0.0, numb_timer - dt)
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - dt)
	if has_mushroom_hat and not hat_shield_ready:
		hat_shield_cd -= dt
		if hat_shield_cd <= 0.0:
			hat_shield_ready = true
			player_model.set_mushroom_shield_visible(true)

	# Update dynamic world obstacles
	_update_food_islands(dt, t)
	_update_boiling_bubbles(dt, t)
	_update_chili_patrols(dt, t)
	_update_clear_hazards(dt, t)
	_update_ladle_hazard(dt, t)

	# Update player state machine
	if phase == "geyser_flight":
		_step_geyser_flight(dt)
	elif phase == "ladle_caught":
		_step_ladle_caught(dt)
	else:
		_step_player_swimming(dt, t)

	# Spring scale juice on player model
	var s_acc := (Vector3.ONE - p_anim_scale) * 140.0 - p_scale_vel * 16.0
	p_scale_vel += s_acc * real_dt
	p_anim_scale += p_scale_vel * real_dt
	player_model.scale = Vector3(
		0.94 * clampf(p_anim_scale.x, 0.72, 1.32),
		0.94 * clampf(p_anim_scale.y, 0.72, 1.32),
		0.94 * clampf(p_anim_scale.z, 0.72, 1.32)
	)

	# Dynamic Camera Follow with slight velocity look-ahead, smooth height lift & flight FOV breathing
	var look_ahead := Vector3(p_vel.x, 0.0, p_vel.z) * 0.24
	var extra_h := maxf(0.0, p_pos.y - 1.0) * 0.62
	var target_fov := 43.0 + clampf(p_pos.y * 1.45, 0.0, 10.5)
	camera.fov = lerpf(camera.fov, target_fov, minf(1.0, dt * 6.0))
	var cam_target_pos := p_pos + Vector3(0.0, 12.2 + extra_h, 13.8 + extra_h * 0.45) + look_ahead
	camera.position = camera.position.lerp(cam_target_pos, minf(1.0, dt * 6.5))
	camera.look_at(p_pos + Vector3(0.0, 0.9, 0.0) + look_ahead * 0.5, Vector3.UP)
	GameJuice.apply_camera_shake(camera, 0.24, 0.20)

	# Update hotpot simmer ambient intensity (intense rolling boil in Red Broth vs gentle simmer in Clear Broth!)
	SoundFX.set_hotpot_intensity(0.18 if p_in_clear else 0.92)
	_refresh_hud()


## ============================================================================
## Player Swimming, Island-Hopping, Spiciness & Interactions
## ============================================================================
func _step_player_swimming(dt: float, t: float) -> void:
	var in_x := Input.get_axis("move_left", "move_right")
	var in_z := Input.get_axis("move_up", "move_down")
	var move_dir := Vector2(in_x, in_z)
	if move_dir.length() > 1.0:
		move_dir = move_dir.normalized()

	var numb_mult := 0.30 if numb_timer > 0.0 else 1.0
	var p_xz := Vector2(p_pos.x, p_pos.z)

	# Check if standing atop any floating food island (accounting for dynamic buoyant ladle dip!)
	var support_h := 0.0
	var support_island: Dictionary = {}
	for isl in food_islands:
		var ix: Vector2 = isl["pos"]
		var ir: float = float(isl["rad"])
		var ih: float = float(isl["height"]) + float(isl.get("sink_y", 0.0))
		if ih > 0.14 and p_xz.distance_to(ix) <= ir + 0.14 and p_pos.y >= ih - 0.34 and p_vel.y <= 0.8:
			if ih > support_h:
				support_h = ih
				support_island = isl

	var was_on_island := p_on_island
	p_on_island = not support_island.is_empty() and p_pos.y <= support_h + 0.14
	if not was_on_island and p_on_island and p_vel.y < -2.2:
		p_anim_scale = Vector3(1.18, 0.82, 1.18)
		support_island["sink_y"] = minf(float(support_island.get("sink_y", 0.0)), -0.10)
		_spawn_splash(p_pos, 4, p_in_clear)
		SoundFX.play("swim_stroke", -10.5, 1.18)
	var in_broth := (not p_on_island) and p_pos.y <= 0.14

	# Horizontal movement: crisp island footing, buoyant broth swim, AND controllable mid-air jump steering!
	if p_on_island:
		if move_dir.length() > 0.05:
			var tgt_v := move_dir * (LAND_MAX_SPD * numb_mult) * (PlayerController.RUN_FACTOR if PlayerController.sprint_held() else 1.0)
			p_vel.x = move_toward(p_vel.x, tgt_v.x, LAND_ACCEL * dt)
			p_vel.z = move_toward(p_vel.z, tgt_v.y, LAND_ACCEL * dt)
		else:
			p_vel.x = move_toward(p_vel.x, 0.0, LAND_DECEL * dt)
			p_vel.z = move_toward(p_vel.z, 0.0, LAND_DECEL * dt)
	elif in_broth:
		# Authentic viscous broth momentum & inertia drift
		if move_dir.length() > 0.05:
			p_vel.x += move_dir.x * SWIM_ACCEL * numb_mult * dt
			p_vel.z += move_dir.y * SWIM_ACCEL * numb_mult * dt
		p_vel.x -= p_vel.x * SWIM_DRAG * dt
		p_vel.z -= p_vel.z * SWIM_DRAG * dt
		var h_spd := Vector2(p_vel.x, p_vel.z).length()
		if h_spd > SWIM_MAX_SPD:
			var sc := lerpf(h_spd, SWIM_MAX_SPD, minf(1.0, dt * 6.5)) / h_spd
			p_vel.x *= sc
			p_vel.z *= sc
	else:
		# Responsive mid-air jump control so player lands accurately on any food island!
		if move_dir.length() > 0.05:
			var air_tgt := move_dir * (6.2 * numb_mult)
			p_vel.x = move_toward(p_vel.x, air_tgt.x, 26.0 * dt)
			p_vel.z = move_toward(p_vel.z, air_tgt.y, 26.0 * dt)
		else:
			p_vel.x = move_toward(p_vel.x, 0.0, 14.0 * dt)
			p_vel.z = move_toward(p_vel.z, 0.0, 14.0 * dt)

	# Whirlpools pull (Red Broth vortices!)
	if in_broth and not p_in_clear:
		for vt in vortices:
			var v_xz: Vector2 = vt["xz"]
			var to_c := v_xz - p_xz
			var dist := to_c.length()
			var r_v: float = float(vt["rad"])
			if dist < r_v and dist > 0.15:
				var falloff := pow(1.0 - dist / r_v, 1.15)
				var rad_in := to_c / dist
				var tang := Vector2(-rad_in.y, rad_in.x)  # counter-clockwise swirl
				p_vel.x += (rad_in.x * float(vt["pull"]) + tang.x * float(vt["spin"])) * falloff * dt
				p_vel.z += (rad_in.y * float(vt["pull"]) + tang.y * float(vt["spin"])) * falloff * dt

	# Clear Broth Southward Current Channel (回流带, x in [8.0..12.6], z in [-11.5..-2.0])
	if in_broth and p_in_clear:
		if p_pos.x >= 8.0 and p_pos.x <= 12.6 and p_pos.z >= -11.5 and p_pos.z <= -2.0:
			p_vel.z += 15.5 * dt

	# Crisp Upright Hop / Jump (Space): NO stamina bar, NO forced long belly-flop lunge!
	# Hop straight up when idle, or clean ~2.6m controllable arc when steering!
	if jump_buffer > 0.0 and (p_on_island or in_broth):
		jump_buffer = 0.0
		if move_dir.length() > 0.08:
			var hop_spd := 6.35 if in_broth else 6.05
			p_vel.x = move_dir.x * hop_spd
			p_vel.z = move_dir.y * hop_spd
		else:
			p_vel.x *= 0.45
			p_vel.z *= 0.45
		p_vel.y = 8.15 if in_broth else 8.45
		p_on_island = false
		p_anim_scale = Vector3(0.86, 1.20, 0.86)
		player_model.trigger_swim_dash()
		SoundFX.play("jump", -7.0)
		if in_broth:
			_spawn_splash(p_pos, 7, p_in_clear)

	# Asymmetric snappy jump gravity + variable short-hop cut when releasing Space early!
	if p_on_island:
		p_pos.y = support_h
		p_vel.y = 0.0
	elif p_pos.y > 0.02 or p_vel.y > 0.0:
		var grav := 21.5 if p_vel.y > 0.0 else 34.5
		if p_vel.y > 0.0 and not Input.is_action_pressed("jump"):
			grav *= 1.65
		p_vel.y -= grav * dt
		p_pos.y += p_vel.y * dt
		if p_pos.y <= 0.0:
			var impact := absf(p_vel.y)
			p_pos.y = 0.0
			p_vel.y = 0.0
			if impact > 3.2:
				p_anim_scale = Vector3(1.18, 0.82, 1.18)
				SoundFX.play("swim_stroke", -7.5)
				_spawn_splash(p_pos, 7, p_in_clear)
	else:
		p_pos.y = 0.0
		p_vel.y = 0.0

	# Integrate horizontal motion
	p_pos.x += p_vel.x * dt
	p_pos.z += p_vel.z * dt

	# Resolve circular outer pot wall collision
	var r_now := Vector2(p_pos.x, p_pos.z).length()
	var max_r := POT_RADIUS - 0.88
	if r_now > max_r:
		var rn := Vector2(p_pos.x, p_pos.z) / r_now
		p_pos.x = rn.x * max_r
		p_pos.z = rn.y * max_r
		var vn := p_vel.x * rn.x + p_vel.z * rn.y
		if vn > 0.0:
			p_vel.x -= rn.x * vn
			p_vel.z -= rn.y * vn

	# Resolve S-Shaped Taiji Copper Divider collision (when below WALL_TOP_Y!)
	if p_pos.y < WALL_TOP_Y:
		var sw := _closest_s_wall_point(Vector2(p_pos.x, p_pos.z))
		var min_d := WALL_HALF_THICK + PLAYER_R
		if float(sw["dist"]) < min_d:
			var wp: Vector2 = sw["point"]
			var wn: Vector2 = sw["normal"]
			p_pos.x = wp.x + wn.x * min_d
			p_pos.z = wp.y + wn.y * min_d
			var vn := p_vel.x * wn.x + p_vel.z * wn.y
			if vn < 0.0:
				p_vel.x -= wn.x * vn
				p_vel.z -= wn.y * vn

	# Track Red vs Clear Broth side
	p_in_clear = p_pos.x > divider_x(p_pos.z)

	# Spiciness Mechanic (Red Broth heats up -> Food islands cool down -> Clear Broth resets to 0!)
	if p_in_clear:
		spicy_heat = 0.0
		player_model.set_spicy_level(0.0)
	else:
		if p_on_island:
			var cool_r := 38.0 if has_mushroom_hat else 26.0
			spicy_heat = maxf(0.0, spicy_heat - cool_r * dt)
		else:
			var heat_r := 3.6 if has_mushroom_hat else 7.6
			spicy_heat = minf(100.0, spicy_heat + heat_r * dt)
		player_model.set_spicy_level(spicy_heat / 100.0)
		if spicy_heat >= 100.0:
			_trigger_spicy_overheat()

	# Character facing & swimming / walking animation
	var h_vel := Vector2(p_vel.x, p_vel.z)
	if move_dir.length() > 0.08:
		var target_yaw := atan2(move_dir.x, move_dir.y)
		p_yaw = lerp_angle(p_yaw, target_yaw, minf(1.0, dt * 11.0))
	elif h_vel.length() > 0.6:
		p_yaw = lerp_angle(p_yaw, atan2(h_vel.x, h_vel.y), minf(1.0, dt * 7.0))

	player_root.position = p_pos
	if numb_timer > 0.0:
		player_root.position.x += sin(t * 48.0) * 0.08
	player_root.rotation.y = p_yaw

	var is_air := (not p_on_island) and p_pos.y > 0.16
	player_model.set_swimming(not p_on_island, clampf(h_vel.length() / SWIM_MAX_SPD, 0.0, 1.3))
	player_model.update_anim(p_on_island and h_vel.length() > 0.45, is_air, dt * (1.38 if p_on_island and h_vel.length() > LAND_MAX_SPD else 1.0))

	# Broth wake rings & swimming stroke SFX
	if in_broth and h_vel.length() > 1.2:
		if wake_cd <= 0.0:
			wake_cd = 0.24
			_spawn_wake_ring(Vector2(p_pos.x, p_pos.z), p_in_clear)
		if swim_sfx_cd <= 0.0:
			swim_sfx_cd = 0.36
			SoundFX.play("swim_stroke", -12.5)

	# --- Check Objectives & Pickups ---
	p_xz = Vector2(p_pos.x, p_pos.z)

	# 1. Pick up 「鹿茸菇帽」!
	if not has_mushroom_hat and hat_pickup_node != null:
		if p_xz.distance_to(Vector2(hat_pickup_pos.x, hat_pickup_pos.z)) < 1.95:
			has_mushroom_hat = true
			hat_shield_ready = true
			hat_pickup_node.queue_free()
			hat_pickup_node = null
			player_model.equip_deer_mushroom_hat()
			player_model.set_mushroom_shield_visible(true)
			spicy_heat = maxf(0.0, spicy_heat - 45.0)
			SoundFX.play("mushroom_hat", -5.5)
			GameJuice.add_trauma(0.22)
			GameUI.pulse_hud(hud_label)
			_show_toast("戴上专属信物「鹿茸菇帽」啦！耐辣减半且获菌菇护盾！快去开启隔板边 2 座底料香菇笼~", 4.0)

	# 2. Activate 2 Hotpot Brass Spice-Basket Switches beside the S-divider
	for v in steam_valves:
		if v["warn_cd"] > 0.0:
			v["warn_cd"] = maxf(0.0, float(v["warn_cd"]) - dt)
		if v["lit"]:
			continue
		if p_xz.distance_to(v["xz"]) < 1.85:
			if not has_mushroom_hat:
				if float(v["warn_cd"]) <= 0.0:
					v["warn_cd"] = 3.2
					SoundFX.play("sizzle", -10.0)
					_show_toast("底料香菇笼滚烫得踩不住！先去红汤西北「辣椒漩涡礁」戴上「鹿茸菇帽」再来吧~", 3.2)
			else:
				v["lit"] = true
				valves_lit += 1
				var cmat: StandardMaterial3D = v["cap_mat"]
				cmat.albedo_color = Color(0.46, 0.96, 0.82)
				cmat.emission = Color(0.42, 0.98, 0.82)
				cmat.emission_energy_multiplier = 1.65
				if v.has("star_mat"):
					var smat: StandardMaterial3D = v["star_mat"]
					smat.albedo_color = Color(0.76, 1.0, 0.88)
					smat.emission = Color(0.56, 1.0, 0.82)
					smat.emission_energy_multiplier = 1.85
				var rmat: StandardMaterial3D = v["ring_mat"]
				rmat.albedo_color = Color(0.62, 1.0, 0.88, 0.88)
				rmat.emission = Color(0.55, 1.0, 0.85)
				var vl: OmniLight3D = v["light"]
				vl.light_color = Color(0.58, 1.0, 0.86)
				vl.light_energy = 2.0
				var cap: Node3D = v["cap"]
				var tw_v := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
				tw_v.tween_property(cap, "position:y", 0.68, 0.28)
				SoundFX.play("valve_ding", -5.5, 1.0 + float(valves_lit) * 0.10)
				GameJuice.add_trauma(0.20)
				GameUI.pulse_hud(hud_label)
				if valves_lit >= 2:
					geyser_unlocked = true
					geyser_plume.visible = true
					SoundFX.play("gate", -5.5)
					_show_toast("两座底料香菇笼已开启！隔板中央「沸腾大喷泉」喷发啦，快冲进去飞跃 S 形铜板！", 4.0)
				else:
					_show_toast("已激活底料香菇笼 (1/2)！再去隔板另一侧开启第 2 座香菇笼~", 3.0)

	# 3. Enter Grand Boiling Broth Geyser -> Soar over S-Divider into Clear Broth!
	if geyser_unlocked and not p_in_clear:
		if p_xz.distance_to(Vector2(geyser_pos.x, geyser_pos.z)) < 1.95:
			phase = "geyser_flight"
			flight_t = 0.0
			flight_start = p_pos
			flight_end = Vector3(3.8, 0.15, 0.2)
			p_vel = Vector3.ZERO
			p_on_island = false
			ladle_state = "idle"
			ladle_timer = 6.5
			ladle_root.visible = false
			ladle_shadow_ring.visible = false
			ladle_shadow_bars.visible = false
			SoundFX.play("geyser_launch", -4.5)
			GameJuice.add_trauma(0.38)
			_spawn_splash(geyser_pos, 18, false)
			_show_toast("哇哦——借着沸腾喷泉帅气飞跃太极隔板！！", 2.4)
			return

	# 4. Reunion with TA on the Grand Lotus-Corn Island in Clear Broth!
	if p_in_clear and p_xz.distance_to(Vector2(partner_pos.x, partner_pos.z)) < 2.85:
		_start_reunion_finale()


func _apply_spicy_hit(heat_add: float, knock_dir_xz: Vector2, knock_spd: float, is_bubble: bool, add_numb: bool = false) -> void:
	if invuln_timer > 0.0 or p_in_clear:
		return
	# Deer Mushroom Hat Cooling Shield absorbs a boiling bubble blast!
	if is_bubble and has_mushroom_hat and hat_shield_ready:
		hat_shield_ready = false
		hat_shield_cd = 10.0
		invuln_timer = 0.85
		player_model.set_mushroom_shield_visible(false)
		SoundFX.play("valve_ding", -7.0, 1.25)
		GameJuice.add_trauma(0.18)
		_spawn_splash(p_pos + Vector3(0, 1.0, 0), 12, true)
		_show_toast("「鹿茸菇护盾」帮你挡下了滚烫辣泡冲击！（10秒后自动恢复）", 2.4)
		return

	invuln_timer = 0.65
	var real_heat := heat_add * (0.55 if has_mushroom_hat else 1.0)
	spicy_heat = minf(100.0, spicy_heat + real_heat)
	p_vel.x = knock_dir_xz.x * knock_spd
	p_vel.z = knock_dir_xz.y * knock_spd
	p_vel.y = maxf(p_vel.y, 4.2)
	p_on_island = false
	p_anim_scale = Vector3(1.24, 0.76, 1.24)
	if add_numb:
		numb_timer = 0.8
	SoundFX.play("sizzle", -6.5)
	GameJuice.add_trauma(0.28)
	if spicy_heat >= 100.0:
		_trigger_spicy_overheat()


func _trigger_spicy_overheat() -> void:
	spicy_overheat_count += 1
	spicy_heat = 22.0
	invuln_timer = 1.6
	player_model.trigger_spicy_overheat(1.65)
	SoundFX.play("spicy_burst", -4.5)
	GameJuice.hitstop(0.06, 0.08)
	GameJuice.add_trauma(0.45)

	# Bounce cleanly back onto the nearest Red Broth safe food island (zero Game Over!)
	var p_xz := Vector2(p_pos.x, p_pos.z)
	var best_isl: Dictionary = food_islands[0]
	var best_d := 1e9
	for isl in food_islands:
		if not isl["is_clear"] and not push_tofus.has(isl):
			var d := p_xz.distance_to(isl["pos"])
			if d < best_d:
				best_d = d
				best_isl = isl
	var target_xz: Vector2 = best_isl["pos"]
	var launch_v := (target_xz - p_xz)
	p_pos.x = lerpf(p_pos.x, target_xz.x, 0.55)
	p_pos.z = lerpf(p_pos.z, target_xz.y, 0.55)
	p_vel = Vector3(launch_v.x * 1.15, 7.6, launch_v.y * 1.15)
	p_on_island = false
	_spawn_splash(p_pos, 16, false)
	_show_toast("好辣好辣头顶冒火啦！被沸腾气泡弹回安全食材岛降降温~", 2.8)


## ============================================================================
## Geyser Parabolic Flight & Ladle Caught Sequences
## ============================================================================
func _step_geyser_flight(dt: float) -> void:
	flight_t += dt
	var u := clampf(flight_t / flight_dur, 0.0, 1.0)
	var arc_y := sin(u * PI) * 7.6
	p_pos = flight_start.lerp(flight_end, u)
	p_pos.y += arc_y
	p_yaw = atan2(flight_end.x - flight_start.x, flight_end.z - flight_start.z)
	player_root.position = p_pos
	player_root.rotation.y = p_yaw
	player_model.set_swimming(true, 1.2, true)
	player_model.update_anim(false, true, dt)
	if camera:
		camera.fov = lerpf(camera.fov, 52.5, minf(1.0, dt * 4.5))

	if u >= 1.0:
		phase = "play"
		p_pos = flight_end
		p_vel = Vector3(4.5, 0.0, 0.0)
		p_in_clear = true
		spicy_heat = 0.0
		player_model.set_spicy_level(0.0)
		p_anim_scale = Vector3(1.28, 0.72, 1.28)
		SoundFX.play("big_splash", -5.0)
		GameJuice.add_trauma(0.32)
		GameUI.pulse_hud(hud_label)
		_spawn_splash(p_pos, 22, true)
		_show_toast("噗通——落入奶白清汤区！麻辣值瞬间清零，快躲开弹跳贡丸和回流带去找 TA！", 4.0)


func _pick_safe_ladle_target(pref_xz: Vector2, prefer_mode: String) -> Dictionary:
	## Anti-clipping targeting: strictly clears the copper S-divider wall, outer pot rim,
	## hotpot spice-basket switches, geyser, and TA's reunion island; uses Chopsticks
	## cleanly atop fixed food islands (stopping right on top surface!) and Ladle in open broth!
	var mode := prefer_mode
	var p := pref_xz
	var player_on_fixed_h := 0.0
	for isl in food_islands:
		if not push_tofus.has(isl):
			var ix: Vector2 = isl["pos"]
			var ir: float = float(isl["rad"])
			if p.distance_to(ix) < ir + 0.55:
				player_on_fixed_h = maxf(player_on_fixed_h, float(isl["height"]))
				mode = "chopsticks"

	var strike_r := 2.35 if mode == "ladle" else 1.45
	# Iterative clearance projection away from rigid metalwork (S-wall, outer rim, switches, geyser!)
	for _pass in range(3):
		# 1. Clear S-shaped copper divider wall on the player's own side!
		var sw := _closest_s_wall_point(p)
		var min_sw := WALL_HALF_THICK + strike_r + 0.55
		if float(sw["dist"]) < min_sw:
			var wp: Vector2 = sw["point"]
			var wn: Vector2 = sw["normal"]
			# Keep pushed target strictly on player's side of divider
			if (p_in_clear and wn.x < 0.0) or ((not p_in_clear) and wn.x > 0.0):
				wn = -wn
			p = wp + wn * min_sw

		# 2. Clear outer copper pot wall
		var max_pot := POT_RADIUS - strike_r - 0.70
		if p.length() > max_pot:
			p = p.normalized() * max_pot

		# 3. Clear hotpot spice-basket switches, geyser, and TA's reunion island
		for v in steam_valves:
			var d_v: Vector2 = p - (v["xz"] as Vector2)
			var min_v := strike_r + 1.85
			if d_v.length() < min_v:
				p = (v["xz"] as Vector2) + (d_v.normalized() if d_v.length() > 0.05 else Vector2(-1, 0)) * min_v
		var d_g := p - Vector2(geyser_pos.x, geyser_pos.z)
		if d_g.length() < strike_r + 2.0:
			p = Vector2(geyser_pos.x, geyser_pos.z) + (d_g.normalized() if d_g.length() > 0.05 else Vector2(-1, 0)) * (strike_r + 2.0)
		var d_ta := p - Vector2(partner_pos.x, partner_pos.z)
		if d_ta.length() < 5.6:
			p = Vector2(partner_pos.x, partner_pos.z) + (d_ta.normalized() if d_ta.length() > 0.05 else Vector2(-1, 0)) * 5.6

		# 4. In ladle mode, nudge away from fixed lotus/tofu/corn islands into open broth!
		if mode == "ladle":
			for isl in food_islands:
				if not push_tofus.has(isl):
					var ix: Vector2 = isl["pos"]
					var min_i := float(isl["rad"]) + strike_r * 0.78
					var d_i := p - ix
					if d_i.length() < min_i:
						p = ix + (d_i.normalized() if d_i.length() > 0.05 else Vector2(0, 1)) * min_i

	# Compute exact safe stopping Y & shadow Y so chopsticks rest cleanly ON TOP of any island!
	var under_h := 0.0
	for isl in food_islands:
		var ix: Vector2 = isl["pos"]
		if p.distance_to(ix) < float(isl["rad"]) + (1.2 if mode == "chopsticks" else 0.5):
			under_h = maxf(under_h, float(isl["height"]))
	var plunge_y := (under_h + 0.06) if (mode == "chopsticks" and under_h > 0.1) else (-0.18 if mode == "chopsticks" else -0.35)
	var shadow_y := maxf(0.10, under_h + 0.05)
	return {"pos": Vector3(p.x, 0.0, p.y), "mode": mode, "plunge_y": plunge_y, "shadow_y": shadow_y}


func _update_ladle_hazard(dt: float, _t: float) -> void:
	if phase == "geyser_flight" or phase == "finale" or phase == "done":
		return
	# Never strike player while safely standing on TA's final reunion island
	if p_in_clear and Vector2(p_pos.x, p_pos.z).distance_to(Vector2(partner_pos.x, partner_pos.z)) < 4.8:
		if ladle_state == "idle":
			return

	if ladle_state == "idle":
		ladle_timer -= dt
		if ladle_timer <= 0.0:
			ladle_state = "warn"
			var next_mode := "chopsticks" if ladle_mode == "ladle" else "ladle"
			ladle_warn_dur = 1.65
			ladle_timer = ladle_warn_dur
			var lead := Vector2(p_pos.x + p_vel.x * 0.25, p_pos.z + p_vel.z * 0.25)
			var safe := _pick_safe_ladle_target(lead, next_mode)
			ladle_mode = safe["mode"]
			ladle_target = safe["pos"]
			ladle_plunge_y = float(safe["plunge_y"])
			ladle_shadow_y = float(safe["shadow_y"])

			# Orient ladle handle cleanly toward pot center/open space so it never clips the copper rim!
			var h_yaw := atan2(-ladle_target.x, -ladle_target.z)
			ladle_metal_mesh.rotation.y = h_yaw

			ladle_metal_mesh.visible = (ladle_mode == "ladle")
			ladle_chopsticks_mesh.visible = (ladle_mode == "chopsticks")
			ladle_shadow_ring.visible = (ladle_mode == "ladle")
			ladle_shadow_bars.visible = (ladle_mode == "chopsticks")
			ladle_shadow_ring.position = Vector3(ladle_target.x, ladle_shadow_y, ladle_target.z)
			ladle_shadow_bars.position = Vector3(ladle_target.x, ladle_shadow_y, ladle_target.z)
			ladle_root.visible = true
			ladle_root.position = Vector3(ladle_target.x, 15.5, ladle_target.z)
			SoundFX.play("ladle_whoosh", -6.5)
			var nm := "巨型漏勺" if ladle_mode == "ladle" else "巨型火锅长筷"
			_show_toast("小心头顶！%s正往下捞菜，快跳出阴影区！" % nm, 1.8)

	elif ladle_state == "warn":
		ladle_timer -= dt
		var u := 1.0 - clampf(ladle_timer / ladle_warn_dur, 0.0, 1.0)
		var sc := lerpf(1.42, 0.96, u)
		ladle_shadow_ring.scale = Vector3(sc, 1.0, sc)
		ladle_shadow_bars.scale = Vector3(sc, 1.0, sc)
		# Looming utensil descending clearly into upper frame before sudden plunge!
		ladle_root.position = Vector3(ladle_target.x, lerpf(15.5, 6.2, u * u), ladle_target.z)
		if ladle_mode == "chopsticks":
			ladle_chop_l.rotation.z = 0.075
			ladle_chop_r.rotation.z = -0.075
		if ladle_timer <= 0.0:
			ladle_state = "plunge"
			ladle_timer = 0.30

	elif ladle_state == "plunge":
		ladle_timer -= dt
		var u := 1.0 - clampf(ladle_timer / 0.30, 0.0, 1.0)
		var ease_u := u * u * u
		ladle_root.position = Vector3(ladle_target.x, lerpf(6.2, ladle_plunge_y, ease_u), ladle_target.z)
		if ladle_mode == "chopsticks":
			var pinch := lerpf(0.075, -0.015, ease_u)
			ladle_chop_l.rotation.z = pinch
			ladle_chop_r.rotation.z = -pinch
		if ladle_timer <= 0.0:
			ladle_shadow_ring.visible = false
			ladle_shadow_bars.visible = false
			SoundFX.play("ladle_scoop", -4.5)
			GameJuice.add_trauma(0.34)
			_spawn_splash(Vector3(ladle_target.x, maxf(0.1, ladle_plunge_y), ladle_target.z), 16, ladle_target.x > divider_x(ladle_target.z))

			# Check if player was caught inside the ladle/chopsticks strike radius!
			var catch_r := 2.30 if ladle_mode == "ladle" else 1.85
			var d_hit := Vector2(p_pos.x - ladle_target.x, p_pos.z - ladle_target.z).length()
			if phase == "play" and d_hit < catch_r and p_pos.y < ladle_plunge_y + 2.1:
				ladle_caught_count += 1
				phase = "ladle_caught"
				ladle_state = "scoop_hold"
				ladle_timer = 1.45
				p_vel = Vector3.ZERO
				p_on_island = false
				player_model.set_pelican_trapped(true)
				_show_toast("哇呀呀！被当成贡丸捞起来啦！快放我下去！！", 2.2)
			else:
				ladle_state = "retract"
				ladle_timer = 0.85

	elif ladle_state == "retract":
		ladle_timer -= dt
		var u := 1.0 - clampf(ladle_timer / 0.85, 0.0, 1.0)
		ladle_root.position = Vector3(ladle_target.x, lerpf(ladle_plunge_y, 24.0, u * u), ladle_target.z)
		if ladle_timer <= 0.0:
			ladle_root.visible = false
			ladle_state = "idle"
			ladle_timer = randf_range(8.5, 11.0)


func _step_ladle_caught(dt: float) -> void:
	if ladle_state == "scoop_hold":
		ladle_timer -= dt
		var u := 1.0 - clampf(ladle_timer / 1.45, 0.0, 1.0)
		var lift_y := lerpf(0.0, 6.8, minf(1.0, u * 1.85))
		var shake_x := sin(u * TAU * 3.0) * 1.15 if u > 0.42 else 0.0
		ladle_root.position = Vector3(ladle_target.x + shake_x, lift_y, ladle_target.z)
		ladle_root.rotation.z = sin(u * TAU * 3.0) * 0.24 if u > 0.42 else 0.0
		p_pos = ladle_root.position + Vector3(0.0, 0.55, 0.0)
		player_root.position = p_pos
		player_model.update_anim(false, true, dt)
		if ladle_timer <= 0.0:
			# Fling player back into a safe spot on their CURRENT broth half!
			ladle_state = "toss"
			ladle_toss_t = 0.0
			ladle_toss_start = p_pos
			if p_in_clear:
				ladle_toss_end = Vector3(6.6, 0.56, 4.4)
			else:
				ladle_toss_end = Vector3(-10.5, 0.56, 12.2)
			player_model.set_pelican_trapped(false)
			SoundFX.play("wind_whoosh", -5.5)

	elif ladle_state == "toss":
		ladle_toss_t += dt
		var u := clampf(ladle_toss_t / 0.92, 0.0, 1.0)
		ladle_root.position.y = lerpf(ladle_root.position.y, 24.0, minf(1.0, dt * 4.5))
		ladle_root.rotation.z = lerpf(ladle_root.rotation.z, 0.0, minf(1.0, dt * 8.0))
		p_pos = ladle_toss_start.lerp(ladle_toss_end, u)
		p_pos.y += sin(u * PI) * 3.6
		player_root.position = p_pos
		player_model.set_swimming(true, 1.0)
		player_model.update_anim(false, true, dt)
		if u >= 1.0:
			phase = "play"
			ladle_state = "idle"
			ladle_root.visible = false
			ladle_timer = randf_range(8.5, 11.0)
			p_pos = ladle_toss_end
			p_vel = Vector3.ZERO
			invuln_timer = 1.2
			p_anim_scale = Vector3(1.26, 0.74, 1.26)
			SoundFX.play("big_splash", -5.5)
			GameJuice.add_trauma(0.28)
			_spawn_splash(p_pos, 16, p_in_clear)
			_show_toast("噗通——甩回汤里啦，赶紧游起来别再被捞走咯~", 2.4)


## ============================================================================
## Dynamic Obstacles & Visual FX Updates
## ============================================================================
func _update_food_islands(dt: float, t: float) -> void:
	var ladle_dipping := ladle_root.visible and ladle_mode == "ladle" and ladle_root.position.y < 1.85
	var l_xz := Vector2(ladle_root.position.x, ladle_root.position.z)

	for isl in food_islands:
		var v: Vector2 = isl["vel"]
		var ip: Vector2 = isl["pos"]
		var ir: float = float(isl["rad"])

		# Dynamic anti-clipping buoyant response: descending metal ladle pushes movable tofus aside
		# and buoyantly presses any grazed floating ingredient cleanly underneath the broth!
		var target_sink := 0.0
		if ladle_dipping:
			var d_l := ip - l_xz
			var dist_l := d_l.length()
			var min_sep := 2.25 + ir
			if dist_l < min_sep:
				if push_tofus.has(isl):
					var push_d := d_l.normalized() if dist_l > 0.05 else Vector2(-1, 0)
					v += push_d * 18.0 * dt
					target_sink = -0.65
				else:
					# Press fixed lotus/tofu/corn smoothly below the ladle bowl bottom -> zero mesh clipping!
					var bowl_bot := ladle_root.position.y - float(isl["height"]) - 0.16
					target_sink = clampf(bowl_bot, -1.65, 0.0)

		isl["sink_y"] = lerpf(float(isl.get("sink_y", 0.0)), target_sink, minf(1.0, dt * (14.0 if target_sink < -0.05 else 4.2)))

		if v.length_squared() > 0.001:
			var np: Vector2 = ip + v * dt
			v = v.lerp(Vector2.ZERO, minf(1.0, dt * 3.5))
			# Keep pushed tofu rafts strictly inside Red Broth
			var max_x := divider_x(np.y) - WALL_HALF_THICK - ir - 0.35
			np.x = minf(np.x, max_x)
			if np.length() > POT_RADIUS - ir - 0.8:
				np = np.normalized() * (POT_RADIUS - ir - 0.8)
			isl["pos"] = np
			isl["vel"] = v
		var n: Node3D = isl["node"]
		var bob := sin(t * 2.2 + float(isl["bob_phase"])) * 0.045
		n.position = Vector3((isl["pos"] as Vector2).x, bob + float(isl["sink_y"]), (isl["pos"] as Vector2).y)

	# Also gently push patrolling chilies out of the descending ladle bowl so nothing clips!
	if ladle_dipping:
		for cp in chili_patrols:
			var d_c: Vector2 = (cp["pos"] as Vector2) - l_xz
			if d_c.length() < 3.1:
				var pd := d_c.normalized() if d_c.length() > 0.05 else Vector2(-1, 0)
				cp["knock_vel"] = pd * 8.5
				cp["stun_t"] = maxf(float(cp["stun_t"]), 0.65)

	if hat_pickup_node != null:
		hat_pickup_node.position.y = hat_pickup_pos.y + 0.88 + sin(t * 3.0) * 0.16
		hat_pickup_node.rotation.y += dt * 1.45

	# Animate dormant simmering spring bubbles OR the active Red-Broth Fountain!
	if not geyser_unlocked:
		for ib in geyser_idle_bubbles:
			ib["phase"] = fmod(float(ib["phase"]) + float(ib["speed"]) * dt, 1.0)
			var u: float = float(ib["phase"])
			var b: Vector2 = ib["base"]
			var n: Node3D = ib["node"]
			n.position = Vector3(b.x + sin(t * 4.0 + u * TAU) * 0.08, 0.03 + sin(u * PI) * 0.24, b.y + cos(t * 3.5 + u * TAU) * 0.08)
			var sc := maxf(0.05, sin(u * PI) * 1.15)
			n.scale = Vector3(sc, sc * 0.85, sc)
	elif geyser_plume:
		for ib in geyser_idle_bubbles:
			(ib["node"] as Node3D).visible = false
		if geyser_core_mesh:
			geyser_core_mesh.rotation.y += dt * 3.2
			var pulse_xz := 1.0 + sin(t * 10.5) * 0.055
			var pulse_y := 1.0 + cos(t * 12.0) * 0.065
			geyser_core_mesh.scale = Vector3(pulse_xz, pulse_y, pulse_xz)
		if geyser_crown_mesh:
			geyser_crown_mesh.rotation.y -= dt * 1.45
			var c_sc := 1.0 + sin(t * 8.0) * 0.05
			geyser_crown_mesh.scale = Vector3(c_sc, 1.0 + cos(t * 9.5) * 0.05, c_sc)
		for bf in geyser_base_foams:
			var fn: Node3D = bf["node"]
			var ph := t * 7.5 + float(bf["phase"])
			var sc := 0.82 + 0.32 * (0.5 + 0.5 * sin(ph))
			fn.scale = Vector3(sc, sc * 0.85, sc)
			fn.position.y = float(bf["base_y"]) + sin(ph) * 0.09
		for gd in geyser_drops:
			gd["phase"] = fmod(float(gd["phase"]) + float(gd["speed"]) * dt, 1.0)
			var u: float = float(gd["phase"])
			var dn: Node3D = gd["node"]
			var a: float = float(gd["ang"]) + t * 0.65
			var reach: float = float(gd["reach"])
			var apex: float = float(gd["apex"])
			if u < 0.34:
				# Rising inside the surging crimson column
				var ru := u / 0.34
				var rr := lerpf(0.25, 0.52, ru)
				dn.position = Vector3(cos(a) * rr, lerpf(0.25, apex * 0.88, ru), sin(a) * rr)
				dn.scale = Vector3(0.85, 1.35, 0.85)
			else:
				# Graceful outward ballistic fountain arc back into the broth!
				var au := (u - 0.34) / 0.66
				var rr := lerpf(0.52, reach, au)
				var yy := apex * 0.88 + sin(au * PI * 0.65) * (apex * 0.24) - au * au * (apex * 0.96)
				dn.position = Vector3(cos(a) * rr, maxf(0.04, yy), sin(a) * rr)
				var sc := maxf(0.15, 1.0 - au * 0.55)
				dn.scale = Vector3(sc, sc * 1.15, sc)

	for vt in vortices:
		(vt["node"] as Node3D).rotation.y += dt * 2.6


func _update_boiling_bubbles(dt: float, t: float) -> void:
	var p_xz := Vector2(p_pos.x, p_pos.z)
	for bb in boiling_bubbles:
		bb["timer"] = float(bb["timer"]) - dt
		var st: String = bb["state"]
		var sz: float = float(bb["size_scale"])
		var fg: Node3D = bb["fizz_group"]
		var dg: Node3D = bb["dome_group"]
		var cr: MeshInstance3D = bb["crown"]

		if st == "cool":
			if float(bb["timer"]) <= 0.0:
				bb["state"] = "warn"
				bb["timer"] = 1.20
				fg.visible = true
				dg.visible = false
				cr.visible = false

		elif st == "warn":
			# Natural boiling precursor: cluster of 10 varied micro-bubbles fizzing, speeding up & gathering!
			var u := 1.0 - clampf(float(bb["timer"]) / 1.20, 0.0, 1.0)
			var gather := lerpf(1.05, 0.68, u * u)
			var speed_mult := lerpf(1.0, 2.35, u)
			for fb in bb["fizz_list"]:
				fb["phase"] = fmod(float(fb["phase"]) + float(fb["spd"]) * speed_mult * dt, 1.0)
				var fu: float = float(fb["phase"])
				var fn: Node3D = fb["node"]
				var bpos: Vector2 = fb["base"]
				var sc := maxf(0.06, sin(fu * PI) * lerpf(0.75, 1.32, u))
				fn.position = Vector3(bpos.x * gather, 0.02 + sin(fu * PI) * (0.28 + 0.20 * u) * sz, bpos.y * gather)
				fn.scale = Vector3(sc, sc * 0.92, sc)
			if float(bb["timer"]) <= 0.0:
				bb["state"] = "swell"
				bb["timer"] = 0.42
				bb["hit_this_burst"] = false
				dg.visible = true
				dg.scale = Vector3(0.20, 0.12, 0.20)

		elif st == "swell":
			# Glossy hero chili-oil bubble & side bubbles rapidly swell & wobble taut right before popping!
			var u := 1.0 - clampf(float(bb["timer"]) / 0.42, 0.0, 1.0)
			fg.visible = (u < 0.45)
			var ease_u := 1.0 - pow(1.0 - u, 2.2)
			var wob := sin(u * TAU * 3.0) * 0.07 * u
			var sc_xz := lerpf(0.28, 1.18, ease_u) + wob
			var sc_y := lerpf(0.18, 1.14, ease_u) - wob * 0.85
			dg.scale = Vector3(sc_xz, sc_y, sc_xz)
			var dmat: StandardMaterial3D = bb["dome_mat"]
			dmat.emission_energy_multiplier = lerpf(0.32, 0.62, u)
			if float(bb["timer"]) <= 0.0:
				# POP!! Visible explosive bubble rupture -> smooth splash collar + flying chili-oil droplets & steam!
				bb["state"] = "burst"
				bb["timer"] = 0.24
				fg.visible = false
				dg.visible = false
				cr.visible = true
				cr.scale = Vector3(0.85 * sz, 0.95 * sz, 0.85 * sz)
				cr.rotation.y = randf_range(0.0, TAU)
				var cmat: StandardMaterial3D = bb["crown_mat"]
				cmat.albedo_color.a = 0.68
				if p_xz.distance_to(bb["xz"]) < 15.0:
					SoundFX.play("bubble_pop", -8.0, clampf(1.25 - sz * 0.25, 0.82, 1.24))
				_spawn_bubble_burst_fx(bb["xz"], sz)
				if phase == "play" and not bb["hit_this_burst"] and p_pos.y < 1.65:
					var d := p_xz - (bb["xz"] as Vector2)
					if d.length() < float(bb["rad"]):
						bb["hit_this_burst"] = true
						var kdir := d.normalized() if d.length() > 0.05 else Vector2(-1, 0)
						_apply_spicy_hit(24.0 * sz, kdir, 8.8, true, false)

		else:
			# "burst": Torn open bubble rim expands outward & dissolves cleanly as spray droplets fly away!
			var u := 1.0 - clampf(float(bb["timer"]) / 0.24, 0.0, 1.0)
			var rim_xz := lerpf(0.85, 1.68, u) * sz
			var rim_y := lerpf(1.05, 0.14, u * u) * sz
			cr.scale = Vector3(rim_xz, rim_y, rim_xz)
			var cmat: StandardMaterial3D = bb["crown_mat"]
			cmat.albedo_color.a = (1.0 - u) * 0.88
			if float(bb["timer"]) <= 0.0:
				bb["state"] = "cool"
				bb["timer"] = randf_range(2.2, 4.2)
				cr.visible = false


func _update_chili_patrols(dt: float, t: float) -> void:
	var p_xz := Vector2(p_pos.x, p_pos.z)
	for cp in chili_patrols:
		var st_t: float = float(cp["stun_t"])
		if st_t > 0.0:
			cp["stun_t"] = maxf(0.0, st_t - dt)
			var kv: Vector2 = cp["knock_vel"]
			var np: Vector2 = (cp["pos"] as Vector2) + kv * dt
			kv = kv.lerp(Vector2.ZERO, minf(1.0, dt * 4.0))
			var max_x := divider_x(np.y) - 1.4
			np.x = minf(np.x, max_x)
			if np.length() > POT_RADIUS - 1.5:
				np = np.normalized() * (POT_RADIUS - 1.5)
			cp["pos"] = np
			cp["knock_vel"] = kv
			(cp["node"] as Node3D).rotation.y += dt * 11.0
		else:
			cp["ang"] = float(cp["ang"]) + float(cp["ang_spd"]) * dt
			var a: float = float(cp["ang"])
			var orbit_p: Vector2 = (cp["center"] as Vector2) + Vector2(cos(a), sin(a)) * float(cp["orbit_r"])
			cp["pos"] = (cp["pos"] as Vector2).lerp(orbit_p, minf(1.0, dt * 4.0))
			(cp["node"] as Node3D).rotation.y = -a

		var pos2: Vector2 = cp["pos"]
		(cp["node"] as Node3D).position = Vector3(pos2.x, 0.22 + sin(t * 4.2 + float(cp["ang"])) * 0.08, pos2.y)

		if phase == "play" and float(cp["stun_t"]) <= 0.0 and p_pos.y < 0.85:
			var d := p_xz - pos2
			if d.length() < 1.28:
				var kdir := d.normalized() if d.length() > 0.05 else Vector2(-1, 0)
				_apply_spicy_hit(16.0, kdir, 6.8, false, true)


func _update_clear_hazards(dt: float, t: float) -> void:
	var p_xz := Vector2(p_pos.x, p_pos.z)

	# 1. Bouncing Giant Q-Elastic Meatballs / Fishballs
	for mb in bouncing_balls:
		var ph := t * 1.45 + float(mb["phase"])
		var hop_u := fmod(ph, 1.0)
		var back_forth := 0.5 - 0.5 * cos(ph * 0.65)
		var pos2: Vector2 = (mb["a"] as Vector2).lerp(mb["b"] as Vector2, back_forth)
		var hop_y := sin(hop_u * PI) * 3.3 + float(mb["rad"]) * 0.42
		mb["pos"] = pos2
		mb["y"] = hop_y
		var bn: Node3D = mb["node"]
		bn.position = Vector3(pos2.x, hop_y, pos2.y)
		# Juicy squash at splashdown, stretch mid-hop!
		var sq_y := lerpf(0.76, 1.18, sin(hop_u * PI))
		var sq_xz := 1.0 / sqrt(sq_y)
		(mb["mesh"] as Node3D).scale = Vector3(sq_xz, sq_y, sq_xz)

		if phase == "play" and p_in_clear:
			var dist3 := p_pos.distance_to(bn.position)
			if dist3 < float(mb["rad"]) + 0.58 and invuln_timer <= 0.0:
				invuln_timer = 0.55
				var kdir := (p_xz - pos2).normalized() if p_xz.distance_to(pos2) > 0.05 else Vector2(-1, 0)
				p_vel = Vector3(kdir.x * 11.2, 5.4, kdir.y * 11.2)
				p_on_island = false
				p_anim_scale = Vector3(1.26, 0.74, 1.26)
				SoundFX.play("meatball_boing", -5.5)
				GameJuice.add_trauma(0.24)
				_spawn_splash(bn.position, 10, true)

	# 2. Oscillating Giant Scallion Logs
	for br in clear_barriers:
		var u := 0.5 - 0.5 * cos(t * 1.15 + float(br["phase"]))
		var nudge: Vector2 = br["nudge"]
		nudge = nudge.lerp(Vector2.ZERO, minf(1.0, dt * 2.0))
		br["nudge"] = nudge
		var pos2: Vector2 = (br["a"] as Vector2).lerp(br["b"] as Vector2, u) + nudge
		br["pos"] = pos2
		var bn: Node3D = br["node"]
		bn.position = Vector3(pos2.x, 0.40 + sin(t * 2.5 + float(br["phase"])) * 0.06, pos2.y)

		if phase == "play" and p_in_clear and p_pos.y < 0.85:
			var axis := Vector2(cos(bn.rotation.y), -sin(bn.rotation.y)).normalized()
			var rel := p_xz - pos2
			var proj := clampf(rel.dot(axis), -float(br["half_len"]), float(br["half_len"]))
			var closest := pos2 + axis * proj
			var diff := p_xz - closest
			var min_d := float(br["rad"]) + PLAYER_R
			if diff.length() < min_d and diff.length() > 0.001:
				var nrm := diff.normalized()
				p_pos.x = closest.x + nrm.x * min_d
				p_pos.z = closest.y + nrm.y * min_d
				p_vel.x += nrm.x * 2.6
				p_vel.z += nrm.y * 2.6

	# 3. Animated Current Channel Chevrons gliding southward (+Z)
	for ch in current_chevrons:
		ch["z"] = float(ch["z"]) + 4.8 * dt
		if float(ch["z"]) > -2.0:
			ch["z"] = -11.4
		(ch["node"] as Node3D).position = Vector3(float(ch["x"]), 0.08, float(ch["z"]))


func _update_visual_fx(dt: float, t: float) -> void:
	# Steam clouds rising gently from the pot
	for sc in steam_clouds:
		sc["phase"] = fmod(float(sc["phase"]) + float(sc["speed"]) * dt, 1.0)
		var u: float = float(sc["phase"])
		var b: Vector2 = sc["base"]
		var n: MeshInstance3D = sc["node"]
		n.position = Vector3(b.x + sin(t * 0.8 + u * TAU) * 0.55, 0.4 + u * 6.8, b.y + cos(t * 0.7 + u * TAU) * 0.45)
		n.scale = Vector3.ONE * lerpf(0.65, 1.85, u)
		var m: StandardMaterial3D = n.material_override
		if m:
			m.albedo_color.a = sin(u * PI) * float(sc["max_a"])

	# Expanding broth wake rings
	for i in range(wake_rings.size() - 1, -1, -1):
		var wr: Dictionary = wake_rings[i]
		wr["t"] = float(wr["t"]) + dt
		var u: float = float(wr["t"]) / 0.75
		var n: MeshInstance3D = wr["node"]
		if u >= 1.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			wake_rings.remove_at(i)
		else:
			var sc := lerpf(0.45, 2.25, u)
			n.scale = Vector3(sc, 1.0, sc)
			(wr["mat"] as StandardMaterial3D).albedo_color.a = (1.0 - u) * 0.65

	# Splash droplets & bubble-burst rising steam puffs
	for i in range(splash_drops.size() - 1, -1, -1):
		var sd: Dictionary = splash_drops[i]
		sd["t"] = float(sd["t"]) + dt
		var n: MeshInstance3D = sd["node"]
		var is_st: bool = bool(sd.get("is_steam", false))
		var max_life := 0.72 if is_st else 0.58
		if float(sd["t"]) >= max_life or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			splash_drops.remove_at(i)
		else:
			var u: float = float(sd["t"]) / max_life
			var v: Vector3 = sd["vel"]
			if is_st:
				n.position += v * dt
				n.scale = Vector3.ONE * lerpf(0.75, 2.05, u)
				var smat: StandardMaterial3D = sd["mat"]
				if smat:
					smat.albedo_color.a = (1.0 - u) * 0.34
			else:
				v.y -= 16.0 * dt
				sd["vel"] = v
				n.position += v * dt
				n.scale = Vector3.ONE * (1.0 - u)

	# Water-slap waves
	for i in range(slap_waves.size() - 1, -1, -1):
		var sw: Dictionary = slap_waves[i]
		sw["t"] = float(sw["t"]) + dt
		var u: float = float(sw["t"]) / 0.34
		var n: MeshInstance3D = sw["node"]
		if u >= 1.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			slap_waves.remove_at(i)
		else:
			var d: Vector2 = sw["dir"]
			n.position += Vector3(d.x, 0.0, d.y) * 9.5 * dt
			var sc := lerpf(0.7, 2.5, u)
			n.scale = Vector3(sc, 1.0, sc)
			(sw["mat"] as StandardMaterial3D).albedo_color.a = (1.0 - u) * 0.85

	# Telepathy shader golden ripple + guiding motes
	if telepathy_t >= 0.0:
		telepathy_t += dt
		var u := telepathy_t / 1.45
		if u >= 1.0:
			telepathy_t = -1.0
			broth_mat.set_shader_parameter("telepathy_alpha", 0.0)
		else:
			broth_mat.set_shader_parameter("telepathy_origin", telepathy_origin)
			broth_mat.set_shader_parameter("telepathy_radius", u * 26.0)
			broth_mat.set_shader_parameter("telepathy_alpha", (1.0 - u) * 0.92)

	for i in range(telepathy_motes.size() - 1, -1, -1):
		var tm: Dictionary = telepathy_motes[i]
		tm["t"] = float(tm["t"]) + dt
		var u: float = float(tm["t"]) / float(tm["dur"])
		var n: MeshInstance3D = tm["node"]
		if u >= 1.0 or not is_instance_valid(n):
			if is_instance_valid(n):
				n.queue_free()
			telepathy_motes.remove_at(i)
		elif u >= 0.0:
			var p: Vector3 = (tm["start"] as Vector3).lerp(tm["target"] as Vector3, u)
			p.y += sin(u * PI) * 4.2
			n.position = p
			n.scale = Vector3.ONE * sin(u * PI) * 1.25


func _spawn_wake_ring(xz: Vector2, is_clear: bool) -> void:
	var wr := MeshInstance3D.new()
	var wm := TorusMesh.new()
	wm.inner_radius = 0.55; wm.outer_radius = 0.72; wm.rings = 16; wm.ring_segments = 6
	wr.mesh = wm
	var col := Color(0.99, 0.98, 0.92, 0.65) if is_clear else Color(1.0, 0.68, 0.30, 0.68)
	var mat := _mat(col, 0.15, 0.0, col, 0.9, col.a)
	wr.material_override = mat
	wr.position = Vector3(xz.x, 0.07, xz.y)
	add_child(wr)
	wake_rings.append({"node": wr, "mat": mat, "t": 0.0})


func _spawn_splash(pos: Vector3, count: int, is_clear: bool) -> void:
	var col := Color(0.99, 0.96, 0.88) if is_clear else Color(1.0, 0.36, 0.10)
	var mat := _mat(col, 0.16, 0.0, col, 0.65)
	for _i in range(count):
		var d := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = randf_range(0.11, 0.22); sm.height = sm.radius * 2.0; sm.radial_segments = 6; sm.rings = 4
		d.mesh = sm; d.material_override = mat
		d.position = pos + Vector3(randf_range(-0.35, 0.35), 0.18, randf_range(-0.35, 0.35))
		add_child(d)
		var a := randf_range(0.0, TAU)
		var spd := randf_range(2.2, 5.8)
		splash_drops.append({"node": d, "vel": Vector3(cos(a) * spd, randf_range(3.8, 7.6), sin(a) * spd), "t": 0.0})


## ============================================================================
## Heartwarming Reunion Finale on TA's Lotus-Corn Island
## ============================================================================
func _start_reunion_finale() -> void:
	phase = "finale"
	finale_timer = 0.0
	ladle_state = "idle"
	ladle_root.visible = false
	ladle_shadow_ring.visible = false
	ladle_shadow_bars.visible = false

	p_pos = partner_pos + Vector3(-1.35, 0.0, 0.45)
	p_vel = Vector3.ZERO
	p_on_island = true
	player_root.position = p_pos
	player_root.rotation.y = atan2(partner_pos.x - p_pos.x, partner_pos.z - p_pos.z)
	partner_model.rotation.y = atan2(p_pos.x - partner_pos.x, p_pos.z - partner_pos.z)
	player_model.set_swimming(false)
	player_model.set_spicy_level(0.0)
	player_model.trigger_celebrate()
	partner_model.trigger_celebrate()

	SoundFX.play("feast_fanfare", -5.0)
	GameJuice.add_trauma(0.18)
	_show_toast("太好啦终于汇合了！你头上的鹿茸菇帽也太可爱了吧，差点以为你被当丸子捞走啦~", 4.0)

	# Rising sculpted 3D golden-pink celebration hearts over the Lotus-Corn Reunion Island!
	var st_h := SurfaceTool.new()
	st_h.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hpts: Array[Vector3] = []
	for k in range(24):
		var a := float(k) / 24.0 * TAU
		var hx := 16.0 * pow(sin(a), 3.0) * 0.016
		var hy := (13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) * 0.016
		hpts.append(Vector3(hx, hy, 0.0))
	var cf := Vector3(0.0, 0.025, 0.082)
	var cb := Vector3(0.0, 0.025, -0.082)
	for k in range(24):
		var p1 := hpts[k]
		var p2 := hpts[(k + 1) % 24]
		st_h.add_vertex(cf); st_h.add_vertex(p2); st_h.add_vertex(p1)
		st_h.add_vertex(cb); st_h.add_vertex(p1); st_h.add_vertex(p2)
	st_h.generate_normals()
	var heart_mesh := st_h.commit()
	var cols := [Color(1.0, 0.34, 0.58), Color(1.0, 0.76, 0.30), Color(0.45, 0.90, 0.76)]
	for i in range(10):
		var h := MeshInstance3D.new()
		h.mesh = heart_mesh
		var c: Color = cols[i % cols.size()]
		h.material_override = _mat(c, 0.26, 0.0, c, 0.52)
		var base := (p_pos + partner_pos) * 0.5 + Vector3(randf_range(-1.6, 1.6), 1.0, randf_range(-1.2, 1.2))
		h.position = base
		add_child(h)
		reunion_hearts.append({"node": h, "base": base, "phase": float(i) * 0.22})


func _update_reunion_hearts(_dt: float, t: float) -> void:
	for rh in reunion_hearts:
		var n: Node3D = rh["node"]
		var u := fmod(t * 0.65 + float(rh["phase"]), 1.0)
		var b: Vector3 = rh["base"]
		n.position = b + Vector3(sin(t * 3.0 + float(rh["phase"]) * 8.0) * 0.25, u * 3.2, 0.0)
		n.rotation.y = t * 1.45 + float(rh["phase"]) * TAU
		n.scale = Vector3.ONE * maxf(0.05, sin(u * PI) * 1.22)
