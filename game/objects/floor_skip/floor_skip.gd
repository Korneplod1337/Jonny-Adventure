extends Area2D

## Сколько этажей вперёд при касании.
@export var value: int = 1

var _picked := false


func _ready() -> void:
	var anim := get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if anim:
		anim.play()
	PickupIdleFloat.begin(self)


func _on_body_entered(body: Node) -> void:
	if _picked or not body.is_in_group("player") or not body.is_alive():
		return
	_picked = true

	var dungeon := get_tree().current_scene
	if dungeon == null or not dungeon.has_method("regenerate_floor"):
		queue_free()
		return
	if dungeon.floor_change_in_progress:
		_picked = false
		return
	if dungeon.extra_floor.route != 0:
		_picked = false
		return

	var steps := maxi(1, value)
	var max_floor: int = dungeon.floors_config.size() - 1
	var new_floor := mini(max_floor, int(dungeon.current_floor) + steps)
	while new_floor > dungeon.current_floor and not dungeon.is_floor_available(new_floor):
		new_floor -= 1
	if new_floor == dungeon.current_floor:
		queue_free()
		return

	var skipped := new_floor - int(dungeon.current_floor)
	for _i in skipped:
		for actor in DungeonManager.members:
			if actor.is_alive():
				preload("res://game/objects/Equipment/head/lucky_head.gd").on_main_floor_entered(actor)

	dungeon.call_deferred("regenerate_floor", new_floor, true)
	queue_free()
