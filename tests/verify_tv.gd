extends SceneTree

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var home := HomeScene.new()
	root.add_child(home)
	await process_frame
	home._execute_interaction("sofa")
	var screen: MeshInstance3D = home.furniture_refs["tv_screen"]
	var uv: PackedVector2Array = screen.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		if not uv.has(corner):
			push_error("TV missing frame corner %s" % corner)
			quit(1)
			return
	var player := home.tv_player
	if player.is_playing() or not home.tv_picker.visible:
		quit(1)
		return
	for i in [2, 0, 3, 1, 4]:
		(home.tv_picker.get_child(i+1) as Button).pressed.emit()
		await create_timer(0.25).timeout
		print(i, " ", player.stream.file, " ", player.stream_position)
		if not player.is_playing() or home.tv_channel != i or player.stream_position <= 0:
			quit(1)
			return
		if i < home.TV_CLIPS.size() - 1:
			home._trigger_nearby_interaction()
	var deadline := Time.get_ticks_msec() + 22000
	while not home.tv_picker.visible and Time.get_ticks_msec() < deadline:
		await process_frame
	if not home.tv_picker.visible or player.is_playing() or player.stream != null:
		push_error("TV did not return to selection")
		quit(1)
		return
	home._play_tv_clip(0)
	home._stand_up_from_seat()
	await process_frame
	if player.is_playing() or home.tv_closeup or home.furniture_refs["tv_light"].visible:
		quit(1)
		return
	print("TV playback, clip selection, end of clip and shutdown passed")
	quit()
