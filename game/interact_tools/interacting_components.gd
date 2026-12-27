extends Node2D

@onready var interact_label: Label = $InteractLabel
@onready var interact_range: Area2D = $InteractRange
var current_interactions := []
var can_interact := true

func _input(event: InputEvent) -> void:
	if DialogDB.is_minigame_open or DebugMenu.blocks_gameplay_input():
		return
	var player := get_parent()
	if player != DungeonManager.local_player or not player.is_alive() or player.get("victory_controls"):
		return
	if event.is_action_pressed('button_E') and not Coop.input_blocked(player):
		try_interact()


func try_interact() -> void:
	var player := get_parent()
	if can_interact and player.is_alive() and not player.victory_controls:
		var active := _nearest_interaction()
		if active != null:
			can_interact = false
			interact_label.hide()
			
			await active.interact.call(player)
			
			can_interact = true
			if not player.is_alive() or player.get("victory_controls"):
				can_interact = false

func _process(_delta: float) -> void:
	var player := get_parent()
	if player != DungeonManager.local_player or not player.is_alive() or player.get("victory_controls"):
		interact_label.hide()
		return
	var active := _nearest_interaction() if can_interact else null
	if active != null:
		interact_label.text = active.interact_name
		interact_label.show()
	else:
		interact_label.hide()


func reset_interaction_state() -> void:
	current_interactions.clear()
	can_interact = true
	interact_label.hide()
	interact_range.monitoring = false
	interact_range.set_deferred("monitoring", get_parent().is_alive())


func _prune_stale_interactions() -> void:
	var valid: Array = []
	for area in current_interactions:
		if is_instance_valid(area) and area.is_inside_tree() and not area.is_queued_for_deletion():
			valid.append(area)
	current_interactions = valid


func _nearest_interaction() -> Area2D:
	_prune_stale_interactions()
	var nearest: Area2D
	var distance := INF
	for area in current_interactions:
		if area.is_interactable:
			var candidate := global_position.distance_squared_to(area.global_position)
			if candidate < distance:
				nearest = area
				distance = candidate
	return nearest


func _on_interact_range_area_entered(area: Area2D) -> void:
	if area not in current_interactions:
		current_interactions.push_back(area)

func _on_interact_range_area_exited(area: Area2D) -> void:
	current_interactions.erase(area)
