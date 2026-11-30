class_name HitModifier
extends Resource

func is_per_target() -> bool:
	return false

func apply(_info: DamageInfo) -> void:
	pass


func modify_penetration(value: int) -> int:
	return value
