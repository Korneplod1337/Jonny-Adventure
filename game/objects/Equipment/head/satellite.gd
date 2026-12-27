extends Base_equip

const BUFF_ITEM_ID := "satellitebuff"
const BUFF_WEIGHT_BONUS := 5.0


func effect_on() -> void:
	get_player().SatelliteOrbit = true
	ItemManager.add_runtime_weight(BUFF_ITEM_ID, BUFF_WEIGHT_BONUS)
	var player := get_player()
	if player:
		SatelliteOrbitController.for_player(player)


func effect_off() -> void:
	get_player().SatelliteOrbit = has_promoted_copy()
	ItemManager.add_runtime_weight(BUFF_ITEM_ID, -BUFF_WEIGHT_BONUS)
	var player := get_player()
	if player and not get_player().SatelliteOrbit:
		var ctrl := player.get_node_or_null("SatelliteOrbit") as SatelliteOrbitController
		if ctrl:
			ctrl.clear_all()
	# Solaris switches back to its centered aura on its own tick.
