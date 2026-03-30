@tool
extends "res://addons/godot_mcp/commands/base_commands.gd"


func get_commands() -> Dictionary:
	return {
		"list_scripts": Callable(self, "list_scripts"),
		"read_script": Callable(self, "read_script"),
		"create_script": Callable(self, "create_script"),
		"edit_script": Callable(self, "edit_script"),
		"attach_script": Callable(self, "attach_script"),
	}


func list_scripts(_params: Dictionary) -> Dictionary:
	var items: Array = []
	_collect_scripts("res://", 0, 8, items)
	return ok({"scripts": items})


func read_script(params: Dictionary) -> Dictionary:
	var path := String(params.get("path", ""))
	if path.is_empty():
		return fail(-32602, "path is required")
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return fail(FileAccess.get_open_error(), "Unable to open script", {"path": path})
	return ok({"path": path, "content": file.get_as_text()})


func create_script(params: Dictionary) -> Dictionary:
	var path := String(params.get("path", ""))
	if path.is_empty():
		return fail(-32602, "path is required")
	var base_type := String(params.get("base_type", "Node"))
	var script_class_name := String(params.get("class_name", ""))
	var body := String(params.get("body", ""))
	if body.is_empty():
		body = "extends %s\n\nfunc _ready() -> void:\n\tpass\n" % base_type
		if not script_class_name.is_empty():
			body = "class_name %s\n%s" % [script_class_name, body]
	ensure_parent_dir(path)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return fail(FileAccess.get_open_error(), "Unable to create script", {"path": path})
	file.store_string(body)
	return ok({"path": path})


func edit_script(params: Dictionary) -> Dictionary:
	var path := String(params.get("path", ""))
	var find_text := String(params.get("find", ""))
	var replace_text := String(params.get("replace", ""))
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return fail(FileAccess.get_open_error(), "Unable to open script", {"path": path})
	var content := file.get_as_text()
	if not content.contains(find_text):
		return fail(-32000, "Search text not found", {"path": path})
	content = content.replace(find_text, replace_text)
	file = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return fail(FileAccess.get_open_error(), "Unable to update script", {"path": path})
	file.store_string(content)
	return ok({"path": path})


func attach_script(params: Dictionary) -> Dictionary:
	var node_path := String(params.get("node_path", ""))
	var script_path := String(params.get("script_path", ""))
	var node = get_node_by_path(node_path)
	if node == null:
		return fail(-32000, "Node not found", {"node_path": node_path})
	var script = load(script_path)
	if script == null:
		return fail(-32000, "Script resource not found", {"script_path": script_path})
	node.set_script(script)
	return ok({"node_path": node_path, "script_path": script_path})


func _collect_scripts(path: String, depth: int, max_depth: int, output: Array) -> void:
	if depth > max_depth:
		return
	var dir := DirAccess.open(ProjectSettings.globalize_path(path))
	if dir == null:
		return
	dir.list_dir_begin()
	while true:
		var name := dir.get_next()
		if name.is_empty():
			break
		if name.begins_with("."):
			continue
		var child := path.path_join(name)
		if dir.current_is_dir():
			_collect_scripts(child, depth + 1, max_depth, output)
		elif child.get_extension() == "gd":
			output.append(child)
	dir.list_dir_end()
