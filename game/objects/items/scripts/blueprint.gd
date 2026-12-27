extends Item


func apply_item_effect() -> void:
	player.inventory.apply_last_item_effect(player)
