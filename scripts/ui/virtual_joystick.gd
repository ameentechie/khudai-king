extends Control

signal value_changed(value: Vector2)

@export var caption := ""
@export var horizontal_only := false
@export_range(0.0, 0.4, 0.01) var deadzone := 0.14

var value := Vector2.ZERO
var _active_pointer := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(180.0, 204.0)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release_pointer()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _active_pointer == -1:
			_active_pointer = event.index
			_update_value(event.position)
			accept_event()
		elif not event.pressed and event.index == _active_pointer:
			_release_pointer()
			accept_event()
	elif event is InputEventScreenDrag and event.index == _active_pointer:
		_update_value(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _active_pointer == -1:
			_active_pointer = -2
			_update_value(event.position)
			accept_event()
		elif not event.pressed and _active_pointer == -2:
			_release_pointer()
			accept_event()
	elif event is InputEventMouseMotion and _active_pointer == -2:
		_update_value(event.position)
		accept_event()


func _draw() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.44)
	var radius := minf(size.x, size.y - 24.0) * 0.39
	draw_circle(center, radius, Color(0.035, 0.055, 0.065, 0.7))
	draw_arc(center, radius * 0.83, 0.0, TAU, 48, Color(0.91, 0.87, 0.77, 0.12), 1.0, true)
	var ring_color := Color("f2b928") if _active_pointer != -1 else Color(0.91, 0.87, 0.77, 0.72)
	draw_arc(center, radius, 0.0, TAU, 48, ring_color, 3.0, true)
	draw_line(center + Vector2(-radius * 0.68, 0.0), center + Vector2(radius * 0.68, 0.0), Color(0.91, 0.87, 0.77, 0.18), 2.0)
	if not horizontal_only:
		draw_line(center + Vector2(0.0, -radius * 0.68), center + Vector2(0.0, radius * 0.68), Color(0.91, 0.87, 0.77, 0.18), 2.0)
	_draw_direction_markers(center, radius)
	var thumb_center := center + value * radius * 0.57
	if _active_pointer != -1 and value.length_squared() > 0.01:
		draw_line(center, thumb_center, Color(0.95, 0.72, 0.2, 0.72), 5.0, true)
	draw_circle(thumb_center + Vector2(0.0, 3.0), radius * 0.33, Color(0.0, 0.0, 0.0, 0.26))
	var thumb_color := Color("ffd34f") if _active_pointer != -1 else Color("f2b928")
	draw_circle(thumb_center, radius * 0.31, thumb_color)
	draw_circle(thumb_center + Vector2(-radius * 0.07, -radius * 0.08), radius * 0.19, Color(1.0, 0.94, 0.7, 0.18))
	draw_arc(thumb_center, radius * 0.31, 0.0, TAU, 32, Color("fff0a0"), 3.0, true)
	var font := get_theme_default_font()
	if font != null and not caption.is_empty():
		draw_string(font, Vector2(size.x * 0.5 - 60.0, size.y - 2.0), caption, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 15, Color("f5f1e8"))


func _draw_direction_markers(center: Vector2, radius: float) -> void:
	var marker_color := Color(0.94, 0.91, 0.81, 0.55)
	if horizontal_only:
		_draw_chevron(center + Vector2(-radius * 0.67, 0.0), Vector2.LEFT, marker_color)
		_draw_chevron(center + Vector2(radius * 0.67, 0.0), Vector2.RIGHT, marker_color)
	else:
		_draw_chevron(center + Vector2(-radius * 0.67, 0.0), Vector2.LEFT, marker_color)
		_draw_chevron(center + Vector2(radius * 0.67, 0.0), Vector2.RIGHT, marker_color)
		_draw_chevron(center + Vector2(0.0, -radius * 0.67), Vector2.UP, marker_color)
		_draw_chevron(center + Vector2(0.0, radius * 0.67), Vector2.DOWN, marker_color)


func _draw_chevron(position: Vector2, direction: Vector2, color: Color) -> void:
	var perpendicular := Vector2(-direction.y, direction.x)
	var tip := position + direction * 5.0
	var base := position - direction * 4.0
	draw_line(tip, base + perpendicular * 4.0, color, 2.0, true)
	draw_line(tip, base - perpendicular * 4.0, color, 2.0, true)


func _update_value(pointer_position: Vector2) -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.44)
	var radius := maxf(minf(size.x, size.y - 24.0) * 0.39, 1.0)
	var next_value := (pointer_position - center) / radius
	if horizontal_only:
		next_value.y = 0.0
	next_value = next_value.limit_length(1.0)
	var magnitude := next_value.length()
	if magnitude <= deadzone:
		next_value = Vector2.ZERO
	else:
		next_value = next_value.normalized() * ((magnitude - deadzone) / (1.0 - deadzone))
	if not value.is_equal_approx(next_value):
		value = next_value
		queue_redraw()
		value_changed.emit(value)


func _release_pointer() -> void:
	_active_pointer = -1
	if value != Vector2.ZERO:
		value = Vector2.ZERO
		queue_redraw()
		value_changed.emit(value)
