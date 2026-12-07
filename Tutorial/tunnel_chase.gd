extends Node2D

const BEAVER := preload("res://Tutorial/Beaver_test.tscn")
const ROCKS := [
	preload("res://image/objects/obstacles/rock22.png"),
	preload("res://image/objects/obstacles/rock23.png"),
	preload("res://image/objects/obstacles/rock24.png"),
	preload("res://image/objects/obstacles/rock25.png"),
]
const CHASE_SPEED := 300.0
const BEAVER_SPEED := 338.0
const BEAVER_START_GAP := 335.0
const COLLAPSE_CLEARANCE := 85.0
const LOOK_BACK_TIME := 1.0

signal finished(search_position: Vector2)

@onready var _collapse_point: Marker2D = $"../CollapsePoint"
@onready var _chase_stop: Marker2D = $"../ChaseStop"

var _player: Jonny
var _beavers: Array[CharacterBody2D] = []
var _look_back_left := 0.0
var _collapsed := false


func _ready() -> void:
	set_physics_process(false)


func begin(player: Jonny, start: Vector2) -> void:
	_player = player
	for index in 4:
		var beaver := BEAVER.instantiate() as CharacterBody2D
		beaver.position = start + Vector2(-BEAVER_START_GAP - index * 64, [-8, 24, -45, 50][index])
		add_child(beaver)
		beaver.get_node("Walk").play("walk")
		beaver.get_node("Walk").frame = index
		_beavers.append(beaver)
	_player.flip_body(false)
	_player.play_body("walk_h")
	_player.play_head("right")
	SoundManager.start_walking()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_player.velocity = Vector2.RIGHT * CHASE_SPEED
	_player.move_and_slide()
	for beaver in _beavers:
		beaver.velocity = Vector2.RIGHT * BEAVER_SPEED
		beaver.move_and_slide()

	if not _collapsed and _player.position.x >= _collapse_point.position.x + COLLAPSE_CLEARANCE:
		_collapse()
	elif _look_back_left > 0.0:
		_look_back_left -= delta
		if _look_back_left <= 0.0:
			_player.play_head("right")

	if not _collapsed or _look_back_left > 0.0 or _player.position.x < _chase_stop.position.x:
		return
	_player.velocity = Vector2.ZERO
	_player.play_body("afk_default")
	_player.play_head("down")
	for beaver in _beavers:
		beaver.queue_free()
	_beavers.clear()
	SoundManager.stop_walking()
	set_physics_process(false)
	finished.emit(_collapse_point.position + Vector2(55.0, 0.0))


func _collapse() -> void:
	_collapsed = true
	_look_back_left = LOOK_BACK_TIME
	_player.play_head("left")
	SoundManager.play_crack()
	SoundManager.play_breaking()

	var barrier := StaticBody2D.new()
	barrier.position = _collapse_point.position
	barrier.collision_layer = 16
	barrier.collision_mask = 0
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(80.0, 214.0)
	collision.shape = shape
	barrier.add_child(collision)
	add_child(barrier)

	for index in 17:
		var rock := Sprite2D.new()
		rock.texture = ROCKS[index % ROCKS.size()]
		rock.z_index = 1
		rock.scale = Vector2.ONE * randf_range(1.8, 3.3)
		rock.position = Vector2(_collapse_point.position.x + randf_range(-32.0, 31.0), -420.0)
		rock.rotation = randf_range(-TAU, TAU)
		add_child(rock)
		var fall := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel()
		var duration := randf_range(0.26, 0.50)
		var landing := -108.0 + index * 12.0
		fall.tween_property(rock, "position:y", landing, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_property(rock, "rotation", randf_range(-0.5, 0.5), duration)
