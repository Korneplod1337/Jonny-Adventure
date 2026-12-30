class_name EnchantmentResource
extends Resource

const CORE := preload("res://game/objects/Equipment/Chest/glacial_core.gd")

var enchant_name: String = "Enchantment"
@export_range(1, 3, 1) var level: int = 1

func apply_on_hit(
	_target: Node,
	_projectile_direction: Vector2 = Vector2(0, 0),
	_hack: int = 0,
	_hack_direction: Vector2 = Vector2.ZERO,
	_weapon_attack: WeaponAttack = null
) -> void:
	pass

func get_title() -> String:
	return "%s %d" % [enchant_name, level]

func get_tooltip_text() -> String:
	return get_title()

func get_name_text() -> String:
	return ''


func get_visual_animation() -> String:
	return enchant_name.to_lower()
