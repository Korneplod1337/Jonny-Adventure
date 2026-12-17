extends Node2D

const SNOWFLAKE := preload("res://image/effect_sprites/status_bar/snowflake.png")
const MAX_FLAKES := 30
const OFFSCREEN_MARGIN := 75.0
const WIND_MARGIN := 48.0
const MAX_THROW_SPEED := 650.0

class Snowflake extends Sprite2D:
	var fall_speed: float
	var spin: float
	var flutter: float
	var drift := Vector2.ZERO
	var original_size: float
	var opacity: float
	var melting := false
	var melt_progress := 0.0


@onready var _menu: CanvasLayer = get_parent()
@onready var _button_container: Control = $"../Control_main"

var _rng := RandomNumberGenerator.new()
var _flakes: Array[Snowflake] = []
var _button_centers: Dictionary[FloatingMenuButton, Vector2] = {}
var _active := false
var _spawn_delay := 0.0
var _held: Snowflake
var _grab_offset := Vector2.ZERO
var _throw_velocity := Vector2.ZERO
var _last_motion_time := 0


func _process(delta: float) -> void:
	if not _menu.visible or (not NewYearMode.enabled and _flakes.is_empty()):
		if _active:
			_clear_snow()
		return
	_active = true

	var viewport_rect := get_viewport_rect()
	if NewYearMode.enabled:
		_spawn_delay -= delta
		if _spawn_delay <= 0.0 and _flakes.size() < MAX_FLAKES:
			_spawn_flake(viewport_rect)
			_spawn_delay = _rng.randf_range(0.35, 0.65)

	var mouse := get_local_mouse_position()
	if _held != null and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_release_flake(mouse)
	if _held == null and viewport_rect.has_point(mouse) \
			and get_viewport().gui_get_hovered_control() == null:
		var touched := _flake_at(mouse)
		if touched != null:
			touched.melting = true

	_apply_button_wind(delta)
	for index in range(_flakes.size() - 1, -1, -1):
		var flake := _flakes[index]
		_move_flake(flake, mouse, delta)
		if flake.melt_progress >= 1.0 or flake.position.y > viewport_rect.end.y + OFFSCREEN_MARGIN:
			if flake == _held:
				_held = null
			_flakes.remove_at(index)
			flake.queue_free()


func _input(event: InputEvent) -> void:
	if _held == null or not _menu.visible:
		return
	if event is InputEventMouseMotion:
		_throw_velocity = event.velocity.limit_length(MAX_THROW_SPEED)
		_last_motion_time = Time.get_ticks_msec()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and not event.pressed:
		_release_flake(make_input_local(event).position)


func _unhandled_input(event: InputEvent) -> void:
	# GUI gets the click first, including buttons that are being dragged.
	if not _active or not _menu.visible or _held != null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed:
		var mouse: Vector2 = make_input_local(event).position
		var flake := _flake_at(mouse)
		if flake != null:
			_held = flake
			_held.melting = true
			_grab_offset = _held.position - mouse
			_throw_velocity = Vector2.ZERO
			_last_motion_time = 0
			get_viewport().set_input_as_handled()


func _spawn_flake(viewport_rect: Rect2) -> void:
	var flake := Snowflake.new()
	flake.texture = SNOWFLAKE
	flake.position = Vector2(
		_rng.randf_range(viewport_rect.position.x, viewport_rect.end.x),
		viewport_rect.position.y - _rng.randf_range(15.0, 40.0)
	)
	flake.fall_speed = _rng.randf_range(48.0, 86.0)
	flake.rotation = _rng.randf_range(-PI, PI)
	flake.spin = _rng.randf_range(0.2, 0.65) * (-1.0 if _rng.randf() < 0.5 else 1.0)
	flake.flutter = _rng.randf_range(0.0, TAU)
	flake.original_size = _rng.randf_range(0.5, 0.9)
	flake.opacity = _rng.randf_range(0.4, 0.7)
	flake.scale = Vector2.ONE * flake.original_size
	flake.modulate.a = flake.opacity
	add_child(flake)
	_flakes.append(flake)


func _flake_at(point: Vector2) -> Snowflake:
	var nearest: Snowflake
	var nearest_distance := INF
	for flake in _flakes:
		var distance := point.distance_squared_to(flake.position)
		var radius := maxf(8.0, 14.0 * flake.scale.x)
		if distance <= radius * radius and distance < nearest_distance:
			nearest = flake
			nearest_distance = distance
	return nearest


func _release_flake(mouse: Vector2) -> void:
	_held.position = mouse + _grab_offset
	_held.drift = _throw_velocity if Time.get_ticks_msec() - _last_motion_time <= 120 else Vector2.ZERO
	_held = null


func _move_flake(flake: Snowflake, mouse: Vector2, delta: float) -> void:
	var held := flake == _held
	if held:
		flake.position = mouse + _grab_offset
	else:
		flake.flutter += delta * 1.5
		flake.drift *= exp(-2.2 * delta)
		var breeze := Vector2(sin(flake.flutter) * 15.0, flake.fall_speed)
		flake.position += (breeze + flake.drift) * delta
	flake.rotation += flake.spin * delta

	if flake.melting:
		flake.melt_progress = minf(1.0, flake.melt_progress + delta / (2.0 if held else 4.0))
		flake.modulate.a = flake.opacity * (1.0 - flake.melt_progress)
		flake.scale = Vector2.ONE * flake.original_size * lerpf(1.0, 0.3, flake.melt_progress)


func _apply_button_wind(delta: float) -> void:
	for child in _button_container.get_children():
		var button := child as FloatingMenuButton
		if button == null:
			continue
		if not button.is_visible_in_tree() or button.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			_button_centers.erase(button)
			continue

		var transform_in_layer := button.get_global_transform()
		var center := transform_in_layer * (button.size * 0.5)
		var previous: Vector2 = _button_centers.get(button, center)
		_button_centers[button] = center
		var travel := center - previous
		if travel.length_squared() < 0.01:
			continue
		var velocity := (travel / maxf(delta, 0.001)).limit_length(950.0)
		var half_size := button.size * 0.5
		var to_button := transform_in_layer.affine_inverse()
		for flake in _flakes:
			if flake == _held:
				continue
			# Check the path between frames so even a fast throw leaves a soft wake.
			var closest := Geometry2D.get_closest_point_to_segment(flake.position, previous, center)
			var offset := to_button.basis_xform(flake.position - closest)
			var outside := offset - offset.clamp(-half_size, half_size)
			var edge_distance := transform_in_layer.basis_xform(outside).length()
			var falloff := maxf(0.0, 1.0 - edge_distance / WIND_MARGIN)
			flake.drift = (flake.drift + velocity * (falloff * falloff * 4.0 * delta)) \
				.limit_length(MAX_THROW_SPEED)


func _clear_snow() -> void:
	_active = false
	_held = null
	_spawn_delay = 0.0
	_button_centers.clear()
	for flake in _flakes:
		flake.queue_free()
	_flakes.clear()
