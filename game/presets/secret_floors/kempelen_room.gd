extends "res://game/presets/RoomScript.gd"


func apply_location(preset: PackedScene) -> void:
	# Read the location's actual art without spawning its merchant or stock.
	var state := preset.get_state()
	for i in state.get_node_count():
		match state.get_node_name(i):
			&"TileMapLayer":
				for j in state.get_node_property_count(i):
					var key := state.get_node_property_name(i, j)
					if key in [&"tile_set", &"tile_map_data", &"position"]:
						$TileMapLayer.set(key, state.get_node_property_value(i, j))
			&"BG_bounds":
				for j in state.get_node_property_count(i):
					if state.get_node_property_name(i, j) == &"texture":
						$BG_bounds.texture = state.get_node_property_value(i, j)


func init_room() -> void:
	_shuffle_tilemap_layer()
	if has_node("SecretExit"):
		$SecretExit.show_hatch()
