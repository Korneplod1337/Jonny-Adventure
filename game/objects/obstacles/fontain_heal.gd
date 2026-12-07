extends StaticBody2D

@onready var interactable: Area2D = $Interactable


func _ready() -> void:
	interactable.interact = _on_interact


func _on_interact() -> void:
	if not interactable.is_interactable:
		return

	var player := get_tree().get_first_node_in_group("player") as Jonny
	if not player:
		return

	var red_before: int = player.hp_list["red"]
	if red_before + int(player.hp_list["green"]) >= player.max_hp:
		return

	var heal_amount := maxi(1, roundi(player.max_hp * 0.25))
	player.heal(heal_amount)
	if player.hp_list["red"] > red_before:
		interactable.is_interactable = false
		interactable.set_deferred("monitorable", false)
