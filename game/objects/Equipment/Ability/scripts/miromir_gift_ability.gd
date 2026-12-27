## Miromir's Gift — спавнит 1 случайный сундук рядом с игроком (как Opulence). CD: этаж.
class_name MiromirGiftAbility
extends BaseAbility

# Chest scripts use EquipManager, which loads this ability at startup.
# Resolve the scene only on activation to avoid a partially loaded PackedScene.
const CHEST_PATHS := [
	"res://game/objects/chests/Chest_small.tscn",
	"res://game/objects/chests/Chest_big.tscn",
	"res://game/objects/chests/Chest_weapon.tscn",
	"res://game/objects/chests/Chest_treasure.tscn",
]
const CHEST_OFFSET := 80.0


func _init() -> void:
	ability_id = "MiromirGift"
	cooldown_type = CooldownType.FLOOR


func activate() -> bool:
	var dungeon = player.get_tree().current_scene
	var parent: Node = dungeon if dungeon != null else player.get_parent()
	if dungeon != null and ("rooms" in dungeon) and dungeon.rooms.has(dungeon.current_room_pos):
		var room = dungeon.rooms[dungeon.current_room_pos]
		if room.scene != null:
			parent = room.scene
	if parent == null:
		return false
	var origin: Vector2 = player.global_position
	var offsets := [CHEST_OFFSET, -CHEST_OFFSET] if is_fortified() else [CHEST_OFFSET]
	for offset in offsets:
		var scene := load(CHEST_PATHS.pick_random()) as PackedScene
		if not scene or not scene.can_instantiate():
			return false
		var chest := scene.instantiate() as Node2D
		var point := origin + Vector2(offset, 0)
		chest.position = parent.to_local(point) if parent is Node2D else point
		parent.call_deferred("add_child", chest)
	return true
