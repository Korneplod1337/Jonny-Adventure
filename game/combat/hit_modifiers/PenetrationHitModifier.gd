class_name PenetrationHitModifier
extends HitModifier

@export var bonus: int = 1


func apply(info: DamageInfo) -> void:
	info.penetration = modify_penetration(info.penetration)


func modify_penetration(value: int) -> int:
	return value + bonus
