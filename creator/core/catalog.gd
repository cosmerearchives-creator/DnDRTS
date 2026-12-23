extends RefCounted

const Storage = preload("res://creator/core/storage.gd")
var packs := {}
var issues := []

func reload(folder: String):
	packs.clear()
	issues.clear()
	var pending := {}
	for source in ["res://creator/content", folder]:
		if not DirAccess.dir_exists_absolute(source):
			continue
		for filename in DirAccess.get_files_at(source):
			if not filename.ends_with(".json"):
				continue
			var pack := Storage.read(source.path_join(filename))
			var reason := validate(pack)
			if reason:
				issues.append(filename + " · " + reason)
			elif pending.has(pack.id):
				issues.append("Duplicate pack · " + pack.id)
			else:
				pending[pack.id] = pack
	while pending.size():
		var before := pending.size()
		for key in pending.keys():
			if pending[key].requires.all(func(dep): return packs.has(dep)):
				packs[key] = pending[key]
				pending.erase(key)
		if before == pending.size():
			for key in pending:
				issues.append("Missing or circular dependency · " + key + " → " + str(pending[key].requires))
			break

static func valid_id(value) -> bool:
	if not value is String or value.is_empty():
		return false
	for part in value.split("."):
		if part.is_empty() or not ("_" + part).is_valid_identifier():
			return false
	return true

static func validate(pack: Dictionary) -> String:
	if pack.get("schema") != 1 or not valid_id(pack.get("id")):
		return "Invalid schema or identifier"
	if not pack.get("name") is String or pack.name.strip_edges().is_empty():
		return "Missing name"
	var revision = pack.get("version")
	if not (revision is int or revision is float) or revision < 1 or revision != int(revision):
		return "Invalid version"
	if not pack.get("requires") is Array:
		return "Missing dependencies list"
	for dep in pack.requires:
		if not valid_id(dep):
			return "Invalid dependency"
	var seen := {}
	for group in ["stages", "entries"]:
		if not pack.get(group) is Array:
			return "Invalid " + group
		for item in pack[group]:
			if not item is Dictionary or not valid_id(item.get("id")) or seen.has(item.id):
				return "Invalid or duplicate identifier in " + group
			if not item.get("name") is String or item.name.strip_edges().is_empty():
				return "Missing name in " + group
			if group == "entries" and not valid_id(item.get("kind")):
				return "Missing entry kind"
			seen[item.id] = true
	return ""
