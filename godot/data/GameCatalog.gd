extends RefCounted
const PATH = "res://data/first_shift.json"
static func load_catalog() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not d is Dictionary or d.get("schema")!=1:
		push_error("Invalid native game catalog")
		return {}
	if d.areas.size()!=20 or d.models.size()!=17 or d.people.size()!=18 or d.homes.size()!=999:
		push_error("Original catalog counts changed")
		return {}
	for area in d.areas:
		var count=0
		for group in area.groups:
			count+=int(group.capacity)
		if area.groups.size()!=17 or count!=999:
			push_error("Original territory hierarchy changed")
			return {}
	return d
