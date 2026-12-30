extends Jonny
class_name JonnyttaAlt

const START_SPEAR_EQUIP := preload("res://game/objects/Equipment/Weapon/equip/Spear_equip.tscn")
const START_DODGE_EQUIP := preload("res://game/objects/Equipment/Ability/equip/Dodge_equip.tscn")
const TRIPLE_ANGLES_DEG: Array[float] = [-30.0, 0.0, 30.0]
const WEAPON_SCALE_MULT := 0.75


func _init() -> void:
	player_name = "JonnyttaAlt"
	base_max_hp = 5
	base_move_speed = 240.0
	base_luck = 0.2
	base_magic = 0.0
	base_damage = 32.0
	base_spread = 30.0
	base_range = 160.0
	base_fire_rate = 0.55
	hit_points_level = 2.0
	move_speed_level = 1.0
	luck_level = 1.0
	magic_level = 1.0
	damage_level = 1.0
	spread_level = 4.0
	range_level = 3.0
	fire_rate_level = 1.0


func _get_starting_health(capacity: int) -> Dictionary:
	return {"red": capacity, "green": 0, "blue": 0, "black": 0}


func _get_start_weapon_scene() -> PackedScene:
	return START_SPEAR_EQUIP


func _get_start_ability_scene() -> PackedScene:
	return START_DODGE_EQUIP


func charged_shot_angles() -> Array[float]:
	return TRIPLE_ANGLES_DEG


func charged_reload(_shot: BaseShot) -> float:
	return 1.0


func fire(shot_dir: Vector2) -> void:
	if not shot_scene:
		return
	if shot_id == "Solaris" or equipment_copies("One_Bullet_Cult") > 0:
		super(shot_dir)
		return
	var heal_charge := take_weapon_heal_charge()
	var weapon_attack := begin_weapon_attack()
	for offset_deg in TRIPLE_ANGLES_DEG:
		_spawn_weapon_shot(shot_dir, false, deg_to_rad(offset_deg), heal_charge, weapon_attack)
	# Тройной залп использует нейтральный множитель оружия.
	_update_weapon_reload(1.0)


func _finalize_spawned_shot(shot: Node) -> void:
	shot.scale *= WEAPON_SCALE_MULT
	_on_shot_spawned_equips()
	_apply_saw_mask_shot_effects(shot)
