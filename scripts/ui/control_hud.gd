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
var _load_count_label: Label
var _hint_label: Label
var _arm_joystick: Control
var _bucket_joystick: Control
var _reverse_button: Button
var _forward_button: Button
var _pause_button: Button
var _horn_button: Button
var _share_status_label: Label
var _reward_status_label: Label
var _feedback_items: Array[Dictionary] = []
var _feedback_style: StyleBoxFlat
var _compact_layout := false
var _ui_scale := 1.0
var _left_panel_width := 280.0
var _right_panel_width := 238.0
var _center_panel_width := 620.0


func _ready() -> void:
	theme = FONT_THEME.make_theme()
	_locale = LOCALIZATION.new(language) as RefCounted
	_feedback_style = StyleBoxFlat.new()
	_feedback_style.set_corner_radius_all(12)
	_feedback_style.set_border_width_all(1)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout_hud)
	var arm_joystick := VirtualJoystickScript.new()
	_arm_joystick = arm_joystick
	arm_joystick.layout_direction = Control.LAYOUT_DIRECTION_LTR
	arm_joystick.caption = str(_locale.call("text", "arm"))
	arm_joystick.anchor_top = 1.0
	arm_joystick.anchor_bottom = 1.0
	arm_joystick.value_changed.connect(_on_arm_changed)
	add_child(arm_joystick)

	var bucket_joystick := VirtualJoystickScript.new()
	_bucket_joystick = bucket_joystick
	bucket_joystick.layout_direction = Control.LAYOUT_DIRECTION_LTR
	bucket_joystick.caption = str(_locale.call("text", "curl_dump"))
	bucket_joystick.horizontal_only = true
	bucket_joystick.anchor_left = 1.0
	bucket_joystick.anchor_right = 1.0
	bucket_joystick.anchor_top = 1.0
	bucket_joystick.anchor_bottom = 1.0
	bucket_joystick.value_changed.connect(_on_bucket_changed)
	add_child(bucket_joystick)

	_reverse_button = _make_drive_button(str(_locale.call("text", "reverse")))
	_reverse_button.layout_direction = Control.LAYOUT_DIRECTION_LTR
	var reverse_button := _reverse_button
	reverse_button.anchor_left = 1.0
	reverse_button.anchor_right = 1.0
	reverse_button.button_down.connect(_on_reverse_down)
	reverse_button.button_up.connect(_on_reverse_up)
	add_child(reverse_button)

	_forward_button = _make_drive_button(str(_locale.call("text", "forward")))
	_forward_button.layout_direction = Control.LAYOUT_DIRECTION_LTR
	var forward_button := _forward_button
	forward_button.anchor_left = 1.0
	forward_button.anchor_right = 1.0
	forward_button.button_down.connect(_on_forward_down)
	forward_button.button_up.connect(_on_forward_up)
	add_child(forward_button)

	_horn_button = _make_drive_button(str(_locale.call("text", "horn")))
	_horn_button.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_horn_button.custom_minimum_size = Vector2(110.0, 48.0)
	_horn_button.anchor_left = 1.0
	_horn_button.anchor_right = 1.0
	_horn_button.pressed.connect(func() -> void: horn_requested.emit())
	add_child(_horn_button)

	_hint_label = Label.new()
	_hint_label.text = _get_controls_hint()
	var hint := _hint_label
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.add_theme_color_override("font_color", Color("f5f1e8"))
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	hint.add_theme_constant_override("shadow_offset_x", 2)
	hint.add_theme_constant_override("shadow_offset_y", 2)
	add_child(hint)

	_pause_button = _make_drive_button(str(_locale.call("text", "pause")))
	_pause_button.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_pause_button.custom_minimum_size = Vector2(112.0, 48.0)
	_pause_button.pressed.connect(_on_pause_pressed)
	add_child(_pause_button)

	_load_label = Label.new()
	_load_label.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_load_label.anchor_left = 0.0
	_load_label.anchor_right = 0.0
	_load_label.add_theme_color_override("font_color", Color("f5f1e8"))
	add_child(_load_label)

	_level_label = Label.new()
	_level_label.anchor_left = 0.5
	_level_label.anchor_right = 0.5
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.add_theme_color_override("font_color", Color("fff5d5"))
	add_child(_level_label)

	_timer_label = Label.new()
	_timer_label.anchor_left = 0.5
	_timer_label.anchor_right = 0.5
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.add_theme_color_override("font_color", Color("f5f1e8"))
	add_child(_timer_label)

	_mission_label = Label.new()
	_mission_label.anchor_left = 0.5
	_mission_label.anchor_right = 0.5
	_mission_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mission_label.add_theme_color_override("font_color", Color("fff0cc"))
	add_child(_mission_label)

	_mission_progress = ProgressBar.new()
	_mission_progress.min_value = 0.0
	_mission_progress.max_value = 1.0
	_mission_progress.step = 0.01
	_mission_progress.show_percentage = false
	_mission_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mission_progress.anchor_left = 0.5
	_mission_progress.anchor_right = 0.5
	_mission_progress.add_theme_stylebox_override("background", _make_progress_style(Color("1c282b")))
	_mission_progress.add_theme_stylebox_override("fill", _make_progress_style(Color("d9a632")))
	add_child(_mission_progress)

	_load_count_label = Label.new()
	_load_count_label.anchor_left = 0.5
	_load_count_label.anchor_right = 0.5
	_load_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_load_count_label.add_theme_color_override("font_color", Color("f3d77b"))
	add_child(_load_count_label)
	_layout_hud()
	_emit_controls()


func _layout_hud() -> void:
	if size.x <= 0.0 or _arm_joystick == null:
		return
	_compact_layout = size.x < 1040.0 or size.y < 600.0
	_ui_scale = clampf(minf(size.x / 1280.0, size.y / 720.0), 0.78, 1.0)
	_left_panel_width = clampf(size.x * 0.23, 150.0, 280.0)
	_right_panel_width = clampf(size.x * 0.225, 176.0, 238.0)
	_center_panel_width = minf(620.0, maxf(220.0, size.x - _left_panel_width - _right_panel_width - 56.0))

	var joystick_width := 180.0 * _ui_scale
	var joystick_height := 204.0 * _ui_scale
	_arm_joystick.custom_minimum_size = Vector2(joystick_width, joystick_height)
	_arm_joystick.offset_left = 16.0
	_arm_joystick.offset_right = 16.0 + joystick_width
	_arm_joystick.offset_top = -joystick_height - 10.0
	_arm_joystick.offset_bottom = -10.0
	_bucket_joystick.custom_minimum_size = Vector2(joystick_width, joystick_height)
	_bucket_joystick.offset_left = -joystick_width - 16.0
	_bucket_joystick.offset_right = -16.0
	_bucket_joystick.offset_top = -joystick_height - 10.0
	_bucket_joystick.offset_bottom = -10.0

	var drive_button_height := maxf(48.0, 58.0 * _ui_scale)
	var drive_gap := 8.0
	var drive_width := (_right_panel_width - 20.0 - drive_gap) * 0.5
	var right_inset := 12.0
	_reverse_button.custom_minimum_size = Vector2(drive_width, drive_button_height)
	_forward_button.custom_minimum_size = Vector2(drive_width, drive_button_height)
	_reverse_button.offset_left = -right_inset - drive_width * 2.0 - drive_gap
	_reverse_button.offset_right = -right_inset - drive_width - drive_gap
	_reverse_button.offset_top = 24.0
	_reverse_button.offset_bottom = 24.0 + drive_button_height
	_forward_button.offset_left = -right_inset - drive_width
	_forward_button.offset_right = -right_inset
	_forward_button.offset_top = 24.0
	_forward_button.offset_bottom = 24.0 + drive_button_height
	var horn_height := maxf(42.0, 48.0 * _ui_scale)
	_horn_button.custom_minimum_size = Vector2(minf(110.0, drive_width * 1.22), horn_height)
	_horn_button.offset_left = -right_inset - minf(110.0, drive_width * 1.22)
	_horn_button.offset_right = -right_inset
	_horn_button.offset_top = 24.0 + drive_button_height + 7.0
	_horn_button.offset_bottom = 24.0 + drive_button_height + 7.0 + horn_height

	_load_label.offset_left = 28.0
	_load_label.offset_right = 18.0 + _left_panel_width - 12.0
	_load_label.offset_top = 11.0
	_load_label.offset_bottom = 65.0
	_load_label.add_theme_font_size_override("font_size", 12 if _compact_layout else 14)
	_pause_button.custom_minimum_size = Vector2(minf(112.0, _left_panel_width - 16.0), maxf(44.0, 48.0 * _ui_scale))
	_pause_button.offset_left = 18.0
	_pause_button.offset_right = 18.0 + _pause_button.custom_minimum_size.x
	_pause_button.offset_top = 72.0
	_pause_button.offset_bottom = 72.0 + _pause_button.custom_minimum_size.y

	_level_label.offset_left = -_center_panel_width * 0.5 + 12.0
	_level_label.offset_right = _center_panel_width * 0.5 - 12.0
	_level_label.offset_top = 70.0
	_level_label.offset_bottom = 98.0
	_level_label.add_theme_font_size_override("font_size", 14 if _compact_layout else 18)
	_timer_label.offset_left = -100.0
	_timer_label.offset_right = 100.0
	_timer_label.offset_top = 98.0
	_timer_label.offset_bottom = 136.0
	_timer_label.add_theme_font_size_override("font_size", 22 if _compact_layout else 25)
	_mission_label.offset_left = -_center_panel_width * 0.5 + 12.0
	_mission_label.offset_right = _center_panel_width * 0.5 - 12.0
	_mission_label.offset_top = 136.0
	_mission_label.offset_bottom = 160.0
	_mission_label.add_theme_font_size_override("font_size", 12 if _compact_layout else 14)
	var progress_width := minf(310.0, _center_panel_width * 0.52)
	var count_width := 104.0 if _compact_layout else 116.0
	var progress_gap := 10.0
	var progress_row_width := progress_width + progress_gap + count_width
	var progress_row_left := -progress_row_width * 0.5
	_mission_progress.offset_left = progress_row_left
	_mission_progress.offset_right = progress_row_left + progress_width
	_mission_progress.offset_top = 168.0
	_mission_progress.offset_bottom = 184.0
	_load_count_label.offset_left = progress_row_left + progress_width + progress_gap
	_load_count_label.offset_right = progress_row_width * 0.5
	_load_count_label.offset_top = 164.0
	_load_count_label.offset_bottom = 188.0
	_load_count_label.add_theme_font_size_override("font_size", 11 if _compact_layout else 13)
	_hint_label.visible = not _compact_layout
	_hint_label.offset_left = -270.0
	_hint_label.offset_right = 270.0
	_hint_label.offset_top = 28.0
	_hint_label.offset_bottom = 56.0
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_arm_axis = Vector2.ZERO
		_bucket_axis = Vector2.ZERO
		_drive_axis = 0.0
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
	draw_style_box(plate, Rect2(18.0, 10.0, _left_panel_width, 58.0))
	if not _compact_layout:
		draw_style_box(plate, Rect2(center_x - 325.0, 10.0, 650.0, 48.0))
	var mission_rect := Rect2(center_x - _center_panel_width * 0.5, 64.0, _center_panel_width, 136.0)
	draw_style_box(plate, mission_rect)
	var accent_x := mission_rect.position.x + 2.0 if not bool(_locale.call("is_rtl")) else mission_rect.end.x - 5.0
	draw_rect(Rect2(accent_x, 78.0, 3.0, 108.0), Color("e1b34e"))
	draw_style_box(plate, Rect2(size.x - _right_panel_width - 12.0, 18.0, _right_panel_width, maxf(110.0, _horn_button.offset_bottom + 8.0)))
	_draw_feedback()


func set_load_status(soil_left: int, bucket_load: int, bucket_capacity: int, truck_load: int, truck_capacity: int, coins: int) -> void:
	if _load_label != null:
		_load_label.text = "%s %03d  %s %02d/%02d\n%s %02d/%02d  %s %d" % [_locale.call("text", "soil"), soil_left, _locale.call("text", "bucket"), bucket_load, bucket_capacity, _locale.call("text", "truck"), truck_load, truck_capacity, _locale.call("text", "coins"), coins]


func set_level_status(level_number: int, level_name: String, time_remaining: float, target: int, truck_load: int, mission_status: String = "") -> void:
	if _level_label != null:
		_level_label.text = "%s %02d  -  %s" % [_locale.call("text", "level"), level_number, level_name]
	if _timer_label != null:
		var seconds := maxi(0, int(ceil(time_remaining)))
		_timer_label.text = "%s  %02d:%02d" % [_locale.call("text", "time"), int(seconds / 60), seconds % 60]
		_timer_label.add_theme_color_override("font_color", Color("ff8066") if seconds <= 15 else Color("f5f1e8"))
	if _mission_label != null:
		_mission_label.text = mission_status
	if _mission_progress != null:
		_mission_progress.value = clampf(float(truck_load) / float(maxi(target, 1)), 0.0, 1.0)
	if _load_count_label != null:
		_load_count_label.text = "%s  %d/%d" % [_locale.call("text", "load"), truck_load, target]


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
		minf(560.0, maxf(180.0, viewport_size.y - 32.0))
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
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	panel_style.shadow_size = 16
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
	stack.add_theme_constant_override("separation", 8)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(stack)

	var title := Label.new()
	title.text = str(_locale.call("text", "job_complete")) if bool(result.get("completed", false)) else str(_locale.call("text", "time_up"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("f2b928"))
	stack.add_child(title)

	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	star_row.add_theme_constant_override("separation", 6)
	for star_index in range(3):
		var star_icon := Label.new()
		star_icon.text = "★"
		star_icon.add_theme_font_size_override("font_size", 36)
		star_icon.add_theme_color_override("font_color", Color("f2b928") if star_index < int(result.get("stars", 0)) else Color("66777a"))
		star_row.add_child(star_icon)
	stack.add_child(star_row)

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
		_style_result_button(next_button, true)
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
		_style_result_button(rewarded_button, false)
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
	_style_result_button(retry, false)
	retry.pressed.connect(_on_retry_pressed)
	stack.add_child(retry)

	var home := Button.new()
	home.text = str(_locale.call("text", "home"))
	home.custom_minimum_size = Vector2(result_button_width, 52.0)
	home.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_result_button(home, false)
	home.pressed.connect(_on_home_pressed)
	stack.add_child(home)

	var share := Button.new()
	share.text = str(_locale.call("text", "share_result"))
	share.custom_minimum_size = Vector2(result_button_width, 48.0)
	share.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_result_button(share, false)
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
	hover.shadow_size = 5
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("8c6d2d")
	pressed.shadow_size = 1
	pressed.content_margin_top += 2.0
	button.add_theme_stylebox_override("pressed", pressed)
	return button


func _style_result_button(button: Button, primary: bool) -> void:
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 16)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("dba92e") if primary else Color("344a50")
	normal.border_color = Color("f7d777") if primary else Color("66817e")
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(10)
	normal.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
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


func set_feedback(items: Array[Dictionary]) -> void:
	_feedback_items = items.duplicate(true)
	queue_redraw()


func _draw_feedback() -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	for feedback in _feedback_items:
		var age := float(feedback.get("age", 0.0))
		var lifetime := float(feedback.get("lifetime", 0.8))
		var alpha := clampf((lifetime - age) / 0.18, 0.0, 1.0)
		var feedback_color: Color = feedback.get("color", Color.WHITE)
		feedback_color.a = alpha
		var feedback_position: Vector2 = feedback.get("position", Vector2.ZERO)
		var feedback_text := str(feedback.get("message", ""))
		var feedback_size := int(feedback.get("font_size", 22))
		var text_size := font.get_string_size(feedback_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, feedback_size)
		var pill_size := text_size + Vector2(30.0, 14.0)
		var pill_rect := Rect2(Vector2(feedback_position.x - pill_size.x * 0.5, feedback_position.y - text_size.y - 7.0), pill_size)
		_feedback_style.bg_color = Color(0.035, 0.055, 0.06, 0.88 * alpha)
		_feedback_style.border_color = Color(feedback_color.r, feedback_color.g, feedback_color.b, alpha)
		draw_style_box(_feedback_style, pill_rect)
		var label_position := Vector2(pill_rect.position.x + 15.0, pill_rect.position.y + pill_size.y - 7.0)
		draw_string(font, label_position + Vector2(1.0, 2.0), feedback_text, HORIZONTAL_ALIGNMENT_LEFT, text_size.x + 1.0, feedback_size, Color(0.0, 0.0, 0.0, alpha * 0.7))
		draw_string(font, label_position, feedback_text, HORIZONTAL_ALIGNMENT_LEFT, text_size.x + 1.0, feedback_size, feedback_color)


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
