extends Node2D

const DEFAULT_ANIM := "default"
const HOLD_TIME := 0.1

const ROOM_TYPE_TO_ANIM := {
	0: "start",      # START
	1: "standart",   # STANDARD
	2: "shop",       # SHOP
	3: "armory",     # ARMORY
	4: "default",    # BLOOD_TRIBUTE
	5: "treasure",   # TREASURE
	6: "bank",       # BANK
	7: "default",    # GAMBLING
	8: "boss",       # BOSS
	9: "default",    # SECRET
	10: "default",   # STATUP
	11: "bank",      # BANK_SECRET
}

@export var dir: Vector2        # направление выхода: (1,0), (-1,0), (0,1), (0,-1)
@export var target_room_pos: Vector2  # логическая позиция соседней комнаты
@export var entrance_offset: Vector2  # локальный оффсет точки появления внутри целевой комнаты

var active := true
var _traversal := preload("res://game/presets/doors/door_traversal.gd").new()

@onready var _room_type_sprites: AnimatedSprite2D = $Room_type_sprites


func configure(direction: Vector2, target_pos: Vector2, target_room_type: int, offset: Vector2) -> void:
	dir = direction
	target_room_pos = target_pos
	entrance_offset = offset
	_apply_sprite_for_room_type(target_room_type)


func _apply_sprite_for_room_type(room_type: int) -> void:
	var sprites := _get_room_type_sprites()
	if sprites == null or sprites.sprite_frames == null:
		return

	var anim_name: String = ROOM_TYPE_TO_ANIM.get(room_type, DEFAULT_ANIM)
	if not sprites.sprite_frames.has_animation(anim_name):
		anim_name = DEFAULT_ANIM

	sprites.play(anim_name)


func _get_room_type_sprites() -> AnimatedSprite2D:
	if _room_type_sprites == null:
		_room_type_sprites = get_node_or_null("Room_type_sprites")
	return _room_type_sprites


func _physics_process(delta: float) -> void:
	_traversal.advance(self, Vector2.UP.rotated(rotation), delta, HOLD_TIME)


func _on_body_entered(body: Node2D) -> void:
	_traversal.enter(body)


func _on_body_exited(body: Node2D) -> void:
	_traversal.leave(body)


func reactivate_after_room_clear() -> void:
	active = true
	_traversal.reset()
