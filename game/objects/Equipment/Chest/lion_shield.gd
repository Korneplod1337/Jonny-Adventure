extends Base_equip


func effect_on() -> void:
	var player := get_player()
	if player != null:
		player.add_revival(false, 2.0, 0, "Lion_Shield")


func effect_off() -> void:
	var player := get_player()
	if player != null:
		player.remove_revival_charge("Lion_Shield")


func promote_effect(player: Node) -> void:
	for charge in player._revival_charges:
		if charge.get("source", "") == "Lion_Shield":
			charge["source"] = "promotion:Lion_Shield"
			return
