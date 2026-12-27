extends Control

const LEVEL_MANAGER := preload("res://scripts/levels/level_manager.gd")
const LOCALIZATION := preload("res://scripts/core/localization.gd")
const FONT_THEME := preload("res://scripts/ui/font_theme.gd")
const GAMEPLAY_SCENE := preload("res://scenes/game/gameplay.tscn")
const LANGUAGES := ["en", "hi", "ml", "ar"]
const REWARDED_COIN_BONUS := 50
const PROCEDURAL_AUDIO := preload("res://scripts/core/procedural_audio.gd")

var _level_manager: Node
var _locale: RefCounted
var _language := "en"
var _screen := "splash"
var _game: Node
var _game_container: SubViewportContainer
var _overlay: Control
var _active_level_id := "level_01"
var _notice := ""
var _notice_timer := 0.0
var _admob: Node
var _rewarded_request_pending := false
var _rewarded_claimed_for_level := false
var _ads_consent_ready := false
var _ad_privacy_options_required := false
var _audio: Node


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = FONT_THEME.make_theme()
	focus_mode = Control.FOCUS_ALL
	_level_manager = LEVEL_MANAGER.new() as Node
	add_child(_level_manager)
	_audio = PROCEDURAL_AUDIO.new() as Node
	add_child(_audio)
	_language = str(_level_manager.call("get_setting", "language", "en"))
	_apply_sound_setting()
	_locale = LOCALIZATION.new(_language) as RefCounted
	_apply_direction()
	_setup_rewarded_ads()
	show_splash()


func _process(delta: float) -> void:
	var had_notice := not _notice.is_empty()
	_notice_timer = maxf(0.0, _notice_timer - delta)
	if _notice_timer == 0.0:
		_notice = ""
	if had_notice and _notice.is_empty() and _screen == "garage":
		_show_garage()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and _game != null:
		if _screen == "game":
			_show_pause()
		elif _screen == "pause":
			_resume_game()
		elif _screen == "pause_settings":
			_show_pause()
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if _game_container != null:
		return
	for band in range(12):
		var progress := float(band) / 11.0
		var sky_color := Color("72b6c5").lerp(Color("d5e4d0"), progress)
		draw_rect(Rect2(0.0, size.y * progress, size.x, size.y / 11.0 + 2.0), sky_color)
	var sun_position := Vector2(size.x * 0.82, size.y * 0.19)
	draw_circle(sun_position, 68.0, Color(0.98, 0.83, 0.46, 0.12))
	draw_circle(sun_position, 52.0, Color(0.98, 0.83, 0.46, 0.2))
	draw_circle(sun_position, 39.0, Color("f9d477"))
	_draw_menu_cloud(Vector2(size.x * 0.18, size.y * 0.21), 1.0)
	_draw_menu_cloud(Vector2(size.x * 0.51, size.y * 0.13), 0.68)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, size.y * 0.63), Vector2(size.x * 0.12, size.y * 0.48), Vector2(size.x * 0.26, size.y * 0.61),
		Vector2(size.x * 0.42, size.y * 0.43), Vector2(size.x * 0.62, size.y * 0.63), Vector2(size.x * 0.84, size.y * 0.46),
		Vector2(size.x, size.y * 0.59), Vector2(size.x, size.y), Vector2(0.0, size.y),
	]), Color("91b88d"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, size.y * 0.71), Vector2(size.x * 0.16, size.y * 0.56), Vector2(size.x * 0.33, size.y * 0.72),
		Vector2(size.x * 0.5, size.y * 0.57), Vector2(size.x * 0.73, size.y * 0.73), Vector2(size.x, size.y * 0.55),
		Vector2(size.x, size.y), Vector2(0.0, size.y),
	]), Color("80aa7a"))
	draw_rect(Rect2(0.0, size.y * 0.8, size.x, size.y * 0.2), Color("73583f"))
	draw_rect(Rect2(0.0, size.y * 0.8, size.x, 8.0), Color("b59462"))
	for pebble in range(28):
		var pebble_x := float((pebble * 173 + 47) % maxi(1, int(size.x)))
		var pebble_y := size.y * 0.84 + float((pebble * 37) % 78)
		draw_circle(Vector2(pebble_x, pebble_y), 2.5, Color(0.92, 0.79, 0.58, 0.3))
	if _screen in ["splash", "home"]:
		_draw_menu_backhoe()


func _draw_menu_cloud(center: Vector2, scale: float) -> void:
	var cloud_color := Color(0.95, 0.98, 0.91, 0.48)
	draw_rect(Rect2(center + Vector2(-42.0, -8.0) * scale, Vector2(84.0, 20.0) * scale), cloud_color)
	draw_circle(center + Vector2(-19.0, -13.0) * scale, 19.0 * scale, cloud_color)
	draw_circle(center + Vector2(8.0, -20.0) * scale, 24.0 * scale, cloud_color)
	draw_circle(center + Vector2(34.0, -11.0) * scale, 17.0 * scale, cloud_color)


func _draw_menu_backhoe() -> void:
	var art_scale := minf(size.x / 1280.0, size.y / 720.0) * 0.78
	var mirror_for_rtl := bool(_locale.call("is_rtl"))
	var loader_x := size.x * 0.17 if mirror_for_rtl else size.x * 0.83
	var loader_scale := Vector2(-art_scale, art_scale) if mirror_for_rtl else Vector2.ONE * art_scale
	draw_set_transform(Vector2(loader_x, size.y * 0.81), 0.0, loader_scale)
	var outline := Color("26383a")
	var yellow := Color("efb82f")
	var shade := Color("c8871d")

	var shadow_points := PackedVector2Array()
	for index in range(24):
		var angle := TAU * float(index) / 24.0
		shadow_points.append(Vector2(-10.0 + cos(angle) * 145.0, -2.0 + sin(angle) * 10.0))
	draw_colored_polygon(shadow_points, Color(0.12, 0.11, 0.09, 0.28))

	draw_line(Vector2(-111.0, -87.0), Vector2(-158.0, -153.0), outline, 24.0, true)
	draw_line(Vector2(-111.0, -87.0), Vector2(-158.0, -153.0), yellow, 16.0, true)
	draw_line(Vector2(-158.0, -153.0), Vector2(-214.0, -181.0), outline, 19.0, true)
	draw_line(Vector2(-158.0, -153.0), Vector2(-214.0, -181.0), yellow, 12.0, true)
	draw_line(Vector2(-120.0, -53.0), Vector2(-148.0, -121.0), outline, 8.0, true)
	draw_line(Vector2(-120.0, -53.0), Vector2(-148.0, -121.0), Color("c9d0cb"), 3.0, true)
	draw_line(Vector2(-151.0, -125.0), Vector2(-195.0, -162.0), outline, 6.0, true)
	draw_line(Vector2(-151.0, -125.0), Vector2(-195.0, -162.0), Color("c9d0cb"), 2.5, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-215.0, -184.0), Vector2(-238.0, -178.0), Vector2(-230.0, -147.0),
		Vector2(-198.0, -144.0), Vector2(-190.0, -164.0),
	]), Color("525e5e"))
	draw_polyline(PackedVector2Array([
		Vector2(-215.0, -184.0), Vector2(-238.0, -178.0), Vector2(-230.0, -147.0),
		Vector2(-198.0, -144.0), Vector2(-190.0, -164.0),
	]), outline, 4.0, true)
	for tooth in range(3):
		var tooth_x := -232.0 + float(tooth) * 12.0
		draw_line(Vector2(tooth_x, -151.0), Vector2(tooth_x + 3.0, -140.0), Color("d6d8ca"), 3.0, true)

	for wheel_x in [-82.0, 87.0]:
		var wheel_center := Vector2(wheel_x, -32.0)
		draw_circle(wheel_center, 32.0, outline)
		draw_circle(wheel_center, 20.0, Color("677574"))
		draw_circle(wheel_center, 11.0, Color("c1c8c2"))
		draw_circle(wheel_center, 5.0, shade)
		for bolt in range(6):
			var bolt_angle := TAU * float(bolt) / 6.0
			draw_circle(wheel_center + Vector2.RIGHT.rotated(bolt_angle) * 15.0, 2.0, Color("e0e1d8"))

	draw_colored_polygon(PackedVector2Array([
		Vector2(-139.0, -74.0), Vector2(-129.0, -103.0), Vector2(-63.0, -103.0),
		Vector2(-42.0, -75.0), Vector2(73.0, -77.0), Vector2(132.0, -61.0),
		Vector2(127.0, -26.0), Vector2(-136.0, -26.0),
	]), yellow)
	draw_rect(Rect2(-133.0, -48.0, 254.0, 13.0), shade)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-27.0, -71.0), Vector2(-18.0, -140.0), Vector2(45.0, -140.0),
		Vector2(72.0, -71.0),
	]), yellow)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-7.0, -82.0), Vector2(-2.0, -127.0), Vector2(20.0, -127.0), Vector2(23.0, -82.0),
	]), Color("92cbd0"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(29.0, -127.0), Vector2(42.0, -127.0), Vector2(60.0, -82.0), Vector2(29.0, -82.0),
	]), Color("72b9c1"))
	draw_line(Vector2(-6.0, -130.0), Vector2(46.0, -130.0), shade, 6.0, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(72.0, -74.0), Vector2(83.0, -91.0), Vector2(126.0, -78.0),
		Vector2(134.0, -60.0), Vector2(126.0, -43.0), Vector2(73.0, -46.0),
	]), yellow)
	draw_rect(Rect2(91.0, -65.0, 29.0, 4.0), Color("ffe18a"))
	draw_circle(Vector2(123.0, -53.0), 4.0, Color("fff0b0"))
	draw_circle(Vector2(-108.0, -87.0), 12.0, shade)
	draw_circle(Vector2(-108.0, -87.0), 5.0, Color("e4e1d1"))
	draw_circle(Vector2(-158.0, -153.0), 8.0, outline)
	draw_circle(Vector2(-158.0, -153.0), 3.5, Color("c8cfca"))
	draw_circle(Vector2(-5.0, -145.0), 5.0, Color("fff0b0"))
	draw_set_transform(Vector2.ZERO)


func show_splash() -> void:
	_screen = "splash"
	_remove_game()
	_clear_overlay()
	_clear_content()
	var stack := _center_stack()
	_add_title(stack, _t("app_title"), 58)
	_add_label(stack, _t("tagline"), 22, Color("fff1cc"))
	_add_spacer(stack, 22.0)
	_add_button(stack, _t("tap_start"), _show_home, Vector2(310.0, 68.0), true)
	_add_web_support_button(stack)
	queue_redraw()


func _show_home() -> void:
	_screen = "home"
	_clear_overlay()
	_remove_game()
	_clear_content()
	var stack := _center_stack()
	_add_title(stack, _t("app_title"), 50)
	_add_label(stack, _t("tagline"), 19, Color("fff1cc"))
	_add_home_progress(stack)
	_add_spacer(stack, 3.0)
	_add_button(stack, _t("play"), _play_selected_level, Vector2(300.0, 58.0), true)
	_add_button(stack, _t("level_select"), _show_level_select)
	_add_button(stack, _t("garage"), _show_garage)
	_add_button(stack, _t("settings"), func() -> void: _show_settings(false))
	queue_redraw()


func _add_home_progress(stack: VBoxContainer) -> void:
	var selected_level_id := str(_level_manager.call("get_selected_level_id"))
	var selected_number := int(selected_level_id.get_slice("_", 1)) if selected_level_id.contains("_") else 1
	var best_stars := 0
	for level_number in range(1, 11):
		best_stars += int(_level_manager.call("get_best_stars", "level_%02d" % level_number))
	var progress_panel := PanelContainer.new()
	progress_panel.custom_minimum_size = Vector2(0.0, 62.0)
	progress_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.11, 0.15, 0.16, 0.92)
	panel_style.border_color = Color(0.73, 0.62, 0.39, 0.7)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(12)
	panel_style.content_margin_left = 8.0
	panel_style.content_margin_right = 8.0
	panel_style.content_margin_top = 6.0
	panel_style.content_margin_bottom = 6.0
	progress_panel.add_theme_stylebox_override("panel", panel_style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	progress_panel.add_child(row)
	_add_home_stat(row, _t("level"), "%02d / 10" % selected_number)
	_add_home_stat(row, _t("stars"), "%02d / 30" % best_stars)
	_add_home_stat(row, _t("coins"), str(_level_manager.call("get_coins")))
	stack.add_child(progress_panel)


func _add_home_stat(row: HBoxContainer, caption: String, value: String) -> void:
	var cell := VBoxContainer.new()
	cell.alignment = BoxContainer.ALIGNMENT_CENTER
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_constant_override("separation", 1)
	var caption_label := Label.new()
	caption_label.text = caption
	caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption_label.add_theme_font_size_override("font_size", 11)
	caption_label.add_theme_color_override("font_color", Color("c7d0cb"))
	cell.add_child(caption_label)
	var value_label := Label.new()
	value_label.text = value
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value_label.add_theme_font_size_override("font_size", 18)
	value_label.add_theme_color_override("font_color", Color("f5ca4d"))
	cell.add_child(value_label)
	row.add_child(cell)


func _show_level_select() -> void:
	_screen = "level_select"
	_clear_content()
	var stack := _screen_stack()
	_add_screen_heading(stack, _t("level_select"))
	_add_label(stack, "%s: %d" % [_t("coins"), _level_manager.call("get_coins")], 17, Color("fff1cc"))
	var grid := GridContainer.new()
	var compact_layout := get_viewport_rect().size.x < 950.0
	grid.columns = 1 if compact_layout else 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(grid)
	for index in range(1, 11):
		var level_id := "level_%02d" % index
		var name_key := "level_%02d_name" % index
		var level_name := _t(name_key)
		var unlocked := bool(_level_manager.call("is_level_unlocked", level_id))
		var stars := int(_level_manager.call("get_best_stars", level_id))
		var label_text := "%02d  %s" % [index, level_name]
		label_text += "   %s %d/3" % [_t("stars"), stars] if unlocked else "   %s" % _t("locked")
		var level_button_width := minf(410.0, maxf(240.0, get_viewport_rect().size.x - 96.0)) if compact_layout else 410.0
		var button := _make_button(label_text, Vector2(level_button_width, 56.0), false)
		button.disabled = not unlocked
		button.pressed.connect(_start_level.bind(level_id))
		grid.add_child(button)
	_add_back_button(stack, _show_home)
	queue_redraw()


func _show_garage() -> void:
	_screen = "garage"
	_clear_content()
	var stack := _screen_stack()
	_add_screen_heading(stack, _t("garage"))
	_add_label(stack, "%s: %d" % [_t("coins"), _level_manager.call("get_coins")], 18, Color("fff1cc"))
	if not _notice.is_empty():
		_add_label(stack, _notice, 16, Color("ffb49e"))
	_add_label(stack, _t("skins"), 20, Color("f2b928"))
	_add_cosmetic_button(stack, "skin", "classic", "classic_skin", 0)
	_add_cosmetic_button(stack, "skin", "midnight", "midnight_skin", 120)
	_add_cosmetic_button(stack, "skin", "desert", "desert_skin", 250)
	_add_label(stack, _t("horns"), 20, Color("f2b928"))
	_add_cosmetic_button(stack, "horn", "standard", "standard_horn", 0)
	_add_cosmetic_button(stack, "horn", "party", "party_horn", 100)
	_add_cosmetic_button(stack, "horn", "trucker", "truck_horn", 160)
	_add_back_button(stack, _show_home)
	queue_redraw()


func _add_cosmetic_button(stack: VBoxContainer, kind: String, cosmetic_id: String, name_key: String, cost: int) -> void:
	var owned := bool(_level_manager.call("owns_cosmetic", kind, cosmetic_id))
	var selected := str(_level_manager.call("get_selected_cosmetic", kind)) == cosmetic_id
	var suffix := " - %s" % _t("selected")
	if not selected and owned:
		suffix = " - %s" % _t("owned")
	elif not selected:
		suffix = " - %s %d" % [_t("buy"), cost]
	var button := _make_button(_t(name_key) + suffix, Vector2(340.0, 42.0), true)
	button.pressed.connect(_choose_cosmetic.bind(kind, cosmetic_id, cost))
	stack.add_child(button)


func _choose_cosmetic(kind: String, cosmetic_id: String, cost: int) -> void:
	if not bool(_level_manager.call("owns_cosmetic", kind, cosmetic_id)):
		if not bool(_level_manager.call("buy_cosmetic", kind, cosmetic_id, cost)):
			_set_notice(_t("not_enough_coins"))
			_show_garage()
			return
	_level_manager.call("select_cosmetic", kind, cosmetic_id)
	_show_garage()


func _show_settings(from_pause: bool) -> void:
	if from_pause:
		_screen = "pause_settings"
	else:
		_screen = "settings"
	_clear_overlay()
	var panel := _make_modal_panel()
	var stack := _modal_stack(panel)
	_add_screen_heading(stack, _t("settings"))
	var sound_enabled := bool(_level_manager.call("get_setting", "sound", true))
	_add_button(stack, "%s: %s" % [_t("sound"), _t("on") if sound_enabled else _t("off")], func() -> void: _toggle_setting("sound", from_pause), Vector2(280.0, 48.0))
	var vibration_enabled := bool(_level_manager.call("get_setting", "vibration", true))
	_add_button(stack, "%s: %s" % [_t("vibration"), _t("on") if vibration_enabled else _t("off")], func() -> void: _toggle_setting("vibration", from_pause), Vector2(280.0, 48.0))
	if _admob != null and _ad_privacy_options_required:
		_add_button(stack, _t("privacy_options"), _show_ad_privacy_options, Vector2(280.0, 48.0))
	_add_label(stack, _t("language"), 19, Color("f2b928"))
	for language_id in LANGUAGES:
		var lang_key: String = str({"en": "english", "hi": "hindi", "ml": "malayalam", "ar": "arabic"}.get(language_id, "english"))
		var marker := "  [X]" if language_id == _language else ""
		_add_button(stack, _t(lang_key) + marker, _change_language.bind(language_id, from_pause), Vector2(280.0, 42.0))
	var back_action: Callable = func() -> void: _show_pause() if from_pause else _show_home()
	_add_button(stack, _t("back"), back_action, Vector2(280.0, 48.0), true)
	queue_redraw()


func _toggle_setting(key: String, from_pause: bool) -> void:
	var next_value := not bool(_level_manager.call("get_setting", key, true))
	_level_manager.call("set_setting", key, next_value)
	if key == "sound":
		AudioServer.set_bus_mute(0, not next_value)
	if key == "vibration" and _game != null:
		_game.call("set_vibration_enabled", next_value)
	_show_settings(from_pause)


func _apply_sound_setting() -> void:
	var sound_enabled := bool(_level_manager.call("get_setting", "sound", true))
	AudioServer.set_bus_mute(0, not sound_enabled)


func _change_language(language_id: String, from_pause: bool) -> void:
	_language = language_id
	_locale.call("set_language", language_id)
	_level_manager.call("set_setting", "language", language_id)
	_apply_direction()
	if _game != null:
		_game.call("set_language", language_id)
	_show_settings(from_pause)


func _show_pause() -> void:
	if _game == null:
		_show_home()
		return
	_screen = "pause"
	_game.call("set_paused", true)
	_clear_overlay()
	var panel := _make_modal_panel()
	var stack := _modal_stack(panel)
	_add_screen_heading(stack, _t("pause"))
	_add_button(stack, _t("resume"), _resume_game, Vector2(280.0, 54.0), true)
	_add_button(stack, _t("restart"), _restart_game, Vector2(280.0, 48.0))
	_add_button(stack, _t("settings"), func() -> void: _show_settings(true), Vector2(280.0, 48.0))
	_add_button(stack, _t("home"), _show_home, Vector2(280.0, 48.0))


func _resume_game() -> void:
	_clear_overlay()
	_screen = "game"
	if _game != null:
		_game.call("set_paused", false)


func _start_level(level_id: String) -> void:
	if not bool(_level_manager.call("set_selected_level_id", level_id)):
		return
	_active_level_id = level_id
	_rewarded_claimed_for_level = false
	_clear_content()
	_clear_overlay()
	_remove_game()
	_game_container = SubViewportContainer.new()
	_game_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_game_container.stretch = true
	add_child(_game_container)
	move_child(_game_container, 0)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = true
	_game_container.add_child(viewport)
	_game = GAMEPLAY_SCENE.instantiate()
	viewport.add_child(_game)
	_game.connect("pause_requested", _show_pause)
	_game.connect("retry_requested", _restart_game)
	_game.connect("next_level_requested", _start_level)
	_game.connect("home_requested", _show_home)
	_game.connect("level_finished", _on_level_finished)
	_game.connect("rewarded_requested", _on_rewarded_requested)
	_screen = "game"
	queue_redraw()


func _play_selected_level() -> void:
	_start_level(str(_level_manager.call("get_selected_level_id")))


func _restart_game() -> void:
	_start_level(_active_level_id)


func _on_level_finished(_result: Dictionary) -> void:
	_level_manager.call("reload_progress")


func _setup_rewarded_ads() -> void:
	if not OS.has_feature("android"):
		return
	var admob_script := load("res://addons/AdmobPlugin/Admob.gd") as Script
	if admob_script == null:
		return
	var ad_config := ConfigFile.new()
	if ad_config.load("res://addons/AdmobPlugin/android_export.cfg") != OK:
		push_error("AdMob Android configuration could not be loaded.")
		return
	var use_real_ads := bool(ad_config.get_value("General", "is_real", false))
	var real_app_id := str(ad_config.get_value("Release", "app_id", ""))
	var real_rewarded_id := str(ad_config.get_value("Release", "rewarded_id", ""))
	if use_real_ads and (real_app_id.is_empty() or real_rewarded_id.is_empty()):
		push_error("Production ads are enabled, but the real AdMob app and rewarded IDs are missing.")
		return
	_admob = admob_script.new() as Node
	_admob.set("is_real", use_real_ads)
	_admob.set("android_debug_application_id", str(ad_config.get_value("Debug", "app_id", "")))
	_admob.set("android_real_application_id", real_app_id)
	_admob.set("android_real_rewarded_id", real_rewarded_id)
	add_child(_admob)
	_admob.connect("initialization_completed", _on_admob_initialized)
	_admob.connect("rewarded_ad_loaded", _on_rewarded_ad_loaded)
	_admob.connect("rewarded_ad_failed_to_load", _on_rewarded_ad_failed_to_load)
	_admob.connect("rewarded_ad_failed_to_show_full_screen_content", _on_rewarded_ad_failed_to_show)
	_admob.connect("rewarded_ad_dismissed_full_screen_content", _on_rewarded_ad_dismissed)
	_admob.connect("rewarded_ad_user_earned_reward", _on_rewarded_ad_user_earned_reward)
	_admob.connect("consent_info_updated", _on_consent_info_updated)
	_admob.connect("consent_info_update_failed", _on_consent_info_update_failed)
	_admob.connect("consent_form_loaded", _on_consent_form_loaded)
	_admob.connect("consent_form_dismissed", _on_consent_form_dismissed)
	_admob.connect("consent_form_failed_to_load", _on_consent_form_failed_to_load)
	_admob.connect("privacy_options_form_dismissed", _on_privacy_options_form_dismissed)
	_admob.call("initialize")


func _on_admob_initialized(_status_data: Variant) -> void:
	_admob.call("update_consent_info")


func _on_consent_info_updated() -> void:
	_ad_privacy_options_required = bool(_admob.call("is_privacy_options_required"))
	if bool(_admob.call("is_consent_form_available")):
		_admob.call("load_consent_form")
	else:
		_continue_after_consent()


func _on_consent_info_update_failed(_error_data: Variant) -> void:
	_continue_after_consent()


func _on_consent_form_loaded() -> void:
	_admob.call("show_consent_form")


func _on_consent_form_dismissed(_error_data: Variant) -> void:
	_ad_privacy_options_required = bool(_admob.call("is_privacy_options_required"))
	_continue_after_consent()


func _on_consent_form_failed_to_load(_error_data: Variant) -> void:
	_continue_after_consent()


func _continue_after_consent() -> void:
	var consent: Variant = _admob.call("get_consent_status")
	if consent == null:
		return
	var consent_status := int(consent.get("status"))
	_ads_consent_ready = consent_status == 1 or consent_status == 3
	if _ads_consent_ready:
		_admob.call("load_rewarded_ad")


func _show_ad_privacy_options() -> void:
	if _admob != null and _ad_privacy_options_required:
		_admob.call("show_privacy_options_form")


func _on_privacy_options_form_dismissed(_error_data: Variant) -> void:
	if _admob != null:
		_ad_privacy_options_required = bool(_admob.call("is_privacy_options_required"))


func _on_rewarded_requested() -> void:
	if _rewarded_claimed_for_level:
		if _game != null:
			_game.call("set_reward_status", _t("reward_claimed"))
		return
	if not _ads_consent_ready:
		if _game != null:
			_game.call("set_reward_status", _t("ad_not_ready"))
		return
	if _admob == null:
		if _game != null:
			_game.call("set_reward_status", _t("ad_not_ready"))
		return
	_rewarded_request_pending = true
	if bool(_admob.call("is_rewarded_ad_loaded")):
		_show_rewarded_ad()
	else:
		_admob.call("load_rewarded_ad")
		if _game != null:
			_game.call("set_reward_status", _t("ad_loading"))


func _on_rewarded_ad_loaded(_ad_info: Variant, _response_info: Variant) -> void:
	if _rewarded_request_pending:
		_show_rewarded_ad()
	elif _game != null:
		_game.call("set_reward_status", _t("ad_ready"))


func _show_rewarded_ad() -> void:
	_rewarded_request_pending = false
	_admob.call("show_rewarded_ad")


func _on_rewarded_ad_failed_to_load(_ad_info: Variant, _error_data: Variant) -> void:
	_rewarded_request_pending = false
	if _game != null:
		_game.call("set_reward_status", _t("ad_not_ready"))


func _on_rewarded_ad_failed_to_show(_ad_info: Variant, _error_data: Variant) -> void:
	if _game != null:
		_game.call("set_reward_status", _t("ad_not_ready"))
	_admob.call("load_rewarded_ad")


func _on_rewarded_ad_dismissed(_ad_info: Variant) -> void:
	if _ads_consent_ready:
		_admob.call("load_rewarded_ad")


func _on_rewarded_ad_user_earned_reward(_ad_info: Variant, _reward_data: Variant) -> void:
	if _rewarded_claimed_for_level:
		return
	_rewarded_claimed_for_level = true
	_level_manager.call("award_coins", REWARDED_COIN_BONUS)
	if _game != null:
		_game.call("refresh_progress_ui")
		_game.call("set_reward_status", "+%d %s" % [REWARDED_COIN_BONUS, _t("coins")])


func _show_web_support() -> void:
	if _web_support_enabled():
		var support_script := load("res://scripts/web/support_link.gd") as Script
		if support_script != null:
			support_script.call("open_link")


func _add_web_support_button(stack: VBoxContainer) -> void:
	if not _web_support_enabled():
		return
	var support_script := load("res://scripts/web/support_link.gd") as Script
	if support_script == null:
		return
	var button := _make_button(str(support_script.call("button_label")), Vector2(180.0, 38.0), false)
	button.pressed.connect(_show_web_support)
	stack.add_child(button)


func _web_support_enabled() -> bool:
	return OS.has_feature("web") and OS.has_feature("support_link_web")


func _center_stack() -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if size.x >= 960.0:
		center.anchor_left = 0.04
		center.anchor_right = 0.53
		center.offset_left = 0.0
		center.offset_right = 0.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(520.0, maxf(300.0, size.x - 40.0)), 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.055, 0.075, 0.08, 0.84)
	panel_style.border_color = Color(0.87, 0.68, 0.29, 0.9)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(22)
	panel_style.content_margin_left = 30.0
	panel_style.content_margin_right = 30.0
	panel_style.content_margin_top = 25.0
	panel_style.content_margin_bottom = 25.0
	panel_style.shadow_color = Color(0.02, 0.04, 0.04, 0.35)
	panel_style.shadow_size = 14
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 12)
	stack.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_child(stack)
	return stack


func _screen_stack() -> VBoxContainer:
	var panel := _make_modal_panel()
	return _modal_stack(panel)


func _make_modal_panel() -> PanelContainer:
	_clear_overlay()
	var viewport_size := get_viewport_rect().size
	var panel_width := minf(920.0, maxf(300.0, viewport_size.x - 24.0))
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay)
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.04, 0.05, 0.74)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(panel_width, 0.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("23343b")
	style.border_color = Color("e1b34e")
	style.set_border_width_all(3)
	style.set_corner_radius_all(18)
	style.content_margin_left = 24.0
	style.content_margin_right = 24.0
	style.content_margin_top = 20.0
	style.content_margin_bottom = 20.0
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	return panel


func _modal_stack(panel: PanelContainer) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(maxf(246.0, panel.custom_minimum_size.x - 54.0), maxf(120.0, minf(500.0, get_viewport_rect().size.y - 64.0)))
	scroll.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.add_child(scroll)
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 9)
	scroll.add_child(stack)
	return stack


func _add_screen_heading(stack: VBoxContainer, text: String) -> void:
	_add_title(stack, text, 34)


func _add_title(stack: VBoxContainer, text: String, font_size: int) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("f2b928"))
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.7))
	label.add_theme_constant_override("shadow_offset_x", 3)
	label.add_theme_constant_override("shadow_offset_y", 3)
	stack.add_child(label)


func _add_label(stack: VBoxContainer, text: String, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	stack.add_child(label)


func _add_spacer(stack: VBoxContainer, height: float) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size.y = height
	stack.add_child(spacer)


func _add_button(stack: VBoxContainer, text: String, action: Callable, button_size: Vector2 = Vector2(280.0, 48.0), primary: bool = false) -> void:
	var button := _make_button(text, button_size, true if primary else false)
	button.pressed.connect(action)
	stack.add_child(button)


func _make_button(text: String, button_size: Vector2, primary: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = button_size
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 18 if primary else 15)
	button.pressed.connect(func() -> void: _audio.call("play_ui") if _audio != null else null)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("dba92e") if primary else Color("344a50")
	normal.border_color = Color("f7d777") if primary else Color("66817e")
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(10)
	normal.shadow_color = Color(0.01, 0.02, 0.02, 0.32)
	normal.shadow_size = 4
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	normal.content_margin_top = 7.0
	normal.content_margin_bottom = 7.0
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("ecc64a") if primary else Color("426168")
	hover.shadow_size = 7
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("c28e20") if primary else Color("283c41")
	pressed.shadow_size = 1
	pressed.content_margin_top += 2.0
	button.add_theme_stylebox_override("pressed", pressed)
	var focus := hover.duplicate() as StyleBoxFlat
	focus.border_color = Color("fff1a8")
	focus.set_border_width_all(4)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", Color("20292b") if primary else Color("f5f1e8"))
	button.add_theme_color_override("font_hover_color", Color("1b2527") if primary else Color("fff5d5"))
	button.add_theme_color_override("font_pressed_color", Color("20292b") if primary else Color("fff5d5"))
	return button


func _add_back_button(stack: VBoxContainer, action: Callable) -> void:
	_add_button(stack, _t("back"), action, Vector2(220.0, 46.0), false)


func _apply_direction() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_RTL if bool(_locale.call("is_rtl")) else Control.LAYOUT_DIRECTION_LTR


func _t(key: String) -> String:
	return str(_locale.call("text", key))


func _set_notice(message: String) -> void:
	_notice = message
	_notice_timer = 2.2


func _clear_content() -> void:
	for child in get_children():
		if child != _level_manager and child != _game_container and child != _overlay and child != _admob and child != _audio:
			remove_child(child)
			child.queue_free()


func _clear_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		remove_child(_overlay)
		_overlay.queue_free()
	_overlay = null


func _remove_game() -> void:
	if _game_container != null and is_instance_valid(_game_container):
		remove_child(_game_container)
		_game_container.queue_free()
	_game_container = null
	_game = null
