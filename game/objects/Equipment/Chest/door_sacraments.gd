extends Base_equip


static func on_activation(actor: Node, shrine: Node) -> void:
	if actor.equipment_copies("Door_Sacraments") == 0:
		return
	var room: Node = actor.get_combat_room()
	if room and room.is_ancestor_of(shrine) and "_room_clear_emitted" in room and not room._room_clear_emitted:
		room.show_doors()
