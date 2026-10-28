extends Node3D
## Shares the same front-facing slime between the original game's dimensions.
## The character body's origin and feet remain compatible with its level triggers.

const SHEET = preload("res://chapters/world3d/assets/slime/slime_base_sheet.png")
const VOLUME = preload("res://chapters/world3d/scenes/player/slime_3d.tscn")
const PIXEL_SIZE: float = 0.04
const FRAME_SIZE: int = 32
const FOOT_ANCHOR = Vector2(16, 26)
const SOURCE_FRAMES = [0, 3, 4, 5]
const POSE_HALF_WIDTH = [10.0, 10.0, 9.0, 12.0]

var player: CharacterBody3D
var camera: Camera3D
var flat_sprite: AnimatedSprite2D
var volume: Node3D
var old_sprite: AnimatedSprite3D
var textures: Array[Texture2D] = []
var clock: float = 0.0
var landing_time: float = 0.0
var airborne_time: float = 0.0
var was_volume: bool = false
var volume_depth: float = 1.0


func _ready() -> void:
	# The player's @onready references are initialized after this child is ready.
	set_process(false)
	_setup.call_deferred()


func _setup() -> void:
	player = get_parent()
	camera = player.CAM_ROOT.get_node("cam-root-2/Camera3D")
	flat_sprite = player.STICKMAN
	old_sprite = player.get_node("25d_chara")
	player.get_node("man").hide()
	var image := SHEET.get_image()
	for frame_index in SOURCE_FRAMES:
		textures.append(ImageTexture.create_from_image(image.get_region(
			Rect2i(frame_index * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE))))
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	# Keep the old animation names, which the original controller still calls.
	for animation_name in [&"idle", &"side_idle", &"walk", &"side_walk", &"climbing", &"jump"]:
		frames.add_animation(animation_name)
		frames.set_animation_speed(animation_name, 0.0)
		for texture in textures:
			frames.add_frame(animation_name, texture)
	flat_sprite.sprite_frames = frames
	flat_sprite.centered = false
	flat_sprite.offset = -FOOT_ANCHOR
	flat_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	old_sprite.sprite_frames = frames
	old_sprite.hide()
	volume = VOLUME.instantiate()
	add_child(volume)
	was_volume = player.BUDGET >= 2
	set_process(true)
	_process(0.0)


func _process(delta: float) -> void:
	clock += delta
	var grounded := player.is_on_floor()
	if grounded:
		if airborne_time > 0.08:
			landing_time = 0.12
		airborne_time = 0.0
	else:
		airborne_time += delta
	landing_time = maxf(0.0, landing_time - delta)
	var moving: bool = Vector2(player.velocity.x, player.velocity.z).length() > 0.2 and player.CAN_MOVE
	var pose: int = 0
	var squash := Vector2.ONE
	if not grounded and player.BUDGET == 1 and (absf(player.velocity.y) > 0.5 or airborne_time > 0.08):
		pose = 2
	elif landing_time > 0.0:
		pose = 3
	elif moving or player.climbing:
		var bounce := sin(clock * 16.0) * 0.035
		squash = Vector2(1.0 + bounce, 1.0 - bounce)
	elif fmod(clock, 4.2) > 4.08:
		pose = 1

	# Never turn the face away, including while walking in depth or changing views.
	player.get_node("man").hide()
	old_sprite.hide()
	var feet := player.global_position - Vector3.UP * (0.7 if player.BUDGET <= 1 else 1.0)
	var screen_feet := camera.unproject_position(feet)
	var pixel_scale := screen_feet.distance_to(camera.unproject_position(feet + camera.global_basis.y * PIXEL_SIZE))
	flat_sprite.flip_h = false
	flat_sprite.flip_v = false
	flat_sprite.frame = pose
	flat_sprite.position = screen_feet.round()
	flat_sprite.scale = squash * pixel_scale
	# Including landing frames, no opaque pixel may extend past the 0.9-wide box.
	flat_sprite.scale.x = minf(flat_sprite.scale.x, pixel_scale * 0.43 / (PIXEL_SIZE * POSE_HALF_WIDTH[pose]))
	flat_sprite.visible = player.BUDGET <= 1
	if player.BUDGET == 0:
		# The 1D mask is a fixed two-pixel slice at y=325, independent of height.
		# Cross the blue lower body rather than its eye row so the slice stays blue.
		flat_sprite.position.y = 325.0 + 6.0 * pixel_scale
		flat_sprite.scale = Vector2.ONE * pixel_scale
		flat_sprite.scale.x = minf(pixel_scale, pixel_scale * 0.43 / (PIXEL_SIZE * POSE_HALF_WIDTH[pose]))
	var show_volume: bool = player.BUDGET >= 2
	if show_volume and not was_volume:
		volume_depth = 0.08
	volume_depth = lerpf(volume_depth, 1.0, 1.0 - exp(-delta * 12.0))
	was_volume = show_volume
	volume.visible = show_volume
	volume.global_position = feet
	# Turn only around the vertical axis: the body has a real top, sides and depth.
	volume.global_rotation = Vector3(0.0, atan2(camera.global_basis.z.x, camera.global_basis.z.z), 0.0)
	volume.scale = Vector3(1.0, 1.0, volume_depth)
	volume.update_pose(clock, moving or player.climbing, pose == 1, landing_time > 0.0,
		float(player.HUE_SHADER.get_shader_parameter("hue_shift")))
