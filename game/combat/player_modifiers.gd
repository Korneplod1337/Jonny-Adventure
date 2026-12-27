extends RefCounted

var _modifiers: Array[HitModifier] = []
var _modifier_ids: Dictionary = {}

## Assassination: первый удар → сколько уровней крита форсить (стаки предмета).
func try_assassination_first_hit(target: Node) -> int:
	var mod := get_modifier_by_id("assassination")
	if mod != null and mod.has_method("consume_first_hit_stacks"):
		return int(mod.consume_first_hit_stacks(target))
	return 0


func get_modifier_by_id(id: String) -> HitModifier:
	return _modifier_ids.get(id) as HitModifier


func get_penetration(base: int, shot_modifiers: Array[HitModifier]) -> int:
	var value := base
	for modifier in _modifiers:
		value = modifier.modify_penetration(value)
	for modifier in shot_modifiers:
		value = modifier.modify_penetration(value)
	return value


func add_modifier(modifier: HitModifier, id: String = "") -> void:
	if id != "":
		remove_modifier_by_id(id)
		_modifier_ids[id] = modifier
	_modifiers.append(modifier)

func remove_modifier(modifier: HitModifier) -> void:
	_modifiers.erase(modifier)
	for key in _modifier_ids.keys():
		if _modifier_ids[key] == modifier:
			_modifier_ids.erase(key)
			break

func remove_modifier_by_id(id: String) -> void:
	if not _modifier_ids.has(id):
		return
	var modifier: HitModifier = _modifier_ids[id]
	_modifiers.erase(modifier)
	_modifier_ids.erase(id)


func promote_modifier(id: String) -> void:
	if _modifier_ids.has(id):
		_modifier_ids["promotion:" + id] = _modifier_ids[id]
		_modifier_ids.erase(id)
