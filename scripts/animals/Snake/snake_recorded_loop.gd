extends RefCounted
## Close a recorded head route with real grid moves, then validate the full body.

const DIRECTIONS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT, Vector2i.UP]
const SEARCH_LIMIT := 5000


static func build(recorded: Array[Vector2i], body: Array[Vector2i], room: Rect2i, is_wall: Callable) -> Dictionary:
	var result := {"path": [], "index": 0, "errors": [], "repaired": false}
	if recorded.is_empty() or body.is_empty() or recorded.back() != body[0]:
		result["errors"].append("Recorded route must end at the current snake head.")
		return result
	var route: Array[Vector2i] = recorded.duplicate()
	var candidate := _try_static(route, body, room, is_wall)
	if not candidate.is_empty():
		result.merge(candidate, true)
		return result
	var repaired := _remove_short_loops(route, body.size())
	if repaired != route:
		route = repaired
		result["repaired"] = true
		candidate = _try_static(route, body, room, is_wall)
		if not candidate.is_empty():
			result.merge(candidate, true)
			return result
	candidate = _search_body_states(route, body, room, is_wall)
	if not candidate.is_empty():
		result.merge(candidate, true)
		return result
	result["errors"].append("No safe closed route was found within the room and search limit.")
	return result


static func _try_static(route: Array[Vector2i], body: Array[Vector2i], room: Rect2i, is_wall: Callable) -> Dictionary:
	for avoid_history: bool in [true, false]:
		var connector := _find_connector(route, body, room, is_wall, avoid_history)
		if connector.is_empty():
			continue
		var candidate := _combine(route, connector)
		if _safe_cycle(candidate["path"], int(candidate["index"]), body, room, is_wall):
			return candidate
	return {}


static func _find_connector(route: Array[Vector2i], body: Array[Vector2i], room: Rect2i, is_wall: Callable, avoid_history: bool) -> Array[Vector2i]:
	var start: Vector2i = body[0]
	var goal: Vector2i = route[0]
	var blocked: Dictionary = {}
	for cell: Vector2i in body:
		blocked[cell] = true
	if avoid_history:
		for cell: Vector2i in route:
			blocked[cell] = true
	blocked.erase(start)
	blocked.erase(goal)
	var queue: Array[Vector2i] = [start]
	var parents: Dictionary = {start: start}
	var cursor := 0
	while cursor < queue.size():
		var cell := queue[cursor]
		cursor += 1
		if cell == goal:
			var path: Array[Vector2i] = [goal]
			while path.back() != start:
				path.append(parents[path.back()])
			path.reverse()
			return path
		for direction: Vector2i in DIRECTIONS:
			var next := cell + direction
			if not room.has_point(next) or blocked.has(next) or parents.has(next) or bool(is_wall.call(next)):
				continue
			parents[next] = cell
			queue.append(next)
	return []


static func _combine(route: Array[Vector2i], connector: Array[Vector2i]) -> Dictionary:
	var path: Array[Vector2i] = route.duplicate()
	var index := path.size() - 1
	if connector.size() == 1 and path.size() > 1 and path.front() == path.back():
		path.pop_back()
		index = 0
	else:
		# The connector includes both endpoints; the cycle's start is not repeated.
		for i: int in range(1, connector.size() - 1):
			path.append(connector[i])
	return {"path": path, "index": index}


static func _safe_cycle(path: Array[Vector2i], index: int, initial: Array[Vector2i], room: Rect2i, is_wall: Callable) -> bool:
	if path.size() < maxi(initial.size(), 2) or index < 0 or index >= path.size() or path[index] != initial[0]:
		return false
	var body: Array[Vector2i] = initial.duplicate()
	for step: int in range(path.size() * 2):
		index = (index + 1) % path.size()
		var next := path[index]
		var delta := next - body[0]
		if absi(delta.x) + absi(delta.y) != 1 or not room.has_point(next) or bool(is_wall.call(next)):
			return false
		for i: int in range(body.size() - 1):
			if body[i] == next:
				return false
		body.push_front(next)
		body.pop_back()
	return true


static func _remove_short_loops(original: Array[Vector2i], length: int) -> Array[Vector2i]:
	var route: Array[Vector2i] = original.duplicate()
	var changed := true
	while changed:
		changed = false
		var last: Dictionary = {}
		for i: int in range(route.size()):
			var cell := route[i]
			if last.has(cell) and i - int(last[cell]) < length:
				var first: int = int(last[cell])
				for remove_index: int in range(i, first, -1):
					route.remove_at(remove_index)
				changed = true
				break
			last[cell] = i
	return route


static func _search_body_states(route: Array[Vector2i], initial: Array[Vector2i], room: Rect2i, is_wall: Callable) -> Dictionary:
	var states: Array[Dictionary] = [{"body": initial.duplicate(), "parent": -1}]
	var visited: Dictionary = {var_to_str(initial): true}
	var cursor := 0
	while cursor < states.size() and cursor < SEARCH_LIMIT:
		var state := states[cursor]
		var body: Array[Vector2i] = state["body"]
		if cursor > 0 and body[0] == route[0]:
			var connector: Array[Vector2i] = []
			var parent_index := cursor
			while parent_index >= 0:
				connector.append(states[parent_index]["body"][0])
				parent_index = int(states[parent_index]["parent"])
			connector.reverse()
			var candidate := _combine(route, connector)
			if _safe_cycle(candidate["path"], int(candidate["index"]), initial, room, is_wall):
				return candidate
		for direction: Vector2i in DIRECTIONS:
			if states.size() >= SEARCH_LIMIT:
				break
			var next := body[0] + direction
			if not room.has_point(next) or bool(is_wall.call(next)):
				continue
			var occupied := false
			for i: int in range(body.size() - 1):
				if body[i] == next:
					occupied = true
					break
			if occupied:
				continue
			var moved: Array[Vector2i] = body.duplicate()
			moved.push_front(next)
			moved.pop_back()
			var signature := var_to_str(moved)
			if visited.has(signature):
				continue
			visited[signature] = true
			states.append({"body": moved, "parent": cursor})
		cursor += 1
	return {}
