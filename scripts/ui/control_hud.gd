extends Control

signal controls_changed(arm_axis: Vector2, bucket_axis: float, drive_axis: float)
signal retry_requested
signal next_level_requested(level_id: String)
signal pause_requested
signal home_requested
signal rewarded_requested
signal horn_requested

const VirtualJoystickScript := preload("res://scripts/ui/virtual_joystick.gd")
const LOCALIZATION := preload("res://scripts/core/localization.gd")
const FONT_THEME := preload("res://scripts/ui/font_theme.gd")

var language := "en"
var _locale: RefCounted
var _arm_axis := Vector2.ZERO
var _bucket_axis := Vector2.ZERO
var _drive_axis := 0.0
var _load_label: Label
var _level_label: Label
var _timer_label: Label
var _mission_label: Label
var _mission_progress: ProgressBar
var _hint_label: Label
var _arm_joystick: Control
var _bucket_joystick: Control
var _reverse_button: Button
var _forward_button: Button
var _pause_button: Button
var _horn_button: Button
var _share_status_label: Label
var _reward_status_label: Label


func _ready() -> void:
	theme = FONT_THEME.make_theme()
	_locale = LOCALIZATION.new(language) as RefCounted
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	var arm_joystick := VirtualJoystickScript.new()
	_arm_joystick = arm_joystick
	arm_joystick.caption = str(_locale.call("text", "arm"))
	arm_joystick.anchor_top = 1.0
	arm_joystick.anchor_bottom = 1.0
	arm_joystick.offset_left = 32.0
	arm_joystick.offset_right = 212.0
	arm_joystick.offset_top = -218.0
	arm_joystick.offset_bottom = -14.0
	arm_joystick.value_changed.connect(_on_arm_changed)
	add_child(arm_joystick)

	var bucket_joystick := VirtualJoystickScript.new()
	_bucket_joystick = bucket_joystick
	bucket_joystick.caption = str(_locale.call("text", "curl_dump"))
	bucket_joystick.horizontal_only = true
	bucket_joystick.anchor_left = 1.0
	bucket_joystick.anchor_right = 1.0
	bucket_joystick.anchor_top = 1.0
	bucket_joystick.anchor_bottom = 1.0
	bucket_joystick.offset_left = -212.0
	bucket_joystick.offset_right = -32.0
	bucket_joystick.offset_top = -218.0
	bucket_joystick.offset_bottom = -14.0
	bucket_joystick.value_changed.connect(_on_bucket_changed)
	add_child(bucket_joystick)

	_reverse_button = _make_drive_button(str(_locale.call("text", "reverse")))
	var reverse_button := _reverse_button
	reverse_button.anchor_left = 1.0
	reverse_button.anchor_right = 1.0
	reverse_button.offset_left = -228.0
	reverse_button.offset_right = -124.0
	reverse_button.offset_top = 26.0
	reverse_button.offset_bottom = 84.0
	reverse_button.button_down.connect(_on_reverse_down)
	reverse_button.button_up.connect(_on_reverse_up)
	add_child(reverse_button)

	_forward_button = _make_drive_button(str(_locale.call("text", "forward")))
	var forward_button := _forward_button
	forward_button.anchor_left = 1.0
	forward_button.anchor_right = 1.0
	forward_button.offset_left = -112.0
	forward_button.offset_right = -8.0
	forward_button.offset_top = 26.0
	forward_button.offset_bottom = 84.0
	forward_button.button_down.connect(_on_forward_down)
	forward_button.button_up.connect(_on_forward_up)
	add_child(forward_button)

	_horn_button = _make_drive_button(str(_locale.call("text", "horn")))
	_horn_button.custom_minimum_size = Vector2(110.0, 48.0)
	_horn_button.anchor_left = 1.0
	_horn_button.anchor_right = 1.0
	_horn_button.offset_left = -118.0
	_horn_button.offset_right = -8.0
	_horn_button.offset_top = 94.0
	_horn_button.offset_bottom = 142.0
	_horn_button.pressed.connect(func() -> void: horn_requested.emit())
	add_child(_horn_button)

	_hint_label = Label.new()
	_hint_label.text = _get_controls_hint()
	var hint := _hint_label
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.offset_left = -270.0
	hint.offset_right = 270.0
	hint.offset_top = 28.0
	hint.offset_bottom = 56.0
	hint.add_theme_color_override("font_color", Color("f5f1e8"))
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	hint.add_theme_constant_override("shadow_offset_x", 2)
	hint.add_theme_constant_override("shadow_offset_y", 2)
	add_child(hint)

	_pause_button = _make_drive_button(str(_locale.call("text", "pause")))
	_pause_button.custom_minimum_size = Vector2(112.0, 48.0)
	_pause_button.offset_left = 28.0
	_pause_button.offset_right = 140.0
	_pause_button.offset_top = 72.0
	_pause_button.offset_bottom = 120.0
	_pause_button.pressed.connect(_on_pause_pressed)
	add_child(_pause_button)

	_load_label = Label.new()
	_load_label.anchor_left = 0.0
	_load_label.anchor_right = 0.0
	_load_label.offset_left = 28.0
	_load_label.offset_right = 355.0
	_load_label.offset_top = 12.0
	_load_label.offset_bottom = 64.0
	_load_label.add_theme_color_override("font_color", Color("f5f1e8"))
	_load_label.add_theme_font_size_override("font_size", 14)
	add_child(_load_label)

	_level_label = Label.new()
	_level_label.anchor_left = 0.5
	_level_label.anchor_right = 0.5
	_level_label.offset_left = -300.0
	_level_label.offset_right = 300.0
	_level_label.offset_top = 70.0
	_level_label.offset_bottom = 98.0
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.add_theme_color_override("font_color", Color("fff5d5"))
	_level_label.add_theme_font_size_override("font_size", 18)
	add_child(_level_label)

	_timer_label = Label.new()
	_timer_label.anchor_left = 0.5
	_timer_label.anchor_right = 0.5
	_timer_label.offset_left = -100.0
	_timer_label.offset_right = 100.0
	_timer_label.offset_top = 98.0
	_timer_label.offset_bottom = 136.0
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.add_theme_color_override("font_color", Color("f5f1e8"))
	_timer_label.add_theme_font_size_override("font_size", 25)
	add_child(_timer_label)

	_mission_label = Label.new()
	_mission_label.anchor_left = 0.5
	_mission_label.anchor_right = 0.5
	_mission_label.offset_left = -360.0
	_mission_label.offset_right = 360.0
	_mission_label.offset_top = 136.0
	_mission_label.offset_bottom = 162.0
	_mission_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mission_label.add_theme_color_override("font_color", Color("fff0cc"))
	_mission_label.add_theme_font_size_override("font_size", 14)
	add_child(_mission_label)

	_mission_progress = ProgressBar.new()
	_mission_progress.min_value = 0.0
	_mission_progress.max_value = 1.0
	_mission_progress.step = 0.01
	_mission_progress.show_percentage = false
	_mission_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mission_progress.anchor_left = 0.5
	_mission_progress.anchor_right = 0.5
	_mission_progress.offset_left = -170.0
	_mission_progress.offset_right = 170.0
	_mission_progress.offset_top = 166.0
	_mission_progress.offset_bottom = 178.0
	_mission_progress.add_theme_stylebox_override("background", _make_progress_style(Color("1c282b")))
	_mission_progress.add_theme_stylebox_override("fill", _make_progress_style(Color("d9a632")))
	add_child(_mission_progress)
	_emit_controls()


func _draw() -> void:
	if size.x <= 0.0:
		return
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.055, 0.075, 0.08, 0.78)
	plate.border_color = Color(0.75, 0.63, 0.39, 0.82)
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(8)
	plate.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	plate.shadow_size = 4
	var center_x := size.x * 0.5
	draw_style_box(plate, Rect2(18.0, 10.0, minf(360.0, size.x * 0.3), 58.0))
	draw_style_box(plate, Rect2(center_x - 335.0, 10.0, 670.0, 48.0))
	draw_style_box(plate, Rect2(center_x - 310.0, 64.0, 620.0, 120.0))
	draw_style_box(plate, Rect2(size.x - 250.0, 18.0, 238.0, 134.0))


func set_load_status(soil_left: int, bucket_load: int, bucket_capacity: int, truck_load: int, truck_capacity: int, coins: int) -> void:
	if _load_label != null:
		_load_label.text = "%s %03d  %s %02d/%02d\n%s %02d/%02d  %s %d" % [_locale.call("text", "soil"), soil_left, _locale.call("text", "bucket"), bucket_load, bucket_capacity, _locale.call("text", "truck"), truck_load, truck_capacity, _locale.call("text", "coins"), coins]


func set_level_status(level_number: int, level_name: String, time_remaining: float, target: int, truck_load: int, mission_status: String = "") -> void:
	if _level_label != null:
		_level_label.text = "%s %02d  -  %s  |  %s %d / %d" % [_locale.call("text", "level"), level_number, level_name, _locale.call("text", "load"), truck_load, target]
	if _timer_label != null:
		var seconds := maxi(0, int(ceil(time_remaining)))
		_timer_label.text = "%s  %02d:%02d" % [_locale.call("text", "time"), int(seconds / 60), seconds % 60]
		_timer_label.add_theme_color_override("font_color", Color("ff8066") if seconds <= 15 else Color("f5f1e8"))
	if _mission_label != null:
		_mission_label.text = mission_status
	if _mission_progress != null:
		_mission_progress.value = clampf(float(truck_load) / float(maxi(target, 1)), 0.0, 1.0)


func show_result(result: Dictionary, level_number: int = 1, allow_rewarded_ad: bool = false) -> void:
	var overlay := ColorRect.new()
	overlay.color = Color(0.025, 0.04, 0.05, 0.78)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var viewport_size := get_viewport_rect().size
	var panel_size := Vector2(
		minf(500.0, maxf(240.0, viewport_size.x - 24.0)),
		minf(320.0, maxf(180.0, viewport_size.y - 24.0))
	)
	var content_size := Vector2(maxf(180.0, panel_size.x - 66.0), maxf(120.0, panel_size.y - 58.0))
	var result_button_width := maxf(180.0, content_size.x - 24.0)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = panel_size
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("23343b")
	panel_style.border_color = Color("e1b34e")
	panel_style.set_border_width_all(3)
	panel_style.set_corner_radius_all(18)
	panel_style.content_margin_left = 30.0
	panel_style.content_margin_right = 30.0
	panel_style.content_margin_top = 26.0
	panel_style.content_margin_bottom = 26.0
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = content_size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	panel.add_child(scroll)

	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 14)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(stack)

	var title := Label.new()
	title.text = str(_locale.call("text", "job_complete")) if bool(result.get("completed", false)) else str(_locale.call("text", "time_up"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("f2b928"))
	stack.add_child(title)

	var stars := Label.new()
	stars.text = "%s: %d / 3" % [_locale.call("text", "stars"), int(result.get("stars", 0))]
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stars.add_theme_font_size_override("font_size", 25)
	stars.add_theme_color_override("font_color", Color("fff5d5"))
	stack.add_child(stars)

	var next_level_id := str(result.get("next_level_id", ""))
	if bool(result.get("completed", false)) and not next_level_id.is_empty():
		var next_button := Button.new()
		next_button.text = str(_locale.call("text", "next_level"))
		next_button.custom_minimum_size = Vector2(result_button_width, 52.0)
		next_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		next_button.pressed.connect(_on_next_pressed.bind(next_level_id))
		stack.add_child(next_button)

	var reward := Label.new()
	reward.text = "+%d %s   |   %s %d" % [int(result.get("coins_earned", 0)), _locale.call("text", "coins"), _locale.call("text", "coins"), int(result.get("coins_total", 0))]
	reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward.add_theme_font_size_override("font_size", 18)
	reward.add_theme_color_override("font_color", Color("f5f1e8"))
	stack.add_child(reward)
	if allow_rewarded_ad and level_number > 3:
		var rewarded_button := Button.new()
		rewarded_button.text = str(_locale.call("text", "rewarded_offer"))
		rewarded_button.custom_minimum_size = Vector2(minf(300.0, result_button_width), 48.0)
		rewarded_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		rewarded_button.pressed.connect(_on_rewarded_pressed)
		stack.add_child(rewarded_button)
		_reward_status_label = Label.new()
		_reward_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_reward_status_label.add_theme_font_size_override("font_size", 13)
		_reward_status_label.add_theme_color_override("font_color", Color("fff1cc"))
		stack.add_child(_reward_status_label)

	var retry := Button.new()
	retry.text = str(_locale.call("text", "retry_level"))
	retry.custom_minimum_size = Vector2(result_button_width, 52.0)
	retry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	retry.pressed.connect(_on_retry_pressed)
	stack.add_child(retry)

	var home := Button.new()
	home.text = str(_locale.call("text", "home"))
	home.custom_minimum_size = Vector2(result_button_width, 52.0)
	home.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	home.pressed.connect(_on_home_pressed)
	stack.add_child(home)

	var share := Button.new()
	share.text = str(_locale.call("text", "share_result"))
	share.custom_minimum_size = Vector2(result_button_width, 48.0)
	share.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	share.pressed.connect(_share_result.bind(level_number, int(result.get("stars", 0)), int(result.get("coins_earned", 0))))
	stack.add_child(share)
	_share_status_label = Label.new()
	_share_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_share_status_label.add_theme_font_size_override("font_size", 13)
	_share_status_label.add_theme_color_override("font_color", Color("fff1cc"))
	stack.add_child(_share_status_label)


func _make_drive_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(104.0, 58.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", Color("eef0e8"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.13, 0.18, 0.2, 0.9)
	normal.border_color = Color("9b8a62")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	normal.shadow_color = Color(0.0, 0.0, 0.0, 0.25)
	normal.shadow_size = 3
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("405157")
	hover.border_color = Color("d9ae4b")
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("8c6d2d")
	button.add_theme_stylebox_override("pressed", pressed)
	return button


func _make_progress_style(fill_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill_color
	style.set_corner_radius_all(5)
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	style.content_margin_top = 0.0
	style.content_margin_bottom = 0.0
	return style


func _on_arm_changed(value: Vector2) -> void:
	_arm_axis = value
	_emit_controls()


func _on_bucket_changed(value: Vector2) -> void:
	_bucket_axis = value
	_emit_controls()


func _on_forward_down() -> void:
	_drive_axis = 1.0
	_emit_controls()


func _on_forward_up() -> void:
	if _drive_axis > 0.0:
		_drive_axis = 0.0
	_emit_controls()


func _on_reverse_down() -> void:
	_drive_axis = -1.0
	_emit_controls()


func _on_reverse_up() -> void:
	if _drive_axis < 0.0:
		_drive_axis = 0.0
	_emit_controls()


func _emit_controls() -> void:
	controls_changed.emit(_arm_axis, _bucket_axis.x, _drive_axis)


func _on_retry_pressed() -> void:
	retry_requested.emit()


func _on_next_pressed(level_id: String) -> void:
	next_level_requested.emit(level_id)


func _on_pause_pressed() -> void:
	pause_requested.emit()


func _on_home_pressed() -> void:
	home_requested.emit()


func _on_rewarded_pressed() -> void:
	rewarded_requested.emit()


func _get_controls_hint() -> String:
	var hint_key := "touch_controls_hint" if DisplayServer.is_touchscreen_available() else "controls_hint"
	return str(_locale.call("text", hint_key))


func set_reward_status(status_text: String) -> void:
	if _reward_status_label != null:
		_reward_status_label.text = status_text


func _share_result(level_number: int, stars_earned: int, score: int) -> void:
	var share_text := "%s | %s %02d | %s %d/3 | %s %d" % [
		str(_locale.call("text", "app_title")),
		str(_locale.call("text", "level")),
		level_number,
		str(_locale.call("text", "stars")),
		stars_earned,
		str(_locale.call("text", "coins")),
		score,
	]
	if OS.has_feature("web") and bool(JavaScriptBridge.eval("typeof navigator.share === 'function'")):
		JavaScriptBridge.eval("navigator.share({title: 'Khudai King', text: %s})" % JSON.stringify(share_text))
		return
	DisplayServer.clipboard_set(share_text)
	if _share_status_label != null:
		_share_status_label.text = str(_locale.call("text", "share_copied"))


func set_language(new_language: String) -> void:
	language = new_language
	_locale.call("set_language", new_language)
	if _arm_joystick != null:
		_arm_joystick.set("caption", str(_locale.call("text", "arm")))
		_arm_joystick.queue_redraw()
	if _bucket_joystick != null:
		_bucket_joystick.set("caption", str(_locale.call("text", "curl_dump")))
		_bucket_joystick.queue_redraw()
	if _hint_label != null:
		_hint_label.text = _get_controls_hint()
	if _pause_button != null:
		_pause_button.text = str(_locale.call("text", "pause"))
	if _reverse_button != null:
		_reverse_button.text = str(_locale.call("text", "reverse"))
	if _forward_button != null:
		_forward_button.text = str(_locale.call("text", "forward"))
	if _horn_button != null:
		_horn_button.text = str(_locale.call("text", "horn"))
	layout_direction = Control.LAYOUT_DIRECTION_RTL if bool(_locale.call("is_rtl")) else Control.LAYOUT_DIRECTION_LTR
	queue_redraw()
