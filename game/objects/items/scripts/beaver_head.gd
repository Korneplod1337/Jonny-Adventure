extends Item

const REROLL := preload("res://game/objects/items/scripts/item_reroll.gd")

var _results: Array[Dictionary] = []


func can_collect() -> bool:
	if not super.can_collect() or not ItemManager.is_unlocked(item_id):
		return false
	if GameState.in_tutorial or player.movement_locked or player.is_dashing or player.victory_controls:
		return false
	var hud := get_tree().get_first_node_in_group("HUD")
	if hud == null:
		return false
	_results = ItemManager.prepare_inventory_reroll(hud, self)
	if _results.is_empty():
		interactable.interact_name = "Cannot reroll this inventory"
	return not _results.is_empty()


func apply_item_effect() -> void:
	# The pickup must be in the inventory before it participates in its own reroll.
	pass


func on_collected(hud: Node) -> void:
	var reroll := REROLL.new()
	get_tree().current_scene.add_child(reroll)
	reroll.begin(player, hud, _results)
