extends RefCounted
class_name DessertModels3D

const FruitCut := preload("res://scripts/FruitCut3D.gd")

## Procedural 3D Dessert & Drink Factory for Level 6 (微光甜品夜 · 五件套手作晚餐).
## v3 Boutique Craft Polish:
##  1. 唐沫「清柠」: Luminous refreshing translucent citrus-gold jasmine tea + crisp ice + full-height
##     custom-placed fresh lime slices + clean spaced "唐 沫 / TANMORT TEA" branding!
##  2. 唐沫「馥苏」: Deep ruby perilla-peach tea flush-aligned seamlessly with thick creamy-ivory
##     cheese foam (zero air gap, exact inner cup taper match!) + clean spaced Tangmo logo!
##  3. 芒果薄脆白玉绵绵冰: Petal-fluted white ceramic bowl + bottom-up fluffy snow + custom Mango,
##     Cornflakes & White Mochi!
##  4. 红心芭乐芒果双拼绵绵冰: Fine-ribbed cream ceramic bowl + bottom-up fluffy snow + custom
##     Red-Heart Guava, Mango, glossy ruby Hawthorn cubes (小块山楂) & sculpted fresh Mint sprigs!
##  5. 开心果巴斯克蛋糕: Photo-accurate non-lava Pistachio Basque wedge + custom sculpted 14-petal
##     Chamomile Daisy with gracefully arched serrated botanical leaf & pistachio crumbs!


static func _mat(
	col: Color,
	rough: float = 0.48,
	metal: float = 0.0,
	emit_col: Color = Color.BLACK,
	emit_e: float = 0.0,
	alpha: float = 1.0,
	clearcoat: float = 0.0
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.36 if rough < 0.45 else 0.18
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	if clearcoat > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = clearcoat
		m.clearcoat_roughness = 0.14
	return m


static func _sphere(parent: Node3D, pos: Vector3, scale_v: Vector3, mat: Material, seg: int = 14, rings: int = 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5; sm.height = 1.0; sm.radial_segments = seg; sm.rings = rings
	mi.mesh = sm; mi.material_override = mat
	mi.position = pos; mi.scale = scale_v
	parent.add_child(mi)
	return mi


static func _box(parent: Node3D, pos: Vector3, size_v: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = CraftMesh.rounded(size_v,.009)
	mi.material_override = mat
	mi.position = pos; mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node3D, pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material, seg: int = 20, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r; cm.bottom_radius = bot_r; cm.height = h; cm.radial_segments = seg
	mi.mesh = cm; mi.material_override = mat
	mi.position = pos; mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _torus(parent: Node3D, pos: Vector3, inner_r: float, outer_r: float, mat: Material, rings: int = 24, segs: int = 8, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r; tm.outer_radius = outer_r; tm.rings = rings; tm.ring_segments = segs
	mi.mesh = tm; mi.material_override = mat
	mi.position = pos; mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _build_fluted_bowl_mesh(profile_ry: Array[Vector2], flute_count: int, flute_amp: float, segs: int = 48) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for p in profile_ry:
		var r_base: float = p.x
		var y: float = p.y
		var row: Array[Vector3] = []
		var flute_w := smoothstep(0.05, 0.24, y) * (1.0 - smoothstep(0.28, 0.34, y) * 0.25)
		for s in range(segs):
			var a := float(s) / float(segs) * TAU
			var wave := 0.5 + 0.5 * cos(a * float(flute_count))
			var rr := r_base + (wave - 0.5) * 2.0 * flute_amp * flute_w if r_base > 0.04 else r_base
			row.append(Vector3(cos(a) * rr, y, sin(a) * rr))
		rows.append(row)

	for r_i in range(rows.size() - 1):
		var r0: Array = rows[r_i]
		var r1: Array = rows[r_i + 1]
		for s in range(segs):
			var ns := (s + 1) % segs
			var a: Vector3 = r0[s]
			var b: Vector3 = r0[ns]
			var c: Vector3 = r1[ns]
			var d: Vector3 = r1[s]
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)
	st.generate_normals()
	return st.commit()


static func cup_inner_radius_at_y(y: float) -> float:
	## Exact mathematical inner radius of the Tangmo cold cup at any local Y in [0.02, 0.54]!
	if y <= 0.11:
		var u := clampf((y - 0.02) / 0.09, 0.0, 1.0)
		return lerpf(0.161, 0.171, u)
	var u2 := clampf((y - 0.11) / 0.43, 0.0, 1.0)
	return lerpf(0.177, 0.237, u2)


static func _add_tangmo_cup_body(cup_part: Node3D, ink_col: Color) -> void:
	## Authentic Tangmo (唐沫) stepped clear cold drink cup with refined spaced front branding!
	var cup_glass := _mat(Color(0.96, 0.98, 1.0), 0.07, 0.04, Color.BLACK, 0.0, 0.18, 0.88)
	var rim_glass := _mat(Color(0.97, 0.99, 1.0), 0.09, 0.04, Color.BLACK, 0.0, 0.46, 0.82)

	# Lower stepped foot (y: 0.00 -> 0.11)
	_cyl(cup_part, Vector3(0, 0.055, 0), 0.178, 0.168, 0.11, cup_glass, 48)
	_cyl(cup_part, Vector3(0, 0.010, 0), 0.168, 0.164, 0.020, rim_glass, 40)
	# Upper tapered wall (y: 0.11 -> 0.54)
	_cyl(cup_part, Vector3(0, 0.325, 0), 0.246, 0.184, 0.43, cup_glass, 48)
	# Crisp flared drinking lip
	_torus(cup_part, Vector3(0, 0.538, 0), 0.238, 0.264, rim_glass, 44, 10)

	# Printed front cup branding ("唐 沫" with generous elegant breathing room above "TANMORT TEA"!)
	var brand_cn := Label3D.new()
	brand_cn.text = "唐 沫"
	brand_cn.font_size = 33
	brand_cn.pixel_size = 0.0023
	brand_cn.modulate = ink_col
	brand_cn.outline_size = 0
	brand_cn.position = Vector3(0.0, 0.304, 0.226)
	brand_cn.rotation_degrees = Vector3(-8.2, 0.0, 0.0)
	cup_part.add_child(brand_cn)

	var brand_en := Label3D.new()
	brand_en.text = "TANMORT TEA"
	brand_en.font_size = 11
	brand_en.pixel_size = 0.00195
	brand_en.modulate = ink_col
	brand_en.outline_size = 0
	brand_en.position = Vector3(0.0, 0.222, 0.214)
	brand_en.rotation_degrees = Vector3(-8.2, 0.0, 0.0)
	cup_part.add_child(brand_en)


static func _build_curved_serrated_leaf_mesh(length: float, max_w: float, arch: float) -> ArrayMesh:
	## Refined graceful botanical leaf with smooth organic taper, subtle fine serrated margin & soft V-fold!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slices := 18
	var spine: Array[Vector3] = []
	var left_e: Array[Vector3] = []
	var right_e: Array[Vector3] = []

	for i in range(slices + 1):
		var u := float(i) / float(slices)
		# Sleek natural pointed leaf silhouette (narrow base -> graceful mid-belly -> crisp pointed apex)
		var env := sin(pow(u, 0.78) * PI)
		var serr := 1.0 + 0.045 * sin(u * PI * 9.0) * sin(u * PI)
		var w := max_w * env * serr
		var z := u * length
		var y_arch := sin(u * PI) * arch - u * u * arch * 0.45
		var v_cup := w * 0.14
		spine.append(Vector3(0.0, y_arch, z))
		left_e.append(Vector3(-w, y_arch + v_cup, z))
		right_e.append(Vector3(w, y_arch + v_cup, z))

	for i in range(slices):
		st.add_vertex(spine[i]); st.add_vertex(spine[i + 1]); st.add_vertex(left_e[i + 1])
		st.add_vertex(spine[i]); st.add_vertex(left_e[i + 1]); st.add_vertex(left_e[i])
		st.add_vertex(spine[i]); st.add_vertex(right_e[i]); st.add_vertex(right_e[i + 1])
		st.add_vertex(spine[i]); st.add_vertex(right_e[i + 1]); st.add_vertex(spine[i + 1])

	st.index()
	st.generate_normals()
	return st.commit()


static func make_lime_slice(radius: float = 0.095) -> Node3D:
	## Fresh sliced perfume lime round: crisp dark emerald peel + bright white pith + vibrant lime pulp!
	var g := Node3D.new()
	var peel_mat := _mat(Color(0.14, 0.50, 0.16), 0.30, 0.0, Color.BLACK, 0.0, 1.0, 0.40)
	var pith_mat := _mat(Color(0.96, 0.98, 0.88), 0.46)
	var pulp_mat := _mat(Color(0.74, 0.94, 0.30), 0.18, 0.0, Color(0.58, 0.80, 0.18), 0.14, 0.95, 0.55)

	_cyl(g, Vector3.ZERO, radius, radius, 0.022, peel_mat, 20)
	_cyl(g, Vector3.ZERO, radius * 0.86, radius * 0.86, 0.025, pith_mat, 20)
	_cyl(g, Vector3.ZERO, radius * 0.76, radius * 0.76, 0.027, pulp_mat, 20)
	for k in range(4):
		_box(g, Vector3.ZERO, Vector3(radius * 1.48, 0.029, 0.008), pith_mat, Vector3(0.0, float(k) * 45.0, 0.0))
	_cyl(g, Vector3.ZERO, radius * 0.12, radius * 0.12, 0.030, pith_mat, 10)
	return g


## ============================================================================
## Refined Custom-Placement Topping Builders (for Player-Controlled Crafting!)
## ============================================================================
# The ice is built from overlapping ellipsoids. Intersect their upper surfaces in bowl
# coordinates so preview, click, keyboard and plated versions agree from any angle.
static func ice_hit(layers: Array, origin: Vector3, direction: Vector3, lift: float) -> Variant:
	var best := INF
	for layer: Node3D in layers:
		for mound: MeshInstance3D in layer.get_children():
			var center := layer.transform * mound.position + Vector3.UP * lift
			var radii := layer.scale * mound.scale * .5
			var o := (origin - center) / radii
			var d := direction / radii
			var a := d.length_squared()
			var b := o.dot(d)
			var disc := b * b - a * (o.length_squared() - 1.0)
			if disc < 0.0:
				continue
			var t := (-b - sqrt(disc)) / a
			if t >= 0.0 and t < best and origin.y + t * direction.y >= center.y:
				best = t
	return null if best == INF else origin + direction * best


static func rest_on_ice(layers: Array, pos: Vector3, lift: float) -> Vector3:
	var hit: Variant = ice_hit(layers, Vector3(pos.x, 1, pos.z), Vector3.DOWN, lift)
	return pos if hit == null else hit


static func make_mango_chunk(cut: int) -> Node3D:
	return FruitCut.piece(false, cut)


static func make_guava_slice(cut: int) -> Node3D:
	return FruitCut.piece(true, cut)


static func guava_rotation(pos: Vector3, cut: int) -> Vector3:
	var radial := Vector2(pos.x, pos.z)
	var outward := rad_to_deg(atan2(pos.x, pos.z)) if radial.length() > .065 else 0.0
	var slope := 16.0 + 105.0*radial.length()
	return Vector3(slope, outward + (cut%3-1)*13., 6.0 if cut%2 else -4.0)


static func make_hawthorn_cube(sz: float = 0.044) -> Node3D:
	## Refined dainty glossy ruby-crimson hawthorn jelly / candied hawthorn cubes (晶莹小块山楂)!
	var holder := Node3D.new()
	var haw_a := _mat(Color(0.76, 0.10, 0.14), 0.12, 0.02, Color(0.54, 0.05, 0.08), 0.12, 0.95, 0.90)
	var haw_b := _mat(Color(0.84, 0.16, 0.18), 0.14, 0.02, Color(0.60, 0.08, 0.10), 0.10, 0.95, 0.85)
	# Pair of dainty glossy diced hawthorn cubes nestled closely together
	_box(holder, Vector3(-0.011, sz * 0.36, -0.007), Vector3(sz, sz * 0.78, sz * 0.92), haw_a, Vector3(8, 18, -10))
	_box(holder, Vector3(0.018, sz * 0.30, 0.011), Vector3(sz * 0.84, sz * 0.72, sz * 0.84), haw_b, Vector3(-12, -24, 14))
	return holder


static func make_mint_sprig() -> Node3D:
	## Single petite sculpted curved serrated emerald mint leaf garnish (dainty, realistic proportion)!
	var holder := Node3D.new()
	var stem_mat := _mat(Color(0.24, 0.56, 0.18), 0.46)
	var leaf_mat := _mat(Color(0.22, 0.64, 0.24), 0.34, 0.0, Color(0.10, 0.34, 0.10), 0.06, 1.0, 0.30)
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var vein_mat := _mat(Color(0.38, 0.76, 0.34), 0.42)

	# Tiny delicate petiole stem
	_cyl(holder, Vector3(0.0, 0.008, -0.002), 0.0028, 0.0036, 0.018, stem_mat, 8, Vector3(16.0, 0.0, 0.0))

	# Single petite gracefully arched mint leaf with delicate midrib vein
	var leaf_piv := Node3D.new()
	leaf_piv.position = Vector3(0.0, 0.015, 0.0)
	leaf_piv.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
	holder.add_child(leaf_piv)

	var mi := MeshInstance3D.new()
	mi.mesh = _build_curved_serrated_leaf_mesh(0.056, 0.020, 0.010)
	mi.material_override = leaf_mat
	leaf_piv.add_child(mi)
	_box(leaf_piv, Vector3(0.0, 0.006, 0.024), Vector3(0.0022, 0.0018, 0.036), vein_mat, Vector3(-4.0, 0.0, 0.0))
	return holder


static func make_cornflake_cluster() -> Node3D:
	var holder := Node3D.new()
	var flake_a := _mat(Color(0.88, 0.62, 0.22), 0.58)
	var flake_b := _mat(Color(0.76, 0.48, 0.15), 0.64)
	for cfg in [
		[Vector3(-0.028, 0.008, -0.018), Vector3(22, 35, -18), flake_a],
		[Vector3(0.026, 0.016, 0.014), Vector3(-26, 115, 24), flake_b],
		[Vector3(0.004, 0.024, -0.022), Vector3(14, 72, 32), flake_a],
	]:
		var fl := _sphere(holder, cfg[0], Vector3(0.112, 0.018, 0.078), cfg[2], 8, 5)
		fl.rotation_degrees = cfg[1]
	return holder


static func make_mochi_ball() -> Node3D:
	var holder := Node3D.new()
	var mochi_mat := _mat(Color(0.98, 0.96, 0.92), 0.14, 0.02, Color.BLACK, 0.0, 1.0, 0.85)
	_sphere(holder, Vector3.ZERO, Vector3(0.120, 0.108, 0.120), mochi_mat, 18, 10)
	return holder


static func make_chamomile_daisy() -> Node3D:
	## Boutique sculpted 14-petal chamomile daisy + gracefully arched serrated green leaf!
	var holder := Node3D.new()
	var petal_mat := _mat(Color(0.99, 0.99, 0.97), 0.32, 0.0, Color(0.92, 0.92, 0.88), 0.06)
	var center_mat := _mat(Color(0.96, 0.78, 0.10), 0.52, 0.0, Color(0.82, 0.62, 0.06), 0.10)
	var leaf_mat := _mat(Color(0.20, 0.52, 0.14), 0.36, 0.0, Color(0.08, 0.24, 0.05), 0.06, 1.0, 0.24)
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var vein_mat := _mat(Color(0.36, 0.66, 0.24), 0.45)

	# Gracefully rising pointed botanical leaf nestled organically behind the white daisy petals!
	var leaf_holder := Node3D.new()
	leaf_holder.position = Vector3(0.004, 0.008, -0.018)
	leaf_holder.rotation_degrees = Vector3(-44.0, 184.0, 0.0)
	holder.add_child(leaf_holder)
	var lmi := MeshInstance3D.new()
	lmi.mesh = _build_curved_serrated_leaf_mesh(0.142, 0.044, 0.016)
	lmi.material_override = leaf_mat
	leaf_holder.add_child(lmi)
	# Delicate central vein strictly inside the leaf length
	_box(leaf_holder, Vector3(0.0, 0.012, 0.056), Vector3(0.004, 0.003, 0.088), vein_mat, Vector3(-2.0, 0.0, 0.0))

	# Plump textured golden chamomile pollen dome + 14 delicate radiating white petals
	var flower := Node3D.new()
	flower.position = Vector3(0.0, 0.016, 0.010)
	flower.rotation_degrees = Vector3(12.0, 0.0, 0.0)
	holder.add_child(flower)
	_sphere(flower, Vector3(0, 0.016, 0), Vector3(0.054, 0.042, 0.054), center_mat, 16, 8)
	for k in range(14):
		var a := float(k) / 14.0 * TAU
		var pt := _sphere(flower, Vector3(cos(a) * 0.055, 0.002, sin(a) * 0.055), Vector3(0.058, 0.009, 0.019), petal_mat, 8, 5)
		pt.rotation.y = -a
		pt.rotation.z = -0.16
	return holder


static func make_pistachio_crumb_cluster() -> Node3D:
	var holder := Node3D.new()
	var nut_bright := _mat(Color(0.78, 0.82, 0.22), 0.44)
	var nut_skin := _mat(Color(0.48, 0.32, 0.15), 0.58)
	var nut_pale := _mat(Color(0.90, 0.86, 0.48), 0.48)
	_sphere(holder, Vector3(0.0, 0.012, 0.0), Vector3(0.034, 0.024, 0.028), nut_bright, 8, 5)
	_sphere(holder, Vector3(0.024, 0.010, 0.012), Vector3(0.026, 0.020, 0.022), nut_skin, 7, 5)
	_sphere(holder, Vector3(-0.022, 0.009, 0.016), Vector3(0.024, 0.018, 0.020), nut_pale, 7, 5)
	return holder


## ============================================================================
## 1. 唐沫 · 清柠 (Bright Refreshing Translucent Citrus-Gold Tea + Full-Cup Custom Limes!)
## ============================================================================
static func build_qingning_tea(include_default_limes: bool = false) -> Dictionary:
	var root := Node3D.new()
	var cup_part := Node3D.new()
	root.add_child(cup_part)
	_add_tangmo_cup_body(cup_part, Color(0.18, 0.14, 0.06, 0.92))

	# Fresh sunlit luminous lemon-honey citrus green-gold tea (crystal clean cup bottom!)
	var tea_mat := _mat(Color(0.96, 0.93, 0.34), 0.10, 0.0, Color(0.84, 0.88, 0.22), 0.24, 0.78, 0.78)
	var tea_part := Node3D.new()
	tea_part.position = Vector3(0, 0.020, 0)
	root.add_child(tea_part)
	# Exact cup inner taper match: lower foot (0.02..0.11) + upper body (0.11..0.505)
	_cyl(tea_part, Vector3(0, 0.045, 0), 0.171, 0.161, 0.090, tea_mat, 40)
	_cyl(tea_part, Vector3(0, 0.288, 0), 0.231, 0.177, 0.396, tea_mat, 40)

	# Sparkling crystal ice cubes floating near top of Qingning tea
	var ice_mat := _mat(Color(0.96, 0.99, 1.0), 0.05, 0.04, Color(0.86, 0.96, 0.98), 0.12, 0.62, 0.94)
	var ice_part := Node3D.new()
	root.add_child(ice_part)
	for ic in [
		[Vector3(-0.07, 0.48, 0.06), Vector3(18, 28, 14), 0.082],
		[Vector3(0.08, 0.49, -0.02), Vector3(-20, 44, 10), 0.086],
		[Vector3(0.02, 0.50, 0.09), Vector3(12, -24, 22), 0.078],
		[Vector3(-0.04, 0.46, -0.09), Vector3(-16, 15, -24), 0.082],
		[Vector3(0.11, 0.45, 0.06), Vector3(24, -18, 12), 0.075],
	]:
		_box(ice_part, ic[0], Vector3.ONE * float(ic[2]), ice_mat, ic[1])

	var custom_limes := Node3D.new()
	root.add_child(custom_limes)
	if include_default_limes:
		for lcfg in [
			[Vector3(-0.04, 0.506, 0.04), Vector3(6, 15, -8), 0.082],
			[Vector3(0.06, 0.502, -0.04), Vector3(-8, -22, 10), 0.080],
			[Vector3(-0.095, 0.365, 0.135), Vector3(98.5, -35, 0), 0.078],
			[Vector3(0.078, 0.195, 0.122), Vector3(98.5, 32, 0), 0.078],
		]:
			var ls := make_lime_slice(float(lcfg[2]))
			ls.position = lcfg[0]
			ls.rotation_degrees = lcfg[1]
			custom_limes.add_child(ls)

	var rim_glass := _mat(Color(0.98, 0.99, 1.0), 0.08, 0.04, Color.BLACK, 0.0, 0.32, 0.85)
	var seal_part := Node3D.new()
	root.add_child(seal_part)
	_cyl(seal_part, Vector3(0, 0.546, 0), 0.252, 0.252, 0.008, rim_glass, 28)

	return {
		"root": root,
		"parts": {
			"cup": cup_part,
			"tea": tea_part,
			"ice": ice_part,
			"custom_limes": custom_limes,
			"seal_lid": seal_part,
		},
	}


## ============================================================================
## 2. 唐沫 · 馥苏 (Zero-Gap Seamlessly Aligned Ruby Perilla-Peach Tea + Ivory Cheese Foam!)
## ============================================================================
static func build_fusu_tea() -> Dictionary:
	var root := Node3D.new()
	var cup_part := Node3D.new()
	root.add_child(cup_part)
	_add_tangmo_cup_body(cup_part, Color(0.14, 0.04, 0.06, 0.94))

	# Rich deep ruby-berry perilla-peach tea body: 100% OPAQUE (zero alpha Z-fighting!)
	# Spans cleanly from y = 0.020 to EXACT SEAM_Y = 0.398 with 48 smooth radial segments!
	const SEAM_Y := 0.398
	var perilla_mat := _mat(Color(0.68, 0.12, 0.23), 0.16, 0.0, Color(0.32, 0.04, 0.09), 0.12, 1.0, 0.55)
	var perilla_deep := _mat(Color(0.54, 0.07, 0.16), 0.18, 0.0, Color(0.24, 0.02, 0.06), 0.10, 1.0, 0.48)
	var tea_part := Node3D.new()
	tea_part.position = Vector3(0, 0.020, 0)
	root.add_child(tea_part)
	# Lower foot: world y 0.020 -> 0.110
	_cyl(tea_part, Vector3(0, 0.045, 0), 0.171, 0.161, 0.090, perilla_deep, 48)
	# Upper ruby tea: world y 0.110 -> 0.398 (height = 0.288, exact flush seam with foam!)
	var r_seam := cup_inner_radius_at_y(SEAM_Y)
	_cyl(tea_part, Vector3(0, 0.090 + 0.144, 0), r_seam, 0.177, 0.288, perilla_mat, 48)

	# Thick velvety creamy-ivory cheese foam cap: starts at EXACT SEAM_Y = 0.398 (ZERO coplanar wall overlap ->
	# laser-straight, completely smooth boundary with zero sawtooth/Z-fighting!)
	var foam_mat := _mat(Color(0.97, 0.94, 0.85), 0.32, 0.0, Color.BLACK, 0.0, 1.0, 0.16)
	var foam_top_mat := _mat(Color(0.99, 0.97, 0.90), 0.36)
	var foam_part := Node3D.new()
	foam_part.position = Vector3(0, SEAM_Y, 0)
	root.add_child(foam_part)
	var r_foam_bot := r_seam
	var r_foam_top := cup_inner_radius_at_y(0.526)
	_cyl(foam_part, Vector3(0, 0.064, 0), r_foam_top, r_foam_bot, 0.128, foam_mat, 48)
	# Subtle recessed interior seal core prevents any sub-pixel seam slit while staying clear of the outer wall!
	_cyl(foam_part, Vector3(0, -0.004, 0), r_foam_bot - 0.006, r_foam_bot - 0.006, 0.012, foam_mat, 32)
	_sphere(foam_part, Vector3(0, 0.128, 0), Vector3(r_foam_top * 2.0, 0.036, r_foam_top * 2.0), foam_top_mat, 32, 10)

	var rim_glass := _mat(Color(0.98, 0.99, 1.0), 0.08, 0.04, Color.BLACK, 0.0, 0.32, 0.85)
	var seal_part := Node3D.new()
	root.add_child(seal_part)
	_cyl(seal_part, Vector3(0, 0.546, 0), 0.252, 0.252, 0.008, rim_glass, 28)

	return {
		"root": root,
		"parts": {
			"cup": cup_part,
			"tea": tea_part,
			"cheese_foam": foam_part,
			"seal_lid": seal_part,
		},
	}


## ============================================================================
## 3. 芒果薄脆白玉绵绵冰 (Fluted Bowl + Bottom-Up Fluffy Snow + Custom Toppings!)
## ============================================================================
static func _build_layered_snow(parent: Node3D, base_y: float, snow_col: Color) -> Array[Node3D]:
	var snow_mat := _mat(snow_col, 0.84)
	var layers: Array[Node3D] = []

	var l0 := Node3D.new()
	l0.position = Vector3(0, base_y, 0)
	_sphere(l0, Vector3(0, 0.045, 0), Vector3(0.64, 0.18, 0.64), snow_mat, 20, 8)
	for k in range(6):
		var a := float(k) / 6.0 * TAU
		_sphere(l0, Vector3(cos(a) * 0.16, 0.055, sin(a) * 0.16), Vector3(0.26, 0.13, 0.26), snow_mat, 10, 6)
	parent.add_child(l0)
	layers.append(l0)

	var l1 := Node3D.new()
	l1.position = Vector3(0, base_y + 0.08, 0)
	_sphere(l1, Vector3(0, 0.04, 0), Vector3(0.62, 0.24, 0.62), snow_mat, 20, 10)
	parent.add_child(l1)
	layers.append(l1)

	var l2 := Node3D.new()
	l2.position = Vector3(0, base_y + 0.14, 0)
	_sphere(l2, Vector3(0, 0.05, 0), Vector3(0.48, 0.26, 0.48), snow_mat, 18, 10)
	parent.add_child(l2)
	layers.append(l2)

	var l3 := Node3D.new()
	l3.position = Vector3(0, base_y + 0.22, 0)
	_sphere(l3, Vector3(0.0, 0.05, -0.01), Vector3(0.32, 0.20, 0.32), snow_mat, 14, 8)
	_sphere(l3, Vector3(-0.08, 0.02, 0.04), Vector3(0.22, 0.15, 0.22), snow_mat, 12, 6)
	_sphere(l3, Vector3(0.08, 0.02, -0.04), Vector3(0.22, 0.15, 0.22), snow_mat, 12, 6)
	parent.add_child(l3)
	layers.append(l3)

	return layers


static func build_mango_bingsu(include_default_toppings: bool = false) -> Dictionary:
	var root := Node3D.new()
	var ceramic_white := _mat(Color(0.93, 0.91, 0.87), 0.26, 0.03, Color.BLACK, 0.0, 1.0, 0.48)

	var bowl_part := Node3D.new()
	root.add_child(bowl_part)
	var profile: Array[Vector2] = [
		Vector2(0.005, 0.000), Vector2(0.165, 0.000), Vector2(0.185, 0.048),
		Vector2(0.280, 0.115), Vector2(0.352, 0.210), Vector2(0.372, 0.285),
		Vector2(0.340, 0.285), Vector2(0.295, 0.170), Vector2(0.010, 0.115),
	]
	var bmi := MeshInstance3D.new()
	bmi.mesh = _build_fluted_bowl_mesh(profile, 12, 0.020, 48)
	bmi.material_override = ceramic_white
	bowl_part.add_child(bmi)

	var snow_root := Node3D.new()
	root.add_child(snow_root)
	var snow_layers := _build_layered_snow(snow_root, 0.16, Color(0.97, 0.93, 0.83))

	var custom_toppings := Node3D.new()
	root.add_child(custom_toppings)
	if include_default_toppings:
		for mc in [
			Vector3(-0.24, 0.34, 0.08), Vector3(-0.26, 0.34, -0.05), Vector3(-0.18, 0.39, 0.12),
			Vector3(-0.19, 0.42, -0.03), Vector3(-0.12, 0.47, 0.03), Vector3(-0.16, 0.38, -0.14),
		]:
			var m := make_mango_chunk(custom_toppings.get_child_count())
			m.position = rest_on_ice(snow_layers, mc, .028)
			m.rotation_degrees = Vector3(mc.z*93., custom_toppings.get_child_count()*57., -mc.x*93.)
			custom_toppings.add_child(m)
		for fc in [
			Vector3(0.22, 0.35, 0.05), Vector3(0.24, 0.35, -0.07), Vector3(0.16, 0.42, 0.08),
			Vector3(0.15, 0.43, -0.06), Vector3(0.10, 0.48, 0.01),
		]:
			var fl := make_cornflake_cluster()
			fl.position = rest_on_ice(snow_layers, fc, .012)
			custom_toppings.add_child(fl)
		for mp in [Vector3(-0.06, 0.36, 0.24), Vector3(0.05, 0.36, 0.24), Vector3(0.0, 0.43, 0.20)]:
			var mo := make_mochi_ball()
			mo.position = rest_on_ice(snow_layers, mp, .033)
			custom_toppings.add_child(mo)

	return {
		"root": root,
		"snow_layers": snow_layers,
		"parts": {
			"bowl": bowl_part,
			"snow_root": snow_root,
			"custom_toppings": custom_toppings,
		},
	}


## ============================================================================
## 4. 红心芭乐芒果双拼绵绵冰 (Guava + Mango + Glossy Hawthorn Cubes + Fresh Mint!)
## ============================================================================
static func build_guava_mango_bingsu(include_default_toppings: bool = false) -> Dictionary:
	var root := Node3D.new()
	var ceramic_cream := _mat(Color(0.88, 0.83, 0.74), 0.30, 0.03, Color.BLACK, 0.0, 1.0, 0.40)

	var bowl_part := Node3D.new()
	root.add_child(bowl_part)
	var profile: Array[Vector2] = [
		Vector2(0.005, 0.000), Vector2(0.180, 0.000), Vector2(0.220, 0.035),
		Vector2(0.315, 0.125), Vector2(0.358, 0.235), Vector2(0.362, 0.300),
		Vector2(0.332, 0.300), Vector2(0.295, 0.180), Vector2(0.010, 0.120),
	]
	var bmi := MeshInstance3D.new()
	bmi.mesh = _build_fluted_bowl_mesh(profile, 28, 0.010, 56)
	bmi.material_override = ceramic_cream
	bowl_part.add_child(bmi)

	var snow_root := Node3D.new()
	root.add_child(snow_root)
	var snow_layers := _build_layered_snow(snow_root, 0.17, Color(0.96, 0.92, 0.86))

	var custom_toppings := Node3D.new()
	root.add_child(custom_toppings)
	if include_default_toppings:
		for gc in [
			Vector3(-0.24, 0.35, 0.10), Vector3(-0.26, 0.35, -0.02), Vector3(-0.21, 0.35, -0.14),
			Vector3(-0.18, 0.42, 0.08), Vector3(-0.18, 0.43, -0.06), Vector3(-0.11, 0.48, 0.02),
		]:
			var g := make_guava_slice(custom_toppings.get_child_count())
			g.position = rest_on_ice(snow_layers, gc, .019)
			g.rotation_degrees = guava_rotation(g.position, custom_toppings.get_child_count())
			custom_toppings.add_child(g)
		for mc in [
			Vector3(0.24, 0.35, 0.10), Vector3(0.26, 0.35, -0.02), Vector3(0.21, 0.35, -0.14),
			Vector3(0.18, 0.42, 0.08), Vector3(0.18, 0.43, -0.06), Vector3(0.11, 0.48, 0.02),
		]:
			var m := make_mango_chunk(custom_toppings.get_child_count())
			m.position = rest_on_ice(snow_layers, mc, .028)
			m.rotation_degrees = Vector3(mc.z*93., custom_toppings.get_child_count()*57., -mc.x*93.)
			custom_toppings.add_child(m)
		# Glossy ruby hawthorn cubes crowning the center ridge + petite mint sprig on top!
		for hc in [Vector3(-0.04, 0.50, 0.06), Vector3(0.05, 0.50, -0.04), Vector3(0.0, 0.46, 0.15)]:
			var h := make_hawthorn_cube(0.044)
			h.position = rest_on_ice(snow_layers, hc, .017)
			custom_toppings.add_child(h)
		var ms := make_mint_sprig()
		ms.position = rest_on_ice(snow_layers, Vector3(0.0, 0.54, 0.0), .002)
		custom_toppings.add_child(ms)

	return {
		"root": root,
		"snow_layers": snow_layers,
		"parts": {
			"bowl": bowl_part,
			"snow_root": snow_root,
			"custom_toppings": custom_toppings,
		},
	}


## ============================================================================
## 5. 开心果巴斯克蛋糕 (Photo-Accurate Non-Lava Basque + Sculpted Chamomile Daisy!)
## ============================================================================
static func _build_wedge_mesh(p0: Vector2, p1: Vector2, p2: Vector2, y_bot: float, y_top: float, back_curve_bulge: float = 0.048, top_lift: float = 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arc_n := 10
	var arc_pts: Array[Vector2] = []
	for i in range(arc_n + 1):
		var u := float(i) / float(arc_n)
		var base_p := p1.lerp(p2, u)
		var mid_bulge := sin(u * PI) * back_curve_bulge
		var dir_out := (base_p - p0).normalized()
		arc_pts.append(base_p + dir_out * mid_bulge)

	var v0_b := Vector3(p0.x, y_bot, p0.y)
	var v0_t := Vector3(p0.x, y_top, p0.y)

	for i in range(arc_n):
		var a2: Vector2 = arc_pts[i]
		var b2: Vector2 = arc_pts[i + 1]
		var la := top_lift * sin(float(i) / float(arc_n) * PI)
		var lb := top_lift * sin(float(i + 1) / float(arc_n) * PI)
		var va_b := Vector3(a2.x, y_bot, a2.y)
		var vb_b := Vector3(b2.x, y_bot, b2.y)
		var va_t := Vector3(a2.x, y_top + la, a2.y)
		var vb_t := Vector3(b2.x, y_top + lb, b2.y)

		st.set_smooth_group(-1)
		st.add_vertex(v0_t); st.add_vertex(va_t); st.add_vertex(vb_t)
		st.add_vertex(v0_b); st.add_vertex(vb_b); st.add_vertex(va_b)
		st.set_smooth_group(1)
		st.add_vertex(va_b); st.add_vertex(vb_b); st.add_vertex(vb_t)
		st.add_vertex(va_b); st.add_vertex(vb_t); st.add_vertex(va_t)

	var p1_b := Vector3(arc_pts[0].x, y_bot, arc_pts[0].y)
	var p1_t := Vector3(arc_pts[0].x, y_top, arc_pts[0].y)
	var p2_b := Vector3(arc_pts[arc_n].x, y_bot, arc_pts[arc_n].y)
	var p2_t := Vector3(arc_pts[arc_n].x, y_top, arc_pts[arc_n].y)
	st.set_smooth_group(-1)
	st.add_vertex(v0_b); st.add_vertex(p1_b); st.add_vertex(p1_t)
	st.add_vertex(v0_b); st.add_vertex(p1_t); st.add_vertex(v0_t)
	st.add_vertex(p2_b); st.add_vertex(v0_b); st.add_vertex(v0_t)
	st.add_vertex(p2_b); st.add_vertex(v0_t); st.add_vertex(p2_t)

	st.generate_normals()
	return st.commit()


static func _build_back_crust_shell(p0: Vector2, p1: Vector2, p2: Vector2, y_bot: float, y_top: float, bulge: float, thick: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var arc_n := 10
	var inner_pts: Array[Vector2] = []
	var outer_pts: Array[Vector2] = []
	for i in range(arc_n + 1):
		var u := float(i) / float(arc_n)
		var base_p := p1.lerp(p2, u)
		var dir_out := (base_p - p0).normalized()
		var p_in := base_p + dir_out * (sin(u * PI) * bulge - 0.002)
		var wave := sin(u * PI * 5.0) * 0.004
		var p_out := p_in + dir_out * (thick + wave)
		inner_pts.append(p_in)
		outer_pts.append(p_out)

	for i in range(arc_n):
		var a_out_b := Vector3(outer_pts[i].x, y_bot, outer_pts[i].y)
		var b_out_b := Vector3(outer_pts[i + 1].x, y_bot, outer_pts[i + 1].y)
		var a_out_t := Vector3(outer_pts[i].x, y_top + 0.012, outer_pts[i].y)
		var b_out_t := Vector3(outer_pts[i + 1].x, y_top + 0.012, outer_pts[i + 1].y)
		var a_in_t := Vector3(inner_pts[i].x, y_top, inner_pts[i].y)
		var b_in_t := Vector3(inner_pts[i + 1].x, y_top, inner_pts[i + 1].y)

		st.set_smooth_group(1)
		st.add_vertex(a_out_b); st.add_vertex(b_out_b); st.add_vertex(b_out_t)
		st.add_vertex(a_out_b); st.add_vertex(b_out_t); st.add_vertex(a_out_t)
		st.set_smooth_group(-1)
		st.add_vertex(a_in_t); st.add_vertex(a_out_t); st.add_vertex(b_out_t)
		st.add_vertex(a_in_t); st.add_vertex(b_out_t); st.add_vertex(b_in_t)
	st.generate_normals()
	return st.commit()


static func build_pistachio_basque(include_default_daisy: bool = false) -> Dictionary:
	var root := Node3D.new()
	var plate_mat := _mat(Color(0.95, 0.93, 0.89), 0.22, 0.02, Color.BLACK, 0.0, 1.0, 0.56)
	var cheese_body_mat := _mat(Color(0.60, 0.65, 0.36), 0.64)
	var center_band_mat := _mat(Color(0.62, 0.68, 0.20), 0.40, 0.0, Color.BLACK, 0.0, 1.0, 0.28)
	var cream_top_mat := _mat(Color(0.76, 0.85, 0.46), 0.38, 0.0, Color.BLACK, 0.0, 1.0, 0.25)
	var crust_edge_mat := _mat(Color(0.38, 0.19, 0.07), 0.52)

	var plate_part := Node3D.new()
	root.add_child(plate_part)
	var pl_prof: Array[Vector2] = [
		Vector2(0.005, 0.000), Vector2(0.320, 0.000), Vector2(0.425, 0.032),
		Vector2(0.455, 0.052), Vector2(0.432, 0.058), Vector2(0.308, 0.024),
		Vector2(0.005, 0.022),
	]
	var pl_mi := MeshInstance3D.new()
	pl_mi.mesh = _build_fluted_bowl_mesh(pl_prof, 1, 0.0, 44)
	pl_mi.material_override = plate_mat
	plate_part.add_child(pl_mi)

	var cake_part := Node3D.new()
	cake_part.position = Vector3(0.02, 0.023, 0.02)
	cake_part.rotation_degrees = Vector3(0.0, -24.0, 0.0)
	root.add_child(cake_part)

	var p0 := Vector2(-0.27, 0.14)
	var p1 := Vector2(0.05, -0.27)
	var p2 := Vector2(0.27, 0.06)

	var body_mi := MeshInstance3D.new()
	body_mi.mesh = _build_wedge_mesh(p0, p1, p2, 0.0, 0.212, 0.050, 0.0)
	body_mi.material_override = cheese_body_mat
	cake_part.add_child(body_mi)

	var mid_front := p0.lerp(p2, 0.46)
	var front_dir := (p2 - p0).normalized()
	var front_nrm := Vector2(-front_dir.y, front_dir.x)
	if front_nrm.dot(p0 - p1) < 0.0:
		front_nrm = -front_nrm
	var band_yaw := rad_to_deg(atan2(front_dir.x, front_dir.y))
	var band_center := mid_front + front_nrm * 0.002
	var band := _sphere(cake_part, Vector3(band_center.x, 0.092, band_center.y), Vector3(0.006, 0.076, 0.31), center_band_mat, 12, 6)
	band.rotation_degrees = Vector3(0.0, band_yaw, 0.0)

	var p0_top := p0 + (p0 - (p1 + p2) * 0.5).normalized() * 0.005
	var p1_top := p1 + (p1 - p0).normalized() * 0.004
	var p2_top := p2 + (p2 - p0).normalized() * 0.004
	var top_mi := MeshInstance3D.new()
	top_mi.mesh = _build_wedge_mesh(p0_top, p1_top, p2_top, 0.208, 0.260, 0.052, 0.010)
	top_mi.material_override = cream_top_mat
	cake_part.add_child(top_mi)

	var rim_mid := p0_top.lerp(p2_top, 0.5)
	var rim_roll := _cyl(cake_part, Vector3(rim_mid.x, 0.236, rim_mid.y), 0.020, 0.020, p0_top.distance_to(p2_top) * 0.96, cream_top_mat, 10, Vector3(90.0, band_yaw, 0.0))
	rim_roll.scale = Vector3(0.85, 1.0, 1.15)

	var crust_mi := MeshInstance3D.new()
	crust_mi.mesh = _build_back_crust_shell(p0, p1, p2, 0.0, 0.248, 0.050, 0.022)
	crust_mi.material_override = crust_edge_mat
	cake_part.add_child(crust_mi)

	var custom_garnish := Node3D.new()
	root.add_child(custom_garnish)
	if include_default_daisy:
		var d := make_chamomile_daisy()
		d.position = Vector3(0.02, 0.286, -0.01)
		custom_garnish.add_child(d)
		var c1 := make_pistachio_crumb_cluster()
		c1.position = Vector3(0.11, 0.284, 0.01)
		custom_garnish.add_child(c1)
		var c2 := make_pistachio_crumb_cluster()
		c2.position = Vector3(-0.07, 0.284, 0.03)
		custom_garnish.add_child(c2)

	return {
		"root": root,
		"parts": {
			"plate": plate_part,
			"cake_slice": cake_part,
			"custom_garnish": custom_garnish,
		},
	}


## ============================================================================
## 6. 深胡桃木托盘、折纸餐巾与亮银勺叉 (Walnut Tray + Linen Napkin + Silver Cutlery)
## ============================================================================
static func build_walnut_tray_and_cutlery() -> Node3D:
	var root := Node3D.new()
	var walnut_mat := HomeFurniture3D.wood_mat(Color("794230"))
	var walnut_rim := HomeFurniture3D.wood_mat(Color("523426"))
	var napkin_mat := _mat(Color(0.93, 0.88, 0.77), 0.84)
	var silver_mat := _mat(Color(0.90, 0.92, 0.96), 0.14, 0.92, Color(0.75, 0.78, 0.84), 0.08)

	_box(root, Vector3(0, 0.022, 0), Vector3(1.74, 0.044, 1.04), walnut_mat)
	_box(root, Vector3(0, 0.058, -0.505), Vector3(1.80, 0.068, 0.065), walnut_rim)
	_box(root, Vector3(0, 0.058, 0.505), Vector3(1.80, 0.068, 0.065), walnut_rim)
	_box(root, Vector3(-0.865, 0.058, 0), Vector3(0.065, 0.068, 1.04), walnut_rim)
	_box(root, Vector3(0.865, 0.058, 0), Vector3(0.065, 0.068, 1.04), walnut_rim)

	var nap := Node3D.new()
	nap.position = Vector3(0.46, 0.048, 0.27)
	nap.rotation_degrees = Vector3(0, -10, 0)
	root.add_child(nap)
	_box(nap, Vector3(0, 0.010, 0), Vector3(0.46, 0.018, 0.30), napkin_mat)
	_box(nap, Vector3(0.01, 0.022, -0.01), Vector3(0.43, 0.012, 0.27), napkin_mat, Vector3(0, 2.5, 0))

	var spoon := Node3D.new()
	spoon.position = Vector3(0.44, 0.074, 0.22)
	spoon.rotation_degrees = Vector3(0, 22, 0)
	root.add_child(spoon)
	_box(spoon, Vector3(-0.08, 0, 0), Vector3(0.24, 0.010, 0.022), silver_mat)
	_sphere(spoon, Vector3(0.095, 0.002, 0), Vector3(0.135, 0.026, 0.086), silver_mat, 14, 8)

	var fork := Node3D.new()
	fork.position = Vector3(0.50, 0.074, 0.30)
	fork.rotation_degrees = Vector3(0, 26, 0)
	root.add_child(fork)
	_box(fork, Vector3(-0.08, 0, 0), Vector3(0.24, 0.010, 0.020), silver_mat)
	_box(fork, Vector3(0.05, 0, 0), Vector3(0.045, 0.010, 0.062), silver_mat)
	for ti in range(4):
		var tz := lerpf(-0.024, 0.024, float(ti) / 3.0)
		_box(fork, Vector3(0.105, 0, tz), Vector3(0.085, 0.008, 0.009), silver_mat)

	return root
