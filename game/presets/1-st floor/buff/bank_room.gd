extends "res://game/presets/RoomScript.gd"

const BASE_DEPOSITS := 10
const ALT_CHANCE := 0.1
const ALT2_CHANCE := 0.1

@onready var interactable_give: Area2D = $Interactable_give
@onready var interactable_spend: Area2D = $Interactable_spend
@onready var animated_ez: AnimatedSprite2D = $AnimatedEZ
@onready var animated_table: AnimatedSprite2D = $AnimatedTable
@onready var coin_counter_label: Label = $"coin counter/coin counter label"

var deposits: int = 0
var deposit_cost: int = 1
# Only this instance of the bank can accept Erik's gift back.
var _redeposit_remaining := 0


func _ready() -> void:
	interactable_give.interact = _on_give
	interactable_give.interact_name = "Take 1 coin"
	interactable_spend.interact = _on_spend

	_update_coin_label()
	_sync_table_frame()
	_update_deposit_label()
	GameState.prices_changed.connect(_update_deposit_label)
	_update_spend_state()

	animated_ez.animation_finished.connect(_on_ez_animation_finished)
	animated_ez.play(&"default")
	GameState.bank_coins_changed.connect(_on_bank_coins_changed)
	GameState.dialog_events_changed.connect(_update_spend_state)
	$CameraBounds.body_exited.connect(_on_room_exited)
	GameState.coins_spent.connect(_cancel_redeposit)

	call_deferred("init_room")


func bounds_body_entered(_body: Node2D) -> void:
	pass


func begin_redeposit(amount: int) -> void:
	_redeposit_remaining = amount


func _on_room_exited(body: Node2D) -> void:
	if body == DungeonManager.host_player:
		_cancel_redeposit()


func _cancel_redeposit(_spent := 0) -> void:
	_redeposit_remaining = 0


func _on_bank_coins_changed(_new_value: int) -> void:
	_update_coin_label()


func _update_coin_label() -> void:
	coin_counter_label.text = str(GameState.bank_coins)


func _sync_table_frame() -> void:
	animated_table.frame = deposits


func _deposit_limit() -> int:
	return BASE_DEPOSITS + (5 if GameState.is_dialog_event_completed("erik_maria") else 0)


func _update_spend_state() -> void:
	interactable_spend.is_interactable = deposits < _deposit_limit()


func discount_deposit(amount: int) -> void:
	deposit_cost = maxi(0, deposit_cost - amount)
	_update_deposit_label()


func _update_deposit_label() -> void:
	var price := GameState.final_coin_price(deposit_cost)
	interactable_spend.interact_name = "Deposit 1 coin (free)" if price == 0 else "Deposit 1 coin"


func _on_give(actor: Node) -> void:
	if DialogDB.is_dialog_open or GameState.bank_coins < 1:
		return
	if not GameState.withdraw_bank_coins(1):
		return
	_cancel_redeposit()
	actor.change_coins(1)
	SoundManager.play_coins(1)
	_update_coin_label()


func _on_spend(actor: Node) -> void:
	if DialogDB.is_dialog_open or deposits >= _deposit_limit():
		return
	var price := GameState.final_coin_price(deposit_cost)
	if actor.wallet < price:
		return
	if not interactable_spend.is_interactable:
		return

	if price > 0:
		actor.change_coins(-price, false)
	GameState.add_bank_coins(1)
	deposits += 1

	_sync_table_frame()
	SoundManager.play_coins(1)
	_update_coin_label()
	_update_spend_state()
	if actor == DungeonManager.host_player and _redeposit_remaining > 0 and price > 0:
		_redeposit_remaining -= 1
		if _redeposit_remaining == 0:
			DialogDB.reward_erik_redeposit(animated_ez)


func _on_ez_animation_finished() -> void:
	var anim := animated_ez.animation
	if anim == &"alt" or anim == &"alt2":
		_play_ez_default()
		return
	_roll_ez_next_animation()


func _roll_ez_next_animation() -> void:
	var roll := randf()
	if roll < ALT_CHANCE:
		animated_ez.play(&"alt")
	elif roll < ALT_CHANCE + ALT2_CHANCE:
		animated_ez.play(&"alt2")
	else:
		_play_ez_default()


func _play_ez_default() -> void:
	animated_ez.play(&"default")
