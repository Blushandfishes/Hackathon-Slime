extends SceneTree
## Real slime contacts exercise one-second pop and three-second hidden recovery.

const PLAYER: String = "res://scenes/player/normal_slime.tscn"
var _id: int = 6000
var _scene_path: String = "res://scenes/platforms/blue_water_bubble.tscn"
var _report_path: String = "res://docs/bubble_behavior_validation.json"
var _arena: Node2D
var _events: Dictionary = {}
var _errors: Array[String] = []
var _checks: int = 0

class PassageProbe extends CharacterBody2D:
	var movement: Vector2
	var target: Node
	var accepted: int = 0
	func _physics_process(_delta: float) -> void:
		velocity = movement
		move_and_slide()
		if target.call("on_stepped_on", self):
			accepted += 1


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, message: String) -> void:
	_checks += 1
	if not value:
		_errors.append(message)
		push_error(message)


func _track(bubble: Node, key: String) -> void:
	_events[key] = {"step":[], "pop":[], "hidden":[], "return":[]}
	bubble.connect("stepped_on",func(_body: CharacterBody2D) -> void: _events[key]["step"].append(Engine.get_physics_frames()))
	bubble.connect("popped",func() -> void: _events[key]["pop"].append(Engine.get_physics_frames()))
	bubble.connect("disappeared",func() -> void: _events[key]["hidden"].append(Engine.get_physics_frames()))
	bubble.connect("respawned",func() -> void: _events[key]["return"].append(Engine.get_physics_frames()))


func _bubble(position: Vector2, key: String) -> StaticBody2D:
	var body: StaticBody2D = (load(_scene_path) as PackedScene).instantiate() as StaticBody2D
	body.position = position
	body.scale = Vector2(0.5,0.5)
	_arena.add_child(body)
	_track(body,key)
	return body


func _player(position: Vector2) -> CharacterBody2D:
	var body: CharacterBody2D = (load(PLAYER) as PackedScene).instantiate() as CharacterBody2D
	body.position = position
	_arena.add_child(body)
	return body


func _probe(position: Vector2, movement: Vector2, target: Node) -> PassageProbe:
	var body: PassageProbe = PassageProbe.new()
	body.position = position
	body.movement = movement
	body.target = target
	body.collision_layer = 4
	body.collision_mask = 2
	var collision: CollisionShape2D = CollisionShape2D.new()
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(8,8)
	collision.shape = shape
	collision.position.y = -4
	body.add_child(collision)
	_arena.add_child(body)
	return body


func _run() -> void:
	if "--slowdevelopment" in OS.get_cmdline_user_args():
		_id = 6001
		_scene_path = "res://scenes/platforms/slowdevelopment_bubble.tscn"
		_report_path = "res://docs/slowdevelopment_bubble_behavior_validation.json"
	Engine.physics_ticks_per_second = 60
	var main: Node = (load("res://scenes/levels/main/main_levels.tscn") as PackedScene).instantiate()
	var palette: TileSet = (main.get_node("35_Bubbles_泡泡") as TileMapLayer).tile_set
	main.free()
	_arena = Node2D.new()
	root.add_child(_arena)
	var layer: TileMapLayer = TileMapLayer.new()
	layer.tile_set = palette
	layer.scale = Vector2(0.5,0.5)
	layer.set_cell(Vector2i.ZERO,_id,Vector2i.ZERO,0)
	_arena.add_child(layer)
	layer.update_internals()
	await process_frame
	await physics_frame
	await process_frame
	var primary: StaticBody2D
	for child: Node in layer.get_children():
		if child is StaticBody2D:
			primary = child as StaticBody2D
	_check(primary != null,"Painting an actual scene tile creates the selected bubble")
	if primary == null:
		_finish()
		return
	_track(primary,"primary")
	var slime: CharacterBody2D = _player(primary.global_position+Vector2(0,-35))
	_bubble(Vector2(100,0),"later")
	var below: StaticBody2D = _bubble(Vector2(200,0),"below")
	var side: StaticBody2D = _bubble(Vector2(300,0),"side")
	var untouched: StaticBody2D = _bubble(Vector2(400,0),"untouched")
	var below_probe: PassageProbe = _probe(Vector2(200,10),Vector2(0,-35),below)
	var side_probe: PassageProbe = _probe(Vector2(280,0),Vector2(35,0),side)
	var supported: bool = false
	var late_spawned: bool = false
	var pop_checked: bool = false
	var hidden_checked: bool = false
	var return_checked: bool = false
	var second_player: bool = false
	var start: int = Engine.get_physics_frames()
	while Engine.get_physics_frames()-start < 450:
		await physics_frame
		var now: int = Engine.get_physics_frames()
		var event: Dictionary = _events["primary"]
		if not event["step"].is_empty():
			var elapsed: int = now-int(event["step"][0])
			if elapsed >= 30 and not supported:
				_check(primary.get("phase") == 1 and primary.collision_layer == 2 and slime.is_on_floor(),"The bubble supports a real slime during its one-second countdown")
				slime.position.x += 40
				supported = true
			if elapsed >= 36 and not late_spawned:
				_player(Vector2(100,-35))
				late_spawned = true
		if not event["pop"].is_empty() and not pop_checked:
			_check(primary.collision_layer == 0 and primary.get("phase") == 2,"At pop start the platform immediately stops supporting the player")
			_check((primary.get_node("AnimatedSprite2D") as AnimatedSprite2D).animation == &"pop","The original burst animation plays before hiding")
			pop_checked = true
		if not event["hidden"].is_empty() and now-int(event["hidden"][0]) >= 120 and not hidden_checked:
			_check(primary.get("phase") == 3 and primary.collision_layer == 0 and not (primary.get_node("AnimatedSprite2D") as AnimatedSprite2D).visible,"After two hidden seconds the bubble remains absent and non-solid")
			hidden_checked = true
		if not event["return"].is_empty() and now-int(event["return"][0]) >= 2 and not return_checked:
			_check(primary.get("phase") == 0 and primary.collision_layer == 2,"The same painted bubble returns idle with its collision restored")
			_check(not (primary.get_node("CollisionShape2D") as CollisionShape2D).disabled and (primary.get_node("AnimatedSprite2D") as AnimatedSprite2D).visible,"Respawn restores both visible artwork and the top surface")
			return_checked = true
		if return_checked and not second_player:
			_player(primary.global_position+Vector2(0,-35))
			second_player = true
	var primary_events: Dictionary = _events["primary"]
	_check(supported and pop_checked and hidden_checked and return_checked,"Real landings exercised the complete lifecycle")
	_check(primary_events["step"].size() == 2 and primary_events["pop"].size() == 2,"A recovered bubble can be stepped on and burst a second time")
	for key: String in ["primary","later"]:
		var event: Dictionary = _events[key]
		_check(not event["step"].is_empty() and not event["pop"].is_empty() and not event["hidden"].is_empty() and not event["return"].is_empty(),"%s completed an independent full cycle" % key)
		if event["return"].is_empty() or event["pop"].is_empty():
			continue
		var to_pop: int = int(event["pop"][0])-int(event["step"][0])
		var to_return: int = int(event["return"][0])-int(event["hidden"][0])
		_check(absi(to_pop-60) <= 2,"%s bursts one second after landing (%d frames)" % [key,to_pop])
		_check(absi(to_return-180) <= 2,"%s returns three seconds after disappearing (%d frames)" % [key,to_return])
		_check(int(event["hidden"][0])-int(event["pop"][0]) >= 27,"%s completes its supplied pop animation" % key)
	_check(not _events["later"]["pop"].is_empty() and int(_events["later"]["pop"][0]) > int(primary_events["pop"][0])+20,"Different bubbles maintain independent timers")
	_check(below_probe.accepted == 0 and below_probe.position.y < -12 and below.get("phase") == 0,"Passing upward never triggers the bubble")
	_check(side_probe.accepted == 0 and side_probe.position.x > 310 and side.get("phase") == 0,"Side contact never triggers the bubble")
	_check(untouched.get("phase") == 0,"Unstepped bubbles stay intact")
	layer.update_internals()
	await process_frame
	_check(layer.get_child_count() == 1,"Recovery reuses the painted instance without creating duplicates")
	_finish()


func _finish() -> void:
	var report: Dictionary = {"status":"passed" if _errors.is_empty() else "failed", "source_id":_id,"checks":_checks,"errors":_errors,"events":_events,"pop_delay":1.0,"hidden_respawn_delay":3.0,"uses_real_slime_landings":true,"uses_painted_scene_tile":true}
	var file: FileAccess = FileAccess.open(_report_path,FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t")+"\n")
	file.close()
	if is_instance_valid(_arena):
		_arena.queue_free()
	print("Bubble cycle: %s (%d checks)" % [report["status"],_checks])
	quit(0 if _errors.is_empty() else 1)
