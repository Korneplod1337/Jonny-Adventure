extends StaticBody2D
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var interactable: Area2D = $Interactable
var cost := 0
var item_tier :Array = [1] # in treasure room
var item_pool := 'treasure'
var equip_tier :Array = [1] # in treasure room
var equip_pool := 'treasure'
var forced_equip_tier := -1
var guaranteed_loot_tier := -1
const OPENED_BEFORE_FADE_DELAY := 2.0
const FADE_DURATION := 4.0
const COLLISION_DISABLE_LAST_SECONDS := 1.0
var _despawn_started := false


func _ready() -> void:
	interactable.interact = _on_interact

func _on_interact(actor: Node) -> void:
	var player := actor
	var luck = StatManager.get_stat(player, 'luck')
	if interactable.is_interactable:
		SoundManager.play_skrip()
		var dungeon := get_tree().current_scene
		var double_drop: bool = DungeonManager.members.size() >= 2 and (not Coop.playing or Coop.partner != 0) \
			and dungeon.has_method("is_current_room_boss") \
			and dungeon.rooms.has(dungeon.current_room_pos) \
			and dungeon.rooms[dungeon.current_room_pos].type == dungeon.RoomType.TREASURE
		if double_drop:
			_spawn_loot(actor, Vector2(-60, -46))
			_spawn_loot(actor, Vector2(60, -46))
		else:
			_spawn_loot(actor, Vector2(0, -70))
		if GameState.extra_chest_loot_chance > 0.0 and randf() < GameState.extra_chest_loot_chance:
			_spawn_loot(actor, Vector2(0 if double_drop else 40, -70))
		animated_sprite_2d.frame = 1
		interactable.is_interactable = false
		_start_despawn_sequence()
		if is_in_group("secret_floor_reward"):
			get_tree().current_scene.save_secret_checkpoint()

func _spawn_loot(player: Node, offset: Vector2) -> void:
	if guaranteed_loot_tier >= 0:
		var item := ItemManager.pick_secret_item(guaranteed_loot_tier)
		if not item.is_empty() and randi_range(1, 100) < 75:
			ItemManager.spawn_secret_item(item, global_position + offset)
		elif not EquipManager.spawn_guaranteed_tier(guaranteed_loot_tier, global_position + offset) and not item.is_empty():
			ItemManager.spawn_secret_item(item, global_position + offset)
		return
	if forced_equip_tier >= 0:
		EquipManager.spawn_guaranteed_tier(forced_equip_tier, global_position + offset)
		return
	var item_tiers: Array = item_tier
	var eq_tiers: Array = equip_tier
	if player and player.has_method("get_chest_item_tiers"):
		item_tiers = player.get_chest_item_tiers(item_tier)
	if player and player.has_method("get_chest_equip_tiers"):
		eq_tiers = player.get_chest_equip_tiers(equip_tier)
	var random = randi_range(1, 100)
	if random >= 75:
		EquipManager.spawn(equip_pool, eq_tiers, self.global_position + offset)
	else:
		ItemManager.spawn(item_pool, item_tiers, self.global_position + offset, cost)

func _start_despawn_sequence() -> void:
	if _despawn_started:
		return
	_despawn_started = true

	await get_tree().create_timer(OPENED_BEFORE_FADE_DELAY).timeout
	var fade_tween = create_tween()
	fade_tween.tween_property(animated_sprite_2d, "modulate:a", 0.0, FADE_DURATION)

	await get_tree().create_timer(max(FADE_DURATION - COLLISION_DISABLE_LAST_SECONDS, 0.0)).timeout
	_disable_collision()
	await get_tree().create_timer(min(COLLISION_DISABLE_LAST_SECONDS, FADE_DURATION)).timeout
	queue_free()

func _disable_collision() -> void:
	collision_layer = 0
	collision_mask = 0
	interactable.monitoring = false
	interactable.monitorable = false
