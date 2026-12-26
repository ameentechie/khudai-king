extends SceneTree

const MAIN_SCENE := preload("res://scenes/main.tscn")
const SAVE_PATH := "user://khudai_king_save.json"
const LOCALIZATION := preload("res://scripts/core/localization.gd")
const LEVEL_MANAGER := preload("res://scripts/levels/level_manager.gd")
const CONTROL_HUD := preload("res://scripts/ui/control_hud.gd")

var _save_existed := false
var _saved_bytes := PackedByteArray()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_save_existed = FileAccess.file_exists(SAVE_PATH)
	if _save_existed:
		_saved_bytes = FileAccess.get_file_as_bytes(SAVE_PATH)

	var app := MAIN_SCENE.instantiate() as Control
	root.add_child(app)
	await process_frame
	_check(str(app.get("_screen")) == "splash", "project opens on splash")
	var data_manager := LEVEL_MANAGER.new() as Node
	root.add_child(data_manager)
	for level_number in range(1, 11):
		var level_id := "level_%02d" % level_number
		var level_data: Dictionary = data_manager.call("load_level", level_id)
		_check(str(level_data.get("id", "")) == level_id, "%s JSON identity is valid" % level_id)
		_check(int(level_data.get("number", 0)) == level_number, "%s JSON number is valid" % level_id)
		_check(int(level_data.get("timer_seconds", 0)) > 0, "%s has a timer" % level_id)
		_check(int(level_data.get("truck_target_blocks", 0)) > 0, "%s has a truck target" % level_id)
	data_manager.queue_free()

	var start_button := _find_button(app, "TAP TO START")
	_check(start_button != null, "splash start button exists")
	_check(start_button.focus_mode == Control.FOCUS_ALL, "splash navigation supports keyboard focus")
	start_button.pressed.emit()
	await process_frame
	_check(str(app.get("_screen")) == "home", "start button opens home")
	app.call("_show_level_select")
	_check(str(app.get("_screen")) == "level_select", "level select opens")
	app.call("_show_garage")
	_check(str(app.get("_screen")) == "garage", "garage opens")
	app.call("_show_settings", false)
	_check(str(app.get("_screen")) == "settings", "settings opens")
	var level_manager_from_app: Node = app.get("_level_manager")
	var initial_sound_enabled := bool(level_manager_from_app.call("get_setting", "sound", true))
	app.call("_toggle_setting", "sound", false)
	_check(AudioServer.is_bus_mute(0) == initial_sound_enabled, "sound setting mutes the master bus")
	app.call("_toggle_setting", "sound", false)
	_check(bool(level_manager_from_app.call("get_setting", "sound", true)) == initial_sound_enabled, "sound setting persists its state")
	app.call("_show_home")

	var play_button := _find_button(app, "PLAY")
	_check(play_button != null, "home play button exists")
	play_button.pressed.emit()
	await process_frame
	_check(str(app.get("_screen")) == "game", "play button opens gameplay")

	var game := app.get("_game") as Node
	_check(game != null, "gameplay scene exists")
	var level_data: Dictionary = game.get("_level_data")
	_check(not level_data.is_empty(), "level JSON loaded")
	var game_hud: Control = game.get("_hud")
	var horn_button := game_hud.get("_horn_button") as Button
	_check(horn_button != null, "selected horn has an in-game control")
	horn_button.pressed.emit()
	_check(float(game.get("_horn_cooldown")) > 0.0, "horn control triggers with a cooldown")
	var horn_cooldown := float(game.get("_horn_cooldown"))
	horn_button.pressed.emit()
	_check(is_equal_approx(float(game.get("_horn_cooldown")), horn_cooldown), "horn cooldown prevents repeated triggering")
	var level_manager := LEVEL_MANAGER.new() as Node
	root.add_child(level_manager)
	var result: Dictionary = level_manager.call("finish_level", level_data, 1.0, int(level_data.get("truck_target_blocks", 8)))
	_check(bool(result.get("completed", false)), "level completes at its target")
	_check(int(result.get("stars", 0)) == 3, "fast clear earns three stars")
	_check(bool(level_manager.call("is_level_unlocked", "level_02")), "clear unlocks the next level")
	level_manager.queue_free()

	var soil_cells: Dictionary = game.get("_soil_cells")
	_check(not soil_cells.is_empty(), "soil blocks seeded")

	var cell: Vector2i = soil_cells.keys()[0]
	var scoop_point := Vector2(
		float(game.get("_soil_left")) + (float(cell.x) + 0.5) * float(game.get("_block_width")),
		float(game.get("_soil_top")) + (float(cell.y) + 0.5) * float(game.get("_block_height")),
	)
	game.call("_try_scoop", scoop_point)
	_check(int(game.get("_bucket_load")) > 0, "bucket collects nearby soil")
	for attempt in range(6):
		if int(game.get("_combo_blocks")) >= 6:
			break
		var remaining_cells: Array = soil_cells.keys()
		if remaining_cells.is_empty():
			break
		var next_cell: Vector2i = remaining_cells[0]
		var next_point := Vector2(
			float(game.get("_soil_left")) + (float(next_cell.x) + 0.5) * float(game.get("_block_width")),
			float(game.get("_soil_top")) + (float(next_cell.y) + 0.5) * float(game.get("_block_height")),
		)
		game.set("_scoop_cooldown", 0.0)
		game.call("_try_scoop", next_point)
	_check(int(game.get("_combo_blocks")) >= 6, "quick scoops build a digging streak")
	_check(int(game.get("_combo_bonus_coins")) == 3, "digging streak awards a bounded coin bonus")
	var mission_label := game_hud.get("_mission_label") as Label
	var streak_text := str(game.get("_locale").call("text", "dig_streak"))
	_check(mission_label.text.contains(streak_text), "digging streak is shown in the localized HUD")
	game.set("_combo_timer", 0.1)
	game.call("_process", 0.2)
	_check(int(game.get("_combo_blocks")) == 0, "digging streak expires after its timer")

	var backhoe := game.get("_backhoe") as Node2D
	var starting_x := backhoe.position.x
	backhoe.call("set_controls", Vector2(1.0, 0.0), 0.0, 1.0)
	backhoe.call("_process", 0.1)
	_check(backhoe.position.x > starting_x, "drive control moves the loader")
	_check(float(backhoe.get("_boom_angle")) > -3.05, "arm control moves with hydraulic easing")
	backhoe.position.x = 520.0
	backhoe.set("_boom_angle", -2.3)
	backhoe.set("_bucket_angle", 1.15)
	var bucket_point: Vector2 = backhoe.call("get_bucket_center_global")
	var truck_zone: Rect2 = game.get("_truck_zone")
	_check(truck_zone.has_point(bucket_point), "raised bucket reaches truck zone")
	game.call("_dump_into_truck", bucket_point)
	_check(int(game.get("_truck_load")) > 0, "truck receives the bucket load")
	game.call("_refresh_level_text")
	var mission_progress := game_hud.get("_mission_progress") as ProgressBar
	_check(mission_progress.value > 0.0, "truck delivery updates the mission progress bar")

	app.call("_show_pause")
	_check(str(app.get("_screen")) == "pause", "pause screen opens")
	_check(not backhoe.is_processing(), "vehicle stops while paused")
	_check(is_zero_approx(float(backhoe.get("_drive_velocity"))), "pause clears vehicle momentum")
	app.call("_resume_game")
	_check(str(app.get("_screen")) == "game", "resume returns to gameplay")
	_check(backhoe.is_processing(), "vehicle resumes after pause")

	for language in ["en", "hi", "ml", "ar"]:
		var locale := LOCALIZATION.new(language) as RefCounted
		_check(str(locale.call("text", "play")) != "play", "%s strings load" % language)
		_check(str(locale.call("text", "horn")) != "horn", "%s horn label loads" % language)
		_check(str(locale.call("text", "dig_streak")) != "dig_streak", "%s streak label loads" % language)
		_check(bool(locale.call("is_rtl")) == (language == "ar"), "%s direction is set" % language)

	var small_viewport := SubViewport.new()
	small_viewport.size = Vector2i(360, 240)
	root.add_child(small_viewport)
	var responsive_hud := CONTROL_HUD.new() as Control
	small_viewport.add_child(responsive_hud)
	await process_frame
	responsive_hud.call("show_result", {"completed": false, "stars": 0, "coins_earned": 0, "coins_total": 0}, 1, false)
	var result_overlay := responsive_hud.get_child(responsive_hud.get_child_count() - 1) as ColorRect
	var result_panel := result_overlay.get_child(0).get_child(0) as PanelContainer
	var result_scroll := result_panel.get_child(0) as ScrollContainer
	_check(result_panel.custom_minimum_size.x <= 360.0, "result panel fits a narrow viewport")
	_check(result_scroll.custom_minimum_size.y < 216.0, "result content scrolls within a short viewport")
	small_viewport.queue_free()
	await process_frame

	var malformed_save := {
		"version": 1,
		"coins": -50,
		"selected_level_id": "missing_level",
		"unlocked_levels": ["level_01"],
		"settings": {"language": "bad", "sound": "not-a-bool", "vibration": false},
		"owned_skins": ["classic"],
		"selected_skin": "missing_skin",
		"owned_horns": ["standard"],
		"selected_horn": "missing_horn",
		"level_records": {
			"level_01": {"best_stars": 99, "best_time_seconds": -20.0, "clears": -4},
			"level_02": "malformed",
		},
	}
	var save_file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	save_file.store_string(JSON.stringify(malformed_save))
	save_file.flush()
	save_file.close()
	var safe_manager := LEVEL_MANAGER.new() as Node
	root.add_child(safe_manager)
	await process_frame
	_check(int(safe_manager.call("get_coins")) == 0, "negative save coins are normalized")
	_check(str(safe_manager.call("get_setting", "language", "en")) == "en", "invalid save language is ignored")
	_check(bool(safe_manager.call("get_setting", "vibration", true)) == false, "valid save vibration is preserved")
	_check(str(safe_manager.call("get_selected_cosmetic", "skin")) == "classic", "invalid save skin falls back")
	_check(str(safe_manager.call("get_selected_cosmetic", "horn")) == "standard", "invalid save horn falls back")
	_check(int(safe_manager.call("get_best_stars", "level_01")) == 3, "save stars are clamped")
	safe_manager.queue_free()

	_restore_save()
	app.queue_free()
	await process_frame
	await create_timer(0.35).timeout
	print("PASS: 10 level JSON files, menu routes, progression, driving, streak rewards, digging, truck loading, mission progress, horn controls, pause/resume, four locales, keyboard navigation, responsive results, and save validation")
	quit(0)


func _find_button(node: Node, button_text: String) -> Button:
	if node is Button and (node as Button).text == button_text:
		return node as Button
	for child in node.get_children():
		var result := _find_button(child, button_text)
		if result != null:
			return result
	return null


func _check(condition: bool, message: String) -> void:
	if condition:
		return
	_restore_save()
	push_error("FAIL: %s" % message)
	quit(1)


func _restore_save() -> void:
	var absolute_save_path := ProjectSettings.globalize_path(SAVE_PATH)
	if _save_existed:
		var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if file != null:
			file.store_buffer(_saved_bytes)
	else:
		DirAccess.remove_absolute(absolute_save_path)
