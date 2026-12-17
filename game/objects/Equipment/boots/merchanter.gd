class_name Merchanter
extends Base_equip

const DISCOUNT := 1


static func discount(player: Node) -> int:
	return DISCOUNT * player.equipment_copies("Merchanter") if is_instance_valid(player) else 0


func effect_on() -> void:
	GameState.notify_prices_changed.call_deferred()


func effect_off() -> void:
	GameState.notify_prices_changed.call_deferred()
