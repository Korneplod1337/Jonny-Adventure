extends Node

const JOAQUIN_EXCLUDED_DROPS := [
	"meat", "cross", "aegis", "bone", "gigantring", "sacrosanct", "cyborg", "ez",
	"Dragon_Shield", "armory_plate", "StealLife", "PoisonotingPotion",
]

var selected_character: String = ""
var selected_skin_id: String = "default"
var selected_skin: CharacterSkin = null
var difficulty: String = ""

var first_time_boss := true #?

## Host owns the run and quests. Local player owns input, camera and HUD.
## Single-player (including the tutorial) assigns both roles to the same actor.
var members: Array[CharacterBody2D] = []
var host_player: CharacterBody2D
var local_player: CharacterBody2D
var host_loot: Dictionary = {}
var party_run := false


func register_player(actor: CharacterBody2D) -> void:
	if actor in members:
		return
	for teammate in members:
		actor.add_collision_exception_with(teammate)
		teammate.add_collision_exception_with(actor)
	members.append(actor)
	if not is_instance_valid(host_player):
		host_player = actor
	if not is_instance_valid(local_player):
		local_player = actor
	if members.size() == 2:
		party_run = true
		if host_loot.is_empty():
			host_loot = capture_host_loot()


func unregister_player(actor: CharacterBody2D) -> void:
	members.erase(actor)
	if actor == host_player:
		host_player = null
	if actor == local_player:
		local_player = null
	if members.is_empty():
		party_run = false
		host_loot.clear()


func capture_host_loot() -> Dictionary:
	ItemManager.update_unlocks()
	return {"items": ItemManager.unlocked_items.duplicate(), "equipment": EquipManager.capture_unlock_weights()}


func nearest_alive(point: Vector2, candidates: Array = members) -> CharacterBody2D:
	var nearest: CharacterBody2D
	var best := INF
	for actor in candidates:
		if not is_instance_valid(actor) or not actor.is_alive() or actor.is_queued_for_deletion():
			continue
		var distance := point.distance_squared_to(actor.global_position)
		if distance < best:
			nearest = actor
			best = distance
	return nearest


func reroll_in_progress() -> bool:
	for actor in members:
		if actor.inventory.reroll_active:
			return true
	return false


func is_joaquin_run() -> bool:
	if not members.is_empty():
		for actor in members:
			if actor.player_name != "Joaquin":
				return false
		return true
	# При генерации первого этажа игрок ещё может быть вне дерева.
	return selected_character == "Joaquin"


func is_random_drop_allowed(id: String) -> bool:
	return id not in JOAQUIN_EXCLUDED_DROPS or not is_joaquin_run()


func can_receive(actor: Node, id: String) -> bool:
	return actor.player_name != "Joaquin" or id not in JOAQUIN_EXCLUDED_DROPS
