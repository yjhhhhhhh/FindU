extends SceneTree

## Run with --script res://tests/verify_models.gd [-- --photos --timings].
## Does not equip items or commit progress. Captures the game camera itself.
var failed := false
var render := false
var snapshots := false
var timings := false
var folder := ""
var app


func _initialize() -> void:
	render = DisplayServer.get_name() != "headless"
	timings = render and "--timings" in OS.get_cmdline_user_args()
	snapshots = render and "--photos" in OS.get_cmdline_user_args()
	if snapshots:
		folder = OS.get_environment("TEMP").path_join("FindU_ModelPass/gallery")
		DirAccess.make_dir_recursive_absolute(folder)
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failed = true
		push_error(msg)


func _frames(count: int) -> void:
	for i in range(count):
		if render:
			await RenderingServer.frame_post_draw
		else:
			await process_frame


func _capture(tag: String, profile := false) -> void:
	await _frames(9 if render else 2)
	if snapshots:
		var frame := root.get_texture().get_image()
		_check(not frame.is_empty(),tag+" missing viewport image")
		_check(frame.save_png(folder.path_join(tag+".png")) == OK,"Failed to save "+tag)
	if timings and profile:
		await _frames(16)
		var samples := PackedFloat64Array()
		for i in range(60):
			var before := Time.get_ticks_usec()
			await _frames(1)
			samples.append((Time.get_ticks_usec()-before)*.001)
		samples.sort()
		print("%s frame median %.2f ms p95 %.2f ms, %d draw calls" % [tag,samples[30],samples[56],Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	if GameJuice.instance:
		for particle in GameJuice.instance._active_particles:
			_check(is_instance_valid(particle.node),tag+" retained a freed particle")
	print("Checked ",tag)


func _run() -> void:
	seed(19811)
	app = load("res://scenes/Main.tscn").instantiate()
	root.add_child(app)
	_check(is_instance_valid(app.menu_diorama_dog),"Menu dog missing")
	await _capture("menu",true)
	for level in range(1,9):
		app._start_level("girl" if level in [2,3,5,6] else "boy",level)
		var scene = app.current_level
		for connection in scene.level_cleared.get_connections():
			scene.level_cleared.disconnect(connection.callable)
		_check(scene.is_inside_tree(),"Scene did not mount")
		await _capture("level%d"%level,level in [1,2,3,8])
		_check(root.get_camera_3d()!=null,"Missing game camera")
		if level<=3:
			var spot: Vector3 = [Vector3(5.54,0,1.35),Vector3(.16,0,12.8),Vector3(16.4,0,14.69)][level-1]
			scene.player.position = spot
			scene.camera.look_at_from_position(spot+Vector3(0,6.8,8.2),spot+Vector3(0,1.1,0),Vector3.UP)
			await _capture("bridge%d"%level if level<3 else "maple")
			var pad = scene.pad_nodes[0].node
			pad.visible = true
			pad.activate()
			_check(pad.lit,"Note step did not light")
		elif level==4:
			scene._begin_chase()
			await _frames(32)
			_check(scene.phase=="chase","Waterfall chase did not start")
			await _capture("falls",true)
		elif level==5:
			scene._enter_craft_phase()
			_check(scene.tray_slots.size()==8,"Bead tray incomplete")
			await _capture("beads",true)
		elif level==6:
			scene._finish_intro_and_start_craft()
			await _frames(60)
			await _capture("tea",true)
		elif level==7:
			scene._finish_intro()
			await _frames(25)
			await _capture("broth",true)
	for i in range(1,9):
		app.cleared_levels[i] = true
	app._start_keepsake_room()
	var room = app.current_level
	await _frames(24)
	await _capture("gallery",true)
	room._set_focus_mode("keepsake")
	room.zoom_level = 1.08
	room._apply_camera_immediate()
	for i in range(WardrobeData.ITEMS.size()):
		room._select_keepsake(i,false)
		room.ks_auto_spin = false
		room.ks_yaw = .18
		room.ks_pitch = .05
		var model = room.keepsake_holder.get_child(-1)
		var box: AABB = model.transform*room._preview_bounds(model)
		_check(box.get_center().length()<.001 and box.size.y<=1.42 and box.size.length()>.20,"Bad preview bounds %d"%i)
		if snapshots:
			await _frames(17)
			await _capture("keepsake%d"%i)
	app._start_dodge_minigame("boy")
	for connection in app.current_level.record_updated.get_connections():
		app.current_level.record_updated.disconnect(connection.callable)
	await _capture("dodge",true)
	app._start_squishy_minigame("girl")
	await _capture("wax",true)
	app._show_select_screen()
	await _frames(8)
	_check(is_instance_valid(app.menu_cottage_node),"Menu failed to reopen")
	app.queue_free()
	await _frames(12)
	print("MODEL CHECKS FAILED" if failed else "ALL MODEL CHECKS PASSED")
	quit(1 if failed else 0)
