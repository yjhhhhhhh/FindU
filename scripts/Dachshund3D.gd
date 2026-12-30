extends Node3D
class_name Dachshund3D

## Studio-sculpted 3D Q-Chibi Dachshund ("小腊肠") powered by a single continuous
## Catmull-Clark subdivided & skinned Skeleton3D rig (assets/dachshund.glb),
## faithfully aligned to the 3-view turnaround sheet with autonomous patrol / nap /
## follow / 3-trick pet / fetch-ball AI, eye blinking, ear flop, and swinging gold tag!

signal ball_picked_up
signal fetched_ball_returned

const GLB_RES_PATH := "res://assets/dachshund.glb"

var root_pivot: Node3D
var model_root: Node3D
var skeleton: Skeleton3D
var mouth_ball_node: MeshInstance3D
var lid_l_node: MeshInstance3D
var lid_r_node: MeshInstance3D
var tongue_node: MeshInstance3D

# Cached Skeleton3D bone indices
var _b_root: int = -1
var _b_spine: int = -1
var _b_chest: int = -1
var _b_neck: int = -1
var _b_head: int = -1
var _b_ear_l: int = -1
var _b_ear_r: int = -1
var _b_tag: int = -1
var _b_fl: int = -1
var _b_fl_paw: int = -1
var _b_fr: int = -1
var _b_fr_paw: int = -1
var _b_pelvis: int = -1
var _b_bl: int = -1
var _b_bl_hock: int = -1
var _b_br: int = -1
var _b_br_hock: int = -1
var _b_tail1: int = -1
var _b_tail2: int = -1

# Smoothed bone pose state
var _cur_root_pos: Vector3 = Vector3.ZERO
var _cur_root_rot: Vector3 = Vector3.ZERO
var _cur_spine_rot: Vector3 = Vector3.ZERO
var _cur_chest_rot: Vector3 = Vector3.ZERO
var _cur_neck_rot: Vector3 = Vector3.ZERO
var _cur_head_rot: Vector3 = Vector3.ZERO
var _cur_pelvis_rot: Vector3 = Vector3.ZERO
var _cur_leg_rot: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _cur_paw_rot: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]

var ai_state: String = "patrol" # patrol | nap | follow | pet_happy | fetch_chase | fetch_return
var state_timer: float = 0.0
var walk_phase: float = 0.0
var wag_phase: float = 0.0
var step_sfx_cd: float = 0.0
var clock: float = 0.0
var cur_speed: float = 0.0
var portrait_direction := Vector3.ZERO
var _look_at_owner := Vector2.ZERO
var _blink_cd: float = 3.4
var _blink_t: float = 0.0

var target_pos: Vector3 = Vector3.ZERO
var waypoints: Array[Vector3] = []
var nap_spots: Array[Vector3] = []
var bowl_pos: Vector3 = Vector3.ZERO
var fetch_ball_ref: Node3D = null
var move_resolver: Callable = Callable()

var floating_hearts: Array[Dictionary] = []
var sleep_z_nodes: Array[Dictionary] = []
var happy_trick_idx: int = 0
var _pet_count: int = 0
var _z_spawn_cd: float = 0.0


static func create() -> Dachshund3D:
	var d := Dachshund3D.new()
	d._build_rigged_model()
	return d


func setup_home_ai(p_waypoints: Array[Vector3], p_nap_spots: Array[Vector3], p_bowl_pos: Vector3, p_resolver: Callable) -> void:
	waypoints = p_waypoints
	nap_spots = p_nap_spots
	bowl_pos = p_bowl_pos
	move_resolver = p_resolver
	_pick_next_patrol_target()


func _mat(col: Color, rough: float = 0.72, metal: float = 0.0, emit_col: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.45 if rough < 0.30 else 0.16
	if rough >= 0.65:
		m.rim_enabled = true
		m.rim = 0.18
		m.rim_tint = 0.38
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m


func _build_rigged_model() -> void:
	root_pivot = Node3D.new()
	add_child(root_pivot)

	var packed := load(GLB_RES_PATH) as PackedScene
	if packed != null:
		model_root = packed.instantiate()
	else:
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(GLB_RES_PATH), st) == OK:
			model_root = doc.generate_scene(st)

	if model_root == null:
		push_error("Dachshund3D: failed to load " + GLB_RES_PATH)
		return

	root_pivot.add_child(model_root)
	skeleton = _find_skeleton(model_root)
	lid_l_node = _find_mesh(model_root, "LidL")
	lid_r_node = _find_mesh(model_root, "LidR")
	tongue_node = _find_mesh(model_root, "TongueMesh")
	if lid_l_node:
		lid_l_node.visible = false
	if lid_r_node:
		lid_r_node.visible = false
	if tongue_node:
		tongue_node.visible = true

	# Configure native PBR DIFFUSE_LAMBERT_WRAP on BodyFur so gl_compatibility IBL + 1/PI light balance keep true hazelnut-tan tones
	var body_mi := _find_mesh(model_root, "BodyFur")
	if body_mi and body_mi.mesh and body_mi.mesh.get_surface_count() > 0:
		var surf_mat := body_mi.mesh.surface_get_material(0)
		if surf_mat is StandardMaterial3D:
			var stm := (surf_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
			stm.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
			stm.roughness = 0.78
			stm.metallic_specular = 0.10
			stm.rim_enabled = true
			stm.rim = 0.12
			stm.rim_tint = 0.25
			stm.backlight_enabled = true
			stm.backlight = Color(0.28, 0.24, 0.22)
			# Neutral self-bounce multiplied by albedo_texture keeps twilight shadows warm caramel without red skew
			if stm.albedo_texture != null:
				stm.emission_enabled = true
				stm.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				stm.emission_texture = stm.albedo_texture
				stm.emission = Color(0.27, 0.26, 0.255)
				stm.emission_energy_multiplier = 1.0
			body_mi.material_override = stm

	# Subtle warm interior bounce on eyes, tongue & gold tag so they stay lively in dim home rooms
	for eye_name in ["EyeL", "EyeR"]:
		var emi := _find_mesh(model_root, eye_name)
		if emi and emi.mesh and emi.mesh.get_surface_count() > 0:
			var em := emi.mesh.surface_get_material(0)
			if em is StandardMaterial3D:
				var es := (em as StandardMaterial3D).duplicate() as StandardMaterial3D
				es.emission_enabled = true
				es.emission = Color(1.0, 0.99, 0.98)
				es.emission_energy_multiplier = 0.88
				es.roughness = 0.34
				es.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				es.emission_texture = es.albedo_texture
				emi.material_override = es
	if tongue_node and tongue_node.mesh and tongue_node.mesh.get_surface_count() > 0:
		var tm := tongue_node.mesh.surface_get_material(0)
		if tm is StandardMaterial3D:
			var ts := (tm as StandardMaterial3D).duplicate() as StandardMaterial3D
			ts.emission_enabled = true
			ts.emission = Color(0.92, 0.44, 0.54)
			ts.emission_energy_multiplier = 0.065
			ts.roughness = 0.54
			tongue_node.material_override = ts

	var nose := _find_mesh(model_root, "WetNose")
	if nose:
		nose.material_override = _mat(Color("4a3938"), 0.42, 0.0, Color("271a19"), 0.27)

	if skeleton:
		_b_root = skeleton.find_bone("Root")
		_b_spine = skeleton.find_bone("Spine")
		_b_chest = skeleton.find_bone("Chest")
		_b_neck = skeleton.find_bone("Neck")
		_b_head = skeleton.find_bone("Head")
		_b_ear_l = skeleton.find_bone("EarL")
		_b_ear_r = skeleton.find_bone("EarR")
		_b_tag = skeleton.find_bone("CollarTag")
		_b_fl = skeleton.find_bone("FrontLegL")
		_b_fl_paw = skeleton.find_bone("FrontPawL")
		_b_fr = skeleton.find_bone("FrontLegR")
		_b_fr_paw = skeleton.find_bone("FrontPawR")
		_b_pelvis = skeleton.find_bone("Pelvis")
		_b_bl = skeleton.find_bone("HindLegL")
		_b_bl_hock = skeleton.find_bone("HindHockL")
		_b_br = skeleton.find_bone("HindLegR")
		_b_br_hock = skeleton.find_bone("HindHockR")
		_b_tail1 = skeleton.find_bone("Tail1")
		_b_tail2 = skeleton.find_bone("Tail2")

		# Update the held ball only during fetch, after posing the head.
		mouth_ball_node = MeshInstance3D.new()
		var mbm := SphereMesh.new()
		mbm.radius = 0.088; mbm.height = 0.176
		mouth_ball_node.mesh = mbm
		mouth_ball_node.material_override = _mat(Color(0.94, 0.24, 0.28), 0.28, 0.05, Color(0.94, 0.20, 0.25), 0.22)
		mouth_ball_node.visible = false
		skeleton.add_child(mouth_ball_node)


func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r:
			return r
	return null


func _find_mesh(n: Node, target_name: String) -> MeshInstance3D:
	if n is MeshInstance3D and n.name == target_name:
		return n as MeshInstance3D
	for c in n.get_children():
		var r := _find_mesh(c, target_name)
		if r:
			return r
	return null


# ==============================================================================
# INTERACTION TRIGGERS (PETTING, SUMMONING, FETCHING RED BALL)
# ==============================================================================
func trigger_pet() -> void:
	if ai_state == "fetch_return":
		_drop_ball()
	ai_state = "pet_happy"
	state_timer = 2.6
	happy_trick_idx = _pet_count % 3
	_pet_count += 1
	SoundFX.play("dog_happy", -5.5, 1.0 + float(happy_trick_idx) * 0.08)
	_spawn_hearts(5 + happy_trick_idx)


func get_last_pet_trick() -> int:
	return happy_trick_idx


func _make_sleep_z_mesh() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bars := [
		[Vector3(-0.045, 0.055, 0), Vector3(0.045, 0.055, 0), Vector3(0.045, 0.032, 0), Vector3(-0.045, 0.032, 0)],
		[Vector3(-0.045, -0.032, 0), Vector3(0.045, -0.032, 0), Vector3(0.045, -0.055, 0), Vector3(-0.045, -0.055, 0)],
		[Vector3(0.018, 0.035, 0), Vector3(0.045, 0.035, 0), Vector3(-0.018, -0.035, 0), Vector3(-0.045, -0.035, 0)],
	]
	for b in bars:
		var zf := Vector3(0, 0, 0.012)
		var zb := Vector3(0, 0, -0.012)
		st.add_vertex(b[0] + zf); st.add_vertex(b[1] + zf); st.add_vertex(b[2] + zf)
		st.add_vertex(b[0] + zf); st.add_vertex(b[2] + zf); st.add_vertex(b[3] + zf)
		st.add_vertex(b[0] + zb); st.add_vertex(b[2] + zb); st.add_vertex(b[1] + zb)
		st.add_vertex(b[0] + zb); st.add_vertex(b[3] + zb); st.add_vertex(b[2] + zb)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat(Color(1.0, 0.94, 0.72), 0.25, 0.0, Color(1.0, 0.88, 0.56), 1.15)
	return mi


func _drop_ball() -> void:
	if mouth_ball_node:
		mouth_ball_node.visible = false
	if is_instance_valid(fetch_ball_ref):
		fetch_ball_ref.position = position + Vector3(sin(rotation.y),0,cos(rotation.y)) * .54 + Vector3.UP * .14
		fetch_ball_ref.visible = true
	fetch_ball_ref = null


func command_fetch_ball(ball_node: Node3D) -> void:
	fetch_ball_ref = ball_node
	ai_state = "fetch_chase"
	state_timer = 10.0
	if mouth_ball_node:
		mouth_ball_node.visible = false
	SoundFX.play("dog_bark", -6.5)


func summon_to(world_pos: Vector3) -> void:
	if ai_state == "fetch_return":
		_drop_ball()
	ai_state = "follow"
	target_pos = world_pos
	state_timer = 6.5
	SoundFX.play("dog_bark", -7.5)


func _spawn_hearts(count: int) -> void:
	for i in range(count):
		var hm := _make_heart_mesh(Color(1.0, 0.42, 0.64) if i % 2 == 0 else Color(1.0, 0.72, 0.84))
		hm.position = Vector3(randf_range(-0.28, 0.28), 0.72 + float(i) * 0.08, randf_range(-0.18, 0.28))
		add_child(hm)
		floating_hearts.append({"node": hm, "age": 0.0, "life": 1.35 + randf_range(0.0, 0.45), "vx": randf_range(-0.22, 0.22)})


func _make_heart_mesh(col: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	for i in range(16):
		var a := float(i) / 16.0 * TAU
		var hx := 16.0 * pow(sin(a), 3.0) * 0.0085
		var hy := (13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) * 0.0085
		pts.append(Vector3(hx, hy, 0.0))
	var cf := Vector3(0.0, 0.01, 0.036)
	var cb := Vector3(0.0, 0.01, -0.036)
	for i in range(pts.size()):
		var nx := (i + 1) % pts.size()
		st.add_vertex(cf); st.add_vertex(pts[nx]); st.add_vertex(pts[i])
		st.add_vertex(cb); st.add_vertex(pts[i]); st.add_vertex(pts[nx])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat(col, 0.25, 0.0, col, 1.3)
	return mi


func _pick_next_patrol_target() -> void:
	if waypoints.is_empty():
		target_pos = position
		return
	var r := randf()
	if r < 0.26 and not nap_spots.is_empty():
		target_pos = nap_spots[randi() % nap_spots.size()]
		ai_state = "patrol"
		state_timer = 8.5
	elif r < 0.42 and bowl_pos != Vector3.ZERO:
		target_pos = bowl_pos + Vector3(randf_range(-0.45, 0.45), 0.0, randf_range(-0.45, 0.45))
		ai_state = "patrol"
		state_timer = 7.5
	else:
		target_pos = waypoints[randi() % waypoints.size()]
		ai_state = "patrol"
		state_timer = 9.0


# ==============================================================================
# AUTONOMOUS HOME AI + SKELETAL RIG ANIMATION UPDATE
# ==============================================================================
func update_dog(dt: float, player_pos: Vector3, partner_pos: Vector3) -> void:
	clock += dt

	# Animate floating 3D pink hearts above the dog
	for i in range(floating_hearts.size() - 1, -1, -1):
		var h: Dictionary = floating_hearts[i]
		var hn: MeshInstance3D = h["node"]
		if not is_instance_valid(hn):
			floating_hearts.remove_at(i)
			continue
		h["age"] += dt
		var u := float(h["age"]) / float(h["life"])
		if u >= 1.0:
			hn.queue_free()
			floating_hearts.remove_at(i)
			continue
		hn.position.y += 0.65 * dt
		hn.position.x += float(h["vx"]) * dt
		hn.rotation.y += 2.2 * dt
		hn.scale = Vector3.ONE * sin(u * PI) * 1.15

	# Float gentle "Zzz" puffs while napping!
	if ai_state == "nap":
		_z_spawn_cd -= dt
		if _z_spawn_cd <= 0.0 and sleep_z_nodes.size() < 3:
			_z_spawn_cd = 0.68
			var zm := _make_sleep_z_mesh()
			zm.position = Vector3(randf_range(-0.08, 0.08), 0.56, 0.36)
			add_child(zm)
			sleep_z_nodes.append({"node": zm, "age": 0.0, "life": 1.65})
	else:
		_z_spawn_cd = 0.0
	for i in range(sleep_z_nodes.size() - 1, -1, -1):
		var zn_d: Dictionary = sleep_z_nodes[i]
		var zn: MeshInstance3D = zn_d["node"]
		if not is_instance_valid(zn):
			sleep_z_nodes.remove_at(i)
			continue
		zn_d["age"] += dt
		var zu := float(zn_d["age"]) / float(zn_d["life"])
		if zu >= 1.0:
			zn.queue_free()
			sleep_z_nodes.remove_at(i)
			continue
		zn.position.y += 0.34 * dt
		zn.position.x += sin(clock * 2.5 + zu * 4.0) * 0.10 * dt
		zn.scale = Vector3.ONE * (0.65 + zu * 0.55) * sin(zu * PI)

	var move_dir := Vector3.ZERO
	var desired_spd := 0.0

	match ai_state:
		"pet_happy":
			state_timer -= dt
			var to_p := player_pos - position
			to_p.y = 0.0
			if to_p.length() > 0.05:
				rotation.y = lerp_angle(rotation.y, atan2(to_p.x, to_p.z), minf(1.0, dt * 10.0))
			if state_timer <= 0.0:
				_pick_next_patrol_target()

		"fetch_chase":
			state_timer -= dt
			if state_timer <= 0.0 or not is_instance_valid(fetch_ball_ref):
				_pick_next_patrol_target()
			else:
				var diff := fetch_ball_ref.position - position
				diff.y = 0.0
				if diff.length() < 0.58:
					fetch_ball_ref.visible = false
					ball_picked_up.emit()
					if mouth_ball_node:
						mouth_ball_node.visible = true
					ai_state = "fetch_return"
					state_timer = 10.0
					SoundFX.play("dog_happy", -7.0)
				else:
					move_dir = diff.normalized()
					desired_spd = 4.15

		"fetch_return":
			state_timer -= dt
			var to_p := player_pos - position
			to_p.y = 0.0
			if to_p.length() < 1.15:
				_drop_ball()
				ai_state = "pet_happy"
				state_timer = 1.9
				SoundFX.play("dog_bark", -6.5)
				_spawn_hearts(4)
				fetched_ball_returned.emit()
			elif state_timer <= 0.0:
				_drop_ball()
				_pick_next_patrol_target()
			else:
				move_dir = to_p.normalized()
				desired_spd = 3.65

		"follow":
			state_timer -= dt
			var diff := player_pos - position
			diff.y = 0.0
			if diff.length() > .1 and diff.length() <= 1.55:
				rotation.y = lerp_angle(rotation.y, atan2(diff.x, diff.z), minf(1.0, dt * 6.0))
			if diff.length() > 1.55:
				move_dir = diff.normalized()
				desired_spd = 3.15
			if state_timer <= 0.0:
				_pick_next_patrol_target()

		"nap":
			state_timer -= dt
			if state_timer <= 0.0:
				_pick_next_patrol_target()

		"patrol":
			state_timer -= dt
			var diff := target_pos - position
			diff.y = 0.0
			if diff.length() < 0.55 or state_timer <= 0.0:
				var near_nap := false
				for ns in nap_spots:
					if position.distance_to(ns) < 1.35:
						near_nap = true
						break
				if near_nap and randf() < 0.65:
					ai_state = "nap"
					state_timer = randf_range(4.2, 7.5)
				elif randf() < 0.25:
					target_pos = partner_pos + Vector3(randf_range(-0.9, 0.9), 0.0, randf_range(-0.9, 0.9))
					state_timer = 5.5
				else:
					_pick_next_patrol_target()
			else:
				move_dir = diff.normalized()
				desired_spd = 2.05

	cur_speed = lerpf(cur_speed, desired_spd, minf(1.0, dt * 8.5))
	if cur_speed > 0.06 and move_dir.length_squared() > 0.001:
		var cand := position + move_dir * cur_speed * dt
		if move_resolver.is_valid():
			cand = move_resolver.call(position, cand, 0.36)
		var actual_move := cand - position
		actual_move.y = 0.0
		position = cand
		if actual_move.length() > 0.001:
			rotation.y = lerp_angle(rotation.y, atan2(actual_move.x, actual_move.z), minf(1.0, dt * 11.0))
		elif ai_state == "patrol":
			state_timer -= dt * 3.0

	# Idle dogs track a nearby face. A small roll follows the turn of the head.
	var aim := portrait_direction if not portrait_direction.is_zero_approx() else player_pos - position
	var offset := aim.rotated(Vector3.UP, -rotation.y)
	var gaze := Vector2.ZERO
	if offset.length() > .05 and (ai_state in ["follow","pet_happy"] or (ai_state == "patrol" and offset.z > 0.0 and offset.length() < 2.8)):
		gaze = Vector2(clampf(atan2(offset.x, offset.z), -0.55, 0.55), -.337 if not portrait_direction.is_zero_approx() else -.23)
	_look_at_owner = _look_at_owner.lerp(gaze, 1.0 - exp(-dt * 7.0))
	_animate_skeleton(dt)


func _euler_quat(deg_or_rad: Vector3) -> Quaternion:
	return Quaternion.from_euler(deg_or_rad)


func _set_bone_rot(bone_idx: int, euler_rad: Vector3) -> void:
	if bone_idx >= 0 and skeleton:
		skeleton.set_bone_pose_rotation(bone_idx, Quaternion.from_euler(euler_rad))


func _animate_skeleton(dt: float) -> void:
	if skeleton == null:
		return

	var is_nap := (ai_state == "nap")
	var is_happy := (ai_state == "pet_happy")
	var is_running := cur_speed > 0.25
	var k_smooth := minf(1.0, dt * 11.0)

	# Natural periodic blinking (closed when napping!)
	if is_nap:
		if lid_l_node: lid_l_node.visible = true
		if lid_r_node: lid_r_node.visible = true
	else:
		_blink_cd -= dt
		if _blink_cd <= 0.0:
			_blink_t = 0.12
			_blink_cd = randf_range(2.6, 4.8)
		var blinking := _blink_t > 0.0
		if _blink_t > 0.0:
			_blink_t -= dt
		if lid_l_node: lid_l_node.visible = blinking
		if lid_r_node: lid_r_node.visible = blinking

	if tongue_node:
		var has_ball := mouth_ball_node != null and mouth_ball_node.visible
		tongue_node.visible = not has_ball and not is_nap

	# Tail wagging (rotation.y swings side-to-side, rotation.x > 0 lifts tail UP)
	var wag_rate := 16.0 if (is_happy or ai_state == "fetch_chase" or ai_state == "fetch_return") else (10.5 if is_running else 4.2)
	var wag_amp := 0.48 if (is_happy or ai_state == "fetch_chase") else (0.30 if is_running else (0.06 if is_nap else 0.18))
	wag_phase += dt * wag_rate
	var tail_lift := -0.14 if is_nap else (0.52 if (is_happy or is_running) else 0.0)
	_set_bone_rot(_b_tail1, Vector3(tail_lift, sin(wag_phase) * wag_amp, 0.0))
	_set_bone_rot(_b_tail2, Vector3(tail_lift * 0.65, sin(wag_phase - 0.75) * wag_amp * 1.15, 0.0))

	# Target poses (default standing rest pose)
	var t_root_pos := Vector3.ZERO
	var t_root_rot := Vector3.ZERO
	var t_spine_rot := Vector3.ZERO
	var t_chest_rot := Vector3.ZERO
	var t_neck_rot := Vector3.ZERO
	var t_head_rot := Vector3.ZERO
	var t_pelvis_rot := Vector3.ZERO
	var t_ear_l := Vector3.ZERO
	var t_ear_r := Vector3.ZERO
	var t_tag := Vector3.ZERO
	var t_legs := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var t_paws := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]

	if is_happy:
		walk_phase += dt * 14.0
		if happy_trick_idx == 1:
			# Trick 2: Cute Sit-Beg! Torso pitches smoothly up while haunches sit solidly on ground!
			t_root_pos = Vector3(0.0, 0.022, 0.0)
			t_pelvis_rot = Vector3(0.28, 0.0, 0.0)
			t_spine_rot = Vector3(-0.34, sin(walk_phase * 0.45) * 0.06, 0.0)
			t_chest_rot = Vector3(-0.36, 0.0, 0.0)
			t_neck_rot = Vector3(0.16, 0.0, 0.0)
			t_head_rot = Vector3(0.32 + sin(walk_phase * 0.7) * 0.06, 0.0, sin(walk_phase * 0.5) * 0.12)
			t_ear_l = Vector3(0.0, 0.0, -0.18 - absf(sin(walk_phase)) * 0.18)
			t_ear_r = Vector3(0.0, 0.0, 0.18 + absf(sin(walk_phase)) * 0.18)
			t_tag = Vector3(0.25, 0.0, sin(walk_phase * 1.3) * 0.28)
			# Front paws wave happily in front of chest; hind legs tuck seated forward!
			t_legs[0] = Vector3(-0.42 + sin(walk_phase * 1.2) * 0.36, 0.0, 0.0)
			t_legs[1] = Vector3(-0.42 - sin(walk_phase * 1.2) * 0.36, 0.0, 0.0)
			t_paws[0] = Vector3(0.45, 0.0, 0.0)
			t_paws[1] = Vector3(0.45, 0.0, 0.0)
			t_legs[2] = Vector3(-1.36, 0.0, 0.0)
			t_legs[3] = Vector3(-1.36, 0.0, 0.0)
			t_paws[2] = Vector3(0.85, 0.0, 0.0)
			t_paws[3] = Vector3(0.85, 0.0, 0.0)
		elif happy_trick_idx == 2:
			# Trick 3: Playful 360° Barrel Roll (entire connected body & legs roll cleanly!)
			var roll_u := clampf(1.0 - state_timer / 2.6, 0.0, 1.0)
			var ease_r := roll_u * roll_u * (3.0 - 2.0 * roll_u)
			t_root_pos = Vector3(0.0, sin(roll_u * PI) * 0.25, 0.0)
			t_root_rot = Vector3(0.0, sin(roll_u * TAU) * 0.10, ease_r * TAU)
			t_head_rot = Vector3(-0.12, 0.0, 0.0)
			t_ear_l = Vector3(0.0, 0.0, -0.35)
			t_ear_r = Vector3(0.0, 0.0, 0.35)
			t_tag = Vector3(0.0, 0.0, sin(walk_phase * 1.5) * 0.42)
			for i in range(4):
				t_legs[i] = Vector3(sin(walk_phase * 1.1 + float(i) * 1.5) * 0.55, 0.0, 0.0)
		else:
			# Trick 1: Joyful Hop!
			var hop := maxf(0.0, sin((2.6 - state_timer) * TAU * 3.0 / 2.6 - 0.25))
			t_root_pos = Vector3(0.0, hop * 0.20, 0.0)
			t_spine_rot = Vector3(0.0, sin(walk_phase * 0.7) * 0.10, 0.0)
			t_head_rot = Vector3(0.06 + sin(walk_phase) * 0.06, 0.0, sin(walk_phase * 0.6) * 0.14)
			t_ear_l = Vector3(0.0, 0.0, -0.24 - hop * 0.28)
			t_ear_r = Vector3(0.0, 0.0, 0.24 + hop * 0.28)
			t_tag = Vector3(0.15, 0.0, sin(walk_phase * 1.4) * 0.35)
			for i in range(4):
				t_legs[i] = Vector3(sin(walk_phase + float(i) * 1.5) * 0.42, 0.0, 0.0)
	elif is_nap:
		walk_phase += dt * 2.2
		k_smooth = minf(1.0, dt * 5.0)
		# Cozy dachshund sploot! Belly resting smoothly on floor, front paws tucked forward, hind legs stretched back!
		t_root_pos = Vector3(0.0, -0.052 + sin(walk_phase) * 0.004, 0.0)
		t_head_rot = Vector3(0.48, 0.0, 0.14)
		var ear_twitch := 0.16 if sin(clock * 1.7) > 0.94 else 0.0
		t_ear_l = Vector3(0.0, 0.0, -0.18 - ear_twitch)
		t_ear_r = Vector3(0.0, 0.0, 0.18)
		t_legs[0] = Vector3(-0.98, 0.0, -0.06)
		t_legs[1] = Vector3(-0.98, 0.0, 0.06)
		t_paws[0] = Vector3(0.88, 0.0, 0.0)
		t_paws[1] = Vector3(0.88, 0.0, 0.0)
		t_legs[2] = Vector3(0.95, 0.0, -0.06)
		t_legs[3] = Vector3(0.95, 0.0, 0.06)
		t_paws[2] = Vector3(-0.72, 0.0, 0.0)
		t_paws[3] = Vector3(-0.72, 0.0, 0.0)
	elif is_running:
		walk_phase += dt * (9.5 + cur_speed * 2.8)
		var s := sin(walk_phase)
		var c := cos(walk_phase)
		t_root_pos = Vector3(0.0, absf(c) * 0.022, 0.0)
		t_spine_rot = Vector3(0.0, s * 0.075, c * 0.03)
		t_chest_rot = Vector3(0.0, -s * 0.045, 0.0)
		t_pelvis_rot = Vector3(0.0, -s * 0.065, 0.0)
		t_head_rot = Vector3(-0.06, 0.0, -s * 0.05)
		t_ear_l = Vector3(c * 0.13, 0.0, -0.12 - absf(sin(walk_phase - 0.52)) * 0.18)
		t_ear_r = Vector3(-c * 0.13, 0.0, 0.12 + absf(sin(walk_phase - 0.68)) * 0.18)
		t_tag = Vector3(0.18, 0.0, s * 0.30)
		# Diagonal trot + smooth paw ankle flex on forward stride!
		t_legs[0] = Vector3(s * 0.62, 0.0, 0.0)
		t_legs[1] = Vector3(-s * 0.62, 0.0, 0.0)
		t_legs[2] = Vector3(-s * 0.62, 0.0, 0.0)
		t_legs[3] = Vector3(s * 0.62, 0.0, 0.0)
		t_paws[0] = Vector3(maxf(0.0, -s) * 0.38, 0.0, 0.0)
		t_paws[1] = Vector3(maxf(0.0, s) * 0.38, 0.0, 0.0)
		t_paws[2] = Vector3(maxf(0.0, s) * 0.34, 0.0, 0.0)
		t_paws[3] = Vector3(maxf(0.0, -s) * 0.34, 0.0, 0.0)
		step_sfx_cd -= dt
		if step_sfx_cd <= 0.0:
			step_sfx_cd = 0.20 if cur_speed > 3.0 else 0.28
			SoundFX.play("dog_step", -21.0)
	else:
		# Idle gentle breathing & playful attentive head tilt
		walk_phase += dt * 2.5
		k_smooth = minf(1.0, dt * 8.0)
		t_root_pos = Vector3(0.0, (1.0 + sin(walk_phase)) * 0.003, 0.0)
		t_head_rot = Vector3(sin(walk_phase * 0.7) * 0.04, 0.0, sin(walk_phase * 0.45) * 0.05)
		t_ear_l = Vector3(0.0, 0.0, -0.04)
		t_ear_r = Vector3(0.0, 0.0, 0.04)

	if is_happy and happy_trick_idx == 1:
		t_head_rot.y = _look_at_owner.x * .8
	if not is_nap and (not is_happy or happy_trick_idx == 0):
		t_head_rot += Vector3(_look_at_owner.y, _look_at_owner.x, -0.24 * _look_at_owner.x)
		if ai_state == "follow" and not is_running:
			t_head_rot.z += 0.16 * smoothstep(-0.15, 0.6, sin(clock * 2.3))
	_cur_root_pos = _cur_root_pos.lerp(t_root_pos, k_smooth)
	if is_happy and happy_trick_idx == 2:
		_cur_root_rot = t_root_rot
	else:
		_cur_root_rot.z = wrapf(_cur_root_rot.z, -PI, PI)
		_cur_root_rot = _cur_root_rot.lerp(t_root_rot, k_smooth)
	_cur_spine_rot = _cur_spine_rot.lerp(t_spine_rot, k_smooth)
	_cur_chest_rot = _cur_chest_rot.lerp(t_chest_rot, k_smooth)
	_cur_neck_rot = _cur_neck_rot.lerp(t_neck_rot, k_smooth)
	_cur_head_rot = _cur_head_rot.lerp(t_head_rot, k_smooth)
	_cur_pelvis_rot = _cur_pelvis_rot.lerp(t_pelvis_rot, k_smooth)

	if _b_root >= 0:
		skeleton.set_bone_pose_position(_b_root, skeleton.get_bone_rest(_b_root).origin + _cur_root_pos)
		_set_bone_rot(_b_root, _cur_root_rot)
	_set_bone_rot(_b_spine, _cur_spine_rot)
	_set_bone_rot(_b_chest, _cur_chest_rot)
	_set_bone_rot(_b_neck, _cur_neck_rot)
	_set_bone_rot(_b_head, _cur_head_rot)
	_set_bone_rot(_b_pelvis, _cur_pelvis_rot)
	_set_bone_rot(_b_ear_l, t_ear_l)
	_set_bone_rot(_b_ear_r, t_ear_r)
	_set_bone_rot(_b_tag, t_tag)
	if mouth_ball_node.visible and _b_head >= 0:
		mouth_ball_node.position = skeleton.get_bone_global_pose(_b_head) * Vector3(0.0,-.075,.268)

	var leg_bones := [_b_fl, _b_fr, _b_bl, _b_br]
	var paw_bones := [_b_fl_paw, _b_fr_paw, _b_bl_hock, _b_br_hock]
	for i in range(4):
		_cur_leg_rot[i] = _cur_leg_rot[i].lerp(t_legs[i], k_smooth)
		_cur_paw_rot[i] = _cur_paw_rot[i].lerp(t_paws[i], k_smooth)
		_set_bone_rot(leg_bones[i], _cur_leg_rot[i])
		_set_bone_rot(paw_bones[i], _cur_paw_rot[i])
