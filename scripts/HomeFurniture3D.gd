extends RefCounted
class_name HomeFurniture3D

## High-craft procedural 3D architectural furniture, sanitary ware (Sitting Toilet & Squat Toilet),
## kitchenware, balcony greenery & lived-in micro-props builder for "我们的家" (HomeScene).
## Strictly honors the 5 Craft Red Lines:
##  - Sculpted lathed ceramics, parallel-transport curved gooseneck faucets, beveled plump cushions/duvets
##  - Distinct physically grounded materials (organic wood, glossy ceramic glaze, clear glass, brushed brass/chrome, matte fabric)
##  - Rich everyday micro-details (teacups, remote, alarm clock, fridge magnets, toilet paper, soap, swaying hoodies, keepsake shelf)


static func mat(col: Color, rough: float = 0.65, metal: float = 0.0, emit_col: Color = Color.BLACK, emit_e: float = 0.0, alpha: float = 1.0, pre_emit: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.50 if rough < 0.28 else (0.28 if rough < 0.55 else 0.14)
	if rough >= 0.72 and alpha >= 1.0:
		m.rim_enabled = true
		m.rim = 0.14
		m.rim_tint = 0.35
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit_e > 0.0 or pre_emit:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m


static func ceramic_mat(tint: Color = Color(0.97, 0.98, 0.99)) -> StandardMaterial3D:
	return mat(tint, 0.13, 0.04)


static func chrome_mat() -> StandardMaterial3D:
	return mat(Color(0.84, 0.87, 0.90), 0.18, 0.90)


static func brass_mat() -> StandardMaterial3D:
	return mat(Color(0.86, 0.70, 0.34), 0.24, 0.86)


static func glass_mat(tint: Color = Color(0.76, 0.90, 0.96), alpha: float = 0.26) -> StandardMaterial3D:
	var m := mat(tint, 0.07, 0.10, Color.BLACK, 0.0, alpha)
	m.metallic_specular = 0.72
	return m


enum Finish { OAK, PLANKS, LINEN, PLASTER, STONE, PLAID, RUG }


static func surface(col: Color, style: Finish, density: float = 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/home_finishes.gdshader")
	m.set_shader_parameter("tint", col)
	m.set_shader_parameter("finish", style)
	m.set_shader_parameter("scale", density)
	return m


static func fabric_mat(col: Color) -> ShaderMaterial:
	return surface(col, Finish.LINEN)


static func wood_mat(col: Color = Color(0.56, 0.37, 0.22), n_scale: float = 1.8) -> Material:
	return surface(col, Finish.OAK, n_scale)


static func contact(parent: Node3D, pos: Vector3, size: Vector2, alpha: float, power: float = 2.0) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = size
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/home_contact.gdshader")
	m.set_shader_parameter("opacity", alpha)
	m.set_shader_parameter("power", power)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func box(parent: Node3D, pos: Vector3, sz: Vector3, m: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func cyl(parent: Node3D, pos: Vector3, rt: float, rb: float, h: float, m: Material, rot_deg: Vector3 = Vector3.ZERO, segs: int = 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func sphere(parent: Node3D, pos: Vector3, sc: Vector3, m: Material, segs: int = 16, rings: int = 10, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = segs
	sm.rings = rings
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	mi.scale = sc
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func lathed_mesh(profile: Array, segs: int = 28) -> ArrayMesh:
	## Smooth lathed surface around Y axis from bottom-to-top Vector2(radius, y). Proven Godot 4 outward winding!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for pt in profile:
		var r: float = maxf(0.002, float(pt.x))
		var y: float = float(pt.y)
		var ring: Array[Vector3] = []
		for s in range(segs):
			var a := float(s) / float(segs) * TAU
			ring.append(Vector3(cos(a) * r, y, sin(a) * r))
		rings.append(ring)
	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for s in range(segs):
			var sn := (s + 1) % segs
			st.add_vertex(r0[sn]); st.add_vertex(r1[sn]); st.add_vertex(r1[s])
			st.add_vertex(r0[sn]); st.add_vertex(r1[s]); st.add_vertex(r0[s])
	st.generate_normals()
	return st.commit()


static func swept_tube(pts: Array[Vector3], radius: float, segs: int = 10) -> ArrayMesh:
	## Rotation-minimizing parallel-transport swept tube (zero Frenet twist on curved faucets/handles!).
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
			side = prev_side - tang * prev_side.dot(tang)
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


static func plush_cushion_mesh(w: float, h: float, d: float, puff: float = 0.08) -> ArrayMesh:
	## Sculpted plump rounded fabric cushion / duvet / pillow mesh (replaces sharp ugly BoxMeshes!).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lat_n := 14
	var lon_n := 32
	var hw := w * 0.5
	var hh := h * 0.5
	var hd := d * 0.5
	var rings: Array = []
	for i in range(lat_n + 1):
		var v := float(i) / float(lat_n) # 0=bottom, 1=top
		var phi := lerpf(-PI * 0.5, PI * 0.5, v)
		var sp := sin(phi)
		var cp := cos(phi)
		# Super-ellipsoid squircle profile (round corners, plump top!)
		var sy: float = signf(sp) * pow(absf(sp), 0.58) * (hh + puff * 0.45)
		var rad_scale: float = 0.0 if (i == 0 or i == lat_n) else pow(maxf(0.0, cp), 0.46)
		var ring: Array[Vector3] = []
		for s in range(lon_n):
			var a := float(s) / float(lon_n) * TAU
			var ca := cos(a)
			var sa := sin(a)
			var sx: float = signf(ca) * pow(absf(ca), 0.52) * hw * rad_scale
			var sz: float = signf(sa) * pow(absf(sa), 0.52) * hd * rad_scale
			ring.append(Vector3(sx, sy, sz))
		rings.append(ring)
	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for s in range(lon_n):
			var sn := (s + 1) % lon_n
			if i == 0:
				st.add_vertex(r0[0]); st.add_vertex(r1[sn]); st.add_vertex(r1[s])
			elif i == rings.size() - 2:
				st.add_vertex(r0[sn]); st.add_vertex(r1[0]); st.add_vertex(r0[s])
			else:
				st.add_vertex(r0[sn]); st.add_vertex(r1[sn]); st.add_vertex(r1[s])
				st.add_vertex(r0[sn]); st.add_vertex(r1[s]); st.add_vertex(r0[s])
	st.generate_normals()
	return st.commit()


static func add_cushion(parent: Node3D, pos: Vector3, sz: Vector3, m: Material, rot_deg: Vector3 = Vector3.ZERO, puff: float = 0.06) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = plush_cushion_mesh(sz.x, sz.y, sz.z, puff)
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func add_faucet(parent: Node3D, base_pos: Vector3, height: float = 0.34, reach: float = 0.20, rot_y_deg: float = 0.0) -> Node3D:
	## Sculpted curved chrome gooseneck faucet with base escutcheon & mixer lever!
	var f := Node3D.new()
	f.position = base_pos
	f.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(f)
	var ch := chrome_mat()
	cyl(f, Vector3(0.0, 0.02, 0.0), 0.042, 0.052, 0.04, ch, Vector3.ZERO, 14)
	var pts: Array[Vector3] = [
		Vector3(0.0, 0.03, 0.0),
		Vector3(0.0, height * 0.65, 0.0),
		Vector3(0.0, height * 0.96, reach * 0.28),
		Vector3(0.0, height, reach * 0.68),
		Vector3(0.0, height * 0.80, reach),
		Vector3(0.0, height * 0.64, reach * 1.02),
	]
	var pipe := MeshInstance3D.new()
	pipe.mesh = swept_tube(pts, 0.022, 10)
	pipe.material_override = ch
	f.add_child(pipe)
	# Sleek side mixer handle
	cyl(f, Vector3(0.045, 0.075, 0.0), 0.012, 0.015, 0.09, ch, Vector3(0, 0, -72), 10)
	return f


static func add_potted_plant(parent: Node3D, pos: Vector3, scale_v: float = 1.0, pot_col: Color = Color(0.80, 0.46, 0.30), leaf_col: Color = Color(0.22, 0.58, 0.34), flowers: bool = false) -> Node3D:
	## Sculpted lathed terracotta/ceramic planter with layered curved leaves & optional daisies!
	var p := Node3D.new()
	p.position = pos
	p.scale = Vector3.ONE * scale_v
	parent.add_child(p)

	var pot_prof := [
		Vector2(0.01, 0.0), Vector2(0.20, 0.0), Vector2(0.26, 0.32),
		Vector2(0.28, 0.36), Vector2(0.28, 0.42), Vector2(0.23, 0.42), Vector2(0.21, 0.34), Vector2(0.01, 0.34)
	]
	var pm := MeshInstance3D.new()
	pm.mesh = lathed_mesh(pot_prof, 20)
	pm.material_override = mat(pot_col, 0.56)
	p.add_child(pm)

	cyl(p, Vector3(0.0, 0.35, 0.0), 0.22, 0.21, 0.04, mat(Color(0.24, 0.16, 0.11), 0.94), Vector3.ZERO, 16)

	var lmat := mat(leaf_col,.69)
	lmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lmat2 := mat(leaf_col.lightened(.13),.67)
	lmat2.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in range(13):
		var a := i * 2.39996
		var tier := 0 if i < 6 else 1
		var stem_h := .14 + i*.042 + .06*cos(a)
		var rad := .19 - .008*i
		var spts: Array[Vector3] = [
			Vector3(0.0, 0.35, 0.0),
			Vector3(cos(a) * rad * 0.45, 0.35 + stem_h * 0.65, sin(a) * rad * 0.45),
			Vector3(cos(a) * rad, 0.35 + stem_h, sin(a) * rad),
		]
		var smi := MeshInstance3D.new()
		smi.mesh = swept_tube(spts, 0.016, 6)
		smi.material_override = lmat
		p.add_child(smi)
		# Curved blades taper to a point and fold down on both sides of the midrib.
		var blade := SurfaceTool.new()
		blade.begin(Mesh.PRIMITIVE_TRIANGLES)
		var along := Vector3(cos(a),0,sin(a))
		var crosswise := Vector3(-sin(a),0,cos(a))
		var spine: Array[Vector3] = []
		for j in range(10):
			var t := j / 9.0
			var tip := spts[2] + along*t*(.38-.007*i) + Vector3.UP*(.105*sin(t*PI)+t*(.024*i-.16))
			spine.append(tip)
			var width := .126 * pow(maxf(.0001,sin(t*PI)),.69)
			blade.add_vertex(tip+width*(crosswise-Vector3.UP*.39))
			blade.add_vertex(tip)
			blade.add_vertex(tip-width*(crosswise+Vector3.UP*.31))
			if j > 0:
				for k in [0,1]:
					var n: int = 3*j+k
					for index in [n-3,n,n+1,n-3,n+1,n-2]:
						blade.add_index(index)
		blade.generate_normals()
		var leaf := MeshInstance3D.new()
		leaf.mesh = blade.commit()
		leaf.material_override = lmat2 if tier == 1 else lmat
		p.add_child(leaf)
		if scale_v > 1.0:
			var vein := MeshInstance3D.new()
			vein.mesh = swept_tube(spine,.004,5)
			vein.material_override = mat(leaf_col.lightened(.27))
			p.add_child(vein)

	if flowers:
		var petal_m := mat(Color(0.99, 0.97, 0.90), 0.48)
		var core_m := mat(Color(0.98, 0.78, 0.22), 0.42)
		for fi in range(4):
			var fa := float(fi) * 1.62 + 0.4
			var fp := Vector3(cos(fa) * 0.18, 0.78 + float(fi % 2) * 0.12, sin(fa) * 0.18)
			var stalk := MeshInstance3D.new()
			stalk.mesh = swept_tube([Vector3(0,.35,0),fp],.009,5)
			stalk.material_override = lmat
			p.add_child(stalk)
			sphere(p, fp, Vector3(0.06, 0.04, 0.06), core_m, 10, 6)
			for pi in range(6):
				var pa := float(pi) / 6.0 * TAU
				sphere(p, fp + Vector3(cos(pa) * 0.055, 0.0, sin(pa) * 0.055), Vector3(0.055, 0.022, 0.032), petal_m, 8, 5, Vector3(0, -rad_to_deg(pa), 0))
	return p


static func add_wall_painting(parent: Node3D, pos: Vector3, sz: Vector2, rot_y_deg: float, art: Texture2D) -> Node3D:
	var g := Node3D.new()
	g.position = pos
	g.rotation_degrees.y = rot_y_deg
	parent.add_child(g)
	box(g,Vector3.ZERO,Vector3(sz.x+.09,sz.y+.09,.045),wood_mat(Color("563321")))
	box(g,Vector3(0,0,.025),Vector3(sz.x+.023,sz.y+.023,.014),brass_mat())
	box(g,Vector3(0,0,.032),Vector3(sz.x,sz.y,.01),mat(Color("f8ecd7")))
	var paper := mat(Color.WHITE,.93)
	paper.albedo_texture = art
	paper.emission_enabled = true
	paper.emission_texture = art
	paper.emission = Color.WHITE
	paper.emission_energy_multiplier = .14
	var print_mesh := QuadMesh.new()
	print_mesh.size = sz - Vector2(.13,.13)
	var print_plane := MeshInstance3D.new()
	print_plane.mesh = print_mesh
	print_plane.position.z = .043
	print_plane.material_override = paper
	g.add_child(print_plane)
	return g


static func _entry(parent: Node3D, refs: Dictionary) -> void:
	var rug := surface(Color("e4c496"), Finish.RUG, 1.82)
	cyl(parent, Vector3(-.28,.010,.83),1.82,1.82,.018,rug,Vector3.ZERO,96)
	var entry := Node3D.new()
	entry.position = Vector3(2.05,0,-1.36)
	parent.add_child(entry)
	refs["entry"] = entry
	var walnut := wood_mat(Color("744832"))
	var ash := wood_mat(Color("bc8860"))
	var sage := mat(Color("567564"))
	var gold := brass_mat()
	# A low tambour cabinet with turned legs and two inset brass pulls.
	for x in [-.79,.79]:
		for z in [-.16,.16]:
			cyl(entry, Vector3(x,.13,z),.043,.024,.26,walnut)
	box(entry,Vector3(0,.46,0),Vector3(1.84,.52,.48),walnut)
	add_cushion(entry,Vector3(0,.74,0),Vector3(1.93,.064,.54),ash,Vector3.ZERO,.006)
	for side in [-1,1]:
		box(entry,Vector3(.45*side,.46,.243),Vector3(.86,.425,.032),sage)
		for n in range(13):
			cyl(entry,Vector3(side*(.063+n*.064),.46,.257),.021,.021,.412,sage,Vector3.ZERO,8)
		cyl(entry,Vector3(.10*side,.46,.304),.017,.017,.138,gold)
		for y in [.407,.513]:
			cyl(entry,Vector3(.10*side,y,.274),.011,.011,.064,gold,Vector3(90,0,0))
	add_wall_painting(entry,Vector3(-.04,1.575,-.29),Vector2(1.19,.83),0,preload("res://assets/home/moon_river.svg"))
	add_potted_plant(entry,Vector3(.66,.775,0),.63,Color("cb7459"),Color("527953"),true)
	for i in range(3):
		var spine := mat([Color("a04535"),Color("d29446"),Color("315f59")][i])
		box(entry,Vector3(-.15+.022*i,.806+.06*i,.042),Vector3(.38,.056,.27),spine)
		box(entry,Vector3(-.15+.022*i,.806+.06*i,.18),Vector3(.32,.029,.006),mat(Color("e4ce9c")))
	# Opal reading light on a fluted brass pedestal.
	cyl(entry,Vector3(-.705,.804,.036),.085,.126,.060,gold)
	cyl(entry,Vector3(-.705,.88,.036),.035,.035,.15,gold)
	sphere(entry,Vector3(-.705,1.025,.036),Vector3(.26,.26,.26),mat(Color("f4cc8f"),.65,0,Color("ffbb58"),.57),24,14)
	var light := OmniLight3D.new()
	light.position = Vector3(-.68,1.19,.17)
	light.light_color = Color("ffbd70")
	light.omni_range = 2.1
	light.light_energy = .29
	entry.add_child(light)


# ==============================================================================
# 1. LIVING ROOM: PLUSH SOFA, COFFEE TABLE, MEDIA CONSOLE, TV, FLOOR LAMP, KEEPSAKE SHELF
# ==============================================================================
static func build_living_room(parent: Node3D) -> Dictionary:
	var refs := {}
	_entry(parent,refs)
	var walnut := wood_mat(Color(0.44, 0.27, 0.16), 1.6)
	var oak := wood_mat(Color(0.68, 0.48, 0.28), 1.7)
	var sofa_fab := fabric_mat(Color("e4ceaa"))
	var sofa_trim := fabric_mat(Color("ae8767"))

	# 1. Fringed warm oatmeal plush living room rug
	var rug := Node3D.new()
	rug.position = Vector3(-2.4, 0.015, 0.55)
	parent.add_child(rug)
	box(rug, Vector3(0.0, 0.0, 0.0), Vector3(5.6, 0.025, 3.1), fabric_mat(Color(0.70, 0.64, 0.56)))
	# Woven teal-gold border frame + cute side tassels!
	box(rug, Vector3(0.0, 0.014, -1.34), Vector3(5.1, 0.008, 0.10), fabric_mat(Color(0.28, 0.52, 0.48)))
	box(rug, Vector3(0.0, 0.014, 1.34), Vector3(5.1, 0.008, 0.10), fabric_mat(Color(0.28, 0.52, 0.48)))
	var fringe_m := fabric_mat(Color(0.76, 0.70, 0.60))
	for side in [-1.0, 1.0]:
		for fi in range(14):
			var fz := lerpf(-1.42, 1.42, float(fi) / 13.0)
			box(rug, Vector3(side * 2.88, 0.004, fz), Vector3(0.18, 0.012, 0.05), fringe_m)

	var piping := fabric_mat(Color("9a5736"))
	for side in [-1, 1]:
		box(rug,Vector3(0,.015,side*1.44),Vector3(5.32,.006,.028),piping)
		box(rug,Vector3(side*2.61,.015,0),Vector3(.028,.006,2.89),piping)

	# 2. Sculpted Plush 3-Seater Fabric Sofa (compact 2.86m span so generous aisle clears doorways!)
	var sofa := Node3D.new()
	sofa.position = Vector3(-7.75, 0.0, 0.55)
	sofa.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	parent.add_child(sofa)
	# Tapered walnut legs
	for lx in [-1.26, 1.26]:
		for lz in [-0.44, 0.44]:
			cyl(sofa, Vector3(lx, 0.11, lz), 0.052, 0.034, 0.22, walnut, Vector3.ZERO, 12)
	# Upholstered base plinth
	add_cushion(sofa, Vector3(0.0, 0.28, 0.0), Vector3(2.86, 0.20, 1.14), sofa_trim, Vector3.ZERO, 0.03)
	# 3 plump individually beveled seat cushions!
	for sx in [-0.84, 0.0, 0.84]:
		add_cushion(sofa, Vector3(sx, 0.48, 0.08), Vector3(0.84, 0.25, 0.92), sofa_fab, Vector3.ZERO, 0.05)
	# Curved supportive backrest + 3 plush back pillows
	add_cushion(sofa, Vector3(0.0, 0.78, -0.43), Vector3(2.84, 0.72, 0.28), sofa_trim, Vector3(-6.0, 0.0, 0.0), 0.05)
	for sx in [-0.82, 0.0, 0.82]:
		add_cushion(sofa, Vector3(sx, 0.82, -0.25), Vector3(0.82, 0.50, 0.25), sofa_fab, Vector3(-11.0, 0.0, 0.0), 0.07)
	# Rounded plush armrests on left & right
	for side in [-1.0, 1.0]:
		add_cushion(sofa, Vector3(side * 1.38, 0.62, 0.02), Vector3(0.30, 0.54, 1.08), sofa_trim, Vector3.ZERO, 0.06)
	# Tilted colorful soft throw pillows (terracotta, sage mint, mustard gold!)
	add_cushion(sofa, Vector3(-1.02, 0.76, -0.02), Vector3(0.44, 0.42, 0.18), surface(Color("bc5a43"), Finish.PLAID), Vector3(-14, 24, 12), 0.06)
	add_cushion(sofa, Vector3(1.02, 0.75, -0.04), Vector3(0.42, 0.40, 0.18), fabric_mat(Color(0.34, 0.62, 0.52)), Vector3(-12, -26, -10), 0.06)
	add_cushion(sofa, Vector3(0.68, 0.70, 0.06), Vector3(0.36, 0.34, 0.16), fabric_mat(Color(0.92, 0.72, 0.28)), Vector3(-16, -12, 16), 0.05)

	# Contrast welting follows the equator of each cushion.
	var cord := fabric_mat(Color("b18b61"))
	for sx in [-.84,0.,.84]:
		var outline: Array[Vector3] = []
		for j in range(49):
			var a := TAU*j/48.0
			outline.append(Vector3(sx + signf(cos(a))*pow(absf(cos(a)),.52)*.422,.48,.08 + signf(sin(a))*pow(absf(sin(a)),.52)*.462))
		var seam := MeshInstance3D.new()
		seam.mesh = swept_tube(outline,.008,6)
		seam.material_override = cord
		sofa.add_child(seam)

	# 3. Sculpted Walnut Coffee Table with Teacups, Coasters & TV Remote! (x = -5.25, z = 0.55)
	var ct := Node3D.new()
	ct.position = Vector3(-5.25, 0.0, 0.55)
	parent.add_child(ct)
	for lx in [-0.55, 0.55]:
		for lz in [-0.95, 0.95]:
			cyl(ct, Vector3(lx, 0.24, lz), 0.045, 0.032, 0.48, walnut, Vector3.ZERO, 12)
	# Beveled tabletop & lower magazine shelf
	add_cushion(ct, Vector3(0.0, 0.50, 0.0), Vector3(1.36, 0.09, 2.26), oak, Vector3.ZERO, 0.015)
	box(ct, Vector3(0.0, 0.22, 0.0), Vector3(1.06, 0.04, 1.88), walnut)
	# Wooden tea tray + 2 ceramic teacups + teapot + TV remote + magazine!
	box(ct, Vector3(0.0, 0.565, -0.35), Vector3(0.62, 0.03, 0.86), walnut)
	var cup_prof := [Vector2(0.01, 0.0), Vector2(0.065, 0.0), Vector2(0.082, 0.10), Vector2(0.075, 0.12), Vector2(0.062, 0.11), Vector2(0.01, 0.09)]
	for cz in [-0.52, -0.18]:
		var cmi := MeshInstance3D.new()
		cmi.mesh = lathed_mesh(cup_prof, 16)
		cmi.material_override = ceramic_mat(Color(0.96, 0.93, 0.88))
		cmi.position = Vector3(-0.12, 0.58, cz)
		ct.add_child(cmi)
		cyl(ct, Vector3(-0.12, 0.675, cz), 0.064, 0.062, 0.01, mat(Color(0.56, 0.34, 0.16), 0.22), Vector3.ZERO, 12)
		var loop := TorusMesh.new()
		loop.inner_radius = 0.028
		loop.outer_radius = 0.04
		var handle := MeshInstance3D.new()
		handle.mesh = loop
		handle.material_override = cmi.material_override
		handle.position = Vector3(-.20,.65,cz)
		handle.rotation.x = PI/2
		ct.add_child(handle)
		cyl(ct,Vector3(-.12,.582,cz),.116,.11,.008,brass_mat(),Vector3.ZERO,28)
	# Round teapot on tray
	sphere(ct, Vector3(0.14, 0.66, -0.35), Vector3(0.22, 0.17, 0.22), ceramic_mat(Color(0.28, 0.52, 0.48)), 16, 10)
	cyl(ct, Vector3(0.14, 0.76, -0.35), 0.04, 0.05, 0.04, ceramic_mat(Color(0.28, 0.52, 0.48)))
	var jade := ceramic_mat(Color("427576"))
	var spout := MeshInstance3D.new()
	spout.mesh = swept_tube([Vector3(.065,.67,-.35),Vector3(.014,.70,-.35),Vector3(-.014,.746,-.35)],.021,10)
	spout.material_override = jade
	ct.add_child(spout)
	var arch: Array[Vector3] = []
	for i in range(17):
		arch.append(Vector3(.14,.695+.162*sin(PI*i/16),-.35+.103*cos(PI*i/16)))
	var handle := MeshInstance3D.new()
	handle.mesh = swept_tube(arch,.011,8)
	handle.material_override = walnut
	ct.add_child(handle)
	sphere(ct,Vector3(.14,.792,-.35),Vector3(.036,.026,.036),brass_mat())
	# TV Remote with colorful buttons
	box(ct, Vector3(0.12, 0.565, 0.55), Vector3(0.12, 0.032, 0.34), mat(Color(0.16, 0.18, 0.22), 0.45), Vector3(0, 14, 0))
	box(ct, Vector3(0.11, 0.585, 0.46), Vector3(0.035, 0.012, 0.035), mat(Color(0.92, 0.28, 0.28), 0.35), Vector3(0, 14, 0))
	# Art book on lower shelf
	box(ct, Vector3(-0.14, 0.27, 0.35), Vector3(0.46, 0.05, 0.62), mat(Color(0.76, 0.48, 0.34), 0.72), Vector3(0, -10, 0))

	# 4. Warm Arched Brass Standing Floor Lamp beside Sofa (-8.45, 0.0, -1.05)
	var flamp := Node3D.new()
	flamp.position = Vector3(-8.45, 0.0, -1.05)
	flamp.rotation_degrees = Vector3(0.0, 42.0, 0.0)
	parent.add_child(flamp)
	var br := brass_mat()
	var base_p := [Vector2(0.01, 0.0), Vector2(0.32, 0.0), Vector2(0.30, 0.06), Vector2(0.14, 0.12), Vector2(0.04, 0.14)]
	var fbm := MeshInstance3D.new()
	fbm.mesh = lathed_mesh(base_p, 22)
	fbm.material_override = br
	flamp.add_child(fbm)
	var arch_pts: Array[Vector3] = [
		Vector3(0.0, 0.10, 0.0), Vector3(0.0, 1.25, 0.0),
		Vector3(0.0, 2.10, 0.18), Vector3(0.0, 2.38, 0.56), Vector3(0.0, 2.26, 0.84)
	]
	var ap := MeshInstance3D.new()
	ap.mesh = swept_tube(arch_pts, 0.028, 10)
	ap.material_override = br
	flamp.add_child(ap)
	var shade_mat := mat(Color("c38f58"), 0.62, 0.0, Color(1.0, 0.80, 0.42), 0.45, 1.0, true)
	for ring in [Vector3(1.887,.34,.34), Vector3(2.291,.145,.145)]:
		cyl(flamp,Vector3(0,ring.x,.84),ring.y,ring.z,.023,walnut,Vector3.ZERO,48)
	var shade_prof := [Vector2(0.14, 0.28), Vector2(0.34, -0.14), Vector2(0.32, -0.14), Vector2(0.12, 0.26)]
	var sh_mi := MeshInstance3D.new()
	sh_mi.mesh = lathed_mesh(shade_prof, 48)
	sh_mi.material_override = shade_mat
	sh_mi.position = Vector3(0.0, 2.02, 0.84)
	flamp.add_child(sh_mi)
	var lamp_light := OmniLight3D.new()
	lamp_light.light_color = Color(1.0, 0.78, 0.44)
	lamp_light.light_energy = 0.47
	lamp_light.omni_range = 8.0
	lamp_light.position = Vector3(0.0, 1.88, 0.84)
	flamp.add_child(lamp_light)
	refs["living_lamp_light"] = lamp_light
	refs["living_lamp_mat"] = shade_mat

	rug.position = Vector3(-6.75, 0.015, 0.85)
	sofa.position = Vector3(-4.55, 0.0, 0.88)
	sofa.rotation_degrees = Vector3(0.0, -90.0, 0.0) # Faces -X toward TV; leaves wide 1.14m corridor before Master Bedroom doorway!
	ct.position = Vector3(-6.65, 0.0, 0.88)
	flamp.position = Vector3(-7.75, 0.0, 2.55)
	flamp.rotation_degrees = Vector3(0.0, 145.0, 0.0)

	# Sleek Walnut Media Console + Large Living Room TV against full-height Left Wall (x = -9.32, z = 0.65)
	var tv_unit := Node3D.new()
	tv_unit.position = Vector3(-9.35, 0.0, 0.65)
	tv_unit.rotation_degrees = Vector3(0.0, 90.0, 0.0) # Front faces +X!
	parent.add_child(tv_unit)
	box(tv_unit, Vector3(0.0, 0.34, 0.0), Vector3(3.10, 0.50, 0.62), walnut)
	box(tv_unit, Vector3(0.0, 0.60, 0.0), Vector3(3.18, 0.05, 0.66), oak)
	for lx in [-1.35, 1.35]:
		for lz in [-0.22, 0.22]:
			cyl(tv_unit, Vector3(lx, 0.06, lz), 0.04, 0.028, 0.12, brass_mat(), Vector3.ZERO, 10)
	# Fluted cabinet doors & brass pulls
	for dx in [-0.98, 0.0, 0.98]:
		box(tv_unit, Vector3(dx, 0.34, 0.315), Vector3(0.90, 0.40, 0.03), oak)
		sphere(tv_unit, Vector3(dx, 0.36, 0.345), Vector3(0.06, 0.06, 0.06), brass_mat())
	# Sleek Bezel Big TV mounted slightly above console
	box(tv_unit, Vector3(0.0, 1.56, -0.06), Vector3(2.46, 1.42, 0.09), mat(Color(0.10, 0.11, 0.14), 0.34, 0.45))
	var tv_screen_mat := mat(Color("14191e"), 0.48, 0.05)
	tv_screen_mat.metallic_specular = .035
	# A BoxMesh uses one cell of a 3 by 2 atlas for the front face.
	# Give the display a dedicated quad so every pixel of the movie is visible.
	var panel := QuadMesh.new()
	panel.size = Vector2(2.32, 1.305)
	var screen := MeshInstance3D.new()
	screen.mesh = panel
	screen.material_override = tv_screen_mat
	screen.position = Vector3(0.0, 1.56, .005)
	tv_unit.add_child(screen)
	refs["tv_screen"] = screen
	var tv_light := OmniLight3D.new()
	tv_light.light_color = Color(0.55, 0.82, 1.0)
	tv_light.light_energy = 0.48
	tv_light.visible = false
	tv_light.omni_range = 5.5
	tv_light.position = Vector3(0.0, 1.56, 0.65)
	tv_unit.add_child(tv_light)
	refs["tv_screen_mat"] = tv_screen_mat
	refs["tv_light"] = tv_light

	# Warm Walnut & Brass Vinyl Record Turntable perched cleanly on the south wing of TV Console!
	var vt := Node3D.new()
	vt.position = Vector3(1.26, 0.635, 0.14)
	tv_unit.add_child(vt)
	box(vt, Vector3(0.0, 0.025, 0.0), Vector3(0.42, 0.05, 0.36), walnut)
	var vinyl_disc := Node3D.new()
	vinyl_disc.position = Vector3(-0.04, 0.056, 0.0)
	vt.add_child(vinyl_disc)
	cyl(vinyl_disc, Vector3.ZERO, 0.145, 0.145, 0.012, mat(Color(0.07, 0.07, 0.09), 0.18, 0.25), Vector3.ZERO, 24)
	cyl(vinyl_disc, Vector3(0, 0.008, 0), 0.046, 0.046, 0.008, mat(Color(0.96, 0.68, 0.34), 0.35), Vector3.ZERO, 16)
	cyl(vinyl_disc, Vector3(0, 0.014, 0), 0.009, 0.009, 0.014, brass_mat(), Vector3.ZERO, 10)
	var vinyl_arm := Node3D.new()
	vinyl_arm.position = Vector3(0.145, 0.07, -0.10)
	vt.add_child(vinyl_arm)
	cyl(vinyl_arm, Vector3.ZERO, 0.022, 0.024, 0.03, brass_mat(), Vector3.ZERO, 12)
	cyl(vinyl_arm, Vector3(0.0, 0.012, 0.095), 0.006, 0.006, 0.19, chrome_mat(), Vector3(90, 0, 0), 8)
	var vled_mat := mat(Color(0.98, 0.62, 0.24), 0.25, 0.0, Color(0.98, 0.58, 0.20), 1.2, 1.0, true)
	sphere(vt, Vector3(0.15, 0.055, 0.12), Vector3(0.024, 0.024, 0.024), vled_mat)
	refs["vinyl_disc"] = vinyl_disc
	refs["vinyl_arm"] = vinyl_arm
	refs["vinyl_led_mat"] = vled_mat

	# Lush Monstera potted plant beside TV console (-9.15, 0.0, 2.55)
	add_potted_plant(parent, Vector3(-9.15, 0.0, 2.55), 1.38, Color(0.88, 0.84, 0.76), Color("3b684a"), false)

	# 6. Journey Keepsake Display Shelf against North Living Wall (x = -7.35, z = -1.36, facing +Z!)
	var shelf := Node3D.new()
	shelf.position = Vector3(-7.35, 0.0, -1.38)
	parent.add_child(shelf)
	refs["shelf"] = shelf
	box(shelf, Vector3(0.0, 1.05, -0.22), Vector3(2.35, 2.10, 0.06), walnut) # Back panel
	for sx in [-1.14, 1.14]:
		box(shelf, Vector3(sx, 1.05, 0.0), Vector3(0.08, 2.10, 0.50), walnut)
	for sy in [0.10, 0.72, 1.34, 2.04]:
		box(shelf, Vector3(0.0, sy, 0.0), Vector3(2.36, 0.07, 0.52), oak)
	# Warm shelf accent strip light
	var shelf_l := OmniLight3D.new()
	shelf_l.light_color = Color(1.0, 0.86, 0.56)
	shelf_l.light_energy = 0.32
	shelf_l.omni_range = 3.8
	shelf_l.position = Vector3(0.0, 1.65, 0.45)
	shelf.add_child(shelf_l)

	# Real miniature Keepsake figurines from Levels 1-7 displayed lovingly on the shelves!
	# Top shelf (y = 1.38): Glowing Forest Mushroom Nightlight + Salty Milk-Green Tea + Deer Mushroom Hat!
	var mush_n := Node3D.new()
	mush_n.position = Vector3(-0.72, 1.38, 0.04)
	shelf.add_child(mush_n)
	cyl(mush_n, Vector3(0, 0.11, 0), 0.06, 0.08, 0.22, mat(Color(1.0, 0.94, 0.76), 0.4, 0.0, Color(1.0, 0.86, 0.52), 0.9))
	sphere(mush_n, Vector3(0, 0.24, 0), Vector3(0.32, 0.20, 0.32), mat(Color(0.62, 0.32, 0.86), 0.38, 0.0, Color(0.58, 0.28, 0.82), 0.65))

	var mk_tea := Keepsake3D.create_static_model("milk_tea", false)
	mk_tea.position = Vector3(0.0, 1.56, 0.04)
	mk_tea.scale = Vector3.ONE * 0.44
	shelf.add_child(mk_tea)

	var mk_hat := Keepsake3D.create_static_model("deer_mushroom_hat", false)
	mk_hat.position = Vector3(0.72, 1.56, 0.04)
	mk_hat.scale = Vector3.ONE * 0.50
	shelf.add_child(mk_hat)

	# Middle shelf (y = 0.76): Framed Perler Portrait + Basque Cake + Miniature Pelican!
	var mk_per := Keepsake3D.create_static_model("perler_charm", false, "girl")
	mk_per.position = Vector3(-0.70, 1.00, 0.04)
	mk_per.scale = Vector3.ONE * 0.38
	shelf.add_child(mk_per)

	var mk_cake := Keepsake3D.create_static_model("basque_crown", false)
	mk_cake.position = Vector3(0.02, 0.92, 0.04)
	mk_cake.scale = Vector3.ONE * 0.48
	shelf.add_child(mk_cake)

	var mk_pel := Keepsake3D.create_static_model("pelican_pin", false)
	mk_pel.position = Vector3(0.72, 0.96, 0.04)
	mk_pel.scale = Vector3.ONE * 0.52
	shelf.add_child(mk_pel)

	# Bottom shelf (y = 0.14): Lv.8 Dimensional Heart Keycap Charm + Golden Frame Memory!
	var mk_key := Keepsake3D.create_static_model("keycap_charm", false)
	mk_key.position = Vector3(-0.62, 0.36, 0.04)
	mk_key.scale = Vector3.ONE * 0.48
	shelf.add_child(mk_key)
	var mini_book := Node3D.new()
	mini_book.position = Vector3(0.28, 0.20, 0.04)
	shelf.add_child(mini_book)
	box(mini_book, Vector3(0, 0.03, 0), Vector3(0.42, 0.06, 0.30), mat(Color(0.86, 0.38, 0.42), 0.6))
	box(mini_book, Vector3(0, 0.09, -0.02), Vector3(0.38, 0.05, 0.26), mat(Color(0.32, 0.56, 0.72), 0.6))
	sphere(shelf, Vector3(0.82, 0.26, 0.04), Vector3(0.18, 0.18, 0.18), ceramic_mat(Color(0.98, 0.86, 0.42)))

	# Wall art above Sofa / North wall
	add_wall_painting(parent, Vector3(-9.84, 2.08, -1.31), Vector2(0.62, 0.80), 90.0, preload("res://assets/home/fern.svg"))
	refs["dog_print"] = add_wall_painting(parent, Vector3(-1.99, 1.56, -1.65), Vector2(1.47, 1.01), 0.0, preload("res://assets/home/forest_walk.svg"))
	refs["fig_tree"] = add_potted_plant(parent, Vector3(-2.46, 0, -.99),1.24,Color("b96746"),Color("487657"))
	# Thin walnut slats and a woven grille behind the television.
	var oak_strip := wood_mat(Color("87553b"))
	for i in range(26):
		box(tv_unit,Vector3((i-12.5)*.119,1.57,-.475),Vector3(2.97,.09,.057),oak_strip,Vector3(0,0,90))
	for x in [-.99,.99]:
		for i in range(11):
			box(tv_unit,Vector3(x+(i-5)*.076,.34,.336),Vector3(.046,.31,.012),walnut)
	box(tv_unit,Vector3(0,.788,-.057),Vector3(.52,.15,.066),mat(Color("222425")))
	box(tv_unit,Vector3(0,.663,-.06),Vector3(.90,.068,.33),mat(Color("282827")))


	return refs


# ==============================================================================
# 2. MASTER BEDROOM (x ∈ [-10.0 .. -2.6], z ∈ [-7.5 .. -1.8])
# ==============================================================================
static func build_master_bedroom(parent: Node3D) -> Dictionary:
	var refs := {}
	var walnut := wood_mat(Color(0.46, 0.29, 0.18), 1.6)
	var cream_fab := fabric_mat(Color(0.86, 0.82, 0.74))
	var sage_fab := fabric_mat(Color(0.46, 0.62, 0.54))
	var caramel_fab := surface(Color("c87b4c"), Finish.PLAID)

	# Soft bedside rug under King Bed
	box(parent, Vector3(-6.4, 0.014, -5.05), Vector3(4.6, 0.022, 3.6), fabric_mat(Color(0.78, 0.74, 0.66)))

	# 1. Upholstered King Double Bed against Back Wall (x = -6.4, z = -5.75)
	var bed := Node3D.new()
	bed.position = Vector3(-6.4, 0.0, -5.75)
	parent.add_child(bed)
	# Frame & wooden legs
	box(bed, Vector3(0.0, 0.24, 0.0), Vector3(2.96, 0.30, 2.74), walnut)
	for lx in [-1.36, 1.36]:
		for lz in [-1.24, 1.24]:
			cyl(bed, Vector3(lx, 0.06, lz), 0.05, 0.04, 0.12, walnut, Vector3.ZERO, 10)
	# Tufted plush fabric headboard with walnut trim border!
	box(bed, Vector3(0.0, 0.92, -1.36), Vector3(3.10, 1.38, 0.14), walnut)
	add_cushion(bed, Vector3(0.0, 0.96, -1.26), Vector3(2.90, 1.18, 0.18), fabric_mat(Color(0.84, 0.78, 0.70)), Vector3.ZERO, 0.04)
	# Thick mattress + sculpted plump sage-cream duvet + folded caramel foot throw blanket!
	add_cushion(bed, Vector3(0.0, 0.48, 0.02), Vector3(2.82, 0.30, 2.58), cream_fab, Vector3.ZERO, 0.04)
	add_cushion(bed, Vector3(0.0, 0.62, 0.30), Vector3(2.86, 0.28, 2.02), sage_fab, Vector3.ZERO, 0.06)
	add_cushion(bed, Vector3(0.0, 0.70, 0.98), Vector3(2.88, 0.16, 0.68), caramel_fab, Vector3.ZERO, 0.04)
	# Twin plump bed pillows + center decorative cushion
	add_cushion(bed, Vector3(-0.68, 0.74, -0.92), Vector3(1.06, 0.24, 0.60), cream_fab, Vector3(16.0, 0.0, 0.0), 0.06)
	add_cushion(bed, Vector3(0.68, 0.74, -0.92), Vector3(1.06, 0.24, 0.60), cream_fab, Vector3(16.0, 0.0, 0.0), 0.06)
	add_cushion(bed, Vector3(0.0, 0.76, -0.84), Vector3(0.46, 0.28, 0.16), fabric_mat(Color(0.92, 0.62, 0.68)), Vector3(14.0, 0.0, 0.0), 0.05)

	# 2. Dual Bedside Nightstands with Drawers, Warm Lamps, Twin-Bell Alarm Clock & Bedtime Book!
	var lamp_lights: Array[OmniLight3D] = []
	var lamp_mats: Array[StandardMaterial3D] = []
	for side in [-1.0, 1.0]:
		var ns := Node3D.new()
		ns.position = Vector3(-6.4 + side * 2.15, 0.0, -6.72)
		parent.add_child(ns)
		box(ns, Vector3(0.0, 0.36, 0.0), Vector3(0.86, 0.60, 0.68), walnut)
		for dy in [0.22, 0.48]:
			box(ns, Vector3(0.0, dy, 0.345), Vector3(0.74, 0.20, 0.03), wood_mat(Color(0.60, 0.41, 0.24), 2.0))
			sphere(ns, Vector3(0.0, dy, 0.375), Vector3(0.055, 0.055, 0.055), brass_mat())
		# Ceramic bedside lamp
		var lbase := [Vector2(0.01, 0.0), Vector2(0.11, 0.0), Vector2(0.14, 0.14), Vector2(0.08, 0.26), Vector2(0.04, 0.30)]
		var lmi := MeshInstance3D.new()
		lmi.mesh = lathed_mesh(lbase, 18)
		lmi.material_override = ceramic_mat(Color(0.92, 0.86, 0.76))
		lmi.position = Vector3(-side * 0.14, 0.66, -0.06)
		ns.add_child(lmi)
		var lm := mat(Color("c79159"), 0.58, 0.0, Color(1.0, 0.80, 0.44), 0.45, 1.0, true)
		cyl(ns, Vector3(-side * 0.14, 1.06, -0.06), 0.15, 0.22, 0.28, lm, Vector3.ZERO, 18)
		var ll := OmniLight3D.new()
		ll.light_color = Color(1.0, 0.78, 0.44)
		ll.light_energy = 0.33
		ll.omni_range = 5.8
		ll.position = Vector3(-side * 0.14, 1.25, 0.20)
		ns.add_child(ll)
		lamp_lights.append(ll)
		lamp_mats.append(lm)

		if side < 0.0:
			# Cute retro twin-bell brass alarm clock!
			cyl(ns, Vector3(0.20, 0.76, 0.10), 0.095, 0.095, 0.07, mat(Color(0.86, 0.34, 0.32), 0.35), Vector3(90, 0, 0), 16)
			cyl(ns, Vector3(0.20, 0.76, 0.138), 0.075, 0.075, 0.01, mat(Color(0.98, 0.96, 0.90), 0.4), Vector3(90, 0, 0), 14)
			sphere(ns, Vector3(0.13, 0.86, 0.10), Vector3(0.065, 0.055, 0.055), brass_mat())
			sphere(ns, Vector3(0.27, 0.86, 0.10), Vector3(0.065, 0.055, 0.055), brass_mat())
		else:
			# Open bedtime novel + reading bookmark
			box(ns, Vector3(-0.20, 0.68, 0.12), Vector3(0.22, 0.035, 0.30), mat(Color(0.32, 0.48, 0.66), 0.75), Vector3(0, -14, 0))
			box(ns, Vector3(-0.18, 0.70, 0.12), Vector3(0.19, 0.025, 0.26), mat(Color(0.97, 0.95, 0.88), 0.82), Vector3(0, -14, 0))

	refs["bedroom_lamp_lights"] = lamp_lights
	refs["bedroom_lamp_mats"] = lamp_mats

	# 3. Double-Door Paneled Wardrobe against Left Wall (x = -9.35, z = -4.25)
	var wr := Node3D.new()
	wr.position = Vector3(-9.35, 0.0, -4.25)
	wr.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	parent.add_child(wr)
	box(wr, Vector3(0.0, 1.38, 0.0), Vector3(2.20, 2.76, 0.78), walnut)
	box(wr, Vector3(0.0, 2.78, 0.02), Vector3(2.30, 0.08, 0.86), walnut) # Crown molding!
	for side in [-1.0, 1.0]:
		box(wr, Vector3(side * 0.52, 1.38, 0.40), Vector3(0.96, 2.48, 0.04), wood_mat(Color(0.62, 0.44, 0.28), 2.0))
		cyl(wr, Vector3(side * 0.11, 1.36, 0.44), 0.018, 0.018, 0.28, brass_mat())

	# 4. Vanity Dressing Table + Round Illuminated Mirror + Perfume Bottles + Stool (x = -3.22, z = -4.55, facing -X!)
	var van := Node3D.new()
	van.position = Vector3(-3.22, 0.0, -4.55)
	van.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	parent.add_child(van)
	box(van, Vector3(0.0, 0.74, 0.0), Vector3(1.56, 0.14, 0.64), wood_mat(Color(0.76, 0.58, 0.40), 2.0))
	for lx in [-0.68, 0.68]:
		for lz in [-0.24, 0.24]:
			cyl(van, Vector3(lx, 0.36, lz), 0.032, 0.022, 0.72, brass_mat(), Vector3.ZERO, 10)
	# Round brass-rimmed vanity mirror with soft glowing halo
	cyl(van, Vector3(0.0, 1.48, -0.24), 0.48, 0.48, 0.045, brass_mat(), Vector3(90, 0, 0), 24)
	cyl(van, Vector3(0.0, 1.48, -0.21), 0.43, 0.43, 0.02, mat(Color(0.84, 0.92, 0.96), 0.06, 0.85, Color(0.98, 0.92, 0.80), 0.35), Vector3(90, 0, 0), 24)
	# Cute perfume & skincare glass bottles on tabletop
	cyl(van, Vector3(-0.46, 0.88, 0.04), 0.055, 0.065, 0.15, mat(Color(0.98, 0.74, 0.82), 0.15, 0.1, Color.BLACK, 0.0, 0.72))
	cyl(van, Vector3(-0.46, 0.98, 0.04), 0.028, 0.028, 0.05, brass_mat())
	cyl(van, Vector3(-0.30, 0.86, -0.02), 0.04, 0.04, 0.11, ceramic_mat(Color(0.98, 0.96, 0.92)))
	cyl(van, Vector3(0.44, 0.87, 0.02), 0.048, 0.048, 0.14, mat(Color(0.56, 0.82, 0.76), 0.22))
	# Plush round vanity stool
	cyl(van, Vector3(0.0, 0.24, 0.56), 0.24, 0.26, 0.42, brass_mat(), Vector3.ZERO, 16)
	add_cushion(van, Vector3(0.0, 0.46, 0.56), Vector3(0.54, 0.16, 0.54), fabric_mat(Color(0.95, 0.82, 0.84)), Vector3.ZERO, 0.04)

	# Painting above headboard
	add_wall_painting(parent, Vector3(-6.4, 2.26, -7.36), Vector2(1.45, 0.92), 0.0, preload("res://assets/home/forest_walk.svg"))
	return refs


# ==============================================================================
# 3. SECOND BEDROOM / STUDY (x ∈ [+2.6 .. +10.0], z ∈ [-7.5 .. -1.8])
# ==============================================================================
static func build_second_bedroom(parent: Node3D) -> Dictionary:
	var refs := {}
	var oak := wood_mat(Color(0.66, 0.48, 0.30), 1.8)
	var walnut := wood_mat(Color(0.42, 0.27, 0.16), 1.7)

	# 1. Cozy Single Wooden Bed (x = +8.15, z = -5.85)
	var sbed := Node3D.new()
	sbed.position = Vector3(8.15, 0.0, -5.85)
	parent.add_child(sbed)
	box(sbed, Vector3(0.0, 0.24, 0.0), Vector3(1.88, 0.28, 2.66), oak)
	box(sbed, Vector3(0.0, 0.84, -1.32), Vector3(1.94, 1.24, 0.12), oak)
	add_cushion(sbed, Vector3(0.0, 0.46, 0.02), Vector3(1.76, 0.26, 2.52), fabric_mat(Color(0.96, 0.94, 0.89)), Vector3.ZERO, 0.04)
	add_cushion(sbed, Vector3(0.0, 0.59, 0.28), Vector3(1.80, 0.24, 1.94), surface(Color("547e91"), Finish.PLAID), Vector3.ZERO, 0.06)
	add_cushion(sbed, Vector3(0.0, 0.70, -0.92), Vector3(1.06, 0.22, 0.56), fabric_mat(Color(0.98, 0.96, 0.92)), Vector3(14.0, 0.0, 0.0), 0.06)

	# 2. Study Desk with Mini Monitor, Mini Mechanical Keyboard (Level 8 Callback!), Desk Lamp & Mini Plant! (x = +4.85, z = -6.72)
	var desk := Node3D.new()
	desk.position = Vector3(4.85, 0.0, -6.72)
	parent.add_child(desk)
	box(desk, Vector3(0.0, 0.76, 0.0), Vector3(2.36, 0.08, 0.96), oak)
	for lx in [-1.06, 1.06]:
		for lz in [-0.38, 0.38]:
			cyl(desk, Vector3(lx, 0.38, lz), 0.036, 0.028, 0.76, walnut, Vector3.ZERO, 10)
	# Mini 16:9 Monitor showing cute retro meadow!
	box(desk, Vector3(0.0, 0.83, -0.24), Vector3(0.42, 0.03, 0.22), chrome_mat())
	box(desk, Vector3(0.0, 0.96, -0.28), Vector3(0.08, 0.24, 0.05), chrome_mat())
	box(desk, Vector3(0.0, 1.24, -0.22), Vector3(1.04, 0.62, 0.05), mat(Color(0.14, 0.15, 0.19), 0.38, 0.35))
	var study_screen_mat := mat(Color(0.38, 0.76, 0.96), 0.2, 0.0, Color(0.36, 0.74, 0.94), 0.85, 1.0, true)
	box(desk, Vector3(0.0, 1.24, -0.19), Vector3(0.96, 0.54, 0.015), study_screen_mat)
	refs["study_screen_mat"] = study_screen_mat
	# Miniature custom RGB Mechanical Keyboard (Level 8 easter egg!)
	box(desk, Vector3(-0.08, 0.82, 0.14), Vector3(0.68, 0.045, 0.26), mat(Color(0.18, 0.20, 0.25), 0.42, 0.35))
	box(desk, Vector3(-0.08, 0.848, 0.14), Vector3(0.62, 0.025, 0.20), mat(Color(0.88, 0.85, 0.78), 0.55))
	box(desk, Vector3(-0.08, 0.854, 0.21), Vector3(0.34, 0.025, 0.05), mat(Color(0.96, 0.74, 0.22), 0.45, 0.0, Color(0.96, 0.74, 0.22), 0.35))
	# Mini Mouse
	sphere(desk, Vector3(0.44, 0.82, 0.16), Vector3(0.11, 0.06, 0.18), mat(Color(0.22, 0.24, 0.30), 0.35))
	# Mini emerald banker desk lamp on left!
	cyl(desk, Vector3(-0.84, 0.82, -0.16), 0.11, 0.12, 0.04, brass_mat())
	cyl(desk, Vector3(-0.84, 1.04, -0.16), 0.018, 0.022, 0.44, brass_mat(), Vector3(0, 0, -12))
	sphere(desk, Vector3(-0.74, 1.24, -0.14), Vector3(0.28, 0.14, 0.20), mat(Color(0.14, 0.60, 0.38), 0.2, 0.0, Color(0.24, 0.76, 0.44), 0.55))
	var study_l := OmniLight3D.new()
	study_l.light_color = Color(1.0, 0.86, 0.58)
	study_l.light_energy = 0.38
	study_l.omni_range = 5.5
	study_l.position = Vector3(-0.74, 1.15, -0.05)
	desk.add_child(study_l)
	# Mini succulent on desk right
	add_potted_plant(desk, Vector3(0.88, 0.80, -0.16), 0.42, Color(0.86, 0.54, 0.38), Color(0.26, 0.64, 0.40), false)
	# Cozy study chair tucked in front of desk
	cyl(desk, Vector3(0.0, 0.26, 0.76), 0.04, 0.26, 0.48, chrome_mat(), Vector3.ZERO, 12)
	add_cushion(desk, Vector3(0.0, 0.50, 0.76), Vector3(0.62, 0.12, 0.58), fabric_mat(Color(0.36, 0.52, 0.58)), Vector3.ZERO, 0.03)
	add_cushion(desk, Vector3(0.0, 0.84, 1.00), Vector3(0.58, 0.58, 0.12), fabric_mat(Color(0.36, 0.52, 0.58)), Vector3(8.0, 0.0, 0.0), 0.03)

	# 3. Bookcase Packed with Colorful Hardcover Books (x = +9.45, z = -3.35, facing -X!)
	var bc := Node3D.new()
	bc.position = Vector3(9.45, 0.0, -3.35)
	bc.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	parent.add_child(bc)
	box(bc, Vector3(0.0, 1.05, -0.22), Vector3(1.65, 2.10, 0.05), walnut)
	for sx in [-0.79, 0.79]:
		box(bc, Vector3(sx, 1.05, 0.0), Vector3(0.07, 2.10, 0.48), walnut)
	var bcols := [Color(0.82, 0.34, 0.32), Color(0.28, 0.54, 0.66), Color(0.88, 0.68, 0.26), Color(0.34, 0.62, 0.42), Color(0.64, 0.42, 0.72), Color(0.92, 0.56, 0.42)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4208
	for sh_i in range(4):
		var sy := 0.14 + float(sh_i) * 0.52
		box(bc, Vector3(0.0, sy, 0.0), Vector3(1.62, 0.055, 0.48), oak)
		var cx := -0.64
		while cx < 0.58:
			var bw := rng.randf_range(0.065, 0.11)
			var bh := rng.randf_range(0.30, 0.41)
			var c: Color = bcols[rng.randi() % bcols.size()]
			box(bc, Vector3(cx + bw * 0.5, sy + 0.03 + bh * 0.5, 0.03), Vector3(bw - 0.008, bh, 0.30), mat(c, 0.70))
			cx += bw

	# 4. Cozy Slouchy Beanbag Chair in southwest corner (x = +6.65, z = -3.15)
	add_cushion(parent, Vector3(6.65, 0.36, -3.15), Vector3(1.22, 0.74, 1.18), fabric_mat(Color(0.92, 0.72, 0.42)), Vector3(0, 22, 0), 0.18)
	return refs


# ==============================================================================
# 4. BATHROOM 1 — SITTING TOILET BATHROOM (x ∈ [-2.6 .. +2.6], z ∈ [-7.5 .. -1.8])
# ==============================================================================
static func build_bath1_sitting_toilet(parent: Node3D) -> Dictionary:
	var refs := {}
	var cer := ceramic_mat()
	var ch := chrome_mat()
	var wood_v := wood_mat(Color(0.72, 0.54, 0.36), 1.9)

	# 1. SCULPTED CERAMIC SITTING TOILET (x = -1.62, z = -6.52, facing +Z!)
	var toilet := Node3D.new()
	toilet.position = Vector3(-1.62, 0.0, -6.52)
	parent.add_child(toilet)
	# Smooth lathed sculpted pedestal & bowl
	var bowl_prof := [
		Vector2(0.01, 0.0), Vector2(0.24, 0.0), Vector2(0.22, 0.08),
		Vector2(0.18, 0.22), Vector2(0.24, 0.34), Vector2(0.30, 0.48),
		Vector2(0.30, 0.54), Vector2(0.23, 0.54), Vector2(0.20, 0.38), Vector2(0.01, 0.32)
	]
	var bowl_mi := MeshInstance3D.new()
	bowl_mi.mesh = lathed_mesh(bowl_prof, 26)
	bowl_mi.scale = Vector3(0.92, 1.0, 1.16)
	bowl_mi.position = Vector3(0.0, 0.0, 0.14)
	bowl_mi.material_override = cer
	toilet.add_child(bowl_mi)
	# Clear sparkling water pool inside bowl!
	cyl(toilet, Vector3(0.0, 0.35, 0.14), 0.17, 0.12, 0.02, mat(Color(0.62, 0.88, 0.98), 0.08, 0.05, Color.BLACK, 0.0, 0.72), Vector3.ZERO, 18)
	# Rounded ergonomic toroidal toilet seat ring!
	var seat_mi := MeshInstance3D.new()
	var stm := TorusMesh.new()
	stm.inner_radius = 0.21
	stm.outer_radius = 0.295
	stm.rings = 26
	stm.ring_segments = 12
	seat_mi.mesh = stm
	seat_mi.scale = Vector3(0.92, 0.55, 1.16)
	seat_mi.position = Vector3(0.0, 0.56, 0.14)
	seat_mi.material_override = cer
	toilet.add_child(seat_mi)
	# Hinged flip-up ceramic lid (tilted back resting against tank, animatable on flush!)
	var lid_pivot := Node3D.new()
	lid_pivot.position = Vector3(0.0, 0.58, -0.18)
	lid_pivot.rotation_degrees = Vector3(-84.0, 0.0, 0.0)
	toilet.add_child(lid_pivot)
	add_cushion(lid_pivot, Vector3(0.0, 0.02, 0.32), Vector3(0.54, 0.055, 0.64), cer, Vector3.ZERO, 0.015)
	refs["sit_toilet_lid"] = lid_pivot
	# Rear sculpted ceramic cistern tank + beveled top lid + DUAL CHROME FLUSH BUTTONS!
	add_cushion(toilet, Vector3(0.0, 0.72, -0.34), Vector3(0.66, 0.72, 0.32), cer, Vector3.ZERO, 0.025)
	add_cushion(toilet, Vector3(0.0, 1.09, -0.34), Vector3(0.70, 0.07, 0.36), cer, Vector3.ZERO, 0.012)
	cyl(toilet, Vector3(-0.04, 1.135, -0.34), 0.042, 0.042, 0.028, ch, Vector3.ZERO, 14)
	cyl(toilet, Vector3(0.045, 1.135, -0.34), 0.032, 0.032, 0.028, ch, Vector3.ZERO, 14)
	# Chrome wall toilet paper holder beside sitting toilet!
	cyl(toilet, Vector3(-0.62, 0.76, -0.05), 0.015, 0.015, 0.20, ch, Vector3(0, 0, 90), 10)
	cyl(toilet, Vector3(-0.56, 0.76, -0.05), 0.085, 0.085, 0.15, mat(Color(0.98, 0.97, 0.95), 0.85), Vector3(0, 0, 90), 16)

	# 2. Floating Vanity Basin, Gooseneck Chrome Faucet, Soap Pump & Halo LED Mirror Cabinet (x = +0.18, z = -6.88)
	var sink := Node3D.new()
	sink.position = Vector3(0.18, 0.0, -6.88)
	parent.add_child(sink)
	box(sink, Vector3(0.0, 0.78, 0.0), Vector3(1.38, 0.52, 0.76), wood_v)
	box(sink, Vector3(0.0, 1.06, 0.0), Vector3(1.44, 0.06, 0.80), ceramic_mat(Color(0.96, 0.96, 0.94)))
	# Lathed sculpted countertop ceramic vessel basin
	var basin_p := [Vector2(0.01, 0.0), Vector2(0.24, 0.0), Vector2(0.32, 0.16), Vector2(0.32, 0.20), Vector2(0.28, 0.20), Vector2(0.22, 0.06), Vector2(0.01, 0.06)]
	var bmi := MeshInstance3D.new()
	bmi.mesh = lathed_mesh(basin_p, 24)
	bmi.scale = Vector3(1.22, 1.0, 0.94)
	bmi.position = Vector3(0.0, 1.08, 0.04)
	bmi.material_override = cer
	sink.add_child(bmi)
	add_faucet(sink, Vector3(0.0, 1.09, -0.26), 0.34, 0.22, 0.0)
	# Pump hand soap dispenser & toothbrush tumbler
	cyl(sink, Vector3(0.46, 1.18, -0.08), 0.052, 0.058, 0.18, mat(Color(0.42, 0.74, 0.68), 0.25))
	cyl(sink, Vector3(0.46, 1.29, -0.08), 0.014, 0.014, 0.06, ch)
	cyl(sink, Vector3(-0.46, 1.16, -0.04), 0.048, 0.042, 0.14, ceramic_mat(Color(0.95, 0.86, 0.78)))
	# Backlit Glowing Halo Round Mirror Cabinet (spaced cleanly below clerestory window!)
	cyl(sink, Vector3(0.0, 1.80, -0.48), 0.48, 0.48, 0.04, mat(Color(1.0, 0.94, 0.78), 0.2, 0.0, Color(1.0, 0.90, 0.68), 1.55), Vector3(90, 0, 0), 28)
	cyl(sink, Vector3(0.0, 1.80, -0.45), 0.43, 0.43, 0.03, mat(Color(0.84, 0.92, 0.97), 0.05, 0.88), Vector3(90, 0, 0), 28)
	var b1_light := OmniLight3D.new()
	b1_light.light_color = Color(1.0, 0.90, 0.74)
	b1_light.light_energy = 0.24
	b1_light.omni_range = 5.5
	b1_light.position = Vector3(0.0, 2.05, 0.10)
	sink.add_child(b1_light)
	# Chrome towel bar + draped sky-blue towel on left side of vanity
	cyl(sink, Vector3(-0.74, 0.92, 0.0), 0.015, 0.015, 0.44, ch, Vector3(90, 0, 0))
	add_cushion(sink, Vector3(-0.75, 0.74, 0.0), Vector3(0.06, 0.42, 0.36), fabric_mat(Color(0.58, 0.78, 0.88)), Vector3.ZERO, 0.02)

	# 3. Transparent Glass Walk-in Shower Stall with Rainfall Showerhead (x = +1.72, z = -6.15)
	var sh := Node3D.new()
	sh.position = Vector3(1.72, 0.0, -6.15)
	parent.add_child(sh)
	box(sh, Vector3(0.0, 0.05, 0.0), Vector3(1.62, 0.10, 2.38), ceramic_mat(Color(0.92, 0.94, 0.96)))
	# Translucent glass shower partition panel with slim chrome frame!
	box(sh, Vector3(-0.80, 1.32, 0.0), Vector3(0.04, 2.52, 2.34), glass_mat(Color(0.80, 0.94, 0.98), 0.24))
	box(sh, Vector3(-0.80, 2.58, 0.0), Vector3(0.06, 0.05, 2.40), ch)
	box(sh, Vector3(-0.80, 1.32, 1.17), Vector3(0.06, 2.54, 0.05), ch)
	# Chrome rainfall shower column & big overhead rain disc
	var sh_pts: Array[Vector3] = [Vector3(0.68, 0.95, 0.0), Vector3(0.68, 2.38, 0.0), Vector3(0.32, 2.46, 0.0), Vector3(0.18, 2.36, 0.0)]
	var sp_mi := MeshInstance3D.new()
	sp_mi.mesh = swept_tube(sh_pts, 0.024, 10)
	sp_mi.material_override = ch
	sh.add_child(sp_mi)
	cyl(sh, Vector3(0.18, 2.34, 0.0), 0.20, 0.22, 0.035, ch, Vector3.ZERO, 18)
	# Animated translucent Rainfall Shower Spray Curtain (toggled by interacting with Bath 1 shower!)
	var shower_spray := Node3D.new()
	shower_spray.position = Vector3(0.18, 2.30, 0.0)
	shower_spray.visible = false
	sh.add_child(shower_spray)
	var drop_m := mat(Color(0.26, 0.76, 0.98), 0.08, 0.0, Color(0.24, 0.72, 0.96), 0.55, 0.74)
	for ri in range(14):
		var ra := float(ri) / 14.0 * TAU
		var rr := 0.05 + float(ri % 3) * 0.056
		var ry := -0.35 - float(ri % 4) * 0.38
		cyl(shower_spray, Vector3(cos(ra) * rr, ry, sin(ra) * rr), 0.014, 0.017, 0.42, drop_m, Vector3.ZERO, 6)
	cyl(shower_spray, Vector3(0.0, -2.16, 0.0), 0.40, 0.48, 0.025, mat(Color(0.32, 0.80, 1.0), 0.06, 0.0, Color(0.30, 0.76, 0.98), 0.45, 0.54), Vector3.ZERO, 18)
	refs["shower_spray"] = shower_spray
	# Soft non-slip bath mat outside shower!
	add_cushion(parent, Vector3(-0.35, 0.02, -4.75), Vector3(1.25, 0.035, 0.78), fabric_mat(Color(0.76, 0.86, 0.88)), Vector3.ZERO, 0.01)
	return refs


# ==============================================================================
# 5. BATHROOM 2 — SQUAT TOILET BATHROOM (x ∈ [+5.4 .. +10.0], z ∈ [-1.8 .. +3.2])
# ==============================================================================
static func build_bath2_squat_toilet(parent: Node3D) -> Dictionary:
	var refs := {}
	var cer := ceramic_mat(Color(0.98, 0.99, 1.0))
	var cer_rim := ceramic_mat(Color(0.92, 0.94, 0.96))
	var ch := chrome_mat()

	# 1. SCULPTED CERAMIC SQUAT TOILET (蹲便器) seated flush against East wall! (x = +9.10, z = -0.35, facing -X!)
	var sq := Node3D.new()
	sq.position = Vector3(9.10, 0.0, -0.35)
	sq.rotation_degrees = Vector3(0.0, -90.0, 0.0) # User faces -X (back cistern flush on +X East wall!)
	parent.add_child(sq)

	# Clean ceramic-tiled raised plinth step (1.42m x 1.56m x 0.16m high)
	box(sq, Vector3(0.0, 0.08, 0.0), Vector3(1.42, 0.16, 1.58), mat(Color(0.76, 0.80, 0.84), 0.32))
	box(sq, Vector3(0.0, 0.165, 0.78), Vector3(1.44, 0.03, 0.06), ch) # Brushed metal step edge trim!

	# Recessed Glossy White Ceramic Squat Pan Deck + Sunken Concave Elongated Trough!
	box(sq, Vector3(-0.38, 0.180, 0.0), Vector3(0.28, 0.045, 1.12), cer) # Left deck
	box(sq, Vector3(0.38, 0.180, 0.0), Vector3(0.28, 0.045, 1.12), cer)  # Right deck
	box(sq, Vector3(0.0, 0.180, -0.46), Vector3(0.52, 0.045, 0.20), cer) # Rear edge
	box(sq, Vector3(0.0, 0.180, 0.46), Vector3(0.52, 0.045, 0.20), cer)  # Front edge
	# Deep recessed porcelain trough with subtle shadow gradient + dark water-trap drain hole!
	box(sq, Vector3(0.0, 0.162, 0.0), Vector3(0.46, 0.012, 0.76), mat(Color(0.84, 0.88, 0.92), 0.18))
	box(sq, Vector3(-0.23, 0.184, 0.0), Vector3(0.045, 0.06, 0.76), cer, Vector3(0, 0, -18))
	box(sq, Vector3(0.23, 0.184, 0.0), Vector3(0.045, 0.06, 0.76), cer, Vector3(0, 0, 18))
	cyl(sq, Vector3(0.0, 0.172, -0.22), 0.13, 0.10, 0.016, mat(Color(0.22, 0.38, 0.48), 0.12), Vector3.ZERO, 20)
	# Front raised rounded ceramic splash hood ("前挡水弧罩")
	var hood_mi := sphere(sq, Vector3(0.0, 0.215, 0.44), Vector3(0.52, 0.22, 0.28), cer, 18, 10)
	hood_mi.scale = Vector3(0.52, 0.22, 0.28)

	# CRISP 3D RAISED ANTI-SLIP FOOTREST PADS with 6 tactile molded ribs on EACH side!
	for side in [-1.0, 1.0]:
		add_cushion(sq, Vector3(side * 0.38, 0.204, 0.04), Vector3(0.24, 0.035, 0.62), cer_rim, Vector3.ZERO, 0.008)
		for ri in range(6):
			var rz := lerpf(-0.20, 0.28, float(ri) / 5.0)
			box(sq, Vector3(side * 0.38, 0.226, rz), Vector3(0.18, 0.018, 0.032), cer)

	# Wall-mounted high flush cistern flush against East outer wall + vertical chrome pipe + foot pedal!
	add_cushion(sq, Vector3(0.0, 1.56, -0.64), Vector3(0.62, 0.54, 0.28), cer, Vector3.ZERO, 0.025)
	cyl(sq, Vector3(0.0, 0.78, -0.68), 0.034, 0.034, 1.18, ch, Vector3.ZERO, 14)
	cyl(sq, Vector3(0.0, 0.22, -0.60), 0.036, 0.036, 0.22, ch, Vector3(90, 0, 0), 12)
	cyl(sq, Vector3(0.46, 0.22, -0.62), 0.032, 0.038, 0.12, ch)
	box(sq, Vector3(0.46, 0.27, -0.54), Vector3(0.09, 0.024, 0.16), ch, Vector3(12, 0, 0))
	# Toilet paper holder mounted cleanly on the North dividing wall (z = -1.66 in world)!
	cyl(parent, Vector3(8.55, 0.86, -1.62), 0.015, 0.015, 0.18, ch, Vector3(90, 0, 0))
	cyl(parent, Vector3(8.55, 0.86, -1.56), 0.085, 0.085, 0.15, mat(Color(0.98, 0.97, 0.95), 0.85), Vector3(0, 0, 90), 16)

	# 2. Compact Pedestal Hand Sink, Curved Faucet & Hanging Rectangular Mirror (x = +8.85, z = +2.10, facing -X!)
	var hs := Node3D.new()
	hs.position = Vector3(8.85, 0.0, 2.10)
	hs.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	parent.add_child(hs)
	var ped_p := [Vector2(0.01, 0.0), Vector2(0.18, 0.0), Vector2(0.14, 0.74), Vector2(0.32, 0.88), Vector2(0.34, 0.98), Vector2(0.28, 0.98), Vector2(0.20, 0.84), Vector2(0.01, 0.82)]
	var pmi := MeshInstance3D.new()
	pmi.mesh = lathed_mesh(ped_p, 24)
	pmi.scale = Vector3(1.25, 1.0, 0.95)
	pmi.material_override = cer
	hs.add_child(pmi)
	add_faucet(hs, Vector3(0.0, 0.97, -0.26), 0.28, 0.18, 0.0)
	# Framed hanging mirror + warm vanity wall sconce
	box(hs, Vector3(0.0, 1.78, -0.34), Vector3(0.84, 1.04, 0.05), wood_mat(Color(0.58, 0.42, 0.28), 2.0))
	box(hs, Vector3(0.0, 1.78, -0.31), Vector3(0.74, 0.94, 0.02), mat(Color(0.85, 0.93, 0.97), 0.05, 0.88))
	var b2_light := OmniLight3D.new()
	b2_light.light_color = Color(0.98, 0.92, 0.80)
	b2_light.light_energy = 0.26
	b2_light.omni_range = 5.0
	b2_light.position = Vector3(0.0, 2.15, 0.15)
	hs.add_child(b2_light)

	# 3. Cute Miniature Mop Bucket + Wooden Mop + Small Green Fern! (x = +6.35, z = +2.35)
	var bkt := Node3D.new()
	bkt.position = Vector3(6.35, 0.0, 2.35)
	parent.add_child(bkt)
	var bkt_p := [Vector2(0.01, 0.0), Vector2(0.20, 0.0), Vector2(0.26, 0.34), Vector2(0.27, 0.36), Vector2(0.23, 0.36), Vector2(0.18, 0.05), Vector2(0.01, 0.05)]
	var bkmi := MeshInstance3D.new()
	bkmi.mesh = lathed_mesh(bkt_p, 18)
	bkmi.material_override = mat(Color(0.95, 0.78, 0.28), 0.38)
	bkt.add_child(bkmi)
	cyl(bkt, Vector3(0.04, 0.76, 0.0), 0.022, 0.022, 1.38, wood_mat(Color(0.68, 0.50, 0.32), 2.0), Vector3(0, 0, -11))
	sphere(bkt, Vector3(-0.08, 0.14, 0.0), Vector3(0.28, 0.18, 0.28), fabric_mat(Color(0.90, 0.92, 0.95)))
	add_potted_plant(parent, Vector3(6.32, 0.0, -1.25), 0.72, Color(0.92, 0.90, 0.86), Color(0.22, 0.62, 0.38), false)
	return refs


# ==============================================================================
# 6. KITCHEN (x ∈ [-10.0 .. -0.6], z ∈ [+3.2 .. +7.4])
# ==============================================================================
static func build_kitchen(parent: Node3D) -> Dictionary:
	var refs := {}
	var cab_wood := wood_mat(Color(0.64, 0.45, 0.28), 1.8)
	var cab_door := wood_mat(Color(0.76, 0.58, 0.38), 2.0)
	var marble := surface(Color("dfd4be"), Finish.STONE)
	var ch := chrome_mat()
	var br := brass_mat()

	# 1. L-Shaped Lower Cabinets along West Wall (x = -9.38) & North Kitchen Wall (z = +3.65, x ∈ [-9.8 .. -5.6])
	# West Counter run (z ∈ [+3.4 .. +7.15])
	box(parent, Vector3(-9.38, 0.46, 5.28), Vector3(1.06, 0.92, 3.82), cab_wood)
	box(parent, Vector3(-9.34, 0.95, 5.28), Vector3(1.14, 0.07, 3.88), marble)
	for dz in [4.15, 5.05, 5.95, 6.72]:
		box(parent, Vector3(-8.83, 0.46, dz), Vector3(0.04, 0.74, 0.76), cab_door)
		sphere(parent, Vector3(-8.79, 0.68, dz), Vector3(0.05, 0.05, 0.05), br)

	# North Counter run (x ∈ [-8.85 .. -5.55], z = +3.72)
	box(parent, Vector3(-7.22, 0.46, 3.72), Vector3(3.32, 0.92, 1.04), cab_wood)
	box(parent, Vector3(-7.22, 0.95, 3.74), Vector3(3.38, 0.07, 1.12), marble)
	for dx in [-8.25, -7.22, -6.18]:
		box(parent, Vector3(dx, 0.46, 4.26), Vector3(0.92, 0.74, 0.04), cab_door)
		sphere(parent, Vector3(dx, 0.68, 4.30), Vector3(0.05, 0.05, 0.05), br)

	# Upper Hanging Wall Cabinets along West Wall!
	box(parent, Vector3(-9.54, 2.42, 6.18), Vector3(0.68, 0.96, 1.88), cab_wood)
	for dz in [5.72, 6.64]:
		box(parent, Vector3(-9.18, 2.42, dz), Vector3(0.04, 0.84, 0.86), cab_door)
		sphere(parent, Vector3(-9.14, 2.18, dz), Vector3(0.05, 0.05, 0.05), br)

	# 2. Stainless Range Hood + 2-Burner Gas Stove + Bubbling Enamel Soup Pot w/ Lid & Steam! (x = -9.34, z = 4.65)
	box(parent, Vector3(-9.50, 2.34, 4.55), Vector3(0.84, 0.34, 1.24), ch) # Hood canopy
	box(parent, Vector3(-9.68, 2.86, 4.55), Vector3(0.46, 0.74, 0.56), ch) # Chimney flue
	# Gas stove glass top + 2 burner rings + turned brass stove knobs!
	box(parent, Vector3(-9.30, 1.00, 4.55), Vector3(0.76, 0.04, 1.16), mat(Color(0.14, 0.15, 0.18), 0.24, 0.45))
	for bz in [4.24, 4.86]:
		cyl(parent, Vector3(-9.30, 1.03, bz), 0.16, 0.18, 0.03, mat(Color(0.24, 0.26, 0.30), 0.4, 0.7), Vector3.ZERO, 16)
		cyl(parent, Vector3(-9.30, 1.028, bz), 0.12, 0.12, 0.02, mat(Color(0.25, 0.72, 1.0), 0.2, 0.0, Color(0.24, 0.74, 1.0), 1.4), Vector3.ZERO, 16)
	for kz in [4.16, 4.44, 4.74, 5.00]:
		cyl(parent, Vector3(-8.88, 0.88, kz), 0.035, 0.038, 0.05, br, Vector3(0, 0, 90), 12)
	# Enameled Terracotta-Red Soup Pot with Curved Handles & Liftable Lid!
	var pot := Node3D.new()
	pot.position = Vector3(-9.30, 1.04, 4.24)
	parent.add_child(pot)
	var pot_m := mat(Color(0.84, 0.28, 0.24), 0.24, 0.12)
	var pot_p := [Vector2(0.01, 0.0), Vector2(0.22, 0.0), Vector2(0.25, 0.22), Vector2(0.26, 0.26), Vector2(0.22, 0.26), Vector2(0.20, 0.05), Vector2(0.01, 0.05)]
	var pmi := MeshInstance3D.new()
	pmi.mesh = lathed_mesh(pot_p, 22)
	pmi.material_override = pot_m
	pot.add_child(pmi)
	# Warm broth inside
	cyl(pot, Vector3(0.0, 0.18, 0.0), 0.21, 0.20, 0.02, mat(Color(0.95, 0.72, 0.34), 0.18, 0.0, Color(0.95, 0.68, 0.25), 0.25))
	# Dual brass handles
	for s in [-1.0, 1.0]:
		cyl(pot, Vector3(0.0, 0.20, s * 0.27), 0.02, 0.02, 0.10, br, Vector3(0, 0, 90), 10)
	# Movable dome lid + brass knob
	var pot_lid := Node3D.new()
	pot_lid.position = Vector3(0.0, 0.26, 0.0)
	pot.add_child(pot_lid)
	sphere(pot_lid, Vector3(0.0, 0.02, 0.0), Vector3(0.49, 0.12, 0.49), pot_m, 18, 8)
	sphere(pot_lid, Vector3(0.0, 0.10, 0.0), Vector3(0.08, 0.06, 0.08), br)
	refs["pot_lid"] = pot_lid
	refs["pot_world_pos"] = Vector3(-9.30, 1.38, 4.24)

	# 3. Recessed Stainless Sink + High-Arc Gooseneck Faucet + Cutting Board & Spice Jars!
	box(parent, Vector3(-7.35, 0.99, 3.74), Vector3(0.86, 0.025, 0.56), mat(Color("819194"), 0.35, 0.24))
	var rim := mat(Color("babeaf"),.31,.27)
	for side in [-1,1]:
		box(parent,Vector3(-7.35+.42*side,1.012,3.74),Vector3(.04,.052,.56),rim)
		box(parent,Vector3(-7.35,1.012,3.74+.27*side),Vector3(.86,.052,.03),rim)
	cyl(parent,Vector3(-7.35,1.006,3.74),.044,.044,.006,ch)
	add_faucet(parent, Vector3(-7.35, 0.99, 3.42), 0.44, 0.26, 0.0)
	# Wooden cutting board + carrots & spice bottles
	box(parent, Vector3(-9.30, 1.005, 5.95), Vector3(0.44, 0.035, 0.62), wood_mat(Color(0.78, 0.58, 0.34), 2.5))
	cyl(parent, Vector3(-9.30, 1.05, 5.90), 0.032, 0.055, 0.26, mat(Color(0.95, 0.48, 0.16), 0.55), Vector3(90, 22, 0))
	for si in range(3):
		var scols := [Color(0.88, 0.26, 0.22), Color(0.95, 0.78, 0.22), Color(0.28, 0.64, 0.36)]
		cyl(parent, Vector3(-9.60, 1.07, 6.45 + float(si) * 0.14), 0.042, 0.045, 0.16, mat(scols[si], 0.24))
		cyl(parent, Vector3(-9.60, 1.16, 6.45 + float(si) * 0.14), 0.036, 0.036, 0.035, wood_mat(Color(0.62, 0.44, 0.26)))
	# Countertop Mini Retro Oven
	box(parent, Vector3(-6.12, 1.22, 3.70), Vector3(0.76, 0.46, 0.56), mat(Color(0.95, 0.90, 0.80), 0.32))
	box(parent, Vector3(-6.18, 1.22, 3.99), Vector3(0.48, 0.28, 0.025), mat(Color(0.20, 0.16, 0.14), 0.18, 0.2, Color(1.0, 0.55, 0.22), 0.45))

	for y in [1.14,1.30]:
		cyl(parent,Vector3(-5.86,y,4.00),.046,.046,.044,br,Vector3(90,0,0))
	cyl(parent,Vector3(-6.18,1.386,4.03),.014,.014,.47,ch,Vector3(0,0,90))
	# 4. Vintage Mint-Cream 2-Door Fridge covered in Cute Colorful Magnets & Snapshots! (x = -1.48, z = +3.96)
	var fr := Node3D.new()
	fr.position = Vector3(-1.48, 0.0, 3.96)
	parent.add_child(fr)
	refs["fridge"] = fr
	var fridge_m := mat(Color("81ad9f"), 0.43, 0.04)
	add_cushion(fr, Vector3(0.0, 1.18, 0.0), Vector3(1.18, 2.36, 1.04), fridge_m, Vector3.ZERO, 0.03)
	box(fr, Vector3(0.0, 1.48, 0.525), Vector3(1.12, 0.025, 0.02), mat(Color(0.42, 0.54, 0.50), 0.4)) # Door split seam
	cyl(fr, Vector3(-0.44, 1.82, 0.56), 0.02, 0.02, 0.34, ch)
	cyl(fr, Vector3(-0.44, 1.16, 0.56), 0.02, 0.02, 0.34, ch)
	# Colorful fridge magnets & tiny polaroid snapshots!
	var mcols := [Color(0.98, 0.42, 0.54), Color(1.0, 0.82, 0.26), Color(0.36, 0.72, 0.96), Color(0.96, 0.56, 0.28)]
	for mi in range(4):
		var mx := -0.18 + float(mi % 2) * 0.34
		var my := 1.72 + float(mi / 2) * 0.30
		box(fr, Vector3(mx, my, 0.532), Vector3(0.22, 0.24, 0.015), mat(Color(0.99, 0.98, 0.95), 0.6), Vector3(0, 0, float(mi - 1) * 7.0))
		sphere(fr, Vector3(mx, my + 0.09, 0.548), Vector3(0.06, 0.06, 0.04), mat(mcols[mi], 0.32))

	# 5. Cozy 2-Person Wooden Dining Table, 2 Chairs, Fruit Bowl & Warm Pendant Light (x = -4.85, z = +5.75)
	var dt := Node3D.new()
	dt.position = Vector3(-4.85, 0.0, 5.75)
	parent.add_child(dt)
	var wal := wood_mat(Color(0.52, 0.34, 0.20), 1.8)
	add_cushion(dt, Vector3(0.0, 0.84, 0.0), Vector3(1.88, 0.09, 1.24), cab_door, Vector3.ZERO, 0.015)
	for lx in [-0.78, 0.78]:
		for lz in [-0.46, 0.46]:
			cyl(dt, Vector3(lx, 0.42, lz), 0.04, 0.03, 0.84, wal, Vector3.ZERO, 10)
	box(dt,Vector3(0,.899,0),Vector3(.53,.009,1.19),surface(Color("8d4835"),Finish.PLAID))
	for side in [-1,1]:
		var mx: float = side*.55
		cyl(dt,Vector3(mx,.894,0),.25,.25,.012,fabric_mat(Color("52736b")),Vector3.ZERO,32)
		cyl(dt,Vector3(mx,.91,0),.185,.163,.026,ceramic_mat(Color("ecdabc")),Vector3.ZERO,32)
		cyl(dt,Vector3(mx,.923,0),.142,.14,.008,ceramic_mat(Color("d4c4a5")),Vector3.ZERO,32)
		for k in range(2):
			cyl(dt,Vector3(mx,.904,side*(.256+k*.034)),.009,.006,.37,wal,Vector3(0,0,90))
	# Ceramic fruit bowl w/ apples & oranges!
	var fb_p := [Vector2(0.01, 0.0), Vector2(0.14, 0.0), Vector2(0.25, 0.10), Vector2(0.24, 0.12), Vector2(0.12, 0.04), Vector2(0.01, 0.04)]
	var fbmi := MeshInstance3D.new()
	fbmi.mesh = lathed_mesh(fb_p, 18)
	fbmi.material_override = ceramic_mat(Color(0.95, 0.92, 0.86))
	fbmi.position = Vector3(0.0, 0.89, 0.0)
	dt.add_child(fbmi)
	sphere(dt, Vector3(-0.07, 0.98, 0.03), Vector3(0.14, 0.13, 0.14), mat(Color(0.92, 0.28, 0.24), 0.32))
	sphere(dt, Vector3(0.07, 0.98, -0.02), Vector3(0.13, 0.13, 0.13), mat(Color(0.98, 0.62, 0.16), 0.38))
	sphere(dt, Vector3(0.0, 1.03, -0.04), Vector3(0.12, 0.12, 0.12), mat(Color(0.52, 0.78, 0.30), 0.35))
	# Two matching wooden chairs on left & right of dining table!
	for side in [-1.0, 1.0]:
		var ch_n := Node3D.new()
		ch_n.position = Vector3(side * 1.28, 0.0, 0.0)
		ch_n.rotation_degrees = Vector3(0.0, -side * 90.0, 0.0)
		dt.add_child(ch_n)
		add_cushion(ch_n, Vector3(0.0, 0.50, 0.0), Vector3(0.56, 0.08, 0.56), cab_door, Vector3.ZERO, 0.015)
		for cx in [-0.22, 0.22]:
			for cz in [-0.22, 0.22]:
				cyl(ch_n, Vector3(cx, 0.25, cz), 0.026, 0.020, 0.50, wal, Vector3.ZERO, 8)
		# Spindled chair back
		for cx in [-0.20, 0.0, 0.20]:
			cyl(ch_n, Vector3(cx, 0.78, -0.24), 0.02, 0.02, 0.54, wal, Vector3.ZERO, 8)
		box(ch_n, Vector3(0.0, 1.04, -0.24), Vector3(0.54, 0.10, 0.055), wal)

	# Warm Kitchen Pendant Pool Light
	var k_light := OmniLight3D.new()
	k_light.light_color = Color(1.0, 0.84, 0.54)
	k_light.light_energy = 0.39
	k_light.omni_range = 7.5
	k_light.position = Vector3(-5.2, 2.75, 5.2)
	parent.add_child(k_light)
	return refs


# ==============================================================================
# 7. BALCONY (x ∈ [-0.6 .. +10.0], z ∈ [+3.2 .. +7.4])
#    Rattan Chairs, Side Table, Tiered Plant Rack, Watering Can, Dog Bed & Bowls, Swaying Hoodies!
# ==============================================================================
static func build_balcony(parent: Node3D) -> Dictionary:
	var refs := {}
	var rattan := wood_mat(Color(0.72, 0.54, 0.34), 2.8)
	var rattan_dark := wood_mat(Color(0.46, 0.32, 0.18), 2.8)
	var ch := chrome_mat()
	var br := brass_mat()

	# 1. Two Woven Rattan Lounge Chairs + Round Mosaic Tea Table (x = +3.8 .. +6.2, z = +5.65)
	for side in [-1.0, 1.0]:
		var rc := Node3D.new()
		rc.position = Vector3(5.0 + side * 1.15, 0.0, 5.65)
		rc.rotation_degrees = Vector3(0.0, -side * 32.0 + 180.0, 0.0)
		parent.add_child(rc)
		for lx in [-0.30, 0.30]:
			for lz in [-0.28, 0.28]:
				cyl(rc, Vector3(lx, 0.22, lz), 0.028, 0.020, 0.44, rattan_dark, Vector3.ZERO, 8)
		add_cushion(rc, Vector3(0.0, 0.44, 0.0), Vector3(0.84, 0.10, 0.80), rattan, Vector3.ZERO, 0.02)
		add_cushion(rc, Vector3(0.0, 0.54, 0.02), Vector3(0.76, 0.14, 0.72), fabric_mat(Color(0.96, 0.92, 0.84)), Vector3.ZERO, 0.04)
		# Curved slatted rattan back & armrests
		for bi in range(7):
			var ba := lerpf(-1.05, 1.05, float(bi) / 6.0)
			cyl(rc, Vector3(sin(ba) * 0.38, 0.76, -cos(ba) * 0.36), 0.022, 0.022, 0.62, rattan, Vector3(-10, 0, 0), 8)
		var rim_pts: Array[Vector3] = []
		for bi in range(9):
			var ba := lerpf(-1.15, 1.15, float(bi) / 8.0)
			rim_pts.append(Vector3(sin(ba) * 0.40, 1.04 - absf(ba) * 0.12, -cos(ba) * 0.38))
		var rmi := MeshInstance3D.new()
		rmi.mesh = swept_tube(rim_pts, 0.036, 8)
		rmi.material_override = rattan_dark
		rc.add_child(rmi)

	# Round side table between rattan chairs with 2 lemon iced teas (leg cleanly seated below top!)
	cyl(parent, Vector3(5.0, 0.29, 5.55), 0.042, 0.24, 0.58, rattan_dark, Vector3.ZERO, 16)
	cyl(parent, Vector3(5.0, 0.62, 5.55), 0.42, 0.40, 0.05, ceramic_mat(Color(0.95, 0.93, 0.88)), Vector3.ZERO, 22)
	cyl(parent, Vector3(4.88, 0.72, 5.50), 0.05, 0.042, 0.16, mat(Color(0.96, 0.84, 0.38), 0.14, 0.0, Color.BLACK, 0.0, 0.72))
	cyl(parent, Vector3(5.12, 0.72, 5.60), 0.05, 0.042, 0.16, mat(Color(0.96, 0.68, 0.76), 0.14, 0.0, Color.BLACK, 0.0, 0.72))

	# 2. Tiered Wooden Plant Rack + Lush Potted Daisies/Succulents + Miniature Brass Watering Can! (x = +0.55, z = +6.35)
	var rack := Node3D.new()
	rack.position = Vector3(0.55, 0.0, 6.25)
	rack.rotation_degrees = Vector3(0.0, 18.0, 0.0)
	parent.add_child(rack)
	box(rack, Vector3(0.0, 0.38, 0.15), Vector3(1.68, 0.055, 0.48), rattan)
	box(rack, Vector3(0.0, 0.84, -0.18), Vector3(1.56, 0.055, 0.44), rattan)
	for lx in [-0.74, 0.74]:
		cyl(rack, Vector3(lx, 0.44, -0.18), 0.032, 0.032, 0.88, rattan_dark, Vector3.ZERO, 8)
		cyl(rack, Vector3(lx, 0.20, 0.15), 0.032, 0.032, 0.40, rattan_dark, Vector3.ZERO, 8)
	add_potted_plant(rack, Vector3(-0.48, 0.41, 0.16), 0.74, Color(0.84, 0.46, 0.32), Color(0.24, 0.62, 0.36), true)
	add_potted_plant(rack, Vector3(0.45, 0.41, 0.16), 0.68, Color(0.92, 0.86, 0.76), Color(0.18, 0.56, 0.34), false)
	add_potted_plant(rack, Vector3(-0.34, 0.87, -0.18), 0.64, Color(0.44, 0.66, 0.64), Color(0.28, 0.66, 0.42), true)
	# Miniature Brass Watering Can!
	var wc := Node3D.new()
	wc.position = Vector3(0.36, 0.87, -0.16)
	wc.rotation_degrees = Vector3(0, -28, 0)
	rack.add_child(wc)
	cyl(wc, Vector3(0.0, 0.14, 0.0), 0.11, 0.13, 0.26, br, Vector3.ZERO, 16)
	cyl(wc, Vector3(0.18, 0.18, 0.0), 0.018, 0.032, 0.28, br, Vector3(0, 0, -56), 10)
	cyl(wc, Vector3(0.30, 0.26, 0.0), 0.048, 0.022, 0.05, br, Vector3(0, 0, -56), 12)
	var hpts: Array[Vector3] = [Vector3(-0.08, 0.24, 0), Vector3(-0.20, 0.20, 0), Vector3(-0.20, 0.08, 0), Vector3(-0.10, 0.05, 0)]
	var hmi := MeshInstance3D.new()
	hmi.mesh = swept_tube(hpts, 0.016, 8)
	hmi.material_override = br
	wc.add_child(hmi)

	# Extra lush potted daisy planter near east corner!
	add_potted_plant(parent, Vector3(9.10, 0.0, 6.45), 1.12, Color(0.80, 0.48, 0.32), Color(0.22, 0.58, 0.36), true)

	# 3. Cozy Dachshund Plush Round Bed + Twin Ceramic Food & Water Bowls! (x = +7.95, z = +4.65)
	var dzone := Node3D.new()
	dzone.position = Vector3(7.95, 0.0, 4.65)
	parent.add_child(dzone)
	var bed_rim := MeshInstance3D.new()
	var btm := TorusMesh.new()
	btm.inner_radius = 0.44; btm.outer_radius = 0.62; btm.rings = 24; btm.ring_segments = 12
	bed_rim.mesh = btm
	bed_rim.scale = Vector3(1.18, 0.72, 0.94)
	bed_rim.position = Vector3(0.0, 0.12, 0.0)
	bed_rim.material_override = fabric_mat(Color(0.86, 0.62, 0.44))
	dzone.add_child(bed_rim)
	add_cushion(dzone, Vector3(0.0, 0.08, 0.0), Vector3(1.06, 0.14, 0.84), fabric_mat(Color(0.98, 0.94, 0.86)), Vector3.ZERO, 0.03)
	# Twin Food & Water Bowls on wooden mat!
	box(dzone, Vector3(-0.98, 0.015, 0.30), Vector3(0.76, 0.025, 0.42), rattan)
	var bowl_prof := [Vector2(0.01, 0.0), Vector2(0.13, 0.0), Vector2(0.15, 0.11), Vector2(0.12, 0.11), Vector2(0.10, 0.03), Vector2(0.01, 0.03)]
	for bi in [-1.0, 1.0]:
		var b_mi := MeshInstance3D.new()
		b_mi.mesh = lathed_mesh(bowl_prof, 18)
		b_mi.position = Vector3(-0.98 + bi * 0.20, 0.025, 0.30)
		b_mi.material_override = ceramic_mat(Color(0.94, 0.56, 0.48) if bi < 0.0 else Color(0.54, 0.78, 0.92))
		dzone.add_child(b_mi)
	# Kibbles in left bowl, clear water in right bowl
	sphere(dzone, Vector3(-1.18, 0.09, 0.30), Vector3(0.19, 0.06, 0.19), mat(Color(0.42, 0.24, 0.12), 0.85))
	cyl(dzone, Vector3(-0.78, 0.09, 0.30), 0.11, 0.10, 0.02, mat(Color(0.62, 0.88, 0.98), 0.08, 0.05, Color.BLACK, 0.0, 0.75))
	refs["dog_bed_pos"] = Vector3(7.95, 0.0, 4.65)
	refs["dog_bowl_pos"] = Vector3(6.95, 0.0, 4.95)

	# 4. Clothesline Drying Rack with Boy & Girl's Matching Miniature Hoodies Swaying Gently in Breeze! (x = +8.85, z = +5.35)
	var rack_c := Node3D.new()
	rack_c.position = Vector3(9.10, 0.0, 4.85)
	parent.add_child(rack_c)
	for cz in [-1.05, 1.05]:
		cyl(rack_c, Vector3(0.0, 1.15, cz), 0.028, 0.032, 2.30, ch)
		cyl(rack_c, Vector3(0.0, 0.02, cz), 0.22, 0.24, 0.04, ch)
	cyl(rack_c, Vector3(0.0, 2.26, 0.0), 0.024, 0.024, 2.20, ch, Vector3(90, 0, 0))

	var swaying_clothes: Array[Node3D] = []
	# Boy's Charcoal Leaf Hoodie & Girl's Sky-Blue/Cream Zip Hoodie hanging on tiny wire hangers!
	for cfg in [[-0.45, Color(0.24, 0.27, 0.34), Color(0.38, 0.86, 0.46)], [0.45, Color(0.46, 0.76, 0.96), Color(0.96, 0.93, 0.86)]]:
		var piv := Node3D.new()
		piv.position = Vector3(0.0, 2.24, float(cfg[0]))
		rack_c.add_child(piv)
		# Hanger hook & triangle
		cyl(piv, Vector3(0.0, -0.08, 0.0), 0.01, 0.01, 0.14, ch)
		box(piv, Vector3(0.0, -0.16, 0.0), Vector3(0.02, 0.02, 0.44), ch)
		# Sculpted hoodie torso + sleeves!
		var hm := fabric_mat(cfg[1])
		add_cushion(piv, Vector3(0.0, -0.44, 0.0), Vector3(0.12, 0.56, 0.44), hm, Vector3.ZERO, 0.03)
		add_cushion(piv, Vector3(0.0, -0.40, -0.27), Vector3(0.10, 0.46, 0.13), hm, Vector3(14.0, 0.0, 0.0), 0.02)
		add_cushion(piv, Vector3(0.0, -0.40, 0.27), Vector3(0.10, 0.46, 0.13), hm, Vector3(-14.0, 0.0, 0.0), 0.02)
		# Signature accent detail (green leaf pin / cream front panel)
		box(piv, Vector3(-0.065, -0.44, 0.0), Vector3(0.015, 0.36 if float(cfg[0]) > 0.0 else 0.10, 0.14 if float(cfg[0]) > 0.0 else 0.10), fabric_mat(cfg[2]))
		swaying_clothes.append(piv)
	refs["swaying_clothes"] = swaying_clothes

	return refs
