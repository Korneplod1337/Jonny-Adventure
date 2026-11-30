extends BaseGun
class_name SniperGun


func _configure_weapon() -> void:
	super()
	base_crit_bonus = 70.0
	crit_spread_offset = 30.0
	extra_reload = 0.7
