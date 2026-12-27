extends RefCounted

## Preserve the solo hold time. A party travels on the first outward input.
var _holds := {}


func enter(body: Node2D) -> void:
	if body.is_in_group("player") and body.is_alive():
		_holds[body] = 0.0


func leave(body: Node2D) -> void:
	_holds.erase(body)


func reset() -> void:
	for actor in _holds:
		_holds[actor] = 0.0


func advance(door: Node2D, facing: Vector2, delta: float, hold_time: float) -> void:
	if _holds.is_empty():
		return
	if not door.active or DungeonManager.reroll_in_progress():
		reset()
		return
	for actor in _holds.keys():
		if not is_instance_valid(actor) or not actor.is_alive():
			_holds.erase(actor)
			continue
		if actor.movement_input().dot(facing) < 0.5:
			_holds[actor] = 0.0
			continue
		_holds[actor] += delta
		if DungeonManager.members.size() > 1 or _holds[actor] >= hold_time:
			_holds.clear()
			door.get_tree().current_scene.teleport_player(door, actor)
			return
