class_name IceEnchantment
extends EnchantmentResource

@export var duration: float = 2.0
'''
Лёд - замедляет на мультиплеер (0.8) * магия на кол-во секунд (2)
'''

func _init() -> void:
	enchant_name = "Ice"

func get_multiplier() -> float:
	match level:
		1: return 0.9
		2: return 0.8
		3: return 0.7
		_: return 0.9

func get_duration() -> float:
	match level:
		1: return 2.5
		2: return 2.0
		3: return 1.5
		_: return 2.0

func apply_on_hit(
	target: Node,
	_projectile_direction: Vector2 = Vector2(0, 0),
	_hack: int = 0,
	_hack_direction: Vector2 = Vector2.ZERO,
	weapon_attack: WeaponAttack = null
) -> void:
	if target.has_method("apply_slow"):
		target.apply_slow(get_multiplier(), get_duration() * CORE.strength(weapon_attack), weapon_attack)

func get_tooltip_text() -> String:
	match level:
		1: return ' with a pleasant feeling of cold'
		2: return ' with an angry ice crust'
		3: return ' with a bone-chilling frost'
		_: return ' -- !WRONG! --'

func get_name_text() -> String:
	return 'icy '
