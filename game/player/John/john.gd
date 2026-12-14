extends Jonny
class_name John #ПОФИКСИТЬ - дочерние снаряды нак например дробь дробовика тоже должны быть увеличены и иметь бонус в 10 урона.

#const START_ALT_SHOT_EQUIP := preload("res://game/objects/Equipment/Weapon/equip/Spear_equip.tscn")
const RANGED_WEAPON_SCALE := 2.0
const MELEE_WEAPON_SCALE := 1.5
const MELEE_FLAT_DAMAGE_BONUS := 10


func _init() -> void:
	player_name = "John"
	base_max_hp = 6
	base_move_speed = 190.0
	base_luck = 0.2
	base_magic = 0.2
	base_damage = 50.0
	base_spread = 16.0
	base_range = 180.0
	base_fire_rate = 1.0
	hit_points_level = 3.0
	move_speed_level = 1.0
	luck_level = 1.0
	magic_level = 1.0
	damage_level = 1.0
	spread_level = 2.0
	range_level = 2.0
	fire_rate_level = 2.0
	start_coins = 1


func _ready() -> void:
	scale = Vector2(2, 2)
	super()


func _get_starting_health(_capacity: int) -> Dictionary:
	return {"red": 8, "green": 0, "blue": 2, "black": 0}


#func _equip_start_weapon() -> void:
	#var equip: BaseShot_equip = START_ALT_SHOT_EQUIP.instantiate()
	#equip.apply_equip(self)


func _get_shot_damage(shot: BaseShot) -> int:
	var damage_before_bonus := super(shot)
	if shot is SwordShot:
		return damage_before_bonus + roundi(MELEE_FLAT_DAMAGE_BONUS * get_outgoing_damage_multiplier())
	return damage_before_bonus


func _finalize_spawned_shot(shot: Node) -> void:
	# После _ready оружия: ближнее само ставит scale — множим поверх.
	if shot is SwordShot:
		shot.scale *= MELEE_WEAPON_SCALE
	else:
		shot.scale *= RANGED_WEAPON_SCALE
	_on_shot_spawned_equips()
	_apply_saw_mask_shot_effects(shot)
