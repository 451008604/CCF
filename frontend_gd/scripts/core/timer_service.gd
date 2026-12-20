class_name TimerService
extends Node

var _next_task_id := 100000
var _tasks: Dictionary = {}

func add_timer(interval: float, repeat: int, callback: Callable, start_delay := -1.0) -> int:
	if interval <= 0.0 or repeat == 0 or not callback.is_valid():
		return -1
	var task_id := _next_task_id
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
	for task_id in _tasks.keys():
		if not _tasks.has(task_id):
			continue
		var task: Dictionary = _tasks[task_id]
		task.remaining -= delta
		if task.remaining > 0.0:
			continue
		task.callback.call()
		task.repeat -= 1
		if task.repeat <= 0:
			_tasks.erase(task_id)
		else:
			task.remaining += task.interval
			_tasks[task_id] = task
