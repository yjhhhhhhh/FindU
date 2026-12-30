extends Node3D
class_name SquishyToy3D

## Plump Q-Chibi Dango / Memory-Foam 3D Crispy-Wax Squishy Toy (Boy & Girl).
## v2 Upgrades:
##  - 24 strictly localized wax-fracture surface zones (pressing top NEVER cracks bottom!).
##  - 4 simultaneous slow-rising viscoelastic memory-foam finger dents with an elastic release.
##  - Space + Left-Click Grab / Lift / Table-Crush / Mid-Air Drop & Bounce physics!

signal fully_cracked(toy: SquishyToy3D)
signal landed_on_desk(toy: SquishyToy3D, impact_speed: float, cracked_amt: float)

const WAX_SHADER_PATH := "res://assets/shaders/squishy_wax.gdshader"
const DENT_SLOTS := 4
const MAP_W := 96
const MAP_H := 48
const MAP_CENTER := Vector3(0.0, 0.56, 0.0)

var role: String = "boy"
var wax_shader: Shader
var all_mats: Array[ShaderMaterial] = []
var face_mat: ShaderMaterial = null
var face_textures: Dictionary = {}
var current_expr: String = "smile"

# Continuous 96x48 spherical 3D wax-damage surface map (ZERO dead gaps anywhere on the squishy!)
var wax_map_img: Image
var wax_map_tex: ImageTexture
var wax_map_vals: PackedFloat32Array = PackedFloat32Array()
var wax_map_dirs: PackedVector3Array = PackedVector3Array()
var wax_map_weights: PackedFloat32Array = PackedFloat32Array()
var wax_map_weight_sum: float = 1.0
var wax_integrity: float = 1.0
var has_announced_zero: bool = false

# 4 independent slow-rising viscoelastic memory-foam finger dents
var dents: Array[Dictionary] = []
var active_dent_idx: int = 0
var press_radius: float = .455
var press_squash := 0.0
var press_speed := 0.0
var pull := Vector3.ZERO
var pull_speed := Vector3.ZERO
var pull_goal := Vector3.ZERO
var pull_origin := Vector3.ZERO
var fleck_cd := 0.0

# Whole-body squash/stretch, height-proportional drop compression, & grab/lift physics!
var rest_pos := Vector3.ZERO
var is_grabbed: bool = false
var grab_target_world := Vector3.ZERO
var vel_world := Vector3.ZERO
var table_crush: float = 0.0
var table_crush_target: float = 0.0
var crush_crack_cd: float = 0.0

# Progressive viscoelastic landing compression (smoothly squashes flatter the higher it drops!)
var landing_compressing: bool = false
var landing_target_crush: float = 0.0
var landing_compress_vel: float = 0.0
var landing_pause: float = 0.0
var landing_impact_spd: float = 0.0
var drop_peak_y: float = 0.0
var supported_by_other: bool = false
var contact_sfx_cd: float = 0.0

# Independent per-toy right-click rotation (yaw & gentle pitch inspection!)
var toy_yaw: float = 0.0
var toy_yaw_target: float = 0.0
var toy_pitch: float = 0.0
var toy_pitch_target: float = 0.0

var jiggle_squash: float = 0.0
var jiggle_vel: float = 0.0
var jiggle_shear: Vector2 = Vector2.ZERO
var jiggle_shear_vel: Vector2 = Vector2.ZERO
var tilt_roll: float = 0.0

# Re-dip warm wax coating animation
var dip_active: bool = false
var dip_t: float = 0.0
var dip_wave_y: float = -0.4

# Scattered 3D wax flakes
var flake_container: Node3D = null
var flakes: Array[Dictionary] = []
var wax_chips: Array[ArrayMesh] = []
var flake_mat_a: StandardMaterial3D
var flake_mat_b: StandardMaterial3D


static func create(p_role: String, p_flake_container: Node3D = null) -> SquishyToy3D:
	var toy := SquishyToy3D.new()
	toy.role = p_role
	toy.flake_container = p_flake_container
	toy._init_zones_and_dents()
	toy._build_all()
	return toy


func _init_zones_and_dents() -> void:
	if wax_map_dirs.is_empty():
		wax_map_vals.resize(MAP_W * MAP_H)
		wax_map_dirs.resize(MAP_W * MAP_H)
		wax_map_weights.resize(MAP_W * MAP_H)
		wax_map_weight_sum = 0.0
		for y in range(MAP_H):
			var v := (float(y) + 0.5) / float(MAP_H)
			var phi := (v - 0.5) * PI
			var cp := cos(phi)
			var sp := sin(phi)
			var w_area := maxf(0.02, cp)
			for x in range(MAP_W):
				var u := (float(x) + 0.5) / float(MAP_W)
				var theta := (u - 0.5) * TAU
				var idx := y * MAP_W + x
				wax_map_dirs[idx] = Vector3(sin(theta) * cp, sp, cos(theta) * cp)
				wax_map_weights[idx] = w_area
				wax_map_weight_sum += w_area
		wax_map_img = Image.create(MAP_W, MAP_H, false, Image.FORMAT_R8)
		wax_map_img.fill(Color(0.0, 0.0, 0.0, 1.0))
		wax_map_tex = ImageTexture.create_from_image(wax_map_img)

	for i in range(wax_map_vals.size()):
		wax_map_vals[i] = 0.0
	wax_map_img.fill(Color(0.0, 0.0, 0.0, 1.0))
	wax_map_tex.update(wax_map_img)
	wax_integrity = 1.0
	has_announced_zero = false

	if dents.is_empty():
		for _s in range(DENT_SLOTS):
			dents.append({
				"pos": Vector3(0.0, 0.68, 0.42),
				"dir": Vector3(0.0, 0.0, -1.0),
				"rad": 0.42,
				"depth": 0.0,
				"target": 0.0,
				"active": false,
				"hold_pause": 0.0,
			})
	else:
		for d in dents:
			d["depth"] = 0.0
			d["target"] = 0.0
			d["active"] = false
			d["hold_pause"] = 0.0


func _ready() -> void:
	_push_shader_uniforms()


func _make_wax_mat(col: Color, rough: float = 0.22, metal: float = 0.0, face_flag: float = 0.0, tex: Texture2D = null) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = wax_shader
	sm.set_shader_parameter("core_color", col)
	sm.set_shader_parameter("core_roughness", rough)
	sm.set_shader_parameter("core_metallic", metal)
	sm.set_shader_parameter("is_face_detail", face_flag)
	sm.set_shader_parameter("wax_damage_map", wax_map_tex)
	if tex != null:
		sm.set_shader_parameter("core_tex", tex)
		sm.set_shader_parameter("use_core_tex", 1.0)
	else:
		sm.set_shader_parameter("use_core_tex", 0.0)
	all_mats.append(sm)
	return sm


func _add_sphere(parent: Node3D, pos: Vector3, sc: Vector3, mat: Material, seg: int = 24, rings: int = 16, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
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
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_loft(parent: Node3D, slices: Array, mat: Material, sides: int = 32, cap_bot: bool = true, cap_top: bool = true) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[Array] = []
	for sl in slices:
		var yy: float = float(sl[0])
		var rx: float = float(sl[1])
		var rz: float = float(sl[2])
		var z_off: float = float(sl[3]) if sl.size() > 3 else 0.0
		var ring: Array[Vector3] = []
		for s in range(sides):
			var a := float(s) / float(sides) * TAU
			ring.append(Vector3(cos(a) * rx, yy, sin(a) * rz + z_off))
		rings.append(ring)

	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for s in range(sides):
			var sn := (s + 1) % sides
			st.add_vertex(r0[s]); st.add_vertex(r0[sn]); st.add_vertex(r1[sn])
			st.add_vertex(r0[s]); st.add_vertex(r1[sn]); st.add_vertex(r1[s])

	if cap_bot and rings.size() >= 2:
		var rb: Array = rings[0]
		var cb := Vector3(0.0, float(slices[0][0]), float(slices[0][3]) if slices[0].size() > 3 else 0.0)
		for s in range(sides):
			var sn := (s + 1) % sides
			st.add_vertex(cb); st.add_vertex(rb[sn]); st.add_vertex(rb[s])

	if cap_top and rings.size() >= 2:
		var rt: Array = rings[rings.size() - 1]
		var last_sl: Array = slices[slices.size() - 1]
		var ct := Vector3(0.0, float(last_sl[0]), float(last_sl[3]) if last_sl.size() > 3 else 0.0)
		for s in range(sides):
			var sn := (s + 1) % sides
			st.add_vertex(ct); st.add_vertex(rt[s]); st.add_vertex(rt[sn])

	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_swept_tube(parent: Node3D, points: Array[Vector3], radii: Array[float], mat: Material, sides: int = 12, cap_ends: bool = true) -> MeshInstance3D:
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

	var ref_n := Vector3.FORWARD if absf(tangs[0].dot(Vector3.UP)) > 0.9 else Vector3.UP
	var prev_u := tangs[0].cross(ref_n).normalized()
	var prev_v := prev_u.cross(tangs[0]).normalized()

	var rings: Array[Array] = []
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
		var ring: Array[Vector3] = []
		for s in range(sides):
			var a := float(s) / float(sides) * TAU
			ring.append(points[i] + (u * cos(a) + v * sin(a)) * r)
		rings.append(ring)

	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for s in range(sides):
			var sn := (s + 1) % sides
			st.add_vertex(r0[s]); st.add_vertex(r1[s]); st.add_vertex(r1[sn])
			st.add_vertex(r0[s]); st.add_vertex(r1[sn]); st.add_vertex(r0[sn])

	if cap_ends and rings.size() >= 2:
		var r_start: Array = rings[0]
		for s in range(sides):
			var sn := (s + 1) % sides
			st.add_vertex(points[0]); st.add_vertex(r_start[sn]); st.add_vertex(r_start[s])
		var r_end: Array = rings[rings.size() - 1]
		var pe := points[points.size() - 1]
		for s in range(sides):
			var sn := (s + 1) % sides
			st.add_vertex(pe); st.add_vertex(r_end[s]); st.add_vertex(r_end[sn])

	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_curved_face_patch(parent: Node3D, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 18
	var rows := 14
	var grid: Array[Array] = []
	var uv_grid: Array[Array] = []

	for r in range(rows + 1):
		var v := float(r) / float(rows)
		var phi := lerpf(0.38, -0.44, v)
		var row: Array[Vector3] = []
		var uvr: Array[Vector2] = []
		for c in range(cols + 1):
			var u := float(c) / float(cols)
			var theta := lerpf(-0.74, 0.74, u)
			var cp := cos(phi)
			var sp := sin(phi)
			var px := sin(theta) * cp * 0.464
			var py := 0.735 + sp * 0.412
			var pz := cos(theta) * cp * 0.442 + 0.006
			row.append(Vector3(px, py, pz))
			uvr.append(Vector2(u, v))
		grid.append(row)
		uv_grid.append(uvr)

	for r in range(rows):
		for c in range(cols):
			st.set_uv(uv_grid[r][c]); st.add_vertex(grid[r][c])
			st.set_uv(uv_grid[r][c + 1]); st.add_vertex(grid[r][c + 1])
			st.set_uv(uv_grid[r + 1][c + 1]); st.add_vertex(grid[r + 1][c + 1])
			st.set_uv(uv_grid[r][c]); st.add_vertex(grid[r][c])
			st.set_uv(uv_grid[r + 1][c + 1]); st.add_vertex(grid[r + 1][c + 1])
			st.set_uv(uv_grid[r + 1][c]); st.add_vertex(grid[r + 1][c])

	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _paint_disc(img: Image, cx: float, cy: float, rx: float, ry: float, col: Color, softness: float = 1.6) -> void:
	var x0 := maxi(0, int(floorf(cx - rx - softness - 1.0)))
	var x1 := mini(img.get_width() - 1, int(ceilf(cx + rx + softness + 1.0)))
	var y0 := maxi(0, int(floorf(cy - ry - softness - 1.0)))
	var y1 := mini(img.get_height() - 1, int(ceilf(cy + ry + softness + 1.0)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := (float(x) - cx) / maxf(rx, 0.5)
			var dy := (float(y) - cy) / maxf(ry, 0.5)
			var d := sqrt(dx * dx + dy * dy)
			var aa := clampf((1.0 - d) * (minf(rx, ry) / maxf(softness, 0.5)) + 0.5, 0.0, 1.0)
			if aa <= 0.001:
				continue
			var dst := img.get_pixel(x, y)
			var a_src := col.a * aa
			var out_a := a_src + dst.a * (1.0 - a_src)
			if out_a > 0.0001:
				var out_rgb := (Vector3(col.r, col.g, col.b) * a_src + Vector3(dst.r, dst.g, dst.b) * dst.a * (1.0 - a_src)) / out_a
				img.set_pixel(x, y, Color(out_rgb.x, out_rgb.y, out_rgb.z, out_a))


func _paint_capsule(img: Image, p0: Vector2, p1: Vector2, rad: float, col: Color) -> void:
	var x0 := maxi(0, int(floorf(minf(p0.x, p1.x) - rad - 2.0)))
	var x1 := mini(img.get_width() - 1, int(ceilf(maxf(p0.x, p1.x) + rad + 2.0)))
	var y0 := maxi(0, int(floorf(minf(p0.y, p1.y) - rad - 2.0)))
	var y1 := mini(img.get_height() - 1, int(ceilf(maxf(p0.y, p1.y) + rad + 2.0)))
	var seg := p1 - p0
	var len_sq := maxf(seg.length_squared(), 0.0001)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var p := Vector2(float(x), float(y))
			var t := clampf((p - p0).dot(seg) / len_sq, 0.0, 1.0)
			var d := p.distance_to(p0 + seg * t)
			var aa := clampf((rad - d) * 0.75 + 0.5, 0.0, 1.0)
			if aa <= 0.001:
				continue
			var dst := img.get_pixel(x, y)
			var a_src := col.a * aa
			var out_a := a_src + dst.a * (1.0 - a_src)
			if out_a > 0.0001:
				var out_rgb := (Vector3(col.r, col.g, col.b) * a_src + Vector3(dst.r, dst.g, dst.b) * dst.a * (1.0 - a_src)) / out_a
				img.set_pixel(x, y, Color(out_rgb.x, out_rgb.y, out_rgb.z, out_a))


func _make_expression_texture(expr: String, is_girl: bool) -> ImageTexture:
	var w := 256
	var h := 192
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var eye_ink := Color(0.14, 0.10, 0.11, 1.0)
	var eye_shine := Color(1.0, 1.0, 1.0, 0.98)
	var blush_col := Color(1.0, 0.52, 0.58, 0.44 if expr == "smile" else 0.62)
	var mouth_col := Color(0.84, 0.34, 0.40, 1.0)

	var blush_rx := 24.0 if expr != "squish" else 29.0
	var blush_ry := 14.0 if expr != "squish" else 17.0
	_paint_disc(img, 58.0, 114.0, blush_rx, blush_ry, blush_col, 10.0)
	_paint_disc(img, 198.0, 114.0, blush_rx, blush_ry, blush_col, 10.0)

	if expr == "smile":
		for sx in [82.0, 174.0]:
			_paint_disc(img, sx, 84.0, 16.5, 19.5, eye_ink, 1.4)
			_paint_disc(img, sx - 4.5, 76.0, 5.5, 6.2, eye_shine, 1.0)
			_paint_disc(img, sx + 5.0, 91.0, 2.8, 2.8, eye_shine, 0.9)
			if is_girl:
				var lash_dir := -1.0 if sx < 128.0 else 1.0
				_paint_capsule(img, Vector2(sx + lash_dir * 13.0, 72.0), Vector2(sx + lash_dir * 20.0, 67.0), 2.5, eye_ink)
		var pts: Array[Vector2] = [
			Vector2(112, 118), Vector2(120, 127), Vector2(128, 129), Vector2(136, 127), Vector2(144, 118)
		]
		for i in range(pts.size() - 1):
			_paint_capsule(img, pts[i], pts[i + 1], 3.2, mouth_col)

	elif expr == "ooh":
		for sx in [82.0, 174.0]:
			_paint_disc(img, sx, 85.0, 16.0, 15.0, eye_ink, 1.4)
			_paint_disc(img, sx - 4.0, 79.0, 5.2, 5.2, eye_shine, 1.0)
			_paint_disc(img, sx + 4.5, 90.0, 2.6, 2.6, eye_shine, 0.8)
		_paint_disc(img, 128.0, 122.0, 9.0, 10.5, mouth_col, 1.4)
		_paint_disc(img, 128.0, 124.0, 5.2, 5.8, Color(1.0, 0.66, 0.70, 1.0), 1.2)

	else:  # "squish": classic squeezed steamed-bun ">_<" / ">ω<" face!
		_paint_capsule(img, Vector2(66, 73), Vector2(94, 86), 4.6, eye_ink)
		_paint_capsule(img, Vector2(94, 86), Vector2(66, 99), 4.6, eye_ink)
		_paint_capsule(img, Vector2(190, 73), Vector2(162, 86), 4.6, eye_ink)
		_paint_capsule(img, Vector2(162, 86), Vector2(190, 99), 4.6, eye_ink)
		var w_pts: Array[Vector2] = [
			Vector2(107, 120), Vector2(115, 129), Vector2(123, 126),
			Vector2(128, 119), Vector2(133, 126), Vector2(141, 129), Vector2(149, 120)
		]
		for i in range(w_pts.size() - 1):
			_paint_capsule(img, w_pts[i], w_pts[i + 1], 3.5, mouth_col)

	return ImageTexture.create_from_image(img)


func _build_star_emblem(parent: Node3D, pos: Vector3, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer_r := 0.064
	var inner_r := 0.028
	var depth := 0.024
	var cf := Vector3(0, 0, depth * 0.5)
	var cb := Vector3(0, 0, -depth * 0.5)
	var ring: Array[Vector3] = []
	for i in range(10):
		var a := PI * 0.5 + float(i) * PI / 5.0
		var r := outer_r if i % 2 == 0 else inner_r
		ring.append(Vector3(cos(a) * r, sin(a) * r, 0.0))
	for i in range(10):
		var n := (i + 1) % 10
		st.add_vertex(cf); st.add_vertex(ring[i]); st.add_vertex(ring[n])
		st.add_vertex(cb); st.add_vertex(ring[n]); st.add_vertex(ring[i])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = Vector3(-8, 0, 0)
	parent.add_child(mi)


func _build_twin_leaf_emblem(parent: Node3D, pos: Vector3, leaf_a: Material, leaf_b: Material) -> void:
	var holder := Node3D.new()
	holder.position = pos
	parent.add_child(holder)
	_add_sphere(holder, Vector3(-0.036, 0.018, 0.0), Vector3(0.056, 0.095, 0.026), leaf_a, 12, 8, Vector3(-6, 0, 28))
	_add_sphere(holder, Vector3(0.034, 0.012, 0.004), Vector3(0.048, 0.082, 0.024), leaf_b, 12, 8, Vector3(-6, 0, -32))


func _build_glasses(parent: Node3D, is_boy: bool, mat: Material) -> void:
	var rim_r := 0.016 if is_boy else 0.0125
	for sx_v in [-0.155, 0.155]:
		var sx: float = float(sx_v)
		var side: float = signf(sx)
		var loop_pts: Array[Vector3] = []
		var loop_rads: Array[float] = []
		var segs := 16 if is_boy else 12
		for i in range(segs + 1):
			var a := (float(i) / float(segs)) * TAU
			var ca := cos(a)
			var sa := sin(a)
			var rx := 0.106
			var ry := 0.086
			var px: float
			var py: float
			if is_boy:
				px = sx + signf(ca) * pow(absf(ca), 0.56) * rx
				py = 0.745 + signf(sa) * pow(absf(sa), 0.56) * ry
			else:
				px = sx + ca * rx * 1.02
				py = 0.745 + sa * ry * 1.06
			var pz := 0.448 - absf(px) * 0.18 - absf(py - 0.745) * 0.08
			loop_pts.append(Vector3(px, py, pz))
			loop_rads.append(rim_r)
		_add_swept_tube(parent, loop_pts, loop_rads, mat, 10, false)

		var outer_x := sx + side * 0.102
		var t_pts: Array[Vector3] = [
			Vector3(outer_x, 0.752, 0.415),
			Vector3(side * 0.36, 0.748, 0.28),
			Vector3(side * 0.448, 0.735, 0.06),
		]
		_add_swept_tube(parent, t_pts, [rim_r, rim_r * 0.9, rim_r * 0.8], mat, 8, true)

	_add_swept_tube(
		parent,
		[Vector3(-0.052, 0.762, 0.444), Vector3(0.0, 0.772, 0.452), Vector3(0.052, 0.762, 0.444)],
		[rim_r, rim_r, rim_r],
		mat, 8, false
	)


func _build_all() -> void:
	wax_shader = load(WAX_SHADER_PATH) as Shader
	var is_boy := (role == "boy")

	# A few reusable, slightly curled shell fragments with irregular broken edges.
	for k in 4:
		var chip := CraftMesh.new()
		var outline: Array[Vector3] = []
		for j in (5+k):
			var a := TAU*j / (5.0+k)
			var radius := .024 + .006 * sin(9.8*j + 3.6*k)
			outline.append(Vector3(cos(a)*radius, .004*cos(a*2.+k), sin(a)*radius*.77))
		var down := Vector3.DOWN * .005
		for j in outline.size():
			var a := outline[j]
			var b := outline[(j+1)%outline.size()]
			chip.tri(Vector3.UP*.005,a,b,Color.WHITE,Vector3.UP)
			chip.tri(Vector3.ZERO,a+down,b+down,Color.WHITE,Vector3.DOWN)
			chip.quad(a,b,b+down,a+down,Color.WHITE,(a+b).normalized())
		wax_chips.append(chip.mesh())
	flake_mat_a = StandardMaterial3D.new()
	flake_mat_a.albedo_color = Color(0.98, 0.97, 0.94, 0.86)
	flake_mat_a.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flake_mat_a.roughness = 0.42
	flake_mat_b = StandardMaterial3D.new()
	flake_mat_b.albedo_color = Color(0.95, 0.94, 0.90, 0.78)
	flake_mat_b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flake_mat_b.roughness = 0.50

	# Rich vibrant silicone core palette (unmistakably pops to true warm/pastel colors once white wax peels!)
	var skin_mat := _make_wax_mat(Color(0.99, 0.78, 0.65), 0.26)
	var hair_col := Color(0.26, 0.17, 0.12) if is_boy else Color(0.35, 0.21, 0.14)
	var hair_mat := _make_wax_mat(hair_col, 0.30)

	var body_main_mat: ShaderMaterial
	var body_accent_mat: ShaderMaterial
	if is_boy:
		# Boy: 清透薄荷浅蓝主体 + 奶白领口/下摆 + 翠绿双叶 (high contrast vs white paraffin wax!)
		body_main_mat = _make_wax_mat(Color(0.56, 0.86, 0.84), 0.26)
		body_accent_mat = _make_wax_mat(Color(0.96, 0.93, 0.85), 0.28)
	else:
		body_main_mat = _make_wax_mat(Color(0.42, 0.70, 0.96), 0.26)
		body_accent_mat = _make_wax_mat(Color(0.97, 0.94, 0.87), 0.28)

	_add_loft(self, [
		[0.010, 0.30, 0.28, 0.00],
		[0.080, 0.37, 0.34, 0.00],
		[0.210, 0.40, 0.36, 0.01],
		[0.350, 0.36, 0.33, 0.01],
		[0.460, 0.27, 0.25, 0.00],
		[0.520, 0.21, 0.20, 0.00],
	], body_main_mat, 32, true, true)

	if is_boy:
		_add_loft(self, [
			[0.015, 0.335, 0.315, 0.00],
			[0.090, 0.382, 0.352, 0.00],
		], body_accent_mat, 30, false, false)
		_add_loft(self, [
			[0.420, 0.305, 0.285, 0.005],
			[0.495, 0.265, 0.250, 0.005],
		], body_accent_mat, 28, false, true)
		var leaf_m1 := _make_wax_mat(Color(0.32, 0.80, 0.44), 0.20)
		var leaf_m2 := _make_wax_mat(Color(0.52, 0.88, 0.56), 0.20)
		_build_twin_leaf_emblem(self, Vector3(0.0, 0.295, 0.368), leaf_m1, leaf_m2)
	else:
		_add_sphere(self, Vector3(0.0, 0.26, 0.275), Vector3(0.28, 0.36, 0.20), body_accent_mat, 20, 14)
		_add_loft(self, [
			[0.425, 0.310, 0.290, 0.00],
			[0.495, 0.278, 0.262, -0.01],
		], body_accent_mat, 28, false, true)
		var star_mat := _make_wax_mat(Color(1.0, 0.84, 0.32), 0.16, 0.35)
		_build_star_emblem(self, Vector3(0.0, 0.315, 0.382), star_mat)

	var hand_mat := skin_mat
	var foot_mat := _make_wax_mat(Color(0.48, 0.72, 0.62) if is_boy else Color(0.46, 0.66, 0.90), 0.22)
	for side in [-1.0, 1.0]:
		_add_sphere(self, Vector3(side * 0.37, 0.32, 0.08), Vector3(0.18, 0.16, 0.18), body_main_mat, 18, 12, Vector3(12, 0, -side * 24))
		_add_sphere(self, Vector3(side * 0.42, 0.27, 0.13), Vector3(0.11, 0.10, 0.11), hand_mat, 14, 10)
		_add_sphere(self, Vector3(side * 0.16, 0.052, 0.24), Vector3(0.17, 0.105, 0.19), foot_mat, 16, 10)

	_add_sphere(self, Vector3(0.0, 0.735, 0.0), Vector3(0.91, 0.81, 0.864), skin_mat, 36, 24)
	for side in [-1.0, 1.0]:
		_add_sphere(self, Vector3(side * 0.44, 0.72, -0.02), Vector3(0.12, 0.14, 0.10), skin_mat, 14, 10)

	face_textures["smile"] = _make_expression_texture("smile", not is_boy)
	face_textures["ooh"] = _make_expression_texture("ooh", not is_boy)
	face_textures["squish"] = _make_expression_texture("squish", not is_boy)
	face_mat = _make_wax_mat(Color.WHITE, 0.18, 0.0, 1.0, face_textures["smile"])
	_build_curved_face_patch(self, face_mat)

	_add_sphere(self, Vector3(0.0, 0.81, -0.042), Vector3(0.96, 0.83, 0.91), hair_mat, 32, 22)
	_add_sphere(self, Vector3(0.0, 0.65, -0.20), Vector3(0.86, 0.64, 0.56), hair_mat, 24, 16)

	if is_boy:
		var bang_specs := [
			[-0.27, 0.865, 0.095],
			[-0.14, 0.848, 0.105],
			[0.01, 0.838, 0.108],
			[0.15, 0.848, 0.105],
			[0.27, 0.865, 0.095],
		]
		for bs in bang_specs:
			var bx: float = float(bs[0])
			var tip_y: float = float(bs[1])
			var r_mid: float = float(bs[2])
			var z_arch := sqrt(maxf(0.04, 0.445 * 0.445 - bx * bx))
			var pts: Array[Vector3] = [
				Vector3(bx * 0.72, 1.11, z_arch * 0.35),
				Vector3(bx * 0.90, 1.05, z_arch * 0.76),
				Vector3(bx * 0.98, 0.96, z_arch * 0.96),
				Vector3(bx * 1.00, (0.96 + tip_y) * 0.5, z_arch * 1.00),
				Vector3(bx * 0.98 + signf(bx) * 0.01, tip_y, z_arch * 0.98),
			]
			_add_swept_tube(self, pts, [0.040, r_mid * 0.88, r_mid, r_mid * 0.65, 0.016], hair_mat, 12, true)
		for side in [-1.0, 1.0]:
			_add_swept_tube(
				self,
				[
					Vector3(side * 0.32, 0.98, 0.02),
					Vector3(side * 0.41, 0.88, 0.12),
					Vector3(side * 0.43, 0.76, 0.16),
					Vector3(side * 0.40, 0.65, 0.15),
				],
				[0.042, 0.088, 0.072, 0.020],
				hair_mat, 12, true
			)
		_add_swept_tube(
			self,
			[Vector3(0.0, 1.16, 0.02), Vector3(0.03, 1.22, 0.04), Vector3(0.08, 1.25, 0.06), Vector3(0.14, 1.24, 0.07)],
			[0.030, 0.026, 0.018, 0.008],
			hair_mat, 10, true
		)
		var glass_mat := _make_wax_mat(Color(0.84, 0.92, 0.97), 0.12, 0.12)
		_build_glasses(self, true, glass_mat)
	else:
		var g_specs := [
			[-0.27, 0.858, 0.092],
			[-0.14, 0.842, 0.102],
			[0.00, 0.862, 0.092],
			[0.14, 0.842, 0.102],
			[0.27, 0.858, 0.092],
		]
		for gs in g_specs:
			var gx: float = float(gs[0])
			var g_tip: float = float(gs[1])
			var gr: float = float(gs[2])
			var gz := sqrt(maxf(0.04, 0.445 * 0.445 - gx * gx))
			var gpts: Array[Vector3] = [
				Vector3(gx * 0.72, 1.11, gz * 0.35),
				Vector3(gx * 0.90, 1.05, gz * 0.76),
				Vector3(gx * 0.98, 0.96, gz * 0.96),
				Vector3(gx * 1.00, (0.96 + g_tip) * 0.5, gz * 1.00),
				Vector3(gx*.98+.034*cos(gx*18.),g_tip,gz*.963),
			]
			_add_swept_tube(self, gpts, [0.038, gr * 0.88, gr, gr * 0.64, 0.016], hair_mat, 12, true)
		for side in [-1.0, 1.0]:
			_add_swept_tube(
				self,
				[
					Vector3(side * 0.32, 0.98, 0.02),
					Vector3(side * 0.41, 0.87, 0.13),
					Vector3(side * 0.42, 0.72, 0.18),
					Vector3(side * 0.38, 0.58, 0.18),
				],
				[0.040, 0.084, 0.068, 0.020],
				hair_mat, 12, true
			)

		var petal := _make_wax_mat(Color("ffe0bd"),.34)
		var yolk := _make_wax_mat(Color("f5aa43"),.22)
		var tie_mat := _make_wax_mat(Color(1.0, 0.64, 0.78), 0.18)
		for side in [-1.0, 1.0]:
			_add_sphere(self, Vector3(side * 0.43, 0.57, -0.08), Vector3(0.105, 0.105, 0.105), tie_mat, 14, 10)
			_add_sphere(self, Vector3(side * 0.46, 0.62, -0.04), Vector3(0.075, 0.075, 0.075), tie_mat, 12, 8)
			var center := Vector3(.469*side,.581,.025)
			for k in range(5):
				var a := k*TAU/5.
				_add_sphere(self,center+Vector3(cos(a),sin(a),0)*.046,Vector3(.074,.051,.037),petal,12,8,Vector3(0,0,rad_to_deg(a)))
			_add_sphere(self,center+Vector3.BACK*.022,Vector3(.062,.062,.043),yolk,12,8)
			var t_pts: Array[Vector3] = []
			var t_rads: Array[float] = []
			for ti in range(8):
				var u := float(ti) / 7.0
				var px: float = side * (0.43 + 0.14 * sin(u * 2.2) + 0.03 * u * u)
				var py: float = 0.57 - u * 0.34
				var pz: float = -0.09 - 0.03 * sin(u * PI) + 0.05 * u * u
				t_pts.append(Vector3(px, py, pz))
				t_rads.append(maxf(0.018, 0.045 + 0.082 * sin(pow(u, 0.65) * PI)))
			_add_swept_tube(self, t_pts, t_rads, hair_mat, 16, true)

		var gold_glass := _make_wax_mat(Color(0.92, 0.75, 0.34), 0.18, 0.68)
		_build_glasses(self, false, gold_glass)

	var body := StaticBody3D.new()
	body.set_meta("squishy_toy", self)
	add_child(body)

	var cs_head := CollisionShape3D.new()
	var sh_head := SphereShape3D.new()
	sh_head.radius = 0.465
	cs_head.shape = sh_head
	cs_head.position = Vector3(0.0, 0.74, 0.0)
	body.add_child(cs_head)

	var cs_torso := CollisionShape3D.new()
	var sh_torso := SphereShape3D.new()
	sh_torso.radius = 0.39
	cs_torso.shape = sh_torso
	cs_torso.position = Vector3(0.0, 0.30, 0.02)
	body.add_child(cs_torso)

	if not is_boy:
		for side in [-1.0, 1.0]:
			var cs_bun := CollisionShape3D.new()
			var sh_bun := SphereShape3D.new()
			sh_bun.radius = 0.18
			cs_bun.shape = sh_bun
			cs_bun.position = Vector3(side * 0.50, 0.48, -0.09)
			body.add_child(cs_bun)


## ============================================================================
## Live Deformed Geometry Helpers for Zero-Clipping Toy-to-Toy Soft Collision
## ============================================================================
func get_live_squash_factors() -> Vector2:
	var combined_squash := clampf(table_crush + jiggle_squash + press_squash, -0.12, 0.54)
	var squash_y := clampf(1.0 - combined_squash, 0.44, 1.12)
	var expand_xz := 1.0 / sqrt(squash_y)
	return Vector2(expand_xz, squash_y)


func get_collision_lobes_world() -> Array:
	## Returns [head_lobe, body_lobe] as dicts {center: Vector3, rxz: float, ry: float}
	## matching the exact live deformed visual mesh (including squash/stretch & Girl's twin-tails!).
	var sf := get_live_squash_factors()
	var sc := scale.x
	var rxz_head := (0.50 if role == "boy" else 0.56) * sc * sf.x
	var ry_head := 0.44 * sc * sf.y
	var rxz_body := (0.46 if role == "boy" else 0.56) * sc * sf.x
	var ry_body := 0.34 * sc * sf.y
	return [
		{"center": global_position + Vector3(0.0, 0.77 * sc * sf.y, 0.0), "rxz": rxz_head, "ry": ry_head},
		{"center": global_position + Vector3(0.0, 0.30 * sc * sf.y, 0.0), "rxz": rxz_body, "ry": ry_body},
	]


func apply_soft_contact_from_other(
	contact_world: Vector3,
	inward_dir_world: Vector3,
	strength: float,
	closing_speed: float = 0.0,
	is_vertical_load: bool = false
) -> float:
	## Velocity-scaled soft-body impact & squish deformation when colliding with the other squishy!
	## Returns wax crack delta at the collision contact point.
	var st := clampf(strength, 0.0, 1.35)
	var spd := maxf(0.0, closing_speed)
	if st < 0.03 and spd < 0.15:
		return 0.0

	var local_hit := to_local(contact_world)
	var local_dir := (global_transform.basis.inverse() * inward_dir_world).normalized()
	var spd_k := clampf(spd / 4.0, 0.0, 1.35)

	# Strong velocity-driven jelly wobble & lateral shear (kept plump, never banana-stretched!)
	var shear_imp := (st * 0.22 + spd_k * 0.52)
	jiggle_shear_vel.x += local_dir.x * shear_imp
	jiggle_shear_vel.y += local_dir.z * shear_imp

	var cracked := 0.0
	if is_vertical_load:
		# Vertical drop / stacking weight: higher falling velocity -> progressively MUCH flatter pancake + deep crown dent!
		var target_flat := clampf(0.16 + st * 0.22 + pow(spd_k, 1.15) * 0.34, 0.16, 0.52)
		if spd > 1.25:
			landing_compressing = true
			landing_target_crush = maxf(landing_target_crush, target_flat)
			landing_compress_vel = maxf(landing_compress_vel, 1.2 + spd * 0.65)
			landing_pause = maxf(landing_pause, lerpf(0.14, 0.28, clampf(spd_k, 0.0, 1.0)))
			jiggle_vel += spd * 0.52
		else:
			table_crush = lerpf(table_crush, maxf(table_crush, target_flat), 0.32)

		# Deep broad indentation right where the other squishy presses/bonks onto this toy!
		var slot_v := _select_dent_slot(local_hit, false)
		var sv: Dictionary = dents[slot_v]
		if not sv["active"]:
			sv["pos"] = local_hit
			sv["dir"] = local_dir
			sv["rad"] = 0.50
			sv["depth"] = maxf(float(sv["depth"]), clampf(0.28 + st * 0.36 + spd_k * 0.55, 0.25, 1.12))
			sv["hold_pause"] = lerpf(0.16, 0.28, clampf(spd_k, 0.0, 1.0))

		if spd > 1.65:
			cracked = _damage_zones_near(local_hit, clampf((spd - 1.3) * 0.14, 0.06, 0.42))
	else:
		# Sideways collision: velocity-dominated! Gentle nudge = soft cheek dimple; fast slam = crisp flattened cheek crush!
		var dent_d := clampf(st * 0.25 + pow(spd_k, 1.10) * 0.72, 0.14, 0.96)
		var slot_i := _select_dent_slot(local_hit, false)
		var slot: Dictionary = dents[slot_i]
		if not slot["active"]:
			slot["pos"] = local_hit
			slot["dir"] = local_dir
			slot["rad"] = lerpf(0.36, 0.44, clampf(spd_k, 0.0, 1.0))
			slot["depth"] = maxf(float(slot["depth"]), dent_d)
			slot["hold_pause"] = lerpf(0.12, 0.28, clampf(spd_k, 0.0, 1.0))

		# Fast side impact squishes cheek inward -> subtle plump wobble without distorting head silhouette!
		if spd > 0.55:
			jiggle_vel -= clampf(spd * 0.16, 0.05, 0.55)
			tilt_roll = clampf(tilt_roll - inward_dir_world.x * spd * 0.028, -0.14, 0.14)
		if spd > 1.55:
			cracked = _damage_zones_near(local_hit, clampf((spd - 1.2) * 0.18, 0.08, 0.48))

	if cracked > 0.015:
		var n_fl := clampi(int(roundf(cracked * 22.0)), 1, 6)
		_spawn_wax_flakes(contact_world, -inward_dir_world, n_fl)
	return cracked


func sync_shader_transform() -> void:
	_push_shader_uniforms()


## ============================================================================
## Exact Live Analytical Multi-Ellipsoid Raycaster (Zero Lag, Zero Dead Zones!)
## ============================================================================
func _intersect_ellipsoid(ro: Vector3, rd: Vector3, center: Vector3, radii: Vector3) -> float:
	var inv_r := Vector3(1.0 / radii.x, 1.0 / radii.y, 1.0 / radii.z)
	var o := (ro - center) * inv_r
	var d := rd * inv_r
	var a := d.dot(d)
	var b := 2.0 * o.dot(d)
	var c := o.dot(o) - 1.0
	var disc := b * b - 4.0 * a * c
	if disc < 0.0:
		return -1.0
	var sq := sqrt(disc)
	var t0 := (-b - sq) / (2.0 * a)
	if t0 > 0.001:
		return t0
	var t1 := (-b + sq) / (2.0 * a)
	return t1 if t1 > 0.001 else -1.0


func raycast_world(ro_world: Vector3, rd_world: Vector3) -> Dictionary:
	## Exact ray hit against live position, rotation, scale, AND live squash/stretch deformation!
	if not visible:
		return {}
	var inv_xf := global_transform.affine_inverse()
	var ro_loc := inv_xf * ro_world
	var rd_loc := (inv_xf.basis * rd_world)
	if rd_loc.length_squared() < 1e-8:
		return {}

	# Account for live whole-body squash/stretch so even a flattened pancake is 100% clickable!
	var combined_squash := clampf(table_crush + jiggle_squash + press_squash, -0.12, 0.54)
	var squash_y := clampf(1.0 - combined_squash, 0.44, 1.12)
	var expand_xz := 1.0 / sqrt(squash_y)
	var ro_u := Vector3(ro_loc.x / expand_xz, ro_loc.y / squash_y, ro_loc.z / expand_xz)
	var rd_u := Vector3(rd_loc.x / expand_xz, rd_loc.y / squash_y, rd_loc.z / expand_xz)

	var shapes: Array = [
		[Vector3(0.0, 0.77, -0.02), Vector3(0.52, 0.48, 0.50)],  # Head + hair crown + bangs
		[Vector3(0.0, 0.27, 0.02), Vector3(0.45, 0.34, 0.42)],   # Plump dumpling body + feet
		[Vector3(-0.40, 0.30, 0.10), Vector3(0.17, 0.15, 0.17)], # Left arm
		[Vector3(0.40, 0.30, 0.10), Vector3(0.17, 0.15, 0.17)],  # Right arm
	]
	if role != "boy":
		shapes.append([Vector3(-0.52, 0.44, -0.09), Vector3(0.20, 0.24, 0.20)])
		shapes.append([Vector3(0.52, 0.44, -0.09), Vector3(0.20, 0.24, 0.20)])

	var best_t := 1e9
	var best_c := Vector3.ZERO
	var best_r := Vector3.ONE
	for sh in shapes:
		var c: Vector3 = sh[0]
		var r: Vector3 = sh[1]
		var t_hit := _intersect_ellipsoid(ro_u, rd_u, c, r)
		if t_hit > 0.0 and t_hit < best_t:
			best_t = t_hit
			best_c = c
			best_r = r

	if best_t >= 1e8:
		return {}

	var p_u := ro_u + rd_u * best_t
	var n_u := Vector3(
		(p_u.x - best_c.x) / (best_r.x * best_r.x),
		(p_u.y - best_c.y) / (best_r.y * best_r.y),
		(p_u.z - best_c.z) / (best_r.z * best_r.z)
	).normalized()
	var p_loc := Vector3(p_u.x * expand_xz, p_u.y * squash_y, p_u.z * expand_xz)
	var n_loc := Vector3(n_u.x / expand_xz, n_u.y / squash_y, n_u.z / expand_xz).normalized()
	var hit_world := global_transform * p_loc
	var nrm_world := (global_transform.basis * n_loc).normalized()
	var world_dist := ro_world.distance_to(hit_world)
	return {
		"toy": self,
		"rest": global_transform * p_u,
		"rest_normal": (global_transform.basis * n_u).normalized(),
		"pos": hit_world,
		"normal": nrm_world,
		"dist": world_dist,
	}


## ============================================================================
## Tactile Slow-Rebound Soft-Body & Grab/Lift/Crush API
## ============================================================================
func _select_dent_slot(local_hit: Vector3, is_knead: bool) -> int:
	if is_knead:
		return active_dent_idx
	# Reuse a nearby slot if poking almost the same spot; otherwise pick the shallowest slot
	# so previous deep dents remain visible and slowly rise back up independently!
	var best_near := -1
	var best_near_d := 0.215
	var min_depth_idx := 0
	var min_depth_val := 999.0
	for i in range(DENT_SLOTS):
		var d_info: Dictionary = dents[i]
		var dist: float = (d_info["pos"] as Vector3).distance_to(local_hit)
		if dist < best_near_d:
			best_near_d = dist
			best_near = i
		var dp: float = float(d_info["depth"])
		if dp < min_depth_val:
			min_depth_val = dp
			min_depth_idx = i
	active_dent_idx = best_near if best_near >= 0 else min_depth_idx
	return active_dent_idx


func apply_press_world(hit_world: Vector3, normal_world: Vector3, depth_target: float, crack_power: float, is_knead: bool = false) -> float:
	var local_hit := to_local(hit_world)
	var local_nrm := (global_transform.basis.inverse() * normal_world).normalized()
	var slot_i := _select_dent_slot(local_hit, is_knead)
	var slot: Dictionary = dents[slot_i]

	for i in range(DENT_SLOTS):
		if i != slot_i and dents[i]["active"]:
			dents[i]["active"] = false
			dents[i]["hold_pause"] = 0.16

	slot["active"] = true
	slot["hold_pause"] = 0.18
	if not is_knead:
		slot["pos"] = local_hit
		slot["dir"] = -local_nrm
		slot["depth"] = maxf(float(slot["depth"]), .36)
		pull_origin = local_hit
		pull = Vector3.ZERO
		pull_speed = Vector3.ZERO
		pull_goal = Vector3.ZERO
		press_speed = maxf(press_speed, 1.85)
		press_squash = maxf(press_squash, .032)
		fleck_cd = 0.0

	var softness_bonus := lerpf(1.17, .94, wax_integrity)
	slot["target"] = clampf(depth_target * softness_bonus, 0.12, 1.15)
	slot["rad"] = press_radius

	var pdir: Vector3 = slot["dir"]
	if not is_knead:
		jiggle_shear_vel += Vector2(pdir.x,pdir.z) * .48
	var cracked_amt := _damage_zones_near(local_hit, crack_power)
	if cracked_amt > .008 and fleck_cd <= 0.0:
		fleck_cd = .052
		var n_flakes := clampi(ceili(cracked_amt * 13.0), 2, 9)
		var actual := local_hit
		var sy := 1.0-clampf(press_squash + jiggle_squash + table_crush, -.12, .54)
		actual *= Vector3(1.0 / sqrt(sy), sy, 1.0 / sqrt(sy))
		_spawn_wax_flakes(to_global(actual), normal_world, n_flakes)
	return cracked_amt


func pull_skin(drag_world: Vector3) -> void:
	# A soft limit keeps the finger attached even after the cursor leaves the toy.
	var move := global_transform.basis.inverse() * drag_world
	pull_goal = move * (.89 / (1.0 + move.length() * 1.16))


func _step_finger(dt: float, pressure: float) -> void:
	fleck_cd = maxf(0, fleck_cd - dt)
	var goal := minf(pressure * lerpf(.295, .235, wax_integrity), .32)
	goal *= 1.0 - minf(.48, pull_goal.length() * 1.4)
	# Substeps keep the rebound the same at low and high frame rates.
	var steps := maxi(1, ceili(dt * 120.0))
	var h := dt / steps
	for i in steps:
		press_speed += ((goal-press_squash)*295.0 - press_speed*(23.0 if pressure > 0 else 13.2)) * h
		press_squash = clampf(press_squash + h*press_speed, -.108, .345)
		pull_speed += ((pull_goal-pull)*482.0 - pull_speed*(28.0 if pressure > 0 else 15.0)) * h
		pull = (pull + h*pull_speed).limit_length(.46)


func set_active_hold_target(depth_target: float) -> void:
	if active_dent_idx >= 0 and active_dent_idx < DENT_SLOTS:
		var slot: Dictionary = dents[active_dent_idx]
		if slot["active"]:
			slot["target"] = clampf(depth_target * lerpf(1.17, .94, wax_integrity), 0.12, 1.15)


func get_active_dent_depth() -> float:
	if active_dent_idx >= 0 and active_dent_idx < DENT_SLOTS:
		return float(dents[active_dent_idx]["depth"])
	return 0.0


func release_press() -> float:
	var max_released := 0.0
	for i in range(DENT_SLOTS):
		if dents[i]["active"]:
			max_released = maxf(max_released, float(dents[i]["depth"]))
			dents[i]["active"] = false
			dents[i]["target"] = 0.0
			dents[i]["hold_pause"] = .034
	pull_goal = Vector3.ZERO
	if max_released > 0:
		press_speed = -1.55 * max_released
		jiggle_shear_vel -= Vector2(pull.x,pull.z) * 2.1
	return max_released


func trigger_pat(hit_world: Vector3, normal_world: Vector3) -> float:
	var local_hit := to_local(hit_world)
	var local_nrm := (global_transform.basis.inverse() * normal_world).normalized()
	var slot_i := _select_dent_slot(local_hit, false)
	dents[slot_i]["pos"] = local_hit
	dents[slot_i]["dir"] = -local_nrm
	dents[slot_i]["depth"] = maxf(float(dents[slot_i]["depth"]), 0.28)
	dents[slot_i]["active"] = false
	dents[slot_i]["hold_pause"] = 0.10

	jiggle_squash = clampf(jiggle_squash + 0.14, -0.22, 0.28)
	jiggle_vel = 1.9
	jiggle_shear_vel += Vector2(-local_nrm.x, -local_nrm.z) * 1.1
	var cracked := _damage_zones_near(local_hit, 0.08)
	if cracked > 0.01:
		_spawn_wax_flakes(hit_world, normal_world, clampi(int(cracked * 18.0), 1, 4))
	return cracked


## Space + Left-Click Grab / Lift / Table Press-Down!
func begin_grab(initial_world_target: Vector3) -> void:
	release_press()
	is_grabbed = true
	landing_compressing = false
	landing_pause = 0.0
	grab_target_world = initial_world_target
	vel_world = Vector3.ZERO
	drop_peak_y = maxf(0.0, position.y)


func update_grab(new_world_target: Vector3) -> float:
	## Updates grab target; if pressed down below y=0, squashes against desk & returns bottom wax crack delta!
	grab_target_world = new_world_target
	if grab_target_world.y < -0.04 and crush_crack_cd <= 0.0:
		var down_force := clampf(-grab_target_world.y, 0.0, 0.65)
		if down_force > 0.12:
			crush_crack_cd = 0.14
			var c1 := _damage_zones_near(Vector3(0.0, 0.12, 0.26), down_force * 0.26)
			var c2 := _damage_zones_near(Vector3(0.0, 0.12, -0.26), down_force * 0.26)
			var tot := c1 + c2
			if tot > 0.015:
				for side_a in [0.0, PI * 0.5, PI, PI * 1.5]:
					var dir_out := Vector3(cos(side_a), 0.25, sin(side_a)).normalized()
					_spawn_wax_flakes(global_position + Vector3(cos(side_a) * 0.30, 0.05, sin(side_a) * 0.30), dir_out, 1)
			return tot
	return 0.0


func end_grab() -> float:
	var released_crush := table_crush
	is_grabbed = false
	table_crush_target = 0.0
	drop_peak_y = maxf(0.0, position.y)
	return released_crush


func start_redip_wax() -> void:
	dip_active = true
	dip_t = 0.0
	dip_wave_y = -0.35
	release_press()
	landing_compressing = false
	landing_pause = 0.0
	table_crush = 0.0
	table_crush_target = 0.0
	jiggle_vel -= 0.9
	_clear_flakes_animated()


func _damage_zones_near(local_p: Vector3, power: float) -> float:
	## Continuous 3D angular brush directly onto the 96x48 spherical wax map!
	## Guarantees: (1) pressing ANY pixel peels that exact spot 100% to true silicone color (zero dead gaps!),
	##             (2) strict local angular cutoff (~39 deg) so pressing head NEVER cracks the bottom!
	if dip_active or power <= 0.0 or wax_map_img == null:
		return 0.0
	var hit_dir := (local_p - MAP_CENTER)
	if hit_dir.length_squared() < 1e-6:
		hit_dir = Vector3(0, 0, 1)
	else:
		hit_dir = hit_dir.normalized()

	# Strict 3D cone brush: radius ~0.68 rad
	var cos_cut := .777
	var hit_phi := asin(clampf(hit_dir.y, -1.0, 1.0))
	var y_center := (hit_phi / PI + 0.5) * float(MAP_H)
	var y_span := int(ceilf(0.70 / PI * float(MAP_H))) + 2
	var y0 := maxi(0, int(floorf(y_center)) - y_span)
	var y1 := mini(MAP_H - 1, int(ceilf(y_center)) + y_span)

	var weighted_delta := 0.0
	var changed := false
	for y in range(y0, y1 + 1):
		var row_base := y * MAP_W
		for x in range(MAP_W):
			var idx := row_base + x
			var dp := wax_map_dirs[idx].dot(hit_dir)
			if dp <= cos_cut:
				continue
			# Smooth Gaussian-like bell inside the 39-deg brush cone (1.0 at exact click center -> 0.0 at edge)
			var u := (1.0 - dp) / (1.0 - cos_cut)
			var brush_w := pow(1.0 - u, 1.65)
			var prev := wax_map_vals[idx]
			if prev >= 1.0:
				continue
			var next := clampf(prev + power * brush_w * 2.15, 0.0, 1.0)
			if next > prev + 0.001:
				wax_map_vals[idx] = next
				wax_map_img.set_pixel(x, y, Color(next, 0.0, 0.0, 1.0))
				weighted_delta += (next - prev) * wax_map_weights[idx]
				changed = true

	if changed:
		wax_map_tex.update(wax_map_img)
		var dmg_sum := 0.0
		for i in range(wax_map_vals.size()):
			dmg_sum += wax_map_vals[i] * wax_map_weights[i]
		wax_integrity = clampf(1.0 - (dmg_sum / maxf(wax_map_weight_sum, 0.001)), 0.0, 1.0)
		if wax_integrity <= 0.025 and not has_announced_zero:
			wax_integrity = 0.0
			has_announced_zero = true
			fully_cracked.emit(self)
	# Return scaled delta comparable to previous particle/audio thresholds
	return weighted_delta * (8.0 / maxf(wax_map_weight_sum, .001))


func sample_damage_at_local(local_p: Vector3) -> float:
	var d_dir := (local_p - MAP_CENTER).normalized()
	var u_s := fposmod(atan2(d_dir.x, d_dir.z) / TAU + 0.5, 1.0)
	var v_s := clampf(asin(clampf(d_dir.y, -1.0, 1.0)) / PI + 0.5, 0.0, 0.999)
	var px := clampi(int(u_s * float(MAP_W)), 0, MAP_W - 1)
	var py := clampi(int(v_s * float(MAP_H)), 0, MAP_H - 1)
	return wax_map_vals[py * MAP_W + px]


func _spawn_wax_flakes(hit_world: Vector3, normal_world: Vector3, count: int) -> void:
	var host := flake_container if flake_container != null else get_parent()
	if host == null:
		return
	for _i in range(count):
		var mi := MeshInstance3D.new()
		mi.mesh = wax_chips[_i % wax_chips.size()]
		mi.material_override = flake_mat_a if randf() < 0.6 else flake_mat_b
		var sc := randf_range(0.72, 1.39)
		mi.scale = Vector3(sc * randf_range(0.75, 1.35), randf_range(0.7, 1.2), sc * randf_range(0.75, 1.35))
		var offset := normal_world * 0.03 + Vector3(randf_range(-0.07, 0.07), randf_range(-0.04, 0.06), randf_range(-0.07, 0.07))
		mi.position = hit_world + offset
		mi.rotation_degrees = Vector3(randf_range(0, 360), randf_range(0, 360), randf_range(0, 360))
		host.add_child(mi)

		var vel := normal_world * randf_range(0.42, 1.10) + Vector3(randf_range(-0.52, 0.52), randf_range(0.40, 0.98), randf_range(-0.52, 0.52))
		flakes.append({
			"node": mi,
			"vel": vel,
			"ang_vel": Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)),
			"settled": false,
		})

	while flakes.size() > 120:
		var old: Dictionary = flakes.pop_front()
		var old_n: Node3D = old["node"]
		if is_instance_valid(old_n):
			old_n.queue_free()


func _clear_flakes_animated() -> void:
	for fl in flakes:
		var fn: Node3D = fl["node"]
		if is_instance_valid(fn):
			var tw := create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tw.tween_property(fn, "scale", Vector3.ZERO, 0.24)
			tw.tween_callback(fn.queue_free)
	flakes.clear()


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if crush_crack_cd > 0.0:
		crush_crack_cd = maxf(0.0, crush_crack_cd - dt)
	if contact_sfx_cd > 0.0:
		contact_sfx_cd = maxf(0.0, contact_sfx_cd - dt)

	# 1. Re-dip warm wax coating wave
	if dip_active:
		dip_t += dt
		var u := clampf(dip_t / 0.85, 0.0, 1.0)
		var ease_u := 1.0 - pow(1.0 - u, 3.0)
		dip_wave_y = lerpf(-0.25, 1.48, ease_u)
		if dip_t >= 0.92:
			dip_active = false
			_init_zones_and_dents()

	# 2. Grab / Lift / Progressive Height-Based Drop Compression Physics!
	toy_yaw = lerpf(toy_yaw, toy_yaw_target, minf(1.0, dt * 11.0))
	toy_pitch = lerpf(toy_pitch, toy_pitch_target, minf(1.0, dt * 11.0))

	if is_grabbed:
		var desired_x := clampf(grab_target_world.x, -1.35, 1.35)
		var desired_z := clampf(grab_target_world.z, -0.75, 0.75)
		var desired_y := clampf(grab_target_world.y, 0.0, 1.18)
		var next_pos := Vector3(
			lerpf(position.x, desired_x, minf(1.0, dt * 15.0)),
			lerpf(position.y, desired_y, minf(1.0, dt * 15.0)),
			lerpf(position.z, desired_z, minf(1.0, dt * 15.0))
		)
		var inst_vel := (next_pos - position) / maxf(dt, 0.001)
		var accel := (inst_vel - vel_world) / maxf(dt, 0.001)
		vel_world = vel_world.lerp(inst_vel, minf(1.0, dt * 14.0))
		position = next_pos
		drop_peak_y = maxf(drop_peak_y, position.y)

		var local_vel := global_transform.basis.inverse() * vel_world
		var local_acc := global_transform.basis.inverse() * accel
		jiggle_shear_vel.x -= clampf(local_acc.x * 0.045, -1.8, 1.8) * dt * 14.0
		jiggle_shear_vel.y -= clampf(local_acc.z * 0.045, -1.8, 1.8) * dt * 14.0
		tilt_roll = lerpf(tilt_roll, clampf(-vel_world.x * 0.085, -0.26, 0.26), minf(1.0, dt * 10.0))

		if grab_target_world.y < 0.0:
			# Pressed down onto desk -> flatten smoothly into a chubby mochi pancake!
			table_crush_target = clampf(-grab_target_world.y * 0.78, 0.0, 0.48)
			table_crush = lerpf(table_crush, table_crush_target, minf(1.0, dt * 11.0))
		else:
			# Lifted up -> slight vertical gravity sag/stretch proportional to lift & upward velocity!
			table_crush_target = -clampf(position.y * 0.07 + local_vel.y * 0.035, -0.05, 0.14)
			table_crush = lerpf(table_crush, table_crush_target, minf(1.0, dt * 8.0))
	else:
		tilt_roll = lerpf(tilt_roll, 0.0, minf(1.0, dt * 8.0))
		if (position.y > 0.001 or vel_world.y > 0.01) and not supported_by_other:
			# Airborne freefall under real gravity (slight stretch while falling fast!)
			vel_world.y -= 13.8 * dt
			vel_world.x = lerpf(vel_world.x, 0.0, minf(1.0, dt * 2.2))
			vel_world.z = lerpf(vel_world.z, 0.0, minf(1.0, dt * 2.2))
			position += vel_world * dt
			position.x = clampf(position.x, -1.35, 1.35)
			position.z = clampf(position.z, -0.75, 0.75)
			drop_peak_y = maxf(drop_peak_y, position.y)
			# Subtle aerodynamic vertical stretch during fall
			table_crush = lerpf(table_crush, -clampf(absf(vel_world.y) * 0.018, 0.0, 0.08), minf(1.0, dt * 10.0))

			if position.y <= 0.0:
				var impact_spd := absf(vel_world.y)
				position.y = 0.0
				vel_world = Vector3.ZERO
				# DO NOT teleport table_crush! Begin PROGRESSIVE downward viscous compression!
				# Higher drop height H -> larger impact_spd -> dramatically flatter peak compression!
				var height_norm := clampf(drop_peak_y / 1.05, 0.0, 1.15)
				var spd_norm := clampf(impact_spd / 5.4, 0.0, 1.15)
				var energy_k := clampf(0.55 * height_norm + 0.45 * spd_norm, 0.05, 1.12)
				landing_target_crush = clampf(pow(energy_k, 1.08) * 0.50, 0.06, 0.52)
				landing_compress_vel = clampf(0.95 + impact_spd * 0.52, 0.95, 3.6)
				landing_compressing = true
				landing_impact_spd = impact_spd
				landing_pause = lerpf(0.10, 0.24, landing_target_crush / 0.52)
				drop_peak_y = 0.0
				# Play initial soft cushion contact sound immediately on touch!
				landed_on_desk.emit(self, impact_spd, 0.0)
		else:
			if not supported_by_other:
				position.y = 0.0
				vel_world.y = 0.0
			vel_world.x = lerpf(vel_world.x, 0.0, minf(1.0, dt * 8.0))
			vel_world.z = lerpf(vel_world.z, 0.0, minf(1.0, dt * 8.0))
			position.x = clampf(position.x + vel_world.x * dt, -1.35, 1.35)
			position.z = clampf(position.z + vel_world.z * dt, -0.75, 0.75)
			if landing_compressing:
				# Smooth progressive downward compression as the upper squishy mass decelerates into the desk!
				var remain := maxf(0.0, landing_target_crush - table_crush)
				var step_down := maxf(0.28, remain * 8.5 + landing_compress_vel * 0.35) * dt
				table_crush = minf(landing_target_crush, table_crush + step_down)
				landing_compress_vel = maxf(0.0, landing_compress_vel - dt * 12.0)
				if table_crush >= landing_target_crush - 0.004:
					table_crush = landing_target_crush
					landing_compressing = false
					# Crack bottom wax right at peak compression when dropped from significant height!
					if landing_impact_spd > 1.7:
						var pwr := clampf((landing_impact_spd - 1.3) * 0.085, 0.04, 0.32)
						var lc := _damage_zones_near(Vector3(0.0, 0.12, 0.24), pwr)
						lc += _damage_zones_near(Vector3(0.0, 0.12, -0.24), pwr)
						if lc > 0.015:
							for a_f in [0.0, PI * 0.5, PI, PI * 1.5]:
								_spawn_wax_flakes(global_position + Vector3(cos(a_f) * 0.32, 0.05, sin(a_f) * 0.32), Vector3(cos(a_f), 0.35, sin(a_f)).normalized(), 1)
							landed_on_desk.emit(self, landing_impact_spd, lc)
			elif landing_pause > 0.0:
				# Heavy memory-foam dwell at maximum flatness before slowly rising!
				landing_pause = maxf(0.0, landing_pause - dt)
			elif table_crush > 0.001:
				# True 3-4s slow-rebound viscoelastic recovery back to plump dumpling shape!
				var tc_rate := lerpf(0.24, 0.36, wax_integrity)
				table_crush = move_toward(table_crush, 0.0, (0.042 + table_crush * tc_rate) * dt)
			elif table_crush < -0.001:
				table_crush = move_toward(table_crush, 0.0, 0.45 * dt)
			else:
				table_crush = 0.0

	rotation = Vector3(toy_pitch, toy_yaw, tilt_roll)

	# 3. True Slow-Rising Memory-Foam Dent Physics (3.0s ~ 4.2s lazy puff-up, ZERO fast snap!)
	var max_dent := 0.0
	var pressure := 0.0
	for i in range(DENT_SLOTS):
		var d_slot: Dictionary = dents[i]
		var dp: float = float(d_slot["depth"])
		if d_slot["active"]:
			var tgt: float = float(d_slot["target"])
			dp = lerpf(dp, tgt, 1.0-exp(-dt * 26.0))
			pressure = maxf(pressure, dp)
			d_slot["depth"] = dp
		elif dp > 0.0005:
			var hp: float = float(d_slot["hold_pause"])
			if hp > 0.0:
				# Brief memory-foam hold dwell right after lifting finger!
				d_slot["hold_pause"] = maxf(0.0, hp - dt)
			else:
				# Most of the dent springs back quickly, leaving a shallow memory print.
				var release_rate := 8.2 if dp > .205 else lerpf(1.24, 2.6, wax_integrity)
				dp = maxf(0.0, dp * exp(-release_rate*dt) - .05*dt)
				d_slot["depth"] = dp
		else:
			d_slot["depth"] = 0.0
		max_dent = maxf(max_dent, float(d_slot["depth"]))

	_step_finger(dt, pressure)

	# 4. Gentle whole-body Q-jiggle overlay (for pats & drop landings)
	var j_k := lerpf(42.0, 68.0, wax_integrity)
	var j_d := lerpf(6.5, 9.2, wax_integrity)
	jiggle_vel += (-j_k * jiggle_squash - j_d * jiggle_vel) * dt
	jiggle_squash = clampf(jiggle_squash + jiggle_vel * dt, -0.08, 0.26)

	var s_acc := -j_k * 0.65 * jiggle_shear - j_d * 0.85 * jiggle_shear_vel
	jiggle_shear_vel += s_acc * dt
	jiggle_shear += jiggle_shear_vel * dt
	if jiggle_shear.length() > 0.18:
		jiggle_shear = jiggle_shear.normalized() * 0.18

	# 5. Cute facial expression follows slow-rising dent & table-crush smoothly!
	var total_strain := maxf(max_dent, table_crush * 1.45)
	var want_expr := "smile"
	if total_strain > 0.42 or jiggle_squash > 0.16:
		want_expr = "squish"
	elif total_strain > 0.15 or absf(jiggle_squash) > 0.07:
		want_expr = "ooh"
	if want_expr != current_expr and face_mat != null:
		current_expr = want_expr
		face_mat.set_shader_parameter("core_tex", face_textures[current_expr])

	# 6. Tumbling 3D paraffin wax flakes settling onto desk mat (y = 0.014)
	for fl in flakes:
		if fl["settled"]:
			continue
		var fn: Node3D = fl["node"]
		if not is_instance_valid(fn):
			fl["settled"] = true
			continue
		var v: Vector3 = fl["vel"]
		v.y -= 5.8 * dt
		fn.position += v * dt
		var av: Vector3 = fl["ang_vel"]
		fn.rotation += av * dt
		if fn.position.y <= 0.014:
			fn.position.y = 0.014
			if absf(v.y) > 0.42:
				v.y = -v.y * 0.28
				v.x *= 0.52
				v.z *= 0.52
				av *= 0.45
			else:
				v = Vector3.ZERO
				fn.rotation.x = 0.0
				fn.rotation.z = 0.0
				fl["settled"] = true
		fl["vel"] = v
		fl["ang_vel"] = av

	_push_shader_uniforms()


func _push_shader_uniforms() -> void:
	var inv_xf := global_transform.affine_inverse()
	var dp_arr: Array[Vector4] = []
	var dr_arr: Array[Vector4] = []
	for s in range(DENT_SLOTS):
		var d_s: Dictionary = dents[s]
		var p: Vector3 = d_s["pos"]
		var dr: Vector3 = d_s["dir"]
		dp_arr.append(Vector4(p.x, p.y, p.z, float(d_s["depth"])))
		dr_arr.append(Vector4(dr.x, dr.y, dr.z, float(d_s["rad"])))

	var combined_squash := clampf(table_crush + jiggle_squash + press_squash, -0.12, 0.54)
	var airborne_flag := 1.0 if position.y > 0.03 else 0.0

	for sm in all_mats:
		sm.set_shader_parameter("toy_inv_xform", inv_xf)
		sm.set_shader_parameter("dent_pos_depth", dp_arr)
		sm.set_shader_parameter("dent_dir_rad", dr_arr)
		sm.set_shader_parameter("jiggle_squash", combined_squash)
		sm.set_shader_parameter("jiggle_shear", jiggle_shear)
		sm.set_shader_parameter("pull_origin", pull_origin)
		sm.set_shader_parameter("pull", pull)
		sm.set_shader_parameter("is_airborne", airborne_flag)
		sm.set_shader_parameter("dip_active", 1.0 if dip_active else 0.0)
		sm.set_shader_parameter("dip_wave_y", dip_wave_y)
