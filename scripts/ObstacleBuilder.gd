extends RefCounted
class_name ObstacleBuilder

## Scene-specific 3D Environmental Obstacles & Unlock Animations:
## Replaces flat cuboid walls with:
##  - Level 1: Broken Cedar Footbridge (sunken planks) + Glowing Blossom Vine Barrier
##  - Level 2 Outer: Rustic Split-Picket Wooden Fence Doors + Thorny Briar Vines
##  - Level 2 Inner: Raised Timber Drawbridge Span + Violet Rune-Vine Tethers
##  - Level 3 East: Cedar Split-Rail Pasture Fence + Lantern Double Timber Ranch Gate
##  - Level 3 West: Stone & Wrought-Iron Park Sanctuary Archway + Crimson Maple Vines


static func _std_mat(col: Color, rough: float = 0.82, metal: float = 0.0, emit_col: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.42 if metal > 0.3 else 0.15
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m


static func _swept_vine(parent: Node3D, points: Array[Vector3], r_start: float, r_end: float, mat: Material, sides: int = 8) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cnt := points.size()
	var tangs: Array[Vector3] = []
	for i in range(cnt):
		if i == 0:
			tangs.append((points[1] - points[0]).normalized())
		elif i == cnt - 1:
			tangs.append((points[i] - points[i - 1]).normalized())
		else:
			tangs.append((points[i + 1] - points[i - 1]).normalized())

	var ref_n := Vector3.FORWARD if absf(tangs[0].dot(Vector3.UP)) > 0.9 else Vector3.UP
	var prev_u := tangs[0].cross(ref_n).normalized()
	var prev_v := prev_u.cross(tangs[0]).normalized()
	var rings: Array[Array] = []

	for i in range(cnt):
		var t := tangs[i]
		var u := prev_u - t * prev_u.dot(t)
		if u.length() < 0.001:
			u = prev_v.cross(t)
		u = u.normalized()
		var v := t.cross(u).normalized()
		prev_u = u
		prev_v = v
		var frac := float(i) / float(maxi(1, cnt - 1))
		var rad := lerpf(r_start, r_end, frac) * (0.85 + 0.25 * sin(frac * PI))
		var ring: Array[Vector3] = []
		for s in range(sides):
			var a := float(s) / float(sides) * TAU
			ring.append(points[i] + (u * cos(a) + v * sin(a)) * rad)
		rings.append(ring)

	for i in range(cnt - 1):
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


static func _box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = CraftMesh.rounded(sz,.024)
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node3D, pos: Vector3, rt: float, rb: float, h: float, mat: Material, seg: int = 8, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = seg
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _sphere(parent: Node3D, pos: Vector3, sc: Vector3, mat: Material, seg: int = 10, rings: int = 6) -> MeshInstance3D:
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


static func _add_static_box(parent: Node, pos: Vector3, sz: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = sz
	cs.shape = bx
	cs.position = Vector3(0, sz.y * 0.5, 0)
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


static func _add_post_lantern(parent: Node3D, pos: Vector3, iron_mat: Material, glow_col: Color) -> void:
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	_box(holder, Vector3(0, 0.03, 0), Vector3(0.28, 0.06, 0.28), iron_mat)
	var glass_mat := _std_mat(glow_col.lightened(0.25), 0.16, 0.0, glow_col, 1.95)
	_box(holder, Vector3(0, 0.19, 0), Vector3(0.19, 0.24, 0.19), glass_mat)
	# Corner iron cage ribs & top hanging finial ring
	for cx in [-0.098, 0.098]:
		for cz in [-0.098, 0.098]:
			_box(holder, Vector3(cx, 0.19, cz), Vector3(0.026, 0.25, 0.026), iron_mat)
	_cyl(holder, Vector3(0, 0.37, 0), 0.02, 0.19, 0.13, iron_mat, 4, Vector3(0, 45, 0))
	_sphere(holder, Vector3(0, 0.45, 0), Vector3(0.055, 0.055, 0.055), iron_mat, 8, 6)
	var omni := OmniLight3D.new()
	omni.light_color = glow_col
	omni.light_energy = 0.92
	omni.omni_range = 4.5
	omni.position = Vector3(0, 0.22, 0)
	holder.add_child(omni)


static func build_glowing_mushroom(parent: Node, pos: Vector3, glow_col: Color) -> Dictionary:
	## Sculpted fairytale bell-cap glowing mushroom with flared stalk, pleated gill collar & spots!
	var m := Node3D.new()
	m.position = pos
	m.rotation.y = fmod(absf(pos.x * 1.7 + pos.z * 2.3), TAU)

	# 1. Bulbous tapered stalk (SurfaceTool 12-sided loft)
	var st_s := SurfaceTool.new()
	st_s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var s_prof := [[0.0, 0.25], [0.16, 0.22], [0.42, 0.16], [0.68, 0.14]]
	var s_rings: Array[Array] = []
	for p in s_prof:
		var r_a: Array[Vector3] = []
		for s in range(12):
			var a := float(s) / 12.0 * TAU
			r_a.append(Vector3(cos(a) * float(p[1]), float(p[0]), sin(a) * float(p[1])))
		s_rings.append(r_a)
	for i in range(s_rings.size() - 1):
		for s in range(12):
			var sn := (s + 1) % 12
			st_s.add_vertex(s_rings[i][s]); st_s.add_vertex(s_rings[i][sn]); st_s.add_vertex(s_rings[i + 1][sn])
			st_s.add_vertex(s_rings[i][s]); st_s.add_vertex(s_rings[i + 1][sn]); st_s.add_vertex(s_rings[i + 1][s])
	st_s.generate_normals()
	var stem := MeshInstance3D.new()
	stem.mesh = st_s.commit()
	stem.material_override = _std_mat(Color(0.95, 0.90, 0.80), 0.78)
	m.add_child(stem)

	# 2. Delicate creamy gill-skirt ring under cap rim
	var gill := _cyl(m, Vector3(0, 0.56, 0), 0.22, 0.56, 0.12, _std_mat(Color(0.92, 0.84, 0.72), 0.84), 14)
	gill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 3. Bell-flared velvety mushroom cap
	var st_c := SurfaceTool.new()
	st_c.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c_prof := [[0.54, 0.68], [0.64, 0.62], [0.78, 0.48], [0.90, 0.28], [0.96, 0.04], [0.964, 0.0]]
	var c_rings: Array[Array] = []
	for pi in range(c_prof.size()):
		var r_a: Array[Vector3] = []
		var rr := float(c_prof[pi][1])
		var yy := float(c_prof[pi][0])
		for s in range(16):
			var a := float(s) / 16.0 * TAU
			var ripple := 1.0 + (0.045 * sin(a * 5.0) if pi <= 1 else 0.0)
			r_a.append(Vector3(cos(a) * rr * ripple, yy, sin(a) * rr * ripple))
		c_rings.append(r_a)
	for i in range(c_rings.size() - 1):
		for s in range(16):
			var sn := (s + 1) % 16
			st_c.add_vertex(c_rings[i][s]); st_c.add_vertex(c_rings[i][sn]); st_c.add_vertex(c_rings[i + 1][sn])
			st_c.add_vertex(c_rings[i][s]); st_c.add_vertex(c_rings[i + 1][sn]); st_c.add_vertex(c_rings[i + 1][s])
	st_c.generate_normals()
	var cap := MeshInstance3D.new()
	cap.mesh = st_c.commit()
	var cap_mat := _std_mat(Color(0.70, 0.46, 0.84), 0.68)
	cap_mat.emission_enabled = true
	cap_mat.emission = Color.BLACK
	cap_mat.emission_energy_multiplier = 0.0
	cap.material_override = cap_mat
	m.add_child(cap)

	# Follow the cap profile, including its slope, so the spots stay visible.
	var spot_mat := _std_mat(Color("fff2d1"),.55,0.,glow_col,.21)
	for si in range(10):
		var a := float(si)*2.39996
		var rr := [.24,.445,.41,.475,.22][si%5] as float
		var sy := .906+(.28-rr)*(.32 if rr<.28 else .60)
		var size := .157 if si%4==0 else .086 if si%3==0 else .122
		var sp := _sphere(m,Vector3(cos(a)*rr,sy,sin(a)*rr),Vector3(size,.034,size),spot_mat,10,5)
		sp.quaternion = Quaternion(Vector3.UP,Vector3(cos(a)*.53,1.,sin(a)*.53).normalized())
	_sphere(m,Vector3(0,.958,0),Vector3(.18,.044,.18),spot_mat)
	var pleats := CraftMesh.new()
	for j in range(24):
		var a := j*TAU/24.
		var v := Vector3(cos(a),0,sin(a))
		pleats.tube(v*.145+Vector3.UP*.42,v*.65+Vector3.UP*.54,.021,.038,Color("ffdda4"),5)
	CraftMesh.put(m,pleats.mesh())

	var light := OmniLight3D.new()
	light.light_color = glow_col
	light.light_energy = 0.2
	light.omni_range = 4.4
	light.position = Vector3(0, 0.95, 0)
	m.add_child(light)

	parent.add_child(m)
	return {"root": m, "mat": cap_mat, "light": light}


# ---------------------------------------------------------------------------
# 1. LEVEL 1: Broken Cedar Footbridge + Living Blossom Vine Archway
# ---------------------------------------------------------------------------
static func dress_bridge(bridge: Node3D, rotate: bool) -> void:
	var rig := Node3D.new()
	if rotate:
		rig.rotation.y = PI*.5
	bridge.add_child(rig)
	var b := CraftMesh.new()
	var bronze := _std_mat(Color("ac7f47"),.42,.48)
	var ink := _std_mat(Color("3a3731"),.38,.52)
	var offset := 1.6 if rotate else 1.7
	for side in [-1.,1.]:
		for d in [-1.,1.]:
			var p := Vector3(d*offset,0,side*1.8)
			for h in [.26,.72,.974]:
				CraftMesh.block(rig,p+Vector3.UP*h,Vector3(.261,.078,.26),ink,.012)
				CraftMesh.block(rig,p+Vector3.UP*(h+.037),Vector3(.264,.014,.264),bronze)
			_add_post_lantern(rig,p+Vector3.UP*1.024,ink,Color("ffd080"))
			for i in range(4):
				b.lobe(p+Vector3(-.128*d,.17,-side*(.34+i*.387)),Vector3(.04,.022,.04),Color("573529"))
		for i in range(18):
			var t := i/18.
			var u := (i+1)/18.
			var p := Vector3(lerpf(-offset,offset,t),.75-.284*sin(t*PI),side*1.79)
			var q := Vector3(lerpf(-offset,offset,u),.75-.284*sin(u*PI),side*1.79)
			b.tube(p,q,.029,.029,Color("725435"),6)
			b.leaf(p,Vector3(.135,-.14,.095*side),.086,.085,Color("74a05b"))
			if i%3==1:
				b.lobe(p+Vector3(0,-.074,side*.05),Vector3(.086,.085,.088),Color("eab1cc"),7,4)
	CraftMesh.put(rig,b.mesh())


static func build_level1_broken_bridge_vine(parent: Node, bridge_pos: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.position = bridge_pos
	parent.add_child(root)

	var wood_mat := VisualPolish.make_wood_mat(Color(0.68, 0.46, 0.25), Vector2(1.0, 4.5), 0.68, 0.88)
	var dark_wood := VisualPolish.make_wood_mat(Color(0.42, 0.26, 0.14), Vector2(1.0, 4.2), 0.72, 0.92)
	var vine_mat := VisualPolish.make_organic_mat(Color(0.18, 0.54, 0.26), 2.6, 0.65, 0.90)
	var leaf_mat := _std_mat(Color(0.32, 0.78, 0.42), 0.55, 0.0, Color(0.20, 0.62, 0.32), 0.22)
	var bud_pink := _std_mat(Color(1.0, 0.58, 0.78), 0.30, 0.0, Color(1.0, 0.48, 0.72), 1.15)
	var bud_cyan := _std_mat(Color(0.45, 0.98, 0.84), 0.28, 0.0, Color(0.35, 0.92, 0.78), 1.10)
	var stamen_gold := _std_mat(Color(1.0, 0.90, 0.42), 0.25, 0.0, Color(1.0, 0.82, 0.32), 1.35)

	# 3 Broken/Sunken Middle Planks resting tilted down in the shallow stream!
	var plank_targets := [
		{"x": -0.8, "y": 0.15, "broken_pos": Vector3(-0.82, -0.06, 0.08), "broken_rot": Vector3(8, 5, -24)},
		{"x": 0.0, "y": 0.17, "broken_pos": Vector3(0.04, -0.12, -0.10), "broken_rot": Vector3(-11, -7, 14)},
		{"x": 0.8, "y": 0.15, "broken_pos": Vector3(0.82, -0.05, 0.06), "broken_rot": Vector3(7, -4, 22)},
	]
	var sunken_planks: Array[Dictionary] = []
	for cfg in plank_targets:
		var p_holder := Node3D.new()
		p_holder.position = cfg["broken_pos"]
		p_holder.rotation_degrees = cfg["broken_rot"]
		root.add_child(p_holder)
		_box(p_holder, Vector3.ZERO, Vector3(0.72, 0.09, 3.8), wood_mat)
		sunken_planks.append({
			"node": p_holder,
			"rest_pos": Vector3(cfg["x"], cfg["y"], 0.0),
		})

	# Intertwined Living Vine Barrier & Rustic Warning Cross-Posts on West Bridgehead
	var vine_barrier := Node3D.new()
	vine_barrier.position = Vector3(-1.18, 0.0, 0.0)
	root.add_child(vine_barrier)

	for sz in [-1.55, 1.55]:
		_cyl(vine_barrier, Vector3(0, 0.68, sz), 0.11, 0.14, 1.36, dark_wood, 7, Vector3(sz * 2.5, 0, 4))

	# 3 Organic Curved 3D Vines weaving across the bridge entrance
	for v_idx in range(3):
		var pts: Array[Vector3] = []
		var base_y := 0.42 + float(v_idx) * 0.34
		for k in range(9):
			var u := float(k) / 8.0
			var zz := lerpf(-1.62, 1.62, u)
			var yy := base_y + sin(u * TAU + float(v_idx) * 1.4) * 0.16
			var xx := cos(u * PI * 2.0 + float(v_idx)) * 0.10
			pts.append(Vector3(xx, yy, zz))
		_swept_vine(vine_barrier, pts, 0.068, 0.048, vine_mat, 8)

		# 5-petal glowing blossom flowerheads & pointed leaves along each vine
		for b_u in [0.22, 0.50, 0.78]:
			var bz := lerpf(-1.5, 1.5, b_u) + float(v_idx - 1) * 0.15
			var by := base_y + sin(b_u * TAU + float(v_idx) * 1.4) * 0.16
			var pmat := bud_pink if (v_idx + int(b_u * 10)) % 2 == 0 else bud_cyan
			var fl := Node3D.new()
			fl.position = Vector3(0.06, by, bz)
			vine_barrier.add_child(fl)
			for pi in range(5):
				var pa := float(pi) / 5.0 * TAU + float(v_idx) * 0.4
				_sphere(fl, Vector3(0.02, cos(pa) * 0.068, sin(pa) * 0.068), Vector3(0.036, 0.088, 0.072), pmat, 8, 5)
			_sphere(fl, Vector3(0.04, 0, 0), Vector3(0.055, 0.055, 0.055), stamen_gold, 8, 5)
			_cyl(vine_barrier, Vector3(-0.04, by + 0.07, bz + 0.10), 0.0, 0.065, 0.16, leaf_mat, 5, Vector3(18, 0, -24))

	var col := _add_static_box(parent, bridge_pos, Vector3(2.2, 2.5, 3.8))
	return {
		"kind": "level1_bridge",
		"root": root,
		"vine_barrier": vine_barrier,
		"planks": sunken_planks,
		"collider": col,
	}


# ---------------------------------------------------------------------------
# 2. LEVEL 2 OUTER: Thorny Briar Vine & Split-Picket Wooden Fence Gate
# ---------------------------------------------------------------------------
static func build_level2_briar_fence_gate(parent: Node, gate_pos: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.position = gate_pos
	parent.add_child(root)

	var bark_mat := VisualPolish.make_organic_mat(Color(0.38, 0.25, 0.15), 2.4, 0.80, 0.96)
	var picket_mat := VisualPolish.make_organic_mat(Color(0.56, 0.38, 0.22), 2.2, 0.76, 0.94)
	var iron_mat := _std_mat(Color(0.18, 0.21, 0.24), 0.42, 0.65)
	var briar_mat := VisualPolish.make_organic_mat(Color(0.16, 0.46, 0.26), 2.8, 0.68, 0.92)
	var glow_bud := _std_mat(Color(0.55, 1.0, 0.78), 0.25, 0.0, Color(0.42, 0.96, 0.72), 1.35)

	# North & South Heavy Log Gateposts + Firefly Lanterns
	for side_v in [-1.0, 1.0]:
		var side: float = float(side_v)
		var pz: float = side * 2.15
		_cyl(root, Vector3(0, 0.95, pz), 0.18, 0.23, 1.90, bark_mat, 8)
		_add_post_lantern(root, Vector3(0, 1.90, pz), iron_mat, Color(0.62, 1.0, 0.68))

	# Two Hinged Rustic Wooden Picket Fence Doors (swing open along X when unlocked!)
	var doors: Array[Node3D] = []
	for side_v in [-1.0, 1.0]:
		var side: float = float(side_v)
		var hinge := Node3D.new()
		hinge.position = Vector3(0, 0, side * 2.05)
		root.add_child(hinge)
		doors.append(hinge)

		var span_dir: float = -side  # Points inward from hinge (+/-2.05) toward center (0.0)
		for rail_y_v in [0.42, 1.08]:
			var rail_y: float = float(rail_y_v)
			_box(hinge, Vector3(0, rail_y, span_dir * 0.98), Vector3(0.09, 0.11, 1.96), bark_mat)
		# Diagonal timber brace
		_box(hinge, Vector3(0.02, 0.75, span_dir * 0.98), Vector3(0.07, 0.09, 2.05), bark_mat, Vector3(span_dir * 19.0, 0, 0))

		# 5 Tapered Rustic Wooden Pickets per door leaf
		for p_i in range(5):
			var zz: float = span_dir * (0.24 + float(p_i) * 0.39)
			var h_var: float = 1.36 + float(p_i % 2) * 0.12
			_box(hinge, Vector3(0.05, h_var * 0.5 + 0.08, zz), Vector3(0.06, h_var, 0.18), picket_mat)
			# Pointed picket tip
			_cyl(hinge, Vector3(0.05, h_var + 0.16, zz), 0.0, 0.11, 0.18, picket_mat, 4, Vector3(0, 45, 0))

	# Intertwined Thorny Briar Vines binding both picket doors shut at the center
	var vine_seal := Node3D.new()
	root.add_child(vine_seal)
	for v_i in range(3):
		var pts: Array[Vector3] = []
		for k in range(8):
			var u := float(k) / 7.0
			var zz := lerpf(-1.65, 1.65, u)
			var yy := 0.45 + float(v_i) * 0.32 + sin(u * PI * 2.0 + float(v_i)) * 0.18
			var xx := 0.10 + cos(u * TAU + float(v_i)) * 0.06
			pts.append(Vector3(xx, yy, zz))
		_swept_vine(vine_seal, pts, 0.065, 0.045, briar_mat, 7)
	for bz in [-0.75, 0.0, 0.75]:
		_sphere(vine_seal, Vector3(0.14, 0.82 + absf(bz) * 0.12, bz), Vector3(0.17, 0.17, 0.17), glow_bud)

	var col := _add_static_box(parent, gate_pos, Vector3(1.2, 2.5, 4.6))
	return {
		"kind": "double_doors",
		"root": root,
		"door_l": doors[0],
		"door_r": doors[1],
		"open_sign": 1.0,
		"vine_seal": vine_seal,
		"collider": col,
	}


# ---------------------------------------------------------------------------
# 3. LEVEL 2 INNER MOAT: Raised Timber Drawbridge + Violet Rune-Vine Chains
# ---------------------------------------------------------------------------
static func build_level2_moat_drawbridge(parent: Node, bridge_pos: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.position = bridge_pos
	parent.add_child(root)

	var wood_mat := VisualPolish.make_organic_mat(Color(0.68, 0.46, 0.25), 2.2, 0.76, 0.94)
	var post_mat := VisualPolish.make_organic_mat(Color(0.42, 0.26, 0.14), 2.4, 0.80, 0.96)
	var iron_mat := _std_mat(Color(0.20, 0.22, 0.28), 0.38, 0.70)
	var rune_vine := _std_mat(Color(0.68, 0.46, 0.96), 0.30, 0.0, Color(0.58, 0.36, 0.92), 1.25)

	# North-side Winch Bollards holding the raised drawbridge leaf
	for sx in [-1.62, 1.62]:
		_cyl(root, Vector3(sx, 0.72, -1.35), 0.14, 0.17, 1.44, post_mat, 8)
		_cyl(root, Vector3(sx, 1.38, -1.35), 0.18, 0.18, 0.10, iron_mat, 8)

	# Hinged Drawbridge Span (hinged on North abutment z = -1.15, tilted up 68 degrees!)
	var leaf_pivot := Node3D.new()
	leaf_pivot.position = Vector3(0.0, 0.14, -1.12)
	leaf_pivot.rotation_degrees = Vector3(-68.0, 0.0, 0.0)
	root.add_child(leaf_pivot)

	# Longitudinal iron-strapped beams + 3 heavy cedar planks
	for bx in [-1.32, 1.32]:
		_box(leaf_pivot, Vector3(bx, -0.02, 1.12), Vector3(0.18, 0.08, 2.32), post_mat)
	var local_zs := [0.37, 1.12, 1.87]
	var local_ys := [0.01, 0.03, 0.01]
	for i in range(3):
		_box(leaf_pivot, Vector3(0.0, local_ys[i], local_zs[i]), Vector3(3.76, 0.09, 0.68), wood_mat)

	var hinge := CraftMesh.new()
	for d in [-1.,1.]:
		_box(leaf_pivot,Vector3(1.37*d,-.061,1.105),Vector3(.142,.063,2.22),iron_mat)
		for k in range(6):
			hinge.lobe(Vector3(d*1.37,-.101,.174+.374*k),Vector3(.053,.029,.053),Color("c59153"))
		_box(leaf_pivot,Vector3(d*.68,-.064,1.123),Vector3(.109,.061,2.41),post_mat,Vector3(0,33*d,0))
	for j in range(16):
		var a := TAU*j/16.
		var a2 := TAU*(j+1)/16.
		var p := Vector3(0,-.11,1.09)
		hinge.tube(p+Vector3(cos(a),0,sin(a))*.319,p+Vector3(cos(a2),0,sin(a2))*.319,.035,.035,Color("e9bd6a"))
	CraftMesh.put(leaf_pivot,hinge.mesh())
	# Glowing Violet Rune-Vine Chains tethering the raised span to the bollards
	var vine_tethers := Node3D.new()
	root.add_child(vine_tethers)
	for sx in [-1.48, 1.48]:
		_swept_vine(
			vine_tethers,
			[
				Vector3(sx, 1.32, -1.32),
				Vector3(sx * 0.96, 1.56, -0.82),
				Vector3(sx * 0.92, 1.88, -0.32),
			],
			0.052, 0.042, rune_vine, 7
		)
	_sphere(vine_tethers, Vector3(0, 1.35, -0.58), Vector3(0.28, 0.28, 0.28), rune_vine)

	var col := _add_static_box(parent, bridge_pos, Vector3(3.8, 2.6, 2.2))
	return {
		"kind": "drawbridge",
		"root": root,
		"leaf_pivot": leaf_pivot,
		"vine_seal": vine_tethers,
		"collider": col,
	}


# ---------------------------------------------------------------------------
# 4. LEVEL 3 GATE 1 (East): Cedar fence with a swept copper lintel
# ---------------------------------------------------------------------------
static func build_level3_ranch_fence_gate(parent: Node, gate_pos: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.position = gate_pos
	parent.add_child(root)

	var cedar := VisualPolish.make_organic_mat(Color(0.62, 0.38, 0.20), 2.2, 0.76, 0.94)
	var dark_log := VisualPolish.make_organic_mat(Color(0.38, 0.22, 0.13), 2.4, 0.80, 0.96)
	var stone_mat := VisualPolish.make_organic_mat(Color(0.42, 0.38, 0.40), 2.2, 0.78, 0.98)
	for side_v in [-1.0, 1.0]:
		var side: float = float(side_v)
		var x_mid: float = side * 4.15
		var x_outer: float = side * 5.85
		for px_v in [x_mid, x_outer]:
			var px: float = float(px_v)
			_cyl(root, Vector3(px, 0.65, 0), 0.12, 0.15, 1.30, dark_log, 7)
		for ry_v in [0.42, 0.86, 1.18]:
			var ry: float = float(ry_v)
			_box(root, Vector3(side * 4.12, ry, 0.04), Vector3(3.55, 0.10, 0.08), cedar, Vector3(0, 0, side * 1.2))
		# Decorative canyon rock at outer joint
		_sphere(root, Vector3(x_outer, 0.32, 0.25), Vector3(1.15, 0.78, 0.95), stone_mat, 6, 4)
		# Permanent collider for the flanking fence wing (leaves clean 4.76m road opening!)
		_add_static_box(parent, gate_pos + Vector3(side * 4.20, 0, 0), Vector3(3.65, 2.5, 1.4))

	return _build_fire_gate(parent, root, gate_pos, false)


# The west gate echoes the arched iron fence.
static func build_level3_iron_arch_gate(parent: Node, gate_pos: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.position = gate_pos
	parent.add_child(root)

	var stone_mat := VisualPolish.make_organic_mat(Color(0.48, 0.44, 0.46), 2.2, 0.76, 0.96)
	var iron_mat := _std_mat(Color(0.15, 0.16, 0.20), 0.34, 0.78)
	var brass_mat := _std_mat(Color(0.92, 0.74, 0.34), 0.26, 0.82, Color(0.88, 0.66, 0.24), 0.28)
	for side_v in [-1.0, 1.0]:
		var side: float = float(side_v)
		_box(root, Vector3(side * 4.18, 0.24, 0), Vector3(3.55, 0.48, 0.42), stone_mat)
		_box(root, Vector3(side * 4.18, 0.52, 0), Vector3(3.65, 0.08, 0.48), stone_mat)
		_box(root, Vector3(side * 4.18, 1.32, 0), Vector3(3.55, 0.06, 0.06), iron_mat)
		for i in range(8):
			var fx: float = side * (2.62 + float(i) * 0.44)
			_cyl(root, Vector3(fx, 0.96, 0), 0.028, 0.028, 0.92, iron_mat, 6)
			_cyl(root, Vector3(fx, 1.48, 0), 0.0, 0.055, 0.14, brass_mat, 4, Vector3(0, 45, 0))
		_add_static_box(parent, gate_pos + Vector3(side * 4.20, 0, 0), Vector3(3.65, 2.5, 1.4))

	return _build_fire_gate(parent, root, gate_pos, true)


static func _flame_cluster(parent: Node3D, base: Vector3, size: float, flame: Material, mesh: ArrayMesh) -> void:
	for i in 5:
		var a := TAU * i / 4.0
		var offset := Vector3.ZERO if i == 4 else Vector3(cos(a),0,sin(a)) * .154
		var wisp := CraftMesh.put(parent, mesh, base + offset*size, flame)
		wisp.scale = Vector3.ONE * size * (1.0 if i == 4 else .48 + .09 * (i%3))
		wisp.rotation.z = -offset.x * 1.86
		wisp.rotation.x = offset.z * 1.86
		wisp.extra_cull_margin = .32
		wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _build_fire_gate(parent: Node, root: Node3D, gate_pos: Vector3, arched: bool) -> Dictionary:
	var iron := _std_mat(Color("322632"), .42, .62)
	var bronze := _std_mat(Color("ce7a36"), .32, .72, Color("9d360c"), .22)
	var stone := VisualPolish.make_organic_mat(Color("56424a"), 3.1, .72, .91)
	var wood := VisualPolish.make_organic_mat(Color("823126") if not arched else Color("4f2938"), 2.7, .61, .95)
	var hot := _std_mat(Color("ffe694"), .32, .17, Color("ff6212"), 1.3)
	var flame := ShaderMaterial.new()
	flame.shader = preload("res://assets/shaders/maple_flame.gdshader")
	var fire_mesh := HomeFurniture3D.lathed_mesh([Vector2(.08,0),Vector2(.18,.09),Vector2(.22,.24),Vector2(.205,.39),Vector2(.158,.53),Vector2(.11,.62),Vector2(.081,.73),Vector2(.048,.84),Vector2(.024,.93),Vector2(.002,1)], 12)
	var doors: Array[Node3D] = []
	var trim := CraftMesh.new()
	for s in [-1.0, 1.0]:
		var side: float = s
		var x := side * 2.43
		for j in 5:
			CraftMesh.block(root, Vector3(x, .262+j*.495, 0), Vector3(.628,.488,.668), stone, .049)
		for y in [.18, .44, 2.16, 2.42]:
			var wide: bool = y == .18 or y == 2.42
			CraftMesh.block(root, Vector3(x, y, 0), Vector3(.86,.26,.84) if wide else Vector3(.706,.077,.724), iron if wide else bronze)
		for front in [-1.0, 1.0]:
			var at := Vector3(x, 1.31, .34*front)
			trim.tube(at-Vector3.UP*.79, at+Vector3.UP*.79,.068,.068,Color("8d4929"), 6)
			CraftMesh.block(root, at, Vector3(.055,1.3,.06), hot,.012)
			CraftMesh.block(root, at+Vector3(0,0,front*.045),Vector3(.25,.25,.075),bronze).rotation.z=PI*.25
		_cyl(root, Vector3(x,2.65,0), .399, .24, .24, bronze, 10)
		_cyl(root, Vector3(x,2.755,0), .423, .42, .081, iron, 10)
		_flame_cluster(root, Vector3(x,2.78,0), 1.18, flame, fire_mesh)
		var torch := OmniLight3D.new()
		torch.position = Vector3(x,2.98,.28)
		torch.light_color = Color("ff883c")
		torch.light_energy = 1.69
		torch.omni_range = 4.25
		root.add_child(torch)
		var hinge := Node3D.new()
		hinge.position.x = side * 2.20
		root.add_child(hinge)
		doors.append(hinge)
		var inwards := -side
		for i in 7:
			var u := (i + .5) / 7.0
			var h := 1.84 + (.54 * sin(u * PI * .5) if arched else .23*pow(u,3))
			CraftMesh.block(hinge, Vector3(inwards*u*2.17,.13+h*.5,0), Vector3(.303,h,.173), wood,.026)
			CraftMesh.block(hinge, Vector3(inwards*u*2.17,.13+h,0), Vector3(.307,.085,.205), bronze,.016)
		for y in [.284,1.806]:
			CraftMesh.block(hinge, Vector3(inwards*1.09,y,0),Vector3(2.17,.151,.225),iron)
			CraftMesh.block(hinge, Vector3(inwards*1.09,y+.016,0),Vector3(2.17,.029,.233),bronze)
		for u in [.135,2.08]:
			CraftMesh.block(hinge, Vector3(inwards*u,1.04,0),Vector3(.133,1.87,.24),iron)
		var wings := CraftMesh.new()
		for front in [-1.0,1.0]:
			for j in 3:
				var base := Vector3(inwards*1.83, .767 + j*.21, front*.143)
				var tip := base + Vector3(side*(1.03+j*.20),.016+(j-1)*.35,0)
				var mid := base.lerp(tip,.54)
				var n := Vector3(0,0,front)
				wings.quad(base,mid+Vector3.UP*.117,tip,mid-Vector3.UP*.094,Color("d49648"),n)
				wings.quad(base+n*.005,mid+Vector3.UP*.06+n*.005,tip+n*.005,mid-Vector3.UP*.04+n*.005,Color("912e17"),n)
				wings.tube(base,tip,.018,.007,Color("ffd461"),5)
		CraftMesh.put(hinge, wings.mesh())
	CraftMesh.put(root,trim.mesh())
	# Bronze-edged arch in the west, gently rising tips in the east.
	var beam: Array[Vector3] = []
	var piping: Array[Vector3] = []
	for i in 29:
		var u := i/14.0 - 1.0
		var y := 2.39 + cos(u*PI*.5)*.58 if arched else 2.38+.245*pow(absf(u),4)
		var v := Vector3(u * (2.45 if arched else 3.16), y, 0)
		beam.append(v)
		piping.append(v + Vector3(0,.067,.106))
	CraftMesh.put(root,HomeFurniture3D.swept_tube(beam,.148,10),Vector3.ZERO,iron)
	CraftMesh.put(root,HomeFurniture3D.swept_tube(piping,.047,8),Vector3.ZERO,bronze)
	var seal := Node3D.new()
	root.add_child(seal)
	seal.position = Vector3(0,1.039,0)
	for band in [[.626,.33,bronze],[.555,.35,iron],[.459,.37,hot],[.416,.389,iron]]:
		_cyl(seal,Vector3.ZERO,band[0],band[0],band[1],band[2],8,Vector3(90,0,0))
	for side in [-1.,1.]:
		_flame_cluster(seal,Vector3(0,-.278,side*.231),.714,flame,fire_mesh)
	# Narrow tongues rise out of the sill. Both the sill and its fire recede on unlock.
	CraftMesh.block(seal,Vector3(0,-.932,.12),Vector3(4.25,.172,.38),iron,.04)
	CraftMesh.block(seal,Vector3(0,-.876,.27),Vector3(4.18,.047,.112),hot,.016)
	for j in range(-12,13):
		var f := CraftMesh.put(seal, fire_mesh, Vector3(.164*j,-.906,.188), flame)
		f.scale = Vector3(.54,.546+.21*cos(j*2.47)+.079*sin(j*1.53),.46)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var col := _add_static_box(parent, gate_pos, Vector3(4.8, 2.5, 1.5))
	return {
		"kind": "double_doors_z",
		"root": root,
		"door_l": doors[0],
		"door_r": doors[1],
		"vine_seal": seal,
		"collider": col,
	}


# ---------------------------------------------------------------------------
# Unified Unlock Choreography (Repairs Broken Bridges / Swings Gates Open!)
# ---------------------------------------------------------------------------
static func unlock(gate_data: Dictionary) -> void:
	if gate_data.is_empty():
		return
	var col: StaticBody3D = gate_data.get("collider", null)
	if col and is_instance_valid(col):
		col.queue_free()

	var root: Node3D = gate_data.get("root", null)
	if root == null or not is_instance_valid(root):
		return

	var seal: Node3D = gate_data.get("vine_seal", gate_data.get("vine_barrier", null))
	if seal and is_instance_valid(seal):
		var stw := root.create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
		stw.tween_property(seal, "scale", Vector3(1.15, 0.02, 1.15), 0.34)
		stw.parallel().tween_property(seal, "position:y", seal.position.y - 0.55, 0.34)
		stw.tween_callback(seal.queue_free)

	var kind: String = gate_data.get("kind", "")
	if kind == "level1_bridge":
		var planks: Array = gate_data.get("planks", [])
		for i in range(planks.size()):
			var p_info: Dictionary = planks[i]
			var p_node: Node3D = p_info["node"]
			var rest_pos: Vector3 = p_info["rest_pos"]
			if is_instance_valid(p_node):
				var tw := root.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
				tw.tween_interval(float(i) * 0.07)
				tw.tween_property(p_node, "position", rest_pos, 0.46)
				tw.parallel().tween_property(p_node, "rotation_degrees", Vector3.ZERO, 0.46)
	elif kind == "drawbridge":
		var leaf: Node3D = gate_data.get("leaf_pivot", null)
		if leaf and is_instance_valid(leaf):
			var tw := root.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
			tw.tween_property(leaf, "rotation_degrees:x", 0.0, 0.55)
	elif kind == "double_doors":
		var dl: Node3D = gate_data.get("door_l", null)
		var dr: Node3D = gate_data.get("door_r", null)
		var tw := root.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		if dl and is_instance_valid(dl):
			tw.parallel().tween_property(dl, "rotation_degrees:y", -104.0, 0.56)
		if dr and is_instance_valid(dr):
			tw.parallel().tween_property(dr, "rotation_degrees:y", 104.0, 0.56)
	elif kind == "double_doors_z":
		var dl2: Node3D = gate_data.get("door_l", null)
		var dr2: Node3D = gate_data.get("door_r", null)
		var tw2 := root.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		if dl2 and is_instance_valid(dl2):
			tw2.parallel().tween_property(dl2, "rotation_degrees:y", 106.0, 0.58)
		if dr2 and is_instance_valid(dr2):
			tw2.parallel().tween_property(dr2, "rotation_degrees:y", -106.0, 0.58)
