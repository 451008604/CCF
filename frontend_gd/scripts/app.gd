extends Node

const EventBusScript = preload("res://scripts/core/event_bus.gd")
const LoggerScript = preload("res://scripts/core/logger.gd")
const StorageScript = preload("res://scripts/core/storage.gd")
const ResourceScript = preload("res://scripts/core/resource_service.gd")
const BundleScript = preload("res://scripts/core/bundle_service.gd")
const CryptoScript = preload("res://scripts/core/crypto_service.gd")
const AudioScript = preload("res://scripts/core/audio_service.gd")
const TimerScript = preload("res://scripts/core/timer_service.gd")
const LanguageScript = preload("res://scripts/core/language_service.gd")
const ConfigScript = preload("res://scripts/core/config.gd")
const MiniSdkScript = preload("res://scripts/core/mini_sdk.gd")
const UiScript = preload("res://scripts/core/ui_service.gd")
const DataManagerScript = preload("res://scripts/model/data_manager.gd")
const VMServiceScript = preload("res://scripts/core/mvvm/vm_service.gd")

var log: LogService
var event_bus: EventBus
var storage: StorageService
var resource: ResourceService
var bundle: BundleService
var crypto = CryptoService
var audio: AudioService
var timer: TimerService
var language: LanguageService
var config: ConfigService
var mini_sdk: MiniSdk
var ui: UIService
var data: DataManager
var vm: VMService

# 这些别名对应原 Core 的常用字段，方便后续迁移业务脚本。
var event: EventBus
var res: ResourceService

func _ready() -> void:
	# 统一创建服务，保证主场景加载前所有全局依赖已经存在。
	log = LoggerScript.new()
	storage = StorageScript.new()
	resource = ResourceScript.new()
	add_child(resource)
	bundle = BundleScript.new()
	crypto = CryptoScript
	event_bus = EventBusScript.new()
	add_child(event_bus)
	event = event_bus
	res = resource

	audio = AudioScript.new()
	add_child(audio)
	timer = TimerScript.new()
	add_child(timer)
	language = LanguageScript.new()
	config = ConfigScript.new()
	mini_sdk = MiniSdkScript.new()
	ui = UiScript.new()
	vm = VMServiceScript.new()
	data = DataManagerScript.new()
	add_child(data)
	language.initialize()
	log.info("CCF Frontend GD 服务已启动")
