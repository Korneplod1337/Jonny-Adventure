extends Jonny
class_name Jonnytta

const START_SWORD_EQUIP := preload("res://game/objects/Equipment/Weapon/equip/Sword_equip.tscn")

## Базы нужно ставить в _init: @onready-статы (spread, damage, …)
## считаются ДО _ready() и иначе остаются с дефолтами Jonny.
func _init() -> void:
	player_name = "Jonnytta"
	base_max_hp = 5
	base_move_speed = 240.0
	base_luck = 0.2
	base_magic = 0.0
	base_damage = 32.0
	base_spread = 42.0
	base_range = 160.0
	base_fire_rate = 0.55
	# Сброс наследства Jonny (hit_points=2, fire_rate=3), затем свои уровни.
	hit_points_level = 1.0
	move_speed_level = 1.0
	luck_level = 1.0
	magic_level = 1.0
	damage_level = 1.0
	spread_level = 3.0
	range_level = 2.0
	fire_rate_level = 1.0
	start_coins = 2


func _get_starting_health(capacity: int) -> Dictionary:
	return {"red": capacity, "green": 0, "blue": 0, "black": 0}


func _get_start_weapon_scene() -> PackedScene:
	return START_SWORD_EQUIP
