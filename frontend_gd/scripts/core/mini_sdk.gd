class_name MiniSdk
extends RefCounted

# Godot 桌面版没有微信小游戏运行时，先返回空值并保持接口可替换。
func get_app_id() -> String:
	return ""

func get_login_code() -> String:
	return ""

func create_user_info() -> Dictionary:
	return {"nickName": "", "avatarUrl": ""}
