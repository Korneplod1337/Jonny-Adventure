class_name DamageInfo
extends RefCounted

var damage: float = 0.0
var is_clear: bool = false
var execute_threshold := 0.0

var source: Node = null
var target: Node = null
var weapon_attack: WeaponAttack
var hit_modifiers: Array[HitModifier] = []
var hit_position: Vector2 = Vector2.ZERO
var direction: Vector2 = Vector2.RIGHT

var enchantment: EnchantmentResource = null
## Доп. зачарование поверх основного (Wild_Boots и т.п.).
var extra_enchantment: EnchantmentResource = null
var additional_enchantments: Array[EnchantmentResource] = []

var aoe_radius: float = 0.0
var explosive: bool = false
var explosive_radius: float = 0.0
var lightning: bool = false
## Сколько врагов снаряд может пройти насквозь после удара (0 = остановка на первом).
var penetration: int = 0
## Прорубание: сколько cleave-инстансов создать за целью.
var hack: int = 0
## Направление полёта снаряда для прорубания / огненного hack.
var hack_direction: Vector2 = Vector2.RIGHT


func get_shooter() -> Node:
	if weapon_attack and is_instance_valid(weapon_attack.shooter):
		return weapon_attack.shooter
	if is_instance_valid(source) and source is Jonny:
		return source
	return null


func duplicate_info() -> DamageInfo:
	var copy := DamageInfo.new()
	copy.damage = damage
	copy.is_clear = is_clear
	copy.execute_threshold = execute_threshold
	copy.source = source
	copy.target = target
	copy.weapon_attack = weapon_attack
	copy.hit_modifiers = hit_modifiers
	copy.hit_position = hit_position
	copy.direction = direction
	copy.enchantment = enchantment
	copy.extra_enchantment = extra_enchantment
	copy.additional_enchantments.assign(additional_enchantments)
	copy.aoe_radius = aoe_radius
	copy.explosive = explosive
	copy.explosive_radius = explosive_radius
	copy.lightning = lightning
	copy.penetration = penetration
	copy.hack = hack
	copy.hack_direction = hack_direction
	return copy
