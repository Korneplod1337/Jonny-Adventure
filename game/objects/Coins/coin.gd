extends Node2D

const THROW_DISTANCE := 82.0
const THROW_JITTER := 15.0
const THROW_DURATION := 0.28
const THROW_HEIGHT := 11.0 # Sprite-local pixels; the coin is scaled 2x.

var toss_offset := Vector2.ZERO
var thrower: Node2D
var throw_direction := Vector2.ZERO
var _origin := Vector2.ZERO
var _offset := Vector2.ZERO
var flight_time := 0.0
var landed := false
var shadow: Polygon2D


func _on_body_entered(body: Node) -> void:
	if body == thrower and flight_time < 0.7:
		return
	if not is_queued_for_deletion() and body.is_in_group("player") and body.is_alive():
		body.change_coins(1)
		SoundManager.play_coins(1)
		queue_free()
		if is_in_group("secret_floor_reward"):
			get_tree().current_scene.save_secret_checkpoint()

func _ready() -> void:
	$AnimatedSprite2D.play()
	set_physics_process(thrower != null)
	if thrower:
		_origin = global_position
		# Sample the landing point once, uniformly over a disk on the host.
		_offset = throw_direction.normalized() * THROW_DISTANCE \
				+ Vector2.from_angle(randf() * TAU) * sqrt(randf()) * THROW_JITTER
		$Area2D.monitoring = false
		shadow = Polygon2D.new()
		var points := PackedVector2Array()
		for i in 12:
			points.append(Vector2.from_angle(i * TAU / 12) * Vector2(6, 2.4))
		shadow.polygon = points
		shadow.color = Color(0, 0, 0, 0.45)
		shadow.z_index = -1
		add_child(shadow)
		return
	if toss_offset.is_zero_approx():
		return
	var origin := global_position
	var landing := origin + toss_offset
	var pickup := $Area2D as Area2D
	pickup.monitoring = false
	var toss := create_tween()
	toss.tween_method(func(t: float) -> void:
		global_position = origin.lerp(landing, t) + Vector2.UP * sin(PI * t) * 5.0
	, 0.0, 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	toss.tween_callback(pickup.set.bind("monitoring", true))


func _physics_process(delta: float) -> void:
	flight_time += delta
	if not landed:
		var t := minf(1, flight_time / THROW_DURATION)
		if not _offset.is_zero_approx():
			var next := _origin + _offset * t
			var query := PhysicsRayQueryParameters2D.create(global_position, next + _offset.normalized() * 9, 16 | 32)
			if get_world_2d().direct_space_state.intersect_ray(query).is_empty():
				global_position = next
			else:
				_offset = Vector2.ZERO
		$AnimatedSprite2D.position.y = -sin(t * PI) * THROW_HEIGHT
		if t >= 1:
			landed = true
			shadow.queue_free()
			$Area2D.monitoring = true
	if flight_time >= 0.7:
		set_physics_process(false)
		if is_instance_valid(thrower) and $Area2D.overlaps_body(thrower):
			_on_body_entered(thrower)
		thrower = null
