extends Node

const COIN_SFX := preload("res://sound/sound/coin_test.mp3")
const TRACK_ARCADE := preload("res://sound/music/arcade.ogg")
const TRACK_SOUNDTRACK_MB := preload("res://sound/music/arcade korneplod edit.ogg")
const TRACK_CHEETAH_BOSS_EGYPT := preload("res://sound/music/cheetah_boss_swag_egypt_228_1337.ogg")
const TRACK_FOREST1 := preload("res://sound/music/Forest1.wav")
const TRACK_FOREST_KORNEPLOD := preload("res://sound/music/forest_korneplod.wav")

const SFX_HEAL := preload("res://sound/sound/heal.mp3")
const SFX_HIT := preload("res://sound/sound/hit.mp3")
const SFX_HEARTBEAT := preload("res://sound/sound/heartbeat.mp3")
const SFX_WALKING := preload("res://sound/sound/walking.ogg")
const SFX_SHINE := preload("res://sound/sound/shine.mp3")
const SFX_MEGACRIT := preload("res://sound/sound/megacrit.mp3")
const SFX_REVIVE := preload("res://sound/sound/revive.mp3")
const SFX_DEATH := preload("res://sound/sound/death.mp3")
const SFX_MISFIRE := preload("res://sound/sound/misfire.mp3")
const SFX_MIMIC_BOSS_ROAR := preload("res://sound/sound/mimic boss roar.mp3")
const SFX_BREAKING := preload("res://sound/sound/breaking.ogg")
const SFX_CRACK := preload("res://sound/sound/crack.wav")
const SFX_LIGHTNING := preload("res://sound/sound/lightning.wav")

const SFX_SHOTS: Array[AudioStream] = [
	preload("res://sound/sound/shot1.mp3"),
	preload("res://sound/sound/shot2.mp3"),
	preload("res://sound/sound/shot3.mp3"),
	preload("res://sound/sound/shot4.mp3"),
]
const SFX_TEARS: Array[AudioStream] = [
	preload("res://sound/sound/shotTear1.mp3"),
	preload("res://sound/sound/shotTear2.mp3"),
	preload("res://sound/sound/shotTear3.mp3"),
	preload("res://sound/sound/shotTear4.mp3"),
]
const SFX_SLASHES: Array[AudioStream] = [
	preload("res://sound/sound/slash1.mp3"),
	preload("res://sound/sound/slash2.mp3"),
	preload("res://sound/sound/slash3.mp3"),
	preload("res://sound/sound/slash4.mp3"),
]
const SFX_SKRIP: Array[AudioStream] = [
	preload("res://sound/sound/skrip1.ogg"),
	preload("res://sound/sound/skrip2.ogg"),
	preload("res://sound/sound/skrip3.ogg"),
	preload("res://sound/sound/skrip4.ogg"),
]
const SFX_BOOK: Array[AudioStream] = [
	preload("res://sound/sound/book1.ogg"),
	preload("res://sound/sound/book2.ogg"),
	preload("res://sound/sound/book3.ogg"),
]
const SFX_BUY: Array[AudioStream] = [
	preload("res://sound/sound/buy1.wav"),
	preload("res://sound/sound/buy2.wav"),
	preload("res://sound/sound/buy3.wav"),
	preload("res://sound/sound/buy4.wav"),
	preload("res://sound/sound/buy5.wav"),
]

const LOOP_HEARTBEAT := &"heartbeat"
const LOOP_WALKING := &"walking"

## Относительные громкости SFX (дБ к дефолту 0). Master bus не трогаем.
const VOL_WALKING := 6.0
const VOL_HEARTBEAT := 6.0
const VOL_GUN_SHOT := 3.5
const VOL_MEGACRIT := 4.0
const VOL_HIT := 6.0
const VOL_HEAL := 12.0
const VOL_SHINE := 4.0
const VOL_REVIVE := 4.0
const MUSIC_DEFAULT_DB := 0.0
const REVIVE_MUSIC_MUTE_HOLD_SEC := 5.0
const REVIVE_MUSIC_FADE_SEC := 5.0
## Диалог: музыка чуть тише, не глушится полностью.
const DIALOG_MUSIC_DB := -8.0
const DIALOG_MUSIC_FADE_SEC := 0.55

## Плейлисты по индексу локации: массив словарей {stream, weight}.
## Один трек повторяется, несколько выбираются случайно с учётом веса.
var _location_playlists: Dictionary = {}

const TRACK_FADE_OUT_SEC := 1.0
const TRACK_SWITCH_SILENCE_SEC := 5.0

var _music_player: AudioStreamPlayer
var _current_location: int = -1
var _last_track: AudioStream = null
var _pending_next_track: AudioStream = null
var _play_token: int = 0
var _end_watch_token: int = 0
var _music_transitioning: bool = false
var _loop_players: Dictionary = {}
var _music_duck_tween: Tween
var _music_duck_token: int = 0
var _music_fade_tween: Tween
var _dialog_music_ducked: bool = false
var _dialog_duck_tween: Tween
var _dialog_duck_token: int = 0
var _minigame_music_paused := false
signal _minigame_music_resumed


func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	add_child(_music_player)
	_music_player.finished.connect(_on_music_finished)

	_location_playlists[0] = [
		{"stream": TRACK_ARCADE, "weight": 70},
		{"stream": TRACK_SOUNDTRACK_MB, "weight": 30},
	]
	_location_playlists[1] = [
		{"stream": TRACK_CHEETAH_BOSS_EGYPT, "weight": 100},
	]
	_location_playlists[2] = [
		{"stream": TRACK_FOREST1, "weight": 60},
		{"stream": TRACK_FOREST_KORNEPLOD, "weight": 40},
	]
	_location_playlists[3] = [
		{"stream": TRACK_FOREST1, "weight": 100},
	]
	# 7 локаций; 5+ пока с плейлистом локации 1
	for i in range(4, 7):
		_location_playlists[i] = _location_playlists[0].duplicate(true)


func play(stream: AudioStream, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if Coop.playing and Coop.hosting and Coop.partner and not Coop.predicting_sound:
		Coop.send_sound(stream, volume_db, pitch_scale)
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	add_child(player)
	player.finished.connect(player.queue_free, CONNECT_ONE_SHOT)
	player.play()


func play_random(streams: Array, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if streams.is_empty():
		return
	play(streams[randi() % streams.size()], volume_db, pitch_scale)


func play_loop(key: StringName, stream: AudioStream, volume_db: float = 0.0) -> void:
	var existing: AudioStreamPlayer = _loop_players.get(key) as AudioStreamPlayer
	if existing and is_instance_valid(existing) and existing.playing:
		return

	stop_loop(key)
	var player := AudioStreamPlayer.new()
	var loop_stream := stream.duplicate()
	_enable_stream_loop(loop_stream)
	player.stream = loop_stream
	player.volume_db = volume_db
	player.name = "Loop_%s" % String(key)
	add_child(player)
	_loop_players[key] = player
	player.play()


func stop_loop(key: StringName) -> void:
	var player: AudioStreamPlayer = _loop_players.get(key) as AudioStreamPlayer
	_loop_players.erase(key)
	if player and is_instance_valid(player):
		player.stop()
		player.queue_free()


## Останавливает лупы и one-shot SFX. Музыку не трогает.
func stop_all_sfx() -> void:
	var loop_keys := _loop_players.keys()
	for key in loop_keys:
		stop_loop(key)
	for child in get_children():
		if child == _music_player:
			continue
		if child is AudioStreamPlayer:
			(child as AudioStreamPlayer).stop()
			child.queue_free()


## Останавливает все активные звуки, включая музыку.
func stop_all() -> void:
	stop_all_sfx()
	stop_music()


func play_heal() -> void:
	play(SFX_HEAL, VOL_HEAL)


func play_hit() -> void:
	play(SFX_HIT, VOL_HIT)


func play_shine() -> void:
	play(SFX_SHINE, VOL_SHINE)


func play_megacrit() -> void:
	play(SFX_MEGACRIT, VOL_MEGACRIT)


func play_revive() -> void:
	play(SFX_REVIVE, VOL_REVIVE)


func play_breaking() -> void:
	play(SFX_BREAKING)


func play_lightning() -> void:
	play(SFX_LIGHTNING, 0.0, randf_range(0.75, 1.75))


func play_death() -> void:
	play(SFX_DEATH)


func duck_music_for_revive(
	mute_hold_sec: float = REVIVE_MUSIC_MUTE_HOLD_SEC,
	fade_sec: float = REVIVE_MUSIC_FADE_SEC
) -> void:
	if not is_instance_valid(_music_player):
		return
	_music_duck_token += 1
	var token := _music_duck_token
	if _music_duck_tween != null:
		_music_duck_tween.kill()
	_music_player.volume_db = -80.0
	_music_duck_tween = create_tween()
	_music_duck_tween.tween_interval(mute_hold_sec)
	_music_duck_tween.tween_method(
		func(v: float):
			if token != _music_duck_token or not is_instance_valid(_music_player):
				return
			_music_player.volume_db = v,
		-80.0,
		_music_target_db(),
		fade_sec
	)


## Приглушить / вернуть музыку на время диалога.
func set_dialog_music_duck(enabled: bool, fade_sec: float = DIALOG_MUSIC_FADE_SEC) -> void:
	if enabled == _dialog_music_ducked:
		return
	_dialog_music_ducked = enabled
	if not is_instance_valid(_music_player):
		return
	_dialog_duck_token += 1
	var token := _dialog_duck_token
	if _dialog_duck_tween != null:
		_dialog_duck_tween.kill()
		_dialog_duck_tween = null
	var from_db := _music_player.volume_db
	var to_db := _music_target_db()
	if is_equal_approx(from_db, to_db):
		return
	_dialog_duck_tween = create_tween()
	_dialog_duck_tween.tween_method(
		func(v: float):
			if token != _dialog_duck_token or not is_instance_valid(_music_player):
				return
			_music_player.volume_db = v,
		from_db,
		to_db,
		fade_sec
	)


func _music_target_db() -> float:
	if _dialog_music_ducked:
		return DIALOG_MUSIC_DB
	return MUSIC_DEFAULT_DB


func play_gun_shot() -> void:
	play_random(SFX_SHOTS, VOL_GUN_SHOT)


func play_misfire() -> void:
	play(SFX_MISFIRE, VOL_GUN_SHOT)


func play_tear_shot() -> void:
	play_random(SFX_TEARS)


func play_slash() -> void:
	play_random(SFX_SLASHES)


func play_skrip() -> void:
	play_random(SFX_SKRIP)


func play_mimic_boss_roar() -> void:
	play(SFX_MIMIC_BOSS_ROAR)


func play_book() -> void:
	play_random(SFX_BOOK,20)


func play_buy() -> void:
	play_random(SFX_BUY)


func start_heartbeat() -> void:
	play_loop(LOOP_HEARTBEAT, SFX_HEARTBEAT, VOL_HEARTBEAT)


func stop_heartbeat() -> void:
	stop_loop(LOOP_HEARTBEAT)


func start_walking() -> void:
	var existing: AudioStreamPlayer = _loop_players.get(LOOP_WALKING) as AudioStreamPlayer
	if existing and is_instance_valid(existing):
		existing.stream_paused = false
		if not existing.playing:
			existing.play()
		return
	play_loop(LOOP_WALKING, SFX_WALKING, VOL_WALKING)


func stop_walking() -> void:
	var existing: AudioStreamPlayer = _loop_players.get(LOOP_WALKING) as AudioStreamPlayer
	if existing and is_instance_valid(existing):
		existing.stream_paused = true


func play_coins(count: int, delay: float = 0.1) -> void:
	for i in count:
		if i > 0:
			await get_tree().create_timer(delay).timeout
		play(COIN_SFX, 4.0, 0.9)


## Lucky Gold Shield: coin SFX with wild random pitch in semitones.
func play_coin_wild_pitch(semitone_min: float = -8.0, semitone_max: float = 8.0) -> void:
	var semis := randf_range(semitone_min, semitone_max)
	play(COIN_SFX, 4.0, pow(2.0, semis / 12.0))


func play_crack(volume_db: float = 4.0) -> void:
	play(SFX_CRACK, volume_db)


func play_location_music(location: int) -> void:
	if location == _current_location and _music_player.playing:
		return
	_current_location = location
	_pending_next_track = null
	_play_weighted_track()


func set_minigame_music_paused(paused: bool) -> void:
	if paused == _minigame_music_paused:
		return
	_minigame_music_paused = paused
	_music_player.stream_paused = paused
	if paused:
		_end_watch_token += 1
		if _music_fade_tween and _music_fade_tween.is_running():
			_music_fade_tween.pause()
		return

	if _music_fade_tween and _music_fade_tween.is_valid():
		_music_fade_tween.play()
	if not _music_transitioning and _music_player.playing:
		_schedule_pre_end_fade(_last_track, _pending_next_track, _play_token)
	_minigame_music_resumed.emit()


func stop_music() -> void:
	_play_token += 1
	_end_watch_token += 1
	_music_duck_token += 1
	_music_transitioning = false
	_current_location = -1
	_last_track = null
	_pending_next_track = null
	_kill_music_fade()
	if _music_duck_tween != null:
		_music_duck_tween.kill()
		_music_duck_tween = null
	if _music_player.playing:
		_music_player.stop()
	_music_player.stream = null
	_music_player.volume_db = MUSIC_DEFAULT_DB


func set_location_playlist(location: int, playlist: Array) -> void:
	_location_playlists[location] = playlist


func _on_music_finished() -> void:
	if _current_location < 0 or _music_transitioning:
		return
	var next := _pending_next_track
	_pending_next_track = null
	_play_weighted_track(next)


func _play_weighted_track(preselected: AudioStream = null) -> void:
	var playlist: Array = _location_playlists.get(_current_location, [])
	if playlist.is_empty():
		stop_music()
		return

	var stream := preselected if preselected != null else _pick_weighted_stream(playlist)
	if stream == null:
		stop_music()
		return

	_play_token += 1
	_end_watch_token += 1
	var token := _play_token
	var switching := _last_track != null and _last_track != stream

	if switching:
		_music_transitioning = true
		if _music_player.playing:
			await _fade_music_out(token)
			if token != _play_token or _current_location < 0:
				_music_transitioning = false
				return
		else:
			_music_player.stop()
			_music_player.stream = null
		await get_tree().create_timer(TRACK_SWITCH_SILENCE_SEC).timeout
		if token != _play_token or _current_location < 0:
			_music_transitioning = false
			return

	if _minigame_music_paused:
		await _minigame_music_resumed
		if token != _play_token or _current_location < 0:
			return
	_start_music_stream(stream)
	_music_transitioning = false
	# Следующий трек выбирается сразу после старта текущего.
	_pending_next_track = _pick_weighted_stream(playlist)
	_schedule_pre_end_fade(stream, _pending_next_track, token)


func _start_music_stream(stream: AudioStream) -> void:
	_kill_music_fade()
	_last_track = stream
	var play_stream := stream.duplicate()
	_disable_stream_loop(play_stream)
	_music_player.stop()
	_music_player.stream = play_stream
	_music_player.volume_db = _music_target_db()
	_music_player.play()


## Если следующий трек другой — заранее затухаем за 1 с до конца текущего.
func _schedule_pre_end_fade(current: AudioStream, next: AudioStream, play_token: int) -> void:
	if next == null or next == current or _minigame_music_paused:
		return
	var length := 0.0
	if _music_player.stream != null:
		length = _music_player.stream.get_length()
	if length <= TRACK_FADE_OUT_SEC:
		return

	_end_watch_token += 1
	var watch_token := _end_watch_token
	var wait_sec := maxf(0.0, length - _music_player.get_playback_position() - TRACK_FADE_OUT_SEC)
	await get_tree().create_timer(wait_sec).timeout
	if watch_token != _end_watch_token or play_token != _play_token or _current_location < 0:
		return
	if not _music_player.playing or _pending_next_track != next:
		return

	var next_stream := _pending_next_track
	_pending_next_track = null
	_play_weighted_track(next_stream)


func _fade_music_out(token: int) -> void:
	_kill_music_fade()
	if _music_duck_tween != null:
		_music_duck_tween.kill()
		_music_duck_tween = null
	if not is_instance_valid(_music_player) or not _music_player.playing:
		return

	var from_db := _music_player.volume_db
	_music_fade_tween = create_tween()
	_music_fade_tween.tween_method(
		func(v: float):
			if token != _play_token or not is_instance_valid(_music_player):
				return
			_music_player.volume_db = v,
		from_db,
		-80.0,
		TRACK_FADE_OUT_SEC
	)
	if _minigame_music_paused:
		_music_fade_tween.pause()
	await _music_fade_tween.finished
	if token != _play_token:
		return
	if is_instance_valid(_music_player):
		_music_player.stop()
		_music_player.stream = null
		_music_player.volume_db = MUSIC_DEFAULT_DB


func _kill_music_fade() -> void:
	if _music_fade_tween != null:
		_music_fade_tween.kill()
		_music_fade_tween = null


func _pick_weighted_stream(playlist: Array) -> AudioStream:
	var total_weight := 0
	for entry in playlist:
		total_weight += int(entry.get("weight", 0))
	if total_weight <= 0:
		return null

	var roll := randi() % total_weight
	var cumulative := 0
	for entry in playlist:
		cumulative += int(entry.get("weight", 0))
		if roll < cumulative:
			return entry.get("stream") as AudioStream
	return playlist[-1].get("stream") as AudioStream


func _disable_stream_loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = false
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = false
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED


func _enable_stream_loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
