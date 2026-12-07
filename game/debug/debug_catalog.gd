extends RefCounted

const CATEGORIES := ["Предметы", "Экипировка", "Враги", "Боссы", "Объекты"]
const EXCLUDED := ["Item.tscn", "BaseEnemy.tscn", "projectiles/"]

var entries: Array[Dictionary] = []
var _paths: Dictionary = {}


func build() -> void:
	for pool in ItemManager.POOLS.values():
		for item in pool:
			if item.id == ItemManager.BEAVER_LEG_ID and not ItemManager.is_unlocked(item.id):
				continue
			_add_pickup(item.scene, item.id)
	for pool in EquipManager.POOLS.values():
		for item in pool:
			_add_pickup(item.scene, item.id)

	for folder in ["items/scenes", "Equipment/Ability/equip", "Equipment/Weapon/equip",
			"Equipment/Chest", "Equipment/boots", "Equipment/head"]:
		_scan("res://game/objects/" + folder, "")
	for folder in ["chests", "coins", "obstacles", "floor_skip", "upgrade"]:
		_scan("res://game/objects/" + folder, "Объекты")
	_scan("res://game/presets/shrines", "Объекты")
	_scan("res://game/enemy", "Враги")

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.label.naturalnocasecmp_to(b.label) < 0
	)


func _scan(folder: String, category: String) -> void:
	for name in ResourceLoader.list_directory(folder):
		if name in EXCLUDED:
			continue
		var path := folder.path_join(name)
		if name.ends_with("/"):
			_scan(path.trim_suffix("/"), category)
		elif name.ends_with(".tscn") and not _paths.has(path):
			var scene := load(path) as PackedScene
			if scene == null or not scene.can_instantiate():
				continue
			if category.is_empty():
				_add_pickup(scene)
			else:
				var id := name.get_basename()
				var boss_name := str(_scene_property(scene, &"BossName", ""))
				var is_boss := category == "Враги" and (
					not boss_name.is_empty() or id.to_lower().ends_with("_boss"))
				_add(scene, id, boss_name, "Боссы" if is_boss else category)


func _add_pickup(scene: PackedScene, id := "") -> void:
	if _paths.has(scene.resource_path):
		return
	var equip_id := str(_scene_property(scene, &"equip_id", ""))
	if not equip_id.is_empty() or scene.resource_path.contains("/Equipment/"):
		_add(scene, equip_id if not equip_id.is_empty() else id,
			str(_scene_property(scene, &"interact_name", "")), "Экипировка")
	else:
		var item_id := str(_scene_property(scene, &"item_id", id))
		_add(scene, item_id, str(_scene_property(scene, &"item_name", "")), "Предметы")


func _scene_property(scene: PackedScene, property: StringName, fallback: Variant) -> Variant:
	var state := scene.get_state()
	for index in state.get_node_property_count(0):
		if state.get_node_property_name(0, index) == property:
			return state.get_node_property_value(0, index)
	var base := state.get_node_instance(0)
	if base != null:
		return _scene_property(base, property, fallback)
	return fallback


func _add(scene: PackedScene, id: String, label: String, category: String) -> void:
	var file := scene.resource_path.get_file().get_basename()
	if id.is_empty():
		id = file
	if label.is_empty():
		label = file.replace("_", " ")
	var entry := {
		"scene": scene, "id": id, "label": label, "category": category,
		"search": ("%s %s %s %s" % [label, id, file, category]).to_lower(),
	}
	_paths[scene.resource_path] = entry
	entries.append(entry)


func equipment_scene(id: String) -> PackedScene:
	for entry in entries:
		if entry.category == "Экипировка" and entry.id == id:
			return entry.scene
	return null
