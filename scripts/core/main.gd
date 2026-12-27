extends Node2D

signal pause_requested
signal retry_requested
signal next_level_requested(level_id: String)
signal home_requested
signal level_finished(result: Dictionary)
signal rewarded_requested

const BACKHOE_SCENE := preload("res://scenes/game/backhoe.tscn")
const CONTROL_HUD := preload("res://scripts/ui/control_hud.gd")
const LEVEL_MANAGER := preload("res://scripts/levels/level_manager.gd")
const LOCALIZATION := preload("res://scripts/core/localization.gd")
const PROCEDURAL_AUDIO := preload("res://scripts/core/procedural_audio.gd")
const SOIL_COLORS := [Color("936d3e"), Color("a07843"), Color("87633b"), Color("9a7444")]
const STREAK_WINDOW_SECONDS := 1.5
const STREAK_BLOCKS_PER_REWARD := 6
const STREAK_REWARD_COINS := 3
const STREAK_BONUS_CAP := 30
const SCOOP_REACH := 38.0
const CLEAN_SCOOP_REACH := 13.0
const CLEAN_SCOOP_COIN_BONUS := 1
const CLEAN_SCOOP_COIN_CAP := 20
const CAMERA_SHAKE_OVERSCAN := 24.0

var _backhoe: Node2D
var _hud: Node
var _level_manager: Node
var _locale: RefCounted
var _language := "en"
var _vibration_enabled := true
var _paused := false
var _level_data: Dictionary = {}
var _camera: Camera2D
var _soil_cells: Dictionary = {}
var _particles: Array[Dictionary] = []
var _floating_texts: Array[Dictionary] = []
var _soil_colors: Array = []
var _scoop_target_cell := Vector2i(-1, -1)
var _target_scan_timer := 0.0
var _target_pulse := 0.0
var _truck_zone := Rect2(160.0, 435.0, 230.0, 115.0)
var _truck_position := Vector2(155.0, 448.0)
var _theme := "learn"
var _special_object: Dictionary = {}
var _pipes: Array = []
var _treasure_cell := Vector2i(-1, -1)
var _treasure_found := false
var _treasure_bonus := 0
var _car_blocks_cleared := 0
var _car_freed := false
var _car_freed_age := 0.0
var _initial_soil_count := 0
var _rain_phase := 0.0
var _soil_left := 520.0
var _soil_top := 568.0
var _block_width := 28.0
var _block_height := 20.0
var _soil_columns := 22
var _soil_rows := 6
var _bucket_capacity := 12
var _truck_capacity := 40
var _truck_target := 8
var _time_limit := 120.0
var _time_remaining := 120.0
var _timer_ui_cooldown := 0.0
var _arm_axis := Vector2.ZERO
var _bucket_axis := 0.0
var _drive_axis := 0.0
var _bucket_load := 0
var _truck_load := 0
var _is_finished := false
var _scoop_cooldown := 0.0
var _miss_feedback_cooldown := 0.0
var _vibration_cooldown := 0.0
var _shake_strength := 0.0
var _audio: Node
var _combo_blocks := 0
var _combo_timer := 0.0
var _combo_bonus_coins := 0
var _perfect_dumps := 0
var _clean_scoop_bonus_coins := 0
var _clean_scoops := 0
var _horn_cooldown := 0.0
var _horn_style := "standard"


func _ready() -> void:
	_level_manager = LEVEL_MANAGER.new() as Node
	add_child(_level_manager)
	_audio = PROCEDURAL_AUDIO.new() as Node
	add_child(_audio)
	_language = str(_level_manager.call("get_setting", "language", "en"))
	_vibration_enabled = bool(_level_manager.call("get_setting", "vibration", true))
	_horn_style = str(_level_manager.call("get_selected_cosmetic", "horn"))
	_locale = LOCALIZATION.new(_language) as RefCounted
	var selected_level_id: String = _level_manager.call("get_selected_level_id")
	_level_data = _level_manager.call("load_level", selected_level_id)
	if _level_data.is_empty():
		set_process(false)
		return
	_apply_level_data()
	_seed_soil()

	_camera = Camera2D.new()
	_camera.position = Vector2(640.0, 360.0)
	add_child(_camera)
	_camera.make_current()

	_backhoe = BACKHOE_SCENE.instantiate() as Node2D
	_backhoe.position = Vector2(float(_level_data.get("vehicle_start", {}).get("x", 850.0)), float(_level_data.get("vehicle_start", {}).get("y", 535.0)))
	add_child(_backhoe)
	_backhoe.call("set_skin", str(_level_manager.call("get_selected_cosmetic", "skin")))

	var controls_layer := CanvasLayer.new()
	add_child(controls_layer)
	_hud = CONTROL_HUD.new() as Control
	_hud.set("language", _language)
	controls_layer.add_child(_hud)
	_hud.connect("controls_changed", _on_controls_changed)
	_hud.connect("retry_requested", _retry_level)
	_hud.connect("next_level_requested", _next_level)
	_hud.connect("pause_requested", func() -> void: pause_requested.emit())
	_hud.connect("home_requested", func() -> void: home_requested.emit())
	_hud.connect("rewarded_requested", func() -> void: rewarded_requested.emit())
	_hud.connect("horn_requested", _on_horn_requested)
	_backhoe.call("set_bucket_fill", 0.0)
	_refresh_load_text()
	_refresh_level_text()
	queue_redraw()


func _process(delta: float) -> void:
	if _paused:
		return
	_scoop_cooldown = maxf(0.0, _scoop_cooldown - delta)
	_miss_feedback_cooldown = maxf(0.0, _miss_feedback_cooldown - delta)
	_vibration_cooldown = maxf(0.0, _vibration_cooldown - delta)
	_timer_ui_cooldown = maxf(0.0, _timer_ui_cooldown - delta)
	_horn_cooldown = maxf(0.0, _horn_cooldown - delta)
	_combo_timer = maxf(0.0, _combo_timer - delta)
	_target_scan_timer = maxf(0.0, _target_scan_timer - delta)
	_target_pulse = fposmod(_target_pulse + delta * 1.8, 1.0)
	if _combo_timer <= 0.0:
		_combo_blocks = 0
	if _car_freed:
		_car_freed_age += delta
	_update_particles(delta)
	_update_floating_texts(delta)

	if not _is_finished:
		_time_remaining = maxf(0.0, _time_remaining - delta)
		_rain_phase = fmod(_rain_phase + delta * 190.0, 1280.0)
		var keyboard_bucket := 0.0
		if Input.is_key_pressed(KEY_Q):
			keyboard_bucket -= 1.0
		if Input.is_key_pressed(KEY_E):
			keyboard_bucket += 1.0
		var bucket_input := clampf(_bucket_axis + keyboard_bucket, -1.0, 1.0)
		var bucket_center: Vector2 = _backhoe.call("get_bucket_center_global")
		if _target_scan_timer <= 0.0:
			_update_scoop_target(bucket_center)
			_target_scan_timer = 0.06

		if bucket_input < -0.25 and _bucket_load < _bucket_capacity and _scoop_cooldown <= 0.0:
			_try_scoop(bucket_center)
		if bucket_input > 0.35 and _bucket_load > 0 and _backhoe.call("is_bucket_dumped") and _truck_zone.has_point(bucket_center):
			_dump_into_truck(bucket_center)

		if _is_mission_complete():
			_finish_level()
		elif _time_remaining <= 0.0:
			_finish_level()
		if _timer_ui_cooldown <= 0.0:
			_refresh_level_text()
			_timer_ui_cooldown = 0.1

	if _shake_strength > 0.0:
		_camera.offset = Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength, _shake_strength))
		_shake_strength = maxf(0.0, _shake_strength - delta * 38.0)
	else:
		_camera.offset = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	var sky_color := Color("8fc8d0")
	var hill_color := Color("80aa7a")
	var ground_color := Color("73583f")
	match _theme:
		"rain":
			sky_color = Color("677e88")
			hill_color = Color("63745e")
			ground_color = Color("4e473a")
		"night":
			sky_color = Color("182b3f")
			hill_color = Color("344a4c")
			ground_color = Color("39312b")
		"desert", "treasure":
			sky_color = Color("f0bc79")
			hill_color = Color("d39750")
			ground_color = Color("b98142")
		"village", "wedding":
			sky_color = Color("a8d5d4")
			hill_color = Color("71976a")
			ground_color = Color("765940")
		"crowd":
			sky_color = Color("89c3d2")
			hill_color = Color("749568")
			ground_color = Color("765840")
	draw_rect(Rect2(-CAMERA_SHAKE_OVERSCAN, -CAMERA_SHAKE_OVERSCAN, 1280.0 + CAMERA_SHAKE_OVERSCAN * 2.0, 720.0 + CAMERA_SHAKE_OVERSCAN * 2.0), sky_color)
	for band in range(24):
		var progress := float(band) / 23.0
		var lower_sky := sky_color.darkened(0.2) if _theme == "night" else sky_color.lightened(0.22)
		draw_rect(Rect2(-CAMERA_SHAKE_OVERSCAN, float(band) * 30.0, 1280.0 + CAMERA_SHAKE_OVERSCAN * 2.0, 32.0), sky_color.lerp(lower_sky, progress))
	if _theme == "night":
		for star in range(30):
			var star_x := float((star * 173 + 39) % 1260)
			var star_y := float((star * 71 + 23) % 265)
			draw_circle(Vector2(star_x, star_y), 1.5 if star % 4 == 0 else 1.0, Color("d8e3dc"))
	else:
		draw_circle(Vector2(1060.0, 120.0), 66.0, Color(0.98, 0.83, 0.46, 0.14))
		draw_circle(Vector2(1060.0, 120.0), 49.0, Color("f9d477"))
		_draw_game_cloud(Vector2(235.0, 145.0), 1.0)
		_draw_game_cloud(Vector2(720.0, 205.0), 0.62)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-CAMERA_SHAKE_OVERSCAN, 458.0), Vector2(175.0, 385.0), Vector2(335.0, 460.0), Vector2(510.0, 375.0),
		Vector2(694.0, 452.0), Vector2(880.0, 382.0), Vector2(1050.0, 460.0),
		Vector2(1280.0 + CAMERA_SHAKE_OVERSCAN, 374.0), Vector2(1280.0 + CAMERA_SHAKE_OVERSCAN, 590.0), Vector2(-CAMERA_SHAKE_OVERSCAN, 590.0),
	]), hill_color.darkened(0.12))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-CAMERA_SHAKE_OVERSCAN, 440.0), Vector2(210.0, 330.0), Vector2(395.0, 440.0),
		Vector2(580.0, 345.0), Vector2(780.0, 440.0), Vector2(1045.0, 320.0),
		Vector2(1280.0 + CAMERA_SHAKE_OVERSCAN, 420.0), Vector2(1280.0 + CAMERA_SHAKE_OVERSCAN, 590.0), Vector2(-CAMERA_SHAKE_OVERSCAN, 590.0),
	]), hill_color)
	draw_rect(Rect2(-CAMERA_SHAKE_OVERSCAN, 390.0, 1280.0 + CAMERA_SHAKE_OVERSCAN * 2.0, 185.0), Color(0.85, 0.89, 0.83, 0.055))
	_draw_theme_props()
	if _theme == "night":
		_draw_work_light()
	draw_rect(Rect2(-CAMERA_SHAKE_OVERSCAN, 575.0, 1280.0 + CAMERA_SHAKE_OVERSCAN * 2.0, 145.0 + CAMERA_SHAKE_OVERSCAN), ground_color)
	draw_rect(Rect2(-CAMERA_SHAKE_OVERSCAN, 583.0, 1280.0 + CAMERA_SHAKE_OVERSCAN * 2.0, 137.0 + CAMERA_SHAKE_OVERSCAN), ground_color.darkened(0.12))
	draw_line(Vector2(-CAMERA_SHAKE_OVERSCAN, 575.0), Vector2(1280.0 + CAMERA_SHAKE_OVERSCAN, 575.0), Color("b59462"), 5.0)
	draw_line(Vector2(-CAMERA_SHAKE_OVERSCAN, 582.0), Vector2(1280.0 + CAMERA_SHAKE_OVERSCAN, 582.0), Color("4d4133"), 2.0)
	for stratum in range(4):
		var stratum_y := 606.0 + float(stratum) * 27.0
		draw_line(Vector2(-CAMERA_SHAKE_OVERSCAN, stratum_y), Vector2(1280.0 + CAMERA_SHAKE_OVERSCAN, stratum_y), Color(0.84, 0.72, 0.54, 0.1), 1.0)
	for pebble in range(50):
		var pebble_x := float((pebble * 173 + 47) % 1280)
		var pebble_y := 594.0 + float((pebble * 37) % 115)
		var pebble_size := 2.0 + float(pebble % 3)
		draw_circle(Vector2(pebble_x, pebble_y), pebble_size, Color(0.96, 0.81, 0.59, 0.22))
	if _theme == "rain":
		_draw_ellipse(Vector2(485.0, 590.0), Vector2(48.0, 7.0), Color(0.43, 0.57, 0.59, 0.28))
		_draw_ellipse(Vector2(1015.0, 604.0), Vector2(34.0, 5.0), Color(0.43, 0.57, 0.59, 0.22))
	_draw_truck()
	_draw_pipes()
	_draw_soil()
	_draw_scoop_target()
	_draw_special_object()
	_draw_particles()
	if _theme == "rain":
		_draw_rain()


func _draw_game_cloud(center: Vector2, scale: float) -> void:
	var cloud_color := Color(0.96, 0.99, 0.94, 0.35)
	draw_rect(Rect2(center + Vector2(-48.0, -7.0) * scale, Vector2(96.0, 18.0) * scale), cloud_color)
	draw_circle(center + Vector2(-24.0, -12.0) * scale, 17.0 * scale, cloud_color)
	draw_circle(center + Vector2(2.0, -19.0) * scale, 23.0 * scale, cloud_color)
	draw_circle(center + Vector2(32.0, -11.0) * scale, 16.0 * scale, cloud_color)


func _seed_soil() -> void:
	for row in range(_soil_rows):
		for column in range(_soil_columns):
			if row == 0 and column % 7 == 3:
				continue
			_soil_cells[Vector2i(column, row)] = true
	_initial_soil_count = _soil_cells.size()


func _find_scoop_target(bucket_center: Vector2) -> Dictionary:
	if _bucket_load >= _bucket_capacity:
		return {"cell": Vector2i(-1, -1), "center": Vector2.ZERO, "distance": INF}
	var target_cell := Vector2i(-1, -1)
	var target_center := Vector2.ZERO
	var closest_distance := SCOOP_REACH
	for cell_key in _soil_cells.keys():
		var cell: Vector2i = cell_key
		var cell_center := Vector2(_soil_left + (float(cell.x) + 0.5) * _block_width, _soil_top + (float(cell.y) + 0.5) * _block_height)
		if _is_pipe_cell(cell_center):
			continue
		var distance := bucket_center.distance_to(cell_center)
		if distance < closest_distance:
			closest_distance = distance
			target_cell = cell
			target_center = cell_center
	return {"cell": target_cell, "center": target_center, "distance": closest_distance}


func _update_scoop_target(bucket_center: Vector2) -> void:
	var target: Dictionary = _find_scoop_target(bucket_center)
	_scoop_target_cell = target.get("cell", Vector2i(-1, -1))


func _try_scoop(bucket_center: Vector2) -> void:
	var scooped := 0
	var removed_centers := PackedVector2Array()
	var block_limit := mini(2, _bucket_capacity - _bucket_load)
	for _index in range(block_limit):
		var target: Dictionary = _find_scoop_target(bucket_center)
		var closest_cell: Vector2i = target.get("cell", Vector2i(-1, -1))
		if closest_cell.x < 0:
			break
		_soil_cells.erase(closest_cell)
		var removed_center := Vector2(_soil_left + (float(closest_cell.x) + 0.5) * _block_width, _soil_top + (float(closest_cell.y) + 0.5) * _block_height)
		removed_centers.append(removed_center)
		_on_block_removed(closest_cell, removed_center)
		scooped += 1

	if scooped == 0:
		_scoop_cooldown = 0.08
		if _miss_feedback_cooldown <= 0.0:
			_miss_feedback_cooldown = 1.15
			_backhoe.call("react_to_miss")
			_spawn_floating_text(bucket_center + Vector2(0.0, -26.0), str(_locale.call("text", "bucket_missed")), Color("f5c476"), 19)
			_audio.call("play_tone", 175.0, 0.07, -19.0, "sine")
		return
	var clean_scoop := bucket_center.distance_to(removed_centers[0]) <= CLEAN_SCOOP_REACH

	_bucket_load += scooped
	_scoop_cooldown = 0.16
	var previous_streak_tier := int(_combo_blocks / STREAK_BLOCKS_PER_REWARD)
	_combo_blocks += scooped
	_combo_timer = STREAK_WINDOW_SECONDS
	var current_streak_tier := int(_combo_blocks / STREAK_BLOCKS_PER_REWARD)
	if current_streak_tier > previous_streak_tier:
		var earned_bonus := mini((current_streak_tier - previous_streak_tier) * STREAK_REWARD_COINS, STREAK_BONUS_CAP - _combo_bonus_coins)
		if earned_bonus > 0:
			_combo_bonus_coins += earned_bonus
			_audio.call("play_combo")
			_spawn_floating_text(bucket_center + Vector2(0.0, -40.0), "+%d %s" % [earned_bonus, str(_locale.call("text", "coins"))], Color("ffe17a"), 27)
	_spawn_dig_effect(removed_centers, bucket_center)
	_spawn_floating_text(bucket_center + Vector2(0.0, -8.0), "+%d %s" % [scooped, str(_locale.call("text", "bucket"))], Color("fff0c1"), 23)
	if clean_scoop and _clean_scoop_bonus_coins < CLEAN_SCOOP_COIN_CAP:
		_clean_scoops += 1
		_clean_scoop_bonus_coins += CLEAN_SCOOP_COIN_BONUS
		_spawn_floating_text(bucket_center + Vector2(0.0, -76.0), "%s +%d %s" % [str(_locale.call("text", "clean_scoop")), CLEAN_SCOOP_COIN_BONUS, str(_locale.call("text", "coin_one"))], Color("ffe17a"), 25)
	_trigger_shake(3.0 + float(scooped) * 0.8)
	_vibrate_on_scoop()
	_audio.call("play_dig")
	_backhoe.call("trigger_scoop_recoil", scooped)
	_backhoe.call("set_bucket_fill", float(_bucket_load) / float(_bucket_capacity))
	_target_scan_timer = 0.0
	_update_scoop_target(bucket_center)
	_refresh_load_text()
	_refresh_level_text()


func _dump_into_truck(bucket_center: Vector2) -> void:
	var space_left := _truck_capacity - _truck_load
	if space_left <= 0:
		return
	var dumped := mini(_bucket_load, space_left)
	_bucket_load -= dumped
	_truck_load += dumped
	_spawn_dump_effect(bucket_center, dumped)
	_trigger_shake(6.0)
	_audio.call("play_dump")
	if dumped >= 12:
		_perfect_dumps += 1
		_trigger_shake(9.0)
		_spawn_floating_text(bucket_center + Vector2(0.0, -52.0), "PERFECT! +5 %s" % str(_locale.call("text", "coins")), Color("ffe17a"), 28)
	else:
		_spawn_floating_text(bucket_center + Vector2(0.0, -36.0), "+%d %s" % [dumped, str(_locale.call("text", "truck"))], Color("b9f1cb"), 25)
	if _vibration_enabled and OS.has_feature("android"):
		Input.vibrate_handheld(36, 0.45)
	_backhoe.call("set_bucket_fill", float(_bucket_load) / float(_bucket_capacity))
	_refresh_load_text()


func _refresh_load_text() -> void:
	if _hud != null:
		_hud.call("set_load_status", _soil_cells.size(), _bucket_load, _bucket_capacity, _truck_load, _truck_capacity, _level_manager.call("get_coins"))


func _refresh_level_text() -> void:
	if _hud == null:
		return
	var level_number := int(_level_data.get("number", 1))
	var localized_name := str(_locale.call("text", "level_%02d_name" % level_number))
	var mission_status := _mission_status()
	if _combo_blocks > 0:
		mission_status += " | %s x%d" % [str(_locale.call("text", "dig_streak")), _combo_blocks]
	if _combo_bonus_coins > 0:
		mission_status += "  +%d %s" % [_combo_bonus_coins, str(_locale.call("text", "coins"))]
	if _clean_scoops > 0:
		mission_status += " | %s x%d" % [str(_locale.call("text", "clean_scoop")), _clean_scoops]
	_hud.call("set_level_status", level_number, localized_name, _time_remaining, _truck_target, _truck_load, mission_status)


func _mission_status() -> String:
	match _theme:
		"learn":
			if _truck_load >= _truck_target:
				return str(_locale.call("text", "tutorial_complete"))
			if _bucket_load > 0:
				var bucket_center: Vector2 = _backhoe.call("get_bucket_center_global")
				if _truck_zone.has_point(bucket_center):
					return str(_locale.call("text", "tutorial_dump"))
				return str(_locale.call("text", "tutorial_deliver"))
			return str(_locale.call("text", "tutorial_dig"))
		"wedding":
			return str(_locale.call("text", "wedding_car_free")) if _car_freed else str(_locale.call("text", "dig_near_car"))
		"treasure":
			return "%s: +%d" % [str(_locale.call("text", "treasure_found")), _treasure_bonus] if _treasure_found else str(_locale.call("text", "find_treasure"))
		"pipes":
			return str(_locale.call("text", "pipe_safety"))
		"crowd":
			return "%s  %d" % [str(_locale.call("text", "crowd_cheering")), _crowd_size()]
		_:
			return str(_locale.call("text", "level_%02d_brief" % int(_level_data.get("number", 1))))


func _is_mission_complete() -> bool:
	if _truck_load < _truck_target:
		return false
	if _theme == "wedding" and not _car_freed:
		return false
	if _theme == "treasure" and not _treasure_found:
		return false
	return true


func _apply_level_data() -> void:
	_theme = str(_level_data.get("theme", "learn"))
	_special_object = _level_data.get("special_object", {})
	_perfect_dumps = 0
	_combo_blocks = 0
	_combo_timer = 0.0
	_combo_bonus_coins = 0
	_clean_scoop_bonus_coins = 0
	_clean_scoops = 0
	var pipe_data: Variant = _level_data.get("pipes", [])
	_pipes = pipe_data if pipe_data is Array else []
	_treasure_cell = Vector2i(int(_special_object.get("cell_x", -1)), int(_special_object.get("cell_y", -1)))
	_treasure_bonus = int(_special_object.get("coin_bonus", 0))
	_treasure_found = false
	_car_blocks_cleared = 0
	_car_freed = false
	_car_freed_age = 0.0
	var terrain: Dictionary = _level_data.get("terrain", {})
	_soil_left = float(terrain.get("start_x", 520.0))
	_soil_top = float(terrain.get("top_y", 568.0))
	_soil_columns = int(terrain.get("columns", 22))
	_soil_rows = int(terrain.get("rows", 6))
	_block_width = float(terrain.get("block_width", 28.0))
	_block_height = float(terrain.get("block_height", 20.0))
	_bucket_capacity = int(_level_data.get("bucket_capacity_blocks", 12))
	_truck_capacity = int(_level_data.get("truck_capacity_blocks", 40))
	_truck_target = int(_level_data.get("truck_target_blocks", 8))
	_time_limit = float(_level_data.get("timer_seconds", 120.0))
	_time_remaining = _time_limit
	var truck_data: Dictionary = _level_data.get("truck", {})
	_truck_zone = Rect2(
		float(truck_data.get("zone_x", 160.0)),
		float(truck_data.get("zone_y", 435.0)),
		float(truck_data.get("zone_width", 230.0)),
		float(truck_data.get("zone_height", 115.0))
	)
	_truck_position = Vector2(float(truck_data.get("x", 155.0)), float(truck_data.get("y", 448.0)))
	var color_data: Variant = _level_data.get("soil_colors", [])
	_soil_colors.clear()
	if color_data is Array and not color_data.is_empty():
		for color_code in color_data:
			_soil_colors.append(Color(str(color_code)))
	else:
		match _theme:
			"rain":
				_soil_colors = [Color("554a3b"), Color("66543f"), Color("493d32"), Color("735b40")]
			"night":
				_soil_colors = [Color("463d38"), Color("55473e"), Color("3c3733"), Color("604d40")]
			"desert", "treasure":
				_soil_colors = [Color("c59a59"), Color("d4ad6a"), Color("b78243"), Color("ddb976")]
			_:
				_soil_colors = SOIL_COLORS.duplicate()


func _finish_level() -> void:
	if _is_finished:
		return
	_is_finished = true
	_backhoe.set_process(false)
	_backhoe.call("set_controls", Vector2.ZERO, 0.0, 0.0)
	var elapsed := _time_limit - _time_remaining
	var bonus_coins := _treasure_bonus if _treasure_found else 0
	bonus_coins += _perfect_dumps * 5
	bonus_coins += _combo_bonus_coins
	bonus_coins += _clean_scoop_bonus_coins
	var result: Dictionary = _level_manager.call("finish_level", _level_data, elapsed, _truck_load, bonus_coins, _is_mission_complete())
	_hud.call("show_result", result, int(_level_data.get("number", 1)), OS.has_feature("android"))
	level_finished.emit(result)
	if bool(result.get("completed", false)):
		_audio.call("play_success")
	else:
		_audio.call("play_failure")
	_refresh_load_text()
	queue_redraw()


func _vibrate_on_scoop() -> void:
	if _vibration_enabled and OS.has_feature("android") and _vibration_cooldown <= 0.0:
		Input.vibrate_handheld(28, 0.35)
		_vibration_cooldown = 0.24


func _trigger_shake(strength: float) -> void:
	_shake_strength = maxf(_shake_strength, strength)


func _spawn_dig_effect(removed_centers: PackedVector2Array, bucket_center: Vector2) -> void:
	for removed_center in removed_centers:
		for chunk_index in range(2):
			_add_scoop_chunk(removed_center, bucket_center, randf_range(4.0, 7.0), Color("936d3e") if chunk_index == 0 else Color("b4864d"))
		for _dust_index in range(2):
			var dust_velocity := Vector2(randf_range(-75.0, 75.0), randf_range(-95.0, -25.0))
			_add_particle(removed_center, dust_velocity, 150.0, randf_range(0.24, 0.42), randf_range(2.5, 4.5), false, Color("d4b881"))
	for _index in range(4):
		var bucket_dust_velocity := Vector2(randf_range(-80.0, 80.0), randf_range(-125.0, -45.0))
		_add_particle(bucket_center, bucket_dust_velocity, 210.0, randf_range(0.28, 0.44), randf_range(3.0, 5.0), false, Color("d9bd86"))


func _add_scoop_chunk(origin: Vector2, target: Vector2, chunk_size: float, chunk_color: Color) -> void:
	var start := origin + Vector2(randf_range(-6.0, 6.0), randf_range(-5.0, 5.0))
	var finish := target + Vector2(randf_range(-8.0, 8.0), randf_range(-6.0, 6.0))
	var duration := randf_range(0.2, 0.3)
	_particles.append({
		"position": start,
		"flight_start": start,
		"flight_target": finish,
		"flight_duration": duration,
		"velocity": Vector2.ZERO,
		"gravity": 0.0,
		"age": 0.0,
		"lifetime": duration + 0.06,
		"size": chunk_size,
		"is_lump": true,
		"color": chunk_color,
		"rotation": randf_range(-0.6, 0.6),
	})


func _spawn_dump_effect(origin: Vector2, dumped: int) -> void:
	for _index in range(mini(dumped, 8)):
		var initial_velocity := Vector2(randf_range(-75.0, 75.0), randf_range(-160.0, -35.0))
		_add_particle(origin, initial_velocity, 470.0, randf_range(0.28, 0.5), randf_range(4.0, 6.0), true, Color("9a7444"))
	for _index in range(7):
		_add_particle(origin, Vector2(randf_range(-80.0, 80.0), randf_range(-100.0, -25.0)), 190.0, 0.35, randf_range(2.0, 4.0), false, Color("d4b881"))


func _add_particle(origin: Vector2, velocity: Vector2, gravity: float, lifetime: float, particle_size: float, is_lump: bool, particle_color: Color) -> void:
	_particles.append({
		"position": origin + Vector2(randf_range(-12.0, 12.0), randf_range(-8.0, 8.0)),
		"velocity": velocity,
		"gravity": gravity,
		"age": 0.0,
		"lifetime": lifetime,
		"size": particle_size,
		"is_lump": is_lump,
		"color": particle_color,
	})


func _spawn_floating_text(origin: Vector2, message: String, color: Color, font_size: int) -> void:
	if _floating_texts.size() >= 8:
		_floating_texts.pop_front()
	var stack_count := 0
	for existing in _floating_texts:
		var existing_position: Vector2 = existing.get("position", Vector2.ZERO)
		if float(existing.get("age", 1.0)) < 0.58 and absf(existing_position.x - origin.x) < 150.0 and absf(existing_position.y - origin.y) < 120.0:
			stack_count += 1
	var feedback_origin := origin
	feedback_origin.y = minf(feedback_origin.y, 430.0)
	_floating_texts.append({
		"position": feedback_origin + Vector2(0.0, -float(stack_count) * 76.0),
		"message": message,
		"color": color,
		"font_size": font_size,
		"age": 0.0,
		"lifetime": 0.8,
	})
	if _hud != null:
		_hud.call("set_feedback", _floating_texts)


func _update_floating_texts(delta: float) -> void:
	for index in range(_floating_texts.size() - 1, -1, -1):
		var floating_text: Dictionary = _floating_texts[index]
		var age := float(floating_text["age"]) + delta
		if age >= float(floating_text["lifetime"]):
			_floating_texts.remove_at(index)
			continue
		var position: Vector2 = floating_text["position"]
		floating_text["position"] = position + Vector2(0.0, -38.0 * delta)
		floating_text["age"] = age
		_floating_texts[index] = floating_text
	if _hud != null:
		_hud.call("set_feedback", _floating_texts)


func _update_particles(delta: float) -> void:
	for index in range(_particles.size() - 1, -1, -1):
		var particle: Dictionary = _particles[index]
		var age := float(particle["age"]) + delta
		if age >= float(particle["lifetime"]):
			_particles.remove_at(index)
			continue
		if particle.has("flight_target"):
			var duration := float(particle["flight_duration"])
			var progress := clampf(age / duration, 0.0, 1.0)
			var start: Vector2 = particle["flight_start"]
			var finish: Vector2 = particle["flight_target"]
			var control := start.lerp(finish, 0.5) + Vector2(0.0, -26.0)
			var inverse := 1.0 - progress
			particle["position"] = start * inverse * inverse + control * 2.0 * inverse * progress + finish * progress * progress
			particle["rotation"] = float(particle.get("rotation", 0.0)) + delta * 8.0
		else:
			var velocity: Vector2 = particle["velocity"]
			velocity.y += float(particle["gravity"]) * delta
			particle["velocity"] = velocity
			var particle_position: Vector2 = particle["position"]
			particle["position"] = particle_position + velocity * delta
		particle["age"] = age
		_particles[index] = particle


func _draw_particles() -> void:
	for particle in _particles:
		var particle_color: Color = particle["color"]
		particle_color.a = 1.0 - float(particle["age"]) / float(particle["lifetime"])
		var particle_position: Vector2 = particle["position"]
		var particle_size := float(particle["size"])
		if bool(particle["is_lump"]):
			var angle := float(particle.get("rotation", 0.0))
			var corners := PackedVector2Array()
			for corner in [Vector2(-particle_size, -particle_size), Vector2(particle_size, -particle_size), Vector2(particle_size, particle_size), Vector2(-particle_size, particle_size)]:
				corners.append(particle_position + corner.rotated(angle))
			draw_colored_polygon(corners, particle_color)
		else:
			draw_circle(particle_position, particle_size, particle_color)


func _draw_soil() -> void:
	for cell_key in _soil_cells.keys():
		var cell: Vector2i = cell_key
		var cell_position := Vector2(_soil_left + float(cell.x) * _block_width, _soil_top + float(cell.y) * _block_height)
		var color_index := (cell.x * 3 + cell.y * 2) % _soil_colors.size()
		var depth := float(cell.y) / maxf(float(_soil_rows - 1), 1.0)
		var block_color: Color = (_soil_colors[color_index] as Color).darkened(depth * 0.12)
		var block_size := Vector2(_block_width - 1.0, _block_height - 1.0)
		draw_rect(Rect2(cell_position, block_size), Color("41352c"))
		draw_rect(Rect2(cell_position + Vector2(1.0, 1.0), block_size - Vector2(2.0, 2.0)), block_color)
		draw_line(cell_position + Vector2(2.0, 2.0), cell_position + Vector2(_block_width - 3.0, 2.0), block_color.lightened(0.2), 2.0)
		draw_line(cell_position + Vector2(2.0, 3.0), cell_position + Vector2(2.0, _block_height - 3.0), block_color.lightened(0.1), 1.0)
		draw_line(cell_position + Vector2(2.0, _block_height - 2.0), cell_position + Vector2(_block_width - 2.0, _block_height - 2.0), block_color.darkened(0.28), 2.0)
		var surface_seed := cell.x * 31 + cell.y * 17
		if surface_seed % 3 == 0:
			draw_line(cell_position + Vector2(9.0, 8.0), cell_position + Vector2(13.0, 12.0), block_color.darkened(0.2), 1.0)
		if surface_seed % 5 == 0:
			draw_circle(cell_position + Vector2(21.0, 7.0), 1.2, block_color.lightened(0.16))


func _draw_scoop_target() -> void:
	if _scoop_target_cell.x < 0:
		return
	var target_position := Vector2(_soil_left + float(_scoop_target_cell.x) * _block_width, _soil_top + float(_scoop_target_cell.y) * _block_height)
	var target_center := target_position + Vector2(_block_width, _block_height) * 0.5
	var pulse := 0.5 + sin(_target_pulse * TAU) * 0.5
	draw_rect(Rect2(target_position, Vector2(_block_width - 1.0, _block_height - 1.0)), Color(1.0, 0.79, 0.3, 0.16 + pulse * 0.12))
	draw_rect(Rect2(target_position - Vector2(2.0, 2.0), Vector2(_block_width + 3.0, _block_height + 3.0)), Color("fff0a0"), false, 2.0 + pulse)
	if _backhoe != null:
		var bucket_center: Vector2 = _backhoe.call("get_bucket_center_global")
		draw_line(bucket_center, target_center, Color(1.0, 0.9, 0.58, 0.26 + pulse * 0.28), 1.5 + pulse, true)


func _draw_truck() -> void:
	var truck_offset := _truck_position - Vector2(155.0, 448.0)
	_draw_ellipse(Vector2(309.0, 548.0) + truck_offset, Vector2(166.0, 9.0), Color(0.12, 0.11, 0.09, 0.28))
	draw_rect(Rect2(Vector2(179.0, 531.0) + truck_offset, Vector2(218.0, 15.0)), Color("30383a"))
	draw_line(Vector2(183.0, 536.0) + truck_offset, Vector2(391.0, 536.0) + truck_offset, Color("7c8784"), 3.0)
	draw_rect(Rect2(Vector2(166.0, 478.0) + truck_offset, Vector2(224.0, 68.0)), Color("713e32"))
	draw_rect(Rect2(Vector2(169.0, 481.0) + truck_offset, Vector2(218.0, 61.0)), Color("ad593d"))
	draw_rect(Rect2(Vector2(171.0, 484.0) + truck_offset, Vector2(211.0, 5.0)), Color("d27a53"))
	draw_rect(Rect2(Vector2(166.0, 478.0) + truck_offset, Vector2(224.0, 68.0)), Color("563a32"), false, 3.0)
	for rib in range(7):
		var rib_x := 178.0 + float(rib) * 30.0
		draw_line(Vector2(rib_x, 497.0) + truck_offset, Vector2(rib_x, 531.0) + truck_offset, Color("783f32"), 3.0)
		draw_line(Vector2(rib_x + 3.0, 498.0) + truck_offset, Vector2(rib_x + 3.0, 528.0) + truck_offset, Color(0.96, 0.68, 0.48, 0.34), 1.0)
		draw_circle(Vector2(rib_x + 8.0, 490.0) + truck_offset, 1.8, Color("e2b391"))
		draw_circle(Vector2(rib_x + 8.0, 535.0) + truck_offset, 1.8, Color("e2b391"))
	draw_rect(Rect2(Vector2(155.0, 462.0) + truck_offset, Vector2(244.0, 18.0)), Color("394345"))
	draw_rect(Rect2(Vector2(159.0, 464.0) + truck_offset, Vector2(235.0, 5.0)), Color("adb5ae"))
	draw_rect(Rect2(Vector2(157.0, 470.0) + truck_offset, Vector2(240.0, 7.0)), Color("c47b4c"))
	draw_rect(Rect2(Vector2(159.0, 464.0) + truck_offset, Vector2(5.0, 80.0)), Color("606c6a"))
	draw_rect(Rect2(Vector2(379.0, 478.0) + truck_offset, Vector2(89.0, 68.0)), Color("874733"))
	var cab_points := PackedVector2Array([
		Vector2(388.0, 478.0) + truck_offset, Vector2(406.0, 448.0) + truck_offset,
		Vector2(453.0, 448.0) + truck_offset, Vector2(469.0, 478.0) + truck_offset,
	])
	draw_colored_polygon(cab_points, Color("c26b42"))
	cab_points.append(cab_points[0])
	draw_polyline(cab_points, Color("563a32"), 3.0, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(407.0, 453.0) + truck_offset, Vector2(438.0, 453.0) + truck_offset,
		Vector2(438.0, 475.0) + truck_offset, Vector2(402.0, 475.0) + truck_offset,
	]), Color("6c9da2"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(444.0, 453.0) + truck_offset, Vector2(451.0, 453.0) + truck_offset,
		Vector2(464.0, 475.0) + truck_offset, Vector2(444.0, 475.0) + truck_offset,
	]), Color("527d83"))
	draw_line(Vector2(410.0, 455.0) + truck_offset, Vector2(432.0, 455.0) + truck_offset, Color("c1d8d4"), 2.0)
	draw_line(Vector2(448.0, 456.0) + truck_offset, Vector2(458.0, 472.0) + truck_offset, Color("c1d8d4"), 2.0)
	draw_rect(Rect2(Vector2(410.0, 478.0) + truck_offset, Vector2(3.0, 42.0)), Color("874733"))
	draw_line(Vector2(415.0, 493.0) + truck_offset, Vector2(423.0, 493.0) + truck_offset, Color("e7c28b"), 2.0)
	draw_rect(Rect2(Vector2(461.0, 520.0) + truck_offset, Vector2(17.0, 8.0)), Color("343d3f"))
	draw_rect(Rect2(Vector2(463.0, 508.0) + truck_offset, Vector2(8.0, 8.0)), Color("f5d37a"))
	draw_rect(Rect2(Vector2(458.0, 486.0) + truck_offset, Vector2(11.0, 4.0)), Color("87918c"))
	draw_line(Vector2(457.0, 488.0) + truck_offset, Vector2(467.0, 478.0) + truck_offset, Color("414a4b"), 2.0)
	draw_rect(Rect2(Vector2(184.0, 539.0) + truck_offset, Vector2(208.0, 8.0)), Color("292f31"))
	_draw_truck_wheel(Vector2(224.0, 548.0) + truck_offset)
	_draw_truck_wheel(Vector2(355.0, 548.0) + truck_offset)
	for index in range(_truck_load):
		var column := index % 10
		var row := int(index / 10)
		var block_position := Vector2(170.0 + float(column) * 21.0, 458.0 - float(row) * 8.0) + truck_offset
		draw_rect(Rect2(block_position, Vector2(19.0, 8.0)), Color("4d4033"))
		draw_rect(Rect2(block_position + Vector2(1.0, 1.0), Vector2(17.0, 6.0)), Color("8a6947"))
		draw_line(block_position + Vector2(2.0, 2.0), block_position + Vector2(16.0, 2.0), Color("bd9868"), 1.0)


func _draw_truck_wheel(center: Vector2) -> void:
	draw_circle(center, 28.0, Color("202628"))
	for tread in range(12):
		var angle := TAU * float(tread) / 12.0
		var inner := center + Vector2.RIGHT.rotated(angle) * 23.0
		var outer := center + Vector2.RIGHT.rotated(angle) * 27.0
		draw_line(inner, outer, Color("394244"), 2.0, true)
	draw_circle(center, 17.0, Color("4b5758"))
	draw_circle(center, 12.0, Color("a2aaa5"))
	draw_circle(center, 6.0, Color("596464"))
	for bolt in range(6):
		var angle := TAU * float(bolt) / 6.0
		draw_circle(center + Vector2.RIGHT.rotated(angle) * 9.0, 1.7, Color("d6d8ce"))


func _draw_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for index in range(24):
		var angle := TAU * float(index) / 24.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, color)


func _on_block_removed(cell: Vector2i, cell_center: Vector2) -> void:
	if _theme == "treasure" and not _treasure_found and cell == _treasure_cell:
		_treasure_found = true
		_spawn_treasure_effect(cell_center)
		_trigger_shake(7.0)
	if _theme == "wedding" and not _car_freed:
		var car_position := Vector2(float(_special_object.get("x", 650.0)), float(_special_object.get("y", 534.0)))
		if cell_center.distance_to(car_position) <= 105.0:
			_car_blocks_cleared += 1
			if _car_blocks_cleared >= 5:
				_car_freed = true
				_car_freed_age = 0.0
				_floating_texts.clear()
				_spawn_wedding_celebration(car_position + Vector2(0.0, -30.0))
				_spawn_floating_text(car_position + Vector2(0.0, -58.0), str(_locale.call("text", "wedding_rescue")), Color("ffe17a"), 27)
				_audio.call("play_horn", _horn_style)
				_trigger_shake(7.0)
	_refresh_level_text()


func _spawn_treasure_effect(origin: Vector2) -> void:
	for index in range(16):
		var angle := TAU * float(index) / 16.0
		var velocity := Vector2.RIGHT.rotated(angle) * randf_range(65.0, 155.0)
		_add_particle(origin, velocity, 160.0, randf_range(0.45, 0.7), randf_range(3.0, 5.0), false, Color("ffdc61"))


func _spawn_wedding_celebration(origin: Vector2) -> void:
	var confetti_colors: Array[Color] = [Color("ed6f7f"), Color("f2c14e"), Color("75b59a"), Color("8c83d4"), Color("f1e8cc")]
	for index in range(28):
		var angle := -PI + TAU * float(index) / 28.0
		var speed := randf_range(95.0, 230.0)
		var velocity := Vector2.RIGHT.rotated(angle) * speed + Vector2(0.0, -60.0)
		_add_particle(origin, velocity, 300.0, randf_range(0.65, 1.05), randf_range(3.5, 6.5), false, confetti_colors[index % confetti_colors.size()])


func _is_pipe_cell(point: Vector2) -> bool:
	for pipe in _pipes:
		var pipe_rect := Rect2(float(pipe.get("x", 0.0)), float(pipe.get("y", 0.0)), float(pipe.get("width", 0.0)), float(pipe.get("height", 0.0))).grow(maxf(_block_width, _block_height) * 0.35)
		if pipe_rect.has_point(point):
			return true
	return false


func _draw_theme_props() -> void:
	if _theme == "wedding":
		_draw_wedding_decor()
		if _car_freed:
			_draw_wedding_guests()
	elif _theme == "village":
		_draw_house(75.0, 466.0, Color("c86f4e"))
		_draw_house(1085.0, 454.0, Color("e0b967"))
	elif _theme == "works_yard":
		for stack_index in range(4):
			var crate_position := Vector2(1080.0 + float(stack_index % 2) * 62.0, 494.0 - float(stack_index / 2) * 42.0)
			draw_rect(Rect2(crate_position, Vector2(54.0, 38.0)), Color("9a6944"))
			draw_rect(Rect2(crate_position, Vector2(54.0, 38.0)), Color("543d2d"), false, 3.0)
			draw_line(crate_position + Vector2(7.0, 7.0), crate_position + Vector2(47.0, 31.0), Color("c28b55"), 3.0)
	elif _theme == "desert" or _theme == "treasure":
		_draw_cactus(Vector2(105.0, 575.0))
		_draw_cactus(Vector2(1140.0, 575.0))
	elif _theme == "crowd":
		_draw_crowd()


func _draw_wedding_decor() -> void:
	var garland_start := Vector2(505.0, 344.0)
	var garland_end := Vector2(1045.0, 344.0)
	draw_line(garland_start, Vector2(775.0, 377.0), Color("755048"), 3.0, true)
	draw_line(Vector2(775.0, 377.0), garland_end, Color("755048"), 3.0, true)
	var pennant_colors: Array[Color] = [Color("e66876"), Color("f4c55b"), Color("72b49b"), Color("8e82cf")]
	for index in range(13):
		var ratio := float(index) / 12.0
		var pennant := garland_start.lerp(garland_end, ratio)
		pennant.y += 33.0 * sin(PI * ratio)
		draw_colored_polygon(PackedVector2Array([
			pennant + Vector2(-10.0, 2.0), pennant + Vector2(10.0, 2.0), pennant + Vector2(0.0, 22.0),
		]), pennant_colors[index % pennant_colors.size()])
	for balloon_index in range(4):
		var balloon_position := Vector2(545.0 + float(balloon_index) * 26.0, 430.0 - float(balloon_index % 2) * 8.0)
		var balloon_color := pennant_colors[balloon_index]
		draw_circle(balloon_position, 10.0, balloon_color)
		draw_line(balloon_position + Vector2(0.0, 10.0), balloon_position + Vector2(3.0, 42.0), Color("755048"), 1.5)


func _draw_wedding_guests() -> void:
	var shirt_colors: Array[Color] = [Color("e66876"), Color("f4c55b"), Color("72b49b"), Color("8e82cf"), Color("f1e8cc")]
	for guest in range(11):
		var guest_x := 770.0 + float(guest) * 27.0
		var ground_y := 570.0 + float(guest % 2) * 4.0
		var shirt := shirt_colors[guest % shirt_colors.size()]
		draw_circle(Vector2(guest_x, ground_y - 28.0), 8.0, Color("81573f"))
		draw_circle(Vector2(guest_x - 2.0, ground_y - 30.0), 2.0, Color("f4d0ad"))
		draw_rect(Rect2(guest_x - 8.0, ground_y - 20.0, 16.0, 20.0), shirt)
		draw_line(Vector2(guest_x - 6.0, ground_y - 16.0), Vector2(guest_x - 16.0, ground_y - 35.0), shirt, 4.0, true)
		draw_line(Vector2(guest_x + 6.0, ground_y - 16.0), Vector2(guest_x + 15.0, ground_y - 37.0), shirt, 4.0, true)
		draw_line(Vector2(guest_x - 4.0, ground_y), Vector2(guest_x - 5.0, ground_y + 5.0), Color("34393a"), 3.0, true)
		draw_line(Vector2(guest_x + 4.0, ground_y), Vector2(guest_x + 5.0, ground_y + 5.0), Color("34393a"), 3.0, true)


func _draw_house(x: float, ground_y: float, wall_color: Color) -> void:
	draw_rect(Rect2(x, ground_y - 78.0, 108.0, 78.0), wall_color)
	draw_colored_polygon(PackedVector2Array([
		Vector2(x - 10.0, ground_y - 78.0), Vector2(x + 54.0, ground_y - 130.0), Vector2(x + 118.0, ground_y - 78.0),
	]), Color("704b3e"))
	draw_rect(Rect2(x + 18.0, ground_y - 52.0, 23.0, 28.0), Color("92c2c5"))
	draw_rect(Rect2(x + 67.0, ground_y - 52.0, 23.0, 28.0), Color("92c2c5"))
	draw_rect(Rect2(x + 44.0, ground_y - 52.0, 20.0, 52.0), Color("754a36"))


func _draw_cactus(origin: Vector2) -> void:
	draw_rect(Rect2(origin.x, origin.y - 78.0, 15.0, 78.0), Color("477b53"))
	draw_rect(Rect2(origin.x - 18.0, origin.y - 55.0, 18.0, 10.0), Color("477b53"))
	draw_rect(Rect2(origin.x - 18.0, origin.y - 72.0, 9.0, 27.0), Color("477b53"))
	draw_rect(Rect2(origin.x + 15.0, origin.y - 42.0, 20.0, 10.0), Color("477b53"))
	draw_rect(Rect2(origin.x + 26.0, origin.y - 60.0, 9.0, 28.0), Color("477b53"))


func _crowd_size() -> int:
	return mini(22, 6 + int((_initial_soil_count - _soil_cells.size()) / 4))


func _draw_crowd() -> void:
	var count := _crowd_size()
	for person in range(count):
		var x := 720.0 + float(person) * 24.0
		var y := 426.0 + float(person % 3) * 7.0
		var shirt_color := Color("e8a54e") if person % 2 == 0 else Color("e8ece0")
		draw_circle(Vector2(x, y - 18.0), 7.0, Color("865b3f"))
		draw_rect(Rect2(x - 7.0, y - 11.0, 14.0, 24.0), shirt_color)
		draw_line(Vector2(x - 5.0, y - 7.0), Vector2(x - 12.0, y - 20.0), shirt_color, 4.0)
		draw_line(Vector2(x + 5.0, y - 7.0), Vector2(x + 12.0, y - 21.0), shirt_color, 4.0)


func _draw_work_light() -> void:
	if _backhoe == null:
		return
	var lamp := _backhoe.position + Vector2(52.0, -94.0)
	draw_colored_polygon(PackedVector2Array([
		lamp, Vector2(lamp.x - 210.0, 580.0), Vector2(lamp.x + 115.0, 580.0),
	]), Color(1.0, 0.86, 0.54, 0.12))
	draw_circle(lamp, 9.0, Color("ffe59a"))


func _draw_pipes() -> void:
	for pipe in _pipes:
		var start := Vector2(float(pipe.get("x", 0.0)), float(pipe.get("y", 0.0)))
		var pipe_size := Vector2(float(pipe.get("width", 0.0)), float(pipe.get("height", 12.0)))
		draw_rect(Rect2(start, pipe_size), Color("2d7792"))
		draw_rect(Rect2(start + Vector2(0.0, 2.0), Vector2(pipe_size.x, 3.0)), Color("78c1d4"))
		draw_rect(Rect2(start, pipe_size), Color("1d5269"), false, 2.0)


func _draw_special_object() -> void:
	var object_type := str(_special_object.get("type", ""))
	if object_type == "wedding_car":
		var car_position := Vector2(float(_special_object.get("x", 650.0)), float(_special_object.get("y", 534.0)))
		var lift := -6.0 if _car_freed else 0.0
		if _car_freed and _car_freed_age < 0.8:
			lift -= sin(_car_freed_age / 0.8 * PI) * 18.0
		var body_color := Color("f6eee0") if _car_freed else Color("d8d0c1")
		draw_rect(Rect2(car_position.x - 54.0, car_position.y - 22.0 + lift, 108.0, 30.0), body_color)
		draw_colored_polygon(PackedVector2Array([
			Vector2(car_position.x - 32.0, car_position.y - 22.0 + lift), Vector2(car_position.x - 14.0, car_position.y - 44.0 + lift),
			Vector2(car_position.x + 22.0, car_position.y - 44.0 + lift), Vector2(car_position.x + 42.0, car_position.y - 22.0 + lift),
		]), Color("fff9e8"))
		draw_circle(Vector2(car_position.x - 32.0, car_position.y + 8.0 + lift), 12.0, Color("252b2c"))
		draw_circle(Vector2(car_position.x + 34.0, car_position.y + 8.0 + lift), 12.0, Color("252b2c"))
		for flower in range(7):
			var flower_x := car_position.x - 28.0 + float(flower) * 9.0
			draw_circle(Vector2(flower_x, car_position.y - 48.0 + lift), 3.5, Color("e86d7a"))
		draw_line(Vector2(car_position.x - 48.0, car_position.y - 18.0 + lift), Vector2(car_position.x + 46.0, car_position.y - 18.0 + lift), Color("e5ad55"), 4.0, true)
		draw_circle(Vector2(car_position.x + 48.0, car_position.y - 20.0 + lift), 6.0, Color("e86d7a"))
		draw_circle(Vector2(car_position.x + 54.0, car_position.y - 24.0 + lift), 4.0, Color("f1d26b"))
		draw_circle(Vector2(car_position.x + 54.0, car_position.y - 16.0 + lift), 4.0, Color("f1d26b"))
	elif object_type == "treasure" and _treasure_found:
		var chest_position := Vector2(_soil_left + (float(_treasure_cell.x) + 0.5) * _block_width, _soil_top + (float(_treasure_cell.y) + 0.5) * _block_height)
		draw_rect(Rect2(chest_position - Vector2(18.0, 15.0), Vector2(36.0, 27.0)), Color("a3652d"))
		draw_rect(Rect2(chest_position - Vector2(18.0, 15.0), Vector2(36.0, 27.0)), Color("f4ce51"), false, 3.0)
		draw_rect(Rect2(chest_position - Vector2(3.0, 15.0), Vector2(6.0, 27.0)), Color("f4ce51"))
		draw_circle(chest_position, 4.0, Color("fff1a0"))


func _draw_rain() -> void:
	for drop in range(44):
		var rain_x := fposmod(float(drop * 137) + _rain_phase, 1280.0)
		var rain_y := fposmod(float(drop * 59) + _rain_phase * 0.72, 570.0)
		draw_line(Vector2(rain_x, rain_y), Vector2(rain_x - 7.0, rain_y + 14.0), Color(0.77, 0.87, 0.9, 0.58), 1.5)


func _on_controls_changed(arm_axis: Vector2, bucket_axis: float, drive_axis: float) -> void:
	_arm_axis = arm_axis
	_bucket_axis = bucket_axis
	_drive_axis = drive_axis
	_backhoe.call("set_controls", _arm_axis, _bucket_axis, _drive_axis)


func _on_horn_requested() -> void:
	if _paused or _is_finished or _horn_cooldown > 0.0:
		return
	_horn_cooldown = 0.45
	_audio.call("play_horn", _horn_style)


func _retry_level() -> void:
	retry_requested.emit()


func _next_level(level_id: String) -> void:
	if _level_manager.call("set_selected_level_id", level_id):
		next_level_requested.emit(level_id)


func set_paused(paused: bool) -> void:
	_paused = paused
	_arm_axis = Vector2.ZERO
	_bucket_axis = 0.0
	_drive_axis = 0.0
	if _backhoe != null:
		_backhoe.call("set_controls", Vector2.ZERO, 0.0, 0.0)
		if paused:
			_backhoe.call("stop_motion")
		_backhoe.set_process(not paused)


func set_language(language: String) -> void:
	_language = language
	_locale.call("set_language", language)
	if _hud != null:
		_hud.call("set_language", language)
	_refresh_level_text()
	_refresh_load_text()


func set_vibration_enabled(enabled: bool) -> void:
	_vibration_enabled = enabled


func set_reward_status(status_text: String) -> void:
	if _hud != null:
		_hud.call("set_reward_status", status_text)


func refresh_progress_ui() -> void:
	if _level_manager != null:
		_level_manager.call("reload_progress")
		_refresh_load_text()
