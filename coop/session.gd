extends Node

signal changed
const MAX_PLAYERS := 2
const PORT := 7777
const PROTOCOL := 3
const MENU := "res://menu_scripts/main_menu.tscn"
const DUNGEON := "res://game/dungeon.tscn"
const CLIENT := "res://coop/client.tscn"
const DIFFICULTIES := ["easy", "med", "hard"]

var enabled := OS.has_feature("coop") or "--coop" in OS.get_cmdline_user_args()
var playing := false
var hosting := false
var partner := 0
var status := ""
var roster: Array = []
var difficulty := "med"
var choices := {}
var available: Array = []
var guest_skin: CharacterSkin
var checkpoint := {}
var resume := false
var transport: ENetMultiplayerPeer
var reconnect_key := ""
var address := ""
var local_pause := false
var remote_pause := false
var dialog: Node
var world: Node
var viewer: Node
var remote_move := Vector2.ZERO
var remote_aim := Vector2.ZERO
var last_input := 0
var ack := 0
var _peer_ready := false
var _last_action := {}
var _paused_by_us := false
var _rewards: Array = []
const CHUNK := 1100
var _fragments := {}
var watch_pending := false
var predicting_sound := false


func send_sound(stream: AudioStream, volume: float, pitch: float) -> void:
	if _peer_ready and stream and stream.resource_path.begins_with("res://sound/sound/"):
		_sound.rpc_id(partner, stream.resource_path, volume, pitch)


@rpc("authority", "call_remote", "unreliable", 6)
func _sound(path: String, volume: float, pitch: float) -> void:
	if not playing or ".." in path or not path.begins_with("res://sound/sound/") \
			or path.get_extension() not in ["mp3", "ogg", "wav"] or not ResourceLoader.exists(path):
		return
	SoundManager.play(load(path), clampf(volume, -80, 14), clampf(pitch, 0.1, 4))


func profile(path: String) -> String:
	return path.replace("user://", "user://coop_") if enabled else path


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if not enabled:
		return
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(leave.bind("Connection failed"))
	multiplayer.server_disconnected.connect(leave.bind("Host disconnected"))
	multiplayer.peer_disconnected.connect(_disconnected)


func configure(entries: Array) -> void:
	choices.clear()
	for entry in entries:
		if entry.unlocked:
			choices[entry.id] = entry


func host() -> Error:
	if not enabled or transport != null:
		return ERR_UNAVAILABLE
	transport = ENetMultiplayerPeer.new()
	var err := transport.create_server(PORT, MAX_PLAYERS - 1)
	if err != OK:
		transport = null
		status = error_string(err)
		return err
	hosting = true
	multiplayer.multiplayer_peer = transport
	available = choices.keys()
	checkpoint = RunSave.read_checkpoint()
	if not checkpoint.has("guest"):
		checkpoint = {}
	roster = [["Jonny", "default", false], ["", "", false]]
	status = "Waiting for P2   •   UDP %d" % PORT
	changed.emit()
	return OK


func join(ip: String, port := PORT) -> Error:
	if not enabled or transport != null or not ip.is_valid_ip_address():
		status = "Enter the host IP address"
		return ERR_INVALID_PARAMETER
	address = ip
	transport = ENetMultiplayerPeer.new()
	var err := transport.create_client(address, port)
	if err != OK:
		transport = null
		status = error_string(err)
		return err
	multiplayer.multiplayer_peer = transport
	status = "Connecting…"
	changed.emit()
	return OK


func _connected() -> void:
	var cfg := ConfigFile.new()
	cfg.load(profile("user://connections.cfg"))
	var key: String = cfg.get_value("hosts", address, "")
	if key.is_empty():
		key = Crypto.new().generate_random_bytes(24).hex_encode()
		cfg.set_value("hosts", address, key)
		cfg.save(profile("user://connections.cfg"))
	_hello.rpc_id(1, PROTOCOL, key, choices.keys())


@rpc("any_peer", "reliable")
func _hello(version: int, key: String, unlocked: Array) -> void:
	if not hosting or partner != 0:
		return
	var sender := multiplayer.get_remote_sender_id()
	if version != PROTOCOL or key.length() != 48 or unlocked.size() > 64 or (playing and key != reconnect_key):
		transport.disconnect_peer(sender)
		return
	reconnect_key = key
	partner = sender
	if playing:
		_set_away(false)
		status = "P2 reconnected"
		_begin.rpc_id(partner, roster, difficulty)
	else:
		available = choices.keys().filter(func(id): return id in unlocked)
		if available.is_empty():
			partner = 0
			transport.disconnect_peer(sender)
			return
		if roster[0][0] not in available:
			roster[0] = [available.front(), "default", false]
		roster[1] = [available.front(), "default", false]
		status = "Connected"
		_publish()


func _publish() -> void:
	if partner:
		_lobby.rpc_id(partner, roster, available, difficulty, resume)
	changed.emit()


@rpc("authority", "reliable")
func _lobby(players: Array, allowed: Array, level: String, restoring: bool) -> void:
	if playing:
		return
	partner = 1
	roster = players
	available = allowed
	difficulty = level
	resume = restoring
	status = "Connected"
	changed.emit()


func select(id: String, skin: String, ready_now := false) -> void:
	if playing or not choices.has(id) or id not in available:
		return
	if hosting:
		roster[0] = [id, skin, ready_now]
		_publish()
	elif partner and id in available:
		_choose.rpc_id(1, id, skin, ready_now)


@rpc("any_peer", "reliable")
func _choose(id: String, skin: String, ready_now: bool) -> void:
	if not _from_guest() or playing or id not in available or skin.length() > 80:
		return
	if resume and [id, skin] != roster[1].slice(0, 2):
		return
	roster[1] = [id, skin, ready_now]
	_publish()


func change_level(level: String) -> void:
	if hosting and not playing and not resume and level in DIFFICULTIES:
		difficulty = level
		roster[0][2] = false
		roster[1][2] = false
		_publish()


func toggle_resume() -> void:
	if not hosting or not partner or checkpoint.is_empty() or playing:
		return
	if not resume:
		for id in [checkpoint.character, checkpoint.guest.character]:
			if id not in available:
				status = "Both players must unlock " + str(id)
				changed.emit()
				return
	resume = not resume
	if resume:
		difficulty = checkpoint.difficulty
		roster = [[checkpoint.character, checkpoint.skin, false], [checkpoint.guest.character, checkpoint.guest.skin, false]]
	else:
		roster = [["Jonny", "default", false], [available.front(), "default", false]]
	_publish()


func start() -> void:
	if not hosting or playing or not partner or not roster[0][2] or not roster[1][2] \
			or roster[0][0] not in available or roster[1][0] not in available:
		return
	if resume:
		RunSave.pending = checkpoint
	elif RunSave.clear_checkpoint() != OK:
		return
	_begin.rpc_id(partner, roster, difficulty)
	_launch()


func restart() -> void:
	if not hosting or not partner or RunSave.clear_checkpoint() != OK:
		return
	_paused_by_us = false
	_begin.rpc_id(partner, roster, difficulty)
	_launch()


func _launch() -> void:
	_fragments.clear()
	_last_action.clear()
	playing = true
	local_pause = false
	remote_pause = false
	_peer_ready = false
	ack = 0
	remote_move = Vector2.ZERO
	remote_aim = Vector2.ZERO
	get_tree().paused = false
	var slot: Array = roster[0 if hosting else 1]
	DungeonManager.selected_character = slot[0]
	DungeonManager.selected_skin_id = slot[1]
	DungeonManager.selected_skin = choices[slot[0]].get_skin_by_id(slot[1])
	DungeonManager.difficulty = difficulty
	if hosting:
		guest_skin = choices[roster[1][0]].get_skin_by_id(roster[1][1])
	else:
		GameState.obnulenie()
	get_tree().change_scene_to_file(DUNGEON if hosting else CLIENT)


@rpc("authority", "reliable")
func _begin(players: Array, level: String) -> void:
	if not choices.has(players[1][0]):
		leave("Character locked")
		return
	partner = 1
	roster = players
	difficulty = level
	_launch()


func client_ready(node: Node) -> void:
	viewer = node
	_loaded.rpc_id(1)


@rpc("any_peer", "reliable")
func _loaded() -> void:
	if not _from_guest() or not playing:
		return
	_peer_ready = true
	watch_pending = false
	if is_instance_valid(world):
		world.reset_stream()
	for event in _rewards:
		_reward.rpc_id(partner, event)
	_rewards.clear()


func _from_guest() -> bool:
	return hosting and partner != 0 and multiplayer.get_remote_sender_id() == partner


func _disconnected(id: int) -> void:
	if not hosting or partner != id:
		return
	partner = 0
	_peer_ready = false
	remote_pause = false
	ack = 0
	remote_move = Vector2.ZERO
	remote_aim = Vector2.ZERO
	status = "P2 disconnected"
	if playing:
		if is_instance_valid(dialog) and dialog._player != DungeonManager.host_player:
			dialog._close_dialog()
		_set_away(true)
		_sync_pause()
	else:
		resume = false
		available = choices.keys()
		roster[0][2] = false
		roster[1] = ["", "", false]
	changed.emit()


func _set_away(away: bool) -> void:
	if DungeonManager.members.size() != 2:
		return
	var p = DungeonManager.members[1]
	status = "P2 disconnected" if away else "P2 reconnected"
	p.away = away
	p.ritual.cancel()
	p.process_mode = PROCESS_MODE_DISABLED if away else PROCESS_MODE_INHERIT
	p.visible = not away and not p.is_downed()
	p.collision_layer = p._alive_layer if p.is_alive() else 0
	if away:
		p.collision_mask = 0
		p.velocity = Vector2.ZERO
	p.get_node("InteractingComponents").reset_interaction_state()
	if not away and not p.floor_transition_active:
		p._update_enemy_collision()
	if is_instance_valid(world):
		world.notice(status)


func leave(message := "") -> void:
	var was_playing := playing
	if transport and partner and transport.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and partner in multiplayer.get_peers():
		transport.get_peer(partner).peer_disconnect_now()
	playing = false
	hosting = false
	partner = 0
	if transport:
		transport.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	transport = null
	roster = []
	_rewards.clear()
	_fragments.clear()
	resume = false
	checkpoint = {}
	reconnect_key = ""
	_paused_by_us = false
	local_pause = false
	remote_pause = false
	status = message
	get_tree().paused = false
	if was_playing:
		SoundManager.stop_all()
		get_tree().call_deferred("change_scene_to_file", MENU)
	else:
		changed.emit()


func input_blocked(p: Node) -> bool:
	return playing and (DialogDB.is_dialog_open or DialogDB.is_minigame_open or get_tree().paused \
		or (local_pause if p == DungeonManager.local_player else remote_pause))


func axis(p: Node, aim: bool) -> Vector2:
	if input_blocked(p):
		return Vector2.ZERO
	if p != DungeonManager.local_player:
		if Time.get_ticks_msec() - last_input > 350:
			return Vector2.ZERO
		return remote_aim if aim else remote_move
	return controls(aim)


func controls(aim: bool) -> Vector2:
	var prefix := "fire_" if aim else "move_"
	return Vector2(DebugMenu.gameplay_axis(prefix + "left", prefix + "right"),
		DebugMenu.gameplay_axis(prefix + "up", prefix + "down")).normalized()


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func move(seq: int, direction: Vector2, aim: Vector2) -> void:
	if not _from_guest() or not playing or seq <= ack or not direction.is_finite() or not aim.is_finite():
		return
	ack = seq
	last_input = Time.get_ticks_msec()
	remote_move = direction.limit_length()
	remote_aim = aim.limit_length()


func _input(event: InputEvent) -> void:
	if not playing or not hosting or not is_instance_valid(DungeonManager.local_player):
		return
	var p := DungeonManager.local_player
	if event.is_action_released("give"):
		p.ritual.release()
	elif event.is_action_pressed("give") and not input_blocked(p) and not DebugMenu.blocks_gameplay_input():
		p.ritual.press()


@rpc("any_peer", "call_remote", "reliable", 2)
func action(key: String) -> void:
	if not _from_guest() or not playing or DungeonManager.members.size() < 2:
		return
	var p = DungeonManager.members[1]
	var now := Time.get_ticks_msec()
	if now - int(_last_action.get(key, -100)) < 40 or key.length() > 12:
		return
	if key == "release":
		p.ritual.release()
	elif key == "talk" and is_instance_valid(dialog) and dialog._player == p:
		dialog.guest_advance()
	elif not input_blocked(p) and p.is_alive() and not p.victory_controls and not p.floor_transition_active:
		match key:
			"give": p.ritual.press()
			"use": p.get_node("InteractingComponents").try_interact()
			"ability": p._try_use_ability()
			_: return
	else:
		return
	_last_action[key] = now


func toggle_pause() -> void:
	local_pause = not local_pause
	if hosting:
		DungeonManager.host_player.ritual.cancel()
		_sync_pause()
	else:
		_pause_vote.rpc_id(1, local_pause)


@rpc("any_peer", "call_remote", "reliable", 2)
func _pause_vote(value: bool) -> void:
	if not _from_guest() or not playing:
		return
	remote_pause = value
	if DungeonManager.members.size() == 2:
		DungeonManager.members[1].ritual.cancel()
	_sync_pause()


func _sync_pause() -> void:
	if not hosting or not playing:
		return
	if is_instance_valid(world) and world.get_parent()._is_run_ended():
		return
	var pause: bool = (local_pause and (remote_pause or not partner)) or DialogDB.is_minigame_open \
		or (not partner and is_instance_valid(DungeonManager.host_player) and not DungeonManager.host_player.is_alive())
	if pause != _paused_by_us:
		_paused_by_us = pause
		get_tree().paused = pause


func _process(_delta: float) -> void:
	if not playing or not hosting:
		return
	_sync_pause()
	if is_instance_valid(world) and _peer_ready and partner:
		world.transmit(_delta)


func credit(event: Array) -> void:
	if playing and hosting:
		if partner and _peer_ready:
			_reward.rpc_id(partner, event)
		else:
			_rewards.append(event)


@rpc("authority", "reliable")
func _reward(event: Array) -> void:
	match event[0]:
		"achievement": AchievementManager.unlock_achievement(event[1])
		"item": ItemManager.discover(event[1])
		"equipment": EquipManager.mark_picked(event[1])
		"stat": StatsManager.add_statistic_progress(event[1], event[2])
		"location":
			var id := DungeonManager.selected_character
			CharacterMedalsManager.award_location_medal(id, event[1])
			var next: int = event[1] + 2
			var opened := next <= 4 and CharacterMedalsManager.unlock_location(next)
			CharacterMedalsManager.notify_location_completed(id, next - 1, opened)


@rpc("authority", "call_remote", "reliable", 3)
func describe(data: Dictionary) -> void:
	if is_instance_valid(viewer):
		viewer.describe(data)


@rpc("authority", "call_remote", "reliable", 3)
func room_description(packet: PackedByteArray) -> void:
	if not is_instance_valid(viewer):
		return
	var raw := packet.decompress_dynamic(8388608, FileAccess.COMPRESSION_DEFLATE)
	if raw.is_empty():
		return
	var data: Variant = bytes_to_var(raw)
	if data is Dictionary and data.has("tiles"):
		viewer.describe(data)


func publish_frame(seq: int, data: PackedByteArray) -> void:
	# Keep individual datagrams below the MTU. A lost fragment never stalls
	# subsequent frames or the separate reliable interaction channel.
	var count := ceili(float(data.size()) / CHUNK)
	for i in count:
		_fragment.rpc_id(partner, seq, i, count, data.slice(i * CHUNK, (i + 1) * CHUNK))


@rpc("authority", "call_remote", "unreliable", 4)
func _fragment(seq: int, index: int, count: int, data: PackedByteArray) -> void:
	if not is_instance_valid(viewer) or count > 512 or index < 0 or index >= count or data.size() > CHUNK:
		return
	for old in _fragments.keys():
		if old < seq - 3:
			_fragments.erase(old)
	if not _fragments.has(seq):
		var parts := []
		parts.resize(count)
		_fragments[seq] = parts
	var frame: Array = _fragments[seq]
	if frame.size() != count:
		return
	frame[index] = data
	if frame.has(null):
		return
	var packet := PackedByteArray()
	for part in frame:
		packet.append_array(part)
	_fragments.erase(seq)
	viewer.receive(packet)


@rpc("authority", "call_remote", "reliable", 5)
func watch(jpeg: PackedByteArray) -> void:
	if is_instance_valid(viewer):
		viewer.watch(jpeg)
		_watched.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable", 5)
func _watched() -> void:
	if _from_guest():
		watch_pending = false
