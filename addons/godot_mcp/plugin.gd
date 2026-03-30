@tool
extends EditorPlugin

var _bridge: Node
var _router: Node


func _enter_tree() -> void:
	_router = preload("res://addons/godot_mcp/command_router.gd").new()
	_router.name = "GodotMCPRouter"
	_router.editor_plugin = self
	add_child(_router)

	_bridge = preload("res://addons/godot_mcp/websocket_bridge.gd").new()
	_bridge.name = "GodotMCPBridge"
	_bridge.command_router = _router
	add_child(_bridge)
	_bridge.start()
	print("[GodotMCP] Plugin started")


func _exit_tree() -> void:
	if _bridge:
		_bridge.stop()
		_bridge.queue_free()
	if _router:
		_router.queue_free()
	print("[GodotMCP] Plugin stopped")
