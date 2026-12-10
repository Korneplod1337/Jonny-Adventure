extends Node2D

const DEFAULT_EXPRESSION := &"smiley"
const BODY_HALF_CYCLE := 1.0
const BODY_FLOAT_OFFSET := Vector2(1.0, -4.0)
const HEAD_FLOAT_OFFSET := Vector2(0.0, -1.0)

signal struck

@onready var _visuals: Node2D = $Visuals
@onready var _head: AnimatedSprite2D = $Visuals/Head
@onready var _hurtbox_shape: CollisionShape2D = $Hurtbox/CollisionShape2D

var _accepts_hits := false
var _hit_flash: Tween


func _ready() -> void:
	_float(_visuals, BODY_FLOAT_OFFSET, BODY_HALF_CYCLE)
	_float(_head, HEAD_FLOAT_OFFSET, BODY_HALF_CYCLE * 2.0)


func set_expression(expression: StringName = DEFAULT_EXPRESSION) -> void:
	_head.animation = expression if _head.sprite_frames.has_animation(expression) else DEFAULT_EXPRESSION


func set_hittable(enabled: bool) -> void:
	_accepts_hits = enabled
	_hurtbox_shape.set_deferred("disabled", not enabled)


func hit(amount: float, _clear := false) -> void:
	if not _accepts_hits or amount <= 0.0:
		return
	if _hit_flash:
		_hit_flash.kill()
	_visuals.modulate = Color(1.0, 0.62, 0.62)
	_hit_flash = create_tween()
	_hit_flash.tween_property(_visuals, "modulate", Color.WHITE, 0.14)
	struck.emit()


func body_center() -> Vector2:
	return $Visuals/Body.global_position


func _float(part: Node2D, offset: Vector2, half_cycle: float) -> void:
	var rest := part.position
	var hover := create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	hover.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	hover.tween_property(part, "position", rest + offset, half_cycle)
	hover.tween_property(part, "position", rest, half_cycle)
