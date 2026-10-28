extends Node2D
## Session inventory and terrain-aware placement. TNT never applies damage.

signal inventory_changed(unlocked: bool, selected: StringName)
signal placement_failed(message: String)
signal terrain_blast(origin: Vector2, radius: float)

const CHARGE = preload("res://scenes/items/tnt_charge.tscn")
const BLAST_DISTANCE := 10.0 * 8.0
const BOMB_HALF_EXTENTS := Vector2(8.0, 8.0)

@export var player_path: NodePath
var unlocked := false
var selected: StringName = &""
var fuse_paused := false
@onready var player: CharacterBody2D = get_node(player_path)


func acquire_tnt() -> void:
	if unlocked:
		return
	unlocked = true
	select(&"tnt")


func select(ability: StringName) -> void:
	selected = &"tnt" if unlocked and ability == &"tnt" else &""
	inventory_changed.emit(unlocked, selected)


func try_place() -> Node2D:
	if not unlocked or selected != &"tnt" or fuse_paused or not player.controls_enabled:
		return null
	var center := player.global_position - Vector2(0, BOMB_HALF_EXTENTS.y)
	var shape := RectangleShape2D.new()
	shape.size = BOMB_HALF_EXTENTS * 2.0
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0, center)
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	# Touching an edge is valid; reject actual penetration without shrinking the box.
	var contacts: PackedVector2Array = get_world_2d().direct_space_state.collide_shape(query, 16)
	for index in range(0, contacts.size(), 2):
		if contacts[index].distance_squared_to(contacts[index + 1]) > 0.000001:
			placement_failed.emit("这里放不下 TNT，离墙远一点再试")
			return null
	var charge := CHARGE.instantiate() as Node2D
	add_child(charge)
	# Keep the larger collider grounded without moving the visible blast origin.
	var collision := charge.get_node("CollisionShape2D") as CollisionShape2D
	charge.global_position = center - collision.position
	charge.exploded.connect(_on_exploded)
	return charge


func _on_exploded(origin: Vector2, radius: float) -> void:
	# Open breakable terrain before calculating the player's unobstructed launch.
	# Terrain is affected even when the player has moved outside the blast radius.
	terrain_blast.emit(origin, radius)
	var center: Vector2 = player.get_node("CollisionShape2D").global_position
	var away := center - origin
	if away.length() > radius:
		return
	# Solid terrain shields the player. The ray excludes the player layer.
	var ray := PhysicsRayQueryParameters2D.create(origin, center, 1)
	if away.length_squared() > 0.01 and not get_world_2d().direct_space_state.intersect_ray(ray).is_empty():
		return
	player.apply_blast(Vector2.UP if away.length() < 0.75 else away.normalized(), BLAST_DISTANCE)


func set_fuse_paused(paused: bool) -> void:
	fuse_paused = paused
	for charge: Node in get_children():
		charge.set_fuse_paused(paused)


func clear_charges() -> void:
	for charge: Node in get_children():
		remove_child(charge)
		charge.queue_free()
