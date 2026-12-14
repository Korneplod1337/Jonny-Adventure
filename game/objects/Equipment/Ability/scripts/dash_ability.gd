## Forward dash; its active effect ignores enemies, projectiles and gaps.
class_name DashAbility
extends "res://game/objects/Equipment/Ability/scripts/dash_movement_ability.gd"


func _init() -> void:
	ability_id = "Dash"
	travel_distance = 180.0
	cooldown_type = CooldownType.TIME
	cooldown_time = 10.0
	fortified_cooldown_time = cooldown_time - 4.0
	cooldown_room_recharge = 1
