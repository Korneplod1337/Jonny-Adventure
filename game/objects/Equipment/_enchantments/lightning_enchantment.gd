class_name LightningEnchantment
extends EnchantmentResource

const CHAIN_SCENE := preload("res://game/objects/Equipment/_enchantments/lightning_chain.tscn")

func _init() -> void:
	enchant_name = "Lightning"


func _magic_t(player: Node = null) -> float:
	if player == null:
		return 0.0
	return clampf(StatManager.get_stat(player, "magic") / 4.0, 0.0, 1.0)


func get_proc_chance(player: Node = null) -> float:
	var base: float
	match level:
		1: base = 0.20
		2: base = 0.30
		3: base = 0.40
		_: base = 0.20
	# Ball Lightning на игроке: +10% к первому вызову за стак (не зависит от оружия).
	if is_instance_valid(player):
		base += float(player.ball_lightning_proc_bonus)
	return clampf(base + CORE.lightning_bonus(player), 0.0, 1.0)


func get_piece_scale() -> float:
	match level:
		1: return 4.0
		2: return 3.0
		3: return 2.0
		_: return 4.0


func get_bounce_range() -> float:
	match level:
		1: return 800.0
		2: return 400.0
		3: return 200.0
		_: return 800.0


func get_max_bounces() -> int:
	match level:
		1: return 2
		2: return 4
		3: return 7
		_: return 2


func get_damage(player: Node = null) -> float:
	var t := _magic_t(player)
	var multiplier := 1.0 + CORE.lightning_bonus(player)
	match level:
		2: return lerpf(50.0, 100.0, t) * multiplier
		3: return lerpf(25.0, 50.0, t) * multiplier
		_: return lerpf(100.0, 200.0, t) * multiplier


func get_bounce_chance(player: Node = null) -> float:
	var t := _magic_t(player)
	match level:
		1: return lerpf(0.15, 0.55, t)
		2: return lerpf(0.25, 0.70, t)
		3: return lerpf(0.35, 0.95, t)
		_: return lerpf(0.15, 0.55, t)


func get_bounce_delay(player: Node = null) -> float:
	var t := _magic_t(player)
	match level:
		1: return lerpf(0.6, 0.4, t)
		2: return lerpf(0.4, 0.2, t)
		3: return lerpf(0.2, 0.1, t)
		_: return lerpf(0.6, 0.4, t)


func apply_on_hit(
	target: Node,
	_projectile_direction: Vector2 = Vector2(0, 0),
	_hack: int = 0,
	_hack_direction: Vector2 = Vector2.ZERO,
	weapon_attack: WeaponAttack = null
) -> void:
	if target == null or not is_instance_valid(target):
		return
	if not target.has_method("hit"):
		return
	var shooter := weapon_attack.shooter if weapon_attack else null
	if randf() >= get_proc_chance(shooter):
		return

	var parent: Node = target.get_tree().current_scene
	if parent == null:
		parent = target.get_parent()
	if parent == null:
		return

	var chain := CHAIN_SCENE.instantiate()
	parent.add_child(chain)
	chain.start(
		target,
		get_damage(shooter),
		get_bounce_range(),
		get_bounce_chance(shooter),
		get_max_bounces(),
		get_bounce_delay(shooter),
		get_piece_scale(),
		weapon_attack
	)


func get_tooltip_text() -> String:
	match level:
		1: return " with a devastating thunderstrike"
		2: return " with crackling arcs of lightning"
		3: return " with a storm of leaping sparks"
		_: return " -- !WRONG! --"


func get_name_text() -> String:
	return "storm "
