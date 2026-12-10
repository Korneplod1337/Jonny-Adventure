extends Jonny

# Detached checkpoint reconstruction never replays one-shot player effects.
func heal(_red: int = 0, _green: int = 0, _blue: int = 0, _black: int = 0) -> void:
	pass


func take_damage(_phy: int = 0, _mag: int = 0, _clr: int = 0, _attacker: Node = null) -> void:
	pass


func _emit_stats_changed() -> void:
	pass
