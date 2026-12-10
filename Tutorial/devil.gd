extends Node2D

const DEFAULT_EXPRESSION := &"smiley"
const BODY_HALF_CYCLE := 1.0
const BODY_FLOAT_OFFSET := Vector2(1.0, -4.0)
const HEAD_FLOAT_OFFSET := Vector2(0.0, -1.0)

@onready var _visuals: Node2D = $Visuals
@onready var _head: AnimatedSprite2D = $Visuals/Head


func _ready() -> void:
	_float(_visuals, BODY_FLOAT_OFFSET, BODY_HALF_CYCLE)
	_float(_head, HEAD_FLOAT_OFFSET, BODY_HALF_CYCLE * 2.0)


func set_expression(expression: StringName = DEFAULT_EXPRESSION) -> void:
	_head.animation = expression if _head.sprite_frames.has_animation(expression) else DEFAULT_EXPRESSION


func _float(part: Node2D, offset: Vector2, half_cycle: float) -> void:
	var rest := part.position
	var hover := create_tween().set_loops().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	hover.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	hover.tween_property(part, "position", rest + offset, half_cycle)
	hover.tween_property(part, "position", rest, half_cycle)
