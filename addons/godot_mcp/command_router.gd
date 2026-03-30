@tool
extends Node

var editor_plugin: EditorPlugin
var _handlers: Dictionary = {}


func _ready() -> void:
	_register(preload("res://addons/godot_mcp/commands/project_commands.gd").new())
	_register(preload("res://addons/godot_mcp/commands/scene_commands.gd").new())
	_register(preload("res://addons/godot_mcp/commands/node_commands.gd").new())
	_register(preload("res://addons/godot_mcp/commands/script_commands.gd").new())
	_register(preload("res://addons/godot_mcp/commands/editor_commands.gd").new())


func execute(method: String, params: Dictionary) -> Dictionary:
	if not _handlers.has(method):
		return {
			"error": {
				"code": -32601,
				"message": "Unknown command: %s" % method,
				"data": {"available_commands": _handlers.keys()},
			}
		}

	var callable: Callable = _handlers[method]
	return await callable.call(params)


func _register(node: Node) -> void:
	node.editor_plugin = editor_plugin
	add_child(node)
	var commands: Dictionary = node.get_commands()
	for key in commands.keys():
		_handlers[key] = commands[key]
