extends Area2D
class_name BaseShot_equip

@onready var interactable: Area2D = $Interactable
@export var equip_icon: Texture2D: set = _set_equip_icon  # иконка для инвентаря
@export var equip_id: String = 'Jonny_shot'
@export var projectile: PackedScene
signal equip_taken
@export var equip_tooltip: String = "Jonny weapon" # текст для инвентаря
@export var interact_name: String = "Jonny weapon"
var cost: int = 0
var type = 'weapon'

@export var enchantment: EnchantmentResource

@onready var weapon_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var enchant_shader: AnimatedSprite2D = $AnimatedSprite2D/enchant_shader

func _enter_tree() -> void:
	call_deferred("_start_idle_float")


func _ready() -> void:
	interactable.interact = _on_interact
	_setup_enchant_visual()
	refresh_price_label()
	GameState.prices_changed.connect(refresh_price_label)


func _exit_tree() -> void:
	if GameState.prices_changed.is_connected(refresh_price_label):
		GameState.prices_changed.disconnect(refresh_price_label)


func refresh_price_label() -> void:
	var enchant_text := ""
	if enchantment:
		enchant_text = " [" + enchantment.get_title() + "]"
		#enchant_text = enchantment.get_name_text()
	var price := _final_price()
	if price < 1:
		interactable.interact_name = 'Take ' + enchant_text + interact_name
	else:
		interactable.interact_name = 'Take ' + enchant_text \
		+ interact_name + ' by %s coins' % price


func _final_price() -> int:
	return GameState.armory_price(self, cost)


func enchant_stock() -> void:
	enchantment = EquipManager.roll_guaranteed_enchantment()
	_setup_enchant_visual()


func _start_idle_float() -> void:
	PickupIdleFloat.begin(self, PickupIdleFloat.ShadowPlacement.BELOW)


func apply_equip(player) -> void:
	if player.shot_id == "Solaris" and equip_id != "Solaris":
		SolarisShot.remove_for_player(player)
	player.shot_scene = projectile
	player.shot_id = equip_id
	player.shot_enchantment = enchantment.duplicate(true) if enchantment else null

	var hud = player.hud
	if not hud:
		return
	var tooltip := equip_tooltip
	if enchantment:
		tooltip += enchantment.get_tooltip_text()
	hud.WeaponSlot.set_icon(equip_icon)
	hud.WeaponSlot.set_tooltip(tooltip)
	hud.WeaponSlot.set_enchantment(enchantment)

func _on_interact(actor: Node):
	if is_queued_for_deletion() or not actor.is_alive() or not DungeonManager.can_receive(actor, equip_id):
		return
	var player = actor
	if not player: 
		print('эквип не видит игрока')
		return
	# Special flask: пока надет — другое оружие подобрать нельзя.
	if player.shot_id == "special_weapon" and equip_id != "special_weapon":
		return
	var price := _final_price()
	if actor.wallet < price:
		return
	GameState.pay_for_equipment(self, price, actor)
	
	if player.shot_scene:
		EquipManager.certain_spawn(player.shot_id, self.global_position, player.shot_enchantment) 
		#player.global_position 
	
	apply_equip(player)
	equip_taken.emit()
	EquipManager.mark_picked(equip_id)
	# hud.add_equip(equip_icon, equip_tooltip)
	queue_free()
	if is_in_group("secret_floor_reward"):
		get_tree().current_scene.save_secret_checkpoint()

func _set_equip_icon(new_icon: Texture2D):
	equip_icon = new_icon


func _setup_enchant_visual() -> void:
	if not weapon_sprite:
		return
	weapon_sprite.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	if not enchant_shader:
		return
	if not enchantment:
		enchant_shader.visible = false
		return
	var anim_name := enchantment.get_visual_animation()
	if not enchant_shader.sprite_frames.has_animation(anim_name):
		enchant_shader.visible = false
		return
	enchant_shader.visible = true
	enchant_shader.play(anim_name)
