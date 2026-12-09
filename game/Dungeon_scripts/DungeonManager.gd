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


func is_joaquin_run() -> bool:
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		return player.get("player_name") == "Joaquin"
	# При генерации первого этажа игрок ещё может быть вне дерева.
	return selected_character == "Joaquin"


func is_random_drop_allowed(id: String) -> bool:
	return id not in JOAQUIN_EXCLUDED_DROPS or not is_joaquin_run()
