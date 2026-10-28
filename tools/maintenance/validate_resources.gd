extends SceneTree
## Load every project resource and script to verify folder migrations in Godot.

var _paths: Array[String] = []
var _errors: Array[String] = []
var _counts: Dictionary = {"scenes": 0, "resources": 0, "scripts": 0}


func _initialize() -> void:
	call_deferred("_run")


func _collect(path: String) -> void:
	var directory: DirAccess = DirAccess.open(path)
	if directory == null:
		_errors.append("Cannot open directory: " + path)
		return
	if FileAccess.file_exists(path.path_join(".gdignore")):
		return
	for child: String in directory.get_directories():
		_collect(path.path_join(child))
	for file: String in directory.get_files():
		if file.get_extension() in ["tscn", "tres", "gd"]:
			_paths.append(path.path_join(file))


func _run() -> void:
	for folder: String in ["res://assets", "res://scenes", "res://scripts", "res://tools"]:
		_collect(folder)
	_paths.sort()
	for path: String in _paths:
		var resource: Resource = load(path)
		if resource == null:
			_errors.append("Resource does not load: " + path)
			continue
		match path.get_extension():
			"tscn":
				_counts["scenes"] += 1
				var scene: Node = (resource as PackedScene).instantiate()
				if scene == null:
					_errors.append("Scene does not instantiate: " + path)
				else:
					scene.free()
			"tres":
				_counts["resources"] += 1
			"gd":
				_counts["scripts"] += 1
				if not (resource as Script).can_instantiate():
					_errors.append("Script cannot instantiate: " + path)
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "counts": _counts, "errors": _errors}
	var output: FileAccess = FileAccess.open("res://docs/resource_load_validation.json", FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "\t") + "\n")
	output.close()
	print(JSON.stringify(report))
	quit(0 if _errors.is_empty() else 1)
