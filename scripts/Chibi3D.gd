extends Node3D
class_name Chibi3D

## Studio-proportioned 3D Q-Chibi Character Builder (Boy & Girl).
## Upgrades over v1:
##  - Continuous smooth lofted A-line/bell garments (ZERO stove-pipe cylinder seams!)
##  - Vertex-color gradient open-front plush zip hoodie on Girl (sky-blue -> warm cream) + pinstriped shirt & V-cord star necklace
##  - Cozy sloped raglan/puff sleeves (~19 deg natural flare, zero 90-degree plumbing-pipe elbows!)
##  - Harmonious 2.3-head chibi neck/head ratio, tapered chinos / cuffed shorts, flat-soled chunky sneakers
##  - Fluffy multi-tuft layered hair, temple side-locks, and sculpted swept-tube eyeglasses with temple arms

var role: String = "boy"
var body_pivot: Node3D
var head_node: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var twin_l: Node3D
var twin_r: Node3D
var walk_time: float = 0.0
var attack_time: float = 0.0
var is_sitting: bool = false
var is_squatting: bool = false
var is_lying: bool = false
var is_charred: bool = false
var saved_colors: Array[Dictionary] = []
var head_target_yaw: float = 0.0
var angry_time: float = 0.0
var celebrate_time: float = 0.0
var wave_side: int = 0
var held_milktea: Node3D = null
var wardrobe_nodes: Dictionary = {}
var shoulder_pelican_node: Node3D = null
var hip_charm_nodes: Array[Node3D] = []
var is_falling_pose: bool = false
var fall_dive_amount: float = 0.0
var fall_bank_amount: float = 0.0
var stun_time: float = 0.0
var is_pelican_trapped: bool = false
var is_swimming: bool = false
var swim_speed_norm: float = 0.0
var is_geyser_flying: bool = false
var swim_dash_time: float = 0.0
var spicy_level: float = 0.0
var spicy_overheat_time: float = 0.0
var spicy_puff_cd: float = 0.0
var spicy_puffs: Array[Dictionary] = []
var hat_pivot: Node3D = null
var has_mushroom_hat: bool = false
var hat_shield_ring: Node3D = null
var hat_wobble: Vector2 = Vector2.ZERO
var hat_wobble_vel: Vector2 = Vector2.ZERO
var shoulder_keycap_node: Node3D = null
var eye_pivots: Array[Node3D] = []
var happy_eye_arcs: Array[MeshInstance3D] = []
var blush_nodes: Array[MeshInstance3D] = []
var brow_nodes: Array[Node3D] = []
var brow_base_ys: Array[float] = []
var mouth_smile_node: MeshInstance3D = null
var mouth_open_node: MeshInstance3D = null
var happy_expr_time: float = 0.0
var blink_timer: float = 2.6
var blink_phase: float = -1.0
var double_blink_pending: bool = false
var _was_airborne: bool = false
var _anim_squash: Vector3 = Vector3.ONE


func trigger_happy_expr(dur: float = 1.2) -> void:
	happy_expr_time = maxf(happy_expr_time, dur)


func set_swimming(enabled: bool, speed_norm: float = 0.0, geyser_flying: bool = false) -> void:
	is_swimming = enabled
	swim_speed_norm = clampf(speed_norm, 0.0, 1.35)
	is_geyser_flying = geyser_flying
	if not enabled and body_pivot and not is_sitting and not is_squatting and not is_lying and not is_falling_pose:
		body_pivot.rotation = Vector3.ZERO
		body_pivot.position.y = 0.0


func trigger_swim_dash() -> void:
	swim_dash_time = 0.36
	hat_wobble_vel += Vector2(6.5, randf_range(-4.5, 4.5))


func set_spicy_level(level: float) -> void:
	var lv := clampf(level, 0.0, 1.0)
	if absf(lv - spicy_level) < 0.015 and spicy_overheat_time <= 0.0:
		return
	spicy_level = lv
	if is_charred:
		return
	_apply_spicy_tint()


func trigger_spicy_overheat(dur: float = 1.65) -> void:
	spicy_overheat_time = maxf(spicy_overheat_time, dur)
	hat_wobble_vel += Vector2(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))
	_apply_spicy_tint()


func _apply_spicy_tint() -> void:
	if body_pivot == null:
		return
	if saved_colors.is_empty():
		_collect_materials(body_pivot)
	var heat := 1.0 if spicy_overheat_time > 0.0 else clampf((spicy_level - 0.38) / 0.62, 0.0, 1.0)
	var flush_col := Color(1.0, 0.24, 0.14)
	for item in saved_colors:
		var m: StandardMaterial3D = item["mat"]
		var orig: Color = item["orig"]
		if heat <= 0.01:
			m.albedo_color = orig
		else:
			var mix_w := heat * (0.62 if spicy_overheat_time > 0.0 else 0.42)
			m.albedo_color = Color(
				lerpf(orig.r, flush_col.r, mix_w),
				lerpf(orig.g, flush_col.g, mix_w),
				lerpf(orig.b, flush_col.b, mix_w),
				item["alpha"]
			)


func set_mushroom_shield_visible(vis: bool) -> void:
	if hat_shield_ring and is_instance_valid(hat_shield_ring):
		hat_shield_ring.visible = vis


func equip_deer_mushroom_hat() -> Node3D:
	## Mounts the snug face-hugging 3D 「鹿茸菇帽」 right onto head_node cranium center!
	if has_mushroom_hat and hat_pivot and is_instance_valid(hat_pivot):
		return hat_pivot
	if head_node == null:
		return null
	if saved_colors.is_empty() and body_pivot:
		_collect_materials(body_pivot)

	hat_pivot = Node3D.new()
	hat_pivot.name = "DeerMushroomHatPivot"
	# Centered right on the chibi cranium so the soft knit cuff hugs forehead, temples & nape seamlessly!
	hat_pivot.position = Vector3(0.0, 0.125, -0.042)
	head_node.add_child(hat_pivot)

	var hat_mesh := build_deer_mushroom_hat_mesh()
	hat_pivot.add_child(hat_mesh)

	# Delicate orbiting golden-mint cooling spore motes (never blocks the lush antler hat silhouette!)
	hat_shield_ring = Node3D.new()
	var mote_mat := StandardMaterial3D.new()
	mote_mat.albedo_color = Color(0.68, 1.0, 0.86, 0.88)
	mote_mat.emission_enabled = true
	mote_mat.emission = Color(0.54, 0.98, 0.82)
	mote_mat.emission_energy_multiplier = 1.65
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.roughness = 0.15
	for mi in range(6):
		var a := float(mi) / 6.0 * TAU
		var sp := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.042; sm.height = 0.084; sm.radial_segments = 8; sm.rings = 6
		sp.mesh = sm; sp.material_override = mote_mat
		sp.position = Vector3(cos(a) * 0.88, 0.36 + sin(float(mi) * 1.7) * 0.12, sin(a) * 0.88)
		hat_shield_ring.add_child(sp)
	hat_shield_ring.visible = false
	hat_pivot.add_child(hat_shield_ring)

	# Snappy pop-in animation on equip
	hat_pivot.scale = Vector3(0.18, 0.18, 0.18)
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(hat_pivot, "scale", Vector3.ONE, 0.34)
	hat_wobble_vel = Vector2(4.5, -3.5)
	has_mushroom_hat = true
	return hat_pivot


static func _add_antler_branch(
	helper: Chibi3D,
	parent: Node3D,
	origin: Vector3,
	dir: Vector3,
	length: float,
	r0: float,
	col_root: Color,
	col_tip: Color,
	mat: Material,
	depth: int,
	rng: RandomNumberGenerator
) -> void:
	## Recursively builds organic velvet-antler branching Ramaria / 鹿茸菇 coral clusters
	## with warm gradient vertex colors and plump smooth rounded tips!
	var d := dir.normalized()
	var side_ref := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.85 else Vector3.RIGHT
	var perp1 := d.cross(side_ref).normalized()
	var perp2 := d.cross(perp1).normalized()

	var bend_a := rng.randf_range(-0.22, 0.22)
	var bend_b := rng.randf_range(-0.18, 0.18)
	var mid := origin + d * (length * 0.54) + (perp1 * bend_a + perp2 * bend_b) * length * 0.30
	var tip := origin + d * length + (perp1 * bend_a * 0.7 + perp2 * bend_b * 0.7) * length * 0.34
	var r_mid := r0 * 0.88
	var r_tip := r0 * (0.74 if depth > 0 else 0.82)

	var col_m := col_root.lerp(col_tip, 0.54)
	helper._swept_tube(
		parent,
		[origin, origin.lerp(mid, 0.52), mid, tip],
		[r0, lerpf(r0, r_mid, 0.5), r_mid, r_tip],
		mat, 10 if depth > 0 else 8, true,
		[col_root, col_root.lerp(col_m, 0.5), col_m, col_tip]
	)

	if depth <= 0:
		# Plump smooth rounded mushroom-coral lobe tip!
		var cap_m := helper._mat(col_tip, 0.66)
		helper._sphere(parent, tip, Vector3.ONE * (r_tip * 2.25), cap_m, 10, 7)
		return

	# Split cleanly into 2 or 3 plump velvet-antler tines (Y-fork or W-trifurcation!)
	var n_forks := 3 if (depth == 1 and rng.randf() < 0.65) else 2
	var base_tan := (tip - mid).normalized()
	var u_ax := base_tan.cross(Vector3.UP if absf(base_tan.dot(Vector3.UP)) < 0.85 else Vector3.RIGHT).normalized()
	var v_ax := base_tan.cross(u_ax).normalized()
	var rot_off := rng.randf_range(0.0, TAU)

	for fi in range(n_forks):
		var a := rot_off + float(fi) / float(n_forks) * TAU + rng.randf_range(-0.20, 0.20)
		var spread := rng.randf_range(0.48, 0.76) if depth == 1 else rng.randf_range(0.44, 0.68)
		var f_dir := (base_tan + (u_ax * cos(a) + v_ax * sin(a)) * spread + Vector3(0.0, 0.22, 0.0)).normalized()
		var f_len := length * rng.randf_range(0.56, 0.70)
		var start_p := tip - base_tan * (r_tip * 0.45)
		_add_antler_branch(
			helper, parent, start_p, f_dir, f_len, r_tip * 0.96,
			col_m, col_tip.lightened(0.08), mat, depth - 1, rng
		)


static func build_deer_mushroom_hat_mesh() -> Node3D:
	## Sculpted 3D 「鹿茸菇帽」 inspired directly by the hand-illustrated antler-mushroom beanie:
	## - Deep, soft chestnut-cocoa knitted beanie cuff that curves snugly around forehead, temples & nape!
	## - Plush vertical knit ribs & contoured brow arch framing eyes & glasses cleanly.
	## - Lush 3-tier radial bouquet of 18 multi-forked golden-ochre, caramel & ivory 鹿茸菇 antlers!
	var root := Node3D.new()
	var helper := Chibi3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261201

	var beanie_mat := helper._mat(Color.WHITE, 0.88, 0.0, 1.0, true)
	beanie_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var branch_mat := helper._mat(Color.WHITE, 0.74, 0.0, 1.0, true)

	# 1. Face-Hugging Contoured Chestnut Beanie Base (custom loft with dipped temples/nape & arched brow!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 32
	var layers := [
		# [u_height 0..1, rx, rz, cuff_bulge, shade]
		[0.00, 0.515, 0.510, 0.018, Color(0.44, 0.26, 0.13)],
		[0.16, 0.530, 0.522, 0.022, Color(0.48, 0.29, 0.14)],
		[0.36, 0.524, 0.514, 0.008, Color(0.45, 0.27, 0.13)],
		[0.58, 0.495, 0.482, 0.000, Color(0.42, 0.25, 0.12)],
		[0.78, 0.415, 0.402, 0.000, Color(0.40, 0.23, 0.11)],
		[0.92, 0.265, 0.255, 0.000, Color(0.38, 0.22, 0.10)],
		[1.00, 0.045, 0.045, 0.000, Color(0.38, 0.22, 0.10)],
	]
	var rings: Array[Array] = []
	var ring_cols: Array[Array] = []
	for li in range(layers.size()):
		var u: float = float(layers[li][0])
		var rx: float = float(layers[li][1])
		var rz: float = float(layers[li][2])
		var c_bulge: float = float(layers[li][3])
		var base_c: Color = layers[li][4]
		var ring: Array[Vector3] = []
		var cols: Array[Color] = []
		for s in range(sides):
			var a := float(s) / float(sides) * TAU
			var ca := cos(a)
			var sa := sin(a)  # sa = +1 is front forehead (+Z), sa = -1 is back nape (-Z)
			# Contoured ergonomic beanie brim: arches gently UP above forehead/eyebrows (+0.09),
			# wraps snugly DOWN over temples (-0.03) and cradles the nape (-0.14)!
			var brim_y := 0.095 * maxf(0.0, sa) - 0.14 * maxf(0.0, -sa) - 0.035 * (1.0 - absf(sa))
			var yy := lerpf(brim_y, 0.445, pow(u, 0.86))
			# Subtle cozy knit-rib texture along the lower cuff!
			var rib := sin(float(s) * 14.0 * TAU / float(sides)) * c_bulge * 0.35
			var px := ca * (rx + rib)
			var pz := sa * (rz + rib) + 0.028 * (1.0 - u)
			ring.append(Vector3(px, yy, pz))
			var shade_var := 1.0 + sin(float(s) * 14.0 * TAU / float(sides)) * 0.055 * (1.0 - u)
			cols.append(Color(base_c.r * shade_var, base_c.g * shade_var, base_c.b * shade_var))
		rings.append(ring)
		ring_cols.append(cols)

	for li in range(rings.size() - 1):
		for s in range(sides):
			var sn := (s + 1) % sides
			var a: Vector3 = rings[li][s]; var b: Vector3 = rings[li][sn]
			var c: Vector3 = rings[li + 1][sn]; var d: Vector3 = rings[li + 1][s]
			st.set_color(ring_cols[li][s]); st.add_vertex(a)
			st.set_color(ring_cols[li][sn]); st.add_vertex(b)
			st.set_color(ring_cols[li + 1][sn]); st.add_vertex(c)
			st.set_color(ring_cols[li][s]); st.add_vertex(a)
			st.set_color(ring_cols[li + 1][sn]); st.add_vertex(c)
			st.set_color(ring_cols[li + 1][s]); st.add_vertex(d)
	# Cap crown top & underside lining
	var top_i := rings.size() - 1
	for s in range(sides):
		var sn := (s + 1) % sides
		st.set_color(ring_cols[top_i][s]); st.add_vertex(Vector3(0.0, 0.45, 0.0))
		st.set_color(ring_cols[top_i][s]); st.add_vertex(rings[top_i][s])
		st.set_color(ring_cols[top_i][sn]); st.add_vertex(rings[top_i][sn])
	st.index(); st.generate_normals()
	var beanie_mi := MeshInstance3D.new()
	beanie_mi.mesh = st.commit()
	beanie_mi.material_override = beanie_mat
	root.add_child(beanie_mi)

	# 2. Lush, Plump, Dense 3-Tier Coral-Antler 鹿茸菇 Crown (22 chunky fleshy branches — zero bald gaps!)
	var palettes := [
		[Color(0.52, 0.30, 0.12), Color(0.92, 0.66, 0.24)],  # Warm Honey-Ochre Gold
		[Color(0.48, 0.28, 0.14), Color(0.96, 0.86, 0.66)],  # Creamy Warm Ivory-Beige
		[Color(0.44, 0.24, 0.11), Color(0.82, 0.52, 0.22)],  # Rich Caramel-Chestnut
		[Color(0.40, 0.22, 0.10), Color(0.72, 0.44, 0.20)],  # Deep Roasted-Amber
	]

	# Tier 1: 11 Plump Outer Framing Antlers curving gracefully outward around brow, temples & sides!
	for i in range(11):
		var a := float(i) / 11.0 * TAU + 0.14
		var ca := cos(a); var sa := sin(a)
		var pal: Array = palettes[i % palettes.size()]
		var orig := Vector3(ca * 0.40, 0.21 + maxf(0.0, sa) * 0.05, sa * 0.39)
		var out_dir := Vector3(ca * 0.94, 0.38 + rng.randf_range(-0.08, 0.10), sa * 0.85).normalized()
		var b_len := rng.randf_range(0.24, 0.30)
		_add_antler_branch(helper, root, orig, out_dir, b_len, 0.078, pal[0], pal[1], branch_mat, 2, rng)

	# Tier 2: 7 Mid-Crown Lush Chunky Antlers filling the upper dome seamlessly!
	for i in range(7):
		var a := float(i) / 7.0 * TAU + 0.48
		var ca := cos(a); var sa := sin(a)
		var pal: Array = palettes[(i + 1) % palettes.size()]
		var orig := Vector3(ca * 0.26, 0.34, sa * 0.25)
		var out_dir := Vector3(ca * 0.56, 0.82, sa * 0.52).normalized()
		var b_len := rng.randf_range(0.26, 0.32)
		_add_antler_branch(helper, root, orig, out_dir, b_len, 0.084, pal[0], pal[1], branch_mat, 2, rng)

	# Tier 3: 4 Full Center Crowning Antlers!
	for i in range(4):
		var a := float(i) / 4.0 * TAU + 0.32
		var ca := cos(a); var sa := sin(a)
		var pal: Array = palettes[(i + 2) % palettes.size()]
		var orig := Vector3(ca * 0.11, 0.39, sa * 0.11)
		var out_dir := Vector3(ca * 0.24, 0.96, sa * 0.24).normalized()
		var b_len := rng.randf_range(0.27, 0.33)
		_add_antler_branch(helper, root, orig, out_dir, b_len, 0.086, pal[0], pal[1], branch_mat, 2, rng)

	helper.free()
	return root


func set_falling_pose(enabled: bool, dive: float = 0.0, bank: float = 0.0) -> void:
	is_falling_pose = enabled
	fall_dive_amount = clampf(dive, -1.0, 1.0)
	fall_bank_amount = clampf(bank, -1.0, 1.0)
	if not enabled and body_pivot:
		body_pivot.rotation = Vector3.ZERO
		body_pivot.position.y = 0.0


func trigger_stun(dur: float = 0.55) -> void:
	stun_time = maxf(stun_time, dur)


func set_pelican_trapped(trapped: bool) -> void:
	is_pelican_trapped = trapped


func set_waving(side: int) -> void:
	wave_side = side


func trigger_attack() -> void:
	attack_time = 0.26


func trigger_angry() -> void:
	angry_time = 0.48


func trigger_celebrate() -> void:
	celebrate_time = 1.6


func set_holding_milktea(holding: bool) -> void:
	if holding:
		if held_milktea == null and arm_r != null:
			var cup := Keepsake3D.create_static_model("milk_tea", true)
			cup.add_to_group("wardrobe_item")
			cup.scale = Vector3.ONE * 0.48
			cup.position = Vector3(0.145, -0.34, 0.13)
			cup.rotation.x = 0.50
			arm_r.add_child(cup)
			held_milktea = cup
	else:
		if held_milktea and is_instance_valid(held_milktea):
			held_milktea.queue_free()
			held_milktea = null


func set_sitting(sit: bool) -> void:
	is_sitting = sit
	if sit:
		is_squatting = false
		is_lying = false
		body_pivot.rotation = Vector3.ZERO
		leg_l.rotation = Vector3(-1.38, 0.0, 0.0)
		leg_r.rotation = Vector3(-1.38, 0.0, 0.0)
		body_pivot.position.y = -0.30
	else:
		leg_l.rotation = Vector3.ZERO
		leg_r.rotation = Vector3.ZERO
		if not is_squatting and not is_lying:
			body_pivot.position.y = 0.0
			body_pivot.rotation = Vector3.ZERO


func set_squatting(squat: bool) -> void:
	is_squatting = squat
	if squat:
		is_sitting = false
		is_lying = false
		body_pivot.rotation = Vector3(0.24, 0.0, 0.0)
		body_pivot.position.y = -0.38
		leg_l.rotation = Vector3(-1.05, -0.68, 0.0)
		leg_r.rotation = Vector3(-1.05, 0.68, 0.0)
	else:
		leg_l.rotation = Vector3.ZERO
		leg_r.rotation = Vector3.ZERO
		if not is_sitting and not is_lying:
			body_pivot.position.y = 0.0
			body_pivot.rotation = Vector3.ZERO


func set_lying(lying: bool) -> void:
	is_lying = lying
	if hat_pivot and is_instance_valid(hat_pivot):
		hat_pivot.visible = not lying
	if held_milktea and is_instance_valid(held_milktea):
		held_milktea.visible = not lying
	for wn_v in wardrobe_nodes.values():
		if wn_v is Node3D and is_instance_valid(wn_v):
			(wn_v as Node3D).visible = not lying
			if wn_v.has_meta("extra_node"):
				var ex = wn_v.get_meta("extra_node")
				if ex is Node3D and is_instance_valid(ex):
					(ex as Node3D).visible = not lying
	if lying:
		is_sitting = false
		is_squatting = false
		body_pivot.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		body_pivot.position.y = 0.22
		leg_l.rotation = Vector3(0.06, 0.0, -0.05)
		leg_r.rotation = Vector3(0.06, 0.0, 0.05)
	else:
		leg_l.rotation = Vector3.ZERO
		leg_r.rotation = Vector3.ZERO
		if not is_sitting and not is_squatting:
			body_pivot.position.y = 0.0
			body_pivot.rotation = Vector3.ZERO


func set_charred(charred: bool) -> void:
	if is_charred == charred:
		return
	is_charred = charred
	if saved_colors.is_empty():
		_collect_materials(body_pivot)
	for item in saved_colors:
		var m: StandardMaterial3D = item["mat"]
		if charred:
			m.albedo_color = Color(0.08, 0.07, 0.08, item["alpha"])
		else:
			m.albedo_color = item["orig"]


func remove_deer_mushroom_hat() -> void:
	if hat_pivot and is_instance_valid(hat_pivot):
		hat_pivot.queue_free()
		hat_pivot = null
		hat_shield_ring = null
	has_mushroom_hat = false


func apply_wardrobe(item_ids: Array) -> void:
	## Equips/unequips all keepsakes onto their tailored anatomical slots on this Chibi3D!
	var want: Dictionary = {}
	for sid in item_ids:
		want[str(sid)] = true
	for it in WardrobeData.ITEMS:
		var iid: String = str(it["id"])
		set_keepsake_equipped(iid, want.has(iid))


func set_keepsake_equipped(item_id: String, equipped: bool) -> void:
	if item_id == "deer_mushroom_hat":
		if equipped:
			equip_deer_mushroom_hat()
		else:
			remove_deer_mushroom_hat()
		return
	if item_id == "milk_tea":
		set_holding_milktea(equipped)
		return

	if not equipped:
		if wardrobe_nodes.has(item_id):
			var old_n: Node3D = wardrobe_nodes[item_id]
			if is_instance_valid(old_n):
				if old_n == shoulder_pelican_node:
					shoulder_pelican_node = null
				if old_n == shoulder_keycap_node:
					shoulder_keycap_node = null
				if old_n.has_meta("extra_node"):
					var extra = old_n.get_meta("extra_node")
					if extra is Node and is_instance_valid(extra):
						extra.queue_free()
				if old_n.has_meta("hip_node"):
					hip_charm_nodes.erase(old_n.get_meta("hip_node"))
				hip_charm_nodes.erase(old_n)
				old_n.queue_free()
			wardrobe_nodes.erase(item_id)
		return

	if wardrobe_nodes.has(item_id) and is_instance_valid(wardrobe_nodes[item_id]):
		return
	if body_pivot == null or head_node == null:
		return
	if saved_colors.is_empty():
		_collect_materials(body_pivot)

	var holder := Node3D.new()
	holder.name = "Wardrobe_" + item_id
	holder.add_to_group("wardrobe_item")

	match item_id:
		"swan_necklace":
			# Rose-gold pink crystal swan pendant resting flush against the upper chest!
			holder.position = Vector3(0.0, 0.912, 0.222)
			holder.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
			body_pivot.add_child(holder)
			var m := Keepsake3D.create_static_model("swan_necklace", true)
			m.scale = Vector3.ONE * 0.38
			holder.add_child(m)
			# Delicate rose-gold collar chain wrapping cleanly around the chibi neck!
			var chain_m := _mat(Color(0.96, 0.72, 0.62), 0.16, 0.88)
			var col_ring := MeshInstance3D.new()
			var ctm := TorusMesh.new()
			ctm.inner_radius = 0.165; ctm.outer_radius = 0.180; ctm.rings = 22; ctm.ring_segments = 6
			col_ring.mesh = ctm; col_ring.material_override = chain_m
			col_ring.position = Vector3(0.0, 0.138, -0.189)
			col_ring.rotation_degrees = Vector3(24.0, 0.0, 0.0)
			holder.add_child(col_ring)

		"earbuds_case":
			# Clips glowing earbuds case onto right hip + puts pearl wireless earbuds in BOTH ears!
			body_pivot.add_child(holder)
			var pod := Keepsake3D.create_static_model("earbuds_case", true)
			pod.position = Vector3(0.285, 0.56, 0.11)
			pod.rotation_degrees = Vector3(0.0, 32.0, -10.0)
			pod.scale = Vector3.ONE * 0.36
			holder.add_child(pod)
			hip_charm_nodes.append(pod)
			holder.set_meta("hip_node", pod)
			var ear_holder := Node3D.new()
			ear_holder.name = "Wardrobe_earbuds_ears"
			ear_holder.add_to_group("wardrobe_item")
			head_node.add_child(ear_holder)
			holder.set_meta("extra_node", ear_holder)
			var bud_w := _mat(Color(0.97, 0.98, 1.0), 0.14, 0.06)
			var bud_tip := _mat(Color(0.32, 0.96, 0.62), 0.2, 0.0, 1.0)
			for side in [-1.0, 1.0]:
				_sphere(ear_holder, Vector3(side * 0.465, -0.045, 0.045), Vector3(0.085, 0.088, 0.082), bud_w, 12, 8)
				_cyl(ear_holder, Vector3(side * 0.478, -0.115, 0.055), 0.022, 0.018, 0.115, bud_w, Vector3.ONE, 10, Vector3(12, 0, -side * 10))
				_sphere(ear_holder, Vector3(side * 0.484, -0.168, 0.068), Vector3(0.026, 0.026, 0.026), bud_tip, 8, 6)

		"guitar_charm":
			# Stylized golden-ochre enamel acoustic guitar slung diagonally across the back (clears head cleanly!)
			holder.position = Vector3(0.04, 0.72, -0.265)
			holder.rotation_degrees = Vector3(-14.0, 180.0, -32.0)
			body_pivot.add_child(holder)
			var g := Keepsake3D.create_static_model("guitar_charm", true)
			g.scale = Vector3.ONE * 0.92
			holder.add_child(g)

		"pelican_pin":
			# Sculpted miniature Cloud Pelican perched clearly on the outer left shoulder!
			holder.position = Vector3(-0.42, 1.07, 0.12)
			holder.rotation_degrees = Vector3(0.0, 18.0, 3.0)
			body_pivot.add_child(holder)
			var pel := Keepsake3D.create_static_model("pelican_pin", true)
			pel.scale = Vector3.ONE * 0.56
			holder.add_child(pel)
			shoulder_pelican_node = holder

		"perler_charm":
			# Authentic Level 5 19x19 iron-fused Perler portrait of TA dangling from left hip!
			holder.position = Vector3(-0.315, 0.56, 0.12)
			holder.rotation_degrees = Vector3(0.0, -26.0, 10.0)
			body_pivot.add_child(holder)
			var partner_var := "girl" if role == "boy" else "boy"
			var per := Keepsake3D.create_static_model("perler_charm", true, partner_var)
			per.scale = Vector3.ONE * 0.36
			holder.add_child(per)
			hip_charm_nodes.append(holder)

		"basque_crown":
			# Chamomile Daisy & Pistachio Basque hairpin clipped snugly beside the right bangs/temple!
			holder.position = Vector3(0.355, 0.095, 0.315)
			holder.rotation_degrees = Vector3(-6.0, 46.0, -14.0)
			head_node.add_child(holder)
			var bq := Keepsake3D.create_static_model("basque_crown", true)
			bq.scale = Vector3.ONE * 0.40
			holder.add_child(bq)

		"keycap_charm":
			# Translucent crystal-heart custom artisan keycap perched proudly on the outer right shoulder!
			holder.position = Vector3(0.41, 1.06, 0.13)
			holder.rotation_degrees = Vector3(4.0, -18.0, -6.0)
			body_pivot.add_child(holder)
			var kc := Keepsake3D.create_static_model("keycap_charm", true)
			kc.scale = Vector3.ONE * 0.42
			holder.add_child(kc)
			shoulder_keycap_node = holder

	wardrobe_nodes[item_id] = holder
	if is_lying:
		holder.visible = false
		if holder.has_meta("extra_node"):
			var ex_n = holder.get_meta("extra_node")
			if ex_n is Node3D and is_instance_valid(ex_n):
				(ex_n as Node3D).visible = false


func _collect_materials(node: Node) -> void:
	for child in node.get_children():
		if child.name == "DeerMushroomHatPivot" or child.is_in_group("wardrobe_item"):
			continue
		if child is MeshInstance3D:
			var mi: MeshInstance3D = child
			if mi.material_override is StandardMaterial3D:
				var mat: StandardMaterial3D = mi.material_override
				saved_colors.append({"mat": mat, "orig": mat.albedo_color, "alpha": mat.albedo_color.a})
		_collect_materials(child)


static func create(p_role: String, apply_saved_wardrobe: bool = true) -> Chibi3D:
	var c := Chibi3D.new()
	c.role = p_role
	c._build()
	if apply_saved_wardrobe:
		c.apply_wardrobe(WardrobeData.get_equipped(p_role))
	return c


func _mat(col: Color, rough: float = 0.84, metallic: float = 0.0, alpha: float = 1.0, use_vcol: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = metallic
	m.vertex_color_use_as_albedo = use_vcol
	if use_vcol:
		m.vertex_color_is_srgb = true
	m.metallic_specular = 0.44 if rough < 0.30 else 0.14
	if rough >= 0.62 and alpha >= 1.0:
		m.rim_enabled = true
		m.rim = 0.14
		m.rim_tint = 0.35
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


func _sphere(parent: Node3D, pos: Vector3, scale_v: Vector3, mat: Material, seg: int = 18, rings: int = 12, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = seg
	sm.rings = rings
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, pos: Vector3, size_v: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size_v
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, scale_v: Vector3 = Vector3.ONE, seg: int = 18, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = seg
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale_v
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _loft_oval(
	parent: Node3D,
	slices: Array,
	mat: Material,
	sides: int = 24,
	cap_bottom: bool = true,
	cap_top: bool = true
) -> MeshInstance3D:
	## Smooth closed-loop oval loft mesh: each slice is [y, rx, rz, z_off, Color]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[Array] = []
	var cols: Array[Color] = []

	for sl in slices:
		var yy: float = sl[0]
		var rx: float = sl[1]
		var rz: float = sl[2]
		var z_off: float = sl[3] if sl.size() > 3 else 0.0
		var c: Color = sl[4] if sl.size() > 4 else Color.WHITE
		cols.append(c)
		var ring: Array[Vector3] = []
		for s in range(sides):
			var a := float(s) / float(sides) * TAU
			ring.append(Vector3(cos(a) * rx, yy, sin(a) * rz + z_off))
		rings.append(ring)

	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var c0 := cols[i]
		var c1 := cols[i + 1]
		for s in range(sides):
			var sn := (s + 1) % sides
			# Outward CCW winding when viewed from outside (+Y up, a from +X toward +Z)
			st.set_color(c0); st.add_vertex(r0[s])
			st.set_color(c0); st.add_vertex(r0[sn])
			st.set_color(c1); st.add_vertex(r1[sn])

			st.set_color(c0); st.add_vertex(r0[s])
			st.set_color(c1); st.add_vertex(r1[sn])
			st.set_color(c1); st.add_vertex(r1[s])

	if cap_bottom and rings.size() >= 2:
		var rb: Array = rings[0]
		var cb := Vector3(0.0, slices[0][0], slices[0][3] if slices[0].size() > 3 else 0.0)
		for s in range(sides):
			var sn := (s + 1) % sides
			st.set_color(cols[0]); st.add_vertex(cb)
			st.set_color(cols[0]); st.add_vertex(rb[sn])
			st.set_color(cols[0]); st.add_vertex(rb[s])

	if cap_top and rings.size() >= 2:
		var rt: Array = rings[rings.size() - 1]
		var last_sl: Array = slices[slices.size() - 1]
		var ct := Vector3(0.0, last_sl[0], last_sl[3] if last_sl.size() > 3 else 0.0)
		var ctop := cols[cols.size() - 1]
		for s in range(sides):
			var sn := (s + 1) % sides
			st.set_color(ctop); st.add_vertex(ct)
			st.set_color(ctop); st.add_vertex(rt[s])
			st.set_color(ctop); st.add_vertex(rt[sn])

	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_open_hoodie_shell(parent: Node3D, slices: Array, mat: Material, arc_segs: int = 22) -> MeshInstance3D:
	## Sculpted open-front zip hoodie shell: wraps smoothly from right front lapel around back to left front lapel,
	## with thickness so the open front edges look plush and tailored rather than paper-thin!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# In Godot (+X right, +Z front), front center is angle PI/2.
	# Leave a neat open V/front gap around PI/2: span from a_start = PI*0.63 around back to a_end = PI*2.37
	var a0 := PI * 0.62
	var a1 := PI * 2.38
	var outer_rows: Array[Array] = []
	var inner_rows: Array[Array] = []
	var cols: Array[Color] = []

	for sl in slices:
		var yy: float = sl[0]
		var rx: float = sl[1]
		var rz: float = sl[2]
		var c: Color = sl[3]
		var gap_narrow: float = sl[4] if sl.size() > 4 else 0.0
		cols.append(c)
		var o_row: Array[Vector3] = []
		var i_row: Array[Vector3] = []
		var cur_a0 := a0 - gap_narrow
		var cur_a1 := a1 + gap_narrow
		for s in range(arc_segs + 1):
			var u := float(s) / float(arc_segs)
			var a := lerpf(cur_a0, cur_a1, u)
			o_row.append(Vector3(cos(a) * rx, yy, sin(a) * rz))
			i_row.append(Vector3(cos(a) * maxf(0.05, rx - 0.032), yy, sin(a) * maxf(0.05, rz - 0.032)))
		outer_rows.append(o_row)
		inner_rows.append(i_row)

	var n_sl := slices.size()
	for i in range(n_sl - 1):
		var c0 := cols[i]
		var c1 := cols[i + 1]
		for s in range(arc_segs):
			var oa: Vector3 = outer_rows[i][s]
			var ob: Vector3 = outer_rows[i][s + 1]
			var oc: Vector3 = outer_rows[i + 1][s + 1]
			var od: Vector3 = outer_rows[i + 1][s]
			st.set_color(c0); st.add_vertex(oa)
			st.set_color(c0); st.add_vertex(ob)
			st.set_color(c1); st.add_vertex(oc)
			st.set_color(c0); st.add_vertex(oa)
			st.set_color(c1); st.add_vertex(oc)
			st.set_color(c1); st.add_vertex(od)

			var ia: Vector3 = inner_rows[i][s]
			var ib: Vector3 = inner_rows[i][s + 1]
			var ic: Vector3 = inner_rows[i + 1][s + 1]
			var id_v: Vector3 = inner_rows[i + 1][s]
			st.set_color(c0); st.add_vertex(ia)
			st.set_color(c1); st.add_vertex(ic)
			st.set_color(c0); st.add_vertex(ib)
			st.set_color(c0); st.add_vertex(ia)
			st.set_color(c1); st.add_vertex(id_v)
			st.set_color(c1); st.add_vertex(ic)

		# Stitch front left & front right plush lapel edges
		for end_idx in [0, arc_segs]:
			var eo0: Vector3 = outer_rows[i][end_idx]
			var ei0: Vector3 = inner_rows[i][end_idx]
			var eo1: Vector3 = outer_rows[i + 1][end_idx]
			var ei1: Vector3 = inner_rows[i + 1][end_idx]
			if end_idx == 0:
				st.set_color(c0); st.add_vertex(ei0); st.set_color(c0); st.add_vertex(eo0); st.set_color(c1); st.add_vertex(eo1)
				st.set_color(c0); st.add_vertex(ei0); st.set_color(c1); st.add_vertex(eo1); st.set_color(c1); st.add_vertex(ei1)
			else:
				st.set_color(c0); st.add_vertex(eo0); st.set_color(c0); st.add_vertex(ei0); st.set_color(c1); st.add_vertex(ei1)
				st.set_color(c0); st.add_vertex(eo0); st.set_color(c1); st.add_vertex(ei1); st.set_color(c1); st.add_vertex(eo1)

	# Bottom & top rim stitch
	for s in range(arc_segs):
		st.set_color(cols[0]); st.add_vertex(inner_rows[0][s])
		st.set_color(cols[0]); st.add_vertex(outer_rows[0][s + 1])
		st.set_color(cols[0]); st.add_vertex(outer_rows[0][s])
		st.set_color(cols[0]); st.add_vertex(inner_rows[0][s])
		st.set_color(cols[0]); st.add_vertex(inner_rows[0][s + 1])
		st.set_color(cols[0]); st.add_vertex(outer_rows[0][s + 1])

		var top_i := n_sl - 1
		st.set_color(cols[top_i]); st.add_vertex(outer_rows[top_i][s])
		st.set_color(cols[top_i]); st.add_vertex(outer_rows[top_i][s + 1])
		st.set_color(cols[top_i]); st.add_vertex(inner_rows[top_i][s + 1])
		st.set_color(cols[top_i]); st.add_vertex(outer_rows[top_i][s])
		st.set_color(cols[top_i]); st.add_vertex(inner_rows[top_i][s + 1])
		st.set_color(cols[top_i]); st.add_vertex(inner_rows[top_i][s])

	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _swept_tube(
	parent: Node3D,
	points: Array[Vector3],
	radii: Array[float],
	mat: Material,
	sides: int = 16,
	cap_ends: bool = true,
	colors: Array[Color] = []
) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var tangs: Array[Vector3] = []
	for i in range(points.size()):
		if i == 0:
			tangs.append((points[1] - points[0]).normalized())
		elif i == points.size() - 1:
			tangs.append((points[i] - points[i - 1]).normalized())
		else:
			tangs.append((points[i + 1] - points[i - 1]).normalized())

	var ref_n := Vector3.FORWARD if abs(tangs[0].dot(Vector3.UP)) > 0.9 else Vector3.UP
	var prev_u := tangs[0].cross(ref_n).normalized()
	var prev_v := prev_u.cross(tangs[0]).normalized()

	var rings: Array[Array] = []
	var ring_cols: Array[Color] = []
	for i in range(points.size()):
		var t := tangs[i]
		var u := (prev_u - t * prev_u.dot(t))
		if u.length() < 0.001:
			u = prev_v.cross(t)
		u = u.normalized()
		var v := t.cross(u).normalized()
		prev_u = u
		prev_v = v

		var r := radii[i]
		ring_cols.append(colors[i] if i < colors.size() else Color.WHITE)
		var ring: Array[Vector3] = []
		for s in range(sides):
			var a := float(s) / float(sides) * TAU
			ring.append(points[i] + (u * cos(a) + v * sin(a)) * r)
		rings.append(ring)

	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var c0 := ring_cols[i]
		var c1 := ring_cols[i + 1]
		for s in range(sides):
			var sn := (s + 1) % sides
			st.set_color(c0); st.add_vertex(r0[s])
			st.set_color(c1); st.add_vertex(r1[s])
			st.set_color(c1); st.add_vertex(r1[sn])

			st.set_color(c0); st.add_vertex(r0[s])
			st.set_color(c1); st.add_vertex(r1[sn])
			st.set_color(c0); st.add_vertex(r0[sn])

	if cap_ends and rings.size() >= 2:
		var p_start: Vector3 = points[0]
		var r_start: Array = rings[0]
		for s in range(sides):
			var sn := (s + 1) % sides
			st.set_color(ring_cols[0]); st.add_vertex(p_start)
			st.set_color(ring_cols[0]); st.add_vertex(r_start[sn])
			st.set_color(ring_cols[0]); st.add_vertex(r_start[s])
		var p_end: Vector3 = points[points.size() - 1]
		var r_end: Array = rings[rings.size() - 1]
		var ce := ring_cols[ring_cols.size() - 1]
		for s in range(sides):
			var sn := (s + 1) % sides
			st.set_color(ce); st.add_vertex(p_end)
			st.set_color(ce); st.add_vertex(r_end[s])
			st.set_color(ce); st.add_vertex(r_end[sn])

	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_star_mesh(parent: Node3D, pos: Vector3, outer_r: float, inner_r: float, depth: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center_f := Vector3(0, 0, depth * 0.5)
	var center_b := Vector3(0, 0, -depth * 0.5)
	var ring: Array[Vector3] = []
	for i in range(10):
		var a := PI * 0.5 + float(i) * PI / 5.0
		var r := outer_r if i % 2 == 0 else inner_r
		ring.append(Vector3(cos(a) * r, sin(a) * r, 0))
	for i in range(10):
		var n := (i + 1) % 10
		st.add_vertex(center_f); st.add_vertex(ring[i]); st.add_vertex(ring[n])
		st.add_vertex(center_b); st.add_vertex(ring[n]); st.add_vertex(ring[i])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)


func _build_chest_leaf_emblem(parent: Node3D, pos: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = Vector3(10,18,-8)
	parent.add_child(holder)
	# Double leaves sewn to the sweater with a contrasting central stitch.
	var thread := _mat(Color("e2e791"),.65)
	var vine := CraftMesh.new()
	for sign_x in [-1.,1.]:
		var h := .059 if sign_x>0 else .028
		var blade := _sphere(holder,Vector3(.034*sign_x,h-.028,.008),Vector3(.055,.094,.024),_mat(Color("71c96c") if sign_x<0 else Color("a5d656")),14,8)
		blade.rotation.z = -sign_x*.88
		vine.tube(Vector3(0,-.031,.02),Vector3(.052*sign_x,h-.014,.02),.006,.002,Color("f2f8bc"),5)
	CraftMesh.put(holder,vine.mesh())
	_swept_tube(holder,[Vector3(-.012,-.068,.014),Vector3(.002,-.026,.018),Vector3(.004,.008,.011)],[.006,.006,.004],thread,6)


func _knit_details(boy: bool) -> void:
	var knit := CraftMesh.new()
	var seam := Color("545b65") if boy else Color("e7c395")
	for i in range(58):
		var a := TAU*i/58.
		var v := Vector3(cos(a),0,sin(a))
		if not boy and v.z>.87:
			continue
		var low := Vector3(0,.508,.006)+v*Vector3(.274 if boy else .294,0,.2 if boy else .213)
		knit.tube(low,low+v*.015+Vector3.UP*.044,.004,.005,seam.darkened(.14),5)
	for d in [-1.,1.]:
		if boy:
			# Curved raglan seams, below both shoulders.
			var a := Vector3(.116*d,1.101,.096)
			for i in range(1,10):
				var t := i/9.
				var b := Vector3(d*(.116+.136*t),1.101-.201*t,.098+.034*sin(t*PI)-.02*t)
				knit.tube(a,b,.005,.005,seam,5)
				a = b
		else:
			knit.tube(Vector3(.112*d,.827,.214),Vector3(.112*d,.782,.225),.012,.011,Color("c18735"))
			knit.tube(Vector3(.167*d,.587,.194),Vector3(.268*d,.716,.123),.012,.013,seam)
	CraftMesh.put(body_pivot,knit.mesh())


func _build_chunky_sneaker(parent: Node3D, is_boy: bool, upper_mat: Material, trim_mat: Material, sole_mat: Material, lace_mat: Material) -> void:
	## Flat-bottomed grounded chibi sneaker sitting flush at leg-local y = -0.50 (world y = 0.0)!
	# 1. Flat-soled rubber outsole (y = -0.50 to -0.455)
	_loft_oval(parent, [
		[-0.500, 0.095, 0.148, 0.036],
		[-0.488, 0.104, 0.158, 0.038],
		[-0.455, 0.102, 0.155, 0.036],
	], sole_mat, 20, true, true)

	# 2. Sculpted sneaker upper vamp & heel counter
	_loft_oval(parent, [
		[-0.458, 0.098, 0.148, 0.034],
		[-0.415, 0.094, 0.136, 0.028],
		[-0.378, 0.076, 0.098, 0.008],
	], upper_mat, 20, false, true)

	# 3. Toe cap: Girl has crisp white canvas-sneaker rubber toe cap; Boy has tonal dark-moss toe bumper!
	_sphere(parent, Vector3(0, -0.440, 0.126), Vector3(0.172, 0.088, 0.125), trim_mat, 16, 10)

	# 4. Padded tongue & 2 neat shoelace bars
	_sphere(parent, Vector3(0, -0.376, 0.052), Vector3(0.105, 0.055, 0.085), trim_mat if not is_boy else upper_mat, 12, 8, Vector3(-22, 0, 0))
	for i in range(3):
		var p := Vector3(0,-.369-.014*i,.109+.022*i)
		_swept_tube(parent,[p+Vector3(-.049,-.009,-.004),p,p+Vector3(.049,-.009,-.004)],[.0065,.007,.0065],lace_mat,6)
	_loft_oval(parent,[[-.471,.105,.157,.037],[-.460,.105,.157,.037]],lace_mat,24,false,false)


func _build_twintail(parent: Node3D, side: float, hair_mat: Material, tie_mat: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(side * 0.34, -0.10, -0.12)
	parent.add_child(pivot)

	# Cute double-bead pastel hair tie
	_sphere(pivot, Vector3(side * 0.045, -0.01, 0.01), Vector3(0.105, 0.095, 0.105), tie_mat, 14, 10)
	_sphere(pivot, Vector3(side * 0.085, 0.015, 0.03), Vector3(0.075, 0.075, 0.075), tie_mat, 12, 8)

	var knot := Vector3(side*.111,.006,.106)
	for i in [-1.,1.]:
		_sphere(pivot,knot+Vector3(i*.045,i*.014,0),Vector3(.098,.071,.034),tie_mat,12,8,Vector3(0,0,i*19))
	_sphere(pivot,knot+Vector3.BACK*.018,Vector3.ONE*.05,_mat(Color("f6bb56"),.38,.45))
	# Graceful S-curved plush twin-tail with soft outward curl at tip
	var pts: Array[Vector3] = []
	var rads: Array[float] = []
	var steps := 12
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var px := side * (0.04 + 0.14 * sin(t * 2.1) + 0.04 * pow(t, 2.2))
		var py := -0.01 - t * 0.44
		var pz := -0.01 - 0.05 * sin(t * PI) + 0.04 * pow(t, 2.0)
		pts.append(Vector3(px, py, pz))
		var r := 0.048 + 0.086 * sin(pow(t, 0.68) * PI)
		rads.append(maxf(0.014, r))
	_swept_tube(pivot, pts, rads, hair_mat, 16, true)
	return pivot


func _build_sculpted_glasses(parent: Node3D, is_boy: bool) -> void:
	var frame_mat: StandardMaterial3D
	var rim_r: float
	if is_boy:
		# Translucent crystal-grey rounded-square frames (boy_chibi.png)
		frame_mat = _mat(Color(0.86, 0.91, 0.96), 0.14, 0.08, 0.78)
		rim_r = 0.0145
	else:
		# Delicate champagne-gold octagonal wire frames (girl_chibi.png)
		frame_mat = _mat(Color(0.88, 0.71, 0.34), 0.22, 0.78)
		rim_r = 0.0115

	for sx_v in [-0.172, 0.172]:
		var sx: float = float(sx_v)
		var side: float = signf(sx)
		var loop_pts: Array[Vector3] = []
		var loop_rads: Array[float] = []
		var segs := 16 if is_boy else 8
		for i in range(segs + 1):
			var a := (float(i) / float(segs)) * TAU + (PI / 8.0 if not is_boy else 0.0)
			var ca := cos(a)
			var sa := sin(a)
			var rx := 0.118
			var ry := 0.092
			var px: float
			var py: float
			if is_boy:
				# Superellipse (rounded square n=3.2)
				px = sx + signf(ca) * pow(absf(ca), 0.58) * rx
				py = 0.012 + signf(sa) * pow(absf(sa), 0.58) * ry
			else:
				# Crisp octagon
				px = sx + ca * rx * 1.06
				py = 0.012 + sa * ry * 1.08
			# Subtle wrap following head curvature
			var pz := 0.446 - absf(px) * 0.065
			loop_pts.append(Vector3(px, py, pz))
			loop_rads.append(rim_r)
		_swept_tube(parent, loop_pts, loop_rads, frame_mat, 10, false)

		# Temple arms reaching cleanly back from outer frame edge to above the ear!
		var outer_x: float = sx + side * 0.116
		var temple_pts: Array[Vector3] = [
			Vector3(outer_x, 0.025, 0.425),
			Vector3(side * 0.36, 0.022, 0.28),
			Vector3(side * 0.435, 0.010, 0.05),
			Vector3(side * 0.430, -0.035, -0.04),
		]
		_swept_tube(parent, temple_pts, [rim_r, rim_r * 0.9, rim_r * 0.85, rim_r * 0.8], frame_mat, 8, true)

	# Arched nose bridge
	_swept_tube(
		parent,
		[Vector3(-0.058, 0.032, 0.444), Vector3(0.0, 0.044, 0.452), Vector3(0.058, 0.032, 0.444)],
		[rim_r, rim_r, rim_r],
		frame_mat, 8, false
	)


func _build_chibi_head_mesh(parent: Node3D, mat: Material, segs: int = 32, rings: int = 24) -> MeshInstance3D:
	## Single continuous sculpted Q-chibi head mesh (smooth baby cheeks & soft chin, ZERO intersecting-sphere double-chin seam!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var grid: Array[Array] = []
	for r in range(rings + 1):
		var v := float(r) / float(rings)
		var theta := lerpf(-PI * 0.5, PI * 0.5, v)
		var ny := sin(theta)
		var cos_t := cos(theta)
		# Smooth Gaussian baby-cheek fullness around lower face (C-infinity continuous -> zero ridge)
		var cheek := exp(-pow((ny + 0.18) / 0.42, 2.0))
		var row: Array[Vector3] = []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var phi := u * TAU
			var nx := cos_t * cos(phi)
			var nz := cos_t * sin(phi)
			var rx := 0.432 + 0.024 * cheek
			var ry := 0.392
			var rz := 0.410 + 0.010 * cheek * maxf(0.0, nz)
			# Slight dainty chin taper at very bottom so jawline feels clean and cute
			if ny < -0.55:
				var chin_t := clampf((-ny - 0.55) / 0.45, 0.0, 1.0)
				rx *= (1.0 - 0.04 * chin_t * chin_t)
				rz *= (1.0 - 0.03 * chin_t * chin_t)
			row.append(Vector3(nx * rx, ny * ry, nz * rz))
		grid.append(row)

	for r in range(rings):
		for s in range(segs):
			var p00: Vector3 = grid[r][s]
			var p10: Vector3 = grid[r][s + 1]
			var p11: Vector3 = grid[r + 1][s + 1]
			var p01: Vector3 = grid[r + 1][s]
			if r > 0:
				st.add_vertex(p00)
				st.add_vertex(p10)
				st.add_vertex(p11)
			if r < rings - 1:
				st.add_vertex(p00)
				st.add_vertex(p11)
				st.add_vertex(p01)

	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build() -> void:
	body_pivot = Node3D.new()
	add_child(body_pivot)

	var skin := _mat(Color(0.98, 0.81, 0.70), 0.72)
	var hair := _mat(Color(.19,.151,.138), .62)
	var eye_mat := _mat(Color(0.10, 0.08, 0.10), 0.08)
	var blush := _mat(Color(0.98, 0.56, 0.62), 0.82)
	var mouth_mat := _mat(Color(0.68, 0.30, 0.33), 0.65)
	var white_mat := _mat(Color(0.94, 0.95, 0.97), 0.80)

	# --- 1. COZY TUCKED CHIBI NECK ---
	_loft_oval(body_pivot, [
		[1.08, 0.105, 0.098, 0.0],
		[1.18, 0.088, 0.085, 0.0],
		[1.26, 0.092, 0.088, 0.0],
	], skin, 16, false, false)

	# --- 2. SCULPTED LEGS, TROUSERS/SOCKS & FLAT-SOLED CHUNKY SNEAKERS ---
	var pant_mat := _mat(Color(0.50, 0.45, 0.31), 0.88)      # Warm khaki-olive chinos (boy_chibi.png)
	var pant_cuff := _mat(Color(0.41, 0.37, 0.25), 0.90)
	var shorts_mat := _mat(Color(0.45, 0.48, 0.54), 0.86)    # Tailored slate-grey shorts (girl_chibi.png)
	var sock_mat := _mat(Color(0.97, 0.97, 0.99), 0.82)

	var boy_shoe := _mat(Color(.28,.445,.364), 0.80)      # Matte forest-olive sneakers
	var boy_trim := _mat(Color(0.21, 0.33, 0.24), 0.82)
	var boy_sole := _mat(Color(0.16, 0.18, 0.17), 0.90)
	var girl_shoe := _mat(Color(0.40, 0.57, 0.76), 0.76)     # Slate-blue canvas sneakers
	var girl_sole := _mat(Color(0.96, 0.96, 0.98), 0.80)

	for side_idx in range(2):
		var sx := -0.128 if side_idx == 0 else 0.128
		var leg := Node3D.new()
		leg.position = Vector3(sx, 0.50, 0.0)
		body_pivot.add_child(leg)
		if side_idx == 0:
			leg_l = leg
		else:
			leg_r = leg

		if role == "boy":
			# Tapered relaxed chinos with subtle knee fullness & ankle cuff fold
			_loft_oval(leg, [
				[0.04, 0.118, 0.114, 0.0],
				[-0.12, 0.116, 0.112, 0.008],
				[-0.26, 0.108, 0.106, 0.006],
				[-0.34, 0.098, 0.098, 0.004],
			], pant_mat, 18, true, true)
			# Rolled chino cuff resting neatly over sneaker tongue
			_loft_oval(leg, [
				[-0.372, 0.104, 0.104, 0.006],
				[-0.330, 0.106, 0.106, 0.006],
			], pant_cuff, 18, true, true)
			_build_chunky_sneaker(leg, true, boy_shoe, boy_trim, boy_sole, _mat(Color("d5b789")))
		else:
			# Tailored shorts leg cuff overlapping hip yoke seamlessly (zero horizontal gap!)
			_loft_oval(leg, [
				[0.07, 0.124, 0.120, 0.0],
				[-0.085, 0.130, 0.124, 0.004],
				[-0.115, 0.126, 0.120, 0.004],
			], shorts_mat, 18, true, true)
			# Smooth softly-tapered chibi leg
			_loft_oval(leg, [
				[-0.09, 0.082, 0.082, 0.004],
				[-0.20, 0.076, 0.076, 0.004],
				[-0.30, 0.068, 0.068, 0.004],
				[-0.38, 0.066, 0.066, 0.004],
			], skin, 16, false, false)
			# Crisp ribbed white crew sock with subtle slate-blue top stripe
			_loft_oval(leg, [
				[-0.385, 0.074, 0.074, 0.005],
				[-0.280, 0.076, 0.076, 0.005],
			], sock_mat, 16, true, true)
			_loft_oval(leg, [
				[-0.295, 0.077, 0.077, 0.005],
				[-0.282, 0.077, 0.077, 0.005],
			], girl_shoe, 16, false, false)
			_build_chunky_sneaker(leg, false, girl_shoe, white_mat, girl_sole, white_mat)

	# --- 3. COHESIVE SCULPTED TORSO & GARMENTS ---
	if role == "boy":
		var shirt := _mat(Color(.205,.242,.306), .92)
		var rib := _mat(Color(0.15, 0.16, 0.19), 0.90)

		# Hip/pelvis bridge so legs never show a gap during stride
		_loft_oval(body_pivot, [
			[0.45, 0.235, 0.165, 0.0],
			[0.54, 0.255, 0.180, 0.0],
		], pant_mat, 20, true, true)

		# Ribbed sweatshirt waistband hem (slight gather)
		_loft_oval(body_pivot, [
			[0.50, 0.268, 0.192, 0.004],
			[0.56, 0.286, 0.206, 0.005],
		], rib, 24, true, false)

		# Seamless lofted cozy oversized crewneck sweatshirt (soft A-line drape -> sloped shoulders!)
		_loft_oval(body_pivot, [
			[0.555, 0.292, 0.212, 0.006],
			[0.650, 0.306, 0.224, 0.010],
			[0.800, 0.294, 0.214, 0.008],
			[0.950, 0.262, 0.192, 0.004],
			[1.065, 0.208, 0.158, 0.000],
			[1.125, 0.138, 0.118, 0.000],
		], shirt, 26, false, true)

		# Snug ribbed crewneck collar ring
		_loft_oval(body_pivot, [
			[1.110, 0.146, 0.126, 0.002],
			[1.155, 0.122, 0.110, 0.002],
		], rib, 22, false, true)

		# Cute sculpted tilted green leaf embroidery on left chest!
		_build_chest_leaf_emblem(body_pivot, Vector3(.112,.91,.193))
	else:
		# Tailored shorts hip yoke overlapping legs cleanly (slim & neat, zero seam!)
		_loft_oval(body_pivot, [
			[0.42, 0.244, 0.172, 0.0],
			[0.56, 0.256, 0.182, 0.0],
		], shorts_mat, 22, true, true)

		# Inner crisp white collared blouse + vertical pinstripes + tiny buttons
		_loft_oval(body_pivot, [
			[0.53, 0.248, 0.176, 0.004],
			[0.78, 0.246, 0.178, 0.006],
			[1.02, 0.205, 0.150, 0.002],
			[1.12, 0.128, 0.112, 0.000],
		], white_mat, 22, false, true)

		var stripe_mat := _mat(Color(0.56, 0.60, 0.68), 0.85)
		for sx_st in [-0.075, -0.038, 0.038, 0.075]:
			_box(body_pivot, Vector3(sx_st, 0.80, 0.178), Vector3(0.008, 0.44, 0.012), stripe_mat, Vector3(-4, 0, 0))
		var btn_mat := _mat(Color(0.26, 0.28, 0.34), 0.55)
		for by in [0.96, 0.83, 0.70]:
			_sphere(body_pivot, Vector3(0.0, by, 0.186), Vector3(0.026, 0.026, 0.020), btn_mat, 10, 6)

		# Folded pointed white blouse collar flaps
		for side in [-1.0, 1.0]:
			_box(body_pivot, Vector3(side * 0.058, 1.095, 0.128), Vector3(0.088, 0.068, 0.026), white_mat, Vector3(18, -side * 18, side * 26))

		# V-cord necklace + gleaming 3D golden 5-pointed star pendant!
		var cord_mat := _mat(Color(0.24, 0.18, 0.16), 0.85)
		var gold_star := _mat(Color(0.98, 0.80, 0.28), 0.24, 0.62)
		_swept_tube(
			body_pivot,
			[Vector3(-0.062, 1.08, 0.135), Vector3(0.0, 0.93, 0.194), Vector3(0.062, 1.08, 0.135)],
			[0.008, 0.008, 0.008],
			cord_mat, 8, false
		)
		_build_star_mesh(body_pivot, Vector3(0.0, 0.915, 0.202), 0.056, 0.025, 0.024, gold_star)

		# Open-Front Plush Gradient Zip Hoodie (sRGB pastel sky-blue -> warm butter-cream!)
		var grad_hoodie_mat := _mat(Color.WHITE, 0.88, 0.0, 1.0, true)
		var c_blue := Color(0.48, 0.74, 0.94)
		var c_mid := Color(0.72, 0.85, 0.90)
		var c_cream := Color(0.95, 0.88, 0.72)
		var c_cream_rib := Color(0.88, 0.80, 0.64)

		_build_open_hoodie_shell(body_pivot, [
			[0.505, 0.288, 0.210, c_cream_rib, -0.04],
			[0.560, 0.312, 0.228, c_cream, -0.02],
			[0.680, 0.318, 0.232, c_cream, 0.00],
			[0.800, 0.302, 0.218, c_mid, 0.02],
			[0.940, 0.268, 0.194, c_blue, 0.05],
			[1.060, 0.212, 0.158, c_blue, 0.10],
			[1.125, 0.145, 0.122, c_blue, 0.14],
		], grad_hoodie_mat, 24)

		# Cozy plush back hood & front drawstring cords (girl_chibi.png)
		var hood_blue := _mat(c_blue, 0.88)
		_sphere(body_pivot, Vector3(0, 1.07, -0.155), Vector3(0.38, 0.20, 0.22), hood_blue, 16, 10, Vector3(-14, 0, 0))
		for side in [-1.0, 1.0]:
			_swept_tube(
				body_pivot,
				[
					Vector3(side * 0.095, 1.07, 0.148),
					Vector3(side * 0.108, 0.94, 0.196),
					Vector3(side * 0.112, 0.81, 0.208),
				],
				[0.011, 0.011, 0.012],
				white_mat, 8, true
			)

	_knit_details(role == "boy")

	# --- 4. NATURAL SLOPED PUFF SLEEVES & PROPORTIONED CHIBI HANDS ---
	var boy_sleeve := _mat(Color(.205,.242,.306), .92)
	var boy_cuff := _mat(Color(0.15, 0.16, 0.19), 0.90)
	var girl_sleeve_grad := _mat(Color.WHITE, 0.88, 0.0, 1.0, true)
	var girl_shoulder_blue := _mat(Color(0.48, 0.74, 0.94), 0.88)
	var girl_cuff := _mat(Color(0.90, 0.82, 0.66), 0.90)

	for side_idx in range(2):
		var side := -1.0 if side_idx == 0 else 1.0
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.202, 1.028, 0.0)
		body_pivot.add_child(arm)
		if side_idx == 0:
			arm_l = arm
		else:
			arm_r = arm

		# Seamless rounded shoulder cap blending sleeve smoothly into sloped torso!
		_sphere(arm, Vector3(side * 0.012, 0.0, 0.0), Vector3(0.158, 0.158, 0.154), boy_sleeve if role == "boy" else girl_shoulder_blue, 14, 10)

		# Natural ~21-degree A-line outward slope + cozy lower-forearm puff + slight forward poise
		var arm_pts: Array[Vector3] = []
		var arm_rads: Array[float] = []
		var arm_cols: Array[Color] = []
		var seg_n := 9
		for i in range(seg_n + 1):
			var t := float(i) / float(seg_n)
			var ax := side * (0.015 + 0.140 * pow(t, 0.92))
			var ay := -0.355 * t
			var az := 0.032 * sin(t * PI * 0.85) + 0.018 * t
			arm_pts.append(Vector3(ax, ay, az))
			var r_prof := 0.074 + 0.030 * sin(pow(t, 0.75) * PI * 0.94)
			arm_rads.append(r_prof)
			if role == "girl":
				var g_t := clampf((t - 0.34) / 0.46, 0.0, 1.0)
				arm_cols.append(Color(0.48, 0.74, 0.94).lerp(Color(0.95, 0.88, 0.72), g_t))
			else:
				arm_cols.append(Color.WHITE)

		_swept_tube(
			arm, arm_pts, arm_rads,
			boy_sleeve if role == "boy" else girl_sleeve_grad,
			16, true, arm_cols
		)

		var wrist: Vector3 = arm_pts[seg_n]
		var wrist_dir := (arm_pts[seg_n] - arm_pts[seg_n - 1]).normalized()
		var cuff_pos := wrist + wrist_dir * 0.022
		_cyl(
			arm, cuff_pos, 0.076, 0.070, 0.048,
			boy_cuff if role == "boy" else girl_cuff,
			Vector3.ONE, 16, Vector3(-6, 0, side * 21.0)
		)

		# Delicate chibi mitten hand + thumb (proportioned cleanly, slightly tucked inward)
		var hand_pos := wrist + wrist_dir * 0.072 + Vector3(-side * 0.008, 0, 0.008)
		_sphere(arm, hand_pos, Vector3(0.112, 0.122, 0.098), skin, 14, 10, Vector3(-8, 0, side * 14.0))
		_sphere(arm, hand_pos + Vector3(-side * 0.046, 0.015, 0.034), Vector3(0.048, 0.062, 0.046), skin, 10, 8)

	# --- 5. HARMONIOUS CHIBI HEAD (y = 1.485), LAYERED FLUFFY HAIR & EYEWEAR ---
	head_node = Node3D.new()
	head_node.position = Vector3(0, 1.485, 0.01)
	body_pivot.add_child(head_node)

	# Single continuous sculpted chibi head (smooth mochi cheeks, zero double-chin crease!)
	_build_chibi_head_mesh(head_node, skin, 32, 24)
	_sphere(head_node, Vector3(-0.435, -0.04, -0.01), Vector3(0.125, 0.165, 0.110), skin)
	_sphere(head_node, Vector3(0.435, -0.04, -0.01), Vector3(0.125, 0.165, 0.110), skin)

	# Expressive glossy eyes with dual catchlights + rosy blush + animated smile/blink/emotion rig
	var open_mouth_mat := _mat(Color(0.86, 0.36, 0.42), 0.48)
	for side in [-1.0, 1.0]:
		var ex: float = side * 0.165
		var ep := Node3D.new()
		ep.position = Vector3(ex, 0.012, 0.388)
		head_node.add_child(ep)
		_sphere(ep, Vector3.ZERO, Vector3(0.098, 0.128, 0.050), eye_mat)
		_sphere(ep, Vector3(0.020, 0.031, 0.022), Vector3(0.032, 0.036, 0.018), white_mat)
		_sphere(ep, Vector3(-0.018, -0.034, 0.020), Vector3(0.016, 0.018, 0.014), white_mat)
		eye_pivots.append(ep)

		var arc := _swept_tube(
			head_node,
			[Vector3(ex - 0.066, -0.004, 0.394), Vector3(ex, 0.038, 0.406), Vector3(ex + 0.066, -0.004, 0.394)],
			[0.013, 0.016, 0.013],
			eye_mat, 8, true
		)
		arc.visible = false
		happy_eye_arcs.append(arc)

		var bl := _sphere(head_node, Vector3(side * 0.256, -0.088, 0.352), Vector3(0.118, 0.056, 0.028), blush)
		blush_nodes.append(bl)

	mouth_smile_node = _swept_tube(
		head_node,
		[Vector3(-.074,-.134,.385),Vector3(-.04,-.154,.394),Vector3(0,-.161,.395),Vector3(.04,-.154,.394),Vector3(.074,-.134,.385)],
		[.009,.012,.013,.012,.009],
		mouth_mat, 10, true
	)
	mouth_open_node = _sphere(head_node, Vector3(0.0, -0.148, 0.394), Vector3(0.064, 0.056, 0.028), open_mouth_mat, 12, 8)
	mouth_open_node.visible = false

	# Plush layered cranium hair cap + warm crown sheen
	_sphere(head_node, Vector3(0, 0.115, -0.045), Vector3(0.966, 0.874, 0.938), hair, 22, 16)
	_sphere(head_node, Vector3(0, 0.02, -0.10), Vector3(0.946, 0.805, 0.862), hair, 18, 12)

	# Layered nape and directional locks visible from the chase camera.
	var lock := _mat(Color("392923"),.63)
	for i in range(11):
		var angle := (i-5)*.263
		var v := Vector3(sin(angle),0,-cos(angle))
		var drift := Vector3(-v.z,0,v.x)*sin(2.+i*1.4)
		_swept_tube(head_node,[
			v*.178+Vector3(0,.449,-.055),v*.354+Vector3(0,.304,-.071)+drift*.038,
			v*.411+Vector3(0,.076,-.084)+drift*.032,v*.39+Vector3(0,-.09,-.09),
			v*.312+Vector3(0,-.232+.033*cos(i*2.),-.108)+drift*.066
		],[.068,.088,.089,.079,.014],lock if i%4==1 else hair,10)
	if role == "boy":
		# Tousled crown volume + cute subtle top cowlick tufts (boy_chibi.png)
		_swept_tube(
			head_node,
			[Vector3(-0.04, 0.48, -0.02), Vector3(0.02, 0.545, 0.02), Vector3(0.10, 0.56, 0.04)],
			[0.065, 0.048, 0.012],
			hair, 10, true
		)
		_swept_tube(
			head_node,
			[Vector3(-0.06, 0.47, -0.06), Vector3(-0.14, 0.525, -0.04), Vector3(-0.20, 0.52, -0.02)],
			[0.055, 0.038, 0.010],
			hair, 10, true
		)

		# Asymmetric layered wispy bangs + side temple tufts framing the glasses!
		for bang_cfg in [
			[-0.28, 0.11, -0.05, 0.092],
			[-0.14, 0.13, 0.03, 0.098],
			[0.01, 0.12, -0.02, 0.102],
			[0.15, 0.13, 0.04, 0.096],
			[0.28, 0.11, -0.04, 0.090],
		]:
			var bx: float = bang_cfg[0]
			var tip_y: float = bang_cfg[1]
			var sweep_x: float = bang_cfg[2]
			var r_base: float = bang_cfg[3]
			_swept_tube(
				head_node,
				[
					Vector3(bx * 0.76, 0.37, 0.17),
					Vector3(bx * 0.92 + sweep_x * 0.3, 0.29, 0.31),
					Vector3(bx + sweep_x * 0.7, 0.20, 0.385),
					Vector3(bx + sweep_x, tip_y, 0.402),
				],
				[r_base, r_base * 0.92, r_base * 0.58, 0.012],
				hair, 12, true
			)

		# Sideburns / temple tufts in front of ears
		for side in [-1.0, 1.0]:
			_swept_tube(
				head_node,
				[
					Vector3(side * 0.36, 0.22, 0.18),
					Vector3(side * 0.425, 0.09, 0.15),
					Vector3(side * 0.435, -0.03, 0.12),
				],
				[0.075, 0.058, 0.014],
				hair, 10, true
			)
			# Expressive arched eyebrows (pivoted for pout/surprise animations!)
			var brow_piv := Node3D.new()
			brow_piv.position = Vector3(side * 0.17, 0.138, 0.405)
			head_node.add_child(brow_piv)
			_swept_tube(
				brow_piv,
				[
					Vector3(-side * 0.07, -0.006, 0.0),
					Vector3(0.0, 0.008, 0.003),
					Vector3(side * 0.07, -0.008, -0.013),
				],
				[0.015, 0.018, 0.013],
				hair, 8, true
			)
			brow_nodes.append(brow_piv)
			brow_base_ys.append(0.138)

		_build_sculpted_glasses(head_node, true)
	else:
		# Center-parted airy curtain bangs + soft cheek-framing side-locks (girl_chibi.png)
		for side in [-1.0, 1.0]:
			var s_f: float = float(side)
			var fb_pts: Array[Vector3] = []
			var fb_rads: Array[float] = []
			for i in range(9):
				var t := float(i) / 8.0
				var px: float = s_f * (0.025 + 0.385 * sin(t * 1.48))
				var py: float = 0.39 - t * 0.46
				var pz: float = 0.25 + 0.125 * sin(t * PI * 0.92) - t * 0.07
				fb_pts.append(Vector3(px, py, pz))
				fb_rads.append(0.068 + 0.056 * sin(t * PI * 0.88))
			_swept_tube(head_node, fb_pts, fb_rads, hair, 14, true)

			# Delicate cheek-framing side-lock (鬓角) sweeping softly past ear & cheek
			_swept_tube(
				head_node,
				[
					Vector3(s_f * 0.36, 0.10, 0.22),
					Vector3(s_f * 0.405, -0.05, 0.22),
					Vector3(s_f * 0.385, -0.20, 0.20),
					Vector3(s_f * 0.345, -0.29, 0.18),
				],
				[0.064, 0.056, 0.036, 0.010],
				hair, 12, true
			)

			# Delicate arched eyebrows (pivoted for pout/surprise animations!)
			var brow_piv := Node3D.new()
			brow_piv.position = Vector3(s_f * 0.172, 0.136, 0.402)
			head_node.add_child(brow_piv)
			_swept_tube(
				brow_piv,
				[
					Vector3(-s_f * 0.067, -0.004, 0.0),
					Vector3(0.0, 0.009, 0.003),
					Vector3(s_f * 0.066, -0.008, -0.012),
				],
				[0.011, 0.013, 0.010],
				hair, 8, true
			)
			brow_nodes.append(brow_piv)
			brow_base_ys.append(0.136)

		var tie_mat := _mat(Color(.39,.65,.85), 0.72)
		twin_l = _build_twintail(head_node, -1.0, hair, tie_mat)
		twin_r = _build_twintail(head_node, 1.0, hair, tie_mat)
		_build_sculpted_glasses(head_node, false)


func _update_hat_and_spicy_fx(delta: float, activity: float) -> void:
	var dt := minf(delta, 0.05)
	if hat_pivot and is_instance_valid(hat_pivot):
		var t_now := Time.get_ticks_msec() * 0.001
		# Subtle plush spring sway while keeping the beanie cuff firmly hugging the head!
		var target_x := sin(t_now * 7.2) * 0.032 * activity
		var target_z := cos(t_now * 6.0) * 0.042 * activity
		hat_wobble_vel.x += ((target_x - hat_wobble.x) * 84.0 - hat_wobble_vel.x * 10.5) * dt
		hat_wobble_vel.y += ((target_z - hat_wobble.y) * 84.0 - hat_wobble_vel.y * 10.5) * dt
		hat_wobble += hat_wobble_vel * dt
		hat_pivot.rotation.x = clampf(hat_wobble.x, -0.14, 0.14)
		hat_pivot.rotation.z = clampf(hat_wobble.y, -0.16, 0.16)
		if hat_shield_ring and hat_shield_ring.visible:
			hat_shield_ring.rotation.y += dt * 1.65
			hat_shield_ring.position.y = sin(t_now * 4.2) * 0.04

	# Animate playful shoulder pelican/keycap bob & swaying waist keepsake charms!
	var t_acc := Time.get_ticks_msec() * 0.001
	if shoulder_pelican_node and is_instance_valid(shoulder_pelican_node):
		shoulder_pelican_node.position.y = 1.05 + sin(t_acc * 4.8) * 0.022 * (0.4 + activity * 0.8)
		shoulder_pelican_node.rotation.z = 0.07 + sin(t_acc * 3.4) * 0.08 * (0.5 + activity * 0.6)
	if shoulder_keycap_node and is_instance_valid(shoulder_keycap_node):
		shoulder_keycap_node.position.y = 1.06 + cos(t_acc * 4.4) * 0.018 * (0.35 + activity * 0.7)
		shoulder_keycap_node.rotation.z = -0.105 + cos(t_acc * 3.1) * 0.06 * (0.4 + activity * 0.6)
	for hn in hip_charm_nodes:
		if is_instance_valid(hn):
			hn.rotation.x = sin(t_acc * 6.0) * 0.14 * activity

	if spicy_overheat_time > 0.0:
		spicy_overheat_time = maxf(0.0, spicy_overheat_time - dt)
		spicy_puff_cd -= dt
		if spicy_puff_cd <= 0.0 and head_node:
			spicy_puff_cd = 0.09
			var puff := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.14
			sm.height = 0.26
			sm.radial_segments = 8
			sm.rings = 6
			puff.mesh = sm
			var is_flame := randf() < 0.42
			var pm := StandardMaterial3D.new()
			pm.albedo_color = Color(1.0, 0.42, 0.14, 0.88) if is_flame else Color(0.98, 0.94, 0.90, 0.78)
			pm.emission_enabled = true
			pm.emission = Color(1.0, 0.36, 0.10) if is_flame else Color(0.95, 0.82, 0.72)
			pm.emission_energy_multiplier = 1.45 if is_flame else 0.35
			pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			puff.material_override = pm
			puff.position = Vector3(randf_range(-0.16, 0.16), 0.56, randf_range(-0.10, 0.10))
			head_node.add_child(puff)
			spicy_puffs.append({"node": puff, "vel": Vector3(randf_range(-0.45, 0.45), randf_range(1.5, 2.5), randf_range(-0.45, 0.45)), "t": 0.0})
		if spicy_overheat_time <= 0.0:
			_apply_spicy_tint()

	for i in range(spicy_puffs.size() - 1, -1, -1):
		var pf: Dictionary = spicy_puffs[i]
		var n: MeshInstance3D = pf["node"]
		pf["t"] = float(pf["t"]) + dt
		var u: float = float(pf["t"]) / 0.58
		if not is_instance_valid(n) or u >= 1.0:
			if is_instance_valid(n):
				n.queue_free()
			spicy_puffs.remove_at(i)
		else:
			n.position += (pf["vel"] as Vector3) * dt
			n.scale = Vector3.ONE * lerpf(0.75, 1.85, u)
			var mat: StandardMaterial3D = n.material_override
			if mat:
				mat.albedo_color.a = (1.0 - u) * 0.82


func _update_facial_life(delta: float, is_walking: bool, is_airborne: bool) -> void:
	var dt := minf(delta, 0.05)
	if happy_expr_time > 0.0:
		happy_expr_time = maxf(0.0, happy_expr_time - dt)

	# Organic eye blink rhythm (with occasional cute double-blink!)
	var blink_y := 1.0
	if blink_phase >= 0.0:
		blink_phase += dt / 0.13
		if blink_phase >= 1.0:
			if double_blink_pending:
				double_blink_pending = false
				blink_phase = 0.0
			else:
				blink_phase = -1.0
				blink_timer = randf_range(2.4, 5.0)
		else:
			blink_y = maxf(0.08, 1.0 - 0.92 * sin(blink_phase * PI))
	else:
		blink_timer -= dt
		if blink_timer <= 0.0:
			blink_phase = 0.0
			double_blink_pending = randf() < 0.18

	var is_joy := (celebrate_time > 0.0) or (happy_expr_time > 0.0)
	var is_surprised := (spicy_overheat_time > 0.0) or (stun_time > 0.0) or is_pelican_trapped
	var is_angry := angry_time > 0.0
	if is_lying:
		blink_y = 0.08
		is_joy = false

	for ei in range(eye_pivots.size()):
		var ep: Node3D = eye_pivots[ei]
		if is_instance_valid(ep):
			ep.visible = not is_joy
			if not is_joy:
				if is_surprised:
					ep.scale = Vector3(1.12, 1.14 * blink_y, 1.0)
				else:
					ep.scale = Vector3(1.0, blink_y, 1.0)
	for arc in happy_eye_arcs:
		if is_instance_valid(arc):
			arc.visible = is_joy

	for bl in blush_nodes:
		if is_instance_valid(bl):
			var base_b := Vector3(0.118, 0.056, 0.028)
			var tgt_b := base_b * (Vector3(1.22, 1.15, 1.0) if is_joy else (Vector3(1.16, 1.10, 1.0) if is_angry else Vector3.ONE))
			bl.scale = bl.scale.lerp(tgt_b, minf(1.0, dt * 10.0))

	if is_instance_valid(mouth_smile_node) and is_instance_valid(mouth_open_node):
		if is_joy or is_surprised:
			mouth_smile_node.visible = false
			mouth_open_node.visible = true
			var m_sc := Vector3(1.06, 0.92, 1.0) if is_joy else Vector3(0.92, 1.22, 1.0)
			mouth_open_node.scale = Vector3(0.064, 0.056, 0.028) * m_sc
		else:
			mouth_smile_node.visible = not is_angry
			mouth_open_node.visible = is_angry
			if is_angry:
				mouth_open_node.scale = Vector3(0.058, 0.036, 0.028)

	for bi in range(brow_nodes.size()):
		var bp: Node3D = brow_nodes[bi]
		if is_instance_valid(bp):
			var side := -1.0 if bi == 0 else 1.0
			var tgt_rot := side * 0.28 if is_angry else (-side * 0.14 if is_surprised else 0.0)
			var tgt_y := brow_base_ys[bi] + (0.024 if is_surprised else (-0.012 if is_angry else 0.0))
			bp.rotation.z = lerpf(bp.rotation.z, tgt_rot, minf(1.0, dt * 14.0))
			bp.position.y = lerpf(bp.position.y, tgt_y, minf(1.0, dt * 14.0))

	# Subtle idle chest breathing + snappy jump/land squash-and-stretch!
	if is_airborne and not _was_airborne and not is_swimming and not is_falling_pose:
		_anim_squash = Vector3(0.92, 1.12, 0.92)
	elif not is_airborne and _was_airborne and not is_swimming and not is_falling_pose:
		_anim_squash = Vector3(1.14, 0.86, 1.14)
	_was_airborne = is_airborne

	var idle_br := 1.0 + (sin(Time.get_ticks_msec() * 0.0022) * 0.012 if not is_walking and not is_airborne else 0.0)
	var tgt_sq := Vector3(2.0 - idle_br, idle_br, 2.0 - idle_br)
	_anim_squash = _anim_squash.lerp(tgt_sq, minf(1.0, dt * 13.0))
	if body_pivot and is_instance_valid(body_pivot):
		body_pivot.scale = _anim_squash


func update_anim(is_walking: bool, is_airborne: bool, delta: float) -> void:
	_update_hat_and_spicy_fx(delta, 1.35 if (is_swimming or is_walking or is_airborne) else 0.25)
	_update_facial_life(delta, is_walking, is_airborne)

	if is_swimming:
		var spd := maxf(0.28, swim_speed_norm)
		if swim_dash_time > 0.0:
			swim_dash_time = maxf(0.0, swim_dash_time - delta)
			spd = maxf(spd, 1.65)
		walk_time += delta * lerpf(5.2, 13.5, clampf(spd, 0.0, 1.5))

		if attack_time > 0.0:
			attack_time = maxf(0.0, attack_time - delta)
			var atk_t := 1.0 - (attack_time / 0.26)
			var swing := sin(atk_t * PI)
			body_pivot.rotation.x = lerpf(body_pivot.rotation.x, 0.34, minf(1.0, delta * 12.0))
			body_pivot.position.y = lerpf(body_pivot.position.y, -0.34, minf(1.0, delta * 12.0))
			arm_l.rotation.x = -1.65 * swing - 0.5
			arm_r.rotation.x = -1.65 * swing - 0.5
			arm_l.rotation.z = -0.78 * (1.0 - swing * 0.5)
			arm_r.rotation.z = 0.78 * (1.0 - swing * 0.5)
			head_node.rotation.x = -0.28
			return

		if is_airborne:
			if is_geyser_flying:
				# High heroic geyser soar over the Taiji copper divider!
				body_pivot.rotation.x = lerpf(body_pivot.rotation.x, 0.22, minf(1.0, delta * 10.0))
				body_pivot.position.y = lerpf(body_pivot.position.y, 0.0, minf(1.0, delta * 10.0))
				arm_l.rotation.x = -2.05 + sin(walk_time * 1.1) * 0.25
				arm_r.rotation.x = -2.05 - sin(walk_time * 1.1) * 0.25
				arm_l.rotation.z = -0.55
				arm_r.rotation.z = 0.55
				leg_l.rotation.x = 0.42 + sin(walk_time * 1.3) * 0.30
				leg_r.rotation.x = 0.42 - sin(walk_time * 1.3) * 0.30
				head_node.rotation.x = lerpf(head_node.rotation.x, -0.16, minf(1.0, delta * 10.0))
			else:
				# Crisp UPRIGHT bouncy chibi jump (NOT a lunging belly-flop!)
				body_pivot.rotation.x = lerpf(body_pivot.rotation.x, -0.04, minf(1.0, delta * 15.0))
				body_pivot.rotation.z = lerpf(body_pivot.rotation.z, 0.0, minf(1.0, delta * 14.0))
				body_pivot.position.y = lerpf(body_pivot.position.y, 0.0, minf(1.0, delta * 15.0))
				arm_l.rotation.x = lerpf(arm_l.rotation.x, -0.72, minf(1.0, delta * 15.0))
				arm_r.rotation.x = lerpf(arm_r.rotation.x, -0.72, minf(1.0, delta * 15.0))
				arm_l.rotation.z = lerpf(arm_l.rotation.z, -0.64, minf(1.0, delta * 15.0))
				arm_r.rotation.z = lerpf(arm_r.rotation.z, 0.64, minf(1.0, delta * 15.0))
				leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.56, minf(1.0, delta * 15.0))
				leg_r.rotation.x = lerpf(leg_r.rotation.x, -0.44, minf(1.0, delta * 15.0))
				head_node.rotation.x = lerpf(head_node.rotation.x, 0.0, minf(1.0, delta * 15.0))
			head_node.rotation.z = sin(walk_time * 2.5) * 0.14 if spicy_overheat_time > 0.0 else 0.0
			if twin_l and twin_r:
				twin_l.rotation.z = 0.28 + sin(walk_time) * 0.14
				twin_r.rotation.z = -0.28 - sin(walk_time) * 0.14
			return

		# Adorable buoyant doggy-paddle / breaststroke in bubbling hotpot broth!
		var pitch := lerpf(0.14, 0.42, clampf(swim_speed_norm, 0.0, 1.0))
		body_pivot.rotation.x = lerpf(body_pivot.rotation.x, pitch, minf(1.0, delta * 9.0))
		body_pivot.rotation.z = lerpf(body_pivot.rotation.z, sin(walk_time * 0.5) * 0.08 * spd, minf(1.0, delta * 8.0))
		body_pivot.position.y = lerpf(body_pivot.position.y, -0.36 + sin(walk_time * 0.85) * 0.055, minf(1.0, delta * 10.0))

		# Rhythmic breaststroke sweep + cute kick
		var stroke := sin(walk_time)
		var stroke_c := cos(walk_time)
		arm_l.rotation.x = -1.15 + stroke * 0.72
		arm_r.rotation.x = -1.15 - stroke * 0.72
		arm_l.rotation.z = -0.42 - maxf(0.0, stroke_c) * 0.55
		arm_r.rotation.z = 0.42 + maxf(0.0, -stroke_c) * 0.55
		leg_l.rotation.x = 0.38 + sin(walk_time * 1.25) * 0.52
		leg_r.rotation.x = 0.38 - sin(walk_time * 1.25) * 0.52
		# Keep adorable chibi face lifted above the broth looking forward!
		head_node.rotation.x = lerpf(head_node.rotation.x, -pitch * 0.62, minf(1.0, delta * 10.0))
		head_node.rotation.z = sin(walk_time * 2.8) * 0.18 if spicy_overheat_time > 0.0 else (sin(walk_time * 0.5) * 0.05)
		if twin_l and twin_r:
			twin_l.rotation.z = 0.24 + sin(walk_time) * 0.16
			twin_r.rotation.z = -0.24 - sin(walk_time) * 0.16
		return

	if is_pelican_trapped:
		walk_time += delta * 15.0
		arm_l.rotation.x = -2.55 + sin(walk_time) * 0.45
		arm_l.rotation.z = -0.35 + cos(walk_time * 1.3) * 0.25
		arm_r.rotation.x = -2.65 - sin(walk_time) * 0.55
		arm_r.rotation.z = 0.45 + sin(walk_time * 1.4) * 0.30
		head_node.rotation.y = sin(walk_time * 0.65) * 0.32
		head_node.rotation.z = sin(walk_time * 0.9) * 0.14
		if twin_l and twin_r:
			twin_l.rotation.z = 0.35 + sin(walk_time * 1.1) * 0.24
			twin_r.rotation.z = -0.35 - sin(walk_time * 1.1) * 0.24
		return

	if is_falling_pose:
		walk_time += delta * 13.5
		if stun_time > 0.0:
			stun_time = maxf(0.0, stun_time - delta)
			# Dizzy flat starfish cartwheel on the rushing water!
			body_pivot.rotation.z += delta * 15.5
			body_pivot.rotation.x = sin(walk_time * 1.5) * 0.24
			body_pivot.rotation.y = cos(walk_time * 1.3) * 0.28
			arm_l.rotation.x = -2.2 + sin(walk_time * 2.2) * 0.65
			arm_r.rotation.x = -2.2 - sin(walk_time * 2.2) * 0.65
			arm_l.rotation.z = -1.05
			arm_r.rotation.z = 1.05
			leg_l.rotation.x = sin(walk_time * 2.0) * 0.55
			leg_r.rotation.x = -sin(walk_time * 2.0) * 0.55
		else:
			# Belly-down prone water-slide pose (head forward down waterfall, belly on water, back toward camera!)
			var dive_t := (fall_dive_amount + 1.0) * 0.5
			# Slight chest-up arch when braking, flat aerodynamic tuck when diving
			var target_arch := lerpf(-0.22, 0.14, dive_t)
			# Bank roll around lengthwise body axis (+Y) & gentle nose steer around dorsal axis (+Z)
			var target_bank_y := -fall_bank_amount * 0.42
			var target_steer_z := -fall_bank_amount * 0.24
			body_pivot.rotation.x = lerpf(body_pivot.rotation.x, target_arch, minf(1.0, delta * 10.0))
			body_pivot.rotation.y = lerp_angle(body_pivot.rotation.y, target_bank_y, minf(1.0, delta * 10.0))
			body_pivot.rotation.z = lerp_angle(body_pivot.rotation.z, target_steer_z, minf(1.0, delta * 10.0))
			# Prone Superman/penguin arms: stretched forward-out when gliding/braking, swept sleekly back when diving!
			var arm_spread := lerpf(1.15, 0.24, dive_t)
			var arm_pitch := lerpf(-2.45, 0.35, dive_t)
			arm_l.rotation.x = lerpf(arm_l.rotation.x, arm_pitch + sin(walk_time) * 0.12, minf(1.0, delta * 12.0))
			arm_r.rotation.x = lerpf(arm_r.rotation.x, arm_pitch - sin(walk_time) * 0.12, minf(1.0, delta * 12.0))
			arm_l.rotation.z = lerpf(arm_l.rotation.z, -arm_spread, minf(1.0, delta * 12.0))
			arm_r.rotation.z = lerpf(arm_r.rotation.z, arm_spread, minf(1.0, delta * 12.0))
			# Playful flutter-kicking legs trailing behind in the waterfall!
			var kick_amp := lerpf(0.28, 0.16, dive_t)
			leg_l.rotation.x = -0.15 + sin(walk_time * 1.4) * kick_amp
			leg_r.rotation.x = -0.15 - sin(walk_time * 1.4) * kick_amp
			# Lift head backward (-X) so character looks forward down the waterfall toward the Pelican!
			head_node.rotation.x = lerpf(head_node.rotation.x, lerpf(-0.72, -0.48, dive_t), minf(1.0, delta * 10.0))
			head_node.rotation.y = lerp_angle(head_node.rotation.y, fall_bank_amount * 0.22, minf(1.0, delta * 8.0))
			head_node.rotation.z = 0.0
		if twin_l and twin_r:
			# Hair twintails stream back along the water rushing past!
			twin_l.rotation.z = 0.48 + sin(walk_time * 1.4) * 0.16
			twin_r.rotation.z = -0.48 - sin(walk_time * 1.4) * 0.16
		return

	# Reset head X pitch when returning to normal standing/walking animations
	if head_node:
		head_node.rotation.x = move_toward(head_node.rotation.x, 0.0, delta * 10.0)

	if celebrate_time > 0.0:
		celebrate_time = maxf(0.0, celebrate_time - delta)
		walk_time += delta * 12.0
		var hop := absf(sin(walk_time))
		body_pivot.position.y = (-0.30 if is_sitting else 0.0) + hop * 0.22
		arm_l.rotation.x = -2.35 + sin(walk_time) * 0.32
		arm_r.rotation.x = (-0.64 + sin(walk_time) * 0.12) if held_milktea != null else (-2.35 - sin(walk_time) * 0.32)
		arm_l.rotation.z = -0.18
		arm_r.rotation.z = 0.18
		head_node.rotation.y = lerp_angle(head_node.rotation.y, head_target_yaw, min(1.0, delta * 10.0))
		return

	if is_sitting:
		walk_time += delta * 2.2
		leg_l.rotation = Vector3(-1.38, 0.0, 0.0)
		leg_r.rotation = Vector3(-1.38, 0.0, 0.0)
		if angry_time > 0.0:
			angry_time = maxf(0.0, angry_time - delta)
			var ang_p := 1.0 - (angry_time / 0.48)
			var hop := absf(sin(ang_p * TAU))
			body_pivot.position.y = -0.30 + hop * 0.24
			arm_l.rotation.x = -0.75 + sin(ang_p * 18.0) * 0.45
			arm_r.rotation.x = -0.75 - sin(ang_p * 18.0) * 0.45
			head_node.rotation.z = sin(ang_p * 24.0) * 0.14
		else:
			arm_l.rotation.x = -0.22 + sin(walk_time) * 0.04
			arm_r.rotation.x = -0.62 if held_milktea != null else (-0.22 - sin(walk_time) * 0.04)
			body_pivot.position.y = -0.30
			head_node.rotation.z = move_toward(head_node.rotation.z, 0.0, delta * 8.0)
		head_node.rotation.y = lerp_angle(head_node.rotation.y, head_target_yaw, min(1.0, delta * 10.0))
		return

	if is_squatting:
		walk_time += delta * 2.6
		var sb := sin(walk_time) * 0.015
		body_pivot.position.y = -0.38 + sb
		body_pivot.rotation = Vector3(0.24 + sin(walk_time) * 0.02, 0.0, 0.0)
		leg_l.rotation = Vector3(-1.05, -0.68, 0.0)
		leg_r.rotation = Vector3(-1.05, 0.68, 0.0)
		arm_l.rotation = Vector3(-0.46 + sb, 0.0, 0.14)
		arm_r.rotation = Vector3(-0.58 if held_milktea != null else (-0.46 + sb), 0.0, -0.14)
		head_node.rotation.x = -0.22
		head_node.rotation.z = move_toward(head_node.rotation.z, 0.0, delta * 8.0)
		head_node.rotation.y = lerp_angle(head_node.rotation.y, head_target_yaw, min(1.0, delta * 10.0))
		return

	if is_lying:
		walk_time += delta * 1.9
		var breath := sin(walk_time) * 0.018
		body_pivot.position.y = 0.22 + breath
		body_pivot.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		leg_l.rotation = Vector3(0.06, 0.0, -0.05)
		leg_r.rotation = Vector3(0.06, 0.0, 0.05)
		arm_l.rotation = Vector3(-0.08, 0.0, -0.24)
		arm_r.rotation = Vector3(-0.52 if held_milktea != null else -0.08, 0.0, 0.24)
		head_node.rotation = Vector3(0.0, 0.0, sin(walk_time * 0.5) * 0.04)
		return

	if attack_time > 0.0:
		attack_time = maxf(0.0, attack_time - delta)
		var atk_t := 1.0 - (attack_time / 0.26)
		var swing := sin(atk_t * PI)
		arm_r.rotation.x = -1.85 * swing
		arm_l.rotation.x = 0.45 * swing
		body_pivot.rotation.x = 0.16 * swing
		return
	body_pivot.rotation.x = move_toward(body_pivot.rotation.x, 0.0, delta * 10.0)
	leg_l.rotation.y = move_toward(leg_l.rotation.y, 0.0, delta * 10.0)
	leg_r.rotation.y = move_toward(leg_r.rotation.y, 0.0, delta * 10.0)
	leg_l.rotation.z = move_toward(leg_l.rotation.z, 0.0, delta * 10.0)
	leg_r.rotation.z = move_toward(leg_r.rotation.z, 0.0, delta * 10.0)

	if is_airborne:
		leg_l.rotation.x = 0.52
		leg_r.rotation.x = -0.42
		arm_l.rotation.x = -0.88
		arm_r.rotation.x = -0.88
		arm_l.rotation.z = -0.22
		arm_r.rotation.z = 0.22
		body_pivot.position.y = 0.0
		return

	if is_walking:
		walk_time += delta * 11.5
		var s := sin(walk_time)
		leg_l.rotation.x = s * 0.64
		leg_r.rotation.x = -s * 0.64
		arm_l.rotation.x = -s * 0.54
		arm_r.rotation.x = -0.62 if held_milktea != null else (s * 0.54)
		arm_l.rotation.z = move_toward(arm_l.rotation.z, 0.0, delta * 8.0)
		arm_r.rotation.z = move_toward(arm_r.rotation.z, 0.0, delta * 8.0)
		body_pivot.position.y = abs(cos(walk_time)) * 0.08
		head_node.rotation.z = sin(walk_time) * 0.038
		if twin_l and twin_r:
			twin_l.rotation.z = 0.06 + sin(walk_time) * 0.14
			twin_r.rotation.z = -0.06 - sin(walk_time) * 0.14
	else:
		walk_time += delta * 2.5
		leg_l.rotation.x = move_toward(leg_l.rotation.x, 0.0, delta * 8.0)
		leg_r.rotation.x = move_toward(leg_r.rotation.x, 0.0, delta * 8.0)
		if wave_side == -1:
			arm_l.rotation.x = -2.42
			arm_l.rotation.z = -0.28 + sin(walk_time * 2.6) * 0.30
			arm_r.rotation.x = -0.50 if held_milktea != null else move_toward(arm_r.rotation.x, 0.0, delta * 8.0)
			arm_r.rotation.z = move_toward(arm_r.rotation.z, 0.0, delta * 8.0)
		elif wave_side == 1:
			if held_milktea != null:
				arm_l.rotation.x = -2.42
				arm_l.rotation.z = -0.28 + sin(walk_time * 2.6) * 0.30
				arm_r.rotation.x = -0.50
				arm_r.rotation.z = move_toward(arm_r.rotation.z, 0.0, delta * 8.0)
			else:
				arm_r.rotation.x = -2.42
				arm_r.rotation.z = 0.28 + sin(walk_time * 2.6) * 0.30
				arm_l.rotation.x = move_toward(arm_l.rotation.x, 0.0, delta * 8.0)
				arm_l.rotation.z = move_toward(arm_l.rotation.z, 0.0, delta * 8.0)
		else:
			arm_l.rotation.x = move_toward(arm_l.rotation.x, 0.0, delta * 8.0)
			arm_r.rotation.x = -0.50 if held_milktea != null else move_toward(arm_r.rotation.x, 0.0, delta * 8.0)
			arm_l.rotation.z = move_toward(arm_l.rotation.z, 0.0, delta * 8.0)
			arm_r.rotation.z = move_toward(arm_r.rotation.z, 0.0, delta * 8.0)
		body_pivot.position.y = sin(walk_time) * 0.025
		head_node.rotation.z = 0.0
		if twin_l and twin_r:
			twin_l.rotation.z = 0.04 + sin(walk_time) * 0.04
			twin_r.rotation.z = -0.04 - sin(walk_time) * 0.04
