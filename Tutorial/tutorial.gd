extends Node2D

const TutorialProgress := preload("res://Tutorial/tutorial_progress.gd")
const TutorialDialog := preload("res://Tutorial/tutorial_dialogs.gd")
const TutorialDevil := preload("res://Tutorial/devil.gd")
const ICE := preload("res://game/objects/Equipment/_enchantments/ice_enchantment.gd")
const DIALOG := preload("res://game/dialog/dialog_ui.tscn")
const BEAVER_LEG := preload("res://game/objects/items/scenes/tier 1/ItemBeaverLeg.tscn")
const HITS_PER_WARNING := 6
const SWORD := preload("res://game/objects/Equipment/Weapon/equip/Sword_equip.tscn")
const TORCH := preload("res://game/objects/items/scenes/tier 1/Torch.tscn")
const GLASSES := preload("res://game/objects/Equipment/head/Alchemists_glasses.tscn")
const SHRINE := preload("res://game/presets/shrines/shrine.tscn")
const TUTORIAL_SPEED_SHRINE := preload("res://Tutorial/tutorial_speed_shrine.gd")
const SKULL := preload("res://game/enemy/2-st floor pyramid/weak_skull.tscn")
const TUTORIAL_SKULL := preload("res://Tutorial/tutorial_skull.gd")
const DASH := preload("res://game/objects/Equipment/Ability/equip/Dash_equip.tscn")
const TUTORIAL_DASH := preload("res://Tutorial/tutorial_dash.gd")
const TABLE := preload("res://game/objects/chests/shop_table.tscn")
const BLACK_DEAL := preload("res://game/objects/items/scenes/tier 2/BlackDeal.tscn")

@onready var player = $Player
@onready var hud_instance = $Hud
@onready var _tunnel: Node2D = $Tunnel
@onready var _inventory_room: Node2D = $InventoryRoom
@onready var _stats_room: Node2D = $StatsRoom
@onready var _arena: Node2D = $Arena
@onready var _deal_room: Node2D = $DealRoom
@onready var _devil: TutorialDevil = $Devil
@onready var _talk: Area2D = $Devil/Talk
@onready var _fade: ColorRect = $Overlay/Fade
@onready var _rooms: Array[Node2D] = [_tunnel, _inventory_room, _stats_room, _arena, _deal_room]
@onready var _exits: Array[Node2D] = [$Tunnel/Door_Up, $InventoryRoom/Door_Up, $StatsRoom/Door_Right, $Arena/Door_Down]
@onready var _stats_return_door = $StatsRoom/Door_Down

var _room_index := 0
var _finishing := false
var _talk_action: Callable
var _flight: Tween
var _sword: BaseShot_equip
var _torch: Item
var _glasses: Area2D
var _speed_shrine: Node2D
var _intro_pickups_left := 2
var _stats_actions_left := 2
var _skulls_left := 0
var _dash: BaseAbility_equip
var _bottle: Item
var _devil_hits := 0
var _secret_notice_timer: SceneTreeTimer


func _enter_tree() -> void:
	GameState.in_tutorial = true
	if not GameState.RELEASE_MODE:
		hide()
		process_mode = Node.PROCESS_MODE_DISABLED
		return
	GameState.obnulenie()
	GameState._clear_level_bufs()


func _ready() -> void:
	if not GameState.RELEASE_MODE:
		get_tree().call_deferred("change_scene_to_file", TutorialProgress.MENU_PATH)
		return
	for door in get_tree().get_nodes_in_group("Door"):
		door.active = false
		door.hide()
	_talk.interact = _on_talk
	_devil.struck.connect(_on_devil_struck)
	$InventoryRoom/SecretWall.broken.connect(_on_secret_wall_broken)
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
	if not ItemManager.is_unlocked("beaverleg"):
		ItemManager.unlock_item("beaverleg")
	AchievementManager.check_tutorial_secrets()
	SoundManager.play_shine()
	_show_secret_notice("Secret Item Unlock")


func _on_secret_wall_broken() -> void:
	TutorialProgress.record_secret_wall()
	AchievementManager.check_tutorial_secrets()
	_show_secret_notice("Secret Wall Broken")


func _show_secret_notice(text: String) -> void:
	var notice: Label = $Overlay/SecretItemUnlock
	notice.text = text
	notice.show()
	var timer := get_tree().create_timer(3.0)
	_secret_notice_timer = timer
	await timer.timeout
	if _secret_notice_timer == timer:
		notice.hide()


func _set_talk(action: Callable = Callable()) -> void:
	_talk_action = action
	var enabled := action.is_valid()
	$Devil/Talk/CollisionShape2D.set_deferred("disabled", not enabled)
	$Devil/Exclamation.visible = enabled


func _on_talk(_actor: Node) -> void:
	if _talk_action.is_valid() and not DialogDB.is_dialog_open:
		await _talk_action.call()


func _show_dialog(pages: Array, choices: Array = ["Leave"]) -> void:
	_set_talk()
	DialogDB.is_dialog_open = true
	var dialog := DIALOG.instantiate()
	add_child(dialog)
	dialog.page_shown.connect(_on_devil_page_shown)
	dialog.begin("devil", "", "", _devil, TutorialDialog.build(pages, choices))
	await dialog.closed
	_devil.set_expression()


func _on_devil_page_shown(page: Dictionary) -> void:
	_devil.set_expression(page.get("expression", TutorialDevil.DEFAULT_EXPRESSION))


func _fly_to(destination: Vector2) -> void:
	_flight = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_flight.tween_property(_devil, "position", destination, 0.72).set_trans(Tween.TRANS_SINE)


func _open_exit(index: int) -> void:
	var door = _exits[index]
	door.configure(door.dir, Vector2.ZERO, 2 if index == _exits.size() - 1 else 1, Vector2.ZERO)
	door.active = true
	door.show()


func _talk_in_tunnel() -> void:
	await _show_dialog(TutorialDialog.TUNNEL)
	_open_exit(0)
	_fly_to(_inventory_room.position)


func teleport_player(door: Node2D, body: Node2D) -> void:
	if body != player or DialogDB.is_dialog_open or player.movement_locked:
		return
	if _room_index == 2 and door == _stats_return_door and door.get("active"):
		_stats_return_door.active = false
		_return_to_inventory.call_deferred()
		return
	if _room_index >= _exits.size() or door != _exits[_room_index] or not door.get("active"):
		return
	door.set("active", false)
	_enter_next_room.call_deferred()


func _enter_next_room() -> void:
	var direction: Vector2 = _exits[_room_index].get("dir")
	_move_to_room(_room_index + 1, direction)
	match _room_index:
		1: _enter_inventory()
		2:
			if _stats_actions_left == 0:
				_stats_return_door.active = true
			else:
				_enter_stats()
		3: _enter_arena()
		4: _enter_deal()


func _return_to_inventory() -> void:
	_move_to_room(1, Vector2.DOWN)
	_open_exit(1)


func _move_to_room(index: int, direction: Vector2) -> void:
	_room_index = index
	var room := _rooms[_room_index]
	var inset := Vector2(503.0, 224.0)
	var entrance := room.get_node_or_null("Entrance") as Marker2D
	player.global_position = entrance.global_position if entrance else room.global_position - direction * inset
	player.velocity = Vector2.ZERO
	player.set_room(room)
	player.reset_physics_interpolation()
	player.get_node("Camera2D").reset_smoothing()
	player.get_node("InteractingComponents").reset_interaction_state()


func _enter_inventory() -> void:
	var ice := ICE.new()
	ice.level = 2
	_sword = SWORD.instantiate()
	_sword.enchantment = ice
	_sword.position = Vector2(-140.0, 0.0)
	_inventory_room.add_child(_sword)
	_torch = _place_pickup(TORCH, _inventory_room, Vector2(0.0, -115.0))

	for pickup in [_sword, _torch]:
		_set_pickup_enabled(pickup, false)
	_watch_pickup(_sword, _on_intro_pickup)
	_watch_pickup(_torch, _on_intro_pickup)

	if _flight and _flight.is_running():
		await _flight.finished
	_set_talk(_talk_about_inventory)


func _talk_about_inventory() -> void:
	await _show_dialog(TutorialDialog.INVENTORY)
	_fly_to(_stats_room.position)
	_set_pickup_enabled(_sword, true)
	_set_pickup_enabled(_torch, true)


func _on_intro_pickup() -> void:
	_intro_pickups_left -= 1
	if _intro_pickups_left == 0:
		_open_exit(1)


func _enter_stats() -> void:
	_glasses = _place_pickup(GLASSES, _stats_room, Vector2(150.0, 0.0))
	_set_pickup_enabled(_glasses, false)
	_watch_pickup(_glasses, _on_stats_action)

	_speed_shrine = SHRINE.instantiate()
	_speed_shrine.set_script(TUTORIAL_SPEED_SHRINE)
	_speed_shrine.position = Vector2(-150.0, -18.0)
	_stats_room.add_child(_speed_shrine)
	_set_pickup_enabled(_speed_shrine, false)
	_speed_shrine.connect("prayed", _on_stats_action, CONNECT_ONE_SHOT)

	if _flight and _flight.is_running():
		await _flight.finished
	_set_talk(_talk_about_stats)


func _talk_about_stats() -> void:
	await _show_dialog(TutorialDialog.STATS)
	_set_pickup_enabled(_glasses, true)
	_set_pickup_enabled(_speed_shrine, true)


func _on_stats_action() -> void:
	_stats_actions_left -= 1
	if _stats_actions_left == 0:
		_fly_to($Arena/DevilSpot.global_position)
		_open_exit(2)
		_stats_return_door.configure(Vector2.DOWN, Vector2.ZERO, 1, Vector2.ZERO)
		_stats_return_door.active = true
		_stats_return_door.show()
		# Terrain for the player, and a hittable target for the sword.
		$InventoryRoom/SecretWall.collision_layer = 16 | 64


func _enter_arena() -> void:
	var spawns := $Arena/SkullSpawns.get_children()
	_skulls_left = spawns.size()
	for spawn in spawns:
		var skull := SKULL.instantiate() as CharacterBody2D
		skull.set_script(TUTORIAL_SKULL)
		skull.position = _arena.to_local(spawn.global_position)
		skull.set("drop_coin_on_death", false)
		skull.connect("_enemy_die", _on_skull_defeated, CONNECT_ONE_SHOT)
		_arena.add_child(skull)
	if _skulls_left == 0:
		_show_dash()


func _on_skull_defeated(_damage: int) -> void:
	_skulls_left -= 1
	if _skulls_left == 0:
		_show_dash.call_deferred()


func _show_dash() -> void:
	_dash = DASH.instantiate()
	_dash.position = $Arena/DashSpot.position
	_dash.ability_script = TUTORIAL_DASH
	_arena.add_child(_dash)
	_set_pickup_enabled(_dash, false)
	if _flight and _flight.is_running():
		await _flight.finished
	_set_talk(_talk_about_dash)


func _talk_about_dash() -> void:
	await _show_dialog(TutorialDialog.DASH)
	_set_pickup_enabled(_dash, true)


func _on_ability_activated() -> void:
	if _room_index == 3 and not _exits[3].visible:
		_fly_to(_deal_room.position + Vector2(85.0, 0.0))
		_open_exit(3)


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
	_bottle.interactable.interact = func(actor: Node) -> void:
		if _devil_hits < HITS_PER_WARNING * 3 and not _finishing \
				and not player.is_dashing and not player.invulnerable and not DebugMenu.invulnerable:
			buy.call(actor)
	if _flight and _flight.is_running():
		await _flight.finished
	_set_talk(_talk_about_deal)


func _talk_about_deal() -> void:
	await _show_dialog(TutorialDialog.DEAL, TutorialDialog.DEAL_CHOICES)
	GameState.add_coins(1)
	SoundManager.play_coin_wild_pitch()
	_fly_to(_deal_room.position + Vector2(150.0, 0.0))
	_devil.set_hittable(true)


func _on_devil_struck() -> void:
	_devil_hits += 1
	if _devil_hits % HITS_PER_WARNING != 0:
		return
	_devil.set_hittable(false)
	if _devil_hits >= HITS_PER_WARNING * 3:
		_start_devil_ending.call_deferred()
	else:
		_devil.set_expression(&"angry")
		_set_talk(_talk_about_fighting)


func _talk_about_fighting() -> void:
	var pages := TutorialDialog.DEAL_WARNING if _devil_hits == HITS_PER_WARNING else TutorialDialog.DEAL_LAST_WARNING
	await _show_dialog(pages)
	_devil.set_hittable(true)


func _start_devil_ending() -> void:
	if _finishing:
		return
	_lock_ending_controls()
	_set_pickup_enabled(_bottle, false)
	_devil.set_expression(&"angry_very")
	if not ItemManager.is_unlocked("beaver_head"):
		ItemManager.unlock_item("beaver_head")
	AchievementManager.check_tutorial_secrets()
	$Overlay/SecretItemUnlock.move_to_front()
	_show_secret_notice("Secret Item 2 Unlocked")
	SoundManager.play_shine()

	var camera: Camera2D = player.get_node("Camera2D")
	var player_center: Vector2 = player.get_node("AnimatedSprite2D").global_position
	var direction := _devil.body_center().direction_to(player_center)
	if direction.is_zero_approx():
		direction = Vector2.LEFT
	var windup := create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	windup.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	windup.tween_property(camera, "zoom", camera.zoom * 1.16, 1.44)
	windup.tween_property(_devil, "global_position", _devil.global_position - direction * 105.0, 1.44)
	await windup.finished

	var impact := player_center - (_devil.body_center() - _devil.global_position)
	var departure := _devil.global_position.direction_to(impact)
	var charge := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	charge.tween_property(_devil, "global_position", impact, 0.12)\
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	charge.tween_callback(func() -> void:
		_devil.global_position += player_center - _devil.body_center()
		player.die_in_cutscene()
	)
	charge.tween_property(_devil, "global_position", departure * 1600.0, 0.23)\
		.as_relative().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _place_pickup(scene: PackedScene, room: Node2D, local_position: Vector2) -> Area2D:
	var pickup := scene.instantiate() as Area2D
	pickup.position = local_position
	room.add_child(pickup)
	return pickup


func _set_pickup_enabled(pickup: Node, enabled: bool) -> void:
	var prompt: Area2D = pickup.get_node("Interactable")
	prompt.set("is_interactable", enabled)
	for shape in prompt.get_children():
		if shape is CollisionShape2D:
			shape.set_deferred("disabled", not enabled)


func _watch_pickup(pickup: Area2D, callback: Callable) -> void:
	var prompt = pickup.get_node("Interactable")
	var take: Callable = prompt.interact
	prompt.interact = func(actor: Node) -> void:
		if not prompt.is_interactable or pickup.is_queued_for_deletion():
			return
		take.call(actor)
		if pickup.is_queued_for_deletion():
			callback.call()


func _finish() -> void:
	if _finishing:
		return
	_finishing = true
	_devil.set_hittable(false)
	_lock_ending_controls()
	SoundManager.stop_all_sfx()
	await player.play_final_fall()
	await create_tween().tween_property(_fade, "color:a", 1.0, 2.0).finished
	if _secret_notice_timer and _secret_notice_timer.time_left > 0.0:
		await _secret_notice_timer.timeout
	TutorialProgress.complete()
	get_tree().change_scene_to_file(TutorialProgress.MENU_PATH)


func _lock_ending_controls() -> void:
	player.set_victory_controls(true)
	player.set_movement_locked(true)
	hud_instance.set_ui_locked(true)
	hud_instance.set_process(false)


func _exit_tree() -> void:
	SoundManager.stop_all_sfx()
	GameState.in_tutorial = false
	GameState.coins = 0
