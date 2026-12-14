extends BaseAbility

const SPEED_MULT := 4.0

var travel_distance := 180.0
var direction_multiplier := 1.0

var _active := false
var _direction := Vector2.ZERO
var _distance_left := 0.0
var _start_position := Vector2.ZERO


func can_activate() -> bool:
	return super.can_activate() and not player.is_dashing


func activate() -> bool:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down").normalized()
	if direction == Vector2.ZERO and player.now_move_direction.length() > 1.0:
		direction = player.now_move_direction.normalized()
	if direction == Vector2.ZERO:
		return false

	_active = true
	_direction = direction * direction_multiplier
	_distance_left = travel_distance + (20.0 if is_fortified() else 0.0)
	_start_position = player.global_position
	player.is_dashing = true
	player._update_enemy_collision()
	return true


func process_movement(delta: float) -> bool:
	if not _active or delta <= 0.0:
		return false
	var step := minf(player.move_speed * SPEED_MULT * delta, _distance_left)
	player.velocity = _direction * (step / delta)
	_distance_left -= step
	return true


func finish_movement_step() -> void:
	if _active and _distance_left <= 0.001:
		_end_motion()


func cancel_movement() -> void:
	if _active:
		_end_motion()
		player.velocity = Vector2.ZERO


func _end_motion() -> void:
	_active = false
	player.finish_dash(_start_position)


func _exit_tree() -> void:
	if _active and is_instance_valid(player) and player.is_inside_tree():
		cancel_movement()
	super._exit_tree()
