extends BaseEnemy

enum State { IDLE, REPOSITION, ATTACK }

const MANTRAP_SCENE := preload("res://game/objects/obstacles/mantrap.tscn")
# The scene crops the detached trap out of this frame; the flight visual takes over.
const RELEASE_FRAME := 2

@export_group("Hard Stats")
@export var hard_base_hp := 120
@export var hard_move_speed := 95.0

@export_group("Spacing")
@export var preferred_min_distance := 160.0
@export var preferred_max_distance := 330.0
@export var reposition_duration := 1.0
@export var reposition_pause := 0.8

@export_group("Throw")
@export_range(0.1, 2.0) var flight_duration := 0.65
@export var arc_height := 75.0

var _max_traps := 3
var _trap_hp := 50
var _capture_duration := 2.0
var _trap_cooldown := 2.0

var state := State.IDLE
var _reposition_left := 0.0
var _reposition_pause_left := 0.0
var _retreating := false
var _release_pending := false
var _home_room: Node2D
var _traps: Array[Mantrap] = []


func _ready() -> void:
	super._ready()
	_home_room = _find_home_room()
	sprite.frame_changed.connect(_on_sprite_frame_changed)
	sprite.play(&"idle")


func _apply_level_buffs() -> void:
	base_hp = _scale_hp(hard_base_hp, -20, -40)
	move_speed = _scale_move_speed(hard_move_speed, -10.0, -20.0)
	_apply_cooldown_buff(1.0, 1.0)
	flight_duration = _apply_difficulty_offset(flight_duration, 0.15, 0.35)
	preferred_min_distance = _apply_difficulty_offset(preferred_min_distance, 0.0, -35.0)
	preferred_max_distance = _apply_difficulty_offset(preferred_max_distance, 0.0, 20.0)
	reposition_pause = _apply_difficulty_offset(reposition_pause, 0.2, 0.45)
	_max_traps = int(_apply_difficulty_offset(3, 0, -1))
	_trap_hp = int(_apply_difficulty_offset(50, -10, -25))
	_capture_duration = _apply_difficulty_offset(2.0, -0.25, -0.75)
	_trap_cooldown = _apply_difficulty_offset(2.0, 0.0, 1.0)
	super._apply_level_buffs()


func enemy_action() -> void:
	if not active or is_dead:
		return
	cooldown_timer.start()
	if state == State.ATTACK or hitstun > 0.0 or _get_attack_room() == null:
		return
	_face(player.global_position - global_position)
	velocity = Vector2.ZERO
	state = State.ATTACK
	sprite.play(&"attack")


func _physics_process(delta: float) -> void:
	if _release_pending:
		_release_pending = false
		if active and not is_dead:
			_throw_trap()
	super._physics_process(delta)


func _custom_physics(delta: float) -> void:
	if _get_attack_room() == null:
		_enter_idle()
		return
	if state == State.ATTACK:
		velocity = Vector2.ZERO
		return

	var to_player := player.global_position - global_position
	var distance := to_player.length()
	if state == State.IDLE:
		_face(to_player)
		_reposition_pause_left -= delta
		if _reposition_pause_left > 0.0:
			return
		if distance >= preferred_min_distance and distance <= preferred_max_distance:
			return
		_retreating = distance < preferred_min_distance
		_reposition_left = reposition_duration
		state = State.REPOSITION

	_reposition_left -= delta
	var reached_distance := distance >= preferred_min_distance if _retreating \
		else distance <= preferred_max_distance
	if reached_distance or _reposition_left <= 0.0:
		_enter_idle()
		return

	var direction: Vector2
	if _retreating:
		direction = -to_player.normalized() if distance > 0.0 else Vector2.LEFT
	else:
		direction = get_direction_to_player()
	_face(direction)
	velocity = direction * move_speed
	move_and_slide()
	if get_position_delta().is_zero_approx():
		_enter_idle()
	else:
		sprite.play(&"walk")


func _enter_idle() -> void:
	state = State.IDLE
	velocity = Vector2.ZERO
	_reposition_pause_left = reposition_pause
	sprite.play(&"idle")


func _face(direction: Vector2) -> void:
	if not is_zero_approx(direction.x):
		sprite.flip_h = direction.x < 0.0


func _on_field_view_area_body_exited(body: Node2D) -> void:
	if _another_player_visible(body):
		return
	super._on_field_view_area_body_exited(body)
	if body.is_in_group("player") and not is_dead:
		_release_pending = false
		_enter_idle()


func _on_sprite_frame_changed() -> void:
	if state == State.ATTACK and sprite.animation == &"attack" and sprite.frame == RELEASE_FRAME:
		# Do the landing shape query on the next physics tick.
		_release_pending = true


func _on_sprite_animation_finished() -> void:
	if not is_dead and sprite.animation == &"attack":
		_enter_idle()
	else:
		super._on_sprite_animation_finished()


func _throw_trap() -> void:
	var room := _get_attack_room()
	if room == null:
		return

	var target := player as Jonny
	var model := target.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var center := model.global_position
	var landing := center + target.get_real_velocity() * flight_duration
	var trap := MANTRAP_SCENE.instantiate() as Mantrap
	if not trap.can_land_at(room, landing):
		landing = center
		if not trap.can_land_at(room, landing):
			trap.free()
			return
	if not _make_trap_slot():
		trap.free()
		return

	# Debug-spawned enemies and their traps share the debug spawn parent.
	var parent := _home_room if is_instance_valid(_home_room) else get_parent()
	var side := -1.0 if sprite.flip_h else 1.0
	var launch := to_global(Vector2(24.0 * side, 0.0))
	trap.position = (parent as Node2D).to_local(launch)
	trap.base_hp = _trap_hp
	trap.capture_duration = _capture_duration
	trap.cooldown_duration = _trap_cooldown
	trap.prepare_throw(target, room, landing, flight_duration, arc_height)
	parent.add_child(trap)
	_traps.append(trap)


func _make_trap_slot() -> bool:
	for index in range(_traps.size() - 1, -1, -1):
		if not is_instance_valid(_traps[index]):
			_traps.remove_at(index)
			continue
		var trap := _traps[index]
		if trap.is_dead or trap.is_queued_for_deletion():
			_traps.remove_at(index)
	if _traps.size() < _max_traps:
		return true
	for index in _traps.size():
		var trap := _traps[index]
		if not trap.is_capturing():
			trap.queue_free()
			_traps.remove_at(index)
			return true
	return false


func _find_home_room() -> Node2D:
	var ancestor := get_parent()
	while ancestor != null:
		if ancestor is Node2D and ancestor.has_node("CameraBounds/CollisionShape2D"):
			return ancestor as Node2D
		ancestor = ancestor.get_parent()
	return null


func _get_attack_room() -> Node2D:
	if not is_instance_valid(player) or not player is Jonny:
		return null
	var target := player as Jonny
	var room := target.get_combat_room()
	if not is_instance_valid(room):
		return null
	if is_instance_valid(_home_room):
		return room if room == _home_room else null

	var bounds := room.get_node_or_null("CameraBounds/CollisionShape2D") as CollisionShape2D
	if bounds == null or bounds.shape == null:
		return null
	return room if bounds.shape.get_rect().has_point(bounds.to_local(global_position)) else null
