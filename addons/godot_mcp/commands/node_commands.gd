@tool
extends "res://addons/godot_mcp/commands/base_commands.gd"


func get_commands() -> Dictionary:
	return {
		"add_node": Callable(self, "add_node"),
		"delete_node": Callable(self, "delete_node"),
		"rename_node": Callable(self, "rename_node"),
		"update_property": Callable(self, "update_property"),
		"get_node_properties": Callable(self, "get_node_properties"),
	}


func add_node(params: Dictionary) -> Dictionary:
	var parent_path := String(params.get("parent_path", ""))
	var node_type := String(params.get("node_type", ""))
	var node_name := String(params.get("node_name", ""))
	var properties: Dictionary = params.get("properties", {})
	if parent_path.is_empty() or node_type.is_empty() or node_name.is_empty():
		return fail(-32602, "parent_path, node_type, and node_name are required")
	var parent = get_node_by_path(parent_path)
	if parent == null:
		return fail(-32000, "Parent node not found", {"parent_path": parent_path})
	if not ClassDB.class_exists(node_type):
		return fail(-32602, "Unknown node type", {"node_type": node_type})
	var node = ClassDB.instantiate(node_type)
	node.name = node_name
	parent.add_child(node)
	node.owner = require_scene_root()
	for key in properties.keys():
		node.set(key, parse_input_value(properties[key]))
	return ok({"node_path": get_relative_node_path(node), "node_type": node_type})


func delete_node(params: Dictionary) -> Dictionary:
	var node_path := String(params.get("node_path", ""))
	var node = get_node_by_path(node_path)
	if node == null:
		return fail(-32000, "Node not found", {"node_path": node_path})
	if node == require_scene_root():
		return fail(-32000, "Deleting the scene root is not supported")
	node.queue_free()
	return ok({"deleted": node_path})


func rename_node(params: Dictionary) -> Dictionary:
	var node_path := String(params.get("node_path", ""))
	var new_name := String(params.get("new_name", ""))
	var node = get_node_by_path(node_path)
	if node == null:
		return fail(-32000, "Node not found", {"node_path": node_path})
	node.name = new_name
	return ok({"node_path": get_relative_node_path(node), "new_name": new_name})


func update_property(params: Dictionary) -> Dictionary:
	var node_path := String(params.get("node_path", ""))
	var property := String(params.get("property", ""))
	var value = params.get("value")
	var node = get_node_by_path(node_path)
	if node == null:
		return fail(-32000, "Node not found", {"node_path": node_path})
	node.set(property, parse_input_value(value))
	return ok({"node_path": node_path, "property": property, "value": serialize_variant(node.get(property))})


func get_node_properties(params: Dictionary) -> Dictionary:
	var node_path := String(params.get("node_path", ""))
	var node = get_node_by_path(node_path)
	if node == null:
		return fail(-32000, "Node not found", {"node_path": node_path})
	var props := {}
	for property in node.get_property_list():
		var usage := int(property.get("usage", 0))
		if usage & PROPERTY_USAGE_STORAGE:
			var name := String(property["name"])
			props[name] = serialize_variant(node.get(name))
	return ok({"node_path": node_path, "properties": props})
