@tool
extends Node

var editor_plugin: EditorPlugin


func ok(data := {}) -> Dictionary:
	return {"ok": true, "data": data}


func fail(code: int, message: String, data := {}) -> Dictionary:
	return {"error": {"code": code, "message": message, "data": data}}


func require_scene_root():
	var root = editor_plugin.get_editor_interface().get_edited_scene_root()
	if root == null:
		return null
	return root


func get_node_by_path(path: String):
	var root = require_scene_root()
	if root == null:
		return null
	if path == "." or path == root.name or path == "/" or path == "":
		return root
	var normalized: String = path
	if normalized.begins_with("/"):
		var root_prefix: String = "/" + String(root.name)
		if normalized == root_prefix:
			return root
		if normalized.begins_with(root_prefix + "/"):
			normalized = normalized.trim_prefix(root_prefix + "/")
	if not root.has_node(normalized):
		return null
	return root.get_node(normalized)


func ensure_parent_dir(path: String) -> void:
	var dir := path.get_base_dir()
	if dir.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))


func get_relative_node_path(node: Node) -> String:
	var root = require_scene_root()
	if root == null or node == null:
		return ""
	if node == root:
		return "."
	return str(root.get_path_to(node))


func serialize_variant(value):
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			return value
		TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_VECTOR3, TYPE_VECTOR3I, TYPE_COLOR, TYPE_RECT2, TYPE_RECT2I:
			return str(value)
		TYPE_NODE_PATH:
			return str(value)
		TYPE_ARRAY:
			var out: Array = []
			for item in value:
				out.append(serialize_variant(item))
			return out
		TYPE_DICTIONARY:
			var out := {}
			for key in value.keys():
				out[str(key)] = serialize_variant(value[key])
			return out
		_:
			return str(value)


func parse_input_value(value):
	if typeof(value) != TYPE_STRING:
		return value
	var text := String(value).strip_edges()
	if text.is_empty():
		return text
	if text == "true":
		return true
	if text == "false":
		return false
	if text.is_valid_int():
		return int(text)
	if text.is_valid_float():
		return float(text)
	if (text.begins_with("{") and text.ends_with("}")) or (text.begins_with("[") and text.ends_with("]")):
		var parsed = JSON.parse_string(text)
		if parsed != null:
			return parsed
	if text.begins_with("Vector2(") or text.begins_with("Vector2i(") or text.begins_with("Vector3(") or text.begins_with("Color("):
		var expr := Expression.new()
		if expr.parse(text, []) == OK:
			return expr.execute([], null, false)
	return value
