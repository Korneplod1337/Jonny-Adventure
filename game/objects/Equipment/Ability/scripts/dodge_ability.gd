## Backward dodge with the same active effect and landing rules as Dash.
class_name DodgeAbility
extends "res://game/objects/Equipment/Ability/scripts/dash_movement_ability.gd"


func _init() -> void:
	ability_id = "Dodge"
	travel_distance = 200.0
	direction_multiplier = -1.0
	cooldown_type = CooldownType.TIME
	cooldown_time = 10.0
	fortified_cooldown_time = cooldown_time - 4.0
	cooldown_room_recharge = 1
