extends RefCounted
static var data: Dictionary = {}
static func title(code: String, lang: String) -> String:
	if data.is_empty():
		data = JSON.parse_string(FileAccess.get_file_as_string("res://hs.json"))
	var i := code.to_int()
	var names: Array = data[lang]
	return names[i - 1] if i >= 1 and i <= names.size() and names[i - 1] != "" else "HS %s" % code
