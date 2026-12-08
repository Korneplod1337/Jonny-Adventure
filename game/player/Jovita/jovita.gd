extends Jonny
class_name Jovita

const START_SCATTERHAND_EQUIP := preload("res://game/objects/Equipment/Weapon/equip/Scatterhand_equip.tscn")


func _init() -> void:
	player_name = "Jovita"
	base_max_hp = 2
	base_move_speed = 290.0
	base_luck = 0.4
	base_magic = 0.0
	base_damage = 25.0
	base_spread = 14.0
	base_range = 140.0
	base_fire_rate = 0.55
	hit_points_level = 2.0
	move_speed_level = 4.0
	luck_level = 4.0
	magic_level = 1.0
	damage_level = 1.0
	spread_level = 1.0
	range_level = 1.0
	fire_rate_level = 1.0


func _get_starting_health(_capacity: int) -> Dictionary:
	return {"red": 1, "green": 2, "blue": 0, "black": 1}


func _get_start_weapon_scene() -> PackedScene:
	return START_SCATTERHAND_EQUIP
