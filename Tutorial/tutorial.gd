extends Node2D

const TutorialProgress := preload("res://Tutorial/tutorial_progress.gd")
const TutorialDialog := preload("res://Tutorial/tutorial_dialogs.gd")
const ICE := preload("res://game/objects/Equipment/_enchantments/ice_enchantment.gd")
const DIALOG := preload("res://game/dialog/dialog_ui.tscn")
const BEAVER_LEG := preload("res://Tutorial/ItemBeaverLeg.tscn")
const SWORD := preload("res://game/objects/Equipment/Weapon/equip/Sword_equip.tscn")
const TORCH := preload("res://game/objects/items/scenes/tier 1/Torch.tscn")
const GLASSES := preload("res://game/objects/Equipment/head/Alchemists_glasses.tscn")
const SKULL := preload("res://game/enemy/2-st floor pyramid/weak_skull.tscn")
const TUTORIAL_SKULL := preload("res://Tutorial/tutorial_skull.gd")
const DASH := preload("res://game/objects/Equipment/Ability/equip/Dash_equip.tscn")
const TABLE := preload("res://game/objects/chests/shop_table.tscn")
const BLACK_DEAL := preload("res://game/objects/items/scenes/tier 2/BlackDeal.tscn")
const INTERACT_LAYER := 8

@onready var player = $Player
@onready var hud_instance = $Hud
@onready var _tunnel: Node2D = $Tunnel
@onready var _inventory_room: Node2D = $InventoryRoom
@onready var _arena: Node2D = $Arena
@onready var _deal_room: Node2D = $DealRoom
@onready var _devil: Node2D = $Devil
@onready var _talk: Area2D = $Devil/Talk
@onready var _fade: ColorRect = $Overlay/Fade
@onready var _rooms: Array[Node2D] = [_tunnel, _inventory_room, _arena, _deal_room]
@onready var _exits: Array[Node2D] = [$Tunnel/Door_Up, $InventoryRoom/Door_Right, $Arena/Door_Down]

var _room_index := 0
var _finishing := false
var _talk_action: Callable
var _flight: Tween
var _sword: BaseShot_equip
var _torch: Item
var _glasses: Area2D
var _intro_pickups_left := 2
var _skulls_left := 0
var _dash: BaseAbility_equip
var _bottle: Item


func _enter_tree() -> void:
	GameState.in_tutorial = true
	GameState.obnulenie()
	GameState._clear_level_bufs()


func _ready() -> void:
	for door in get_tree().get_nodes_in_group("Door"):
		door.active = false
		door.hide()
	_talk.interact = _on_talk
	player.defeated.connect(_finish)
	player.ability_activated.connect(_on_ability_activated)
	player.set_victory_controls(true)
	hud_instance.set_ui_locked(true)
	hud_instance.set_process(false)
	hud_instance.get_node("HUD/PauseMenu/ButtonMainSave").hide()
	player.global_position = $Tunnel/ChaseStart.global_position
	player.set_room(_tunnel)
	player.reset_physics_interpolation()
	player.get_node("Camera2D").reset_smoothing()
	$Tunnel/Chase.finished.connect(_on_chase_finished)
	var hover := create_tween().set_loops()
	hover.tween_property($Devil/Sprite, "position:y", -25.0, 0.35).set_trans(Tween.TRANS_SINE)
	hover.tween_property($Devil/Sprite, "position:y", -18.0, 0.35).set_trans(Tween.TRANS_SINE)
	_begin_chase.call_deferred()


func _begin_chase() -> void:
	create_tween().tween_property(_fade, "color:a", 0.0, 2.0)
	$Tunnel/Chase.begin(player, $Tunnel/ChaseStart.position)


func _on_chase_finished(search_position: Vector2) -> void:
	var secret := BEAVER_LEG.instantiate() as Item
	secret.position = search_position
	secret.hide()
	_tunnel.add_child(secret)
	secret.interactable.interact_name = "Search rubble"
	_watch_pickup(secret, _unlock_beaver_leg)

	_set_talk(_talk_in_tunnel)
	player.chase_active = false
	player.set_victory_controls(false)
	hud_instance.show()
	hud_instance.set_ui_locked(false)
	hud_instance.set_process(true)


func _unlock_beaver_leg() -> void:
	if not ItemManager.is_unlocked(ItemManager.BEAVER_LEG_ID):
		ItemManager.unlock_item(ItemManager.BEAVER_LEG_ID)
	SoundManager.play_shine()
	$Overlay/SecretItemUnlock.show()
	await get_tree().create_timer(3.0).timeout
	$Overlay/SecretItemUnlock.hide()


func _set_talk(action: Callable = Callable()) -> void:
	_talk_action = action
	_talk.set_deferred("collision_layer", INTERACT_LAYER if action.is_valid() else 0)
	$Devil/Exclamation.visible = action.is_valid()


func _on_talk() -> void:
	if _talk_action.is_valid() and not DialogDB.is_dialog_open:
		await _talk_action.call()


func _show_dialog(pages: Array, choices: Array = ["Leave"]) -> void:
	_set_talk()
	DialogDB.is_dialog_open = true
	var dialog := DIALOG.instantiate()
	add_child(dialog)
	dialog.begin("devil", "", "", _devil, TutorialDialog.build(pages, choices))
	await dialog.closed


func _fly_to(destination: Vector2) -> void:
	_flight = create_tween()
	_flight.tween_property(_devil, "position", destination, 0.72).set_trans(Tween.TRANS_SINE)


func _open_exit(index: int) -> void:
	var door = _exits[index]
	door.configure(door.dir, Vector2.ZERO, 2 if index == 2 else 1, Vector2.ZERO)
	door.active = true
	door.show()


func _talk_in_tunnel() -> void:
	await _show_dialog(TutorialDialog.TUNNEL)
	_open_exit(0)
	_fly_to(_inventory_room.position)


func teleport_player(door: Node2D, body: Node2D) -> void:
	if body != player or DialogDB.is_dialog_open or player.movement_locked:
		return
	if _room_index >= _exits.size() or door != _exits[_room_index] or not door.get("active"):
		return
	door.set("active", false)
	_enter_next_room.call_deferred()


func _enter_next_room() -> void:
	var direction: Vector2 = _exits[_room_index].get("dir")
	_room_index += 1
	var room := _rooms[_room_index]
	var inset := Vector2(503.0, 224.0)
	player.global_position = room.global_position - direction * inset
	player.velocity = Vector2.ZERO
	player.set_room(room)
	player.reset_physics_interpolation()
	player.get_node("Camera2D").reset_smoothing()
	player.get_node("InteractingComponents").reset_interaction_state()
	match _room_index:
		1: _enter_inventory()
		2: _enter_arena()
		3: _enter_deal()


func _enter_inventory() -> void:
	var ice := ICE.new()
	ice.level = 2
	_sword = SWORD.instantiate()
	_sword.enchantment = ice
	_sword.position = Vector2(-140.0, 0.0)
	_inventory_room.add_child(_sword)
	_torch = _place_pickup(TORCH, _inventory_room, Vector2(0.0, -115.0))
	_glasses = _place_pickup(GLASSES, _inventory_room, Vector2(140.0, 0.0))

	for pickup in [_sword, _torch, _glasses]:
		_set_pickup_enabled(pickup, false)
	_watch_pickup(_sword, _on_intro_pickup)
	_watch_pickup(_torch, _on_intro_pickup)
	_watch_pickup(_glasses, _open_exit.bind(1))

	if _flight and _flight.is_running():
		await _flight.finished
	_set_talk(_talk_about_inventory)


func _talk_about_inventory() -> void:
	await _show_dialog(TutorialDialog.INVENTORY)
	_fly_to(_inventory_room.position + Vector2(700.0, 0.0))
	await _flight.finished
	_devil.hide()
	_devil.position = _arena.position
	_set_pickup_enabled(_sword, true)
	_set_pickup_enabled(_torch, true)


func _on_intro_pickup() -> void:
	_intro_pickups_left -= 1
	if _intro_pickups_left == 0:
		_set_pickup_enabled(_glasses, true)


func _enter_arena() -> void:
	_devil.show()
	var positions := [
		Vector2(-190, -65), Vector2(-90, -140), Vector2(90, -140), Vector2(190, -65),
		Vector2(-150, 100), Vector2(0, 123), Vector2(150, 100),
	]
	_skulls_left = positions.size()
	for local_position in positions:
		var skull := SKULL.instantiate() as CharacterBody2D
		skull.set_script(TUTORIAL_SKULL)
		skull.position = local_position
		skull.set("drop_coin_on_death", false)
		skull.connect("_enemy_die", _on_skull_defeated, CONNECT_ONE_SHOT)
		_arena.add_child(skull)


func _on_skull_defeated(_damage: int) -> void:
	_skulls_left -= 1
	if _skulls_left == 0:
		_show_dash.call_deferred()


func _show_dash() -> void:
	_dash = _place_pickup(DASH, _arena, Vector2(95.0, 0.0))
	_set_pickup_enabled(_dash, false)
	_set_talk(_talk_about_dash)


func _talk_about_dash() -> void:
	await _show_dialog(TutorialDialog.DASH)
	_set_pickup_enabled(_dash, true)


func _on_ability_activated() -> void:
	if _room_index == 2 and not _exits[2].visible:
		_fly_to(_deal_room.position + Vector2(85.0, 0.0))
		_open_exit(2)


func _enter_deal() -> void:
	var table := TABLE.instantiate() as StaticBody2D
	# The art and collision are shared; stock is fixed rather than rolled.
	table.set_script(null)
	_deal_room.add_child(table)

	_bottle = BLACK_DEAL.instantiate()
	_bottle.cost = 1
	_bottle.where = "shop"
	_bottle.position = Vector2(0.0, -25.0)
	_deal_room.add_child(_bottle)
	var buy: Callable = _bottle.interactable.interact
	_bottle.interactable.interact = func() -> void:
		if not player.is_dashing and not player.invulnerable and not DebugMenu.invulnerable:
			buy.call()
	if _flight and _flight.is_running():
		await _flight.finished
	_set_talk(_talk_about_deal)


func _talk_about_deal() -> void:
	await _show_dialog(TutorialDialog.DEAL, TutorialDialog.DEAL_CHOICES)
	GameState.add_coins(1)
	SoundManager.play_coin_wild_pitch()
	_fly_to(_deal_room.position + Vector2(150.0, 0.0))


func _place_pickup(scene: PackedScene, room: Node2D, local_position: Vector2) -> Area2D:
	var pickup := scene.instantiate() as Area2D
	pickup.position = local_position
	room.add_child(pickup)
	return pickup


func _set_pickup_enabled(pickup: Area2D, enabled: bool) -> void:
	var prompt: Area2D = pickup.get_node("Interactable")
	prompt.set("is_interactable", enabled)
	prompt.set_deferred("collision_layer", INTERACT_LAYER if enabled else 0)


func _watch_pickup(pickup: Area2D, callback: Callable) -> void:
	var prompt = pickup.get_node("Interactable")
	var take: Callable = prompt.interact
	prompt.interact = func() -> void:
		if not prompt.is_interactable or pickup.is_queued_for_deletion():
			return
		take.call()
		if pickup.is_queued_for_deletion():
			callback.call()


func _finish() -> void:
	if _finishing:
		return
	_finishing = true
	player.set_victory_controls(true)
	player.set_movement_locked(true)
	hud_instance.set_ui_locked(true)
	hud_instance.set_process(false)
	SoundManager.stop_all_sfx()
	await player.play_final_fall()
	await create_tween().tween_property(_fade, "color:a", 1.0, 1.0).finished
	TutorialProgress.complete()
	get_tree().change_scene_to_file(TutorialProgress.MENU_PATH)


func _exit_tree() -> void:
	SoundManager.stop_all_sfx()
	GameState.in_tutorial = false
	GameState.coins = 0
	GameState.AlchemistsGlasses = false
