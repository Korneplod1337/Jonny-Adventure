extends "res://game/presets/shrines/shrine.gd"

signal prayed


func _ready() -> void:
	shrine_type = ShrineType.move_speed
	super._ready()
	finalize_spawn(false)
	interactable.interact_name = "Pray for movement speed — 1 coin"


# The only practice shrine is required to progress.
func hit(_amount: float, _clear := false) -> void:
	pass


func _on_interact(actor: Node) -> void:
	if _activated:
		return
	super._on_interact(actor)
	if _activated:
		interactable.set_deferred("collision_layer", 0)
		prayed.emit()
