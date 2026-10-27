extends CharacterBody2D
## Normal form. Position is the foot anchor, matching the original sprite export.

const RUN_SPEED := 90.0
const JUMP_SPEED := 148.0
const GRAVITY := 410.0
const FALL_SPEED := 240.0
const SWIM_SPEED := 58.0
const CLIMB_SPEED := 48.0
const COYOTE_SECONDS := 0.10
const JUMP_BUFFER_SECONDS := 0.12

@export var controls_enabled: bool = true
var in_water: bool = false
var on_climbable: bool = false

var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _drop_timer: float = 0.0
var _landing_timer: float = 0.0
var _clock: float = 0.0
var _climbing: bool = false

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	_prepare_native_sprite()
	# Standalone scene: supply defaults without overwriting a host game's inputs.
	var bindings := {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"jump": [KEY_W, KEY_UP, KEY_SPACE],
	}
	for action: String in bindings:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
	_align_sprite()


func _physics_process(delta: float) -> void:
	_align_sprite()
	if not controls_enabled:
		velocity = Vector2.ZERO
		return
	_clock += delta
	_landing_timer = maxf(0.0, _landing_timer - delta)
	_drop_timer = maxf(0.0, _drop_timer - delta)
	set_collision_mask_value(2, _drop_timer <= 0.0)
	var horizontal := Input.get_axis("move_left", "move_right")
	var vertical := Input.get_axis("move_up", "move_down")
	var was_grounded := is_on_floor()
	_coyote = COYOTE_SECONDS if was_grounded else maxf(0.0, _coyote - delta)
	_jump_buffer = JUMP_BUFFER_SECONDS if Input.is_action_just_pressed("jump") else maxf(0.0, _jump_buffer - delta)
	if not on_climbable:
		_climbing = false
	elif not is_zero_approx(vertical):
		_climbing = true

	var speed := SWIM_SPEED if in_water else RUN_SPEED
	velocity.x = move_toward(velocity.x, horizontal * speed, (950.0 if was_grounded else 620.0) * delta)
	if _climbing:
		velocity.y = vertical * CLIMB_SPEED
		_jump_buffer = 0.0
	elif in_water:
		# A little buoyancy keeps the normal form afloat; W/S steer through water.
		velocity.y = move_toward(velocity.y, vertical * SWIM_SPEED - 9.0, 190.0 * delta)
		if _jump_buffer > 0.0 and vertical <= 0.0:
			velocity.y = -84.0
			_jump_buffer = 0.0
	else:
		velocity.y = minf(velocity.y + GRAVITY * delta, FALL_SPEED)
		if _jump_buffer > 0.0 and _coyote > 0.0:
			velocity.y = -JUMP_SPEED
			_jump_buffer = 0.0
			_coyote = 0.0

	if not in_water and not _climbing and was_grounded and Input.is_action_just_pressed("move_down"):
		_drop_timer = 0.20
		set_collision_mask_value(2, false)
		_coyote = 0.0
	move_and_slide()
	_notify_landed_platforms()
	_align_sprite()
	if is_on_floor() and not was_grounded:
		_landing_timer = 0.11
	_update_pose()


func _notify_landed_platforms() -> void:
	if not is_on_floor():
		return
	var upward: Vector2 = up_direction.normalized()
	var floor_threshold: float = cos(floor_max_angle)
	for index: int in range(get_slide_collision_count()):
		var contact: KinematicCollision2D = get_slide_collision(index)
		if contact.get_normal().dot(upward) < floor_threshold:
			continue
		var platform: Object = contact.get_collider()
		if platform != null and platform.has_method("on_stepped_on"):
			platform.call("on_stepped_on", self)


func _prepare_native_sprite() -> void:
	# Sample the original half-size art once on a fixed grid. Runtime GPU
	# minification can drop one eye; odd texels also preserve the blink lines.
	var source := sprite.texture.get_image()
	var native := Image.create(source.get_width() / 2, source.get_height() / 2, false, Image.FORMAT_RGBA8)
	for y in range(native.get_height()):
		for x in range(native.get_width()):
			native.set_pixel(x, y, source.get_pixel(x * 2 + 1, y * 2 + 1))
	sprite.texture = ImageTexture.create_from_image(native)
	sprite.scale = Vector2.ONE
	sprite.offset *= 0.5


func _align_sprite() -> void:
	# Only round the visual, leaving movement and collision subpixel-accurate.
	sprite.global_position = global_position.round()


func _update_pose() -> void:
	# All active poses face the viewer. Movement must not offset the eyes.
	if _landing_timer > 0.0:
		sprite.frame = 5
	elif not is_on_floor() and not in_water and not _climbing:
		sprite.frame = 4
	elif fmod(_clock, 4.7) > 4.56:
		sprite.frame = 3
	else:
		sprite.frame = 0


func respawn(feet_position: Vector2) -> void:
	global_position = feet_position
	velocity = Vector2.ZERO
	_coyote = 0.0
	_jump_buffer = 0.0
	_drop_timer = 0.0
	_landing_timer = 0.0
	_climbing = false
	in_water = false
	on_climbable = false
	set_collision_mask_value(2, true)
	if is_instance_valid(sprite):
		sprite.frame = 0
		_align_sprite()
