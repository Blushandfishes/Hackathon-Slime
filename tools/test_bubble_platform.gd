extends SceneTree
## Real CharacterBody2D landings, one-way passage, independent clocks and removal.

const PLAYER_SCENE: String = "res://scenes/player/normal_slime.tscn"
var _bubble_scene: String = "res://scenes/platforms/blue_water_bubble.tscn"
var _tileset_path: String = ""
var _report_path: String = "res://docs/bubble_behavior_validation.json"
var _source_id: int = 6000
var _world_frame_size: Vector2 = Vector2.ZERO
var _errors: Array[String] = []
var _checks: int = 0
var _events: Dictionary = {}
var _arena: Node2D

class PassageProbe extends CharacterBody2D:
	var constant_velocity: Vector2 = Vector2.ZERO
	var target: Node
	var accepted_notifications: int = 0
	func _physics_process(_delta: float) -> void:
		velocity = constant_velocity
		move_and_slide()
		# A deliberately broad notification proves the platform validates contact.
		if is_instance_valid(target) and target.call("on_stepped_on", self):
			accepted_notifications += 1


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_errors.append(message)
		push_error(message)


func _track(bubble: Node, key: String) -> void:
	_events[key] = {"step_frame": -1, "pop_frame": -1, "step_count": 0, "pop_count": 0}
	bubble.connect("stepped_on", func(_body: CharacterBody2D) -> void:
		_events[key]["step_frame"] = Engine.get_physics_frames()
		_events[key]["step_count"] += 1)
	bubble.connect("popped", func() -> void:
		_events[key]["pop_frame"] = Engine.get_physics_frames()
		_events[key]["pop_count"] += 1)


func _new_bubble(position: Vector2, key: String) -> StaticBody2D:
	var bubble: StaticBody2D = (load(_bubble_scene) as PackedScene).instantiate() as StaticBody2D
	bubble.position = position
	bubble.scale = Vector2(0.5, 0.5)
	_arena.add_child(bubble)
	_track(bubble, key)
	return bubble


func _new_player(position: Vector2) -> CharacterBody2D:
	var player: CharacterBody2D = (load(PLAYER_SCENE) as PackedScene).instantiate() as CharacterBody2D
	player.position = position
	_arena.add_child(player)
	return player


func _new_probe(position: Vector2, movement: Vector2, bubble: Node) -> PassageProbe:
	var probe: PassageProbe = PassageProbe.new()
	probe.position = position
	probe.collision_layer = 4
	probe.collision_mask = 2
	probe.constant_velocity = movement
	probe.target = bubble
	var collision: CollisionShape2D = CollisionShape2D.new()
	var rectangle: RectangleShape2D = RectangleShape2D.new()
	rectangle.size = Vector2(8, 8)
	collision.shape = rectangle
	collision.position.y = -4
	probe.add_child(collision)
	_arena.add_child(probe)
	return probe


func _run() -> void:
	if "--slowdevelopment" in OS.get_cmdline_user_args():
		_bubble_scene = "res://scenes/platforms/slowdevelopment_bubble.tscn"
		_report_path = "res://docs/slowdevelopment_bubble_behavior_validation.json"
		_source_id = 6001
	var whitebox: Node = (load("res://scenes/levels/whitebox_test1.tscn") as PackedScene).instantiate()
	_tileset_path = (whitebox.get_node("30_OneWay_单向平台") as TileMapLayer).tile_set.resource_path
	whitebox.free()
	if not ResourceLoader.exists(_bubble_scene) or not ResourceLoader.exists(PLAYER_SCENE) or not ResourceLoader.exists(_tileset_path):
		_check(false, "Bubble, player and active TileSet resources are available")
		_finish()
		return
	Engine.physics_ticks_per_second = 60
	_arena = Node2D.new()
	_arena.name = "BubblePhysicsTests"
	root.add_child(_arena)
	# Use the real painted SceneCollection tile for the primary landing test.
	var layer: TileMapLayer = TileMapLayer.new()
	layer.tile_set = load(_tileset_path) as TileSet
	layer.scale = Vector2(0.5, 0.5)
	layer.set_cell(Vector2i.ZERO, _source_id, Vector2i.ZERO, 0)
	_arena.add_child(layer)
	layer.update_internals()
	await process_frame
	await physics_frame
	await process_frame
	var primary: StaticBody2D
	for child: Node in layer.get_children():
		if child is StaticBody2D and child.has_method("on_stepped_on"):
			primary = child as StaticBody2D
	_check(primary != null, "SceneCollection painting creates a live bubble platform")
	if primary == null:
		_finish()
		return
	var sprite: AnimatedSprite2D = primary.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var texture: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if texture != null:
		_world_frame_size = texture.get_size() * sprite.global_scale.abs()
	_check(_world_frame_size.x <= 8.00001 and _world_frame_size.y <= 8.00001, "Painted bubble's complete frame fits within 8x8 world pixels")
	_track(primary, "primary")
	var primary_player: CharacterBody2D = _new_player(primary.global_position + Vector2(0, -35))
	var leaving: StaticBody2D = _new_bubble(Vector2(100, 0), "leaving")
	var leaving_player: CharacterBody2D = _new_player(Vector2(100, -35))
	var later: StaticBody2D = _new_bubble(Vector2(200, 0), "later")
	var below: StaticBody2D = _new_bubble(Vector2(400, 0), "below")
	var side: StaticBody2D = _new_bubble(Vector2(500, 0), "side")
	var untouched: StaticBody2D = _new_bubble(Vector2(700, 0), "untouched")
	var below_probe: PassageProbe = _new_probe(Vector2(400, 10), Vector2(0, -35), below)
	var side_probe: PassageProbe = _new_probe(Vector2(480, 0), Vector2(35, 0), side)
	var left_after_landing: bool = false
	var late_player_spawned: bool = false
	var support_checked: bool = false
	var pop_checked: bool = false
	var first_step: int = -1
	var start_frame: int = Engine.get_physics_frames()
	while Engine.get_physics_frames() - start_frame < 310:
		await physics_frame
		var now: int = Engine.get_physics_frames()
		if first_step < 0 and int(_events["primary"]["step_frame"]) >= 0:
			first_step = int(_events["primary"]["step_frame"])
		if not left_after_landing and int(_events["leaving"]["step_frame"]) >= 0 and now - int(_events["leaving"]["step_frame"]) >= 30:
			leaving_player.position.x += 40
			left_after_landing = true
		if first_step >= 0 and not late_player_spawned and now - first_step >= 48:
			_new_player(Vector2(200, -35))
			late_player_spawned = true
		if first_step >= 0 and not support_checked and now - first_step >= 90:
			_check(is_instance_valid(primary), "Bubble remains for at least 1.5 seconds after landing")
			if is_instance_valid(primary):
				_check(int(primary.get("phase")) == 1 and primary.collision_layer == 2, "Bubble still supports the player before the two-second deadline")
				_check(primary_player.is_on_floor(), "Real slime rests on the one-way bubble surface")
			support_checked = true
		if first_step >= 0 and not pop_checked and int(_events["primary"]["pop_frame"]) >= 0:
			_check(is_instance_valid(primary) and primary.collision_layer == 0, "At pop start the platform no longer supports bodies")
			if is_instance_valid(primary):
				_check(int(primary.get("phase")) == 2 and (primary.get_node("AnimatedSprite2D") as AnimatedSprite2D).animation == &"pop", "At two seconds the supplied pop animation begins")
			pop_checked = true
	await process_frame
	_check(first_step >= 0 and support_checked and pop_checked, "A real landing exercised countdown and pop states")
	for key: String in ["primary", "leaving", "later"]:
		var event: Dictionary = _events[key]
		_check(int(event["step_count"]) == 1 and int(event["pop_count"]) == 1, "%s triggers and pops exactly once" % key)
		var frames_to_pop: int = int(event["pop_frame"]) - int(event["step_frame"])
		_check(frames_to_pop >= 119 and frames_to_pop <= 122, "%s pops two seconds after its own first landing (%d physics frames)" % [key, frames_to_pop])
	_check(left_after_landing and not is_instance_valid(leaving), "Leaving the bubble does not cancel or restart its countdown")
	_check(int(_events["later"]["step_frame"]) > int(_events["primary"]["pop_frame"]) - 60 and int(_events["later"]["pop_frame"]) > int(_events["primary"]["pop_frame"]) + 45, "Separate bubble instances keep independent countdowns")
	_check(not is_instance_valid(primary) and not is_instance_valid(later), "Bubble instances are removed after the complete explosion animation")
	_check(is_instance_valid(below) and int(below.get("phase")) == 0 and below_probe.accepted_notifications == 0, "Passing upward from below never starts the countdown")
	_check(below_probe.global_position.y < -12, "The below probe really passes through the platform")
	_check(is_instance_valid(side) and int(side.get("phase")) == 0 and side_probe.accepted_notifications == 0, "A real side passage never starts the countdown")
	_check(side_probe.global_position.x > 510, "The side probe really passes through the bubble's horizontal span")
	_check(is_instance_valid(untouched) and int(untouched.get("phase")) == 0, "Unstepped bubbles remain intact beyond two seconds")
	layer.update_internals()
	for index: int in range(4):
		await process_frame
		await physics_frame
	var live_bubble_children: int = 0
	for child: Node in layer.get_children():
		if child.has_method("on_stepped_on"):
			live_bubble_children += 1
	_check(live_bubble_children == 0, "A popped painted tile does not immediately respawn after an internal update")
	_finish()


func _finish() -> void:
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "bubble_scene": _bubble_scene, "source_id": _source_id, "world_frame_size": [_world_frame_size.x, _world_frame_size.y], "checks": _checks, "errors": _errors, "events": _events, "physics_hz": Engine.physics_ticks_per_second, "uses_real_normal_slime_landings": true, "uses_painted_scene_collection_tile": true}
	var file: FileAccess = FileAccess.open(_report_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	if is_instance_valid(_arena):
		_arena.queue_free()
	print("Bubble behavior: %s (%d checks, %d errors)" % [report["status"], _checks, _errors.size()])
	quit(0 if _errors.is_empty() else 1)
