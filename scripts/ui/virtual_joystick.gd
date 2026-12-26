extends Control

signal value_changed(value: Vector2)

@export var caption := ""
@export var horizontal_only := false

var value := Vector2.ZERO
var _active_pointer := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(180.0, 204.0)
	queue_redraw()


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
	draw_arc(center, radius, 0.0, TAU, 48, Color(0.91, 0.87, 0.77, 0.72), 3.0, true)
	draw_line(center + Vector2(-radius * 0.68, 0.0), center + Vector2(radius * 0.68, 0.0), Color(0.91, 0.87, 0.77, 0.18), 2.0)
	if not horizontal_only:
		draw_line(center + Vector2(0.0, -radius * 0.68), center + Vector2(0.0, radius * 0.68), Color(0.91, 0.87, 0.77, 0.18), 2.0)
	draw_circle(center + value * radius * 0.57, radius * 0.31, Color("f2b928"))
	draw_arc(center + value * radius * 0.57, radius * 0.31, 0.0, TAU, 32, Color("fff0a0"), 3.0, true)
	var font := get_theme_default_font()
	if font != null and not caption.is_empty():
		draw_string(font, Vector2(size.x * 0.5 - 60.0, size.y - 2.0), caption, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 15, Color("f5f1e8"))


func _update_value(pointer_position: Vector2) -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.44)
	var radius := maxf(minf(size.x, size.y - 24.0) * 0.39, 1.0)
	var next_value := (pointer_position - center) / radius
	if horizontal_only:
		next_value.y = 0.0
	next_value = next_value.limit_length(1.0)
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
