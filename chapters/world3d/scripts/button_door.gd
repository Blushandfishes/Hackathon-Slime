@tool
extends Node3D

var clicked: bool = false

func _ready() -> void:
	# Inherited rooms offset the old spherical trigger away from the graphic.
	# Normalize it to the footprint of the pressure plate in every instance.
	var trigger: CollisionShape3D = $button/button_area/CollisionShape3D
	var box := BoxShape3D.new()
	box.size = Vector3(1.68, 0.62, 1.68)
	$button/button_area.transform = Transform3D.IDENTITY
	trigger.shape = box
	trigger.transform = Transform3D.IDENTITY
	trigger.position = Vector3(0, 0.05, 0)
	$button/button_area.collision_mask = 4

func _on_button_area_body_entered(body: Node3D) -> void :
	if clicked: return
	if not body is CharacterBody3D or body.name != "player": return
	clicked = true

	Glb.play_sfx("button click.mp3")

	$button/WorldButtonArt.press()
	$button / click_particles.emitting = true

	# A dimension switch during the opening animation must not re-enable the gate.
	$fence_block.remove_from_group("2d_background")
	$fence_block / CollisionShape3D.set_deferred("disabled", true)
	create_tween().tween_property($fence_block, "position:y", $fence_block.position.y - $fence_block/CollisionShape3D.shape.size.y - 0.1, 1).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	await get_tree().create_timer(1, false).timeout
	$fence_block.queue_free()
