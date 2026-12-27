class_name ConfigService
extends RefCounted

# 房间示例默认连接本地 WebSocket 服务。
const SERVER_ADDRESS := "http://127.0.0.1"
const SERVER_WS_ADDRESS := "ws://127.0.0.1:3010"
const SERVER_HTTP_ADDRESS := "http://127.0.0.1:3011"

func get_server_address() -> String:
	return SERVER_ADDRESS
