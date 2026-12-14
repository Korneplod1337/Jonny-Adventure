extends EnemySpider
class_name EnemySpiderSoldier

@export var hard_move_speed_min: float = 140.0
@export var hard_move_speed_max: float = 200.0
@export var hard_direction_change_min: float = 0.2
@export var hard_direction_change_max: float = 0.8

const MOVE_SPEED_MIN_MED_OFFSET := -20.0
const MOVE_SPEED_MIN_EASY_OFFSET := -40.0
const MOVE_SPEED_MAX_MED_OFFSET := -20.0
const MOVE_SPEED_MAX_EASY_OFFSET := -40.0
const HP_MED_OFFSET := -10
const HP_EASY_OFFSET := -20
const DAMAGE_MED_OFFSET := 0
const DAMAGE_EASY_OFFSET := 0
const DIRECTION_CHANGE_MIN_MED_OFFSET := 0.0
const DIRECTION_CHANGE_MIN_EASY_OFFSET := 0.3
const DIRECTION_CHANGE_MAX_MED_OFFSET := 0.2
const DIRECTION_CHANGE_MAX_EASY_OFFSET := 0.2

var move_speed_min: float
var move_speed_max: float
var direction_change_min: float
var direction_change_max: float
var _speed_range_min_ratio: float = 1.0
var _speed_range_max_ratio: float = 1.0

var wander_direction := Vector2.RIGHT
var current_speed := 100.0
var direction_timer := 0.0


func _ready() -> void:
	super._ready()
	_update_locomotion_animation()


func _on_blind_timer_timeout() -> void:
	if is_dead:
		return
	super._on_blind_timer_timeout()
	if active:
		_pick_new_wander_params()
	_update_locomotion_animation()


func _update_locomotion_animation() -> void:
	if is_dead:
		return
	if active:
		sprite.play("default")
	elif sprite.sprite_frames.has_animation("idle"):
		sprite.play("idle")


func _on_field_view_area_body_exited(body: Node2D) -> void:
	if is_dead:
		return
	super._on_field_view_area_body_exited(body)
	_update_locomotion_animation()


func _apply_level_buffs() -> void:
	move_speed_min = _scale_move_speed(
		hard_move_speed_min, MOVE_SPEED_MIN_MED_OFFSET, MOVE_SPEED_MIN_EASY_OFFSET
	)
	move_speed_max = _scale_move_speed(
		hard_move_speed_max, MOVE_SPEED_MAX_MED_OFFSET, MOVE_SPEED_MAX_EASY_OFFSET
	)
	base_move_speed = (move_speed_min + move_speed_max) * 0.5
	move_speed = base_move_speed
	_speed_range_min_ratio = move_speed_min / base_move_speed
	_speed_range_max_ratio = move_speed_max / base_move_speed
	base_hp = _scale_hp(hard_base_hp, HP_MED_OFFSET, HP_EASY_OFFSET)
	damage = _scale_damage(hard_damage, DAMAGE_MED_OFFSET, DAMAGE_EASY_OFFSET)
	direction_change_min = _apply_difficulty_offset(
		hard_direction_change_min,
		DIRECTION_CHANGE_MIN_MED_OFFSET,
		DIRECTION_CHANGE_MIN_EASY_OFFSET
	)
	direction_change_max = _apply_difficulty_offset(
		hard_direction_change_max,
		DIRECTION_CHANGE_MAX_MED_OFFSET,
		DIRECTION_CHANGE_MAX_EASY_OFFSET
	)
	_apply_spider_angle_deviation()
	super._apply_level_buffs()


func _custom_physics(delta: float) -> void:
	if not player:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var to_player := player.global_position - global_position
	if to_player.length() <= base_move_stop_distance:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	direction_timer -= delta
	if direction_timer <= 0.0:
		_pick_new_wander_params()

	velocity = wander_direction * current_speed * get_gravity_speed_multiplier()
	sprite.flip_h = wander_direction.x < 0.0
	move_and_slide()


func _pick_new_wander_params() -> void:
	direction_timer = randf_range(direction_change_min, direction_change_max)
	var speed_before_gravity := move_speed / get_gravity_speed_multiplier()
	current_speed = randf_range(
		speed_before_gravity * _speed_range_min_ratio,
		speed_before_gravity * _speed_range_max_ratio
	)

	if not player:
		wander_direction = Vector2.RIGHT.rotated(randf() * TAU)
		return

	var to_player := get_direction_to_player()
	if to_player.length_squared() < 0.01:
		wander_direction = Vector2.RIGHT.rotated(
			deg_to_rad(randf_range(-angle_deviation, angle_deviation))
		)
		return

	var base_angle := to_player.angle()
	var offset := deg_to_rad(randf_range(-angle_deviation, angle_deviation))
	wander_direction = Vector2.from_angle(base_angle + offset)
