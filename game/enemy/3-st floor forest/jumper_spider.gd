extends EnemySpiderSoldier

enum State { CHASE, PREPARE, JUMP }

const FLYING_LAYER := 64
const LANDING_MASK := RoomNavigationBaker.WALL_LAYER_MASK \
	| RoomNavigationBaker.OBSTACLE_LAYER_MASK | RoomNavigationBaker.GAP_LAYER_MASK

@export_group("Jump")
@export var walk_distance := 150.0
@export var long_jump_distance := 200.0
@export_range(0.1, 5.0) var prepare_time := 1.5
@export_range(0.1, 5.0) var short_jump_time := 0.5
@export_range(0.1, 5.0) var long_jump_time := 1.5
@export_range(1.0, 500.0) var short_jump_height := 45.0
@export_range(1.0, 500.0) var long_jump_height := 160.0

var state := State.CHASE
var _elapsed := 0.0
var _jump_cooldown := 0.0
var _launch: Vector2
var _target: Vector2
var _duration: float
var _height: float

@onready var _shadow: Node2D = $Shadow
@onready var _body_shape: CollisionShape2D = $CollisionShape2D
@onready var _effects: Marker2D = $EffectAnchor
@onready var _ground_layer := collision_layer
@onready var _shadow_scale := _shadow.scale
@onready var _sprite_pos := sprite.position
@onready var _shape_pos := _body_shape.position
@onready var _effects_pos := _effects.position


func _apply_level_buffs() -> void:
	super._apply_level_buffs()
	_apply_cooldown_buff()
	cooldown_time = maxf(5.0, cooldown_time)


func _update_locomotion_animation() -> void:
	if is_dead or state == State.JUMP:
		return
	if not active:
		state = State.CHASE
	if state == State.PREPARE:
		return
	direction_timer = 0.0
	sprite.play(&"walk" if active else &"idle")


func get_direction_to_player(path_lookahead: float = 0.0) -> Vector2:
	if player and _cached_nav_path.size() < 2:
		return global_position.direction_to(player.global_position)
	return super.get_direction_to_player(path_lookahead)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_jump_cooldown = maxf(0.0, _jump_cooldown - delta)
	# Потеря игрока из виду и попадания не должны останавливать полёт.
	if state == State.JUMP:
		hitstun = maxf(0.0, hitstun - delta)
		_advance_jump(delta)
		return
	if state == State.PREPARE and (player_in_hit_range or not is_instance_valid(player)):
		state = State.CHASE
		_update_locomotion_animation()
	super._physics_process(delta)


func _custom_physics(delta: float) -> void:
	var to_player := player.global_position - global_position
	var distance := to_player.length()
	# Перезарядка считается между отрывами от земли, включая подготовку.
	if distance <= walk_distance or _jump_cooldown > prepare_time + 0.00001:
		if state == State.PREPARE:
			state = State.CHASE
			_update_locomotion_animation()
		super._custom_physics(delta)
		return

	velocity = Vector2.ZERO
	sprite.flip_h = to_player.x < 0.0
	if state != State.PREPARE:
		state = State.PREPARE
		_elapsed = 0.0
		sprite.play(&"prepare", 1.5 / prepare_time)
		return
	_elapsed += delta
	if _elapsed >= prepare_time or is_equal_approx(_elapsed, prepare_time):
		_start_jump(distance < long_jump_distance)


func _start_jump(short_jump: bool) -> void:
	state = State.JUMP
	_launch = global_position
	_target = player.global_position
	_duration = short_jump_time if short_jump else long_jump_time
	_height = short_jump_height if short_jump else long_jump_height
	_elapsed = 0.0
	_jump_cooldown = cooldown_time
	collision_layer = FLYING_LAYER
	$HitArea.monitoring = false
	player_in_hit_range = false
	sprite.z_index += 1
	sprite.animation = &"jump"
	sprite.pause()
	sprite.frame = 0


func _advance_jump(delta: float) -> void:
	_elapsed += delta
	var t := minf(1.0, _elapsed / _duration)
	if is_equal_approx(t, 1.0):
		t = 1.0
	global_position = _launch.lerp(_target, t)
	var arc := 4.0 * t * (1.0 - t)
	# Корень и тень движутся по земле. Высота задана в мировых пикселях.
	var lift := to_local(global_position + Vector2.UP * (_height * arc))
	sprite.position = _sprite_pos + lift
	_body_shape.position = _shape_pos + lift
	_effects.position = _effects_pos + lift
	var relative_height := _height / maxf(short_jump_height, long_jump_height)
	_shadow.scale = _shadow_scale * (1.0 - 0.35 * arc * relative_height)
	var frames := sprite.sprite_frames.get_frame_count(&"jump")
	sprite.frame = mini(int(t * frames), frames - 1)
	if t < 1.0:
		return

	global_position = _safe_landing()
	collision_layer = _ground_layer
	$HitArea.monitoring = true
	sprite.z_index -= 1
	state = State.CHASE
	_pathfind_cooldown = 0.0
	_update_locomotion_animation()


func _safe_landing() -> Vector2:
	# У стены или пропасти игрок может поместиться там, где паук шире.
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = _body_shape.shape
	query.collision_mask = LANDING_MASK
	query.collide_with_areas = true
	var space := get_world_2d().direct_space_state
	var point := _target
	while point != _launch:
		var footprint := _body_shape.global_transform
		footprint.origin += point - global_position
		query.transform = footprint
		if space.intersect_shape(query, 1).is_empty():
			return point
		point = point.move_toward(_launch, 4.0)
	return _launch


func die() -> void:
	if state == State.JUMP and not is_dead:
		sprite.position = _sprite_pos
		_effects.position = _effects_pos
		_shadow.scale = _shadow_scale
		sprite.z_index -= 1
	super.die()
