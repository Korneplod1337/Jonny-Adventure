class_name CleavingAoeHitModifier
extends HitModifier


func apply(info: DamageInfo) -> void:
	var player := info.get_shooter()
	var magic := 0.0
	var copies := 1
	if player:
		magic = StatManager.get_stat(player, "magic")
		copies = maxi(1, player.equipment_copies("Cleaving"))
	var radius := 60.0 * copies * (1.0 + magic / 2.0)
	info.aoe_radius = maxf(info.aoe_radius, radius)
