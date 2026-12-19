extends Node
## Startet den kleinen Swift-Helper (helper/pudding-desktop) und liest seine JSON-Zeilen:
## Fensterkanten, aktive App, Pausen-Erinnerung. Ohne Helper läuft Pudding einfach nur am Boden.

signal message(msg: Dictionary)

var _pid := -1
var _stdio: FileAccess
var _buffer := PackedByteArray()


func start(helper: String, args: PackedStringArray) -> bool:
	if not FileAccess.file_exists(helper):
		push_warning("Desktop-Helper fehlt (%s), Pudding läuft nur am Boden. ./start.sh baut ihn." % helper)
		return false
	var info := OS.execute_with_pipe(helper, args, false)
	if info.is_empty():
		push_warning("Desktop-Helper ließ sich nicht starten: %s" % helper)
		return false
	_pid = int(info["pid"])
	_stdio = info["stdio"]
	return true


func _process(_delta: float) -> void:
	if _stdio == null:
		return
	var chunk := _stdio.get_buffer(65536)
	if chunk.is_empty():
		return
	_buffer.append_array(chunk)
	while true:
		var nl := _buffer.find(10)
		if nl < 0:
			break
		var line := _buffer.slice(0, nl).get_string_from_utf8()
		_buffer = _buffer.slice(nl + 1)
		var data = JSON.parse_string(line)
		if data is Dictionary:
			message.emit(data)


func stop() -> void:
	if _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1


func _exit_tree() -> void:
	stop()
