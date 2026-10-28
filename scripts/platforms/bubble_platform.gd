@tool
extends StaticBody2D
## Each painted bubble owns its countdown; only a real floor landing starts it.

signal stepped_on(body: CharacterBody2D)
signal popped()
signal disappeared()
signal respawned()

enum Phase { IDLE, COUNTDOWN, POPPING, RESPAWNING }

@export_range(0.0, 60.0, 0.05) var pop_delay: float = 1.0
@export_range(0.0, 60.0, 0.05) var respawn_delay: float = 3.0

# TileMap cells are 16 local pixels, displayed at 0.5 scale in the whitebox.
const VISUAL_BOX: Vector2 = Vector2(16, 16)

var phase: Phase = Phase.IDLE
var elapsed_since_step: float = 0.0
var elapsed_hidden: float = 0.0
var _platform_layer: int
var _platform_mask: int

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	set_physics_process(false)
	_fit_all_animation_frames()
	if Engine.is_editor_hint():
		return
	_platform_layer = collision_layer
	_platform_mask = collision_mask
	animated_sprite.animation_finished.connect(_on_animation_finished)
	animated_sprite.play(&"idle")


func _fit_all_animation_frames() -> void:
	var frames: SpriteFrames = animated_sprite.sprite_frames
	if frames == null:
		return
	var largest: Vector2 = Vector2.ZERO
	for animation_name: StringName in frames.get_animation_names():
		for index: int in range(frames.get_frame_count(animation_name)):
			var texture: Texture2D = frames.get_frame_texture(animation_name, index)
			if texture != null:
				largest = largest.max(texture.get_size())
	if largest.x > 0.0 and largest.y > 0.0:
		var fit: float = minf(VISUAL_BOX.x / largest.x, VISUAL_BOX.y / largest.y)
		# One scale for the entire animation avoids resizing at the pop transition.
		animated_sprite.scale = Vector2(fit, fit)


func on_stepped_on(body: CharacterBody2D) -> bool:
	if Engine.is_editor_hint():
		return false
	if phase != Phase.IDLE or not is_instance_valid(body) or not body.is_on_floor():
		return false
	var upward: Vector2 = body.up_direction.normalized()
	var floor_threshold: float = cos(body.floor_max_angle)
	var supported_by_this_bubble: bool = false
	for index: int in range(body.get_slide_collision_count()):
		var contact: KinematicCollision2D = body.get_slide_collision(index)
		if contact.get_collider() == self and contact.get_normal().dot(upward) >= floor_threshold:
			supported_by_this_bubble = true
			break
	if not supported_by_this_bubble:
		return false
	phase = Phase.COUNTDOWN
	elapsed_since_step = 0.0
	set_physics_process(true)
	stepped_on.emit(body)
	return true


func _physics_process(delta: float) -> void:
	if phase == Phase.RESPAWNING:
		elapsed_hidden += delta
		if elapsed_hidden + 0.000001 >= respawn_delay:
			_respawn()
		return
	if phase != Phase.COUNTDOWN:
		return
	elapsed_since_step += delta
	if elapsed_since_step + 0.000001 >= pop_delay:
		_begin_pop()


func _begin_pop() -> void:
	phase = Phase.POPPING
	set_physics_process(false)
	# This executes in the platform's physics tick, after the countdown.
	collision_layer = 0
	collision_mask = 0
	collision_shape.set_deferred("disabled", true)
	popped.emit()
	if animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation(&"pop"):
		animated_sprite.play(&"pop")
	else:
		_disappear()


func _on_animation_finished() -> void:
	if phase == Phase.POPPING and animated_sprite.animation == &"pop":
		_disappear()


func _disappear() -> void:
	phase = Phase.RESPAWNING
	elapsed_hidden = 0.0
	animated_sprite.hide()
	set_physics_process(true)
	disappeared.emit()


func _respawn() -> void:
	phase = Phase.IDLE
	elapsed_since_step = 0.0
	elapsed_hidden = 0.0
	collision_layer = _platform_layer
	collision_mask = _platform_mask
	collision_shape.set_deferred("disabled", false)
	animated_sprite.show()
	animated_sprite.play(&"idle")
	set_physics_process(false)
	respawned.emit()
