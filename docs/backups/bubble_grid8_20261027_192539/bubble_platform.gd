extends StaticBody2D
## Each painted bubble owns its countdown; only a real floor landing starts it.

signal stepped_on(body: CharacterBody2D)
signal popped()

enum Phase { IDLE, COUNTDOWN, POPPING }

@export_range(0.0, 60.0, 0.05) var pop_delay: float = 2.0
@export_range(0.01, 4.0, 0.01) var pop_visual_scale_multiplier: float = 1.0

var phase: Phase = Phase.IDLE
var elapsed_since_step: float = 0.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	set_physics_process(false)
	animated_sprite.animation_finished.connect(_on_animation_finished)
	animated_sprite.play(&"idle")


func on_stepped_on(body: CharacterBody2D) -> bool:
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
		animated_sprite.scale *= pop_visual_scale_multiplier
		animated_sprite.play(&"pop")
	else:
		queue_free()


func _on_animation_finished() -> void:
	if phase == Phase.POPPING and animated_sprite.animation == &"pop":
		queue_free()
