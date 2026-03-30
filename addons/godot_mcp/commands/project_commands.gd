@tool
extends "res://addons/godot_mcp/commands/base_commands.gd"


func get_commands() -> Dictionary:
	return {
		"get_project_info": Callable(self, "get_project_info"),
		"get_filesystem_tree": Callable(self, "get_filesystem_tree"),
		"search_files": Callable(self, "search_files"),
	}


func get_project_info(_params: Dictionary) -> Dictionary:
	var root = editor_plugin.get_editor_interface().get_edited_scene_root()
	return ok(
		{
			"project_name": ProjectSettings.get_setting("application/config/name", ""),
			"main_scene": ProjectSettings.get_setting("application/run/main_scene", ""),
			"godot_version": Engine.get_version_info(),
			"current_scene": root.scene_file_path if root else "",
			"current_scene_root": root.name if root else "",
		}
	)


func get_filesystem_tree(params: Dictionary) -> Dictionary:
	var root := String(params.get("root", "res://"))
	var max_depth := int(params.get("max_depth", 4))
	var extensions: Array = params.get("extensions", [])
	return ok({"root": root, "entries": _walk(root, 0, max_depth, extensions)})


func search_files(params: Dictionary) -> Dictionary:
	var query := String(params.get("query", "")).to_lower()
	if query.is_empty():
		return fail(-32602, "query is required")
	var matches: Array = []
	for path in _list_files("res://", 0, 8):
		if path.to_lower().contains(query):
			matches.append(path)
	return ok({"matches": matches})


func _walk(path: String, depth: int, max_depth: int, extensions: Array) -> Array:
	if depth > max_depth:
		return []
	var global_path := ProjectSettings.globalize_path(path)
	var dir := DirAccess.open(global_path)
	if dir == null:
		return []
	var items: Array = []
	dir.list_dir_begin()
	while true:
		var name := dir.get_next()
		if name.is_empty():
			break
		if name.begins_with("."):
			continue
		var child_res := path.path_join(name)
		if dir.current_is_dir():
			items.append(
				{
					"type": "dir",
					"path": child_res,
					"children": _walk(child_res, depth + 1, max_depth, extensions),
				}
			)
		else:
			if extensions.is_empty() or extensions.has(child_res.get_extension()):
				items.append({"type": "file", "path": child_res})
	dir.list_dir_end()
	return items


func _list_files(path: String, depth: int, max_depth: int) -> Array:
	if depth > max_depth:
		return []
	var global_path := ProjectSettings.globalize_path(path)
	var dir := DirAccess.open(global_path)
	if dir == null:
		return []
	var items: Array = []
	dir.list_dir_begin()
	while true:
		var name := dir.get_next()
		if name.is_empty():
			break
		if name.begins_with("."):
			continue
		var child_res := path.path_join(name)
		if dir.current_is_dir():
			items.append_array(_list_files(child_res, depth + 1, max_depth))
		else:
			items.append(child_res)
	dir.list_dir_end()
	return items
