class_name AudioService
extends Node

const SILENCE_DB: float = -80.0
const SILENCE_THRESHOLD: float = 0.0001

var _music_player: AudioStreamPlayer
var _effect_players: Array[AudioStreamPlayer] = []
var _effect_gains: Array[float] = []
var _effect_index: int = 0
var _music_gain: float = 1.0
var music_volume: float = 0.5
var effect_volume: float = 0.5

func _ready() -> void:
	music_volume = clampf(float(App.storage.get_number("music_volume", 0.5)), 0.0, 1.0)
	effect_volume = clampf(float(App.storage.get_number("effect_volume", 0.5)), 0.0, 1.0)
	_music_player = _create_player("MusicPlayer")
	_music_player.volume_db = _to_db(music_volume * _music_gain)
	for index in range(5):
		var player: AudioStreamPlayer = _create_player("EffectPlayer%d" % index)
		player.volume_db = _to_db(effect_volume)
		_effect_players.append(player)
		_effect_gains.append(1.0)

func _create_player(player_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	add_child(player)
	return player

func _to_db(effective_volume: float) -> float:
	if effective_volume <= SILENCE_THRESHOLD:
		return SILENCE_DB
	return linear_to_db(effective_volume)

func _on_music_finished() -> void:
	if is_instance_valid(_music_player):
		_music_player.stop()

func play_music(stream: AudioStream, loop: bool = true, volume: float = 1.0) -> void:
	if stream == null or _music_player == null:
		return
	if _music_player.finished.is_connected(_on_music_finished):
		_music_player.finished.disconnect(_on_music_finished)
	_music_gain = maxf(volume, 0.0)
	_music_player.stream = stream
	_music_player.volume_db = _to_db(music_volume * _music_gain)
	_music_player.play()
	# Godot 的 AudioStream 是否循环由资源决定，loop 参数保留给迁移调用方。
	if not loop:
		_music_player.finished.connect(_on_music_finished, CONNECT_ONE_SHOT)

func replay_music() -> void:
	if _music_player:
		_music_player.play()

func pause_music() -> void:
	if _music_player:
		_music_player.stream_paused = true

func stop_music() -> void:
	if _music_player:
		_music_player.stop()

func play_effect(stream: AudioStream, volume: float = 1.0) -> void:
	if stream == null or _effect_players.is_empty():
		return
	var idx: int = _effect_index
	var player: AudioStreamPlayer = _effect_players[idx]
	_effect_index = (_effect_index + 1) % _effect_players.size()
	var gain: float = maxf(volume, 0.0)
	_effect_gains[idx] = gain
	player.stream = stream
	player.volume_db = _to_db(effect_volume * gain)
	player.play()

func set_music_volume(volume: float) -> void:
	music_volume = clampf(volume, 0.0, 1.0)
	if is_instance_valid(_music_player):
		_music_player.volume_db = _to_db(music_volume * _music_gain)
	App.storage.set_data("music_volume", music_volume)

func get_music_volume() -> float:
	return music_volume

func set_effect_volume(volume: float) -> void:
	effect_volume = clampf(volume, 0.0, 1.0)
	for i in range(_effect_players.size()):
		var player: AudioStreamPlayer = _effect_players[i]
		if is_instance_valid(player):
			var gain: float = _effect_gains[i] if i < _effect_gains.size() else 1.0
			player.volume_db = _to_db(effect_volume * gain)
	App.storage.set_data("effect_volume", effect_volume)

func get_effect_volume() -> float:
	return effect_volume
