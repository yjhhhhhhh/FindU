extends SceneTree
## Run the exported game with --script res://tests/verify_polish.gd in a separate test profile.
var failed := false
var app

func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, note: String) -> void:
	if not condition:
		push_error(note)
		failed = true


func shift(held: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SHIFT
	event.physical_keycode = KEY_SHIFT
	event.pressed = held
	event.shift_pressed = held
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func croaks() -> int:
	var n := 0
	for item in SoundFX.instance.get_children():
		if item is AudioStreamPlayer and item.stream == SoundFX.instance.sfx_streams["frog_croak"]:
			n += 1
	return n


func check_running() -> void:
	app._start_level("girl", 2)
	var level: Level2Scene = app.current_level
	await frames(12)
	var p := level.player
	p.can_move = true
	for held in [false, true, false]:
		shift(held)
		for i in 18:
			Input.action_press("move_right")
			await physics_frame
		var speed := absf(p.velocity.x)
		print("Shift ",held," speed ",speed)
		check(is_equal_approx(speed, 10.85 if held else 7.0), "Running speed")
	Input.action_release("move_right")
	level._on_player_attacked(Vector3(90,0,90),Vector3.FORWARD)
	check(croaks() == 0, "Croak on a miss")
	level._on_player_attacked(level.frogs[0].position,Vector3.FORWARD)
	check(croaks() == 1 and level.frogs_scared > 0, "Hit missing sound")
	var clip: AudioStreamWAV = SoundFX.instance.sfx_streams["frog_croak"]
	check(clip.get_length() > .46, "Croak is too short")
	await create_timer(.35).timeout


func check_gates() -> void:
	app._start_level("boy",3)
	var level = app.current_level
	var gates := [level.gate1_data, level.gate2_data]
	for gate in gates:
		ObstacleBuilder.unlock(gate)
	await create_timer(.82).timeout
	for gate in gates:
		check(not is_instance_valid(gate.collider) and not is_instance_valid(gate.vine_seal), "Gate still locked")
		check(absf(gate.door_l.rotation_degrees.y)>90.0 and absf(gate.door_r.rotation_degrees.y)>90.0,"Doors failed to open")


func check_desserts() -> void:
	app._start_level("girl", 6)
	var level = app.current_level
	level._finish_intro_and_start_craft()
	for i in 5:
		level._begin_dish(i)
		await create_timer(.47).timeout
		level._on_action_press()
		var dish: Dictionary = level.current_dish_data
		if i < 2:
			level.meter_val = .61
			level._process_craft_step(.01)
			var tea = dish.parts.tea
			var top = tea.get_child(1)
			var surface = tea.position.y + top.position.y + top.mesh.height * .5
			var impact = level.POUR_LIP_Y - level.flow_material.get_shader_parameter("fall")
			check(absf(impact-surface)<.008 and level.pour_stream_node.visible, "Stream height")
			level._on_action_release()
			await create_timer(.32).timeout
			check(not level.pour_stream_node.visible, "Pour still visible")
			check(is_equal_approx(top.mesh.height,.396 if i==0 else .288), "Tea height")
		elif i < 4:
			level._add_shave_progress(1.0)
			await create_timer(.36).timeout
			for angle in [0., 1.4, 3.0]:
				level.orbit_yaw = angle
				level._apply_orbit_camera_target()
				level.camera.look_at_from_position(level.cam_pos_target, level.cam_look_target)
				var target: Vector3 = dish.root.to_global(Vector3(.02,.52,.055))
				var screen_pos: Vector2 = level.camera.unproject_position(target)
				level._update_ghost_from_screen_pos(screen_pos)
				check(level.ghost_valid, "Missed ice")
				var projected: Vector2 = level.camera.unproject_position(dish.root.to_global(level.ghost_local_pos))
				check(projected.distance_to(screen_pos) < .5, "Fruit projection")
				var contact := DessertModels3D.rest_on_ice(dish.snow_layers, level.ghost_local_pos, 0)
				check(absf(level.ghost_local_pos.y-contact.y-(.028 if i == 2 else .019))<.003, "Fruit on snow")
			level._place_active_item_at_ghost()
			check(dish.parts.custom_toppings.get_child_count() == 1, "Missing topping")
		else:
			await create_timer(.41).timeout
			level.ghost_valid = false
			level._place_active_item_at_ghost(true)
			check(dish.parts.custom_garnish.get_child_count() == 1, "Missing daisy")


func frames(count: int) -> void:
	for i in count:
		await process_frame


# The toy caps simulation steps at 50 ms. Count simulated seconds, even when
# the window is minimized or VSync is off and the machine runs at 200+ fps.
func simulate(seconds: float) -> void:
	while seconds > 0.0:
		await process_frame
		seconds -= minf(root.get_process_delta_time(), .05)


func check_squeeze() -> void:
	app._start_squishy_minigame("girl")
	var level = app.current_level
	for mode in ["boy","girl","both"]:
		level._apply_display_mode(mode,false)
		var toy = level.active_toys[0]
		await frames(18)
		var click := InputEventMouseButton.new()
		click.position = level.camera.unproject_position(toy.to_global(Vector3(.02,.92,.32)))
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		level._unhandled_input(click)
		await simulate(.42)
		print(mode, " squeeze ", toy.press_squash, " wax ", toy.wax_integrity, " pressed ",level.is_left_down)
		check(toy.press_squash > .18 and toy.wax_integrity < .99, "No visible squeeze")
		var move := InputEventMouseMotion.new()
		move.relative = Vector2(430,-105)
		move.position = click.position + move.relative
		level._unhandled_input(move)
		await simulate(.23)
		print(mode, " drag ", toy.pull.length())
		check(toy.pull.length() > .22, "Stretch beyond screen silhouette")
		click.position = level.hud_buttons[0].get_global_rect().get_center()
		click.pressed = false
		level._input(click)
		await simulate(.91)
		print(mode, " rebound ",toy.press_squash, " pull ", toy.pull.length())
		check(not level.is_left_down and absf(toy.press_squash) < .01 and toy.pull.length() < .01, "Rebound")


func run() -> void:
	seed(226)
	app = load("res://scenes/Main.tscn").instantiate()
	root.add_child(app)
	await check_running()
	await check_gates()
	await check_desserts()
	await check_squeeze()
	app.queue_free()
	await process_frame
	print("Polish tests ", "FAILED" if failed else "passed")
	quit(1 if failed else 0)
