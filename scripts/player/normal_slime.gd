extends CharacterBody2D
## Normal form. Position is the foot anchor, matching the original sprite export.

signal blast_finished(displacement: Vector2, blocked: bool)

const RUN_SPEED := 90.0
const LINE_SPEED := 100.0
const JUMP_SPEED := 148.0
const GRAVITY := 410.0
const FALL_SPEED := 240.0
const SWIM_SPEED := 58.0
const CLIMB_SPEED := 48.0
const COYOTE_SECONDS := 0.10
const JUMP_BUFFER_SECONDS := 0.12
const DISPLAY_SIZE := Vector2(15, 15)
const BLAST_SECONDS := 0.5
const BLAST_RECOVERY_SECONDS := 0.3

@export var controls_enabled: bool = true
@export var one_dimensional_bounds: Vector2 = Vector2(0.0, 320.0)
var dimension: int = 2
var in_water: bool = false
var on_climbable: bool = false

var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _air_jump_available: bool = true
var _floor_state_stale: bool = false
var _drop_timer: float = 0.0
var _landing_timer: float = 0.0
var _clock: float = 0.0
var _climbing: bool = false
var _line_y: float = 0.0
var _world_collision_mask: int = 3
var _blast_elapsed: float = -1.0
var _blast_distance: float = 0.0
var _blast_direction := Vector2.ZERO
var _blast_origin := Vector2.ZERO
var _blast_recovery: float = 0.0
var _blast_animation: StringName = &"right"
var _blast_frames: SpriteFrames
var _blast_sprite: Sprite2D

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
	if is_blast_active():
		_process_blast(delta)
		return
	_update_blast_recovery(delta)
	if dimension == 1:
		var line_direction := Input.get_axis("move_left", "move_right")
		velocity = Vector2(line_direction * LINE_SPEED, 0.0)
		global_position = Vector2(clampf(global_position.x + velocity.x * delta,
			one_dimensional_bounds.x, one_dimensional_bounds.y), _line_y)
		_align_sprite()
		return
	_landing_timer = maxf(0.0, _landing_timer - delta)
	_drop_timer = maxf(0.0, _drop_timer - delta)
	set_collision_mask_value(2, _drop_timer <= 0.0)
	var horizontal := Input.get_axis("move_left", "move_right")
	var vertical := Input.get_axis("move_up", "move_down")
	# TNT uses move_and_collide, which does not refresh move_and_slide's floor flag.
	var was_grounded := is_on_floor() and not _floor_state_stale
	if was_grounded:
		_air_jump_available = true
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
			Glb.play_slime_jump()
	else:
		velocity.y = minf(velocity.y + GRAVITY * delta, FALL_SPEED)
		if _jump_buffer > 0.0 and (_coyote > 0.0 or _air_jump_available):
			# Ground/coyote jumps leave one extra jump for the airborne phase.
			if _coyote <= 0.0:
				_air_jump_available = false
			velocity.y = -JUMP_SPEED
			Glb.play_slime_jump()
			_jump_buffer = 0.0
			_coyote = 0.0

	if not in_water and not _climbing and was_grounded and Input.is_action_just_pressed("move_down"):
		_drop_timer = 0.20
		set_collision_mask_value(2, false)
		_coyote = 0.0
	move_and_slide()
	_floor_state_stale = false
	_notify_landed_platforms()
	_align_sprite()
	if is_on_floor():
		_air_jump_available = true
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
	# Keep the eye-preserving native sample; fit its 16px frame to 15px.
	sprite.scale = DISPLAY_SIZE / Vector2(native.get_width() / sprite.hframes, native.get_height())
	sprite.offset *= 0.5


func _align_sprite() -> void:
	# Only round the visual, leaving movement and collision subpixel-accurate.
	sprite.global_position = global_position.round()
	if is_instance_valid(_blast_sprite):
		_blast_sprite.global_position = global_position.round()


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
	_cancel_blast()
	global_position = feet_position
	_line_y = feet_position.y
	velocity = Vector2.ZERO
	_coyote = 0.0
	_jump_buffer = 0.0
	_air_jump_available = true
	_floor_state_stale = false
	_drop_timer = 0.0
	_landing_timer = 0.0
	_climbing = false
	in_water = false
	on_climbable = false
	if dimension == 2:
		set_collision_mask_value(2, true)
	if is_instance_valid(sprite):
		sprite.frame = 0
		_align_sprite()


func set_dimension(value: int) -> void:
	assert(value == 1 or value == 2, "Normal slime supports dimensions 1 and 2")
	_cancel_blast()
	if dimension == value:
		return
	if value == 1:
		_world_collision_mask = collision_mask
		_line_y = global_position.y
		collision_mask = 0
	else:
		collision_mask = _world_collision_mask
		set_collision_mask_value(2, true)
	dimension = value
	velocity = Vector2.ZERO
	_coyote = 0.0
	_jump_buffer = 0.0
	_air_jump_available = true
	_floor_state_stale = false
	_drop_timer = 0.0
	_climbing = false
	in_water = false
	on_climbable = false
	if is_instance_valid(sprite):
		sprite.visible = dimension == 2
		sprite.frame = 0


func apply_blast(direction: Vector2, distance: float = 80.0) -> void:
	if dimension != 2 or distance <= 0.0:
		return
	_prepare_blast_sprite()
	_blast_direction = direction.normalized() if not direction.is_zero_approx() else Vector2.UP
	_blast_distance = distance
	_blast_origin = global_position
	_blast_elapsed = 0.0
	_floor_state_stale = true
	_blast_recovery = 0.0
	if absf(_blast_direction.x) >= absf(_blast_direction.y):
		_blast_animation = &"right" if _blast_direction.x >= 0.0 else &"left"
	else:
		_blast_animation = &"down" if _blast_direction.y >= 0.0 else &"up"
	velocity = Vector2.ZERO
	_coyote = 0.0
	_jump_buffer = 0.0
	_drop_timer = 0.0
	_climbing = false
	set_collision_mask_value(2, true)
	sprite.hide()
	_blast_sprite.show()
	_set_blast_frame(4)


func is_blast_active() -> bool:
	return _blast_elapsed >= 0.0


func _process_blast(delta: float) -> void:
	# Integrate a fixed distance rather than an impulse that walking or gravity
	# could shorten. Swept collision still stops the body at walls and platforms.
	var before := _blast_elapsed / BLAST_SECONDS
	_blast_elapsed = minf(_blast_elapsed + delta, BLAST_SECONDS)
	var after := _blast_elapsed / BLAST_SECONDS
	var step_distance := _blast_distance * (pow(1.0 - before, 3.0) - pow(1.0 - after, 3.0))
	var collision := move_and_collide(_blast_direction * step_distance)
	velocity = Vector2.ZERO
	_align_sprite()
	_set_blast_frame(clampi(4 + floori(after * 15.0), 4, 18))
	if collision != null or _blast_elapsed >= BLAST_SECONDS:
		_blast_elapsed = -1.0
		_blast_recovery = BLAST_RECOVERY_SECONDS
		_set_blast_frame(19)
		blast_finished.emit(global_position - _blast_origin, collision != null)


func _prepare_blast_sprite() -> void:
	if is_instance_valid(_blast_sprite):
		return
	_blast_frames = load("res://assets/tnt/slime_blast_frames.tres") as SpriteFrames
	_blast_sprite = Sprite2D.new()
	_blast_sprite.name = "BlastPose"
	_blast_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_blast_sprite.centered = false
	_blast_sprite.offset = Vector2(-8, -13)
	_blast_sprite.scale = DISPLAY_SIZE / Vector2(16, 16)
	add_child(_blast_sprite)
	_align_sprite()


func _set_blast_frame(frame_index: int) -> void:
	_blast_sprite.texture = _blast_frames.get_frame_texture(_blast_animation, frame_index)


func _update_blast_recovery(delta: float) -> void:
	if _blast_recovery <= 0.0:
		return
	_blast_recovery = maxf(0.0, _blast_recovery - delta)
	if _blast_recovery <= 0.0:
		_blast_sprite.hide()
		sprite.visible = dimension == 2
	else:
		var progress := 1.0 - _blast_recovery / BLAST_RECOVERY_SECONDS
		_set_blast_frame(clampi(19 + floori(progress * 5.0), 19, 23))


func _cancel_blast() -> void:
	_blast_elapsed = -1.0
	_blast_recovery = 0.0
	if is_instance_valid(_blast_sprite):
		_blast_sprite.hide()
	if is_instance_valid(sprite):
		sprite.visible = dimension == 2
