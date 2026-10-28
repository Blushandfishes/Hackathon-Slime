extends Node3D
## F6 opens the editable prefab showcase. There is no game HUD in this scene.

@onready var camera: Camera3D = $Camera3D
var yaw: float = deg_to_rad(24.0)
var elevation: float = deg_to_rad(28.0)
var orbiting: bool = false
var ramp_enabled: bool = false
const TARGET := Vector3(0.0, 2.0, -0.5)

func _ready() -> void:
	_apply_camera()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			orbiting = event.pressed
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.size = maxf(12.0, camera.size - 1.0)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.size = minf(40.0, camera.size + 1.0)
	elif event is InputEventMouseMotion and orbiting:
		yaw -= event.relative.x * 0.006
		elevation = clampf(elevation + event.relative.y * 0.005, 0.05, 1.25)
		_apply_camera()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				yaw = 0.0
				elevation = 0.0
				_apply_camera()
			KEY_2:
				yaw = deg_to_rad(24.0)
				elevation = deg_to_rad(28.0)
				_apply_camera()
			KEY_3:
				ramp_enabled = not ramp_enabled
				if ramp_enabled:
					$Modules/ClimbBlock.activate_stair()
				else:
					$Modules/ClimbBlock.deactivate_stair()

func _apply_camera() -> void:
	camera.position = TARGET + Vector3(sin(yaw) * cos(elevation), sin(elevation), cos(yaw) * cos(elevation)) * 40.0
	camera.look_at(TARGET, Vector3.UP)
