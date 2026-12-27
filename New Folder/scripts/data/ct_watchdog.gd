extends Node

const LIMIT_MS := 10000

var _thread := Thread.new()
var _beat := 0
var _paused := false
var _stop := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_beat = Time.get_ticks_msec()
	_thread.start(_watch)


func _process(_d: float) -> void:
	_beat = Time.get_ticks_msec()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_paused = true
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_beat = Time.get_ticks_msec()
		_paused = false


func _watch() -> void:
	var stuck := 0
	while not _stop:
		OS.delay_msec(500)
		stuck = stuck + 1 if not _paused and Time.get_ticks_msec() - _beat > LIMIT_MS else 0
		if stuck >= 2:
			OS.kill(OS.get_process_id())


func _exit_tree() -> void:
	_stop = true
	if _thread.is_started():
		_thread.wait_to_finish()
