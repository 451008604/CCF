class_name PathParser
extends RefCounted

static func split_resource_path(resource_path: String) -> Dictionary:
	var parts := resource_path.split("/", false)
	if parts.is_empty():
		return {"bundle_name": "", "path": ""}
	return {"bundle_name": parts[0], "path": "/".join(parts.slice(1))}
