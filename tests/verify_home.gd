extends SceneTree

# Run with --script res://tests/verify_home.gd. Add -- --photos for local render checks.
var home: HomeScene
var failed := false


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, description: String) -> void:
	if not condition:
		failed = true
		push_error(description)


func press(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	home._unhandled_input(event)


func photo(filename: String) -> void:
	if "--photos" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return
	home.interact_prompt.get_parent().hide()
	await RenderingServer.frame_post_draw
	var path := OS.get_environment("TEMP").path_join("FindU_Interior")
	DirAccess.make_dir_recursive_absolute(path)
	root.get_texture().get_image().save_png(path.path_join(filename + ".png"))
	home.interact_prompt.get_parent().show()


func motion(dx: float, dy: float) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_visible_rect().get_center()
	event.relative = Vector2(dx,dy)
	event.screen_relative = event.relative
	root.push_input(event, true)


func toggle_pointer() -> void:
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	root.push_input(tab, true)


func check_cursor(locked: bool, label: String) -> void:
	check(home.fp_crosshair.visible == locked, label + " reticle")
	if DisplayServer.get_name() != "headless":
		check(Input.mouse_mode == (Input.MOUSE_MODE_CAPTURED if locked else Input.MOUSE_MODE_VISIBLE), label + " mouse mode")


func check_look() -> void:
	check_cursor(true, "First person")
	var yaw := home.fp_yaw
	var pitch := home.fp_pitch_deg
	motion(110,-60)
	check(home.fp_yaw != yaw and home.fp_pitch_deg > pitch, "Look with no buttons")
	motion(0,1300)
	check(is_equal_approx(home.fp_pitch_deg,-68.0), "Pitch limit")
	home.fp_pitch_deg = pitch
	toggle_pointer()
	check_cursor(false, "Tab")
	yaw = home.fp_yaw
	motion(80,90)
	check(home.fp_yaw == yaw and home.fp_pitch_deg == pitch, "HUD movement rotated camera")
	toggle_pointer()
	check_cursor(true, "Resume look")
	home._set_dog_closeup(true)
	check_cursor(false, "Puppy")
	motion(-120,45)
	check(home.fp_yaw == yaw, "Puppy view movement")
	home._set_dog_closeup(false)
	check_cursor(true, "Leave puppy")
	home._execute_interaction("sofa")
	check_cursor(false, "TV picker")
	yaw = home.fp_yaw
	motion(-120,45)
	check(home.fp_yaw == yaw and home.tv_picker.visible, "TV movement")
	home._stand_up_from_seat()
	check_cursor(true, "Leave TV")
	press(KEY_ESCAPE)
	check_cursor(false, "Pause")
	for ui in home.get_children():
		if ui is SettingsUI:
			ui._close_self()
	await process_frame
	await process_frame
	check_cursor(true, "Continue")
	home._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check_cursor(false, "Focus lost")
	home._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await process_frame
	check_cursor(true, "Focus restored")


func run() -> void:
	var original_msaa := root.msaa_3d
	home = HomeScene.new()
	root.add_child(home)
	await create_timer(.38).timeout
	var dog := home.dog
	check(dog.skeleton != null and dog.skeleton.get_bone_count() == 22, "Dog rig")
	check(home.active_interactable.get("id") == "pet_dog", "Entry interaction")
	await photo("OurHome")
	press(KEY_F)
	await create_timer(.42).timeout
	check(home.dog_closeup and not home.player_model.visible, "Dog portrait mode")
	await photo("Dachshund")
	for i in range(3):
		press(KEY_E)
		await create_timer(.32).timeout
		check(dog.ai_state == "pet_happy" and dog.get_last_pet_trick() == i, "Pet trick %s" % i)
	press(KEY_F)
	await process_frame
	check(not home.dog_closeup and home.player_model.visible, "Restore owner")
	press(KEY_V)
	await create_timer(.32).timeout
	check(home.is_first_person and home.furniture_refs["fridge"].visible, "Eye-level architecture")
	await check_look()
	press(KEY_V)
	check_cursor(false, "Overhead view")
	home.p_pos = Vector3(-5.4,0,-3.4)
	await create_timer(.42).timeout
	check(home.hallway_wall.position.y < -1.9, "Bedroom cutaway")
	for i in range(3):
		press(KEY_L)
		await create_timer(.80).timeout
	check(home.mood_idx == 0, "Lighting states")
	home.p_pos = Vector3(-1.4,0,.95)
	home.p_yaw = 1.55
	dog.position = Vector3(-.3,.023,.34)
	home.throw_fetch_ball()
	var deadline := Time.get_ticks_msec()+5000
	var picked_up := false
	while dog.ai_state.begins_with("fetch") and Time.get_ticks_msec() < deadline:
		await process_frame
		if dog.mouth_ball_node.visible:
			picked_up = true
			check(dog.mouth_ball_node.position.length() > .3, "Ball follows muzzle")
	check(picked_up and home.red_ball.visible and not dog.mouth_ball_node.visible, "Fetch return")
	home._execute_interaction("sofa")
	check(home.tv_picker.visible and not home.tv_player.is_playing(), "Sofa playlist")
	home._play_tv_clip(1)
	await create_timer(.45).timeout
	check(home.tv_player.is_playing() and home.tv_closeup, "Sofa TV")
	await photo("Television")
	home._stand_up_from_seat()
	await process_frame
	home.queue_free()
	await process_frame
	check(root.msaa_3d == original_msaa, "Restore viewport")
	print("Home checks ", "FAILED" if failed else "passed")
	quit(1 if failed else 0)
