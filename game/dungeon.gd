extends Node

const DungeonGenerator = 	preload("uid://btqj5883lt4m8")
const Room = 				preload("uid://dyph656r88f3r")
const RoomNavigationBaker = preload("res://game/presets/room_navigation_baker.gd")
const ExtraFloor = preload("res://game/Dungeon_scripts/secret_floor_state.gd")
const SecretRoom = preload("res://game/presets/secret_floor_room.gd")
const EGYPT_TILES := preload("res://image/rooms/2-st floor/tile background_1.png")
const NEW_YEAR_EGYPT_TILES := preload("res://image/rooms/2-st floor new year/tile background_1.png")
const NEW_YEAR_EGYPT_START := preload("res://image/rooms/2-st floor new year/backgroundStartEgypt.png")
const SECRET_ROOMS := [
	[preload("res://game/presets/secret_floors/keres_start.tscn"),
	 preload("res://game/presets/secret_floors/keres_boss.tscn"),
	 preload("res://game/presets/secret_floors/keres_shop.tscn")],
	[preload("res://game/presets/secret_floors/maria_start.tscn"),
	 preload("res://game/presets/secret_floors/maria_boss.tscn"),
	 preload("res://game/presets/secret_floors/maria_shop.tscn")],
	[preload("res://game/presets/secret_floors/kempelen_start.tscn"),
	 preload("res://game/presets/secret_floors/kempelen_machine_room.tscn")],
]
const SECRET_HATCHES := [
	preload("res://game/presets/secret_floors/keres_hatch.tscn"),
	preload("res://game/presets/secret_floors/maria_hatch.tscn"),
	preload("res://game/presets/secret_floors/kempelen_hatch.tscn"),
]
const SECRET_HATCH_NAMES := ["HatchKeres", "HatchMaria", "HatchKempelen"]
const SECRET_HATCH_OFFSETS := [Vector2.LEFT, Vector2.RIGHT, Vector2.UP]
signal floor_generated

var generator := DungeonGenerator.new()
var floor_change_in_progress := false
var extra_floor := ExtraFloor.new()
var _secret_checkpoint_queued := false

var hud_instance: Node = null

@export var player_scene: Dictionary = preload("res://game/player/character_scenes.gd").BY_ID.duplicate()
var player: Jonny
var world_seed: int
var run_id: String
var floor_options: Dictionary
var distance_at_hatches := 0.0
var _floor_start_distance := 0.0
var floors_config: Array[Dictionary]


var current_floor: int = 1
var bobr_floor_losses: int = 0
enum RoomType {	START, STANDARD, SHOP, ARMORY, BLOOD_TRIBUTE, 
				TREASURE, BANK, GAMBLING, BOSS, SECRET, STATUP, BANK_SECRET}

const BANK_SECRET_POS := Vector2(50, 50)
				## shop - shop armory, buff = bank treasure, dop = blood gambling secret statup
## локация 1 — 4 этажа (0–3), далее по 2 этажа на локацию
func _roll_floor_configs() -> Array[Dictionary]:
	return [
# локация 1
{"total_rooms": 2, 	"shop_rooms": 0, 		"buff_rooms": 0, 			"dop_rooms": 0}, 
{"total_rooms": 4, 	"shop_rooms": 0, 		"buff_rooms": 0, 			"dop_rooms": 0}, 
{"total_rooms": 5, 	"shop_rooms": randi()%2, "buff_rooms": 1, 			"dop_rooms": 0}, 
{"total_rooms": 6, 	"shop_rooms": randi()%2, "buff_rooms": 1, 			"dop_rooms": 0}, 

#{"total_rooms": 4, 	"shop_rooms": 0, 		"buff_rooms": 0, 			"dop_rooms": 0}, 
#{"total_rooms": 5, 	"shop_rooms": randi()%2, "buff_rooms": randi()%2, 	"dop_rooms": 0}, 
#{"total_rooms": 6, 	"shop_rooms": randi()%2, "buff_rooms": randi()%2, 	"dop_rooms": randi()%2}, 

# локация 2
{"total_rooms": 8, 	"shop_rooms": randi()%2, "buff_rooms": 1, 	"dop_rooms": 0}, 
{"total_rooms": 9, 	"shop_rooms": randi()%2, "buff_rooms": 2, 	"dop_rooms": 0}, 
#{"total_rooms": 8, 	"shop_rooms": randi()%3, "buff_rooms": randi()%2, 	"dop_rooms": 0}, 
#{"total_rooms": 12, "shop_rooms": randi()%3, "buff_rooms": randi()%2, 	"dop_rooms": randi()%2}, 

# локация 3
{"total_rooms": 7, 	"shop_rooms": 1, "buff_rooms": randi()%2, 	"dop_rooms": randi()%2}, 
{"total_rooms": 10, 	"shop_rooms": 2, "buff_rooms": 0, 	"dop_rooms": randi()%3}, 
{"total_rooms": 2, 	"shop_rooms": 0, "buff_rooms": 0, 	"dop_rooms": 0}, 
#{"total_rooms": 10, 	"shop_rooms": randi()%3, "buff_rooms": randi()%2, 	"dop_rooms": randi()%2}, 
#{"total_rooms": 14, 	"shop_rooms": randi()%3, "buff_rooms": randi()%3, 	"dop_rooms": randi()%2}, 

# локация 4
{"total_rooms": 12, 	"shop_rooms": randi()%3, "buff_rooms": randi()%2, 	"dop_rooms": randi()%2}, 
{"total_rooms": 16, 	"shop_rooms": randi()%3, "buff_rooms": randi()%3, 	"dop_rooms": randi()%2}, 

# локация 5
{"total_rooms": 12, 	"shop_rooms": randi()%3, "buff_rooms": randi()%3, 	"dop_rooms": randi()%3}, 
{"total_rooms": 16, 	"shop_rooms": randi()%3, "buff_rooms": randi()%3, 	"dop_rooms": randi()%3}, 

# локация 6
{"total_rooms": 12, 	"shop_rooms": randi()%3, "buff_rooms": randi()%3, 	"dop_rooms": randi()%3}, 
{"total_rooms": 16, 	"shop_rooms": randi()%3, "buff_rooms": randi()%3, 	"dop_rooms": randi()%4}, 

# локация 7
{"total_rooms": 2, 	"shop_rooms": 0, 		"buff_rooms": 0, 	"dop_rooms": 0}, 
]

@onready var room_presets_by_floor: Array = [
	standard_room_presets_floor1,
	standard_room_presets_floor1,
	standard_room_presets_floor1,
	standard_room_presets_floor1,
	standard_room_presets_floor2,
	standard_room_presets_floor2,
	standard_room_presets_floor3,
	standard_room_presets_floor3,
	standard_room_presets_floor4,
	standard_room_presets_floor4,
	standard_room_presets_floor5,
	standard_room_presets_floor5,
	standard_room_presets_floor6,
	standard_room_presets_floor6,
	standard_room_presets_floor7,
	standard_room_presets_floor7,
]

@export var standard_room_presets_floor1: Array[PackedScene]
@export var standard_room_presets_floor2: Array[PackedScene]
@export var standard_room_presets_floor3: Array[PackedScene]
@export var standard_room_presets_floor4: Array[PackedScene]
@export var standard_room_presets_floor5: Array[PackedScene]
@export var standard_room_presets_floor6: Array[PackedScene]
@export var standard_room_presets_floor7: Array[PackedScene]

@export var start_room_preset: 		Array[PackedScene]
@export var shop_room_preset: 		Array[PackedScene]
@export var boss_room_preset: 		Array[PackedScene]
@export var armory_room_preset: 		Array[PackedScene]
@export var blood_room_preset: 		Array[PackedScene]
@export var treasure_room_preset: 	Array[PackedScene]
@export var bank_room_preset: 		Array[PackedScene]
@export var gambling_room_preset: 	Array[PackedScene]
@export var secret_room_preset: 		Array[PackedScene]
@export var statup_room_preset: 		Array[PackedScene]
@export var bank_secret_room_preset: Array[PackedScene]


# Размер комнаты в мире и отступ между комнатами
@export var room_world_size: Vector2 = Vector2(1280*2, 720*2)
@export var room_gap: Vector2 = Vector2(200, 200)
var last_door_dir: Vector2 = Vector2.ZERO

const FLOOR_ENTER_DROP := 100.0
const FLOOR_LOAD_PARK := Vector2(-100000, -100000)
const DOOR_NAMES := {
	Vector2.RIGHT: "Door_Right", Vector2.LEFT: "Door_Left",
	Vector2.UP: "Door_Up", Vector2.DOWN: "Door_Down",
}


var rooms := {} # Все сгенерированные комнаты: ключ — Vector2 позиции, значение — Room
var directions := [Vector2(1,0), Vector2(-1,0), Vector2(0,1), Vector2(0,-1)]
var current_room_pos: Vector2 = Vector2.ZERO


func _ready():
	if secret_floors_enabled():
		GameState.coins_spent.connect(extra_floor.record_spending)
	var checkpoint := RunSave.take_pending()
	world_seed = int(checkpoint.get("seed", randi()))
	run_id = str(checkpoint.get("run_id", "%s-%s" % [Time.get_unix_time_from_system(), world_seed]))
	seed(world_seed)
	floors_config = _roll_floor_configs()
	GameState.obnulenie()
	if not checkpoint.is_empty() and not is_floor_available(checkpoint.floor):
		RunSave.clear_checkpoint()
		get_tree().call_deferred("change_scene_to_file", "res://menu_scripts/main_menu.tscn")
		return
	var restoring := not checkpoint.is_empty()
	if restoring:
		current_floor = checkpoint.floor
		bobr_floor_losses = int(checkpoint.get("bobr_floor_losses", 0))
		distance_at_hatches = float(checkpoint.get("distance_at_hatches", 0.0))
		StatsManager.credit_checkpoint_distance(run_id, distance_at_hatches / 100.0)
		RunSave.restore_world(checkpoint)
		extra_floor.restore(checkpoint.get("extra_floor", {}))
		if not secret_floors_enabled() and extra_floor.route != ExtraFloor.Route.NONE and not extra_floor.debug_visit:
			current_floor += 1
			extra_floor.advance()
			checkpoint.erase("floor_options")
	var character: String = DungeonManager.selected_character
	if not player_scene.has(character):
		character = "Jonny"
	player = player_scene[character].instantiate()
	player.restoring_checkpoint = restoring
	# Room generation needs the party's unique drops and card synergies.
	DungeonManager.register_player(player)
	var guest: Jonny
	if Coop.playing and Coop.hosting:
		guest = player_scene[Coop.roster[1][0]].instantiate()
		guest.guest_skin = Coop.guest_skin
		guest.restoring_checkpoint = restoring
		DungeonManager.register_player(guest)
		if restoring:
			guest.inventory.restore_run_state(checkpoint.guest.item_state)
	if restoring:
		player.inventory.restore_run_state(checkpoint.get("item_state", {}))
	_prepare_floor(checkpoint.get("floor_options", {}))
	SoundManager.play_location_music(_location_preset_index())
	_generate_floor_rooms()
	var start_instance := spawn_rooms()
	if extra_floor.route != ExtraFloor.Route.NONE:
		var saved_room: Room = rooms.get(Vector2(extra_floor.checkpoint_room, 0))
		if saved_room != null:
			start_instance = saved_room.scene
	spawn_player_in_start(start_instance)
	if guest:
		player.position.x -= 44
		guest.position.x += 44
	print_map()
	var hud_scene := preload("uid://n5dvgu5we2gn")
	hud_instance = hud_scene.instantiate()
	add_child(player)
	if guest:
		add_child(guest)
		guest.update_level_buffs()
	_ensure_player_draw_order()
	player.update_level_buffs()
	add_child(hud_instance)
	if restoring:
		RunSave.restore_player(player, hud_instance, checkpoint)
		if guest:
			RunSave.restore_player(guest, null, checkpoint.guest)
			guest._guest_coins = checkpoint.guest.wallet
			for actor in [player, guest]:
				if (checkpoint.host_life if actor == player else checkpoint.guest.life) != Jonny.LifeState.ALIVE:
					actor._become_downed()
					actor.start_spectating()
		SecretRoom.refresh_trade_effects(self)
		if extra_floor.route != ExtraFloor.Route.NONE:
			_restore_secret_rewards.call_deferred(checkpoint.get("secret_rewards", []))
		_floor_start_distance = player.total_distance_travelled
	if guest:
		Coop.world = preload("res://coop/host_world.gd").new()
		hud_instance.add_child(Coop.world)
		if not restoring:
			_save_floor_checkpoint.call_deferred()
	refresh_minimap()
	floor_generated.emit()


func _prepare_floor(saved: Dictionary = {}) -> void:
	var floor_seed := ("%d:%d" % [world_seed, current_floor]).hash()
	seed(floor_seed)
	GameState._clear_level_bufs()
	GameState._clear_boss_bufs()
	if extra_floor.route != ExtraFloor.Route.NONE:
		floor_options = {"layout_seed": ("%s:%s" % [floor_seed, extra_floor.route]).hash(),
			"level": "", "boss": ""}
		return
	var choices := saved if not saved.is_empty() else DebugMenu.consume_floor_options()
	var level_choice: String = choices.get("level", "")
	var boss_choice: String = choices.get("boss", "")
	_prepare_modifier(GameState.level_bufs, level_choice, GameState.random_level_bufs)
	if level_choice.is_empty():
		MariasGuard.suppress_rolled_red(player, GameState.level_bufs)
	_prepare_modifier(GameState.boss_bufs, boss_choice, GameState.random_boss_bufs)
	floor_options = {
		"layout_seed": choices.get("layout_seed", floor_seed),
		"level": GameState.get_level_bufs()[0],
		"boss": GameState.get_boss_bufs()[0],
	}


func _generate_floor_rooms() -> void:
	seed(floor_options.layout_seed)
	ItemManager.rng.seed = floor_options.layout_seed
	EquipManager.rng.seed = floor_options.layout_seed
	if extra_floor.route != ExtraFloor.Route.NONE:
		rooms = {}
		var machine := extra_floor.route == ExtraFloor.Route.KEMPELEN
		var direction := Vector2.UP if machine else Vector2.RIGHT
		var types := [RoomType.START, RoomType.STANDARD] if machine else [RoomType.START, RoomType.BOSS, RoomType.SHOP]
		for i in types.size():
			var room := Room.new()
			room.pos = direction * i
			room.type = types[i]
			if i > 0:
				room.exits[-direction] = room.pos - direction
			if i < types.size() - 1:
				room.exits[direction] = room.pos + direction
			rooms[room.pos] = room
		return
	var config := floors_config[current_floor]
	rooms = generator.generate(
		config['total_rooms'], _shop_rooms_for_floor(config['shop_rooms']),
		config['buff_rooms'], config['dop_rooms']
	)


func _prepare_modifier(modifiers: Array, choice: String, roll: Callable) -> void:
	if not GameState.RELEASE_MODE:
		return
	if choice.is_empty():
		roll.call(current_floor)
		return
	for modifier in modifiers:
		if modifier[0] == choice:
			modifier[1] = true
			return


func _location_preset_index() -> int:
	return CharacterMedalsManager.location_index_for_floor(current_floor)


func instance_room(room: Room) -> Node:
	var scene := _instantiate_room_preset(room)
	if scene != null and NewYearMode.enabled and extra_floor.route in [ExtraFloor.Route.NONE, ExtraFloor.Route.KEMPELEN] \
			and _location_preset_index() == 1:
		_apply_new_year_egypt_textures(scene)
	return scene


func _apply_new_year_egypt_textures(room: Node) -> void:
	var start_background := room.get_node_or_null("BG_floor") as Sprite2D
	if start_background != null:
		start_background.texture = NEW_YEAR_EGYPT_START

	for child in room.get_children():
		var layer := child as TileMapLayer
		if layer == null or layer.tile_set == null or not layer.tile_set.has_source(0):
			continue
		var atlas := layer.tile_set.get_source(0) as TileSetAtlasSource
		if atlas == null or atlas.texture != EGYPT_TILES:
			continue
		var seasonal_tiles := layer.tile_set.duplicate(true) as TileSet
		var seasonal_atlas := seasonal_tiles.get_source(0) as TileSetAtlasSource
		seasonal_atlas.texture = NEW_YEAR_EGYPT_TILES
		layer.tile_set = seasonal_tiles


func _instantiate_room_preset(room: Room) -> Node:
	if extra_floor.route != ExtraFloor.Route.NONE:
		var index := int(-room.pos.y if extra_floor.route == ExtraFloor.Route.KEMPELEN else room.pos.x)
		var secret_room := (SECRET_ROOMS[extra_floor.route - 1][index] as PackedScene).instantiate()
		if extra_floor.route == ExtraFloor.Route.KEMPELEN:
			# The beta ending has no shop of its own and uses the forest walls.
			var location := mini(_location_preset_index(), shop_room_preset.size() - 1)
			secret_room.apply_location(shop_room_preset[location])
		else:
			secret_room.dungeon = self
		return secret_room
	var loc := _location_preset_index()
	match room.type:
		RoomType.START:
			return start_room_preset		[current_floor].instantiate()
		RoomType.BOSS:
			return boss_room_preset		[current_floor].instantiate()
		RoomType.STANDARD:
			var standard_presets = room_presets_by_floor[current_floor]
			return standard_presets[randi() % standard_presets.size()].instantiate()
		RoomType.SHOP:
			return shop_room_preset		[loc].instantiate()
		RoomType.GAMBLING:
			return gambling_room_preset	[loc].instantiate()
		RoomType.ARMORY:
			return armory_room_preset	[loc].instantiate()
		RoomType.TREASURE:
			return treasure_room_preset	[loc].instantiate()
		RoomType.BLOOD_TRIBUTE:
			return blood_room_preset		[loc].instantiate()
		RoomType.BANK:
			return bank_room_preset		[loc].instantiate()
		RoomType.SECRET:
			return secret_room_preset	[loc].instantiate()
		RoomType.STATUP:
			return statup_room_preset	[loc].instantiate()
		RoomType.BANK_SECRET:
			if bank_secret_room_preset.is_empty():
				return null
			var idx := mini(loc, bank_secret_room_preset.size() - 1)
			return bank_secret_room_preset[idx].instantiate()
		
	return null


func spawn_rooms() -> Node:
	var start_instance: Node = null
	var spawned_rooms: Array[Node2D] = []

	for room in rooms.values():
		var scene := instance_room(room)
		# «шаг» сетки в мировых координатах: размер комнаты + отступ
		scene.position = room.pos * room_world_size + room.pos * room_gap
		add_child(scene)
		if scene is Node2D:
			spawned_rooms.append(scene)

		room.scene = scene

		configure_doors_for_room(room, scene)

		if room.type == RoomType.START:
			start_instance = scene

	_spawn_bank_secret_vault(spawned_rooms)

	call_deferred("_bake_room_navigation", spawned_rooms)
	_ensure_player_draw_order()
	return start_instance


func _find_first_bank_room() -> Room:
	var banks: Array = rooms.values().filter(func(r): return r.type == RoomType.BANK)
	if banks.is_empty():
		return null
	banks.sort_custom(func(a, b):
		if a.pos.x != b.pos.x:
			return a.pos.x < b.pos.x
		return a.pos.y < b.pos.y
	)
	return banks[0]


func _spawn_bank_secret_vault(spawned_rooms: Array[Node2D]) -> void:
	var bank_room: Room = _find_first_bank_room()
	if bank_room == null or bank_room.scene == null:
		return
	if bank_secret_room_preset.is_empty():
		push_warning("Dungeon: bank_secret_room_preset is empty")
		return
	if rooms.has(BANK_SECRET_POS):
		return

	var vault := Room.new()
	vault.pos = BANK_SECRET_POS
	vault.type = RoomType.BANK_SECRET
	## Логическая связь для teleport (обычные Door_* банка не трогаем)
	vault.exits[Vector2(1, 0)] = bank_room.pos
	rooms[BANK_SECRET_POS] = vault

	var vault_scene := instance_room(vault)
	if vault_scene == null:
		rooms.erase(BANK_SECRET_POS)
		return
	vault_scene.position = vault.pos * room_world_size + vault.pos * room_gap
	add_child(vault_scene)
	vault.scene = vault_scene
	if vault_scene is Node2D:
		spawned_rooms.append(vault_scene)

	## Выход из vault — Door_Right → банк
	var exit_door: Node = vault_scene.get_node_or_null("Door_Right")
	if exit_door and exit_door.has_method("configure"):
		exit_door.visible = true
		exit_door.set_process(true)
		exit_door.set_physics_process(true)
		exit_door.configure(Vector2(1, 0), bank_room.pos, bank_room.type, Vector2(-64, 0))
		exit_door.set_meta("spawn_at_secret_door", true)
		if "active" in exit_door:
			exit_door.active = true
	## Остальные двери vault скрыть
	for door_name in ["Door_Left", "Door_Up", "Door_Down"]:
		var d: Node = vault_scene.get_node_or_null(door_name)
		if d == null:
			continue
		d.visible = false
		d.set_process(false)
		d.set_physics_process(false)
		if d.is_in_group("Door"):
			d.remove_from_group("Door")
		if "active" in d:
			d.active = false
		var shape: CollisionShape2D = d.get_node_or_null("Area2D/CollisionShape2D")
		if shape:
			shape.disabled = true

	## Секретная дверь уже в сцене банка — только wiring для первого банка
	_wire_first_bank_secret_door(bank_room)
	_disable_other_bank_secret_doors(bank_room)


func _wire_first_bank_secret_door(bank_room: Room) -> void:
	var secret_door: Node = bank_room.scene.get_node_or_null("SecretBankDoor")
	if secret_door == null:
		push_warning("Dungeon: bank missing SecretBankDoor in scene")
		return
	if secret_door.has_method("configure"):
		var direction: Vector2 = secret_door.dir if "dir" in secret_door else Vector2(-1, 0)
		var offset: Vector2 = secret_door.entrance_offset if "entrance_offset" in secret_door else Vector2(64, 0)
		secret_door.configure(direction, BANK_SECRET_POS, RoomType.BANK_SECRET, offset)


func _disable_other_bank_secret_doors(first_bank: Room) -> void:
	for room in rooms.values():
		if room.type != RoomType.BANK or room == first_bank:
			continue
		if room.scene == null:
			continue
		var secret_door: Node = room.scene.get_node_or_null("SecretBankDoor")
		if secret_door and secret_door.has_method("disable_as_unused"):
			secret_door.disable_as_unused()


func _bake_room_navigation(room_scenes: Array[Node2D]) -> void:
	await get_tree().physics_frame
	for room_scene in room_scenes:
		if is_instance_valid(room_scene):
			RoomNavigationBaker.setup_for_room(room_scene)


func _ensure_player_draw_order() -> void:
	for actor in DungeonManager.members:
		if actor.get_parent() == self:
			actor.z_index = 10
			move_child(actor, get_child_count() - 1)


func spawn_player_in_start(start_instance: Node) -> void:
	_sync_current_room_to_start()
	if extra_floor.route != ExtraFloor.Route.NONE:
		current_room_pos = Vector2(extra_floor.checkpoint_room, 0)
	for actor in DungeonManager.members:
		actor.global_position = start_instance.global_position
		actor.velocity = Vector2.ZERO
		actor.set_room(start_instance)
	refresh_minimap()

func configure_doors_for_room(room: Room, scene: Node2D) -> void:
	for dir in DOOR_NAMES:
		var door_node := scene.get_node_or_null(DOOR_NAMES[dir])
		if door_node == null:
			continue
			
		var shape: CollisionShape2D = null
		if door_node.has_node("Area2D/CollisionShape2D"):
			shape = door_node.get_node("Area2D/CollisionShape2D")
			
		# если в логике генератора нет выхода в этом направлении
		if not room.exits.has(dir):
			# полностью прячем/отключаем дверь
			door_node.visible = false
			door_node.set_process(false)
			door_node.set_physics_process(false)
			if shape:
				shape.disabled = true
			continue
			
		door_node.visible = true
		door_node.set_process(true)
		door_node.set_physics_process(true)
		if shape:
			shape.disabled = false

		var target_pos: Vector2 = room.exits[dir]
		var target_room: Room = rooms[target_pos]
		door_node.configure(dir, target_pos, target_room.type, -dir * 64.0)


func teleport_player(door: Node, body: Node2D) -> void:
	if floor_change_in_progress or not door.active or not body.is_alive() or DungeonManager.reroll_in_progress():
		return
	var current: Room = rooms.get(current_room_pos)
	if current == null or not current.scene.is_ancestor_of(door):
		return
	last_door_dir = door.dir
	
	var target_pos: Vector2 = door.target_room_pos
	var target_room: Room = rooms.get(target_pos)
	if target_room == null:
		print('teleport room empty')
		return

	var target_scene: Node2D = target_room.scene
	if target_scene == null:
		print('teleport scene empty')
		return

	var opposite_dir := -last_door_dir
	var opposite_name := ""
	if opposite_dir == Vector2(1,0):
		opposite_name = "Door_Right"
	elif opposite_dir == Vector2(-1,0):
		opposite_name = "Door_Left"
	elif opposite_dir == Vector2(0,1):
		opposite_name = "Door_Down"
	elif opposite_dir == Vector2(0,-1):
		opposite_name = "Door_Up"

	var spawn_door: Node2D = null
	if opposite_name != "":
		spawn_door = target_scene.get_node_or_null(opposite_name)

	## Выход из vault → спавн у секретной двери в банке
	if door.has_meta("spawn_at_secret_door") and door.get_meta("spawn_at_secret_door"):
		var secret_spawn: Node2D = target_scene.get_node_or_null("SecretBankDoor") as Node2D
		if secret_spawn:
			spawn_door = secret_spawn

	var spawn_pos: Vector2 = door.global_position
	if spawn_door != null:
		spawn_pos = spawn_door.global_position

	current_room_pos = target_pos
	_move_party(target_scene, spawn_pos)
	refresh_minimap()

	if target_room.type != RoomType.STANDARD and target_room.type != RoomType.START:
		for actor in DungeonManager.members:
			if actor.is_alive():
				preload("res://game/objects/Equipment/Chest/lucky_gold_shield.gd").on_special_room_entered(actor)


func _move_party(room: Node2D, point: Vector2) -> void:
	for actor in DungeonManager.members:
		actor.global_position = point
		actor.velocity = Vector2.ZERO
		actor.set_room(room)
		actor.reset_physics_interpolation()
		actor.get_node("Camera2D").reset_smoothing()
		actor.get_node("InteractingComponents").reset_interaction_state()


func is_current_room_boss() -> bool:
	var room: Room = rooms.get(current_room_pos)
	return room != null and room.type == RoomType.BOSS


func debug_teleport_to_room(target_pos: Vector2) -> bool:
	var room: Room = rooms.get(target_pos)
	if room == null or not is_instance_valid(room.scene):
		return false
	var target: Node2D = room.scene
	var point := target.global_position
	last_door_dir = Vector2.ZERO
	for direction in room.exits:
		var door := target.get_node_or_null(DOOR_NAMES[direction]) as Node2D
		if door == null:
			continue
		last_door_dir = -direction
		point = door.global_position + last_door_dir * 64.0
		break

	# Попадаем внутрь области, чтобы штатный body_entered запустил интро.
	var detector := target.get_node_or_null("Detecter_player/CollisionShape2D") as CollisionShape2D
	if room.type == RoomType.BOSS and detector != null and detector.shape is RectangleShape2D:
		var half_size: Vector2 = detector.shape.size * 0.5 - Vector2(32, 32)
		point = detector.to_global(detector.to_local(point).clamp(-half_size, half_size))

	_reset_player_interactions()
	current_room_pos = target_pos
	_move_party(target, point)
	refresh_minimap()
	return true


func print_map():
	print(build_minimap_text())


func build_minimap_text() -> String:
	if rooms.is_empty():
		return ""

	## BANK_SECRET на (50,50) не раздувает миникарту
	var map_keys: Array = rooms.keys().filter(func(v):
		return rooms[v].type != RoomType.BANK_SECRET
	)
	if map_keys.is_empty():
		return ""

	var xs = map_keys.map(func(v): return v.x)
	var ys = map_keys.map(func(v): return v.y)

	var min_x = int(xs.min())
	var max_x = int(xs.max())
	var min_y = int(ys.min())
	var max_y = int(ys.max())

	var output := ""
	for y in range(min_y, max_y + 1):
		var line_room := ""
		var line_conn := ""
		for x in range(min_x, max_x + 1):
			var key := Vector2(x, y)
			if rooms.has(key) and rooms[key].type != RoomType.BANK_SECRET:
				# Каждая клетка ровно 2 символа: тип + выход на восток
				line_room += _room_type_symbol(rooms[key].type)
				line_room += "-" if rooms[key].exits.has(Vector2(1, 0)) else " "
				line_conn += "| " if rooms[key].exits.has(Vector2(0, 1)) else "  "
			else:
				line_room += "  "
				line_conn += "  "
		output += line_room + "\n" + line_conn + "\n"
	return output


func _room_type_symbol(type: int) -> String:
	match type:
		RoomType.START: return "O"
		RoomType.STANDARD: return "S"
		RoomType.SHOP: return "M"
		RoomType.ARMORY: return "A"
		RoomType.BLOOD_TRIBUTE: return "K"
		RoomType.TREASURE: return "T"
		RoomType.BANK: return "J"
		RoomType.GAMBLING: return "G"
		RoomType.BOSS: return "B"
		RoomType.SECRET: return "H"
		RoomType.STATUP: return "U"
		RoomType.BANK_SECRET: return "V"
		_: return "?"


func refresh_minimap() -> void:
	if not is_instance_valid(hud_instance):
		return
	if not hud_instance.has_method("update_minimap"):
		return
	var level := 1
	for actor in DungeonManager.members:
		level = maxi(level, int(actor.minimap))
	hud_instance.update_minimap(build_minimap_text(), level)

func secret_floors_enabled() -> bool:
	return GameState.RELEASE_MODE


func _can_spawn_secret_hatch() -> bool:
	if not secret_floors_enabled() or extra_floor.route != ExtraFloor.Route.NONE \
			or floor_change_in_progress or hud_instance == null or hud_instance._is_run_ended():
		return false
	if not is_floor_available(current_floor + 1):
		return false
	var location := _location_preset_index()
	var next_location := CharacterMedalsManager.location_index_for_floor(current_floor + 1)
	return location < 6 and (not CharacterMedalsManager.PROGRESSION_ENABLED \
		or next_location == location or CharacterMedalsManager.is_location_unlocked(next_location + 1))


func ordinary_boss_cleared(room: Node2D, hatch: Node2D) -> void:
	if extra_floor.rolled or not _can_spawn_secret_hatch():
		return
	extra_floor.finish_ordinary_floor()
	var chances := {
		ExtraFloor.Route.KERES: extra_floor.keres_chance,
		ExtraFloor.Route.MARIA: extra_floor.maria_chance,
		ExtraFloor.Route.KEMPELEN: extra_floor.kempelen_chance,
	}
	for kind in chances:
		var chance: int = chances[kind]
		if extra_floor.can_visit(kind) and randi_range(1, 100) <= chance:
			var point: Vector2 = hatch.global_position + SECRET_HATCH_OFFSETS[kind - 1] * 120.0
			_add_secret_hatch(room, kind, point, hatch.scale)


func _add_secret_hatch(room: Node2D, kind: int, point: Vector2, hatch_scale: Vector2, from_debug := false) -> void:
	var hatch_name: String = SECRET_HATCH_NAMES[kind - 1]
	var secret := room.get_node_or_null(hatch_name) as Node2D
	if secret == null:
		secret = (SECRET_HATCHES[kind - 1] as PackedScene).instantiate()
		secret.name = hatch_name
		secret.route = kind
		room.add_child(secret)
	elif not from_debug:
		return
	secret.debug_spawned = from_debug
	secret.scale = hatch_scale
	secret.global_position = point
	secret.show_hatch()


func debug_summon_secret_hatch(kind: int) -> bool:
	if kind < 1 or kind > SECRET_HATCHES.size() or floor_change_in_progress \
			or not is_instance_valid(player) or not is_instance_valid(hud_instance) or hud_instance._is_run_ended():
		return false
	var room: Room = rooms.get(current_room_pos)
	if room == null or not is_instance_valid(room.scene):
		return false
	var offset: Vector2 = SECRET_HATCH_OFFSETS[kind - 1] * 90.0
	if player.test_move(player.global_transform, offset):
		offset = Vector2.ZERO
	_add_secret_hatch(room.scene, kind, player.global_position + offset, Vector2(2, 2), true)
	return true


func record_actual_hp_loss() -> void:
	extra_floor.took_damage = true
	if not secret_floors_enabled():
		return
	if extra_floor.route == ExtraFloor.Route.NONE:
		extra_floor.maria_chance = maxi(extra_floor.maria_chance - 40, 0)


func record_shrine_break() -> void:
	if not secret_floors_enabled() or extra_floor.route != ExtraFloor.Route.NONE:
		return
	var medals := CharacterMedalsManager.get_medals(str(DungeonManager.selected_character))
	if not extra_floor.keres_visited:
		extra_floor.keres_chance = mini(extra_floor.keres_chance + medals.count(true), 100)
	extra_floor.godless_pending = mini(extra_floor.godless_pending + 15, 100)
	if is_instance_valid(hud_instance):
		hud_instance.refresh_secret_status()


func should_spawn_broken_shrine() -> bool:
	return secret_floors_enabled() and extra_floor.route == ExtraFloor.Route.NONE \
		and extra_floor.godless_active > 0 and randi_range(1, 100) <= extra_floor.godless_active


func enter_secret_floor(hatch: Node2D, kind: int) -> void:
	if floor_change_in_progress or hud_instance._is_run_ended() or kind < 1 or kind > SECRET_HATCHES.size():
		return
	if not hatch.debug_spawned and (not _can_spawn_secret_hatch() or not extra_floor.can_visit(kind)):
		return
	floor_change_in_progress = true
	extra_floor.enter(kind, hatch.debug_spawned)
	await _travel_through_hatch(hatch, current_floor)


func go_to_next_floor(hatch: Node2D) -> void:
	if floor_change_in_progress or hud_instance._is_run_ended():
		return
	if extra_floor.debug_visit and not is_floor_available(current_floor + 1):
		await regenerate_floor(current_floor, true)
		return
	floor_change_in_progress = true
	if extra_floor.cleared and hatch.name == &"SecretExit":
		match extra_floor.route:
			ExtraFloor.Route.MARIA:
				AchievementManager.unlock_achievement("marias_blessing")
				DialogDB.record_maria_victory()
			ExtraFloor.Route.KERES:
				AchievementManager.unlock_achievement("keress_curse")
				DialogDB.record_keres_victory()
	var next_floor := current_floor + 1
	var current_loc := CharacterMedalsManager.location_index_for_floor(current_floor)
	var past_last_floor := not is_floor_available(next_floor)
	var next_loc := -1 if past_last_floor else CharacterMedalsManager.location_index_for_floor(next_floor)
	var is_location_transition := past_last_floor or next_loc != current_loc

	# Joab: 4 чёрных зелья за забег + любой люк.
	CharacterMedalsManager.try_unlock_joab_from_run()

	if is_location_transition and CharacterMedalsManager.PROGRESSION_ENABLED:
		var char_id := str(DungeonManager.selected_character)
		var completed_1based := current_loc + 1
		CharacterMedalsManager.award_location_medal(char_id, current_loc)
		Coop.credit(["location", current_loc])

		var newly_unlocked := false
		var should_victory := past_last_floor
		if not past_last_floor:
			var next_1based := next_loc + 1
			if not CharacterMedalsManager.is_location_unlocked(next_1based):
				# 2–4 открываются прохождением предыдущей; 5–7 — только достижениями.
				if next_1based <= 4:
					newly_unlocked = CharacterMedalsManager.unlock_location(next_1based)
				should_victory = true

		CharacterMedalsManager.notify_location_completed(char_id, completed_1based, newly_unlocked)
		if should_victory:
			_add_hatch_distance()
			StatsManager.credit_checkpoint_distance(run_id, distance_at_hatches / 100.0)
			await _finish_run_with_victory(hatch, completed_1based, newly_unlocked)
			return

	if past_last_floor:
		push_warning("Dungeon: no more floors after %d" % current_floor)
		floor_change_in_progress = false
		return

	for actor in DungeonManager.members:
		if actor.is_alive():
			preload("res://game/objects/Equipment/head/lucky_head.gd").on_main_floor_entered(actor)
	extra_floor.advance()
	SecretRoom.refresh_trade_effects(self)
	await _travel_through_hatch(hatch, next_floor)


func _travel_through_hatch(hatch: Node2D, next_floor: int) -> void:
	_reset_player_interactions()
	var hatch_center := hatch.global_position
	for actor in DungeonManager.members:
		if actor != player and not actor.away:
			actor.play_hatch_exit(hatch_center)
	await player.play_hatch_exit(hatch_center)

	for actor in DungeonManager.members:
		actor.hide()
	await _load_floor(next_floor)

	var start_instance := _get_start_room_instance()
	if start_instance == null:
		for actor in DungeonManager.members:
			actor.show()
			actor.end_floor_transition()
		floor_change_in_progress = false
		return

	var land_pos: Vector2 = start_instance.global_position
	_move_party(start_instance, land_pos + Vector2(0, -FLOOR_ENTER_DROP))
	_ensure_player_draw_order()
	for actor in DungeonManager.members:
		if actor.away:
			actor.hide()
			actor.global_position = land_pos
			actor.end_floor_transition()
			continue
		actor.show()
		if actor != player:
			actor.play_hatch_enter(land_pos)
	await player.play_hatch_enter(land_pos)

	_reset_player_interactions()
	print_map()
	refresh_minimap()
	if not hud_instance._is_run_ended():
		_add_hatch_distance()
		_save_floor_checkpoint()
	floor_change_in_progress = false
	floor_generated.emit()


func _finish_run_with_victory(_hatch: Node2D, completed_location_1based: int, newly_unlocked_next: bool) -> void:
	RunSave.clear_checkpoint()
	_reset_player_interactions()
	CharacterMedalsManager.try_unlock_joab_from_run()
	# Победа: игрок остаётся в комнате, только движение и стрельба.
	for actor in DungeonManager.members:
		actor.set_victory_controls(true)
	if is_instance_valid(hud_instance) and hud_instance.has_method("show_victory_menu"):
		var distance := 0.0
		var kills := 0
		var time_alive := 0.0
		if is_instance_valid(player):
			distance = float(player.total_distance_travelled)
			kills = int(player.total_kills)
			time_alive = float(player.total_time_alive)
		hud_instance.show_victory_menu(
			completed_location_1based,
			newly_unlocked_next,
			distance,
			kills,
			time_alive,
		)


func is_floor_available(index: int) -> bool:
	return index >= 0 and index < floors_config.size() and index < start_room_preset.size() \
		and index < boss_room_preset.size() and index < room_presets_by_floor.size() \
		and start_room_preset[index] != null and boss_room_preset[index] != null \
		and (floors_config[index].total_rooms <= 2 or not room_presets_by_floor[index].is_empty())


func regenerate_floor(new_floor: int, checkpoint_transition: bool = false) -> bool:
	if floor_change_in_progress or hud_instance._is_run_ended() or not is_floor_available(new_floor):
		return false
	floor_change_in_progress = true
	if extra_floor.route != ExtraFloor.Route.NONE or current_floor != new_floor:
		extra_floor.advance()
		SecretRoom.refresh_trade_effects(self)
	for actor in DungeonManager.members:
		if not actor.floor_transition_active:
			actor.begin_floor_transition()
	await _load_floor(new_floor)
	var start_instance := _get_start_room_instance()
	if start_instance:
		spawn_player_in_start(start_instance)
	for actor in DungeonManager.members:
		actor.end_floor_transition()
	if start_instance:
		_floor_start_distance = player.total_distance_travelled
		if checkpoint_transition and not hud_instance._is_run_ended():
			_save_floor_checkpoint()
	_reset_player_interactions()
	print_map()
	refresh_minimap()
	floor_change_in_progress = false
	floor_generated.emit()
	return start_instance != null


func _add_hatch_distance() -> void:
	var travelled := player.total_distance_travelled
	distance_at_hatches += maxf(0.0, travelled - _floor_start_distance)
	_floor_start_distance = travelled


func _save_floor_checkpoint() -> void:
	if DungeonManager.party_run and not Coop.hosting:
		return
	# Save the run first so an interrupted profile write can be retried on load.
	if RunSave.write_checkpoint(self) == OK:
		StatsManager.credit_checkpoint_distance(run_id, distance_at_hatches / 100.0)


func save_secret_checkpoint() -> void:
	if extra_floor.route == ExtraFloor.Route.KEMPELEN:
		return
	if extra_floor.route == ExtraFloor.Route.NONE or floor_change_in_progress or _secret_checkpoint_queued:
		return
	_secret_checkpoint_queued = true
	_flush_secret_checkpoint.call_deferred()


func _flush_secret_checkpoint() -> void:
	_secret_checkpoint_queued = false
	if extra_floor.route != ExtraFloor.Route.NONE and not floor_change_in_progress and not hud_instance._is_run_ended():
		extra_floor.checkpoint_room = int(current_room_pos.x)
		_save_floor_checkpoint()


func mark_secret_reward(reward: Node) -> void:
	if extra_floor.route != ExtraFloor.Route.NONE:
		reward.add_to_group("secret_floor_reward")


func capture_secret_rewards() -> Array:
	var result := []
	if extra_floor.route == ExtraFloor.Route.NONE:
		return result
	for reward in get_tree().get_nodes_in_group("secret_floor_reward"):
		if reward.is_queued_for_deletion() or reward.get("_despawn_started") == true:
			continue
		var data := {"scene": reward.scene_file_path, "position": reward.global_position}
		for property in ["cost", "where", "loot_tier", "forced_equip_tier", "guaranteed_loot_tier", "saved_stat"]:
			if property in reward:
				data[property] = reward.get(property)
		if "enchantment" in reward and reward.enchantment != null:
			data.enchantment = {"name": reward.enchantment.enchant_name, "level": reward.enchantment.level}
		result.append(data)
	return result


func _restore_secret_rewards(saved: Array) -> void:
	for data in saved:
		var scene := load(data.scene) as PackedScene
		if scene == null:
			continue
		var reward := scene.instantiate()
		reward.position = data.position
		for property in ["cost", "where", "loot_tier", "forced_equip_tier", "guaranteed_loot_tier", "saved_stat"]:
			if data.has(property):
				reward.set(property, data[property])
		if extra_floor.route == ExtraFloor.Route.MARIA and data.get("forced_equip_tier", -1) == 3 \
				and not data.has("guaranteed_loot_tier"):
			reward.forced_equip_tier = -1
			reward.guaranteed_loot_tier = 3
		if data.has("enchantment"):
			reward.enchantment = EquipManager.restore_enchantment(data.enchantment)
		mark_secret_reward(reward)
		add_child(reward)


func record_bobr_losses(losses: int, floor: int) -> void:
	if floor != current_floor or losses <= bobr_floor_losses:
		return
	bobr_floor_losses = losses
	RunSave.update_bobr_losses(run_id, floor, losses)


func _load_floor(new_floor: int) -> void:
	if new_floor > current_floor:
		GameState.enemy_hp_multiplier *= pow(GameState.FLOOR_HP_GROWTH, new_floor - current_floor)
		for actor in DungeonManager.members:
			if actor.is_downed() or actor.life_state == Jonny.LifeState.SPECTATING:
				actor.revive_ally()
				continue
			if actor.is_alive():
				preload("res://game/objects/Equipment/Chest/sacrifice_slot.gd").on_main_floor_entered(actor)
	if new_floor != current_floor:
		bobr_floor_losses = 0
		GameState.visited_traders.clear()
	current_floor = new_floor
	_reset_player_interactions()
	_park_player_for_floor_load()
	clear_floor_content()
	await get_tree().process_frame
	await get_tree().physics_frame

	SoundManager.play_location_music(_location_preset_index())
	_prepare_floor()
	if is_instance_valid(hud_instance):
		hud_instance.hide_boss_hp_bars()
		hud_instance.hide_boss_effect()

	_generate_floor_rooms()

	_park_player_for_floor_load()
	spawn_rooms()
	_sync_current_room_to_start()
	await get_tree().physics_frame
	for actor in DungeonManager.members:
		actor.update_level_buffs()
		if extra_floor.route == ExtraFloor.Route.NONE:
			ItemManager.recharge_floor_items(actor)

	if hud_instance and hud_instance.has_method("bufs_render"):
		hud_instance.bufs_render()


func _shop_rooms_for_floor(shop_rooms: int) -> int:
	if GameState.has_level_buf("Shopless"):
		return 0
	return shop_rooms


func _get_start_room_instance() -> Node:
	for room in rooms.values():
		if room.type == RoomType.START and room.scene:
			return room.scene
	return null


func _sync_current_room_to_start() -> void:
	for key in rooms.keys():
		if rooms[key].type == RoomType.START:
			current_room_pos = key
			return
	current_room_pos = Vector2.ZERO


func _park_player_for_floor_load() -> void:
	if not is_instance_valid(player):
		return
	# Уводим далеко от сетки комнат, чтобы Detecter босса не сработал на старой позиции.
	# collision_layer не трогаем — иначе Area2D дверей перестают видеть игрока.
	for actor in DungeonManager.members:
		actor.global_position = FLOOR_LOAD_PARK


func _reset_player_interactions() -> void:
	if not is_instance_valid(player):
		return
	for actor in DungeonManager.members:
		actor.get_node("InteractingComponents").reset_interaction_state()


func _exit_tree() -> void:
	if GameState.coins_spent.is_connected(extra_floor.record_spending):
		GameState.coins_spent.disconnect(extra_floor.record_spending)
	SoundManager.stop_all()


func clear_floor_content() -> void:
	for actor in DungeonManager.members:
		actor.set_room(null)
	rooms.clear()
	for child in get_children():
		if child == hud_instance or (child is CharacterBody2D and child in DungeonManager.members):
			continue
		child.queue_free()
