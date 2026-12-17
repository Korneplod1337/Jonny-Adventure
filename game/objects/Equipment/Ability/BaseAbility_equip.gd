class_name BaseAbility_equip
extends Area2D

var GS = GameState

@onready var interactable: Area2D = $Interactable

@export var ability_script: Script
@export var equip_icon: Texture2D: set = _set_equip_icon
@export var equip_id: String = "ability"
@export var equip_tooltip: String = "ability"
@export var interact_name: String = "ability"

signal equip_taken

var cost: int = 0
var type: String = "ability"
var _base_cost: int = 0

## CD state carried while this pickup lies on the ground.
var _saved_cd: Dictionary = {}


func _enter_tree() -> void:
	call_deferred("_start_idle_float")


func _ready() -> void:
	interactable.interact = _on_interact
	_base_cost = cost
	refresh_price_label()
	if not GameState.prices_changed.is_connected(refresh_price_label):
		GameState.prices_changed.connect(refresh_price_label)
	if _has_active_saved_cd():
		_ensure_saved_cd_listeners()


func _start_idle_float() -> void:
	PickupIdleFloat.begin(self, PickupIdleFloat.ShadowPlacement.CENTERED)


func _exit_tree() -> void:
	if GameState.prices_changed.is_connected(refresh_price_label):
		GameState.prices_changed.disconnect(refresh_price_label)
	_disconnect_saved_cd_listeners()


func refresh_price_label() -> void:
	var shown := _final_price()
	if shown == 0:
		interactable.interact_name = "Take " + interact_name
	else:
		interactable.interact_name = "Take " + interact_name + " by %s coins" % shown


func _final_price() -> int:
	if has_meta(GS.ARMORY_PRICE_SOURCE):
		if cost <= 0:
			return 0
		return GS.final_coin_price(roundi((cost + GS.cost_plus) * GS.cost_multiplier * GS.armory_price_multiplier(self)))
	if _base_cost <= 0:
		return 0
	return GS.final_coin_price(roundi((_base_cost + GS.cost_plus) * GS.cost_multiplier))


func set_saved_cooldown(state: Dictionary) -> void:
	_saved_cd = state.duplicate(true)
	if _has_active_saved_cd():
		_ensure_saved_cd_listeners()
	else:
		_disconnect_saved_cd_listeners()
		_saved_cd.clear()


func apply_equip(player: Node) -> void:
	if player.current_ability:
		var old_ability: BaseAbility = player.current_ability
		old_ability.unequip()
		player.current_ability = null
		old_ability.set_process(false)
		old_ability.queue_free()

	var ability: BaseAbility = ability_script.new() as BaseAbility
	ability.name = "CurrentAbility"
	player.add_child(ability)
	player.current_ability = ability
	player.ability_id = equip_id
	ability.setup(player)
	if not _saved_cd.is_empty():
		ability.apply_cooldown_state(_saved_cd)
		_saved_cd.clear()
		_disconnect_saved_cd_listeners()

	var hud = player.get_tree().get_first_node_in_group("HUD")
	if hud == null:
		return
	hud.AbilitySlot.set_icon(equip_icon)
	hud.AbilitySlot.set_tooltip(equip_tooltip)
	hud.AbilitySlot.set_cooldown_progress(ability.get_cooldown_ratio())
	hud.set_ability_hud_active(true)


func _on_interact() -> void:
	var player = get_player()
	if not player:
		print("ability equip не видит игрока")
		return
	var price := _final_price()
	if GS.coins < price:
		return
	GS.add_coins(-price)

	var drop_cd := {}
	if player.current_ability:
		drop_cd = player.current_ability.get_cooldown_state()
	if player.ability_id:
		EquipManager.certain_spawn(player.ability_id, global_position, null, drop_cd)

	SoundManager.play_book()
	apply_equip(player)
	equip_taken.emit()
	EquipManager.mark_picked(equip_id)
	queue_free()
	if is_in_group("secret_floor_reward"):
		get_tree().current_scene.save_secret_checkpoint()


func effect_off() -> void:
	var player = get_player()
	if player == null:
		return
	if player.current_ability:
		var old_ability: BaseAbility = player.current_ability
		old_ability.unequip()
		player.current_ability = null
		old_ability.set_process(false)
		old_ability.queue_free()
	player.ability_id = ""
	var hud = null
	if player.is_inside_tree():
		hud = player.get_tree().get_first_node_in_group("HUD")
	if hud and hud.AbilitySlot:
		hud.AbilitySlot.set_icon(null)
		hud.AbilitySlot.set_tooltip("")
		hud.AbilitySlot.set_cooldown_progress(0.0)
		hud.set_ability_hud_active(false)


func effect_on() -> void:
	pass


func _process(delta: float) -> void:
	if not _has_active_saved_cd():
		return
	if int(_saved_cd.get("cooldown_type", 0)) != BaseAbility.CooldownType.TIME:
		return
	var time_left := float(_saved_cd.get("time_left", 0.0)) - delta
	if time_left <= 0.0:
		_saved_cd.clear()
		_disconnect_saved_cd_listeners()
	else:
		_saved_cd["time_left"] = time_left


func _on_stat_changed(stat_name: String, _new_value: float) -> void:
	if stat_name != "kills":
		return
	if not _has_active_saved_cd():
		return
	if int(_saved_cd.get("cooldown_type", 0)) != BaseAbility.CooldownType.KILLS:
		return
	var kills_left := int(_saved_cd.get("kills_left", 0)) - 1
	if kills_left <= 0:
		_saved_cd.clear()
		_disconnect_saved_cd_listeners()
	else:
		_saved_cd["kills_left"] = kills_left


func _on_room_cleared_saved() -> void:
	if not _has_active_saved_cd():
		return
	var cd_type := int(_saved_cd.get("cooldown_type", 0))
	if cd_type == BaseAbility.CooldownType.ROOMS:
		var rooms_left := int(_saved_cd.get("rooms_left", 0)) - 1
		if rooms_left <= 0:
			_saved_cd.clear()
			_disconnect_saved_cd_listeners()
		else:
			_saved_cd["rooms_left"] = rooms_left
	elif cd_type == BaseAbility.CooldownType.TIME \
			and int(_saved_cd.get("cooldown_room_recharge", 0)) > 0:
		var rooms_left := int(_saved_cd.get("rooms_left", 0)) - 1
		if rooms_left <= 0:
			_saved_cd.clear()
			_disconnect_saved_cd_listeners()
		else:
			_saved_cd["rooms_left"] = rooms_left


func _has_active_saved_cd() -> bool:
	return bool(_saved_cd.get("on_cooldown", false))


func _ensure_saved_cd_listeners() -> void:
	var cd_type := int(_saved_cd.get("cooldown_type", 0))
	if cd_type == BaseAbility.CooldownType.KILLS:
		if not StatsManager.stat_changed.is_connected(_on_stat_changed):
			StatsManager.stat_changed.connect(_on_stat_changed)
	if cd_type == BaseAbility.CooldownType.ROOMS \
			or (cd_type == BaseAbility.CooldownType.TIME \
			and int(_saved_cd.get("cooldown_room_recharge", 0)) > 0):
		if not GameState.room_cleared.is_connected(_on_room_cleared_saved):
			GameState.room_cleared.connect(_on_room_cleared_saved)


func _disconnect_saved_cd_listeners() -> void:
	if StatsManager.stat_changed.is_connected(_on_stat_changed):
		StatsManager.stat_changed.disconnect(_on_stat_changed)
	if GameState.room_cleared.is_connected(_on_room_cleared_saved):
		GameState.room_cleared.disconnect(_on_room_cleared_saved)


func _set_equip_icon(new_icon: Texture2D) -> void:
	equip_icon = new_icon


func get_player() -> Node:
	var tree: SceneTree
	if is_inside_tree():
		tree = get_tree()
	else:
		tree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.get_first_node_in_group("player")
