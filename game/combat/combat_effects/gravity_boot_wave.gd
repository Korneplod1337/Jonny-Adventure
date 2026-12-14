extends Node2D

const LIFETIME := 1.25
const FADE_TIME := 0.25
const SLOW_DURATION := 1.0
const RING_BANDS := 14
const WAVE_WIDTH := 94.0

var max_radius := 300.0
var damage := 0
var slow_duration := SLOW_DURATION
var knockback_distance := 0.0
var wave_color := Color(0.19, 0.53, 1.0)
var _elapsed := 0.0
var _radius := 0.0
var _affected: Dictionary = {}


func _ready() -> void:
	z_as_relative = false
	z_index = 9


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_radius = max_radius * minf(_elapsed / LIFETIME, 1.0)
	for enemy in get_tree().get_nodes_in_group("Enemy"):
		if not enemy.has_method("apply_gravity_slow") or enemy.get("is_dead") == true:
			continue
		var id := enemy.get_instance_id()
		if not _affected.has(id) and global_position.distance_squared_to(enemy.global_position) <= _radius * _radius:
			_affected[id] = true
			if slow_duration > 0.0:
				enemy.apply_gravity_slow(slow_duration)
			if knockback_distance > 0.0 and enemy is CharacterBody2D:
				enemy.move_and_collide(global_position.direction_to(enemy.global_position) * knockback_distance)
			if damage > 0:
				enemy.hit(damage, true)
	queue_redraw()
	if _elapsed >= LIFETIME:
		queue_free()


func _draw() -> void:
	var fade := clampf((LIFETIME - _elapsed) / FADE_TIME, 0.0, 1.0)
	var width := minf(WAVE_WIDTH, _radius)
	var band_width := width / RING_BANDS
	if band_width <= 0.0:
		return
	for index in range(RING_BANDS):
		var t := (float(index) + 0.5) / RING_BANDS
		var opacity := smoothstep(0.0, 0.88, t) * (1.0 - smoothstep(0.88, 1.0, t))
		var radius := _radius - width + width * t
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 128, Color(wave_color, 0.56 * fade * opacity),
			band_width + 0.5, true)
