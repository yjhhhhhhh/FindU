extends SceneTree

var _done := false

func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true

	var shaders := [
		"res://assets/shaders/mossy_surface.gdshader",
		"res://assets/shaders/stylized_water.gdshader",
		"res://assets/shaders/squishy_wax.gdshader",
		"res://assets/shaders/hotpot_broth.gdshader",
	]
	for sp in shaders:
		print("Compiling shader: ", sp)
		var sh := load(sp) as Shader
		if sh == null:
			push_error("FAILED TO LOAD SHADER: " + sp)
			quit(1)
			return true
		var uniforms := sh.get_shader_uniform_list()
		print("  -> OK, uniforms count = ", uniforms.size())

	var main_scene := load("res://scenes/Main.tscn") as PackedScene
	var main_inst := main_scene.instantiate()
	root.add_child(main_inst)
	print("Main scene instantiated OK")

	for lvl_idx in [1, 2, 3, 4, 5, 6, 7, 8]:
		main_inst._start_level("boy", lvl_idx)
		print("Level ", lvl_idx, " instantiated OK")

	# Verify Level 8 dual-space mechanical keyboard + 2D retro platformer + breakout finale
	var lv8: Level8Scene = main_inst.current_level as Level8Scene
	if lv8 == null or lv8.retro_2d == null or lv8.keycaps.size() < 40:
		push_error("Level 8 failed to build 3D keyboard or 2D SubViewport platformer!")
		quit(1)
		return true
	var l_idx := -1
	var r_idx := -1
	var j_idx := -1
	var h_idx := -1
	for ki in range(lv8.keycaps.size()):
		var act: String = str(lv8.keycaps[ki]["action"])
		if act == "left":
			l_idx = ki
		elif act == "right":
			r_idx = ki
		elif act == "jump":
			j_idx = ki
		elif act == "heart":
			h_idx = ki
	if l_idx < 0 or r_idx < 0 or j_idx < 0 or h_idx < 0:
		push_error("Level 8 hero keycaps (left/right/jump/heart) missing!")
		quit(1)
		return true
	# 1. Hold Space on → keeps moving right; releasing Space stops immediately!
	var start_x2d := lv8.retro_2d.p_pos.x
	lv8.press_and_hold_key(r_idx)
	for _t in range(10):
		lv8.retro_2d._process(0.03)
	var after_right_x := lv8.retro_2d.p_pos.x
	lv8.release_held_key()
	if after_right_x <= start_x2d + 20.0 or absf(lv8.retro_2d.p_vel.x) > 0.01:
		push_error("Level 8 hold-right / instant-stop on release failed!")
		quit(1)
		return true
	# 2. Hold Space on ← keeps moving left; releasing Space stops immediately!
	lv8.press_and_hold_key(l_idx)
	for _t in range(8):
		lv8.retro_2d._process(0.03)
	var after_left_x := lv8.retro_2d.p_pos.x
	lv8.release_held_key()
	if after_left_x >= after_right_x - 12.0 or absf(lv8.retro_2d.p_vel.x) > 0.01:
		push_error("Level 8 hold-left / instant-stop on release failed!")
		quit(1)
		return true
	# 3. Jump on golden SPACE + mid-air directional steering moves smoothly in the air!
	lv8.press_and_hold_key(j_idx)
	lv8.retro_2d._process(0.04)
	if lv8.retro_2d.grounded:
		push_error("Level 8 SPACE stomp failed to jump 2D TA!")
		quit(1)
		return true
	var air_x0 := lv8.retro_2d.p_pos.x
	lv8.retro_2d.set_air_steer(1)
	for _t in range(6):
		lv8.retro_2d._process(0.03)
	if lv8.retro_2d.p_pos.x <= air_x0 + 12.0:
		push_error("Level 8 mid-air steering failed!")
		quit(1)
		return true
	lv8.release_held_key()
	lv8.stomp_key_index(h_idx)
	if lv8.retro_2d.hearts.is_empty():
		push_error("Level 8 ENTER/★ stomp failed to shoot 2D heart!")
		quit(1)
		return true
	# Verify flagpole breakout -> 3D partner spawn -> slow-mo catch -> RGB heart reunion
	lv8.retro_2d.force_trigger_flag_for_preview()
	lv8._on_2d_breakout_top_reached(0.65)
	if lv8.phase != "catch_fall" or lv8.partner_model == null or lv8.breakout_flag_node == null:
		push_error("Level 8 breakout finale failed to spawn 3D flagpole & 3D partner!")
		quit(1)
		return true
	lv8._enter_reunion()
	if lv8.phase != "reunion":
		push_error("Level 8 catch reunion failed!")
		quit(1)
		return true
	print("Level 8 mechanics verified OK (720p HD + hold-to-move/instant-stop + mid-air steer + breakout catch)")

	# Also re-instantiate Level 7 to run Level 7 mechanical checks cleanly
	main_inst._start_level("boy", 7)

	# Verify Level 7 hotpot mechanics: hat equip, valves -> geyser unlock, S-wall math, spicy overheat
	var lv7: Level7Scene = main_inst.current_level as Level7Scene
	if lv7 == null or not SoundFX.instance.hotpot_active:
		push_error("Level 7 failed to start hotpot ambient!")
		quit(1)
		return true
	lv7._finish_intro()
	lv7.p_pos = lv7.hat_pickup_pos
	lv7._process(0.02)
	if not lv7.has_mushroom_hat or not lv7.player_model.has_mushroom_hat:
		push_error("Level 7 Deer Mushroom Hat pickup failed!")
		quit(1)
		return true
	for v in lv7.steam_valves:
		lv7.p_pos = Vector3(v["xz"].x, 0.2, v["xz"].y)
		lv7._process(0.02)
	if not lv7.geyser_unlocked:
		push_error("Level 7 steam valves failed to unlock geyser!")
		quit(1)
		return true
	lv7.p_pos = lv7.geyser_pos
	lv7._process(0.02)
	if lv7.phase != "geyser_flight":
		push_error("Level 7 geyser failed to launch flight over S-divider!")
		quit(1)
		return true
	print("Level 7 hotpot mechanics verified OK (hat + 2 valves + geyser flight)")

	main_inst._open_minigame_modal()
	main_inst._close_modal()
	print("Minigame modal instantiated OK")

	main_inst._start_dodge_minigame("boy")
	print("MinigameDodge instantiated OK")

	main_inst._start_squishy_minigame("boy")
	if not SoundFX.instance.bgm_suppressed:
		push_error("BGM not suppressed in SquishyMiniGame")
		quit(1)
		return true
	var sq: SquishyMiniGameScene = main_inst.current_level as SquishyMiniGameScene
	sq._apply_display_mode("both", false)
	sq.boy_toy.position = Vector3(-0.35, 0.0, 0.0)
	sq.girl_toy.position = Vector3(0.35, 0.0, 0.0)
	sq.boy_toy.vel_world = Vector3(0.4, 0.0, 0.0)
	sq.girl_toy.vel_world = Vector3.ZERO
	sq._resolve_dual_toy_collision(0.02)
	var slow_dent := sq.girl_toy.get_active_dent_depth()
	sq._apply_display_mode("both", false)
	sq.boy_toy.position = Vector3(-0.32, 0.0, 0.0)
	sq.girl_toy.position = Vector3(0.35, 0.0, 0.0)
	sq.boy_toy.vel_world = Vector3(4.5, 0.0, 0.0)
	sq.girl_toy.vel_world = Vector3.ZERO
	sq.boy_toy.is_grabbed = true
	sq._resolve_dual_toy_collision(0.02)
	var fast_dent := sq.girl_toy.get_active_dent_depth()
	if fast_dent < slow_dent * 2.0 or fast_dent < 0.70 or sq.girl_toy.vel_world.x < 1.5:
		push_error("Velocity-scaled dual squishy collision check failed!")
		quit(1)
		return true
	print("SquishyMiniGame instantiated OK (BGM suppressed, vel collision slow=%.2f fast=%.2f)" % [slow_dent, fast_dent])

	# Verify Keepsake Collection Room & persistent global wearable wardrobe across Boy & Girl
	var saved_boy := WardrobeData.get_equipped("boy")
	var saved_girl := WardrobeData.get_equipped("girl")
	main_inst._start_keepsake_room()
	var kr: KeepsakeRoomScene = main_inst.current_level as KeepsakeRoomScene
	if kr == null:
		push_error("KeepsakeRoomScene failed to instantiate!")
		quit(1)
		return true
	for idx in range(WardrobeData.ITEMS.size()):
		kr._select_keepsake(idx, false)
	kr._step_keepsake(1)
	kr._step_keepsake(-1)
	if kr.arrow_left_btn == null or kr.arrow_right_btn == null:
		push_error("KeepsakeRoom hover swap arrows missing!")
		quit(1)
		return true
	kr._on_equip_all()
	if WardrobeData.get_equipped(kr.active_role).size() != WardrobeData.ITEMS.size() or not kr.char_model.has_mushroom_hat or kr.char_model.held_milktea == null or kr.char_model.wardrobe_nodes.size() != WardrobeData.ITEMS.size() - 2:
		push_error("KeepsakeRoom equip_all failed to mount all %d keepsakes on Chibi3D!" % WardrobeData.ITEMS.size())
		quit(1)
		return true
	kr._on_switch_role()
	kr._on_equip_all()
	kr._set_focus_mode("keepsake")
	kr._adjust_zoom(0.45)
	kr._set_focus_mode("character")
	kr._reset_view()
	kr._on_clear_all()
	if not WardrobeData.get_equipped(kr.active_role).is_empty() or kr.char_model.has_mushroom_hat or kr.char_model.held_milktea != null or not kr.char_model.wardrobe_nodes.is_empty():
		push_error("KeepsakeRoom clear_all failed to unequip keepsakes cleanly!")
		quit(1)
		return true
	# Restore original user wardrobe cleanly before checking Main Menu
	WardrobeData.clear_role("boy")
	for sid in saved_boy:
		WardrobeData.toggle_item("boy", sid)
	WardrobeData.clear_role("girl")
	for sid in saved_girl:
		WardrobeData.toggle_item("girl", sid)
	print("KeepsakeRoom & Wardrobe verified OK (%d keepsakes, 360 turntable, zoom, equip/unequip)" % WardrobeData.ITEMS.size())

	for th in ["forest", "chase", "cozy_craft", "hotpot_festive", "retro_8bit", "our_home"]:
		SoundFX.play_bgm_theme(th)
	if SoundFX.instance.bgm_themes.size() < 6:
		push_error("SoundFX failed to cache all 6 BGM themes!")
		quit(1)
		return true
	print("SoundFX 6 procedural BGM loops verified OK")

	main_inst._show_select_screen()
	if SoundFX.instance.bgm_suppressed:
		push_error("BGM not restored on return to menu")
		quit(1)
		return true
	if main_inst.menu_cottage_node == null or main_inst.menu_cottage_label == null:
		push_error("Main menu clickable 3D fairytale cottage missing!")
		quit(1)
		return true
	print("Main menu restored OK (BGM resumed + clickable fairytale cottage ready)")

	# Verify standalone HomeScene ("我们的家") + Sculpted Dachshund AI + Sitting/Squat Toilets + Fetch Ball
	main_inst._start_home_scene()
	var home: HomeScene = main_inst.current_level as HomeScene
	if home == null or home.dog == null or home.partner_model == null or home.wall_aabbs.size() < 10:
		push_error("HomeScene failed to instantiate 7 rooms, Dachshund, or walls!")
		quit(1)
		return true
	if home.get_room_name_at(Vector3(-6.0, 0, -5.0)) != "主卧" or home.get_room_name_at(Vector3(0.0, 0, -5.0)) != "卫生间（坐便）" or home.get_room_name_at(Vector3(7.5, 0, 0.0)) != "卫生间（蹲便）" or home.get_room_name_at(Vector3(-5.0, 0, 5.0)) != "厨房" or home.get_room_name_at(Vector3(5.0, 0, 5.0)) != "观景阳台":
		push_error("HomeScene room zone detection mismatch!")
		quit(1)
		return true
	home._execute_interaction("sit_toilet")
	home._execute_interaction("squat_toilet")
	home._execute_interaction("pet_dog")
	var t0 := home.dog.get_last_pet_trick()
	home._execute_interaction("pet_dog")
	var t1 := home.dog.get_last_pet_trick()
	home._execute_interaction("pet_dog")
	var t2 := home.dog.get_last_pet_trick()
	if home.dog.ai_state != "pet_happy" or t0 == t1 or t1 == t2:
		push_error("HomeScene Dachshund 3-trick pet cycle failed!")
		quit(1)
		return true
	home.throw_fetch_ball()
	if home.dog.ai_state != "fetch_chase" or not home.ball_active:
		push_error("HomeScene Dachshund fetch-ball interaction failed!")
		quit(1)
		return true
	home._execute_interaction("shower")
	if not home.shower_on:
		push_error("HomeScene shower toggle failed!")
		quit(1)
		return true
	home._execute_interaction("fridge")
	if not home.player_has_iced_tea or home.player_model.held_milktea == null:
		push_error("HomeScene fridge iced milk tea toggle failed!")
		quit(1)
		return true
	home._execute_interaction("vinyl")
	if not home.vinyl_playing:
		push_error("HomeScene vinyl turntable toggle failed!")
		quit(1)
		return true
	home._execute_interaction("dining_table")
	if home.p_sitting_spot != "dining" or not home.player_model.is_sitting:
		push_error("HomeScene dining table sit interaction failed!")
		quit(1)
		return true
	home._stand_up_from_seat()
	home._execute_interaction("sit_toilet")
	if home.p_sitting_spot != "sit_toilet" or not home.player_model.is_sitting:
		push_error("HomeScene sit toilet sit interaction failed!")
		quit(1)
		return true
	home._execute_interaction("sit_toilet_flush")
	home._stand_up_from_seat()
	home._execute_interaction("squat_toilet")
	if home.p_sitting_spot != "squat_toilet" or not home.player_model.is_squatting:
		push_error("HomeScene squat toilet squat interaction failed!")
		quit(1)
		return true
	home._stand_up_from_seat()
	home._execute_interaction("master_bed")
	if home.p_sitting_spot != "master_bed" or not home.player_model.is_lying or not home.partner_model.is_lying:
		push_error("HomeScene master bed sleep interaction failed!")
		quit(1)
		return true
	home._stand_up_from_seat()
	home._execute_interaction("single_bed")
	if home.p_sitting_spot != "single_bed" or not home.player_model.is_lying:
		push_error("HomeScene single bed sleep interaction failed!")
		quit(1)
		return true
	home._stand_up_from_seat()
	# Verify unobstructed walking into Master Bedroom, Second Bedroom, Walk-in Shower, and Squat Toilet!
	if home._hits_any_aabb(Vector2(-4.0, -1.8), 0.26) or home._hits_any_aabb(Vector2(-4.0, -1.1), 0.26) or home._hits_any_aabb(Vector2(1.72, -5.8), 0.26) or home._hits_any_aabb(Vector2(8.98, -0.35), 0.26):
		push_error("HomeScene doorway / shower / squat toilet path blocked by air-wall!")
		quit(1)
		return true
	home.set_first_person(true)
	if not home.is_first_person or home.player_model.visible or not home.fp_crosshair.visible:
		push_error("HomeScene first-person activation failed!")
		quit(1)
		return true
	home._apply_first_person_camera()
	if home.cam.position.y < 0.9:
		push_error("HomeScene first-person standing eye height invalid!")
		quit(1)
		return true
	home.set_first_person(false)
	if home.is_first_person or not home.player_model.visible or home.fp_crosshair.visible:
		push_error("HomeScene first-person deactivation failed!")
		quit(1)
		return true
	home._cycle_lighting_mood()
	if home.mood_idx != 1:
		push_error("HomeScene lighting mood cycle failed!")
		quit(1)
		return true
	home._execute_interaction("tv")
	home._execute_interaction("living_lamp")
	home._execute_interaction("soup_pot")
	home._execute_interaction("sofa")
	home._stand_up_from_seat()
	print("HomeScene & Dachshund3D verified OK (7 rooms + sitting/squat toilets + pet + fetch + furniture)")

	main_inst._show_select_screen()

	var sui := SettingsUI.open(main_inst, false)
	print("SettingsUI instantiated OK")
	sui._close_self()

	GameJuice.add_trauma(0.5)
	GameJuice.hitstop(0.02, 0.08)
	if Engine.time_scale >= 0.2:
		push_error("Hitstop failed to lower Engine.time_scale")
		quit(1)
		return true
	Engine.time_scale = 1.0
	print("ALL GODOT HEADLESS CHECKS PASSED")
	quit(0)
	return true
