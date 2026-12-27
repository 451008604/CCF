class_name TimerService
extends Node

var _next_task_id: int = 100000
var _tasks: Dictionary = {}

func add_timer(interval: float, repeat: int, callback: Callable, start_delay: float = -1.0) -> int:
	if interval <= 0.0 or repeat == 0 or not callback.is_valid():
		return -1
	var task_id: int = _next_task_id
	_next_task_id += 1
	_tasks[task_id] = {
		"interval": interval,
		"remaining": interval if start_delay < 0.0 else start_delay,
		"repeat": repeat,
		"callback": callback,
	}
	return task_id

func remove_timer(task_id: int) -> void:
	_tasks.erase(task_id)

func _process(delta: float) -> void:
	for task_id: Variant in _tasks.keys():
		if not _tasks.has(task_id):
			continue
		var task: Dictionary = _tasks[task_id]
		var remaining: float = float(task["remaining"]) - delta
		task["remaining"] = remaining
		if remaining > 0.0:
			continue
		var callback: Variant = task.get("callback")
		if not (callback is Callable) or not (callback as Callable).is_valid():
			_tasks.erase(task_id)
			continue
		(callback as Callable).call()
		if not _tasks.has(task_id):
			continue
		var repeat_count: int = int(task["repeat"])
		if repeat_count > 0:
			repeat_count -= 1
			task["repeat"] = repeat_count
			if repeat_count <= 0:
				_tasks.erase(task_id)
				continue
		task["remaining"] = float(task["remaining"]) + float(task["interval"])
		_tasks[task_id] = task
