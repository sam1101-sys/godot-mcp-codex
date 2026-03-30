@tool
extends "res://addons/godot_mcp/commands/base_commands.gd"


func get_commands() -> Dictionary:
	return {
		"open_scene": Callable(self, "open_scene"),
		"save_scene": Callable(self, "save_scene"),
		"create_scene": Callable(self, "create_scene"),
		"get_scene_tree": Callable(self, "get_scene_tree"),
		"play_scene": Callable(self, "play_scene"),
		"stop_scene": Callable(self, "stop_scene"),
	}


func open_scene(params: Dictionary) -> Dictionary:
	var path := String(params.get("path", ""))
	if path.is_empty():
		return fail(-32602, "path is required")
	editor_plugin.get_editor_interface().open_scene_from_path(path)
	return ok({"path": path})


func save_scene(_params: Dictionary) -> Dictionary:
	var err := editor_plugin.get_editor_interface().save_scene()
	if err != OK:
		return fail(err, "Unable to save current scene")
	var root = editor_plugin.get_editor_interface().get_edited_scene_root()
	return ok({"path": root.scene_file_path if root else ""})


func create_scene(params: Dictionary) -> Dictionary:
	var path := String(params.get("path", ""))
	var root_type := String(params.get("root_type", "Node2D"))
	var root_name := String(params.get("root_name", "Root"))
	if path.is_empty():
		return fail(-32602, "path is required")
	if not ClassDB.class_exists(root_type):
		return fail(-32602, "Unknown node type", {"root_type": root_type})
	var root = ClassDB.instantiate(root_type)
	root.name = root_name
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		return fail(err, "Failed to pack scene")
	ensure_parent_dir(path)
	err = ResourceSaver.save(packed, path)
	if err != OK:
		return fail(err, "Failed to save scene", {"path": path})
	editor_plugin.get_editor_interface().open_scene_from_path(path)
	return ok({"path": path, "root_type": root_type, "root_name": root_name})


func get_scene_tree(_params: Dictionary) -> Dictionary:
	var root = require_scene_root()
	if root == null:
		return fail(-32000, "No edited scene is open")
	return ok({"tree": _serialize_tree(root)})


func play_scene(_params: Dictionary) -> Dictionary:
	editor_plugin.get_editor_interface().play_current_scene()
	return ok({"running": true})


func stop_scene(_params: Dictionary) -> Dictionary:
	editor_plugin.get_editor_interface().stop_playing_scene()
	return ok({"running": false})


func _serialize_tree(node: Node) -> Dictionary:
	var children: Array = []
	for child in node.get_children():
		if child is Node:
			children.append(_serialize_tree(child))
	return {
		"name": node.name,
		"type": node.get_class(),
		"path": get_relative_node_path(node),
		"children": children,
	}
