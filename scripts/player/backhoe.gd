extends Node2D

const DRIVE_SPEED := 210.0
const DRIVE_ACCELERATION := 760.0
const DRIVE_BRAKING := 980.0
const ARM_SPEED := 1.15
const ARM_ACCELERATION := 5.2
const BUCKET_SPEED := 1.25
const BUCKET_ACCELERATION := 7.0
const TIRE_COLOR := Color("252b2c")
const METAL_COLOR := Color("6e7a7b")
const GLASS_COLOR := Color("7fc4cf")

var _arm_axis := Vector2.ZERO
var _bucket_axis := 0.0
var _drive_axis := 0.0
var _drive_velocity := 0.0
var _boom_velocity := 0.0
var _stick_velocity := 0.0
var _bucket_velocity := 0.0
var _wheel_rotation := 0.0
var _bucket_wobble := 0.0
var _boom_angle := -3.05
var _stick_angle := 3.55
var _bucket_angle := 0.0
var _bucket_fill := 0.0
var _operator_phase := 0.0
var _operator_reaction_time := 0.0
var _body_color := Color("f2b928")
var _body_shade := Color("d99416")


func set_skin(skin_id: String) -> void:
	match skin_id:
		"midnight":
			_body_color = Color("374b65")
			_body_shade = Color("243348")
		"desert":
			_body_color = Color("d69a43")
			_body_shade = Color("a96b2e")
		_:
			_body_color = Color("f2b928")
			_body_shade = Color("d99416")
	queue_redraw()


func set_controls(arm_axis: Vector2, bucket_axis: float, drive_axis: float) -> void:
	_arm_axis = arm_axis.limit_length(1.0)
	_bucket_axis = clampf(bucket_axis, -1.0, 1.0)
	_drive_axis = clampf(drive_axis, -1.0, 1.0)


func stop_motion() -> void:
	_drive_velocity = 0.0
	_boom_velocity = 0.0
	_stick_velocity = 0.0
	_bucket_velocity = 0.0
	_bucket_wobble = 0.0


func trigger_scoop_recoil(scoop_strength: int = 1) -> void:
	_bucket_wobble = minf(_bucket_wobble + float(scoop_strength) * 0.12, 0.4)
	queue_redraw()


func react_to_miss() -> void:
	_operator_reaction_time = 1.1
	queue_redraw()


func set_bucket_fill(fill: float) -> void:
	_bucket_fill = clampf(fill, 0.0, 1.0)
	queue_redraw()


func is_bucket_dumped() -> bool:
	return _bucket_angle >= 0.45


func get_bucket_center_global() -> Vector2:
	var shoulder := Vector2(-112.0, -8.0)
	var boom_end := shoulder + Vector2.RIGHT.rotated(_boom_angle) * 116.0
	var stick_world_angle := _boom_angle + _stick_angle
	var wrist := boom_end + Vector2.RIGHT.rotated(stick_world_angle) * 94.0
	var bucket_world_angle := stick_world_angle + _bucket_angle
	var forward := Vector2.RIGHT.rotated(bucket_world_angle)
	var normal := forward.rotated(PI * 0.5)
	return to_global(wrist + forward * 20.0 + normal * 18.0)


func _process(delta: float) -> void:
	_operator_phase = fposmod(_operator_phase + delta * 2.4, TAU)
	_operator_reaction_time = maxf(0.0, _operator_reaction_time - delta)
	var keyboard_boom := 0.0
	if Input.is_key_pressed(KEY_A):
		keyboard_boom -= 1.0
	if Input.is_key_pressed(KEY_D):
		keyboard_boom += 1.0

	var keyboard_stick := 0.0
	if Input.is_key_pressed(KEY_W):
		keyboard_stick -= 1.0
	if Input.is_key_pressed(KEY_S):
		keyboard_stick += 1.0

	var keyboard_bucket := 0.0
	if Input.is_key_pressed(KEY_Q):
		keyboard_bucket -= 1.0
	if Input.is_key_pressed(KEY_E):
		keyboard_bucket += 1.0

	var keyboard_drive := 0.0
	if Input.is_key_pressed(KEY_DOWN):
		keyboard_drive -= 1.0
	if Input.is_key_pressed(KEY_UP):
		keyboard_drive += 1.0

	var arm_input := (_arm_axis + Vector2(keyboard_boom, keyboard_stick)).limit_length(1.0)
	var drive_input := clampf(_drive_axis + keyboard_drive, -1.0, 1.0)
	var bucket_input := clampf(_bucket_axis + keyboard_bucket, -1.0, 1.0)
	var target_drive_velocity := drive_input * DRIVE_SPEED
	var drive_rate := DRIVE_BRAKING if is_zero_approx(drive_input) else DRIVE_ACCELERATION
	_drive_velocity = move_toward(_drive_velocity, target_drive_velocity, drive_rate * delta)
	var next_x := clampf(position.x + _drive_velocity * delta, 160.0, 1120.0)
	if (next_x <= 160.0 and _drive_velocity < 0.0) or (next_x >= 1120.0 and _drive_velocity > 0.0):
		_drive_velocity = 0.0
	position.x = next_x
	_wheel_rotation = fposmod(_wheel_rotation + _drive_velocity * delta / 37.0, TAU)

	_boom_velocity = move_toward(_boom_velocity, arm_input.x * ARM_SPEED, ARM_ACCELERATION * delta)
	var requested_boom_angle := _boom_angle + _boom_velocity * delta
	_boom_angle = clampf(requested_boom_angle, -3.8, -2.3)
	if not is_equal_approx(_boom_angle, requested_boom_angle):
		_boom_velocity = 0.0
	_stick_velocity = move_toward(_stick_velocity, arm_input.y * ARM_SPEED, ARM_ACCELERATION * delta)
	var requested_stick_angle := _stick_angle + _stick_velocity * delta
	_stick_angle = clampf(requested_stick_angle, 2.75, 4.6)
	if not is_equal_approx(_stick_angle, requested_stick_angle):
		_stick_velocity = 0.0
	_bucket_velocity = move_toward(_bucket_velocity, bucket_input * BUCKET_SPEED, BUCKET_ACCELERATION * delta)
	var requested_bucket_angle := _bucket_angle + _bucket_velocity * delta
	_bucket_angle = clampf(requested_bucket_angle, -1.15, 1.15)
	if not is_equal_approx(_bucket_angle, requested_bucket_angle):
		_bucket_velocity = 0.0
	_bucket_wobble = move_toward(_bucket_wobble, 0.0, 2.8 * delta)
	queue_redraw()


func _draw() -> void:
	_draw_ground_shadow()
	_draw_arm()
	_draw_wheels()
	_draw_body()
	_draw_cab()


func _draw_ground_shadow() -> void:
	var points := PackedVector2Array()
	for index in range(32):
		var angle := TAU * float(index) / 32.0
		points.append(Vector2(cos(angle) * 151.0, 50.0 + sin(angle) * 12.0))
	draw_colored_polygon(points, Color(0.08, 0.07, 0.06, 0.24))


func _draw_wheels() -> void:
	for wheel_x in [-88.0, 83.0]:
		var center := Vector2(wheel_x, 34.0)
		draw_circle(center, 37.0, TIRE_COLOR)
		for tread in range(12):
			var angle := _wheel_rotation + TAU * float(tread) / 12.0
			var inner := center + Vector2.RIGHT.rotated(angle) * 31.0
			var outer := center + Vector2.RIGHT.rotated(angle) * 36.0
			draw_line(inner, outer, Color("394142"), 3.0, true)
		draw_circle(center, 20.0, METAL_COLOR)
		draw_arc(center, 18.0, 0.0, TAU, 32, Color("a5afab"), 2.0, true)
		draw_circle(center, 8.0, Color("d5d9d6"))
		for spoke in range(6):
			var angle := _wheel_rotation + TAU * float(spoke) / 6.0
			draw_line(center + Vector2.RIGHT.rotated(angle) * 9.0, center + Vector2.RIGHT.rotated(angle) * 16.0, Color("3c4445"), 2.0, true)
		for bolt in range(8):
			var angle := TAU * float(bolt) / 8.0
			draw_circle(center + Vector2.RIGHT.rotated(angle) * 15.0, 1.6, Color("d9dedb"))


func _draw_body() -> void:
	draw_rect(Rect2(-134.0, -17.0, 246.0, 49.0), Color("303839"))
	draw_rect(Rect2(-132.0, -15.0, 242.0, 45.0), _body_color)
	draw_rect(Rect2(-130.0, -13.0, 238.0, 4.0), _body_color.lightened(0.15))
	draw_rect(Rect2(-128.0, 21.0, 230.0, 10.0), _body_shade)
	draw_rect(Rect2(-119.0, -34.0, 64.0, 23.0), _body_shade)
	draw_rect(Rect2(-120.0, -30.0, 54.0, 3.0), Color("f8d36a"))
	for vent in range(4):
		var vent_x := -113.0 + float(vent) * 9.0
		draw_line(Vector2(vent_x, -25.0), Vector2(vent_x, -14.0), Color("3e4542"), 2.0)
	draw_line(Vector2(-119.0, -9.0), Vector2(-56.0, -9.0), Color("454d4d"), 2.0)
	draw_line(Vector2(-49.0, -8.0), Vector2(-49.0, 18.0), _body_shade, 2.0)
	draw_rect(Rect2(-38.0, 10.0, 55.0, 5.0), Color("343d3e"))
	for stripe in range(5):
		var stripe_x := -33.0 + float(stripe) * 10.0
		draw_line(Vector2(stripe_x, 10.0), Vector2(stripe_x + 5.0, 15.0), Color("e0b64b"), 2.0)
	draw_rect(Rect2(-96.0, -51.0, 9.0, 19.0), Color("515b59"))
	draw_rect(Rect2(-99.0, -54.0, 15.0, 5.0), Color("424a49"))
	draw_rect(Rect2(91.0, -24.0, 26.0, 18.0), Color("454d4d"))
	draw_rect(Rect2(108.0, -12.0, 8.0, 12.0), Color("d84f3f"))
	draw_rect(Rect2(-130.0, -2.0, 5.0, 12.0), Color("fff0a0"))
	draw_circle(Vector2(-83.0, -15.0), 4.0, Color("fff0a0"))
	draw_line(Vector2(-116.0, 8.0), Vector2(102.0, 8.0), Color(1.0, 0.89, 0.5, 0.35), 2.0)
	draw_circle(Vector2(45.0, -48.0), 3.0, Color("313b3c"))
	draw_rect(Rect2(52.0, -8.0, 18.0, 5.0), Color("444d4d"))
	draw_line(Vector2(55.0, -3.0), Vector2(70.0, -3.0), Color("aab2ae"), 2.0)


func _draw_cab() -> void:
	var cab := PackedVector2Array([
		Vector2(4.0, -16.0),
		Vector2(11.0, -93.0),
		Vector2(82.0, -93.0),
		Vector2(108.0, -17.0),
	])
	draw_colored_polygon(cab, _body_color)
	var cab_outline := cab.duplicate()
	cab_outline.append(cab_outline[0])
	draw_polyline(cab_outline, Color("303839"), 4.0, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(23.0, -28.0), Vector2(28.0, -82.0), Vector2(59.0, -82.0), Vector2(60.0, -28.0),
	]), GLASS_COLOR)
	draw_rect(Rect2(23.0, -28.0, 37.0, 2.0), Color("354243"))
	draw_polyline(PackedVector2Array([
		Vector2(23.0, -28.0), Vector2(28.0, -82.0), Vector2(59.0, -82.0), Vector2(60.0, -28.0),
	]), Color("354243"), 3.0, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(68.0, -82.0), Vector2(79.0, -82.0), Vector2(99.0, -28.0), Vector2(68.0, -28.0),
	]), Color("63aebb"))
	draw_polyline(PackedVector2Array([
		Vector2(68.0, -82.0), Vector2(79.0, -82.0), Vector2(99.0, -28.0), Vector2(68.0, -28.0), Vector2(68.0, -82.0),
	]), Color("354243"), 3.0, true)
	_draw_operator()
	draw_line(Vector2(31.0, -74.0), Vector2(49.0, -59.0), Color(0.91, 0.98, 0.96, 0.62), 2.0)
	draw_line(Vector2(73.0, -75.0), Vector2(89.0, -55.0), Color(0.91, 0.98, 0.96, 0.5), 2.0)
	draw_rect(Rect2(46.0, -46.0, 8.0, 20.0), Color("3b4444"))
	draw_line(Vector2(50.0, -30.0), Vector2(43.0, -24.0), Color("30393a"), 3.0, true)
	draw_arc(Vector2(42.0, -47.0), 8.0, 0.1, PI * 0.9, 16, Color("343d3e"), 2.0, true)
	draw_rect(Rect2(3.0, -99.0, 86.0, 9.0), _body_shade)
	draw_rect(Rect2(6.0, -99.0, 78.0, 2.0), _body_color.lightened(0.22))
	draw_rect(Rect2(66.0, -24.0, 5.0, 68.0), Color("434a4b"))
	draw_rect(Rect2(102.0, -63.0, 8.0, 5.0), Color("30393a"))
	draw_line(Vector2(106.0, -61.0), Vector2(115.0, -70.0), Color("424b4c"), 2.0)
	draw_rect(Rect2(110.0, -74.0, 9.0, 5.0), Color("7fc4cf"))
	draw_rect(Rect2(73.0, -105.0, 12.0, 7.0), Color("343d3e"))
	draw_circle(Vector2(79.0, -109.0), 5.0, Color("d84f3f"))


func _draw_operator() -> void:
	var bob := sin(_operator_phase) * 0.8
	var face_center := Vector2(42.0, -60.0 + bob)
	draw_colored_polygon(PackedVector2Array([
		Vector2(32.0, -50.0 + bob), Vector2(36.0, -53.0 + bob), Vector2(48.0, -53.0 + bob),
		Vector2(54.0, -47.0 + bob), Vector2(56.0, -29.0), Vector2(30.0, -29.0),
	]), Color("397b91"))
	var wave := sin(_operator_phase * 3.1) * 2.0
	draw_line(Vector2(51.0, -47.0 + bob), Vector2(55.0, -57.0 + bob + wave), Color("bc7655"), 4.0, true)
	draw_circle(Vector2(55.0, -58.0 + bob + wave), 3.0, Color("d39268"))
	draw_circle(face_center + Vector2(-8.0, 0.0), 2.0, Color("b8704e"))
	draw_circle(face_center + Vector2(8.0, 0.0), 2.0, Color("b8704e"))
	draw_circle(face_center, 8.5, Color("c67e57"))
	if _operator_reaction_time > 0.0:
		for eye_x in [-3.0, 3.0]:
			draw_circle(face_center + Vector2(eye_x, -1.0), 2.2, Color("fff5df"))
			draw_circle(face_center + Vector2(eye_x, -1.0), 0.9, Color("303839"))
			draw_line(face_center + Vector2(eye_x - 2.0, -4.0), face_center + Vector2(eye_x + 1.0, -5.0), Color("303839"), 1.5, true)
		draw_circle(face_center + Vector2(0.0, 4.1), 2.3, Color("473431"))
		draw_circle(face_center + Vector2(0.0, 4.1), 1.1, Color("e1a078"))
	else:
		draw_circle(face_center + Vector2(-3.0, -1.0), 1.1, Color("303839"))
		draw_circle(face_center + Vector2(3.0, -1.0), 1.1, Color("303839"))
		draw_arc(face_center + Vector2(0.0, 1.0), 3.3, 0.2, PI - 0.2, 14, Color("59372f"), 1.5, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(29.0, -66.0 + bob), Vector2(30.0, -74.0 + bob), Vector2(35.0, -79.0 + bob),
		Vector2(47.0, -79.0 + bob), Vector2(53.0, -73.0 + bob), Vector2(55.0, -66.0 + bob),
	]), Color("f4c543"))
	draw_polyline(PackedVector2Array([
		Vector2(29.0, -66.0 + bob), Vector2(30.0, -74.0 + bob), Vector2(35.0, -79.0 + bob),
		Vector2(47.0, -79.0 + bob), Vector2(53.0, -73.0 + bob), Vector2(55.0, -66.0 + bob),
	]), Color("735224"), 1.5, true)
	draw_line(Vector2(27.0, -66.0 + bob), Vector2(57.0, -66.0 + bob), Color("e1ab32"), 2.0, true)


func _draw_arm() -> void:
	var shoulder := Vector2(-112.0, -8.0)
	var boom_end := shoulder + Vector2.RIGHT.rotated(_boom_angle) * 116.0
	var stick_world_angle := _boom_angle + _stick_angle
	var wrist := boom_end + Vector2.RIGHT.rotated(stick_world_angle) * 94.0
	var bucket_world_angle := stick_world_angle + _bucket_angle

	var boom_direction := Vector2.RIGHT.rotated(_boom_angle)
	var boom_normal := boom_direction.rotated(PI * 0.5)
	var boom_cylinder_base := Vector2(-50.0, 12.0)
	var boom_cylinder_tip := shoulder + boom_direction * 66.0 + boom_normal * 19.0
	_draw_hydraulic_cylinder(boom_cylinder_base, boom_cylinder_tip, 10.0)
	var stick_direction := Vector2.RIGHT.rotated(stick_world_angle)
	var stick_normal := stick_direction.rotated(PI * 0.5)
	var stick_cylinder_base := boom_end - boom_direction * 29.0 + boom_normal * 11.0
	var stick_cylinder_tip := boom_end + stick_direction * 57.0 + stick_normal * 13.0
	_draw_hydraulic_cylinder(stick_cylinder_base, stick_cylinder_tip, 7.0)
	_draw_link(shoulder, boom_end, 27.0)
	_draw_link(boom_end, wrist, 20.0)
	draw_circle(shoulder, 15.0, _body_shade)
	draw_circle(boom_end, 10.0, Color("30393a"))
	draw_circle(boom_end, 5.0, Color("bcc4c1"))
	draw_circle(wrist, 8.0, Color("30393a"))
	_draw_bucket(wrist, bucket_world_angle + _bucket_wobble)


func _draw_hydraulic_cylinder(base: Vector2, tip: Vector2, width: float) -> void:
	draw_line(base, tip, Color("343d3e"), width + 4.0, true)
	draw_line(base, tip, Color("b9c3be"), width * 0.48, true)
	draw_circle(base, width * 0.72, Color("394344"))
	draw_circle(tip, width * 0.62, Color("394344"))


func _draw_link(start: Vector2, finish: Vector2, width: float) -> void:
	draw_line(start + Vector2(0.0, 4.0), finish + Vector2(0.0, 4.0), _body_shade, width + 4.0, true)
	draw_line(start, finish, _body_color, width, true)
	draw_line(start + Vector2(0.0, -width * 0.18), finish + Vector2(0.0, -width * 0.18), Color("ffda64"), 3.0, true)


func _draw_bucket(pivot: Vector2, angle: float) -> void:
	var forward := Vector2.RIGHT.rotated(angle)
	var normal := forward.rotated(PI * 0.5)
	var heel := pivot + forward * 4.0
	var mouth := pivot + forward * 38.0
	var lip := mouth + normal * 20.0
	var back := heel + normal * 36.0
	var shell := PackedVector2Array([heel, mouth, lip, back])
	draw_colored_polygon(shell, Color("5b6564"))
	if _bucket_fill > 0.0:
		var fill_back := heel + normal * (8.0 + _bucket_fill * 16.0)
		var fill_lip := mouth + normal * (8.0 + _bucket_fill * 9.0)
		draw_colored_polygon(PackedVector2Array([heel, mouth, fill_lip, fill_back]), Color("876039"))
	draw_polyline(PackedVector2Array([heel, mouth, lip, back, heel]), Color("333a3a"), 5.0, true)
	for tooth in range(3):
		var along := 0.18 + float(tooth) * 0.28
		var root := mouth.lerp(lip, along)
		draw_line(root, root + normal * 9.0, Color("c0c6c2"), 3.0, true)
