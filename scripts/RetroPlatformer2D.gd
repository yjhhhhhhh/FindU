extends Node2D
class_name RetroPlatformer2D

## High-Definition 2D retro-inspired platformer rendered at 1280x720 (4x MSAA, logical 640x360 @ 2x scale)
## inside Level 8's 3D computer monitor SubViewport.
##
## Smooth continuous vertex-gradient sky (ZERO color banding), anti-aliased sculpted hills, clouds,
## cylindrical shaded pipes, HD chibi partner sprite, and ultra-responsive hold-to-move / release-to-stop
## + mid-air directional steering controls!

signal question_hit(world_x: float)
signal coin_collected(total_coins: int)
signal enemy_defeated(enemy_kind: String)
signal checkpoint_reached
signal player_respawned(respawns: int)
signal flag_grabbed
signal breakout_top_reached(screen_u: float)

const VIEW_W := 640.0
const VIEW_H := 360.0
const TILE := 24.0
const WORLD_COLS := 96
const WORLD_ROWS := 15
const GROUND_ROW := 13
const FLAGPOLE_COL := 86

const GRAVITY := 950.0
const JUMP_VY := -468.0
const MOVE_SPEED := 168.0
const AIR_SPEED := 165.0
const COYOTE_MAX := 0.20
const JUMP_BUFFER_MAX := 0.22
const PLAYER_HALF_W := 8.5
const PLAYER_H := 30.0

var partner_role: String = "girl"
var state: String = "playing" # playing | flag_grab | flag_rocket | broken_out | reunion_done
var active: bool = true

var p_pos: Vector2 = Vector2(3.0 * TILE, float(GROUND_ROW) * TILE)
var p_vel: Vector2 = Vector2.ZERO
var facing: int = 1
var grounded: bool = true
var coyote_timer: float = 0.0
var jump_buffer: float = 0.0

# Hold-to-move / Release-to-stop + Mid-air directional steering!
var held_move_dir: int = 0     # Set to -1 / +1 while player holds Space on 3D ← / → key; 0 stops immediately!
var air_steer_dir: int = 0     # Active -1 / +1 when player presses A/D (←/→) while 2D TA is airborne!
var tap_nudge_dir: int = 0
var tap_nudge_timer: float = 0.0

var invuln_timer: float = 0.0
var respawn_freeze: float = 0.0
var walk_anim: float = 0.0
var squash_2d: float = 0.0
var heart_cast_anim: float = 0.0
var has_moved_once: bool = false

var cam_x: float = 0.0
var clock: float = 0.0
var coins: int = 0
var respawns: int = 0
var checkpoint_active: bool = false
var checkpoint_col: int = 46
var respawn_pos: Vector2 = Vector2(3.0 * TILE, float(GROUND_ROW) * TILE)

var flag_anim_t: float = 0.0
var flagpole_offset_y: float = 0.0
var breakout_emitted: bool = false
var shatter_u: float = 0.65

var ui_font: Font = null
var sun_glow_tex: GradientTexture2D = null

# Tilemap: 0=empty, 1=grass_ground, 2=brick, 3=question, 4=used_block, 5=pipe_body, 6=pipe_top, 7=stair_stone
var tiles: Array = []
var block_bumps: Dictionary = {}
var floating_coins: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var moving_clouds: Array[Dictionary] = []
var hearts: Array[Dictionary] = []
var popups: Array[Dictionary] = []
var sparks: Array[Dictionary] = []


func _ready() -> void:
	ui_font = load("res://assets/fonts/SourceHanSerifCN-Medium.otf")
	if ui_font == null:
		ui_font = ThemeDB.fallback_font
	var g := Gradient.new()
	g.set_offset(0, 0.0)
	g.set_color(0, Color(1.0, 0.99, 0.88, 1.0))
	g.add_point(0.28, Color(1.0, 0.95, 0.65, 0.72))
	g.add_point(0.62, Color(1.0, 0.94, 0.68, 0.20))
	g.set_offset(g.get_point_count() - 1, 1.0)
	g.set_color(g.get_point_count() - 1, Color(1.0, 0.94, 0.72, 0.0))
	sun_glow_tex = GradientTexture2D.new()
	sun_glow_tex.gradient = g
	sun_glow_tex.fill = GradientTexture2D.FILL_RADIAL
	sun_glow_tex.fill_from = Vector2(0.5, 0.5)
	sun_glow_tex.fill_to = Vector2(1.0, 0.5)
	sun_glow_tex.width = 128
	sun_glow_tex.height = 128
	_build_level()


func init_partner(role: String) -> void:
	partner_role = role
	_build_level()


func get_progress_ratio() -> float:
	var start_x := 3.0 * TILE
	var goal_x := (float(FLAGPOLE_COL) + 0.5) * TILE
	return clampf((p_pos.x - start_x) / maxf(1.0, goal_x - start_x), 0.0, 1.0)


func is_airborne() -> bool:
	return state == "playing" and not grounded and respawn_freeze <= 0.0


func set_reunion_complete() -> void:
	state = "reunion_done"


func set_held_move(dir: int) -> void:
	## Called every frame / on state change by Level8:
	## Hold Space on 3D ←/→ -> dir = -1/+1 (continuous walk); Release Space -> dir = 0 (immediate stop!).
	if state != "playing" or not active or respawn_freeze > 0.0:
		held_move_dir = 0
		return
	held_move_dir = clampi(dir, -1, 1)
	if held_move_dir != 0:
		has_moved_once = true
		facing = held_move_dir
		tap_nudge_timer = 0.0
	elif grounded and tap_nudge_timer <= 0.0:
		# Instant crisp stop the moment Space is released!
		p_vel.x = 0.0


func set_air_steer(dir: int) -> void:
	## Allows instant smooth left/right steering whenever 2D TA is in mid-air so clearing pipes/gaps is effortless!
	if state != "playing" or not active or respawn_freeze > 0.0:
		air_steer_dir = 0
		return
	air_steer_dir = clampi(dir, -1, 1)
	if air_steer_dir != 0 and not grounded:
		has_moved_once = true
		facing = air_steer_dir


func trigger_tap_nudge(dir: int) -> void:
	## Brief crisp step if user quickly taps-and-releases Space on ← or → before holding.
	if state != "playing" or not active or respawn_freeze > 0.0:
		return
	if dir != 0:
		has_moved_once = true
		facing = clampi(dir, -1, 1)
		tap_nudge_dir = facing
		tap_nudge_timer = 0.16


func trigger_jump_input() -> void:
	if state != "playing" or not active or respawn_freeze > 0.0:
		return
	has_moved_once = true
	jump_buffer = JUMP_BUFFER_MAX


func trigger_heart_input() -> void:
	if state != "playing" or not active or respawn_freeze > 0.0:
		return
	has_moved_once = true
	if hearts.size() >= 4:
		return
	heart_cast_anim = 0.24
	hearts.append({
		"pos": p_pos + Vector2(float(facing) * 14.0, -16.0),
		"vx": float(facing) * 295.0,
		"base_y": p_pos.y - 16.0,
		"age": 0.0,
	})
	SoundFX.play("retro_heart_shoot", -9.0)
	_spawn_sparks(p_pos + Vector2(float(facing) * 14.0, -16.0), Color(1.0, 0.45, 0.72), 8)


func force_trigger_flag_for_preview() -> void:
	p_pos = Vector2((float(FLAGPOLE_COL) + 0.2) * TILE, float(GROUND_ROW - 2) * TILE)
	cam_x = clampf(p_pos.x - VIEW_W * 0.52, 0.0, float(WORLD_COLS) * TILE - VIEW_W)
	_enter_flag_grab()


func _build_level() -> void:
	tiles.clear()
	block_bumps.clear()
	floating_coins.clear()
	enemies.clear()
	moving_clouds.clear()
	hearts.clear()
	popups.clear()
	sparks.clear()

	for r in range(WORLD_ROWS):
		var row_arr := []
		row_arr.resize(WORLD_COLS)
		row_arr.fill(0)
		tiles.append(row_arr)

	# Ground segments
	for c in range(WORLD_COLS):
		var is_gap := (c >= 20 and c <= 21) or (c >= 49 and c <= 64)
		if not is_gap:
			tiles[GROUND_ROW][c] = 1
			tiles[GROUND_ROW + 1][c] = 1

	# Segment 1: Sunlit Micro-Meadow
	tiles[9][8] = 2
	tiles[9][9] = 3
	tiles[9][10] = 2

	# Pipe 1 (2 tiles tall, cols 14..15)
	tiles[11][14] = 6; tiles[11][15] = 6
	tiles[12][14] = 5; tiles[12][15] = 5

	# Second brick/? cluster after small gap
	tiles[9][25] = 2
	tiles[9][26] = 3
	tiles[9][27] = 2
	tiles[9][28] = 3
	tiles[9][29] = 2

	# Pipe 2 (3 tiles tall, cols 31..32)
	tiles[10][31] = 6; tiles[10][32] = 6
	tiles[11][31] = 5; tiles[11][32] = 5
	tiles[12][31] = 5; tiles[12][32] = 5

	# Segment 2: Patrolling enemies & checkpoint + bonus ? block
	tiles[9][38] = 2
	tiles[9][39] = 3
	tiles[9][40] = 2

	# Floating ? block above the moving cloud canyon
	tiles[7][56] = 3

	# Segment 3: Final meadow, bonus ? block, ascending staircase & flagpole plinth
	tiles[9][69] = 2
	tiles[9][70] = 3
	tiles[9][71] = 2

	for step_i in range(5):
		var col := 75 + step_i
		for h in range(step_i + 1):
			tiles[GROUND_ROW - 1 - h][col] = 7
	for h in range(5):
		tiles[GROUND_ROW - 1 - h][80] = 7

	tiles[GROUND_ROW - 1][FLAGPOLE_COL] = 7

	var coin_coords := [
		Vector2(6.5, 11.5), Vector2(7.5, 11.5),
		Vector2(14.5, 9.0), Vector2(15.5, 9.0),
		Vector2(20.0, 10.6), Vector2(21.0, 10.0), Vector2(22.0, 10.6),
		Vector2(26.5, 7.2), Vector2(28.5, 7.2),
		Vector2(31.5, 8.0), Vector2(32.5, 8.0),
		Vector2(38.5, 7.4), Vector2(39.5, 7.4),
		Vector2(52.5, 9.4), Vector2(53.5, 9.4),
		Vector2(60.0, 8.8), Vector2(61.0, 8.8),
		Vector2(76.5, 9.5), Vector2(78.5, 7.5), Vector2(80.5, 6.2),
		Vector2(83.0, 6.0), Vector2(84.2, 6.6),
	]
	for cc in coin_coords:
		floating_coins.append({
			"pos": Vector2(cc.x * TILE, cc.y * TILE),
			"taken": false,
			"phase": cc.x * 0.7,
		})

	moving_clouds.append({
		"base": Vector2(52.5 * TILE, 11.5 * TILE),
		"pos": Vector2(52.5 * TILE, 11.5 * TILE),
		"prev_pos": Vector2(52.5 * TILE, 11.5 * TILE),
		"half_w": 48.0,
		"amp": Vector2(2.0 * TILE, 0.0),
		"speed": 1.05,
		"phase": 0.0,
	})
	moving_clouds.append({
		"base": Vector2(60.5 * TILE, 11.0 * TILE),
		"pos": Vector2(60.5 * TILE, 11.0 * TILE),
		"prev_pos": Vector2(60.5 * TILE, 11.0 * TILE),
		"half_w": 48.0,
		"amp": Vector2(1.9 * TILE, 0.50 * TILE),
		"speed": 0.98,
		"phase": 1.8,
	})

	enemies.append({
		"kind": "frog",
		"pos": Vector2(38.0 * TILE, float(GROUND_ROW) * TILE),
		"min_x": 34.8 * TILE,
		"max_x": 41.2 * TILE,
		"vx": -46.0,
		"alive": true,
		"squish": 0.0,
		"phase": 0.0,
	})
	enemies.append({
		"kind": "shroom",
		"pos": Vector2(43.8 * TILE, float(GROUND_ROW) * TILE),
		"min_x": 41.6 * TILE,
		"max_x": 45.2 * TILE,
		"vx": -40.0,
		"alive": true,
		"squish": 0.0,
		"phase": 1.7,
	})
	enemies.append({
		"kind": "frog",
		"pos": Vector2(70.5 * TILE, float(GROUND_ROW) * TILE),
		"min_x": 66.2 * TILE,
		"max_x": 74.0 * TILE,
		"vx": -48.0,
		"alive": true,
		"squish": 0.0,
		"phase": 2.9,
	})

	p_pos = Vector2(3.0 * TILE, float(GROUND_ROW) * TILE)
	respawn_pos = p_pos
	p_vel = Vector2.ZERO
	facing = 1
	grounded = true
	held_move_dir = 0
	air_steer_dir = 0
	tap_nudge_timer = 0.0
	checkpoint_active = false
	state = "playing"
	flag_anim_t = 0.0
	flagpole_offset_y = 0.0
	breakout_emitted = false
	cam_x = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	clock += dt

	var dead_bumps: Array = []
	for k in block_bumps.keys():
		block_bumps[k] = float(block_bumps[k]) - dt * 4.5
		if float(block_bumps[k]) <= 0.0:
			dead_bumps.append(k)
	for k in dead_bumps:
		block_bumps.erase(k)

	for i in range(popups.size() - 1, -1, -1):
		popups[i]["age"] += dt
		popups[i]["pos"].y -= 34.0 * dt
		if popups[i]["age"] >= popups[i]["life"]:
			popups.remove_at(i)

	for i in range(sparks.size() - 1, -1, -1):
		var sp: Dictionary = sparks[i]
		sp["age"] += dt
		sp["vel"].y += 380.0 * dt
		sp["pos"] += sp["vel"] * dt
		if sp["age"] >= sp["life"]:
			sparks.remove_at(i)

	for cl in moving_clouds:
		cl["prev_pos"] = cl["pos"]
		var ang := clock * float(cl["speed"]) + float(cl["phase"])
		var b: Vector2 = cl["base"]
		var amp: Vector2 = cl["amp"]
		cl["pos"] = Vector2(b.x + sin(ang) * amp.x, b.y + cos(ang * 1.15) * amp.y)

	if state == "playing":
		_step_playing(dt)
	elif state == "flag_grab":
		flag_anim_t += dt
		if flag_anim_t >= 0.42:
			state = "flag_rocket"
			flag_anim_t = 0.0
			_spawn_sparks(p_pos + Vector2(0, -12), Color(1.0, 0.86, 0.35), 14)
	elif state == "flag_rocket":
		flag_anim_t += dt
		var speed := 320.0 + flag_anim_t * 580.0
		flagpole_offset_y -= speed * dt
		p_pos.y -= speed * dt
		if randf() < 0.72:
			_spawn_sparks(p_pos + Vector2(randf_range(-10, 10), 8), Color(1.0, 0.56, 0.78) if randf() < 0.5 else Color(1.0, 0.88, 0.36), 2)
		var pole_top_y := 2.0 * TILE + flagpole_offset_y
		if not breakout_emitted and pole_top_y <= 10.0:
			breakout_emitted = true
			shatter_u = clampf(((float(FLAGPOLE_COL) + 0.5) * TILE - cam_x) / VIEW_W, 0.16, 0.84)
			breakout_top_reached.emit(shatter_u)
		if p_pos.y < -55.0:
			state = "broken_out"

	queue_redraw()


func _step_playing(dt: float) -> void:
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - dt)
	if heart_cast_anim > 0.0:
		heart_cast_anim = maxf(0.0, heart_cast_anim - dt)
	if tap_nudge_timer > 0.0:
		tap_nudge_timer = maxf(0.0, tap_nudge_timer - dt)

	if respawn_freeze > 0.0:
		respawn_freeze -= dt
		if respawn_freeze <= 0.0:
			p_pos = respawn_pos
			p_vel = Vector2.ZERO
			facing = 1
			held_move_dir = 0
			air_steer_dir = 0
			tap_nudge_timer = 0.0
			invuln_timer = 1.45
			_spawn_sparks(p_pos + Vector2(0, -14), Color(0.55, 0.92, 1.0), 12)
		return

	# Crisp Hold-to-Move / Instant-Stop on ground + Full Responsive Mid-Air Steering!
	if grounded:
		if held_move_dir != 0:
			p_vel.x = move_toward(p_vel.x, float(held_move_dir) * MOVE_SPEED, 1650.0 * dt)
			facing = held_move_dir
		elif tap_nudge_timer > 0.0:
			p_vel.x = float(tap_nudge_dir) * MOVE_SPEED * 0.85
			facing = tap_nudge_dir
		else:
			# Immediate crisp halt when Space is released (zero slippery drift!)
			p_vel.x = 0.0
	else:
		# Airborne! Either holding 3D ←/→ key OR pressing movement keys (A/D / ←/→) steers smoothly mid-air!
		var active_air := held_move_dir if held_move_dir != 0 else air_steer_dir
		if active_air != 0:
			p_vel.x = move_toward(p_vel.x, float(active_air) * AIR_SPEED, 1450.0 * dt)
			facing = active_air
		else:
			p_vel.x = move_toward(p_vel.x, 0.0, 520.0 * dt)

	# Coyote & Jump Buffer
	if grounded:
		coyote_timer = COYOTE_MAX
	else:
		coyote_timer = maxf(0.0, coyote_timer - dt)

	if jump_buffer > 0.0:
		jump_buffer = maxf(0.0, jump_buffer - dt)
		if coyote_timer > 0.0:
			p_vel.y = JUMP_VY
			grounded = false
			coyote_timer = 0.0
			jump_buffer = 0.0
			SoundFX.play("retro_jump", -8.5)
			_spawn_sparks(p_pos + Vector2(0, -2), Color(0.95, 0.98, 1.0), 7)

	# Gravity
	p_vel.y = minf(520.0, p_vel.y + GRAVITY * dt)

	# Horizontal move & solid tile collision
	p_pos.x = clampf(p_pos.x + p_vel.x * dt, 16.0, float(WORLD_COLS - 2) * TILE)
	_resolve_horizontal_tiles()

	# Vertical move & solid tile + moving cloud collision
	var prev_y := p_pos.y
	p_pos.y += p_vel.y * dt
	var was_grounded := grounded
	grounded = false
	_resolve_vertical_tiles(prev_y)

	squash_2d = lerpf(squash_2d, 0.0, minf(1.0, dt * 12.0))
	if was_grounded and not grounded and p_vel.y < -120.0:
		squash_2d = 0.24
	# Immediately brake upon landing if no directional key is held, and trigger subtle landing squash!
	if not was_grounded and grounded:
		squash_2d = -0.22
		_spawn_sparks(p_pos + Vector2(0, -1), Color(0.94, 0.96, 0.88), 5)
		if held_move_dir == 0 and tap_nudge_timer <= 0.0:
			p_vel.x = 0.0

	if grounded and absf(p_vel.x) > 12.0:
		walk_anim += dt * absf(p_vel.x) * 0.085
	else:
		walk_anim += dt * 2.4

	# Collect floating coins
	for c in floating_coins:
		if c["taken"]:
			continue
		var cpos: Vector2 = c["pos"]
		if (p_pos + Vector2(0, -15)).distance_to(cpos) < 19.5:
			c["taken"] = true
			coins += 1
			SoundFX.play("retro_coin", -9.0)
			_spawn_popup(cpos + Vector2(0, -10), "+1", Color(1.0, 0.92, 0.32))
			_spawn_sparks(cpos, Color(1.0, 0.88, 0.32), 7)
			coin_collected.emit(coins)

	# Checkpoint flag trigger
	var cp_x := (float(checkpoint_col) + 0.5) * TILE
	if not checkpoint_active and p_pos.x >= cp_x - 14.0:
		checkpoint_active = true
		respawn_pos = Vector2((float(checkpoint_col) - 0.5) * TILE, float(GROUND_ROW) * TILE)
		SoundFX.play("retro_checkpoint", -7.5)
		_spawn_popup(Vector2(cp_x, float(GROUND_ROW - 3) * TILE), "CHECKPOINT!", Color(1.0, 0.92, 0.45))
		_spawn_sparks(Vector2(cp_x, float(GROUND_ROW - 2) * TILE), Color(1.0, 0.84, 0.36), 14)
		checkpoint_reached.emit()

	# Update projectiles (Glowing Hearts)
	for i in range(hearts.size() - 1, -1, -1):
		var h: Dictionary = hearts[i]
		h["age"] += dt
		h["pos"].x += float(h["vx"]) * dt
		h["pos"].y = float(h["base_y"]) + sin(float(h["age"]) * 16.0) * 5.0
		var col := int(floor(h["pos"].x / TILE))
		var row := int(floor(h["pos"].y / TILE))
		var remove_h := float(h["age"]) > 1.25
		if _is_solid_tile(col, row):
			if _get_tile(col, row) == 3:
				_hit_question_block(col, row)
			_spawn_sparks(h["pos"], Color(1.0, 0.45, 0.72), 6)
			remove_h = true
		if not remove_h:
			for en in enemies:
				if not en["alive"]:
					continue
				if h["pos"].distance_to(en["pos"] + Vector2(0, -11.0)) < 19.0:
					_defeat_enemy(en)
					remove_h = true
					break
		if remove_h:
			hearts.remove_at(i)

	# Update patrolling enemies
	for en in enemies:
		if not en["alive"]:
			if float(en["squish"]) > 0.0:
				en["squish"] = maxf(0.0, float(en["squish"]) - dt)
			continue
		en["phase"] += dt * 4.2
		en["pos"].x += float(en["vx"]) * dt
		if en["pos"].x < float(en["min_x"]):
			en["pos"].x = float(en["min_x"])
			en["vx"] = absf(float(en["vx"]))
		elif en["pos"].x > float(en["max_x"]):
			en["pos"].x = float(en["max_x"])
			en["vx"] = -absf(float(en["vx"]))

		var epos: Vector2 = en["pos"]
		var dx: float = absf(p_pos.x - epos.x)
		var dy_feet: float = p_pos.y - (epos.y - 18.0)
		if dx < 16.0 and p_pos.y > epos.y - 22.0 and (p_pos.y - PLAYER_H) < epos.y:
			if p_vel.y > 15.0 and dy_feet < 15.0:
				_defeat_enemy(en)
				p_vel.y = -340.0
				grounded = false
			elif invuln_timer <= 0.0:
				_trigger_respawn()
				return

	if p_pos.y > VIEW_H + 34.0:
		_trigger_respawn()
		return

	var flag_x := (float(FLAGPOLE_COL) + 0.5) * TILE
	if p_pos.x >= flag_x - 16.0:
		_enter_flag_grab()
		return

	var target_cam := clampf(p_pos.x - VIEW_W * 0.34, 0.0, float(WORLD_COLS) * TILE - VIEW_W)
	cam_x = lerpf(cam_x, target_cam, minf(1.0, dt * 6.5))


func _enter_flag_grab() -> void:
	state = "flag_grab"
	flag_anim_t = 0.0
	held_move_dir = 0
	air_steer_dir = 0
	p_vel = Vector2.ZERO
	p_pos.x = (float(FLAGPOLE_COL) + 0.5) * TILE - 8.0
	p_pos.y = minf(p_pos.y, float(GROUND_ROW - 2) * TILE)
	SoundFX.play("retro_flag_fanfare", -6.0)
	_spawn_popup(p_pos + Vector2(0, -38), "FLAG GET!", Color(1.0, 0.92, 0.36))
	_spawn_sparks(p_pos + Vector2(8, -14), Color(1.0, 0.62, 0.80), 16)
	flag_grabbed.emit()


func _defeat_enemy(en: Dictionary) -> void:
	en["alive"] = false
	en["squish"] = 0.45
	SoundFX.play("retro_stomp", -8.0)
	_spawn_sparks(en["pos"] + Vector2(0, -10), Color(0.55, 1.0, 0.52) if en["kind"] == "frog" else Color(0.86, 0.52, 1.0), 12)
	_spawn_popup(en["pos"] + Vector2(0, -24), "BONK!", Color(1.0, 0.88, 0.42))
	enemy_defeated.emit(str(en["kind"]))


func _trigger_respawn() -> void:
	respawns += 1
	respawn_freeze = 0.44
	held_move_dir = 0
	air_steer_dir = 0
	SoundFX.play("retro_hurt", -8.0)
	_spawn_sparks(Vector2(p_pos.x, minf(p_pos.y, VIEW_H - 12.0)), Color(1.0, 0.86, 0.36), 14)
	player_respawned.emit(respawns)


func _get_tile(c: int, r: int) -> int:
	if r < 0 or r >= WORLD_ROWS or c < 0 or c >= WORLD_COLS:
		return 0
	return int(tiles[r][c])


func _is_solid_tile(c: int, r: int) -> bool:
	return _get_tile(c, r) != 0


func _resolve_horizontal_tiles() -> void:
	var top_r := int(floor((p_pos.y - PLAYER_H + 3.0) / TILE))
	var bot_r := int(floor((p_pos.y - 3.0) / TILE))
	if p_vel.x > 0.0:
		var rc := int(floor((p_pos.x + PLAYER_HALF_W) / TILE))
		for r in range(top_r, bot_r + 1):
			if _is_solid_tile(rc, r):
				p_pos.x = float(rc) * TILE - PLAYER_HALF_W - 0.01
				p_vel.x = 0.0
				break
	elif p_vel.x < 0.0:
		var lc := int(floor((p_pos.x - PLAYER_HALF_W) / TILE))
		for r in range(top_r, bot_r + 1):
			if _is_solid_tile(lc, r):
				p_pos.x = float(lc + 1) * TILE + PLAYER_HALF_W + 0.01
				p_vel.x = 0.0
				break


func _resolve_vertical_tiles(prev_y: float) -> void:
	var left_c := int(floor((p_pos.x - PLAYER_HALF_W + 1.5) / TILE))
	var right_c := int(floor((p_pos.x + PLAYER_HALF_W - 1.5) / TILE))

	if p_vel.y >= 0.0:
		var bot_r := int(floor(p_pos.y / TILE))
		for c in range(left_c, right_c + 1):
			if _is_solid_tile(c, bot_r):
				p_pos.y = float(bot_r) * TILE
				p_vel.y = 0.0
				grounded = true
				break
		if not grounded:
			for cl in moving_clouds:
				var cpos: Vector2 = cl["pos"]
				var prev_cp: Vector2 = cl["prev_pos"]
				var hw: float = float(cl["half_w"])
				if absf(p_pos.x - cpos.x) <= hw + PLAYER_HALF_W * 0.70:
					if prev_y <= prev_cp.y + 8.0 and p_pos.y >= cpos.y - 2.0:
						p_pos.y = cpos.y
						p_vel.y = 0.0
						grounded = true
						p_pos.x += (cpos.x - prev_cp.x)
						break
	else:
		var top_r := int(floor((p_pos.y - PLAYER_H) / TILE))
		for c in range(left_c, right_c + 1):
			if _is_solid_tile(c, top_r):
				p_pos.y = float(top_r + 1) * TILE + PLAYER_H + 0.01
				p_vel.y = 18.0
				var tid := _get_tile(c, top_r)
				if tid == 3:
					_hit_question_block(c, top_r)
				elif tid == 2:
					block_bumps[Vector2i(c, top_r)] = 1.0
					SoundFX.play("key_thock_up", -10.0)
				break


func _hit_question_block(c: int, r: int) -> void:
	tiles[r][c] = 4
	block_bumps[Vector2i(c, r)] = 1.0
	coins += 3
	var wx := (float(c) + 0.5) * TILE
	var wy := float(r) * TILE
	SoundFX.play("retro_brick", -7.5)
	_spawn_popup(Vector2(wx, wy - 12.0), "★ +3", Color(1.0, 0.94, 0.36))
	_spawn_sparks(Vector2(wx, wy - 4.0), Color(1.0, 0.85, 0.30), 12)
	coin_collected.emit(coins)
	question_hit.emit(wx)


func _spawn_popup(pos: Vector2, txt: String, col: Color) -> void:
	popups.append({"pos": pos, "text": txt, "color": col, "age": 0.0, "life": 0.92})


func _spawn_sparks(pos: Vector2, col: Color, count: int) -> void:
	for i in range(count):
		var a := (float(i) / float(maxi(1, count))) * TAU + randf_range(-0.3, 0.3)
		var spd := randf_range(45.0, 145.0)
		sparks.append({
			"pos": pos,
			"vel": Vector2(cos(a) * spd, sin(a) * spd - 65.0),
			"color": col if i % 2 == 0 else col.lightened(0.32),
			"size": randf_range(2.6, 4.8),
			"age": 0.0,
			"life": randf_range(0.32, 0.62),
		})


# ==============================================================================
# SMOOTH HIGH-DEFINITION 720p VECTOR/ILLUSTRATION RENDERER (ZERO COLOR BANDING!)
# ==============================================================================
func _draw() -> void:
	_draw_smooth_sky_and_parallax()
	_draw_tiles()
	_draw_clouds_platforms()
	_draw_checkpoint_flag()
	_draw_goal_flagpole_and_castle()
	_draw_coins()
	_draw_enemies()
	_draw_hearts()
	if state != "broken_out" and state != "reunion_done" and respawn_freeze <= 0.0:
		if invuln_timer <= 0.0 or int(clock * 16.0) % 2 == 0:
			_draw_hd_partner(p_pos - Vector2(cam_x, 0.0))
	_draw_sparks_and_popups()
	_draw_hd_hud_and_breakout_fx()


func _draw_vgrad_rect(r: Rect2, top_col: Color, bot_col: Color) -> void:
	var pts := PackedVector2Array([
		r.position,
		Vector2(r.end.x, r.position.y),
		r.end,
		Vector2(r.position.x, r.end.y),
	])
	var cols := PackedColorArray([top_col, top_col, bot_col, bot_col])
	draw_polygon(pts, cols)


func _draw_hgrad_rect(r: Rect2, left_col: Color, right_col: Color) -> void:
	var pts := PackedVector2Array([
		r.position,
		Vector2(r.end.x, r.position.y),
		r.end,
		Vector2(r.position.x, r.end.y),
	])
	var cols := PackedColorArray([left_col, right_col, right_col, left_col])
	draw_polygon(pts, cols)


func _draw_rounded_rect(r: Rect2, rad: float, col: Color) -> void:
	var rr := minf(rad, minf(r.size.x, r.size.y) * 0.5)
	if rr <= 0.5:
		draw_rect(r, col)
		return
	draw_rect(Rect2(r.position.x + rr, r.position.y, r.size.x - rr * 2.0, r.size.y), col)
	draw_rect(Rect2(r.position.x, r.position.y + rr, r.size.x, r.size.y - rr * 2.0), col)
	draw_circle(Vector2(r.position.x + rr, r.position.y + rr), rr, col)
	draw_circle(Vector2(r.end.x - rr, r.position.y + rr), rr, col)
	draw_circle(Vector2(r.position.x + rr, r.end.y - rr), rr, col)
	draw_circle(Vector2(r.end.x - rr, r.end.y - rr), rr, col)


func _draw_smooth_sky_and_parallax() -> void:
	# Continuous silky 3-stop GPU-interpolated gradient sky (ZERO discrete color bands!)
	var c_top := Color(0.18, 0.49, 0.89)
	var c_mid := Color(0.42, 0.75, 0.97)
	var c_hor := Color(0.86, 0.96, 1.00)
	_draw_vgrad_rect(Rect2(0.0, 0.0, VIEW_W, VIEW_H * 0.56), c_top, c_mid)
	_draw_vgrad_rect(Rect2(0.0, VIEW_H * 0.56, VIEW_W, VIEW_H * 0.44 + 2.0), c_mid, c_hor)

	# Warm radiant sun with continuous radial texture bloom (ZERO concentric ring banding!)
	var sun_p := Vector2(544.0 - cam_x * 0.035, 62.0)
	if sun_glow_tex:
		draw_texture_rect(sun_glow_tex, Rect2(sun_p - Vector2(56.0, 56.0), Vector2(112.0, 112.0)), false)
	else:
		draw_circle(sun_p, 16.0, Color(1.0, 0.98, 0.84))

	# Distant atmospheric mountain silhouette (smooth soft lavender-teal curve)
	var far_pts := PackedVector2Array()
	var far_cols := PackedColorArray()
	var far_base_y := float(GROUND_ROW) * TILE
	far_pts.append(Vector2(0.0, far_base_y))
	far_cols.append(Color(0.56, 0.82, 0.90, 0.55))
	for i in range(33):
		var sx := float(i) / 32.0 * VIEW_W
		var wx := sx + cam_x * 0.14
		var h := 58.0 + sin(wx * 0.011) * 26.0 + cos(wx * 0.024 + 1.2) * 14.0
		far_pts.append(Vector2(sx, far_base_y - h))
		far_cols.append(Color(0.42, 0.74, 0.82, 0.62))
	far_pts.append(Vector2(VIEW_W, far_base_y))
	far_cols.append(Color(0.56, 0.82, 0.90, 0.55))
	draw_polygon(far_pts, far_cols)

	# Soft sculpted sunlit clouds drifting smoothly
	for i in range(8):
		var cx := fposmod(float(i) * 145.0 - cam_x * 0.20 + clock * 6.5, VIEW_W + 150.0) - 75.0
		var cy := 44.0 + float((i * 37) % 66)
		_draw_hd_bg_cloud(Vector2(cx, cy), 1.02 if i % 2 == 0 else 0.76)

	# Smooth curved emerald foreground hills with sunlit rims (ZERO staircase rectangles!)
	var hill_off := fposmod(cam_x * 0.34, 240.0)
	for i in range(-1, 5):
		var hx := float(i) * 240.0 - hill_off
		_draw_smooth_hill(Vector2(hx + 68.0, far_base_y), 98.0, 74.0, Color(0.24, 0.72, 0.45), Color(0.14, 0.54, 0.34))
		_draw_smooth_hill(Vector2(hx + 178.0, far_base_y), 72.0, 48.0, Color(0.32, 0.80, 0.48), Color(0.18, 0.62, 0.38))

	# Polished wooden welcome signpost at start (col 4)
	var sign_x := 4.5 * TILE - cam_x
	if sign_x > -40.0 and sign_x < VIEW_W + 40.0:
		var sy := float(GROUND_ROW) * TILE
		_draw_rounded_rect(Rect2(sign_x - 3.5, sy - 28.0, 7.0, 28.0), 2.0, Color(0.48, 0.29, 0.16))
		_draw_rounded_rect(Rect2(sign_x - 20.0, sy - 44.0, 40.0, 20.0), 4.0, Color(0.54, 0.33, 0.17))
		_draw_rounded_rect(Rect2(sign_x - 18.0, sy - 42.0, 36.0, 16.0), 3.0, Color(0.86, 0.64, 0.36))
		# Crisp smooth arrow
		draw_line(Vector2(sign_x - 10.0, sy - 34.0), Vector2(sign_x + 9.0, sy - 34.0), Color(0.28, 0.16, 0.08), 3.0, true)
		var arr := PackedVector2Array([
			Vector2(sign_x + 12.0, sy - 34.0),
			Vector2(sign_x + 4.0, sy - 39.5),
			Vector2(sign_x + 4.0, sy - 28.5),
		])
		draw_colored_polygon(arr, Color(0.28, 0.16, 0.08))


func _draw_hd_bg_cloud(p: Vector2, sc: float) -> void:
	var c_sh := Color(0.78, 0.90, 0.99, 0.92)
	var c_hi := Color(1.0, 1.0, 1.0, 0.97)
	# Soft shadow base
	draw_circle(p + Vector2(-16.0, 4.0) * sc, 10.5 * sc, c_sh)
	draw_circle(p + Vector2(0.0, 5.0) * sc, 12.5 * sc, c_sh)
	draw_circle(p + Vector2(16.0, 4.0) * sc, 10.0 * sc, c_sh)
	# Fluffy bright cream puffs
	draw_circle(p + Vector2(-15.0, 1.0) * sc, 10.0 * sc, c_hi)
	draw_circle(p + Vector2(-5.0, -5.0) * sc, 12.5 * sc, c_hi)
	draw_circle(p + Vector2(7.0, -3.5) * sc, 11.5 * sc, c_hi)
	draw_circle(p + Vector2(16.0, 1.5) * sc, 9.2 * sc, c_hi)


func _draw_smooth_hill(base_c: Vector2, half_w: float, h: float, top_col: Color, bot_col: Color) -> void:
	var segs := 20
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var x := base_c.x + lerpf(-half_w, half_w, u)
		var y := base_c.y - sin(u * PI) * h
		pts.append(Vector2(x, y))
		cols.append(bot_col.lerp(top_col, pow(sin(u * PI), 0.7)))
	draw_polygon(pts, cols)
	# Subtle sunlit rim along left-top slope
	var rim := PackedVector2Array()
	for i in range(2, segs - 4):
		var u := float(i) / float(segs)
		rim.append(Vector2(base_c.x + lerpf(-half_w, half_w, u), base_c.y - sin(u * PI) * h + 1.5))
	if rim.size() >= 2:
		draw_polyline(rim, top_col.lightened(0.24), 2.0, true)


func _draw_tiles() -> void:
	var c0 := maxi(0, int(floor(cam_x / TILE)) - 1)
	var c1 := mini(WORLD_COLS - 1, int(ceil((cam_x + VIEW_W) / TILE)) + 1)
	for r in range(WORLD_ROWS):
		for c in range(c0, c1 + 1):
			var tid := int(tiles[r][c])
			if tid == 0:
				continue
			var bump := float(block_bumps.get(Vector2i(c, r), 0.0))
			var by := -sin(bump * PI) * 8.0 if bump > 0.0 else 0.0
			var sx := float(c) * TILE - cam_x
			var sy := float(r) * TILE + by
			match tid:
				1:
					_draw_ground_tile(sx, sy, r == GROUND_ROW, c)
				2:
					_draw_brick_tile(sx, sy)
				3:
					_draw_question_tile(sx, sy)
				4:
					_draw_used_tile(sx, sy)
				5:
					_draw_pipe_body_tile(sx, sy, c)
				6:
					_draw_pipe_top_tile(sx, sy, c)
				7:
					_draw_stair_tile(sx, sy)


func _draw_ground_tile(x: float, y: float, is_top: bool, col_idx: int) -> void:
	# Smooth warm terracotta soil with organic pebbles
	_draw_vgrad_rect(Rect2(x, y, TILE + 0.5, TILE + 0.5), Color(0.68, 0.41, 0.24), Color(0.54, 0.30, 0.16))
	draw_circle(Vector2(x + 6.5, y + 12.5), 3.0, Color(0.76, 0.49, 0.30, 0.65))
	draw_circle(Vector2(x + 17.5, y + 17.5), 2.8, Color(0.46, 0.24, 0.13, 0.62))
	draw_circle(Vector2(x + 15.0, y + 8.5), 2.0, Color(0.78, 0.54, 0.34, 0.50))
	if is_top:
		# Lush multi-tone scalloped grass turf overhanging soil cleanly!
		_draw_vgrad_rect(Rect2(x, y, TILE + 0.5, 7.5), Color(0.42, 0.90, 0.44), Color(0.18, 0.68, 0.28))
		draw_circle(Vector2(x + 4.5, y + 7.2), 3.6, Color(0.18, 0.68, 0.28))
		draw_circle(Vector2(x + 12.0, y + 7.6), 4.0, Color(0.16, 0.64, 0.26))
		draw_circle(Vector2(x + 19.5, y + 7.0), 3.4, Color(0.18, 0.68, 0.28))
		draw_line(Vector2(x, y + 1.0), Vector2(x + TILE, y + 1.0), Color(0.66, 0.98, 0.58), 1.8, true)
		# Occasional cute tiny wildflower dot on the meadow!
		if col_idx % 5 == 2:
			draw_circle(Vector2(x + 12.0, y - 2.0), 2.4, Color(1.0, 0.95, 0.65))
			draw_circle(Vector2(x + 12.0, y - 2.0), 1.0, Color(1.0, 0.62, 0.22))


func _draw_brick_tile(x: float, y: float) -> void:
	_draw_rounded_rect(Rect2(x + 0.5, y + 0.5, TILE - 1.0, TILE - 1.0), 2.5, Color(0.32, 0.15, 0.09))
	_draw_rounded_rect(Rect2(x + 1.5, y + 1.5, 9.8, 9.8), 2.0, Color(0.84, 0.42, 0.23))
	_draw_rounded_rect(Rect2(x + 12.7, y + 1.5, 9.8, 9.8), 2.0, Color(0.84, 0.42, 0.23))
	draw_line(Vector2(x + 2.5, y + 2.4), Vector2(x + 10.2, y + 2.4), Color(0.96, 0.64, 0.44), 1.5, true)
	draw_line(Vector2(x + 13.7, y + 2.4), Vector2(x + 21.4, y + 2.4), Color(0.96, 0.64, 0.44), 1.5, true)
	_draw_rounded_rect(Rect2(x + 1.5, y + 12.7, 4.8, 9.8), 1.8, Color(0.76, 0.36, 0.19))
	_draw_rounded_rect(Rect2(x + 7.5, y + 12.7, 9.5, 9.8), 2.0, Color(0.84, 0.42, 0.23))
	_draw_rounded_rect(Rect2(x + 18.2, y + 12.7, 4.3, 9.8), 1.8, Color(0.76, 0.36, 0.19))


func _draw_question_tile(x: float, y: float) -> void:
	var pulse := 0.5 + 0.5 * sin(clock * 5.2)
	var gold_t := Color(1.0, 0.88, 0.32).lerp(Color(1.0, 0.95, 0.56), pulse)
	var gold_b := Color(0.92, 0.64, 0.12).lerp(Color(0.98, 0.74, 0.20), pulse)
	_draw_rounded_rect(Rect2(x + 0.5, y + 0.5, TILE - 1.0, TILE - 1.0), 3.5, Color(0.42, 0.22, 0.05))
	_draw_vgrad_rect(Rect2(x + 2.0, y + 2.0, TILE - 4.0, TILE - 4.0), gold_t, gold_b)
	draw_line(Vector2(x + 3.0, y + 2.8), Vector2(x + TILE - 3.0, y + 2.8), Color(1.0, 0.99, 0.82), 1.5, true)
	for rv in [Vector2(4.5, 4.5), Vector2(19.5, 4.5), Vector2(4.5, 19.5), Vector2(19.5, 19.5)]:
		draw_circle(Vector2(x + rv.x, y + rv.y), 1.2, Color(0.52, 0.28, 0.06))
	var f := ui_font if ui_font else ThemeDB.fallback_font
	draw_string(f, Vector2(x + 1.0, y + 18.5), "?", HORIZONTAL_ALIGNMENT_CENTER, int(TILE), 16, Color(0.42, 0.20, 0.04))
	draw_string(f, Vector2(x, y + 17.5), "?", HORIZONTAL_ALIGNMENT_CENTER, int(TILE), 16, Color(1.0, 0.99, 0.95))


func _draw_used_tile(x: float, y: float) -> void:
	_draw_rounded_rect(Rect2(x + 0.5, y + 0.5, TILE - 1.0, TILE - 1.0), 3.0, Color(0.28, 0.20, 0.16))
	_draw_vgrad_rect(Rect2(x + 2.0, y + 2.0, TILE - 4.0, TILE - 4.0), Color(0.66, 0.52, 0.40), Color(0.52, 0.39, 0.29))
	for rv in [Vector2(4.5, 4.5), Vector2(19.5, 4.5), Vector2(4.5, 19.5), Vector2(19.5, 19.5)]:
		draw_circle(Vector2(x + rv.x, y + rv.y), 1.1, Color(0.32, 0.22, 0.16))


func _draw_pipe_body_tile(x: float, y: float, col: int) -> void:
	# Cylindrical shaded glossy emerald warp pipe (left half: bright specular band; right half: deep shade!)
	var is_left := (_get_tile(col - 1, GROUND_ROW - 1) != 5)
	if is_left:
		_draw_hgrad_rect(Rect2(x, y, 8.0, TILE + 0.5), Color(0.08, 0.48, 0.18), Color(0.46, 0.94, 0.48))
		_draw_hgrad_rect(Rect2(x + 8.0, y, 6.0, TILE + 0.5), Color(0.68, 1.0, 0.66), Color(0.24, 0.78, 0.32))
		_draw_hgrad_rect(Rect2(x + 14.0, y, 10.5, TILE + 0.5), Color(0.24, 0.78, 0.32), Color(0.14, 0.62, 0.24))
		draw_line(Vector2(x + 0.8, y), Vector2(x + 0.8, y + TILE), Color(0.04, 0.28, 0.10), 1.6)
	else:
		_draw_hgrad_rect(Rect2(x, y, 14.0, TILE + 0.5), Color(0.14, 0.62, 0.24), Color(0.08, 0.44, 0.16))
		_draw_hgrad_rect(Rect2(x + 14.0, y, 10.0, TILE + 0.5), Color(0.08, 0.44, 0.16), Color(0.05, 0.32, 0.12))
		draw_line(Vector2(x + TILE - 0.8, y), Vector2(x + TILE - 0.8, y + TILE), Color(0.04, 0.24, 0.09), 1.6)


func _draw_pipe_top_tile(x: float, y: float, col: int) -> void:
	var is_left := (_get_tile(col - 1, int(round(y / TILE))) != 6)
	var lx := x - (3.0 if is_left else 0.0)
	var lw := TILE + 3.0
	if is_left:
		_draw_hgrad_rect(Rect2(lx, y, 10.0, TILE), Color(0.09, 0.54, 0.20), Color(0.56, 0.98, 0.54))
		_draw_hgrad_rect(Rect2(lx + 10.0, y, 17.5, TILE), Color(0.64, 1.0, 0.62), Color(0.15, 0.66, 0.26))
	else:
		_draw_hgrad_rect(Rect2(lx, y, lw, TILE), Color(0.15, 0.66, 0.26), Color(0.05, 0.34, 0.13))
	draw_line(Vector2(lx, y + 1.5), Vector2(lx + lw, y + 1.5), Color(0.68, 1.0, 0.68), 2.2)
	draw_line(Vector2(lx, y + TILE - 1.5), Vector2(lx + lw, y + TILE - 1.5), Color(0.04, 0.30, 0.11), 2.2)
	if is_left:
		draw_line(Vector2(lx + 0.8, y), Vector2(lx + 0.8, y + TILE), Color(0.04, 0.28, 0.10), 1.8)
	else:
		draw_line(Vector2(lx + lw - 0.8, y), Vector2(lx + lw - 0.8, y + TILE), Color(0.04, 0.26, 0.09), 1.8)


func _draw_stair_tile(x: float, y: float) -> void:
	_draw_rounded_rect(Rect2(x + 0.5, y + 0.5, TILE - 1.0, TILE - 1.0), 3.0, Color(0.28, 0.18, 0.14))
	_draw_vgrad_rect(Rect2(x + 2.0, y + 2.0, TILE - 4.0, TILE - 4.0), Color(0.90, 0.70, 0.48), Color(0.66, 0.44, 0.26))
	_draw_rounded_rect(Rect2(x + 5.0, y + 5.0, TILE - 10.0, TILE - 10.0), 2.0, Color(0.84, 0.62, 0.42))
	draw_line(Vector2(x + 3.0, y + 2.8), Vector2(x + TILE - 3.0, y + 2.8), Color(0.98, 0.86, 0.68), 1.5, true)


func _draw_clouds_platforms() -> void:
	for cl in moving_clouds:
		var cp: Vector2 = cl["pos"] - Vector2(cam_x, 0.0)
		var hw: float = float(cl["half_w"])
		if cp.x + hw < -25.0 or cp.x - hw > VIEW_W + 25.0:
			continue
		# Fluffy sculpted smiling cloud platform
		var puff_count := 6
		for i in range(puff_count):
			var u := float(i) / float(puff_count - 1)
			var px := lerpf(cp.x - hw + 10.0, cp.x + hw - 10.0, u)
			var pr := 11.0 + sin(u * PI) * 4.5
			draw_circle(Vector2(px, cp.y + 6.5), pr, Color(0.64, 0.84, 0.98))
		for i in range(puff_count):
			var u := float(i) / float(puff_count - 1)
			var px := lerpf(cp.x - hw + 10.0, cp.x + hw - 10.0, u)
			var pr := 10.5 + sin(u * PI) * 4.5
			draw_circle(Vector2(px, cp.y + 2.5), pr, Color(1.0, 1.0, 1.0))
		# Cute smiling face in center
		draw_circle(Vector2(cp.x - 9.0, cp.y + 3.5), 2.2, Color(0.18, 0.28, 0.42))
		draw_circle(Vector2(cp.x + 9.0, cp.y + 3.5), 2.2, Color(0.18, 0.28, 0.42))
		draw_circle(Vector2(cp.x - 13.5, cp.y + 6.0), 2.5, Color(1.0, 0.62, 0.74, 0.65))
		draw_circle(Vector2(cp.x + 13.5, cp.y + 6.0), 2.5, Color(1.0, 0.62, 0.74, 0.65))
		draw_arc(Vector2(cp.x, cp.y + 5.0), 4.0, 0.15 * PI, 0.85 * PI, 10, Color(0.24, 0.34, 0.48), 1.6, true)


func _draw_checkpoint_flag() -> void:
	var fx := (float(checkpoint_col) + 0.5) * TILE - cam_x
	if fx < -30.0 or fx > VIEW_W + 30.0:
		return
	var base_y := float(GROUND_ROW) * TILE
	_draw_rounded_rect(Rect2(fx - 2.0, base_y - 56.0, 4.0, 56.0), 1.5, Color(0.92, 0.95, 0.99))
	_draw_rounded_rect(Rect2(fx - 6.0, base_y - 6.0, 12.0, 6.0), 2.0, Color(0.46, 0.50, 0.58))
	var fcol := Color(1.0, 0.38, 0.60) if checkpoint_active else Color(0.40, 0.64, 0.94)
	var fy := base_y - (53.0 if checkpoint_active else 30.0)
	var wave := sin(clock * 6.5) * 2.5
	var fpts := PackedVector2Array([
		Vector2(fx + 2.0, fy),
		Vector2(fx + 26.0, fy + 6.0 + wave),
		Vector2(fx + 2.0, fy + 14.0),
	])
	draw_colored_polygon(fpts, fcol)
	draw_circle(Vector2(fx, base_y - 57.0), 4.2, Color(1.0, 0.86, 0.28))


func _draw_goal_flagpole_and_castle() -> void:
	var fx := (float(FLAGPOLE_COL) + 0.5) * TILE - cam_x
	var base_y := float(GROUND_ROW - 1) * TILE + flagpole_offset_y
	var top_y := 2.0 * TILE + flagpole_offset_y

	# Detailed warm stone mini-castle at cols 90..94
	var cx := 90.0 * TILE - cam_x
	if cx < VIEW_W + 80.0 and cx > -160.0:
		var gy := float(GROUND_ROW) * TILE
		_draw_vgrad_rect(Rect2(cx, gy - 72.0, 96.0, 72.0), Color(0.88, 0.58, 0.40), Color(0.74, 0.44, 0.28))
		_draw_vgrad_rect(Rect2(cx + 18.0, gy - 104.0, 60.0, 36.0), Color(0.92, 0.64, 0.46), Color(0.80, 0.50, 0.34))
		for b in range(5):
			_draw_rounded_rect(Rect2(cx + float(b) * 20.0, gy - 82.0, 14.0, 12.0), 2.0, Color(0.94, 0.68, 0.48))
		for b in range(3):
			_draw_rounded_rect(Rect2(cx + 18.0 + float(b) * 22.0, gy - 114.0, 15.0, 12.0), 2.0, Color(0.96, 0.72, 0.52))
		# Arched castle gate
		draw_rect(Rect2(cx + 34.0, gy - 34.0, 28.0, 34.0), Color(0.16, 0.13, 0.22))
		draw_circle(Vector2(cx + 48.0, gy - 34.0), 14.0, Color(0.16, 0.13, 0.22))
		_draw_smooth_heart(Vector2(cx + 48.0, gy - 86.0), 8.5, Color(1.0, 0.44, 0.68))

	if fx < -40.0 or fx > VIEW_W + 40.0:
		return

	if state != "broken_out" and state != "reunion_done":
		_draw_hgrad_rect(Rect2(fx - 3.0, top_y, 6.0, base_y - top_y), Color(1.0, 1.0, 1.0), Color(0.66, 0.76, 0.88))
		draw_circle(Vector2(fx, top_y - 3.0), 8.0, Color(1.0, 0.82, 0.20))
		draw_circle(Vector2(fx - 2.2, top_y - 5.2), 3.0, Color(1.0, 0.98, 0.80))
		var flag_y := top_y + 10.0
		var wv := sin(clock * 7.5) * 3.0
		var b_pts := PackedVector2Array([
			Vector2(fx + 3.0, flag_y),
			Vector2(fx + 36.0, flag_y + 2.0 + wv),
			Vector2(fx + 32.0, flag_y + 18.0 + wv),
			Vector2(fx + 3.0, flag_y + 19.0),
		])
		draw_colored_polygon(b_pts, Color(1.0, 0.36, 0.58))
		_draw_smooth_heart(Vector2(fx + 17.0, flag_y + 10.0 + wv * 0.35), 5.5, Color(1.0, 0.96, 0.88))


func _draw_coins() -> void:
	for c in floating_coins:
		if c["taken"]:
			continue
		var cp: Vector2 = c["pos"] - Vector2(cam_x, 0.0)
		if cp.x < -20.0 or cp.x > VIEW_W + 20.0:
			continue
		var bob := sin(clock * 4.5 + float(c["phase"])) * 3.5
		var spin_rx := maxf(2.0, absf(cos(clock * 3.8 + float(c["phase"]))) * 6.8)
		var center := Vector2(cp.x, cp.y + bob)
		# Smooth elliptical spinning gold coin!
		var pts_o := PackedVector2Array()
		var pts_i := PackedVector2Array()
		for i in range(16):
			var a := float(i) / 16.0 * TAU
			pts_o.append(center + Vector2(cos(a) * (spin_rx + 1.2), sin(a) * 8.6))
			pts_i.append(center + Vector2(cos(a) * spin_rx, sin(a) * 7.4))
		draw_colored_polygon(pts_o, Color(0.68, 0.40, 0.06))
		draw_colored_polygon(pts_i, Color(1.0, 0.85, 0.22))
		if spin_rx > 3.2:
			draw_line(center + Vector2(0, -4.0), center + Vector2(0, 4.0), Color(1.0, 0.97, 0.76), 1.8, true)


func _draw_enemies() -> void:
	for en in enemies:
		var ep: Vector2 = en["pos"] - Vector2(cam_x, 0.0)
		if ep.x < -30.0 or ep.x > VIEW_W + 30.0:
			continue
		if not en["alive"]:
			if float(en["squish"]) > 0.0:
				var col := Color(0.28, 0.80, 0.36) if en["kind"] == "frog" else Color(0.66, 0.32, 0.86)
				_draw_rounded_rect(Rect2(ep.x - 13.0, ep.y - 5.5, 26.0, 5.5), 2.5, col)
			continue
		var hop := absf(sin(float(en["phase"]))) * (7.5 if en["kind"] == "frog" else 2.5)
		var y := ep.y - hop
		var look_x := -1.2 if float(en["vx"]) < 0.0 else 1.2
		if en["kind"] == "frog":
			# Cute rounded HD Emerald Jump-Frog
			draw_circle(Vector2(ep.x, y - 9.5), 11.0, Color(0.20, 0.74, 0.32))
			draw_circle(Vector2(ep.x, y - 6.5), 7.2, Color(0.80, 0.97, 0.66))
			draw_circle(Vector2(ep.x - 6.0, y - 18.0), 4.6, Color(0.20, 0.74, 0.32))
			draw_circle(Vector2(ep.x + 6.0, y - 18.0), 4.6, Color(0.20, 0.74, 0.32))
			draw_circle(Vector2(ep.x - 6.0, y - 18.0), 3.3, Color(1, 1, 1))
			draw_circle(Vector2(ep.x + 6.0, y - 18.0), 3.3, Color(1, 1, 1))
			draw_circle(Vector2(ep.x - 6.0 + look_x, y - 18.0), 1.6, Color(0.08, 0.12, 0.16))
			draw_circle(Vector2(ep.x + 6.0 + look_x, y - 18.0), 1.6, Color(0.08, 0.12, 0.16))
			_draw_rounded_rect(Rect2(ep.x - 13.5, y - 3.5, 8.0, 3.5), 1.8, Color(0.14, 0.56, 0.22))
			_draw_rounded_rect(Rect2(ep.x + 5.5, y - 3.5, 8.0, 3.5), 1.8, Color(0.14, 0.56, 0.22))
		else:
			# Cute rounded HD Forest Mushroom
			_draw_rounded_rect(Rect2(ep.x - 7.0, y - 11.0, 14.0, 11.0), 4.0, Color(0.96, 0.90, 0.78))
			draw_circle(Vector2(ep.x, y - 14.0), 12.0, Color(0.62, 0.30, 0.86))
			draw_rect(Rect2(ep.x - 12.5, y - 12.0, 25.0, 4.0), Color(0.56, 0.26, 0.78))
			draw_circle(Vector2(ep.x - 6.5, y - 17.5), 2.8, Color(0.99, 0.95, 0.86))
			draw_circle(Vector2(ep.x + 5.5, y - 16.5), 2.5, Color(0.99, 0.95, 0.86))
			draw_circle(Vector2(ep.x + 0.0, y - 22.0), 2.0, Color(0.99, 0.95, 0.86))
			draw_circle(Vector2(ep.x - 3.2, y - 6.5), 1.6, Color(0.14, 0.10, 0.18))
			draw_circle(Vector2(ep.x + 3.2, y - 6.5), 1.6, Color(0.14, 0.10, 0.18))


func _draw_hearts() -> void:
	for h in hearts:
		var hp: Vector2 = h["pos"] - Vector2(cam_x, 0.0)
		draw_circle(hp, 9.5, Color(1.0, 0.42, 0.72, 0.25))
		_draw_smooth_heart(hp, 8.2, Color(1.0, 0.30, 0.60))
		_draw_smooth_heart(hp + Vector2(-1.4, -1.4), 3.6, Color(1.0, 0.86, 0.92))


func _draw_smooth_heart(c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(20):
		var a := float(i) / 20.0 * TAU
		var hx := 16.0 * pow(sin(a), 3.0)
		var hy := -(13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a))
		pts.append(c + Vector2(hx, hy) * (r / 16.0))
	draw_colored_polygon(pts, col)


func _draw_hd_partner(sp: Vector2) -> void:
	## Crisp HD 2D illustrated Chibi matching Find U's Boy & Girl characters!
	var sx_s := 1.0 - squash_2d * 0.65
	var sy_s := 1.0 + squash_2d
	draw_set_transform(Vector2(sp.x * (1.0 - sx_s), sp.y * (1.0 - sy_s)), 0.0, Vector2(sx_s, sy_s))
	var flip := float(facing)
	var is_girl := (partner_role == "girl")
	var stride := sin(walk_anim) * 3.4 if (grounded and absf(p_vel.x) > 12.0) else 0.0
	var bob := absf(cos(walk_anim)) * 1.6 if (grounded and absf(p_vel.x) > 12.0) else 0.0
	var base := Vector2(sp.x, sp.y - bob)

	if grounded:
		var sh_pts := PackedVector2Array()
		for i in range(12):
			var a := float(i) / 12.0 * TAU
			sh_pts.append(Vector2(sp.x + cos(a) * 10.0, sp.y - 1.0 + sin(a) * 2.5))
		draw_colored_polygon(sh_pts, Color(0.06, 0.16, 0.14, 0.28))

	# Legs & sneakers
	var pant_col := Color(0.32, 0.44, 0.64) if is_girl else Color(0.76, 0.66, 0.48)
	var shoe_col := Color(0.97, 0.97, 0.99)
	var lx := -4.8 + stride
	var rx := 0.8 - stride
	var ly := -8.0 if grounded else -10.5
	_draw_rounded_rect(Rect2(base.x + lx, base.y + ly, 4.2, 6.2), 1.8, pant_col)
	_draw_rounded_rect(Rect2(base.x + rx, base.y + ly, 4.2, 6.2), 1.8, pant_col)
	_draw_rounded_rect(Rect2(base.x + lx - 1.0, base.y + ly + 4.8, 6.4, 3.4), 1.6, shoe_col)
	_draw_rounded_rect(Rect2(base.x + rx - 1.0, base.y + ly + 4.8, 6.4, 3.4), 1.6, shoe_col)

	# Arms
	var arm_col := Color(0.46, 0.78, 0.96) if is_girl else Color(0.28, 0.31, 0.38)
	var arm_up := (not grounded) or state == "flag_grab" or state == "flag_rocket" or heart_cast_anim > 0.0
	if arm_up:
		_draw_rounded_rect(Rect2(base.x - 11.0, base.y - 22.0, 4.2, 8.5), 2.0, arm_col)
		_draw_rounded_rect(Rect2(base.x + 6.8, base.y - 22.0, 4.2, 8.5), 2.0, arm_col)
	else:
		_draw_rounded_rect(Rect2(base.x - 10.2, base.y - 16.5 - stride * 0.4, 3.8, 7.5), 1.8, arm_col)
		_draw_rounded_rect(Rect2(base.x + 6.4, base.y - 16.5 + stride * 0.4, 3.8, 7.5), 1.8, arm_col)

	# Hoodie torso
	if is_girl:
		_draw_rounded_rect(Rect2(base.x - 8.2, base.y - 18.5, 16.4, 11.5), 4.0, Color(0.42, 0.76, 0.96))
		_draw_rounded_rect(Rect2(base.x - 4.0, base.y - 17.5, 8.0, 10.2), 2.0, Color(0.98, 0.96, 0.90))
		draw_line(Vector2(base.x, base.y - 16.5), Vector2(base.x, base.y - 8.0), Color(0.86, 0.72, 0.50), 1.4)
	else:
		_draw_rounded_rect(Rect2(base.x - 8.2, base.y - 18.5, 16.4, 11.5), 4.0, Color(0.24, 0.27, 0.34))
		# Signature tiny green dual-leaf emblem
		draw_circle(Vector2(base.x + 1.8 * flip, base.y - 12.8), 2.0, Color(0.42, 0.92, 0.50))
		draw_circle(Vector2(base.x + 3.6 * flip, base.y - 13.6), 1.6, Color(0.32, 0.82, 0.42))

	# Head, hair & twin-tails
	var skin := Color(1.0, 0.89, 0.80)
	var hair := Color(0.34, 0.22, 0.16) if is_girl else Color(0.24, 0.18, 0.15)
	if is_girl:
		var tail_b := sin(walk_anim * 1.2) * 2.0
		draw_circle(Vector2(base.x - 10.5, base.y - 21.5 + tail_b), 4.2, hair)
		draw_circle(Vector2(base.x + 10.5, base.y - 21.5 - tail_b), 4.2, hair)
		draw_circle(Vector2(base.x - 9.5, base.y - 24.5 + tail_b), 2.0, Color(0.42, 0.82, 1.0))
		draw_circle(Vector2(base.x + 9.5, base.y - 24.5 - tail_b), 2.0, Color(0.42, 0.82, 1.0))

	# Smooth rounded chibi head
	draw_circle(Vector2(base.x, base.y - 25.0), 8.6, skin)
	# Fluffy hair crown & bangs
	draw_circle(Vector2(base.x, base.y - 28.5), 8.5, hair)
	draw_circle(Vector2(base.x - 6.0, base.y - 27.0), 4.2, hair)
	draw_circle(Vector2(base.x + 6.0, base.y - 27.0), 4.2, hair)
	draw_circle(Vector2(base.x - 2.5, base.y - 28.8), 3.6, hair)
	draw_circle(Vector2(base.x + 2.8, base.y - 28.6), 3.4, hair)
	# Re-draw lower face over hair crown for clean fringe silhouette
	draw_circle(Vector2(base.x, base.y - 23.6), 7.2, skin)
	draw_circle(Vector2(base.x - 5.2, base.y - 28.5), 3.0, hair)
	draw_circle(Vector2(base.x + 0.0, base.y - 29.2), 3.4, hair)
	draw_circle(Vector2(base.x + 5.0, base.y - 28.5), 3.0, hair)

	# Crisp glasses + expressive eyes + rosy cheeks
	var fx := flip * 1.4
	var glass_col := Color(0.88, 0.72, 0.30) if is_girl else Color(0.48, 0.56, 0.66)
	draw_arc(Vector2(base.x - 3.2 + fx, base.y - 24.0), 2.7, 0.0, TAU, 14, glass_col, 1.2, true)
	draw_arc(Vector2(base.x + 3.2 + fx, base.y - 24.0), 2.7, 0.0, TAU, 14, glass_col, 1.2, true)
	draw_line(Vector2(base.x - 0.5 + fx, base.y - 24.0), Vector2(base.x + 0.5 + fx, base.y - 24.0), glass_col, 1.1)
	if fmod(clock * 0.36, 1.0) > 0.94:
		draw_line(Vector2(base.x - 4.4 + fx, base.y - 24.0), Vector2(base.x - 2.0 + fx, base.y - 24.0), Color(0.12, 0.10, 0.16), 1.4)
		draw_line(Vector2(base.x + 2.0 + fx, base.y - 24.0), Vector2(base.x + 4.4 + fx, base.y - 24.0), Color(0.12, 0.10, 0.16), 1.4)
	else:
		draw_circle(Vector2(base.x - 3.2 + fx, base.y - 24.0), 1.4, Color(0.12, 0.10, 0.16))
		draw_circle(Vector2(base.x + 3.2 + fx, base.y - 24.0), 1.4, Color(0.12, 0.10, 0.16))
		draw_circle(Vector2(base.x - 3.6 + fx, base.y - 24.5), 0.5, Color(1, 1, 1))
		draw_circle(Vector2(base.x + 2.8 + fx, base.y - 24.5), 0.5, Color(1, 1, 1))
	draw_circle(Vector2(base.x - 5.6 + fx, base.y - 21.5), 1.6, Color(1.0, 0.56, 0.66, 0.72))
	draw_circle(Vector2(base.x + 5.6 + fx, base.y - 21.5), 1.6, Color(1.0, 0.56, 0.66, 0.72))

	# Cute initial "救我!" bubble before first move
	if not has_moved_once and state == "playing":
		var by := base.y - 48.0 + sin(clock * 4.5) * 2.8
		_draw_rounded_rect(Rect2(base.x - 24.0, by - 7.0, 48.0, 17.0), 5.0, Color(1.0, 0.98, 0.94, 0.96))
		var f := ui_font if ui_font else ThemeDB.fallback_font
		draw_string(f, Vector2(base.x - 24.0, by + 6.0), "救我!", HORIZONTAL_ALIGNMENT_CENTER, 48, 11, Color(0.92, 0.24, 0.48))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sparks_and_popups() -> void:
	for sp in sparks:
		var p: Vector2 = sp["pos"] - Vector2(cam_x, 0.0)
		var sz := float(sp["size"]) * (1.0 - float(sp["age"]) / float(sp["life"]))
		if sz > 0.5:
			draw_circle(p, sz * 0.62, sp["color"])

	var f := ui_font if ui_font else ThemeDB.fallback_font
	for pop in popups:
		var p: Vector2 = pop["pos"] - Vector2(cam_x, 0.0)
		var a := clampf(1.0 - float(pop["age"]) / float(pop["life"]), 0.0, 1.0)
		var c: Color = pop["color"]
		draw_string(f, p + Vector2(-70, 1), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 140, 13, Color(0.06, 0.08, 0.12, a))
		draw_string(f, p + Vector2(-71, 0), str(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 140, 13, Color(c.r, c.g, c.b, a))


func _draw_hd_hud_and_breakout_fx() -> void:
	var f := ui_font if ui_font else ThemeDB.fallback_font
	# Crisp translucent top header bar (ZERO ugly scanlines!)
	draw_rect(Rect2(0, 0, VIEW_W, 25), Color(0.05, 0.11, 0.19, 0.58))
	draw_line(Vector2(0, 25), Vector2(VIEW_W, 25), Color(0.88, 0.84, 0.62, 0.35), 1.0)

	var role_tag := "TA · 女生" if partner_role == "girl" else "TA · 男生"
	var prog_pct := int(round(get_progress_ratio() * 100.0))
	draw_string(f, Vector2(14, 17), "WORLD 8-1   %s" % role_tag, HORIZONTAL_ALIGNMENT_LEFT, 190, 12, Color(0.98, 0.96, 0.88))
	draw_string(f, Vector2(220, 17), "金币 x%02d" % coins, HORIZONTAL_ALIGNMENT_LEFT, 110, 12, Color(1.0, 0.88, 0.36))
	draw_string(f, Vector2(345, 17), "进度 %d%%" % prog_pct, HORIZONTAL_ALIGNMENT_LEFT, 110, 12, Color(0.56, 0.96, 0.78))
	var mode_str := "空中转向" if (not grounded and state == "playing") else ("按住移动" if held_move_dir != 0 else ("存档 ★" if checkpoint_active else "待命"))
	draw_string(f, Vector2(490, 17), mode_str, HORIZONTAL_ALIGNMENT_RIGHT, 136, 12, Color(1.0, 0.82, 0.44) if not grounded else Color(0.84, 0.95, 1.0))

	# Clean shattered pixel-glass breach at the top edge once flagpole punches out!
	if breakout_emitted:
		var bx := shatter_u * VIEW_W
		draw_rect(Rect2(bx - 36, 0, 72, 16), Color(0.04, 0.06, 0.12))
		for k in range(-5, 6):
			var jx := bx + float(k) * 8.0
			var jh := 10.0 + float((abs(k * 7) % 3) * 6)
			draw_rect(Rect2(jx - 3, 0, 6, jh), Color(0.03, 0.05, 0.10))
			draw_rect(Rect2(jx - 3, jh, 6, 2.5), Color(0.62, 0.96, 1.0, 0.9))

	if state == "broken_out":
		var ban_y := 148.0 + sin(clock * 4.5) * 4.0
		_draw_rounded_rect(Rect2(86, ban_y - 22, 468, 44), 6.0, Color(0.05, 0.10, 0.18, 0.86))
		draw_line(Vector2(92, ban_y - 20), Vector2(548, ban_y - 20), Color(1.0, 0.84, 0.36), 2.0)
		draw_line(Vector2(92, ban_y + 20), Vector2(548, ban_y + 20), Color(1.0, 0.84, 0.36), 2.0)
		draw_string(f, Vector2(86, ban_y + 7), "★ 突破次元壁！快跑到键盘上接住 TA！ ★", HORIZONTAL_ALIGNMENT_CENTER, 468, 17, Color(1.0, 0.94, 0.52))
	elif state == "reunion_done":
		var ban_y := 148.0 + sin(clock * 3.2) * 3.0
		_draw_rounded_rect(Rect2(116, ban_y - 24, 408, 52), 6.0, Color(0.10, 0.06, 0.16, 0.86))
		draw_line(Vector2(122, ban_y - 22), Vector2(518, ban_y - 22), Color(1.0, 0.56, 0.78), 2.0)
		draw_line(Vector2(122, ban_y + 24), Vector2(518, ban_y + 24), Color(1.0, 0.56, 0.78), 2.0)
		draw_string(f, Vector2(116, ban_y + 8), "♥  STAGE CLEAR · 跨次元重逢！  ♥", HORIZONTAL_ALIGNMENT_CENTER, 408, 18, Color(1.0, 0.78, 0.88))
