extends Jonny
class_name JonnyAlt

const START_TEST_SHOT_EQUIP := preload("res://game/objects/Equipment/Weapon/equip/TestShot_equip.tscn")
const START_DODGE_EQUIP := preload("res://game/objects/Equipment/Ability/equip/Dodge_equip.tscn")
const EXTRA_SHOT_DELAY := 0.2


func _init() -> void:
	player_name = "JonnyAlt"
	base_max_hp = 2
	base_move_speed = 240.0
	base_luck = 0.2
	base_magic = 0.0
	base_damage = 25.0
	base_spread = 14.0
	base_range = 150.0
	base_fire_rate = 0.8
	hit_points_level = 1.0
	move_speed_level = 1.0
	luck_level = 1.0
	magic_level = 1.0
	damage_level = 3.0
	spread_level = 1.0
	range_level = 3.0
	fire_rate_level = 1.0


func _get_starting_health(_capacity: int) -> Dictionary:
	return {"red": 2, "green": 0, "blue": 0, "black": 4}


func _get_start_weapon_scene() -> PackedScene:
	return START_TEST_SHOT_EQUIP


func _get_start_ability_scene() -> PackedScene:
	return START_DODGE_EQUIP


func charged_shot_angles() -> Array[float]:
	return [0.0, 0.0]


func fire(shot_dir: Vector2) -> void:
	if not shot_scene:
		return
	var shot := _spawn_weapon_shot(shot_dir, true)
	if shot == null:
		return
	_update_weapon_reload(shot.extra_reload)
	if shot is SolarisShot or cult.occupied():
		return
	var heal_charge := shot.steal_life_charge
	var weapon_attack := shot.weapon_attack
	var weapon := shot_scene
	var enchantment := shot_enchantment
	var room_revision := combat_room_revision
	weapon_attack.pending_repeats += 1
	get_tree().create_timer(EXTRA_SHOT_DELAY, false).timeout.connect(
		func() -> void:
			if shot_scene == weapon and shot_enchantment == enchantment and combat_room_revision == room_revision:
				_spawn_extra_shot(shot_dir, heal_charge, weapon_attack)
			finish_weapon_repeat(weapon_attack)
	)


func _spawn_extra_shot(shot_dir: Vector2, heal_charge: StealLifeAbility.HealCharge,
		weapon_attack: WeaponAttack) -> void:
	if not shot_scene or is_shooting_blocked():
		return
	_spawn_weapon_shot(shot_dir, false, 0.0, heal_charge, weapon_attack)
