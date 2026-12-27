class_name ExampleMVVMScene
extends ComponentBase

const MAIN_SCENE_PATH := "res://scenes/main_scene.tscn"
const EXAMPLE_SCENE_PATH := "res://scenes/example_scene.tscn"

const HERO_VM_NAME := "example_hero"
const ROLE_KEYS: Array[String] = ["mvvm_role_warrior", "mvvm_role_mage", "mvvm_role_archer"]
const STATUS_KEYS: Array[String] = ["mvvm_status_online", "mvvm_status_battle", "mvvm_status_rest"]

const BTN_BACK_PATH := NodePath("RootVBox/TopBar/Margin/HBox/btn_back")
const BTN_HOME_PATH := NodePath("RootVBox/TopBar/Margin/HBox/btn_home")
const LBL_CODE_BIND_PATH := NodePath("RootVBox/CardPanel/Margin/VBox/CodeBindBox/Margin/lbl_code_bind")
const ACTIONS_PREFIX := "RootVBox/ActionsPanel/Margin/Grid/"

var _vm: ViewModel


func _on_ready_after() -> void:
	# 复用或创建命名 ViewModel（切出再切回可保留状态）
	_vm = App.vm.get_vm(HERO_VM_NAME)
	if _vm == null:
		_vm = App.vm.create(HERO_VM_NAME, _create_default_hero_state())

	# 演示代码式绑定（节点退出场景树时自动解绑，同时响应数据与语言变化）
	var code_bind_label: Label = child(LBL_CODE_BIND_PATH) as Label
	if code_bind_label != null:
		VMBinder.bind_label(code_bind_label, _vm, {
			"path": "heroName,gold,statusKey",
			"i18n_key": "mvvm_code_bind",
		})

	# 导航
	bind_button_click(BTN_BACK_PATH, _on_back)
	bind_button_click(BTN_HOME_PATH, _on_home)

	# 以下所有按钮仅修改 ViewModel 状态或切换语言，零手动刷新 UI 代码
	bind_button_click(NodePath(ACTIONS_PREFIX + "btn_level_up"), _on_level_up)
	bind_button_click(NodePath(ACTIONS_PREFIX + "btn_add_gold"), _on_add_gold)
	bind_button_click(NodePath(ACTIONS_PREFIX + "btn_damage"), _on_damage)
	bind_button_click(NodePath(ACTIONS_PREFIX + "btn_heal"), _on_heal)
	bind_button_click(NodePath(ACTIONS_PREFIX + "btn_role"), _on_cycle_role)
	bind_button_click(NodePath(ACTIONS_PREFIX + "btn_status"), _on_cycle_status)
	bind_button_click(NodePath(ACTIONS_PREFIX + "btn_vip"), _on_toggle_vip)
	bind_button_click(NodePath(ACTIONS_PREFIX + "btn_lang"), _on_toggle_lang)
	bind_button_click(NodePath(ACTIONS_PREFIX + "btn_reset"), _on_reset)


func _create_default_hero_state() -> Dictionary:
	return {
		"heroName": "Antigravity",
		"level": 1,
		"gold": 500,
		"hp": 80,
		"isVip": false,
		"roleKey": ROLE_KEYS[0],
		"statusKey": STATUS_KEYS[0],
	}


func _on_back() -> void:
	await App.ui.switch_scene(EXAMPLE_SCENE_PATH)


func _on_home() -> void:
	await App.ui.switch_scene(MAIN_SCENE_PATH)


func _on_level_up() -> void:
	var current_level: int = int(_vm.get_value("level", 1))
	_vm.set_value("level", current_level + 1)


func _on_add_gold() -> void:
	var current_gold: int = int(_vm.get_value("gold", 0))
	_vm.set_value("gold", current_gold + 100)


func _on_damage() -> void:
	var current_hp: int = int(_vm.get_value("hp", 80))
	_vm.set_value("hp", maxi(0, current_hp - 25))


func _on_heal() -> void:
	_vm.set_value("hp", 100)


func _on_cycle_role() -> void:
	var current_role: String = str(_vm.get_value("roleKey", ROLE_KEYS[0]))
	var idx: int = ROLE_KEYS.find(current_role)
	var next_idx: int = (idx + 1) % ROLE_KEYS.size()
	_vm.set_value("roleKey", ROLE_KEYS[next_idx])


func _on_cycle_status() -> void:
	var current_status: String = str(_vm.get_value("statusKey", STATUS_KEYS[0]))
	var idx: int = STATUS_KEYS.find(current_status)
	var next_idx: int = (idx + 1) % STATUS_KEYS.size()
	_vm.set_value("statusKey", STATUS_KEYS[next_idx])


func _on_toggle_vip() -> void:
	var current_vip: bool = bool(_vm.get_value("isVip", false))
	_vm.set_value("isVip", not current_vip)


func _on_toggle_lang() -> void:
	var next_lang: String = "zh" if App.language.current_language == "en" else "en"
	App.language.change_language(next_lang)


func _on_reset() -> void:
	_vm.patch(_create_default_hero_state())
	App.ui.show_tips("ViewModel 已重置")
