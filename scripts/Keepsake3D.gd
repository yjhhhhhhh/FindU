extends Node3D
class_name Keepsake3D

var visual_pivot: Node3D
var t_acc: float = 0.0
var animate_float: bool = true


static func create(kind: String, with_light: bool = true, variant: String = "girl") -> Keepsake3D:
	var k := Keepsake3D.new()
	k._build(kind, with_light, false, variant)
	return k


static func create_static_model(kind: String, wearable: bool = false, variant: String = "girl") -> Node3D:
	## Creates a zero-overhead display/wearable keepsake locked cleanly at local origin (no bob/spin/omni-light).
	var k := Keepsake3D.new()
	k.animate_float = false
	k._build(kind, false, wearable, variant)
	if k.visual_pivot:
		k.visual_pivot.position = Vector3.ZERO
		k.visual_pivot.rotation = Vector3.ZERO
	return k


func _mat(col: Color, rough: float = 0.45, metal: float = 0.0, emit_col: Color = Color.BLACK, emit_e: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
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


func _sphere(parent: Node3D, pos: Vector3, scale_v: Vector3, mat: Material, seg: int = 14, rings: int = 10) -> MeshInstance3D:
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
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, pos: Vector3, size_v: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = CraftMesh.rounded(size_v,.008)
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _build(kind: String, with_light: bool = true, wearable: bool = false, variant: String = "girl") -> void:
	visual_pivot = Node3D.new()
	visual_pivot.position = Vector3(0, 0.72, 0) if animate_float else Vector3.ZERO
	add_child(visual_pivot)

	match kind:
		"swan_necklace":
			_build_swan_necklace(not wearable)
		"guitar_charm":
			_build_guitar_charm(not wearable)
		"star_pendant":
			_build_star_pendant()
		"strawberry_clip":
			_build_strawberry_clip()
		"earbuds_case":
			_build_earbuds_case()
		"milk_tea":
			_build_milk_tea()
		"pelican_pin":
			_build_pelican_pin()
		"perler_charm":
			_build_perler_charm(variant)
		"basque_crown":
			_build_basque_crown()
		"deer_mushroom_hat":
			_build_deer_mushroom_hat()
		"keycap_charm":
			_build_keycap_charm()
		_:
			_build_glasses_case()

	if with_light:
		var light := OmniLight3D.new()
		if kind == "swan_necklace":
			light.light_color = Color(1.0, 0.74, 0.82)
			light.light_energy = 0.82
		elif kind == "guitar_charm":
			light.light_color = Color(1.0, 0.88, 0.56)
			light.light_energy = 0.85
		else:
			light.light_color = Color(1.0, 0.90, 0.55)
			light.light_energy = 0.75
		light.omni_range = 3.2
		light.position = Vector3(0, 0.75, 0)
		add_child(light)


func _build_swept_wire(parent: Node3D, pts: Array[Vector3], rads: Array[float], mat: Material, sides: int = 10) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[Array] = []
	for i in range(pts.size()):
		var tang: Vector3
		if i == 0:
			tang = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			tang = (pts[i] - pts[i - 1]).normalized()
		else:
			tang = (pts[i + 1] - pts[i - 1]).normalized()
		var nrm := Vector3(0, 0, 1)
		if absf(tang.dot(nrm)) > 0.95:
			nrm = Vector3(1, 0, 0)
		var b1 := tang.cross(nrm).normalized()
		var b2 := tang.cross(b1).normalized()
		var r: float = rads[i]
		var ring: Array[Vector3] = []
		for s in range(sides):
			var a := float(s) / float(sides) * TAU
			ring.append(pts[i] + (b1 * cos(a) + b2 * sin(a)) * r)
		rings.append(ring)

	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for s in range(sides):
			var sn := (s + 1) % sides
			st.add_vertex(r0[s]); st.add_vertex(r1[s]); st.add_vertex(r1[sn])
			st.add_vertex(r0[s]); st.add_vertex(r1[sn]); st.add_vertex(r0[sn])

	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _catmull_rom_subdivide(pts: Array[Vector3], rads: Array[float], subdiv: int = 4) -> Dictionary:
	var out_pts: Array[Vector3] = []
	var out_rads: Array[float] = []
	var n := pts.size()
	if n < 2:
		return {"pts": pts, "rads": rads}
	for i in range(n - 1):
		var p0: Vector3 = pts[maxi(i - 1, 0)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(i + 2, n - 1)]
		var r1: float = rads[i]
		var r2: float = rads[i + 1]
		var steps := subdiv if i < n - 2 else subdiv + 1
		for s in range(steps):
			var t := float(s) / float(subdiv)
			var t2 := t * t
			var t3 := t2 * t
			var p := 0.5 * (
				(2.0 * p1)
				+ (-p0 + p2) * t
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
			)
			out_pts.append(p)
			out_rads.append(lerpf(r1, r2, t))
	return {"pts": out_pts, "rads": out_rads}


func _sample_curve_by_spacing(pts: Array[Vector3], rads: Array[float], spacing: float, start_pad: float = 0.0, end_pad: float = 0.0) -> Array[Dictionary]:
	var cum: Array[float] = [0.0]
	for i in range(1, pts.size()):
		cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
	var total: float = cum[cum.size() - 1]
	var usable := maxf(total - start_pad - end_pad, 0.001)
	var count := maxi(int(round(usable / spacing)), 1)
	var samples: Array[Dictionary] = []
	for k in range(count + 1):
		var target_d := start_pad + usable * (float(k) / float(count))
		for i in range(1, pts.size()):
			if cum[i] >= target_d or i == pts.size() - 1:
				var seg_len := maxf(cum[i] - cum[i - 1], 0.0001)
				var u := clampf((target_d - cum[i - 1]) / seg_len, 0.0, 1.0)
				samples.append({
					"pos": pts[i - 1].lerp(pts[i], u),
					"rad": lerpf(rads[i - 1], rads[i], u),
					"u": float(k) / float(count),
				})
				break
	return samples


func _build_swan_necklace(with_chain: bool = true) -> void:
	## Rose-gold pavé diamond & faceted peach-pink crystal Swan Necklace pendant!
	var rose_gold := _mat(Color(0.96, 0.72, 0.62), 0.16, 0.88, Color(0.90, 0.62, 0.52), 0.18)
	var pave_diamond := _mat(Color(0.97, 0.96, 0.98), 0.04, 0.32, Color(0.95, 0.96, 1.0), 0.32)
	var pink_crystal := _mat(Color(0.99, 0.54, 0.52), 0.05, 0.16, Color(1.0, 0.48, 0.46), 0.45)
	var pink_highlight := _mat(Color(1.0, 0.76, 0.74), 0.03, 0.10, Color(1.0, 0.68, 0.66), 0.55)

	var pendant := Node3D.new()
	pendant.position = Vector3(0.0, -0.08, 0.0)
	pendant.scale = Vector3(1.16, 1.16, 1.16)
	visual_pivot.add_child(pendant)

	# 1. Silky Catmull-Rom S-curved swan neck, head, breast & sweeping wing outer contour
	var neck_ctrl: Array[Vector3] = [
		Vector3(-0.185, 0.185, 0.0),  # swan head crown
		Vector3(-0.135, 0.240, 0.0),  # upper neck arch
		Vector3(-0.060, 0.238, 0.0),  # top-right neck bend
		Vector3(-0.032, 0.180, 0.0),  # inner S-curve back
		Vector3(-0.080, 0.105, 0.0),  # mid graceful neck
		Vector3(-0.165, 0.025, 0.0),  # lower neck into chest
		Vector3(-0.222, -0.068, 0.0), # plump chest curve
		Vector3(-0.210, -0.155, 0.0), # lower chest bend
		Vector3(-0.125, -0.212, 0.0), # front belly
		Vector3(0.015, -0.218, 0.0),  # flat-curved belly base
		Vector3(0.145, -0.175, 0.0),  # lower wing sweep
		Vector3(0.225, -0.060, 0.0),  # mid outer wing curve
		Vector3(0.268, 0.095, 0.0),   # upper outer wing
		Vector3(0.285, 0.238, 0.0),   # pointed wingtip
	]
	var neck_ctrl_rads: Array[float] = [
		0.039, 0.034, 0.030, 0.027, 0.028, 0.033, 0.041, 0.044, 0.042, 0.038, 0.037, 0.039, 0.040, 0.028
	]
	var smooth_neck := _catmull_rom_subdivide(neck_ctrl, neck_ctrl_rads, 5)
	var neck_pts: Array[Vector3] = smooth_neck["pts"]
	var neck_rads: Array[float] = smooth_neck["rads"]
	_build_swept_wire(pendant, neck_pts, neck_rads, rose_gold, 12)

	# Smooth inner diagonal wing arch framing the centerpiece peach-pink crystal
	var wing_ctrl: Array[Vector3] = [
		Vector3(-0.125, -0.175, 0.0),
		Vector3(-0.055, -0.060, 0.0),
		Vector3(0.045, 0.042, 0.0),
		Vector3(0.165, 0.140, 0.0),
		Vector3(0.282, 0.236, 0.0),
	]
	var wing_ctrl_rads: Array[float] = [0.035, 0.031, 0.029, 0.031, 0.026]
	var smooth_wing := _catmull_rom_subdivide(wing_ctrl, wing_ctrl_rads, 5)
	var wing_pts: Array[Vector3] = smooth_wing["pts"]
	var wing_rads: Array[float] = smooth_wing["rads"]
	_build_swept_wire(pendant, wing_pts, wing_rads, rose_gold, 10)

	# Delicate tapered rose-gold swan beak pointing down-left from the head
	var beak := MeshInstance3D.new()
	var bkm := CylinderMesh.new()
	bkm.top_radius = 0.004
	bkm.bottom_radius = 0.022
	bkm.height = 0.105
	bkm.radial_segments = 10
	beak.mesh = bkm
	beak.material_override = rose_gold
	beak.position = Vector3(-0.228, 0.128, 0.0)
	beak.rotation_degrees = Vector3(0.0, 0.0, 146.0)
	pendant.add_child(beak)

	# 2. Densely packed pavé micro-diamonds evenly spaced by arc-length along both frames!
	var neck_gems := _sample_curve_by_spacing(neck_pts, neck_rads, 0.048, 0.0, 0.015)
	for idx in range(neck_gems.size()):
		var g: Dictionary = neck_gems[idx]
		var gp: Vector3 = g["pos"]
		var gr: float = float(g["rad"])
		var gsz := 0.058 if idx == 0 else clampf(gr * 1.24, 0.038, 0.050)
		for z_s in [-1.0, 1.0]:
			var zs: float = float(z_s)
			_sphere(pendant, gp + Vector3(0.0, 0.0, zs * (gr * 0.96)), Vector3(gsz, gsz, gsz * 0.62), pave_diamond, 8, 4)

	var wing_gems := _sample_curve_by_spacing(wing_pts, wing_rads, 0.048, 0.048, 0.048)
	for g in wing_gems:
		var gp: Vector3 = g["pos"]
		var gr: float = float(g["rad"])
		var gsz := clampf(gr * 1.22, 0.036, 0.045)
		for z_s in [-1.0, 1.0]:
			var zs: float = float(z_s)
			_sphere(pendant, gp + Vector3(0.0, 0.0, zs * (gr * 0.96)), Vector3(gsz, gsz, gsz * 0.62), pave_diamond, 8, 4)

	# Extra pavé diamonds filling the plump swan breast & inner wingtip corner
	for extra_cfg in [
		[Vector3(-0.158, -0.102, 0.0), 0.044],
		[Vector3(-0.145, -0.150, 0.0), 0.044],
		[Vector3(-0.105, -0.142, 0.0), 0.040],
		[Vector3(0.242, 0.165, 0.0), 0.042],
	]:
		var ep: Vector3 = extra_cfg[0]
		var esz: float = float(extra_cfg[1])
		for z_s in [-1.0, 1.0]:
			var zs: float = float(z_s)
			_sphere(pendant, ep + Vector3(0.0, 0.0, zs * 0.035), Vector3(esz, esz, esz * 0.62), pave_diamond, 8, 4)

	# 3. Centerpiece Faceted Peach-Pink Curved Marquise / Almond Crystal inside the open wing!
	var gem_node := Node3D.new()
	gem_node.position = Vector3(0.088, -0.026, 0.0)
	gem_node.rotation_degrees = Vector3(0.0, 0.0, -42.0)
	pendant.add_child(gem_node)

	# Multi-facet brilliant marquise cut (outer girdle + inner raised table for crisp jewelry reflections!)
	var g_outer: Array[Vector3] = [
		Vector3(0.000, 0.195, 0.0),     # upper sharp tip toward wingtip
		Vector3(0.056, 0.095, 0.0),
		Vector3(0.078, -0.015, 0.0),    # fuller right belly matching wing curve
		Vector3(0.056, -0.112, 0.0),
		Vector3(0.000, -0.188, 0.0),    # lower sharp tip toward breast
		Vector3(-0.044, -0.105, 0.0),
		Vector3(-0.058, -0.005, 0.0),   # sleeker left edge hugging inner wing arch
		Vector3(-0.044, 0.098, 0.0),
	]
	var g_table_f: Array[Vector3] = []
	var g_table_b: Array[Vector3] = []
	for v in g_outer:
		g_table_f.append(Vector3(v.x * 0.54, v.y * 0.56, 0.052))
		g_table_b.append(Vector3(v.x * 0.54, v.y * 0.56, -0.052))

	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cf := Vector3(0.004, -0.005, 0.060)
	var cb := Vector3(0.004, -0.005, -0.060)
	var gn := g_outer.size()
	for i in range(gn):
		var ni := (i + 1) % gn
		# Front crown bevel facets + center table facets
		gst.add_vertex(g_outer[i]); gst.add_vertex(g_outer[ni]); gst.add_vertex(g_table_f[ni])
		gst.add_vertex(g_outer[i]); gst.add_vertex(g_table_f[ni]); gst.add_vertex(g_table_f[i])
		gst.add_vertex(cf); gst.add_vertex(g_table_f[i]); gst.add_vertex(g_table_f[ni])
		# Back pavilion bevel facets + back culet
		gst.add_vertex(g_outer[ni]); gst.add_vertex(g_outer[i]); gst.add_vertex(g_table_b[i])
		gst.add_vertex(g_outer[ni]); gst.add_vertex(g_table_b[i]); gst.add_vertex(g_table_b[ni])
		gst.add_vertex(cb); gst.add_vertex(g_table_b[ni]); gst.add_vertex(g_table_b[i])
	gst.generate_normals()
	var gem_mi := MeshInstance3D.new()
	gem_mi.mesh = gst.commit()
	gem_mi.material_override = pink_crystal
	gem_node.add_child(gem_mi)

	# Subtle bright peach-pink internal specular shimmer core on front & back table
	for z_s in [-1.0, 1.0]:
		var zs: float = float(z_s)
		_sphere(gem_node, Vector3(0.005, 0.01, zs * 0.044), Vector3(0.052, 0.14, 0.016), pink_highlight, 6, 4)

	# Delicate V-shaped rose-gold chevron prongs hugging both sharp crystal tips!
	for tip_cfg in [
		[Vector3(0.0, 0.196, 0.0), 180.0],
		[Vector3(0.0, -0.190, 0.0), 0.0],
	]:
		var tpos: Vector3 = tip_cfg[0]
		var trot: float = float(tip_cfg[1])
		var prong := MeshInstance3D.new()
		var prm := CylinderMesh.new()
		prm.top_radius = 0.022; prm.bottom_radius = 0.005; prm.height = 0.052; prm.radial_segments = 6
		prong.mesh = prm; prong.material_override = rose_gold
		prong.position = tpos
		prong.rotation_degrees = Vector3(0.0, 0.0, trot)
		prong.scale = Vector3(1.0, 1.0, 1.45)
		gem_node.add_child(prong)

	# 4. Two Rose-Gold Bail Rings & Graceful Continuous Interlocking Rose-Gold Oval Chain Loop!
	var bail_l := Vector3(-0.135, 0.280, 0.0)
	var bail_r := Vector3(0.285, 0.282, 0.0)
	for bpos in [bail_l, bail_r]:
		var b := MeshInstance3D.new()
		var btm := TorusMesh.new()
		btm.inner_radius = 0.022; btm.outer_radius = 0.036; btm.rings = 14; btm.ring_segments = 6
		b.mesh = btm; b.material_override = rose_gold
		b.position = bpos
		b.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		pendant.add_child(b)

	if not with_chain:
		return

	# Smooth continuous teardrop necklace chain arching organically from left bail to right bail
	var chain_ctrl: Array[Vector3] = [
		bail_l + Vector3(-0.005, 0.028, 0.0),
		Vector3(-0.22, 0.50, 0.0),
		Vector3(-0.29, 0.74, 0.0),
		Vector3(-0.18, 0.94, 0.0),
		Vector3(0.075, 1.02, 0.0),
		Vector3(0.33, 0.94, 0.0),
		Vector3(0.44, 0.74, 0.0),
		Vector3(0.37, 0.50, 0.0),
		bail_r + Vector3(0.005, 0.028, 0.0),
	]
	var chain_rads: Array[float] = [0.01, 0.01, 0.01, 0.01, 0.01, 0.01, 0.01, 0.01, 0.01]
	var smooth_chain := _catmull_rom_subdivide(chain_ctrl, chain_rads, 8)
	var c_pts: Array[Vector3] = smooth_chain["pts"]
	var link_samples := _sample_curve_by_spacing(c_pts, smooth_chain["rads"], 0.048, 0.012, 0.012)
	var link_mesh := TorusMesh.new()
	link_mesh.inner_radius = 0.013; link_mesh.outer_radius = 0.022; link_mesh.rings = 10; link_mesh.ring_segments = 5
	for k in range(link_samples.size()):
		var p_curr: Vector3 = link_samples[k]["pos"]
		var p_prev: Vector3 = link_samples[maxi(k - 1, 0)]["pos"]
		var p_next: Vector3 = link_samples[mini(k + 1, link_samples.size() - 1)]["pos"]
		var tang := (p_next - p_prev).normalized()
		var ang_z := atan2(tang.y, tang.x) - PI * 0.5
		var lk := MeshInstance3D.new()
		lk.mesh = link_mesh
		lk.material_override = rose_gold
		lk.position = p_curr
		lk.scale = Vector3(0.72, 1.0, 1.38)
		# Alternating orthogonal interlocking oval links aligned cleanly to chain tangent!
		var basis := Basis(Vector3(0, 0, 1), ang_z) * Basis(Vector3(1, 0, 0), PI * 0.5)
		if k % 2 == 1:
			basis = basis * Basis(Vector3(0, 0, 1), PI * 0.5)
		lk.basis = basis.scaled(Vector3(0.72, 1.0, 1.38))
		pendant.add_child(lk)


func _catmull_rom_closed_2d(pts: Array[Vector2], subdiv: int = 4) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n := pts.size()
	if n < 3:
		return pts
	for i in range(n):
		var p0: Vector2 = pts[(i - 1 + n) % n]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[(i + 1) % n]
		var p3: Vector2 = pts[(i + 2) % n]
		for s in range(subdiv):
			var t := float(s) / float(subdiv)
			var t2 := t * t
			var t3 := t2 * t
			var p := 0.5 * (
				(2.0 * p1)
				+ (-p0 + p2) * t
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
			)
			out.append(p)
	return out


func _build_extruded_plate(parent: Node3D, pts_cw: Array[Vector2], half_z: float, center_2d: Vector2, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cf := Vector3(center_2d.x, center_2d.y, half_z)
	var cb := Vector3(center_2d.x, center_2d.y, -half_z)
	var n := pts_cw.size()
	for i in range(n):
		var ni := (i + 1) % n
		var p0 := pts_cw[i]
		var p1 := pts_cw[ni]
		var p0_f := Vector3(p0.x, p0.y, half_z)
		var p1_f := Vector3(p1.x, p1.y, half_z)
		var p0_b := Vector3(p0.x, p0.y, -half_z)
		var p1_b := Vector3(p1.x, p1.y, -half_z)
		# Crisp mirror-flat Front (+Z) & Back (-Z) enamel/metal faces (no radial rim normal bleed!)
		st.set_smooth_group(-1)
		st.add_vertex(cf); st.add_vertex(p0_f); st.add_vertex(p1_f)
		st.add_vertex(cb); st.add_vertex(p1_b); st.add_vertex(p0_b)
		# Smoothly shaded curved outer rim wall
		st.set_smooth_group(1)
		st.add_vertex(p0_f); st.add_vertex(p0_b); st.add_vertex(p1_b)
		st.add_vertex(p0_f); st.add_vertex(p1_b); st.add_vertex(p1_f)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_guitar_charm(with_cord: bool = true) -> void:
	## Silver-rimmed golden-ochre & cream enamel miniature Acoustic Guitar pendant with black braided cord!
	var silver := _mat(Color(0.88, 0.91, 0.96), 0.14, 0.90, Color(0.75, 0.80, 0.88), 0.14)
	var ochre := HomeFurniture3D.wood_mat(Color("b98140"),4.)
	var cream := _mat(Color(0.92, 0.86, 0.72), 0.24, 0.06, Color(0.84, 0.78, 0.62), 0.14)
	var ebony := _mat(Color(0.13, 0.12, 0.14), 0.42, 0.12)
	var rosewood := HomeFurniture3D.wood_mat(Color("693523"),6.)
	var hole_dark := _mat(Color(0.14, 0.08, 0.06), 0.85, 0.0)
	var label_red := _mat(Color(0.82, 0.22, 0.18), 0.52, 0.0, Color(0.65, 0.14, 0.10), 0.08)
	var label_ivory := _mat(Color(0.90, 0.85, 0.75), 0.50, 0.0, Color(0.80, 0.75, 0.65), 0.08)
	var rosette_gold := _mat(Color(0.72, 0.50, 0.22), 0.35, 0.35)
	var cord_black := _mat(Color(0.12, 0.11, 0.13), 0.88, 0.04)

	var charm := Node3D.new()
	charm.position = Vector3(0.0, -0.02, 0.0)
	charm.rotation_degrees = Vector3(0.0, 0.0, -11.0)
	charm.scale = Vector3(1.06, 1.06, 1.06)
	visual_pivot.add_child(charm)

	# 1. Dreadnought Acoustic Guitar Body (CW 2D contour -> smooth Catmull-Rom extruded plates)
	var body_ctrl: Array[Vector2] = [
		Vector2(0.000, -0.030),  # neck heel center
		Vector2(0.125, -0.036),  # right upper shoulder
		Vector2(0.192, -0.085),  # right upper bout
		Vector2(0.172, -0.195),  # right gentle waist
		Vector2(0.242, -0.340),  # right plump lower bout
		Vector2(0.208, -0.468),  # right bottom corner
		Vector2(0.095, -0.516),  # right bottom flat-curve
		Vector2(0.000, -0.522),  # bottom center
		Vector2(-0.095, -0.516), # left bottom flat-curve
		Vector2(-0.208, -0.468), # left bottom corner
		Vector2(-0.242, -0.340), # left plump lower bout
		Vector2(-0.172, -0.195), # left gentle waist
		Vector2(-0.192, -0.085), # left upper bout
		Vector2(-0.125, -0.036), # left upper shoulder
	]
	var body_center := Vector2(0.0, -0.285)
	var body_silver_pts := _catmull_rom_closed_2d(body_ctrl, 4)
	_build_extruded_plate(charm, body_silver_pts, 0.038, body_center, silver)

	# Golden-ochre enamel outer body face inset cleanly inside a razor-crisp silver bezel!
	var body_ochre_pts: Array[Vector2] = []
	for p in body_silver_pts:
		body_ochre_pts.append(body_center.lerp(p, 0.955))
	_build_extruded_plate(charm, body_ochre_pts, 0.043, body_center, ochre)

	# 2. Iconic Teardrop / Pick-Shaped Silver-Rimmed Cream Spruce Inlay!
	var inlay_ctrl: Array[Vector2] = [
		Vector2(0.000, -0.098),  # top apex right below fretboard end
		Vector2(0.068, -0.155),
		Vector2(0.132, -0.258),
		Vector2(0.168, -0.365),
		Vector2(0.132, -0.442),
		Vector2(0.000, -0.468),  # curved bottom base
		Vector2(-0.132, -0.442),
		Vector2(-0.168, -0.365),
		Vector2(-0.132, -0.258),
		Vector2(-0.068, -0.155),
	]
	var inlay_center := Vector2(0.0, -0.320)
	var inlay_rim_pts := _catmull_rom_closed_2d(inlay_ctrl, 4)
	_build_extruded_plate(charm, inlay_rim_pts, 0.049, inlay_center, silver)

	var inlay_cream_pts: Array[Vector2] = []
	for p in inlay_rim_pts:
		inlay_cream_pts.append(inlay_center.lerp(p, 0.935))
	_build_extruded_plate(charm, inlay_cream_pts, 0.052, inlay_center, cream)

	# 3. Soundhole with Golden Rosette, Red/Cream Interior Label & Rosewood Bridge (both faces!)
	var hole_y := -0.238
	var bridge_y := -0.378
	for z_s in [-1.0, 1.0]:
		var zs: float = float(z_s)

		# Rosette outer decorative ring
		var ros := MeshInstance3D.new()
		var rsm := CylinderMesh.new()
		rsm.top_radius = 0.072; rsm.bottom_radius = 0.072; rsm.height = 0.006; rsm.radial_segments = 24
		ros.mesh = rsm; ros.material_override = rosette_gold
		ros.position = Vector3(0.0, hole_y, zs * 0.052)
		ros.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		charm.add_child(ros)

		# Dark soundhole recess
		var sh := MeshInstance3D.new()
		var shm := CylinderMesh.new()
		shm.top_radius = 0.058; shm.bottom_radius = 0.058; shm.height = 0.006; shm.radial_segments = 24
		sh.mesh = shm; sh.material_override = hole_dark
		sh.position = Vector3(0.0, hole_y, zs * 0.0545)
		sh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		charm.add_child(sh)

		# Classic miniature ivory & crimson-red interior guitar label peeking cleanly inside the soundhole!
		_box(charm, Vector3(0.0, hole_y + 0.004, zs * 0.057), Vector3(0.064, 0.024, 0.003), label_ivory)
		_box(charm, Vector3(0.0, hole_y - 0.022, zs * 0.0575), Vector3(0.058, 0.020, 0.003), label_red)

		# Dark rosewood acoustic bridge + white saddle strip + 6 mini bridge pins
		_box(charm, Vector3(0.0, bridge_y, zs * 0.057), Vector3(0.165, 0.036, 0.012), rosewood)
		_box(charm, Vector3(0.0, bridge_y + 0.006, zs * 0.063), Vector3(0.105, 0.009, 0.005), label_ivory)
		for p_idx in range(6):
			var px := lerpf(-0.044, 0.044, float(p_idx) / 5.0)
			_sphere(charm, Vector3(px, bridge_y - 0.007, zs * 0.063), Vector3(0.011, 0.011, 0.008), label_ivory, 6, 4)

	# 4. Slim Silver-Framed Neck, Ebony Fretboard, Silver Frets & 6 Strings!
	# Neck metallic backing (slight taper from heel y=-0.16 up to nut y=0.35)
	_box(charm, Vector3(0.0, 0.105, 0.0), Vector3(0.090, 0.50, 0.058), silver)
	# Ebony fretboard on front & back
	for z_s in [-1.0, 1.0]:
		var zs: float = float(z_s)
		_box(charm, Vector3(0.0, 0.095, zs * 0.036), Vector3(0.074, 0.50, 0.022), ebony)
		# 12 crisp silver fret bars along the fretboard
		for f_idx in range(12):
			var fy := lerpf(-0.135, 0.325, float(f_idx) / 11.0)
			_box(charm, Vector3(0.0, fy, zs * 0.049), Vector3(0.076, 0.006, 0.006), silver)
		# Crisp white/silver nut at top of fretboard
		_box(charm, Vector3(0.0, 0.350, zs * 0.050), Vector3(0.084, 0.012, 0.008), silver)
		# 6 fine gleaming silver guitar strings running from bridge over soundhole & fretboard!
		for s_idx in range(6):
			var u := float(s_idx) / 5.0
			var sx := lerpf(-0.032, 0.032, u)
			_box(charm, Vector3(sx, -0.012, zs * 0.059), Vector3(0.0045, 0.735, 0.004), silver)

	# 5. Polished Silver Headstock + 6 Tuning Posts & Side Peg Paddles!
	_box(charm, Vector3(0.0, 0.448, 0.0), Vector3(0.112, 0.195, 0.052), silver)
	for row_idx in range(3):
		var ty := lerpf(0.392, 0.505, float(row_idx) / 2.0)
		for side in [-1.0, 1.0]:
			var sx_f: float = float(side)
			# Circular tuning post button on front & back of headstock
			for z_s in [-1.0, 1.0]:
				var post := MeshInstance3D.new()
				var pm := CylinderMesh.new()
				pm.top_radius = 0.015; pm.bottom_radius = 0.015; pm.height = 0.014; pm.radial_segments = 10
				post.mesh = pm; post.material_override = ebony
				post.position = Vector3(sx_f * 0.030, ty, float(z_s) * 0.026)
				post.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				charm.add_child(post)
				var cap := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.009; cm.bottom_radius = 0.009; cm.height = 0.016; cm.radial_segments = 10
				cap.mesh = cm; cap.material_override = silver
				cap.position = Vector3(sx_f * 0.030, ty, float(z_s) * 0.027)
				cap.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				charm.add_child(cap)
			# Side tuning peg shaft + oval paddle
			_box(charm, Vector3(sx_f * 0.068, ty, 0.0), Vector3(0.026, 0.010, 0.010), silver)
			_sphere(charm, Vector3(sx_f * 0.084, ty, 0.0), Vector3(0.020, 0.030, 0.014), silver, 8, 6)

	if not with_cord:
		return

	# 6. Keychain Bail Ring, Clasp & Coiled Black Braided Cord Loop!
	# Small metallic bail ring on the upper-left guitar shoulder / neck heel (matching the photo!)
	var bail := MeshInstance3D.new()
	var btm := TorusMesh.new()
	btm.inner_radius = 0.022; btm.outer_radius = 0.036; btm.rings = 14; btm.ring_segments = 6
	bail.mesh = btm; bail.material_override = silver
	bail.position = Vector3(-0.088, 0.008, 0.0)
	bail.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	charm.add_child(bail)

	# Interlocking oval silver keychain split-ring hanging to the upper-left
	var k_ring := MeshInstance3D.new()
	var ktm := TorusMesh.new()
	ktm.inner_radius = 0.056; ktm.outer_radius = 0.072; ktm.rings = 18; ktm.ring_segments = 7
	k_ring.mesh = ktm; k_ring.material_override = silver
	k_ring.position = Vector3(-0.155, 0.055, -0.015)
	k_ring.rotation_degrees = Vector3(72.0, 26.0, 38.0)
	charm.add_child(k_ring)

	# Sleek silver cord-end crimp ferrule clamping the black braided cord smoothly onto the split-ring!
	var crimp := MeshInstance3D.new()
	var crm := CylinderMesh.new()
	crm.top_radius = 0.022; crm.bottom_radius = 0.022; crm.height = 0.044; crm.radial_segments = 10
	crimp.mesh = crm; crimp.material_override = silver
	crimp.position = Vector3(-0.185, 0.112, -0.022)
	crimp.rotation_degrees = Vector3(0.0, 0.0, 24.0)
	charm.add_child(crimp)

	# Graceful coiled black braided necklace/bag cord looping from the silver crimp up past the headstock!
	var cord_ctrl: Array[Vector3] = [
		Vector3(-0.185, 0.112, -0.022),
		Vector3(-0.330, 0.195, -0.040),
		Vector3(-0.370, 0.375, -0.055),
		Vector3(-0.240, 0.565, -0.045),
		Vector3(-0.065, 0.625, -0.025),
		Vector3(0.115, 0.540, -0.035),
		Vector3(0.165, 0.365, -0.055),
		Vector3(0.055, 0.220, -0.058),
		Vector3(-0.125, 0.140, -0.035),
		Vector3(-0.185, 0.112, -0.022),
	]
	var cord_rads: Array[float] = [0.015, 0.016, 0.016, 0.016, 0.016, 0.016, 0.016, 0.016, 0.016, 0.015]
	var smooth_cord := _catmull_rom_subdivide(cord_ctrl, cord_rads, 5)
	_build_swept_wire(charm, smooth_cord["pts"], smooth_cord["rads"], cord_black, 8)


func _build_star_pendant() -> void:
	var gold := _mat(Color(1.0, 0.84, 0.24), 0.22, 0.70, Color(1.0, 0.80, 0.20), 0.55)
	var cord := _mat(Color(0.24, 0.18, 0.16), 0.85)

	# 3D Extruded 5-Pointed Star
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cf := Vector3(0, 0, 0.09)
	var cb := Vector3(0, 0, -0.09)
	var ring: Array[Vector3] = []
	for i in range(10):
		var a := PI * 0.5 + float(i) * PI / 5.0
		var r := 0.36 if i % 2 == 0 else 0.16
		ring.append(Vector3(cos(a) * r, sin(a) * r, 0))
	for i in range(10):
		var n := (i + 1) % 10
		st.add_vertex(cf); st.add_vertex(ring[i]); st.add_vertex(ring[n])
		st.add_vertex(cb); st.add_vertex(ring[n]); st.add_vertex(ring[i])
	st.generate_normals()
	var star := MeshInstance3D.new()
	star.mesh = st.commit()
	star.material_override = gold
	visual_pivot.add_child(star)

	# Gold top jump ring + necklace cord loop
	var bail := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.045
	tm.outer_radius = 0.075
	bail.mesh = tm
	bail.material_override = gold
	bail.position = Vector3(0, 0.35, 0)
	bail.rotation_degrees = Vector3(90, 0, 0)
	visual_pivot.add_child(bail)

	var neck_loop := MeshInstance3D.new()
	var lm := TorusMesh.new()
	lm.inner_radius = 0.18
	lm.outer_radius = 0.205
	neck_loop.mesh = lm
	neck_loop.material_override = cord
	neck_loop.position = Vector3(0, 0.56, 0)
	neck_loop.rotation_degrees = Vector3(90, 0, 0)
	neck_loop.scale = Vector3(0.85, 1.0, 1.25)
	visual_pivot.add_child(neck_loop)


func _build_strawberry_clip() -> void:
	var berry_red := _mat(Color(0.96, 0.17, 0.27), 0.20, 0.05, Color(0.92, 0.14, 0.22), 0.20)
	var leaf_green := _mat(Color(0.24, 0.76, 0.32), 0.42, 0.0, Color(0.18, 0.58, 0.24), 0.12)
	var seed_gold := _mat(Color(1.0, 0.91, 0.48), 0.28, 0.0, Color(1.0, 0.86, 0.36), 0.35)
	var clip_pink := _mat(Color(1.0, 0.78, 0.86), 0.20, 0.22, Color(1.0, 0.74, 0.82), 0.14)
	var pearl_mat := _mat(Color(1.0, 0.98, 0.96), 0.12, 0.15, Color(1.0, 0.96, 0.90), 0.22)
	var metal := _mat(Color(0.90, 0.90, 0.94), 0.16, 0.88)
	var flower_center := _mat(Color(1.0, 0.84, 0.22), 0.30, 0.0, Color(1.0, 0.80, 0.18), 0.35)

	var group := Node3D.new()
	group.rotation_degrees = Vector3(0, 0, -14)
	visual_pivot.add_child(group)

	# 1. Rounded glossy pastel-pink BB Hairclip bar (curved pill silhouette + metal clasp)
	var bar_seg := MeshInstance3D.new()
	var bcm := CapsuleMesh.new()
	bcm.radius = 0.068
	bcm.height = 0.86
	bcm.radial_segments = 14
	bcm.rings = 6
	bar_seg.mesh = bcm
	bar_seg.material_override = clip_pink
	bar_seg.rotation_degrees = Vector3(0, 0, 90)
	bar_seg.scale = Vector3(1.0, 1.0, 0.45)
	bar_seg.position = Vector3(0.08, -0.02, -0.10)
	group.add_child(bar_seg)

	# Underside sleek metallic clip bar + tiny hinge
	var clasp := MeshInstance3D.new()
	var clm := CapsuleMesh.new()
	clm.radius = 0.032
	clm.height = 0.78
	clm.radial_segments = 10
	clasp.mesh = clm
	clasp.material_override = metal
	clasp.rotation_degrees = Vector3(0, 0, 90)
	clasp.scale = Vector3(1.0, 1.0, 0.45)
	clasp.position = Vector3(0.08, -0.02, -0.145)
	group.add_child(clasp)

	# 3 cute lustrous mini pearls decorating the right side of the hairpin bar!
	for px in [0.23, 0.33, 0.42]:
		var sz := 0.080 if px < 0.36 else 0.064
		_sphere(group, Vector3(px, -0.015, -0.055), Vector3(sz, sz, sz), pearl_mat, 12, 8)

	# 2. Smooth Lathe-Sculpted Heart-Tapered 3D Strawberry perched cleanly IN FRONT of the clip!
	var berry_holder := Node3D.new()
	berry_holder.position = Vector3(-0.15, 0.02, 0.085)
	berry_holder.rotation_degrees = Vector3(0, 0, 10)
	group.add_child(berry_holder)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 16
	var segs := 22
	var berry_h := 0.44
	var ring_verts: Array = []

	for r_idx in range(rings + 1):
		var v := float(r_idx) / float(rings)  # 0.0 = rounded bottom tip, 1.0 = top calyx center
		var y := -berry_h * 0.52 + v * berry_h
		var rad := _strawberry_radius(v)
		var row: Array[Vector3] = []
		for s_idx in range(segs):
			var ang := float(s_idx) / float(segs) * TAU
			row.append(Vector3(cos(ang) * rad, y, sin(ang) * rad * 0.86))
		ring_verts.append(row)

	for r_idx in range(rings):
		var row0: Array = ring_verts[r_idx]
		var row1: Array = ring_verts[r_idx + 1]
		for s_idx in range(segs):
			var ns := (s_idx + 1) % segs
			var a: Vector3 = row0[s_idx]
			var b: Vector3 = row0[ns]
			var c: Vector3 = row1[ns]
			var d: Vector3 = row1[s_idx]
			# Outward-facing CCW winding!
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)

	st.generate_normals()
	var berry_mesh := MeshInstance3D.new()
	berry_mesh.mesh = st.commit()
	berry_mesh.material_override = berry_red
	berry_holder.add_child(berry_mesh)

	# 3. 20 Golden Teardrop Strawberry Seeds hugging the exact surface (front & back!)
	for row_cfg in [
		[0.24, 5, 0.15],
		[0.48, 7, 0.45],
		[0.70, 8, 0.22],
	]:
		var vv: float = row_cfg[0]
		var cnt: int = row_cfg[1]
		var off: float = row_cfg[2]
		var yy := -berry_h * 0.52 + vv * berry_h
		var rr := _strawberry_radius(vv) + 0.005
		for i in range(cnt):
			var ang := float(i) / float(cnt) * TAU + off
			var spos := Vector3(cos(ang) * rr, yy, sin(ang) * rr * 0.86)
			var sd := _sphere(berry_holder, spos, Vector3(0.022, 0.036, 0.018), seed_gold, 8, 6)
			sd.rotation.y = -ang + PI * 0.5

	# 4. Sculpted 6-Leaf Curved Emerald Calyx Crown + Curved Stem
	for i in range(6):
		var ang := float(i) / 6.0 * TAU + 0.15
		var leaf := _make_curved_leaf_mesh()
		var lm := MeshInstance3D.new()
		lm.mesh = leaf
		lm.material_override = leaf_green
		lm.position = Vector3(0, berry_h * 0.46, 0)
		lm.rotation = Vector3(0.0, ang, 0.0)
		berry_holder.add_child(lm)

	var stem := MeshInstance3D.new()
	var stm := CylinderMesh.new()
	stm.top_radius = 0.018; stm.bottom_radius = 0.026; stm.height = 0.11; stm.radial_segments = 8
	stem.mesh = stm
	stem.material_override = leaf_green
	stem.position = Vector3(0.015, berry_h * 0.56, 0)
	stem.rotation_degrees = Vector3(0, 0, -16)
	berry_holder.add_child(stem)

	# 5. Tiny White 5-Petal Strawberry Blossom tucked beside the berry on the clip!
	var blossom := Node3D.new()
	blossom.position = Vector3(0.11, 0.06, -0.02)
	blossom.rotation_degrees = Vector3(8, -10, 0)
	group.add_child(blossom)
	for i in range(5):
		var a := float(i) / 5.0 * TAU
		_sphere(blossom, Vector3(cos(a) * 0.052, sin(a) * 0.052, 0.0), Vector3(0.070, 0.070, 0.036), pearl_mat, 10, 6)
	_sphere(blossom, Vector3(0, 0, 0.018), Vector3(0.050, 0.050, 0.040), flower_center, 10, 6)


func _strawberry_radius(v: float) -> float:
	# Smooth cute cartoon strawberry silhouette: rounded bottom tip -> plump cheeks -> broad rounded shoulder!
	var vs: Array[float] = [0.00, 0.07, 0.22, 0.45, 0.68, 0.84, 0.94, 1.00]
	var rs: Array[float] = [0.002, 0.080, 0.138, 0.195, 0.224, 0.205, 0.132, 0.002]
	if v <= 0.0:
		return 0.002
	if v >= 1.0:
		return 0.002
	for i in range(vs.size() - 1):
		if v >= vs[i] and v <= vs[i + 1]:
			var u := (v - vs[i]) / (vs[i + 1] - vs[i])
			var smooth_u := 0.5 - 0.5 * cos(u * PI)
			return lerpf(rs[i], rs[i + 1], smooth_u)
	return 0.002


func _make_curved_leaf_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p0 := Vector3(0.0, 0.025, 0.0)
	var p1l := Vector3(0.09, 0.040, -0.048)
	var p1r := Vector3(0.09, 0.040, 0.048)
	var p1c := Vector3(0.09, 0.055, 0.0)
	var tip := Vector3(0.21, -0.018, 0.0)

	# Two arched facets creating a sculpted 3D curved leaf with central rib!
	st.add_vertex(p0); st.add_vertex(p1c); st.add_vertex(p1l)
	st.add_vertex(p0); st.add_vertex(p1r); st.add_vertex(p1c)
	st.add_vertex(p1l); st.add_vertex(p1c); st.add_vertex(tip)
	st.add_vertex(p1c); st.add_vertex(p1r); st.add_vertex(tip)
	# Underside
	st.add_vertex(p0); st.add_vertex(p1l); st.add_vertex(p1c)
	st.add_vertex(p0); st.add_vertex(p1c); st.add_vertex(p1r)
	st.add_vertex(p1l); st.add_vertex(tip); st.add_vertex(p1c)
	st.add_vertex(p1c); st.add_vertex(tip); st.add_vertex(p1r)

	st.generate_normals()
	return st.commit()


func _build_earbuds_case() -> void:
	var shell := _mat(Color("cdcdd1"),.275,.073)
	var trim := _mat(Color("556479"),.38,.45)
	var gold := _mat(Color("c7a15d"),.22,.56)
	var led := _mat(Color("64ecbf"),.26,0.,Color("50e6a7"),.72)
	var body := visual_pivot
	# Split ceramic case with a recessed joint, rear hinge and cable socket.
	CraftMesh.block(body,Vector3(0,-.076,0),Vector3(.474,.269,.262),shell,.088)
	CraftMesh.block(body,Vector3(0,.064,0),Vector3(.458,.045,.246),trim,.021)
	CraftMesh.block(body,Vector3(0,.134,0),Vector3(.473,.137,.262),shell,.059)
	CraftMesh.block(body,Vector3(0,.06,-.131),Vector3(.262,.052,.022),gold,.009)
	CraftMesh.block(body,Vector3(0,.057,.127),Vector3(.144,.016,.009),trim,.004)
	CraftMesh.block(body,Vector3(0,-.209,0),Vector3(.095,.01,.036),trim,.004)
	CraftMesh.block(body,Vector3(0,-.214,0),Vector3(.063,.008,.019),_mat(Color("1b1923")))
	_sphere(body,Vector3(0,.006,.131),Vector3(.044,.044,.011),trim)
	_sphere(body,Vector3(0,.006,.137),Vector3(.027,.027,.009),led)
	var star := CraftMesh.new()
	for i in range(8):
		var a := i*PI*.25
		var c := Vector3(0,-.09,.132)
		var t := Vector3(cos(a),sin(a),0)
		var w := Vector3(-t.y,t.x,0)
		star.tri(c-w*.009,c+t*(.042 if i%2==0 else .023),c+w*.009,Color("b08949"),Vector3.BACK)
	CraftMesh.put(body,star.mesh())
	var loop := TorusMesh.new()
	loop.inner_radius = .026
	loop.outer_radius = .037
	CraftMesh.put(body,loop,Vector3(.251,-.031,0),gold).rotation.x = PI*.5


func _build_glasses_case() -> void:
	var case_mat := _mat(Color(0.70, 0.88, 0.98), 0.22, 0.1, Color(0.6, 0.85, 1.0), 0.22, 0.88)
	var rim := _mat(Color(0.42, 0.52, 0.65), 0.4, 0.4)
	var icon_g := _mat(Color(0.96, 0.98, 1.0), 0.2)

	_sphere(visual_pivot, Vector3.ZERO, Vector3(0.68, 0.28, 0.34), case_mat, 18, 12)
	_sphere(visual_pivot, Vector3.ZERO, Vector3(0.688, 0.035, 0.348), rim, 18, 8)
	# Mini glasses emblem on top of the case
	for sx in [-0.08, 0.08]:
		_box(visual_pivot, Vector3(sx, 0.14, 0.0), Vector3(0.11, 0.02, 0.08), icon_g)
	_box(visual_pivot, Vector3(0, 0.14, 0.0), Vector3(0.06, 0.02, 0.02), icon_g)


func _milk_cup_outer_r(y: float) -> float:
	## Exact parametric outer radius of the 1点点 tall cold drink cup for y in [-0.270, +0.262]!
	if y < -0.256:
		var u := clampf((y + 0.270) / 0.014, 0.0, 1.0)
		return lerpf(0.135, 0.146, sin(u * PI * 0.5))
	var u2 := clampf((y + 0.256) / 0.518, 0.0, 1.0)
	var base_r := lerpf(0.146, 0.215, u2)
	# Subtle molded horizontal cup shoulder ridges (integrated smoothly into cup wall — zero floating rings!)
	var upper_bead := 0.0030 * exp(-pow((y - 0.186) / 0.009, 2.0))
	var lower_bead := 0.0024 * exp(-pow((y + 0.208) / 0.008, 2.0))
	return base_r + upper_bead + lower_bead


func _make_beveled_cube_mesh(half_ext: Vector3, bevel_pow: float = 0.34, segs: int = 12, rings: int = 8) -> ArrayMesh:
	## Smooth superellipsoid / pillow-beveled cube mesh for realistic glossy ice cubes & chewy coconut jelly (椰果)!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[Array] = []
	for ri in range(rings + 1):
		var v := float(ri) / float(rings)
		var phi := lerpf(-PI * 0.5, PI * 0.5, v)
		var sp := sin(phi); var cp := cos(phi)
		var py := signf(sp) * pow(absf(sp), bevel_pow) * half_ext.y
		var row: Array[Vector3] = []
		for si in range(segs):
			var a := float(si) / float(segs) * TAU
			var ca := cos(a); var sa := sin(a)
			var rx := cp * ca
			var rz := cp * sa
			var px := signf(rx) * pow(absf(rx), bevel_pow) * half_ext.x
			var pz := signf(rz) * pow(absf(rz), bevel_pow) * half_ext.z
			row.append(Vector3(px, py, pz))
		rows.append(row)
	for ri in range(rings):
		for si in range(segs):
			var sn := (si + 1) % segs
			var a: Vector3 = rows[ri][si]; var b: Vector3 = rows[ri][sn]
			var c: Vector3 = rows[ri + 1][sn]; var d: Vector3 = rows[ri + 1][si]
			# Outward-facing CCW winding (since angle a advances clockwise in XZ when viewed from +Y)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
			st.add_vertex(a); st.add_vertex(d); st.add_vertex(c)
	st.index()
	st.generate_normals()
	return st.commit()


func _add_curved_cup_text(
	parent: Node3D,
	text_str: String,
	y_pos: float,
	center_ang: float,
	char_ang_step: float,
	font_sz: int,
	px_sz: float,
	col: Color
) -> void:
	## Conforms each glyph flush onto the curved conical cup wall so it NEVER floats or distorts from side angles!
	var n := text_str.length()
	var r := _milk_cup_outer_r(y_pos) + 0.0022
	var taper_rad := atan2(0.215 - 0.146, 0.518)
	var half_n := float(n - 1) * 0.5
	for i in range(n):
		var ch := text_str.substr(i, 1)
		if ch == " ":
			continue
		var theta := center_ang + (float(i) - half_n) * char_ang_step
		var lbl := Label3D.new()
		lbl.text = ch
		lbl.font_size = font_sz
		lbl.pixel_size = px_sz
		lbl.modulate = col
		lbl.outline_size = 0
		lbl.double_sided = false
		lbl.render_priority = 4
		lbl.position = Vector3(sin(theta) * r, y_pos, cos(theta) * r)
		lbl.basis = Basis(Vector3.UP, theta) * Basis(Vector3.RIGHT, -taper_rad)
		parent.add_child(lbl)


func _build_milk_tea() -> void:
	## Boutique Product-Grade 1点点 「藏青盐咸奶绿」 (TA's favorite!):
	## - Single continuous 48-seg lathed crystal PP cup with thick molded base, integrated ribs & rolled lip.
	## - 100% wall-to-wall creamy milky-ivory salty green milk tea (ZERO empty bottom voids!).
	## - 3 densely packed staggered tiers + bottom floor of glossy pillow-beveled translucent coconut jelly (椰果)
	##   pressed flush inside the clear lower cup wall.
	## - 9 beveled glossy translucent ice cubes emerging organically out of an undulating creamy foam meniscus.
	## - Conformal curved emerald-green "1 點點 / 藏青盐咸奶绿" print wrapping seamlessly around the cone!
	const WALL_THICK := 0.0042
	var vmat_tea := _make_vcol_mat(0.32, 0.24)
	var cup_clear := _mat(Color(0.95, 0.98, 1.0), 0.07, 0.04, Color.BLACK, 0.0, 0.20)
	cup_clear.clearcoat_enabled = true
	cup_clear.clearcoat = 0.90
	cup_clear.render_priority = 2
	var rim_clear := _mat(Color(0.96, 0.99, 1.0), 0.08, 0.04, Color.BLACK, 0.0, 0.42)
	rim_clear.clearcoat_enabled = true
	rim_clear.clearcoat = 0.85
	rim_clear.render_priority = 3

	var jelly_a := _mat(Color(0.93, 0.92, 0.85), 0.14, 0.02, Color.BLACK, 0.0, 0.90)
	jelly_a.clearcoat_enabled = true
	jelly_a.clearcoat = 0.82
	jelly_a.render_priority = 0
	var jelly_b := _mat(Color(0.87, 0.91, 0.82), 0.16, 0.02, Color.BLACK, 0.0, 0.88)
	jelly_b.clearcoat_enabled = true
	jelly_b.clearcoat = 0.78
	jelly_b.render_priority = 0

	var ice_a := _mat(Color(0.85, 0.78, 0.69), 0.06, 0.04, Color.BLACK, 0.0, 0.80)
	ice_a.clearcoat_enabled = true
	ice_a.clearcoat = 0.98
	ice_a.render_priority = 1
	var ice_b := _mat(Color(0.91, 0.87, 0.81), 0.05, 0.04, Color.BLACK, 0.0, 0.70)
	ice_b.clearcoat_enabled = true
	ice_b.clearcoat = 0.98
	ice_b.render_priority = 1

	# =========================================================================
	# 1. FULL-HEIGHT Seamless Creamy Salty Milk Green Tea (y = -0.255 -> +0.248)
	#    Outward-facing CCW normals! Lower band recessed smoothly behind packed 椰果 cubes so ZERO hollow void!
	# =========================================================================
	var st_tea := SurfaceTool.new()
	st_tea.begin(Mesh.PRIMITIVE_TRIANGLES)
	var t_segs := 48
	var t_profile: Array[Array] = [
		# [y, radius_recess, color] — warm creamy ivory-beige salty green milk tea (zero chalky blowout!)
		[-0.255, 0.0110, Color(0.71, 0.66, 0.60)],
		[-0.242, 0.0095, Color(0.73, 0.68, 0.62)],
		[-0.195, 0.0090, Color(0.75, 0.70, 0.64)],
		[-0.154, 0.0075, Color(0.77, 0.72, 0.66)],
		[-0.140, 0.0018, Color(0.79, 0.74, 0.68)],
		[0.020,  0.0018, Color(0.81, 0.76, 0.71)],
		[0.180,  0.0018, Color(0.83, 0.79, 0.74)],
		[0.248,  0.0020, Color(0.86, 0.82, 0.77)],
	]
	var t_rings: Array[Array] = []
	var t_cols: Array[Color] = []
	for p_item in t_profile:
		var yy: float = float(p_item[0])
		var rec: float = float(p_item[1])
		var rr: float = _milk_cup_outer_r(yy) - WALL_THICK - rec
		var row: Array[Vector3] = []
		for s in range(t_segs):
			var a := float(s) / float(t_segs) * TAU
			row.append(Vector3(cos(a) * rr, yy, sin(a) * rr))
		t_rings.append(row)
		t_cols.append(p_item[2])

	for i in range(t_rings.size() - 1):
		for s in range(t_segs):
			var sn := (s + 1) % t_segs
			# Outward-facing CCW winding around Y-axis!
			st_tea.set_color(t_cols[i]); st_tea.add_vertex(t_rings[i][s])
			st_tea.set_color(t_cols[i + 1]); st_tea.add_vertex(t_rings[i + 1][sn])
			st_tea.set_color(t_cols[i + 1]); st_tea.add_vertex(t_rings[i + 1][s])
			st_tea.set_color(t_cols[i]); st_tea.add_vertex(t_rings[i][s])
			st_tea.set_color(t_cols[i]); st_tea.add_vertex(t_rings[i][sn])
			st_tea.set_color(t_cols[i + 1]); st_tea.add_vertex(t_rings[i + 1][sn])

	# Outward-facing bottom floor cap (-Y normal) & creamy top meniscus cap (+Y normal)!
	var bot_c := Vector3(0.0, -0.255, 0.0)
	for s in range(t_segs):
		var sn := (s + 1) % t_segs
		st_tea.set_color(t_cols[0]); st_tea.add_vertex(bot_c); st_tea.add_vertex(t_rings[0][sn]); st_tea.add_vertex(t_rings[0][s])
	var top_i := t_rings.size() - 1
	var top_c := Vector3(0.0, 0.254, 0.0)
	for s in range(t_segs):
		var sn := (s + 1) % t_segs
		st_tea.set_color(Color(0.89, 0.86, 0.81)); st_tea.add_vertex(top_c)
		st_tea.set_color(t_cols[top_i]); st_tea.add_vertex(t_rings[top_i][s])
		st_tea.set_color(t_cols[top_i]); st_tea.add_vertex(t_rings[top_i][sn])

	st_tea.index(); st_tea.generate_normals()
	var tea_mi := MeshInstance3D.new()
	tea_mi.mesh = st_tea.commit(); tea_mi.material_override = vmat_tea
	visual_pivot.add_child(tea_mi)

	# =========================================================================
	# 2. Densely Packed Wall-to-Wall Translucent Coconut Jelly Cubes (椰果)
	#    3 interlocked peripheral tiers + full wall-to-wall bottom floor mosaic (ZERO gaps from ANY angle!)
	# =========================================================================
	var jelly_mesh := _make_beveled_cube_mesh(Vector3(0.023, 0.017, 0.021), 0.34, 10, 6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261203

	var tier_cfgs := [
		[-0.242, 16, 0.0],
		[-0.209, 17, 0.19],
		[-0.174, 18, 0.09],
	]
	var taper_deg := rad_to_deg(atan2(0.215 - 0.146, 0.518))
	for t_idx in range(tier_cfgs.size()):
		var ty: float = float(tier_cfgs[t_idx][0])
		var cnt: int = int(tier_cfgs[t_idx][1])
		var phase: float = float(tier_cfgs[t_idx][2])
		var r_inner := _milk_cup_outer_r(ty) - WALL_THICK
		for k in range(cnt):
			var a := float(k) / float(cnt) * TAU + phase + rng.randf_range(-0.04, 0.04)
			var sx := rng.randf_range(0.92, 1.12)
			var sy := rng.randf_range(0.88, 1.06)
			var sz := rng.randf_range(0.82, 0.96)
			# Account for rotated corner radius so every packed 椰果 cube stays 100% INSIDE the clear cup glass!
			var place_r := r_inner - (0.021 * sz * 1.16) - 0.0022
			var mi := MeshInstance3D.new()
			mi.mesh = jelly_mesh
			mi.material_override = jelly_a if (k + t_idx) % 2 == 0 else jelly_b
			mi.position = Vector3(sin(a) * place_r, ty + rng.randf_range(-0.004, 0.004), cos(a) * place_r)
			mi.basis = (
				Basis(Vector3.UP, a + rng.randf_range(-0.16, 0.16))
				* Basis(Vector3.RIGHT, deg_to_rad(-taper_deg + rng.randf_range(-6.0, 6.0)))
				* Basis(Vector3.FORWARD, rng.randf_range(-0.14, 0.14))
			).scaled(Vector3(sx, sy, sz))
			visual_pivot.add_child(mi)

	# Full wall-to-wall bottom-floor 椰果 mosaic sitting right on the clear cup base (y = -0.248..-0.262)!
	var floor_pts: Array[Vector2] = [Vector2(0.0, 0.0)]
	for fi in range(7):
		var fa := float(fi) / 7.0 * TAU + 0.25
		floor_pts.append(Vector2(cos(fa) * 0.046, sin(fa) * 0.046))
	for fi in range(13):
		var fa := float(fi) / 13.0 * TAU + 0.10
		floor_pts.append(Vector2(cos(fa) * 0.090, sin(fa) * 0.090))
	for fi in range(16):
		var fa := float(fi) / 16.0 * TAU + 0.20
		floor_pts.append(Vector2(cos(fa) * 0.106, sin(fa) * 0.106))
	for fp_i in range(floor_pts.size()):
		var fp: Vector2 = floor_pts[fp_i]
		var fmi := MeshInstance3D.new()
		fmi.mesh = jelly_mesh
		fmi.material_override = jelly_a if fp_i % 2 == 0 else jelly_b
		fmi.position = Vector3(fp.x, -0.248 + rng.randf_range(-0.002, 0.002), fp.y)
		fmi.rotation_degrees = Vector3(rng.randf_range(-5, 5), rng.randf_range(0, 360), rng.randf_range(-5, 5))
		fmi.scale = Vector3(rng.randf_range(0.95, 1.15), 0.82, rng.randf_range(0.95, 1.15))
		visual_pivot.add_child(fmi)

	# =========================================================================
	# 3. Sculpted Glossy Beveled Ice Cubes Poking Out of Creamy Top Surface!
	# =========================================================================
	var ice_mesh := _make_beveled_cube_mesh(Vector3(0.044, 0.036, 0.044), 0.36, 12, 8)
	for ic in [
		[Vector3(-0.012, 0.264, -0.010), Vector3(1.12, 0.96, 1.06), Vector3(20, 18, -14), ice_a],
		[Vector3(0.092,  0.262,  0.020), Vector3(1.04, 0.92, 0.98), Vector3(-16, 44, 22), ice_a],
		[Vector3(-0.095, 0.258,  0.042), Vector3(1.00, 0.90, 0.96), Vector3(15, -26, 18), ice_b],
		[Vector3(0.018,  0.254,  0.096), Vector3(0.96, 0.86, 0.94), Vector3(-22, 16, -16), ice_a],
		[Vector3(-0.088, 0.252, -0.078), Vector3(0.95, 0.86, 0.92), Vector3(18, 52, 14), ice_b],
		[Vector3(0.078,  0.250, -0.082), Vector3(0.96, 0.84, 0.92), Vector3(-14, -36, 18), ice_a],
		[Vector3(-0.046, 0.242,  0.088), Vector3(0.88, 0.80, 0.86), Vector3(26, 12, -20), ice_b],
		[Vector3(0.115,  0.244, -0.025), Vector3(0.84, 0.78, 0.82), Vector3(-12, 64, -18), ice_b],
		[Vector3(-0.116, 0.244, -0.018), Vector3(0.82, 0.76, 0.84), Vector3(14, -52, 22), ice_a],
	]:
		var imi := MeshInstance3D.new()
		imi.mesh = ice_mesh
		imi.material_override = ic[3]
		imi.position = ic[0]
		imi.scale = ic[1]
		imi.rotation_degrees = ic[2]
		visual_pivot.add_child(imi)

	# =========================================================================
	# 4. Single Continuous 48-Seg Lathed Crystal Clear Cold Cup (OUTWARD normals!)
	# =========================================================================
	var st_cup := SurfaceTool.new()
	st_cup.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_segs := 48
	var cup_prof: Array[Vector2] = [
		Vector2(0.004, -0.264),  # slightly recessed punt center
		Vector2(0.120, -0.266),  # inner punt rim
		Vector2(0.135, -0.270),  # grounded clear foot ring
		Vector2(0.143, -0.265),  # smooth bottom bevel
		Vector2(0.146, -0.256),  # wall start
	]
	for k in range(1, 27):
		var cy := lerpf(-0.256, 0.262, float(k) / 26.0)
		cup_prof.append(Vector2(_milk_cup_outer_r(cy), cy))
	cup_prof.append(Vector2(0.226, 0.266))
	cup_prof.append(Vector2(0.232, 0.272))
	cup_prof.append(Vector2(0.227, 0.277))
	cup_prof.append(Vector2(0.214, 0.275))
	cup_prof.append(Vector2(0.210, 0.262))

	var c_rows: Array[Array] = []
	for pt in cup_prof:
		var row: Array[Vector3] = []
		for s in range(c_segs):
			var a := float(s) / float(c_segs) * TAU
			row.append(Vector3(cos(a) * pt.x, pt.y, sin(a) * pt.x))
		c_rows.append(row)
	for i in range(c_rows.size() - 1):
		for s in range(c_segs):
			var sn := (s + 1) % c_segs
			# Outward-facing CCW winding!
			st_cup.add_vertex(c_rows[i][s]); st_cup.add_vertex(c_rows[i + 1][sn]); st_cup.add_vertex(c_rows[i + 1][s])
			st_cup.add_vertex(c_rows[i][s]); st_cup.add_vertex(c_rows[i][sn]); st_cup.add_vertex(c_rows[i + 1][sn])
	st_cup.index(); st_cup.generate_normals()
	var cup_mi := MeshInstance3D.new()
	cup_mi.mesh = st_cup.commit(); cup_mi.material_override = cup_clear
	visual_pivot.add_child(cup_mi)

	# Crisp glossy highlight collar right on the rolled lip rim & thick foot ring
	var lip_torus := MeshInstance3D.new()
	var ltm := TorusMesh.new()
	ltm.inner_radius = 0.214; ltm.outer_radius = 0.231; ltm.rings = 48; ltm.ring_segments = 10
	lip_torus.mesh = ltm; lip_torus.material_override = rim_clear
	lip_torus.position = Vector3(0.0, 0.272, 0.0)
	visual_pivot.add_child(lip_torus)

	var foot_torus := MeshInstance3D.new()
	var ftm := TorusMesh.new()
	ftm.inner_radius = 0.132; ftm.outer_radius = 0.144; ftm.rings = 40; ftm.ring_segments = 8
	foot_torus.mesh = ftm; foot_torus.material_override = rim_clear
	foot_torus.position = Vector3(0.0, -0.264, 0.0)
	visual_pivot.add_child(foot_torus)

	# =========================================================================
	# 5. Conformal Curved Emerald-Green Front Cup Print ("1 點點 / 藏青盐咸奶绿")
	#    Positioned cleanly over the creamy milk-tea belly above the packed bottom 椰果 band!
	# =========================================================================
	var brand_green := Color(0.02, 0.46, 0.33, 0.98)
	_add_curved_cup_text(visual_pivot, "1", 0.036, -0.22, 0.10, 56, 0.00195, brand_green)
	_add_curved_cup_text(visual_pivot, "點點", 0.056, 0.14, 0.19, 25, 0.00165, brand_green)
	_add_curved_cup_text(visual_pivot, "ALITTLE", 0.016, 0.14, 0.068, 12, 0.00135, brand_green)
	_add_curved_cup_text(visual_pivot, "藏青盐咸奶绿", -0.034, 0.0, 0.132, 16, 0.00148, brand_green)
	_add_curved_cup_text(visual_pivot, "ALITTLE TEA", -0.096, 0.0, 0.066, 10, 0.00125, brand_green)

	# Delicate emerald-green curved flourish underline hugging the cup surface
	var swoop_pts: Array[Vector3] = []
	var swoop_rads: Array[float] = []
	var r_sw := _milk_cup_outer_r(-0.006) + 0.0022
	for k in range(11):
		var u := float(k) / 10.0
		var th := lerpf(-0.34, 0.34, u)
		var sy := -0.006 + sin(u * PI) * 0.008 - u * 0.004
		swoop_pts.append(Vector3(sin(th) * r_sw, sy, cos(th) * r_sw))
		swoop_rads.append(0.0026 * sin(u * PI) + 0.0008)
	var sw_mat := _mat(brand_green, 0.35)
	sw_mat.render_priority = 4
	_build_swept_wire(visual_pivot, swoop_pts, swoop_rads, sw_mat, 6)


func _make_vcol_mat(rough: float = 0.50, spec: float = 0.24, double_sided: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.metallic_specular = spec
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _build_pelican_pin() -> void:
	## Sculpted Boutique 3D Cloud-Waterfall Pelican (real lofted organic bird silhouette, curved S-neck,
	## tapered hooked upper bill + curved hammock gular pouch, swept airfoil wings & webbed feet — ZERO boxy/ball blobs!)
	var p := Node3D.new()
	p.position = Vector3(0.0, -0.04, -0.06)
	visual_pivot.add_child(p)

	var vmat_plumage := _make_vcol_mat(0.56, 0.20)
	var vmat_bill := _make_vcol_mat(0.36, 0.34)
	var vmat_pouch := _make_vcol_mat(0.46, 0.22)
	var vmat_wing := _make_vcol_mat(0.52, 0.22, true)
	var eye_m := _mat(Color(0.07, 0.08, 0.10), 0.08)
	var eye_hi := _mat(Color(1.0, 1.0, 1.0), 0.10, 0.0, Color(1.0, 1.0, 1.0), 0.35)
	var eye_ring := _mat(Color(0.98, 0.84, 0.38), 0.44)
	var foot_mat := _mat(Color(0.95, 0.56, 0.14), 0.42)

	# 1. Streamlined Lofted Bird Torso & Tail Base (from rounded chest z=+0.24 tapering cleanly to tail z=-0.38)
	var st_body := SurfaceTool.new()
	st_body.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b_slices := 18
	var b_segs := 20
	var b_rings: Array[Array] = []
	var b_cols: Array[Color] = []
	for i in range(b_slices + 1):
		var u := float(i) / float(b_slices)  # 0 = tail tip (-0.38), 1 = chest front (+0.26)
		var z := lerpf(-0.38, 0.26, u)
		var env := sin(pow(u, 0.68) * PI)
		var rx := 0.225 * env
		var ry_top := 0.195 * env * (0.92 + 0.16 * u)
		var ry_bot := 0.175 * env * (1.06 - 0.10 * u)
		var cy := 0.04 + 0.06 * sin(u * PI) - 0.05 * (1.0 - u)
		var ring: Array[Vector3] = []
		for s in range(b_segs):
			var a := float(s) / float(b_segs) * TAU
			var cs := cos(a); var sn := sin(a)
			var py := cy + (sn * ry_top if sn >= 0.0 else sn * ry_bot)
			ring.append(Vector3(cs * rx, py, z))
		b_rings.append(ring)
		b_cols.append(Color(0.86, 0.87, 0.84).lerp(Color(0.95, 0.94, 0.90), clampf(u * 1.1, 0.0, 1.0)))
	for i in range(b_slices):
		for s in range(b_segs):
			var sn := (s + 1) % b_segs
			st_body.set_color(b_cols[i]); st_body.add_vertex(b_rings[i][s])
			st_body.set_color(b_cols[i + 1]); st_body.add_vertex(b_rings[i + 1][s])
			st_body.set_color(b_cols[i + 1]); st_body.add_vertex(b_rings[i + 1][sn])
			st_body.set_color(b_cols[i]); st_body.add_vertex(b_rings[i][s])
			st_body.set_color(b_cols[i + 1]); st_body.add_vertex(b_rings[i + 1][sn])
			st_body.set_color(b_cols[i]); st_body.add_vertex(b_rings[i][sn])
	st_body.index(); st_body.generate_normals()
	var body_mi := MeshInstance3D.new()
	body_mi.mesh = st_body.commit(); body_mi.material_override = vmat_plumage
	p.add_child(body_mi)

	# 2. Fanned 3-Feather Tapered Tail Plumes
	for ti in range(-1, 2):
		var st_t := SurfaceTool.new()
		st_t.begin(Mesh.PRIMITIVE_TRIANGLES)
		var t_len := 0.24 if ti == 0 else 0.20
		var t_w := 0.068 if ti == 0 else 0.056
		var t_pts: Array[Vector3] = []
		for k in range(7):
			var tu := float(k) / 6.0
			var tw := t_w * sin(pow(tu, 0.55) * PI)
			var ty := 0.03 * sin(tu * PI)
			t_pts.append(Vector3(-tw, ty, -tu * t_len))
			t_pts.append(Vector3(0.0, ty + 0.012, -tu * t_len))
			t_pts.append(Vector3(tw, ty, -tu * t_len))
		var tc := Color(0.92, 0.90, 0.85) if ti == 0 else Color(0.28, 0.34, 0.42)
		for k in range(6):
			var b0 := k * 3; var b1 := (k + 1) * 3
			st_t.set_color(tc); st_t.add_vertex(t_pts[b0]); st_t.add_vertex(t_pts[b1]); st_t.add_vertex(t_pts[b1 + 1])
			st_t.set_color(tc); st_t.add_vertex(t_pts[b0]); st_t.add_vertex(t_pts[b1 + 1]); st_t.add_vertex(t_pts[b0 + 1])
			st_t.set_color(tc); st_t.add_vertex(t_pts[b0 + 1]); st_t.add_vertex(t_pts[b1 + 1]); st_t.add_vertex(t_pts[b1 + 2])
			st_t.set_color(tc); st_t.add_vertex(t_pts[b0 + 1]); st_t.add_vertex(t_pts[b1 + 2]); st_t.add_vertex(t_pts[b0 + 2])
		st_t.index(); st_t.generate_normals()
		var tmi := MeshInstance3D.new()
		tmi.mesh = st_t.commit(); tmi.material_override = vmat_wing
		tmi.position = Vector3(float(ti) * 0.055, 0.05, -0.30)
		tmi.rotation_degrees = Vector3(12.0, float(ti) * -22.0, 0.0)
		p.add_child(tmi)

	# 3. Graceful Continuous S-Curved Swept Neck blending Chest seamlessly into Head!
	var neck_ctrl: Array[Vector3] = [
		Vector3(0.0, 0.13, 0.11),
		Vector3(0.0, 0.20, 0.16),
		Vector3(0.0, 0.27, 0.15),
		Vector3(0.0, 0.34, 0.18),
		Vector3(0.0, 0.385, 0.23),
	]
	var neck_rads: Array[float] = [0.128, 0.112, 0.096, 0.100, 0.115]
	var neck_sm := _catmull_rom_subdivide(neck_ctrl, neck_rads, 4)
	_build_swept_wire(p, neck_sm["pts"], neck_sm["rads"], _mat(Color(0.94, 0.93, 0.89), 0.56), 16)

	# 4. Sculpted Pelican Head & Swept Feathered Nape Crest
	var head_m := _mat(Color(0.95, 0.94, 0.90), 0.54)
	var crest_m := _mat(Color(0.90, 0.88, 0.82), 0.58)
	_sphere(p, Vector3(0.0, 0.385, 0.235), Vector3(0.24, 0.235, 0.27), head_m, 18, 12)
	# Tapered swept nape crest feather tuft
	var crest_ctrl: Array[Vector3] = [
		Vector3(0.0, 0.455, 0.175),
		Vector3(0.0, 0.485, 0.115),
		Vector3(0.0, 0.470, 0.055),
		Vector3(0.0, 0.435, 0.015),
	]
	var crest_rads: Array[float] = [0.055, 0.044, 0.026, 0.006]
	var crest_sm := _catmull_rom_subdivide(crest_ctrl, crest_rads, 3)
	_build_swept_wire(p, crest_sm["pts"], crest_sm["rads"], crest_m, 10)

	# Expressive eyes with warm golden orbital eye-rings & crisp white catchlights
	for side in [-1.0, 1.0]:
		var sv: float = float(side)
		_sphere(p, Vector3(sv * 0.098, 0.405, 0.285), Vector3(0.036, 0.068, 0.068), eye_ring, 12, 8)
		_sphere(p, Vector3(sv * 0.108, 0.408, 0.295), Vector3(0.032, 0.046, 0.046), eye_m, 10, 8)
		_sphere(p, Vector3(sv * 0.118, 0.418, 0.308), Vector3(0.014, 0.018, 0.014), eye_hi, 8, 5)

	# 5. Sculpted Level-4-Style Tapered Hooked Upper Pelican Bill (smooth lofted dorsal culmen + hooked tip!)
	var st_ub := SurfaceTool.new()
	st_ub.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ub_len := 18
	var ub_rad := 16
	var ub_rings: Array[Array] = []
	var ub_cols: Array[Color] = []
	for i in range(ub_len + 1):
		var u := float(i) / float(ub_len)
		var z := lerpf(0.28, 0.72, u)
		var rx := lerpf(0.098, 0.015, pow(u, 1.65))
		var arch_h := lerpf(0.068, 0.022, pow(u, 1.30))
		var flat_bot := lerpf(-0.014, -0.006, u)
		var y_base := 0.392 + 0.014 * sin(u * PI) - 0.064 * pow(maxf(0.0, (u - 0.72) / 0.28), 2.0)
		ub_cols.append(Color(0.98, 0.76, 0.26).lerp(Color(0.96, 0.44, 0.12), pow(u, 1.25)))
		var ring: Array[Vector3] = []
		for s in range(ub_rad):
			var a := float(s) / float(ub_rad) * TAU
			var cs := cos(a); var sn := sin(a)
			var py := y_base + (sn * arch_h if sn >= 0.0 else sn * absf(flat_bot))
			ring.append(Vector3(cs * rx, py, z))
		ub_rings.append(ring)
	for i in range(ub_len):
		for s in range(ub_rad):
			var sn := (s + 1) % ub_rad
			st_ub.set_color(ub_cols[i]); st_ub.add_vertex(ub_rings[i][s])
			st_ub.set_color(ub_cols[i + 1]); st_ub.add_vertex(ub_rings[i + 1][s])
			st_ub.set_color(ub_cols[i + 1]); st_ub.add_vertex(ub_rings[i + 1][sn])
			st_ub.set_color(ub_cols[i]); st_ub.add_vertex(ub_rings[i][s])
			st_ub.set_color(ub_cols[i + 1]); st_ub.add_vertex(ub_rings[i + 1][sn])
			st_ub.set_color(ub_cols[i]); st_ub.add_vertex(ub_rings[i][sn])
	var ub_tip := Vector3(0.0, 0.312, 0.732)
	for s in range(ub_rad):
		var sn := (s + 1) % ub_rad
		st_ub.set_color(ub_cols[ub_len]); st_ub.add_vertex(ub_rings[ub_len][s]); st_ub.add_vertex(ub_tip); st_ub.add_vertex(ub_rings[ub_len][sn])
	st_ub.index(); st_ub.generate_normals()
	var ub_mi := MeshInstance3D.new()
	ub_mi.mesh = st_ub.commit(); ub_mi.material_override = vmat_bill
	p.add_child(ub_mi)

	# 6. Sculpted Hammock Gular Throat Pouch closing flush under the Upper Bill & tapering smoothly to its tip!
	var st_po := SurfaceTool.new()
	st_po.begin(Mesh.PRIMITIVE_TRIANGLES)
	var po_len := 18
	var po_rad := 16
	var po_rings: Array[Array] = []
	var po_cols: Array[Array] = []
	for i in range(po_len + 1):
		var u := float(i) / float(po_len)
		var z := lerpf(0.24, 0.71, u)
		var rx := lerpf(0.092, 0.010, pow(u, 1.55))
		var drop := 0.008 + 0.148 * pow(sin(u * PI), 0.78)
		var rim_y := 0.390 + 0.012 * sin(u * PI) - 0.062 * pow(maxf(0.0, (u - 0.72) / 0.28), 2.0) - 0.004
		var ring: Array[Vector3] = []
		var rcols: Array[Color] = []
		for s in range(po_rad):
			var a := float(s) / float(po_rad) * TAU
			var cs := cos(a); var sn := sin(a)
			var px := cs * rx * (1.0 + 0.16 * maxf(0.0, -sn) * sin(u * PI))
			var py := rim_y + (sn * 0.010 if sn >= 0.0 else sn * drop)
			ring.append(Vector3(px, py, z))
			var bk := clampf(-sn, 0.0, 1.0)
			rcols.append(Color(0.96, 0.60, 0.16).lerp(Color(1.0, 0.86, 0.44), pow(bk, 0.65)))
		po_rings.append(ring)
		po_cols.append(rcols)
	for i in range(po_len):
		for s in range(po_rad):
			var sn := (s + 1) % po_rad
			st_po.set_color(po_cols[i][s]); st_po.add_vertex(po_rings[i][s])
			st_po.set_color(po_cols[i + 1][s]); st_po.add_vertex(po_rings[i + 1][s])
			st_po.set_color(po_cols[i + 1][sn]); st_po.add_vertex(po_rings[i + 1][sn])
			st_po.set_color(po_cols[i][s]); st_po.add_vertex(po_rings[i][s])
			st_po.set_color(po_cols[i + 1][sn]); st_po.add_vertex(po_rings[i + 1][sn])
			st_po.set_color(po_cols[i][sn]); st_po.add_vertex(po_rings[i][sn])
	var po_tip := Vector3(0.0, 0.320, 0.718)
	for s in range(po_rad):
		var sn := (s + 1) % po_rad
		st_po.set_color(po_cols[po_len][s]); st_po.add_vertex(po_rings[po_len][s]); st_po.add_vertex(po_tip); st_po.add_vertex(po_rings[po_len][sn])
	st_po.index(); st_po.generate_normals()
	var po_mi := MeshInstance3D.new()
	po_mi.mesh = st_po.commit(); po_mi.material_override = vmat_pouch
	p.add_child(po_mi)

	# 7. Sculpted Curved Airfoil Swept Wings with Layered Slate-Blue Flight-Feather Tips!
	for side in [-1.0, 1.0]:
		var sv: float = float(side)
		var st_w := SurfaceTool.new()
		st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
		var w_spans := 12
		var w_rows: Array[Array] = []
		var w_cols: Array[Color] = []
		for i in range(w_spans + 1):
			var u := float(i) / float(w_spans)  # 0 = shoulder root, 1 = swept wingtip
			var wx := sv * (0.175 + u * 0.24)
			var wy := 0.11 + sin(u * PI * 0.78) * 0.12 - u * u * 0.05
			var wz_lead := lerpf(0.14, -0.22, pow(u, 0.92))
			var chord := lerpf(0.32, 0.06, pow(u, 1.25))
			var camber := 0.032 * sin(u * PI)
			var row: Array[Vector3] = [
				Vector3(wx, wy, wz_lead),
				Vector3(wx + sv * 0.018, wy + camber, wz_lead - chord * 0.45),
				Vector3(wx, wy - 0.012, wz_lead - chord),
			]
			w_rows.append(row)
			var wc := Color(0.95, 0.94, 0.90) if u < 0.62 else Color(0.95, 0.94, 0.90).lerp(Color(0.22, 0.30, 0.40), clampf((u - 0.62) / 0.28, 0.0, 1.0))
			w_cols.append(wc)
		for i in range(w_spans):
			for j in range(2):
				var a: Vector3 = w_rows[i][j]; var b: Vector3 = w_rows[i][j + 1]
				var c: Vector3 = w_rows[i + 1][j + 1]; var d: Vector3 = w_rows[i + 1][j]
				st_w.set_color(w_cols[i]); st_w.add_vertex(a)
				st_w.set_color(w_cols[i + 1]); st_w.add_vertex(c)
				st_w.set_color(w_cols[i]); st_w.add_vertex(b)
				st_w.set_color(w_cols[i]); st_w.add_vertex(a)
				st_w.set_color(w_cols[i + 1]); st_w.add_vertex(d)
				st_w.set_color(w_cols[i + 1]); st_w.add_vertex(c)
		st_w.index(); st_w.generate_normals()
		var wmi := MeshInstance3D.new()
		wmi.mesh = st_w.commit(); wmi.material_override = vmat_wing
		p.add_child(wmi)

	# 8. Sculpted Ankle Legs & Flat 3-Toed Webbed Pelican Feet!
	for side in [-1.0, 1.0]:
		var sv: float = float(side)
		var leg := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = 0.024; lm.bottom_radius = 0.020; lm.height = 0.13; lm.radial_segments = 8
		leg.mesh = lm; leg.material_override = foot_mat
		leg.position = Vector3(sv * 0.088, -0.145, -0.02)
		p.add_child(leg)

		# Sculpted triangular webbed foot fan
		var st_f := SurfaceTool.new()
		st_f.begin(Mesh.PRIMITIVE_TRIANGLES)
		var f0 := Vector3(0.0, 0.0, -0.02)
		var f1 := Vector3(-0.055, -0.004, 0.095)
		var f2 := Vector3(0.0, 0.002, 0.115)
		var f3 := Vector3(0.055, -0.004, 0.095)
		st_f.add_vertex(f0); st_f.add_vertex(f2); st_f.add_vertex(f1)
		st_f.add_vertex(f0); st_f.add_vertex(f3); st_f.add_vertex(f2)
		st_f.add_vertex(f0); st_f.add_vertex(f1); st_f.add_vertex(f2)
		st_f.add_vertex(f0); st_f.add_vertex(f2); st_f.add_vertex(f3)
		st_f.generate_normals()
		var fmi := MeshInstance3D.new()
		fmi.mesh = st_f.commit(); fmi.material_override = foot_mat
		fmi.position = Vector3(sv * 0.088, -0.205, -0.01)
		fmi.rotation_degrees = Vector3(0.0, sv * -10.0, 0.0)
		p.add_child(fmi)


func _squircle_pt(ang: float, r: float) -> Vector2:
	var cs := cos(ang)
	var sn := sin(ang)
	return Vector2(signf(cs) * pow(absf(cs), 0.58) * r, signf(sn) * pow(absf(sn), 0.58) * r)


func _build_perler_charm(variant: String = "girl") -> void:
	## Authentic Level 5 Finished 19x19 Iron-Fused Squircle Perler Bead Portrait Charm!
	## Uses the EXACT Level 5 grids, 8-color palettes & hollow iron-fused squircle bead geometry
	## merged into 1 single vertex-colored ArrayMesh for razor-sharp quality and 1-draw-call speed!
	var src_rows: Array
	var pal: Dictionary
	if variant == "boy":
		src_rows = Level5Scene.BOY_STRINGS
		pal = {
			1: Color(0.15, 0.12, 0.13),
			2: Color(0.27, 0.20, 0.17),
			3: Color(0.44, 0.35, 0.29),
			4: Color(0.99, 0.86, 0.76),
			5: Color(0.72, 0.77, 0.84),
			6: Color(0.99, 0.99, 1.00),
			7: Color(0.96, 0.59, 0.63),
			8: Color(0.88, 0.67, 0.56),
		}
	else:
		src_rows = Level5Scene.GIRL_STRINGS
		pal = {
			1: Color(0.15, 0.11, 0.12),
			2: Color(0.31, 0.22, 0.19),
			3: Color(0.50, 0.37, 0.31),
			4: Color(0.99, 0.86, 0.76),
			5: Color(0.84, 0.64, 0.23),
			6: Color(0.99, 0.99, 1.00),
			7: Color(0.97, 0.59, 0.65),
			8: Color(0.46, 0.76, 0.96),
		}

	var grid_n := 19
	var cell := 0.044
	var half_i := float(grid_n - 1) * 0.5
	var ro := cell * 0.495
	var ri := cell * 0.115
	var half_z := cell * 0.24
	var segs := 10

	# Precompute squircle ring unit offsets once
	var out_ring: Array[Vector2] = []
	var in_ring: Array[Vector2] = []
	for s in range(segs):
		var a := float(s) / float(segs) * TAU
		out_ring.append(_squircle_pt(a, ro))
		in_ring.append(Vector2(cos(a) * ri, sin(a) * ri))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for r in range(grid_n):
		var line: String = str(src_rows[r])
		for c in range(grid_n):
			var ch := line.substr(c, 1)
			if ch == ".":
				continue
			var cid := int(ch)
			var col: Color = pal.get(cid, Color.WHITE)
			var cx := (float(c) - half_i) * cell
			var cy := (half_i - float(r)) * cell - 0.02
			st.set_color(col)
			for s in range(segs):
				var sn := (s + 1) % segs
				var p0 := out_ring[s]; var p1 := out_ring[sn]
				var i0 := in_ring[s]; var i1 := in_ring[sn]
				var ob0 := Vector3(cx + p0.x, cy + p0.y, -half_z)
				var ob1 := Vector3(cx + p1.x, cy + p1.y, -half_z)
				var of0 := Vector3(cx + p0.x, cy + p0.y, half_z)
				var of1 := Vector3(cx + p1.x, cy + p1.y, half_z)
				var ib0 := Vector3(cx + i0.x, cy + i0.y, -half_z)
				var ib1 := Vector3(cx + i1.x, cy + i1.y, -half_z)
				var if0 := Vector3(cx + i0.x, cy + i0.y, half_z)
				var if1 := Vector3(cx + i1.x, cy + i1.y, half_z)
				# Front fused face (+Z)
				st.add_vertex(of0); st.add_vertex(of1); st.add_vertex(if1)
				st.add_vertex(of0); st.add_vertex(if1); st.add_vertex(if0)
				# Back fused face (-Z)
				st.add_vertex(ib0); st.add_vertex(ib1); st.add_vertex(ob1)
				st.add_vertex(ib0); st.add_vertex(ob1); st.add_vertex(ob0)
				# Outer fused rim wall
				st.add_vertex(ob0); st.add_vertex(of1); st.add_vertex(ob1)
				st.add_vertex(ob0); st.add_vertex(of0); st.add_vertex(of1)
				# Inner hollow bead pinhole wall
				st.add_vertex(ib0); st.add_vertex(ib1); st.add_vertex(if1)
				st.add_vertex(ib0); st.add_vertex(if1); st.add_vertex(if0)

	st.index()
	st.generate_normals()
	var charm_mat := _make_vcol_mat(0.26, 0.36)
	charm_mat.clearcoat_enabled = true
	charm_mat.clearcoat = 0.45
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = charm_mat
	visual_pivot.add_child(mi)

	# Gleaming golden keyring loop attached cleanly to top crown (identical to Level 5 showcase!)
	var gold := _mat(Color(1.0, 0.85, 0.34), 0.18, 0.86, Color(1.0, 0.82, 0.30), 0.25)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.044; tm.outer_radius = 0.064; tm.rings = 18; tm.ring_segments = 8
	ring.mesh = tm; ring.material_override = gold
	ring.position = Vector3(0.0, (half_i + 0.95) * cell - 0.02, 0.0)
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	visual_pivot.add_child(ring)


func _build_basque_crown() -> void:
	## Sculpted 3D Chamomile Daisy & Pistachio Basque Dessert Hairpin Keepsake from Level 6!
	var brass := _mat(Color(0.95, 0.78, 0.36), 0.18, 0.88, Color(0.88, 0.70, 0.28), 0.16)
	var crust := _mat(Color(0.42, 0.22, 0.10), 0.56)
	var pist_cream := _mat(Color(0.66, 0.82, 0.44), 0.36, 0.0, Color(0.56, 0.76, 0.34), 0.14)
	var pist_crumb := _mat(Color(0.46, 0.68, 0.26), 0.48)
	var petal_w := _mat(Color(1.0, 0.99, 0.94), 0.22, 0.0, Color(1.0, 0.96, 0.84), 0.18)
	var daisy_core := _mat(Color(1.0, 0.80, 0.16), 0.26, 0.0, Color(1.0, 0.74, 0.12), 0.32)

	var grp := Node3D.new()
	grp.rotation_degrees = Vector3(0.0, 0.0, -10.0)
	visual_pivot.add_child(grp)

	# Sleek brass hairpin clip bar behind the mini dessert medallion
	var bar := MeshInstance3D.new()
	var bcm := CapsuleMesh.new()
	bcm.radius = 0.048; bcm.height = 0.84; bcm.radial_segments = 12; bcm.rings = 6
	bar.mesh = bcm; bar.material_override = brass
	bar.rotation_degrees = Vector3(0, 0, 90); bar.scale = Vector3(1.0, 1.0, 0.45)
	bar.position = Vector3(0.04, -0.02, -0.10)
	grp.add_child(bar)

	# Mini caramelized Pistachio Basque tartlet medallion!
	var cake := MeshInstance3D.new()
	var ckm := CylinderMesh.new()
	ckm.top_radius = 0.26; ckm.bottom_radius = 0.23; ckm.height = 0.16; ckm.radial_segments = 20
	cake.mesh = ckm; cake.material_override = pist_cream
	cake.rotation_degrees = Vector3(90, 0, 0); cake.position = Vector3(-0.08, 0.0, 0.02)
	grp.add_child(cake)
	var rim := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.22; rm.outer_radius = 0.27; rm.rings = 20; rm.ring_segments = 8
	rim.mesh = rm; rim.material_override = crust
	rim.rotation_degrees = Vector3(90, 0, 0); rim.position = Vector3(-0.08, 0.0, 0.09)
	grp.add_child(rim)
	# Crushed pistachio gems on top
	for pi in range(7):
		var a := float(pi) / 7.0 * TAU + 0.3
		_sphere(grp, Vector3(-0.08 + cos(a) * 0.15, sin(a) * 0.15, 0.115), Vector3(0.055, 0.045, 0.040), pist_crumb, 8, 6)

	# Crisp 10-petal Chamomile Mini Daisy crowning the medallion + side mini daisy!
	for d_cfg in [[Vector3(-0.08, 0.02, 0.135), 1.0], [Vector3(0.24, 0.03, -0.02), 0.72]]:
		var dp: Vector3 = d_cfg[0]
		var ds: float = float(d_cfg[1])
		var d_node := Node3D.new()
		d_node.position = dp; d_node.scale = Vector3.ONE * ds
		grp.add_child(d_node)
		for i in range(10):
			var a := float(i) / 10.0 * TAU
			var pet := _sphere(d_node, Vector3(cos(a) * 0.105, sin(a) * 0.105, 0.0), Vector3(0.115, 0.055, 0.032), petal_w, 10, 6)
			pet.rotation.z = a
		_sphere(d_node, Vector3(0.0, 0.0, 0.025), Vector3(0.105, 0.105, 0.068), daisy_core, 12, 8)


func _build_deer_mushroom_hat() -> void:
	var hat := Chibi3D.build_deer_mushroom_hat_mesh()
	hat.position = Vector3(0.0, -0.18, 0.0)
	visual_pivot.add_child(hat)


func _build_keycap_charm() -> void:
	## Level 8 Artisan Keepsake: Translucent Frosted-Crystal Mechanical Keycap encapsulating a glowing 3D Voxel Pixel Heart,
	## seated on an anodized dark-titanium CNC switch housing with gold MX cross-stem, RGB underglow collar & mini coiled aviator cable!
	var grp := Node3D.new()
	grp.rotation_degrees = Vector3(14.0, -18.0, -6.0)
	visual_pivot.add_child(grp)

	var cnc_base := _mat(Color(0.15, 0.17, 0.23), 0.30, 0.72)
	var gold_m := _mat(Color(0.96, 0.78, 0.36), 0.18, 0.90)
	var rose_gold := _mat(Color(0.94, 0.68, 0.60), 0.22, 0.84)
	var silver_m := _mat(Color(0.84, 0.87, 0.92), 0.18, 0.90)
	var rgb_collar := _mat(Color(1.0, 0.36, 0.72), 0.20, 0.0, Color(1.0, 0.28, 0.66), .65)
	var heart_ruby := _mat(Color(1.0, 0.22, 0.52), 0.16, 0.08, Color(1.0, 0.18, 0.48), .74)
	var heart_hi := _mat(Color(1.0, 0.76, 0.88), 0.14, 0.05, Color(1.0, 0.68, 0.84), 1.25)
	var crystal_shell := _mat(Color(0.86, 0.94, 1.0), 0.09, 0.12, Color(0.55, 0.82, 1.0), 0.12, 0.34)

	# 1. CNC Anodized Switch Base + 4 Brass Corner Screws + Glowing Pink-Cyan RGB Diffuser Collar
	_box(grp, Vector3(0.0, -0.17, 0.0), Vector3(0.54, 0.08, 0.54), cnc_base)
	for sx in [-0.21, 0.21]:
		for sz in [-0.21, 0.21]:
			_sphere(grp, Vector3(sx, -0.125, sz), Vector3(0.036, 0.022, 0.036), gold_m, 10, 6)
	_box(grp, Vector3(0.0, -0.11, 0.0), Vector3(0.50, 0.042, 0.50), rgb_collar)

	# 2. Gold-Plated Cherry MX '+' Tactile Switch Stem inside!
	_box(grp, Vector3(0.0, -0.05, 0.0), Vector3(0.14, 0.08, 0.042), gold_m)
	_box(grp, Vector3(0.0, -0.05, 0.0), Vector3(0.042, 0.08, 0.14), gold_m)

	# 3. Floating 3D Voxel Pixel Heart suspended inside the clear resin keycap!
	var vox := 0.044
	var heart_grid := [
		[-1.5, 2.0], [-0.5, 2.0], [0.5, 2.0], [1.5, 2.0],
		[-2.0, 1.0], [-1.0, 1.0], [0.0, 1.0], [1.0, 1.0], [2.0, 1.0],
		[-1.5, 0.0], [-0.5, 0.0], [0.5, 0.0], [1.5, 0.0],
		[-0.8, -1.0], [0.0, -1.0], [0.8, -1.0],
		[0.0, -1.9],
	]
	for idx in range(heart_grid.size()):
		var gx: float = float(heart_grid[idx][0])
		var gy: float = float(heart_grid[idx][1])
		# Omit center notch at top row to form classic twin heart lobes!
		if gy > 1.8 and absf(gx) < 0.8:
			continue
		var is_spark := (gx < -0.8 and gy > 0.8)
		_box(grp, Vector3(gx * vox, 0.075 + gy * vox * 0.92, 0.0), Vector3(vox * 0.94, vox * 0.94, vox * 1.15), heart_hi if is_spark else heart_ruby)

	# 4. Sculpted Concave Trapezoidal Crystal Keycap Dome (SurfaceTool outward CW winding!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bx := 0.245; var bz := 0.245
	var tx := 0.185; var tz := 0.185
	var y0 := -0.085; var y1 := 0.215
	var b_fl := Vector3(-bx, y0, bz); var b_fr := Vector3(bx, y0, bz)
	var b_br := Vector3(bx, y0, -bz); var b_bl := Vector3(-bx, y0, -bz)
	var t_fl := Vector3(-tx, y1, tz); var t_fr := Vector3(tx, y1, tz)
	var t_br := Vector3(tx, y1, -tz); var t_bl := Vector3(-tx, y1, -tz)
	var add_q := func(lb: Vector3, lt: Vector3, rt: Vector3, rb: Vector3):
		st.add_vertex(lb); st.add_vertex(lt); st.add_vertex(rt)
		st.add_vertex(lb); st.add_vertex(rt); st.add_vertex(rb)
	add_q.call(b_fl, t_fl, t_fr, b_fr)
	add_q.call(b_fr, t_fr, t_br, b_br)
	add_q.call(b_br, t_br, t_bl, b_bl)
	add_q.call(b_bl, t_bl, t_fl, b_fl)
	# Subdivided concave fingertip top dish
	var gn := 4
	var tpts: Array = []
	for iz in range(gn + 1):
		var row_a: Array[Vector3] = []
		var vz := float(iz) / float(gn)
		var nz := (vz - 0.5) * 2.0
		for ix in range(gn + 1):
			var vx := float(ix) / float(gn)
			var nx := (vx - 0.5) * 2.0
			var dip := (1.0 - nx * nx) * (1.0 - nz * nz) * 0.022
			row_a.append(Vector3(lerpf(-tx, tx, vx), y1 - dip, lerpf(-tz, tz, vz)))
		tpts.append(row_a)
	for iz in range(gn):
		for ix in range(gn):
			add_q.call(tpts[iz + 1][ix], tpts[iz][ix], tpts[iz][ix + 1], tpts[iz + 1][ix + 1])
	st.generate_normals()
	var cap_mi := MeshInstance3D.new()
	cap_mi.mesh = st.commit()
	cap_mi.material_override = crystal_shell
	grp.add_child(cap_mi)

	# 5. Mini Coiled Rose-Gold Aviator Keychain Cord + Silver GX16 Connector!
	var coil_pts: Array[Vector3] = []
	var coil_rads: Array[float] = []
	var samples := 54
	for i in range(samples + 1):
		var u := float(i) / float(samples)
		var ang := u * 5.5 * TAU
		var cx := -0.24 - u * 0.14 + cos(ang) * 0.042
		var cy := -0.14 + u * 0.36 + sin(ang) * 0.042
		var cz := -0.18 + sin(u * PI) * 0.05
		coil_pts.append(Vector3(cx, cy, cz))
		coil_rads.append(0.015)
	_build_swept_wire(grp, coil_pts, coil_rads, rose_gold, 8)
	# Mini GX16 Silver Aviator Coupler & Gold Keyring Clasp
	var av := MeshInstance3D.new()
	var avm := CylinderMesh.new()
	avm.top_radius = 0.032; avm.bottom_radius = 0.032; avm.height = 0.13; avm.radial_segments = 14
	av.mesh = avm; av.material_override = silver_m
	av.position = Vector3(-0.38, 0.27, -0.17)
	av.rotation_degrees = Vector3(0.0, 0.0, 22.0)
	grp.add_child(av)
	var ring := MeshInstance3D.new()
	var rtm := TorusMesh.new()
	rtm.inner_radius = 0.046; rtm.outer_radius = 0.062; rtm.rings = 18; rtm.ring_segments = 8
	ring.mesh = rtm; ring.material_override = gold_m
	ring.position = Vector3(-0.41, 0.37, -0.17)
	ring.rotation_degrees = Vector3(90.0, 15.0, 0.0)
	grp.add_child(ring)


func _process(delta: float) -> void:
	if not animate_float:
		set_process(false)
		return
	t_acc += delta
	if visual_pivot:
		visual_pivot.rotation.y += delta * 1.9
		visual_pivot.position.y = 0.68 + sin(t_acc * 3.0) * 0.11
