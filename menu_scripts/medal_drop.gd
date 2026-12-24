extends Node2D

const FLIGHT := 0.36
const GRAVITY := Vector2(0, 620)

var _slot: TextureRect
var _texture: Texture2D
var _big: bool
var _time: float
var _tilt: float
var _velocities: Array[Vector2] = []
var _lifetimes: Array[float] = []


func start(slot: TextureRect, medal: Texture2D, big: bool, delay: float) -> void:
	_slot = slot
	_texture = medal
	_big = big
	_time = -delay
	_tilt = deg_to_rad(randf_range(15, 25)) * (-1 if randf() < 0.5 else 1)
	z_index = 2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func finish() -> void:
	_slot.texture = _texture
	set_process(false)
	hide()
	queue_free()


func _process(delta: float) -> void:
	_time += delta
	if _time < 0:
		return
	position = _slot.size * 0.5
	if _time >= FLIGHT and _velocities.is_empty():
		_slot.texture = _texture
		z_index = 1
		var count := 34 if _big else 20
		for i in count:
			var angle := TAU * (i + randf()) / count
			_velocities.append(Vector2.from_angle(angle) * randf_range(115, 350))
			_lifetimes.append(randf_range(0.14, 0.38))
	elif _time >= FLIGHT + 0.38:
		finish()
		return
	queue_redraw()


func _draw() -> void:
	if _time < 0:
		return
	if _time < FLIGHT:
		var remaining := 1.0 - pow(_time / FLIGHT, 2.0)
		var origin := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect().get_center()
		draw_set_transform(origin * remaining, _tilt * remaining, Vector2.ONE * (1.0 + 4.0 * remaining))
		draw_texture_rect(_texture, Rect2(-_slot.size * 0.5, _slot.size), false)
		return

	var age := _time - FLIGHT
	var radius := _slot.size.x * (0.42 if _big else 0.21)
	for i in _velocities.size():
		var fade := 1.0 - age / _lifetimes[i]
		if fade <= 0.0:
			continue
		var velocity := _velocities[i]
		var tip := velocity.normalized() * radius + velocity * age + GRAVITY * age * age * 0.5
		var tail := tip - (velocity + GRAVITY * age) * 0.055 * fade
		draw_line(tail, tip, Color(1.0, 0.69, 0.26, fade), 3.0)
		draw_line(tail.lerp(tip, 0.4), tip, Color(1.0, 1.0, 0.92, fade), 2.0)
