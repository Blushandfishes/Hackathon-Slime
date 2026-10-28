extends CharacterBody3D

@onready var CAM_ROOT: Node3D = get_parent().get_node("cam-root-1")
@onready var UI: CanvasLayer = CAM_ROOT.get_node("cam-root-2/Camera3D/UI")
var HUE_SHADER: ShaderMaterial
@onready var STICKMAN: AnimatedSprite2D = UI.get_node("25d_character")

const SPEED = 7.5
# A 3-unit block needs clearance above its top, including discrete physics steps.
# Set the launch velocity directly: the old move_toward only applied half of it.
const JUMP_POWER = 13.5
const COYOTE_TIME = 0.12
const JUMP_BUFFER_TIME = 0.12
const DIMENSION_CLEARANCE = preload("res://chapters/world3d/scripts/dimension_clearance.gd")

var BUDGET: = 3
var CAN_MOVE: = true
var budget_cooldown: = false
var budget_goin_up: = false
var CAN_SWITCH: = true
var CAN_SWITCH_DOWN: = true
var CAN_SWITCH_UP: = true
var DEFAULT_HP: int = 1
var hp: int = 1
var safe_spot: Vector3 = Vector3.ZERO


var walking_3d: bool = false

var last_move_was_side: bool = false
var climbing: bool = false

var coyote_time: float = 0
var jump_buffer: float = 0

func _ready() -> void :
	CAM_ROOT.get_node("cam-root-2/Camera3D/HUE_SHIFT/ColorRect").material = CAM_ROOT.get_node("cam-root-2/Camera3D/HUE_SHIFT/ColorRect").material.duplicate()
	HUE_SHADER = CAM_ROOT.get_node("cam-root-2/Camera3D/HUE_SHIFT/ColorRect").material
	if Glb.preview_mode:
		UI.get_node("black_rect").modulate.a = 0.0
	else:
		create_tween().tween_property(UI.get_node("black_rect"), "modulate:a", 0, 1.5)
	toggle_shadows()

func toggle_shadows() -> void :
	if !Glb.SHADOWS: get_parent().get_node("sun").shadow_enabled = false
	elif BUDGET > 1: get_parent().get_node("sun").shadow_enabled = true

func _input(event: InputEvent) -> void :

	if !budget_cooldown and CAN_MOVE and !climbing and CAN_SWITCH:
		if event.is_action_pressed("budget-down") and BUDGET != 0 and (is_on_floor() or BUDGET == 1) and CAN_SWITCH_DOWN:

			if BUDGET == 2 and len($"2d_block_area".get_overlapping_areas()) > 0:
				budget_cooldown = true
				Glb.play_sfx("wrong.mp3")
				UI.get_node("t1/t2/t3/icon_left").self_modulate = Color.RED
				create_tween().tween_property(UI.get_node("t1/t2/t3/icon_left"), "self_modulate", Color.WHITE, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
				UI.get_node("t1/t2/t3/warning").modulate.a = 1
				create_tween().tween_property(UI.get_node("t1/t2/t3/warning"), "modulate:a", 0, 0.25).set_delay(0.5)
				await get_tree().create_timer(0.75, false).timeout
				budget_cooldown = false
				return

			BUDGET -= 1
			budget_goin_up = false
			budget_cooldown = true
			change_budget()
			UI.get_node("t1/t2/t3/icon_left").position.x = 21
			create_tween().tween_property(UI.get_node("t1/t2/t3/icon_left"), "position:x", 36, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			UI.get_node("t1/t2/t3/icon_left").self_modulate.a = 0.5
			UI.get_node("t1/t2/t3/icon_right").self_modulate.a = 0.5
			await get_tree().create_timer(0.5, false).timeout
			UI.get_node("t1/t2/t3/icon_left").self_modulate.a = 1
			UI.get_node("t1/t2/t3/icon_right").self_modulate.a = 1
			budget_cooldown = false

		if event.is_action_pressed("budget-up") and BUDGET != 3 and (is_on_floor() or BUDGET < 2) and CAN_SWITCH_UP:
			if BUDGET == 1 and not DIMENSION_CLEARANCE.can_expand(self):
				Glb.play_sfx("wrong.mp3")
				UI.get_node("t1/t2/t3/icon_right").self_modulate = Color.RED
				create_tween().tween_property(UI.get_node("t1/t2/t3/icon_right"), "self_modulate", Color.WHITE, 0.4)
				return
			BUDGET += 1
			budget_goin_up = true
			budget_cooldown = true
			change_budget()
			UI.get_node("t1/t2/t3/icon_right").position.x = 131
			create_tween().tween_property(UI.get_node("t1/t2/t3/icon_right"), "position:x", 116, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			UI.get_node("t1/t2/t3/icon_left").self_modulate.a = 0.5
			UI.get_node("t1/t2/t3/icon_right").self_modulate.a = 0.5
			await get_tree().create_timer(0.5, false).timeout
			UI.get_node("t1/t2/t3/icon_left").self_modulate.a = 1
			UI.get_node("t1/t2/t3/icon_right").self_modulate.a = 1
			budget_cooldown = false

func change_budget() -> void :
	jump_buffer = 0
	var tween = create_tween()
	Glb.play_sfx("perspective.mp3")

	UI.get_node("t1/t2/t3/icon_icon").frame = BUDGET
	UI.get_node("t1/t2/t3/icon_icon").scale = Vector2(0.7, 0.7)
	create_tween().tween_property(UI.get_node("t1/t2/t3/icon_icon"), "scale", Vector2(0.5, 0.5), 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

	if BUDGET == 3:
		tween.tween_property(HUE_SHADER, "shader_parameter/hue_shift", 0, 1)
		UI.get_node("t1/t2/t3/icon_right").modulate.a = 0
		$man.rotation_degrees.y = 0
		STICKMAN.play("idle")
		CAN_MOVE = false
		$"25d_chara".visible = false
		$man / Cube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		create_tween().tween_property(CAM_ROOT, "rotation_degrees:y", 45, 0.4).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
		await get_tree().create_timer(0.4, false).timeout
		get_tree().call_group("stair_block", "deactivate_stair")
		$CollisionShape3D.set_deferred("disabled", false)
		CAN_MOVE = true

	if BUDGET == 2:
		tween.tween_property(HUE_SHADER, "shader_parameter/hue_shift", 0, 1)
		if !budget_goin_up:
			UI.get_node("t1/t2/t3/icon_right").modulate.a = 1
			CAN_MOVE = false
			create_tween().tween_property(CAM_ROOT, "position", position, 0.4).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
			create_tween().tween_property($man, "rotation_degrees:y", 0, 0.4).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
			create_tween().tween_property(CAM_ROOT, "rotation_degrees:y", 0, 0.4).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
			await get_tree().create_timer(0.4, false).timeout
			last_move_was_side = false
			$"25d_chara".visible = true
			$man / Cube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			get_tree().call_group("stair_block", "activate_stair")
			CAN_MOVE = true

		else:
			CAN_MOVE = false
			if Glb.SHADOWS:
				get_parent().get_node("sun").shadow_enabled = true
			floor_snap_length = 1
			STICKMAN.visible = false
			STICKMAN.position = Vector2(576, 324)
			$"25d_chara".scale.y = 0.9
			$"25d_chara".visible = true
			create_tween().tween_property($"25d_chara", "scale:y", 1.26, 0.4)
			create_tween().tween_property(CAM_ROOT.get_node("cam-root-2"), "rotation_degrees:x", -45, 0.55).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_BACK)
			create_tween().tween_property(CAM_ROOT, "position", position + Vector3(0, 0.3, 0), 0.4).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
			$CollisionShape2D.set_deferred("disabled", true)
			$CollisionShape3D.set_deferred("disabled", false)
			get_tree().call_group("2d_background", "background_activate")
			# Change the origin together with the shape: both shapes now share the same feet.
			position.y += 0.3
			velocity = Vector3.ZERO
			await get_tree().create_timer(0.4, false).timeout
			get_tree().call_group("stair_block", "activate_stair")
			CAN_MOVE = true

	if BUDGET == 1:
		tween.tween_property(HUE_SHADER, "shader_parameter/hue_shift", 0, 1)
		if !budget_goin_up:
			CAN_MOVE = false
			floor_snap_length = 0.08
			get_tree().call_group("2d_background", "background_deactivate")
			$CollisionShape2D.set_deferred("disabled", false)
			$CollisionShape3D.set_deferred("disabled", true)
			create_tween().tween_property($"25d_chara", "scale:y", 0.9, 0.4)
			create_tween().tween_property(CAM_ROOT.get_node("cam-root-2"), "rotation_degrees:x", 0, 0.55).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)
			create_tween().tween_property(CAM_ROOT, "position", Vector3(position.x, (position.y - 0.3) / 3, position.z), 0.4).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
			create_tween().tween_property(STICKMAN, "position", Vector2(576, 324 - (position.y - 0.3) * 28.9), 0.4).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
			position.y -= 0.3
			velocity = Vector3.ZERO
			await get_tree().create_timer(0.4, false).timeout
			STICKMAN.visible = true
			STICKMAN.play("idle")
			$"25d_chara".visible = false
			$"25d_chara".scale.y = 1.26
			get_parent().get_node("sun").shadow_enabled = false
			CAN_MOVE = true

		else:
			UI.get_node("t1/t2/t3/icon_left").modulate.a = 1
			create_tween().tween_property(UI.get_node("1d_top"), "position:y", -322, 0.2)
			create_tween().tween_property(UI.get_node("1d_bottom"), "position:y", 648, 0.2)

	if BUDGET == 0:
		tween.tween_property(HUE_SHADER, "shader_parameter/hue_shift", 0, 1)
		UI.get_node("t1/t2/t3/icon_left").modulate.a = 0
		create_tween().tween_property(UI.get_node("1d_top"), "position:y", 0, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)
		create_tween().tween_property(UI.get_node("1d_bottom"), "position:y", 326, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)

func _physics_process(delta: float) -> void :
	jump_buffer = maxf(0, jump_buffer - delta)
	if BUDGET == 1 and CAN_MOVE:
		if Input.is_action_just_pressed("world3d_up") or Input.is_action_just_pressed("slime_jump"):
			jump_buffer = JUMP_BUFFER_TIME
	else:
		jump_buffer = 0

	if CAN_MOVE:
		match BUDGET:
			3:
				CAM_ROOT.position = lerp(CAM_ROOT.position, position, 0.15)
			2:
				CAM_ROOT.position = position
			0, 1:
				CAM_ROOT.position.x = lerp(CAM_ROOT.position.x, position.x, 0.15)
				CAM_ROOT.position.y = position.y / 3
				STICKMAN.position.x = 576 + (position.x - CAM_ROOT.position.x) * 50
				STICKMAN.position.y = roundf((324 - position.y * 28.9) * 2) / 2

	if not is_on_floor():
		velocity += get_gravity() * delta * 2
		if BUDGET == 1:
			coyote_time += delta

	if BUDGET > 1:
		var input_dir: = Input.get_vector("world3d_left", "world3d_right", "world3d_up", "world3d_down")
		var direction: = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

		if BUDGET == 2:
			if !$"25d_raycast_down".is_colliding() and direction.z > 0: direction.z = 0
			if !$"25d_raycast_up".is_colliding() and direction.z < 0: direction.z = 0
			if !$"25d_raycast_left".is_colliding() and direction.x < 0: direction.x = 0
			if !$"25d_raycast_right".is_colliding() and direction.x > 0: direction.x = 0

		if BUDGET == 3:
			direction = direction.rotated(Vector3.UP, PI / 4)

			var flat_dir = direction
			flat_dir.y = 0
			if flat_dir.length() > 0.01:
				if !walking_3d:
					walking_3d = true
					make_3d_footstep()
					if CAN_MOVE:
						$man / AnimationPlayer.play("walk")
				if CAN_MOVE:
					var target_angle = atan2(flat_dir.x, flat_dir.z)
					$man.rotation.y = lerp_angle($man.rotation.y, target_angle, 0.2)
					$man.rotation_degrees.y = wrapf($man.rotation_degrees.y, 0, 360)
			else:
				walking_3d = false

		if direction:
			velocity.x = move_toward(velocity.x, direction.x * SPEED, SPEED / 2.0)
			velocity.z = move_toward(velocity.z, direction.z * SPEED, SPEED / 2.0)
			if BUDGET == 2 and !climbing:
				if abs(velocity.x) > abs(velocity.z):
					last_move_was_side = true
					if CAN_MOVE:
						$"25d_chara".play("side_walk")
					$man.rotation_degrees.y = 90
				else:
					last_move_was_side = false
					if CAN_MOVE:
						$"25d_chara".play("walk")
					$man.rotation_degrees.y = 0

			if BUDGET == 3 and !is_on_floor():
				velocity.x = 0
				velocity.z = 0
		else:
			velocity.x = move_toward(velocity.x, 0, SPEED / 2.0)
			velocity.z = move_toward(velocity.z, 0, SPEED / 2.0)
			if BUDGET == 2 and !climbing:
				$"25d_chara".play("side_idle" if last_move_was_side else "idle")

		if BUDGET == 2 and CAN_MOVE:
			if climbing:
				STICKMAN.visible = true
				$"25d_chara".visible = false
				STICKMAN.play("climbing")
			else:
				STICKMAN.visible = false
				$"25d_chara".visible = true

	else:
		var input_dir: = Input.get_axis("world3d_left", "world3d_right")
		STICKMAN.play("walk" if input_dir != 0 else "idle")

		velocity.x = move_toward(velocity.x, SPEED * input_dir, SPEED / 2.0)
		velocity.z = 0

		if is_on_floor():
			coyote_time = 0
		elif coyote_time > 0.03:
			STICKMAN.play("jump")
		if coyote_time < COYOTE_TIME and jump_buffer > 0 and BUDGET == 1 and CAN_MOVE:
			Glb.play_sfx("jump.wav")
			velocity.y = JUMP_POWER
			jump_buffer = 0
			coyote_time = 1

	if CAN_MOVE:
		move_and_slide()

var num_of_steps: int = 0
func _player_walk_anim_finished(_anim_name: StringName) -> void :
	if walking_3d and CAN_MOVE:
		if is_on_floor():
			$man / AnimationPlayer.play("walk")
			Glb.play_sfx("step%s.mp3" % (num_of_steps % 2))
			num_of_steps += 1
			make_3d_footstep()
		else:
			await get_tree().create_timer(0.2, false).timeout
			_player_walk_anim_finished("")

func make_3d_footstep() -> void :
	if !Glb.SHADOWS or !is_on_floor(): return

	var f: Node3D = $man / footsteps.duplicate()
	f.position = $man / footsteps.global_position
	f.rotation = $man / footsteps.global_rotation
	add_sibling(f)

	create_tween().tween_property(f, "position:y", -1.6, 4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE).set_delay(2)
	await get_tree().create_timer(6, false).timeout
	f.queue_free()

var iframes: bool = false
var iiframes: bool = false
func get_hurt() -> void :
	if iframes or iiframes: return
	Glb.play_sfx("hurt.mp3")

	hp -= 1
	iframes = true

	if hp == 0:
		if safe_spot != Vector3.ZERO:
			position = safe_spot
			UI.get_node("black_rect").modulate.a = 1
			create_tween().tween_property(UI.get_node("black_rect"), "modulate:a", 0, 1.5)
			hp = DEFAULT_HP
		else:
			get_tree().call_deferred("reload_current_scene")
	else:
		if hp == 2:
			UI.get_node("t1/t2/t3/battle_ui/hp3").frame = 1
		else:
			UI.get_node("t1/t2/t3/battle_ui/hp2").frame = 1
			UI.get_node("1hp").visible = true

		UI.get_node("red_rect").visible = true
		UI.get_node("red_rect").color = Color(1.0, 0.259, 0.2)
		create_tween().tween_property(UI.get_node("red_rect"), "color", Color.WHITE, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

	await get_tree().create_timer(1, false).timeout
	iframes = false
