extends BaseShot_equip


func apply_equip(player) -> void:
	super.apply_equip(player)
	SolarisShot.ensure_for_player(player)
