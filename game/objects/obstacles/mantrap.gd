extends Node2D
class_name Mantrap

enum State { READY, CAPTURED, COOLDOWN, IN_FLIGHT }

const COIN_SCENE := preload("res://game/objects/coins/Coin.tscn")
const FLIGHT_SHADOW := preload("res://image/objects/shadow/shadow2.png")
const LANDING_MASK := RoomNavigationBaker.WALL_LAYER_MASK \
	| RoomNavigationBaker.OBSTACLE_LAYER_MASK | RoomNavigationBaker.GAP_LAYER_MASK
const RELEASE_HEIGHT := 42.0

@export var base_hp: int = 50
@export var capture_duration: float = 2.0
@export var cooldown_duration: float = 2.0
@export var player_phy_damage: int = 1

var current_hp: int
var is_dead: bool = false
var _state: State = State.READY
var _cycle_token: int = 0
var _trapped_player: Node2D = null
var _capture_revision: int
var _damage_flash_token: int = 0
var _was_thrown := false
var _throw_player: Jonny
var _throw_room: Node2D
var _throw_room_revision: int
var _launch_position: Vector2
var _landing_position: Vector2
var _flight_duration: float
var _flight_elapsed := 0.0
var _arc_height: float
var _flight_shadow: Sprite2D
var _ground_z_index: int
var _ground_sprite_scale: Vector2

@onready var _trap_area: Area2D = $TrapArea
@onready var _hit_area: Area2D = $HitArea
@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _hit_shape: CollisionShape2D = $HitArea/CollisionShape2D


func _ready() -> void:
	current_hp = base_hp
	_sprite.speed_scale = GameState.animated_world_speed
	if _state == State.IN_FLIGHT:
		_start_flight()
	else:
		_open_trap()


func _open_trap() -> void:
	_state = State.READY
	_set_trap_monitoring(true)
	_hit_area.set_deferred("monitoring", true)
	_hit_area.set_deferred("monitorable", true)
	_sprite.play("Open")


func can_land_at(room: Node2D, point: Vector2) -> bool:
	var bounds := room.get_node_or_null("CameraBounds/CollisionShape2D") as CollisionShape2D
	if bounds == null or bounds.shape == null:
		return false

	var trap_area := $TrapArea as Area2D
	var footprint := $TrapArea/CollisionShape2D as CollisionShape2D
	var parent := get_parent() as Node2D
	var landing_transform := (parent if parent != null else room).global_transform * transform
	landing_transform.origin = point
	var footprint_transform := landing_transform * trap_area.transform * footprint.transform
	var footprint_in_room := bounds.global_transform.affine_inverse() * footprint_transform
	if not bounds.shape.get_rect().encloses(footprint_in_room * footprint.shape.get_rect()):
		return false

	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = footprint.shape
	query.transform = footprint_transform
	query.collision_mask = LANDING_MASK
	query.collide_with_areas = true
	return room.get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


func prepare_throw(player: Jonny, room: Node2D, landing: Vector2, duration: float, height: float) -> void:
	_was_thrown = true
	_state = State.IN_FLIGHT
	_throw_player = player
	_throw_room = room
	_throw_room_revision = player.combat_room_revision
	_landing_position = landing
	_flight_duration = duration
	_arc_height = height


func _start_flight() -> void:
	_trap_area.monitoring = false
	_hit_area.monitoring = false
	_hit_area.monitorable = false
	_launch_position = global_position
	_ground_z_index = z_index
	_ground_sprite_scale = _sprite.scale
	z_index = 1
	_sprite.stop()
	_flight_shadow = Sprite2D.new()
	_flight_shadow.texture = FLIGHT_SHADOW
	_flight_shadow.z_as_relative = false
	_flight_shadow.z_index = _ground_z_index
	_flight_shadow.self_modulate.a = 0.65
	add_child(_flight_shadow)
	_update_flight_visual(0.0)


func _update_flight_visual(progress: float) -> void:
	global_position = _launch_position.lerp(_landing_position, progress)
	var lift := RELEASE_HEIGHT * (1.0 - progress) + 4.0 * _arc_height * progress * (1.0 - progress)
	_sprite.global_position = global_position + Vector2.UP * lift
	_sprite.scale = _ground_sprite_scale * lerpf(0.45, 1.0, progress)
	_flight_shadow.scale = Vector2.ONE * lerpf(0.35, 0.65, progress)


func _physics_process(delta: float) -> void:
	if _state == State.IN_FLIGHT:
		_process_flight(delta)
		return
	if _state != State.CAPTURED or _trapped_player == null:
		return
	if not is_instance_valid(_trapped_player):
		_trapped_player = null
		return
	if not _trapped_player.is_alive() or _trapped_player.combat_room_revision != _capture_revision:
		_release_player()
		_cycle_token += 1
		_begin_cooldown(_cycle_token)
		return
	_trapped_player.global_position = global_position
	_trapped_player.velocity = Vector2.ZERO


func _process_flight(delta: float) -> void:
	if not is_instance_valid(_throw_player) or not is_instance_valid(_throw_room) \
		or _throw_player.combat_room_revision != _throw_room_revision:
		queue_free()
		return
	_flight_elapsed += delta
	var progress := minf(1.0, _flight_elapsed / _flight_duration)
	_update_flight_visual(progress)
	if progress < 1.0:
		return
	if not can_land_at(_throw_room, global_position):
		queue_free()
		return
	_flight_shadow.queue_free()
	z_index = _ground_z_index
	_open_trap()


func is_capturing() -> bool:
	return _state == State.CAPTURED


func _on_trap_area_body_entered(body: Node2D) -> void:
	if _state != State.READY or is_dead:
		return
	if not body.is_in_group("player"):
		return
	if _was_thrown:
		var target := body as Jonny
		if target == null or not is_instance_valid(_throw_room) or target.get_combat_room() != _throw_room \
			or target.movement_locked or target.is_dashing:
			return
	_capture_player(body)


func _on_hit_area_area_entered(area: Area2D) -> void:
	if is_dead or _state == State.IN_FLIGHT or not area is BaseShot:
		return
	var shot := area as BaseShot
	if shot.exploded:
		return
	# Пойманный игрок может стрелять, но его снаряды проходят сквозь свой капкан.
	if _state == State.CAPTURED and _trapped_player != null and shot.player == _trapped_player:
		return
	if shot._register_pierce_hit(self, shot._get_final_damage()):
		# Melee swings finish through their own animation or timer.
		if not shot._try_ricochet(self) and not shot is SwordShot:
			shot.exploded = true
			shot.explosion(0)


func _capture_player(player: Node2D) -> void:
	_cycle_token += 1
	var my_token := _cycle_token

	_state = State.CAPTURED
	_trapped_player = player
	_capture_revision = player.combat_room_revision
	_set_trap_monitoring(false)

	player.global_position = global_position
	player.velocity = Vector2.ZERO
	player.set_trapped(true)

	_sprite.play("Close")
	player.take_damage(player_phy_damage)

	await get_tree().create_timer(capture_duration).timeout
	if my_token != _cycle_token or is_dead or not is_inside_tree():
		return

	_release_player()
	_begin_cooldown(my_token)


func _release_player() -> void:
	if _trapped_player != null and is_instance_valid(_trapped_player):
		_trapped_player.set_trapped(false)
	_trapped_player = null


func _exit_tree() -> void:
	_release_player()


func _begin_cooldown(token: int) -> void:
	_state = State.COOLDOWN
	_set_closed_visual()

	await get_tree().create_timer(cooldown_duration).timeout
	if token != _cycle_token or is_dead or not is_inside_tree():
		return

	_state = State.READY
	_set_trap_monitoring(true)
	_sprite.play("Open2")


func _set_trap_monitoring(enabled: bool) -> void:
	_trap_area.set_deferred("monitoring", enabled)


func _set_closed_visual() -> void:
	_sprite.animation = &"Close"
	_sprite.frame = _sprite.sprite_frames.get_frame_count(&"Close") - 1


func hit(amount: float, _clear := false) -> void:
	if is_dead or _state == State.IN_FLIGHT:
		return
	_flash_damage()
	current_hp -= amount
	if current_hp <= 0:
		die()


func _flash_damage() -> void:
	_damage_flash_token += 1
	var my_token := _damage_flash_token
	_sprite.modulate.a = 0.75
	await get_tree().create_timer(0.1).timeout
	if my_token != _damage_flash_token or not is_instance_valid(self):
		return
	_sprite.modulate.a = 1.0


func die() -> void:
	if is_dead:
		return
	is_dead = true
	_cycle_token += 1
	_state = State.COOLDOWN
	_release_player()
	_set_trap_monitoring(false)
	_hit_area.set_deferred("monitoring", false)
	_hit_area.set_deferred("monitorable", false)
	_hit_shape.set_deferred("disabled", true)
	_sprite.play("Break")


func _on_animation_finished() -> void:
	if _sprite.animation == &"Break":
		_try_spawn_coin()
		queue_free()


func _try_spawn_coin() -> void:
	if _was_thrown:
		return
	var player := DungeonManager.nearest_alive(global_position)
	if player == null:
		return
	var luck := StatManager.get_stat(player, "luck")
	if randf() < luck * 0.5:
		var coin := COIN_SCENE.instantiate()
		coin.global_position = global_position
		get_tree().current_scene.call_deferred("add_child", coin)
