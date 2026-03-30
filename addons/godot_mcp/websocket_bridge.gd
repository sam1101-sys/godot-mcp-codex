@tool
extends Node

var command_router: Node
var _socket := WebSocketPeer.new()
var _url := ""
var _should_run := false
var _connected := false
var _retry_seconds := 1.0
var _elapsed := 0.0


func _process(delta: float) -> void:
	if not _should_run:
		return

	if _connected:
		_socket.poll()
		var state := _socket.get_ready_state()
		if state == WebSocketPeer.STATE_OPEN:
			while _socket.get_available_packet_count() > 0:
				var payload := _socket.get_packet().get_string_from_utf8()
				_handle_message(payload)
		elif state == WebSocketPeer.STATE_CLOSED:
			_mark_disconnected()
	else:
		_elapsed += delta
		if _elapsed >= _retry_seconds:
			_elapsed = 0.0
			_connect()


func start() -> void:
	set_process(true)
	_should_run = true
	var host := OS.get_environment("GODOT_MCP_HOST")
	if host.is_empty():
		host = "127.0.0.1"
	var port := OS.get_environment("GODOT_MCP_PORT")
	if port.is_empty():
		port = "6505"
	_url = "ws://%s:%s" % [host, port]
	_connect()


func stop() -> void:
	_should_run = false
	if _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_socket.close()
	_connected = false


func _connect() -> void:
	var err := _socket.connect_to_url(_url)
	if err == OK:
		_connected = true
		_retry_seconds = 1.0
		print("[GodotMCP] Connected to %s" % _url)
	else:
		_mark_disconnected()


func _mark_disconnected() -> void:
	if _connected:
		print("[GodotMCP] Disconnected from MCP bridge")
	_connected = false
	_retry_seconds = min(_retry_seconds * 2.0, 30.0)


func _handle_message(text: String) -> void:
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return

	var message: Dictionary = parsed
	var method := String(message.get("method", ""))
	var id = message.get("id")
	if method.is_empty():
		return

	var params = message.get("params", {})
	var result = await command_router.execute(method, params)
	var response := {"jsonrpc": "2.0", "id": id}
	if result.has("error"):
		response["error"] = result["error"]
	else:
		response["result"] = result
	_socket.send_text(JSON.stringify(response))
