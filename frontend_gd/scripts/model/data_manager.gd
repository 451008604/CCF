class_name DataManager
extends Node

const ROOM_WAITING := "game_wait"
const ROOM_PLAYING := "game_playing"

var room_model: Dictionary = {
	"room_id": "",
	"room_status": ROOM_WAITING,
	"users": {},
	"round": 0,
	"current_user_id": "",
	"last_user_id": "",
	"people_num": 0,
}
var self_model: Dictionary = {
	"user_id": "local-player",
	"token": "local-token",
	"user_name": "玩家",
	"head_img": "",
	"select_idx": -1,
	"pos": 0,
	"score": 0,
	"change_score": 0,
	"gold": 0,
}

signal user_data_changed
signal room_data_changed

func update_self(values: Dictionary) -> void:
	self_model.merge(values, true)
	user_data_changed.emit()
	if App.event_bus:
		App.event_bus.emit_event(FrameEvents.USER_DATA_CHANGED, [self_model])

func update_room(values: Dictionary) -> void:
	room_model.merge(values, true)
	room_data_changed.emit()

func reset_room() -> void:
	room_model = {
		"room_id": "",
		"room_status": ROOM_WAITING,
		"users": {},
		"round": 0,
		"current_user_id": "",
		"last_user_id": "",
		"people_num": 0,
	}
	room_data_changed.emit()
