extends Node2D

var enemy_count: int
var active_doors: Array[Node] = []
@onready var tile_map_layer: TileMapLayer = $TileMapLayer

func _ready() -> void:
	call_deferred("init_room")

func init_room() -> void:
	randomize()
	_shuffle_tilemap_layer()
	if GameState.has_level_buf("Confusing space"):
		shuffle_doors()
	# Без await: наследники зовут super() без await, и после free/смены комнаты
	# это давало "Lambda capture at index 0 was freed".


func _shuffle_tilemap_layer() -> void:
	var used_cells: Array[Vector2i] = tile_map_layer.get_used_cells()
	if used_cells.is_empty():
		return

	var source_id := 0
	var weighted_tiles: Array = [
		# Базовый пол (ряд 0, самые частые)
		{ "coord": Vector2i(0, 0), "weight": 1.0 },
		{ "coord": Vector2i(1, 0), "weight": 1.0 },
		{ "coord": Vector2i(2, 0), "weight": 1.0 },
		{ "coord": Vector2i(3, 0), "weight": 1.0 },
		{ "coord": Vector2i(4, 0), "weight": 1.0 },
		{ "coord": Vector2i(5, 0), "weight": 1.0 },

		# Редкие вариации (ряд 1, probability = 0.01)
		{ "coord": Vector2i(0, 1), "weight": 0.01 },
		{ "coord": Vector2i(1, 1), "weight": 0.01 },
		{ "coord": Vector2i(2, 1), "weight": 0.01 },
		{ "coord": Vector2i(3, 1), "weight": 0.01 },
		{ "coord": Vector2i(4, 1), "weight": 0.01 },
		{ "coord": Vector2i(5, 1), "weight": 0.01 },

		# Очень редкие (ряд 2, probability = 0.002)
		{ "coord": Vector2i(0, 2), "weight": 0.002 },
		{ "coord": Vector2i(1, 2), "weight": 0.002 },
		{ "coord": Vector2i(2, 2), "weight": 0.002 },
		{ "coord": Vector2i(3, 2), "weight": 0.002 },
		{ "coord": Vector2i(4, 2), "weight": 0.002 },
		{ "coord": Vector2i(5, 2), "weight": 0.002 },
	]

	for cell in used_cells:
		var coord := _pick_weighted(weighted_tiles)
		tile_map_layer.set_cell(cell, source_id, coord)

func _pick_weighted(weighted_tiles: Array) -> Vector2i:
	var total_weight := 0.0
	for t in weighted_tiles:
		total_weight += t.weight

	if total_weight <= 0.0:
		return weighted_tiles.back().coord

	var r := randf() * total_weight
	var sum := 0.0
	for t in weighted_tiles:
		sum += t.weight
		if r <= sum:
			return t.coord

	return weighted_tiles.back().coord

func shuffle_doors() -> void:
	var doors: Array[Node2D] = []
	var positions: Array[Vector2] = []

	for child in get_children():
		if child.is_in_group("Door") and child is Node2D:
			doors.append(child)

	for door in doors:
		positions.append(door.position)

	positions.shuffle()

	for i in range(doors.size()):
		doors[i].position = positions[i]
