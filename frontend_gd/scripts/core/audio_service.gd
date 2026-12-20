class_name AudioService
extends Node

var _music_player: AudioStreamPlayer
var _effect_players: Array[AudioStreamPlayer] = []
var _effect_index := 0
var music_volume := 0.5
var effect_volume := 0.5

func _ready() -> void:
	music_volume = clampf(float(App.storage.get_number("music_volume", 0.5)), 0.0, 1.0)
	effect_volume = clampf(float(App.storage.get_number("effect_volume", 0.5)), 0.0, 1.0)
	_music_player = _create_player("MusicPlayer")
	for index in range(5):
		_effect_players.append(_create_player("EffectPlayer%d" % index))

func _create_player(player_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	add_child(player)
	return player

func play_music(stream: AudioStream, loop := true, volume := 1.0) -> void:
	if stream == null or _music_player == null:
		return
	_music_player.stream = stream
	_music_player.volume_db = linear_to_db(maxf(music_volume * volume, 0.001))
	_music_player.play()
	# Godot 的 AudioStream 是否循环由资源决定，loop 参数保留给迁移调用方。
	if not loop:
		_music_player.finished.connect(_music_player.stop, CONNECT_ONE_SHOT)

func replay_music() -> void:
	if _music_player:
		_music_player.play()

func pause_music() -> void:
	if _music_player:
		_music_player.stream_paused = true

func stop_music() -> void:
	if _music_player:
		_music_player.stop()

func play_effect(stream: AudioStream, volume := 1.0) -> void:
	if stream == null or _effect_players.is_empty():
		return
	var player: AudioStreamPlayer = _effect_players[_effect_index]
	_effect_index = (_effect_index + 1) % _effect_players.size()
	player.stream = stream
	player.volume_db = linear_to_db(maxf(effect_volume * volume, 0.001))
	player.play()

func set_music_volume(volume: float) -> void:
	music_volume = clampf(volume, 0.0, 1.0)
	App.storage.set_data("music_volume", music_volume)

func get_music_volume() -> float:
	return music_volume

func set_effect_volume(volume: float) -> void:
	effect_volume = clampf(volume, 0.0, 1.0)
	App.storage.set_data("effect_volume", effect_volume)

func get_effect_volume() -> float:
	return effect_volume
