extends Base_equip

const PROJECTILE := preload("res://game/objects/Equipment/head/Cult_Bullet.tscn")


func effect_off() -> void:
	if not has_promoted_copy():
		get_player().cult.clear()


class Volley:
	var bullet: BaseShot

	func occupied() -> bool:
		return is_instance_valid(bullet) and not bullet.is_queued_for_deletion()

	func clear() -> void:
		if occupied():
			bullet.exploded = true
			bullet.hide()
			bullet.queue_free()
		bullet = null

	func convert(weapon: BaseShot, launch_speed: float) -> BaseShot:
		# Keep the weapon's resolved stats and enchantments, replace its flight
		# (including melee swings, homing and returning weapons) with one orb.
		var orb := PROJECTILE.instantiate()
		orb.setup_from_spec(ShotSpec.new(weapon))
		orb.player = weapon.player
		orb.weapon_attack = weapon.weapon_attack
		orb.position = weapon.position
		orb.direction = weapon.direction.normalized()
		orb.effects = weapon.effects
		orb.gun_crit = weapon is BaseGun or weapon is SpecialShot
		if orb.speed <= 0.0:
			orb.speed = launch_speed
		orb.pellet_count = 1
		orb.boomerang_power = 0
		orb.sine_amplitude = 0.0
		orb.satellite_enabled = false
		orb.spread_shot_enabled = false
		orb.ricochet = 1
		weapon.free()
		bullet = orb
		return bullet
