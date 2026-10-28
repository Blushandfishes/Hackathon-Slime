extends Node3D

func _ready() -> void :
	if name == "portal_disappear":
		create_tween().tween_property($s1, "scale", Vector3.ZERO, 1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC).set_delay(0.3)
		create_tween().tween_property($s2, "scale", Vector3.ZERO, 1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC).set_delay(0.5)
		create_tween().tween_property($s3, "scale", Vector3.ZERO, 1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC).set_delay(0.1)
		create_tween().tween_property($s4, "scale:x", 0, 1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC).set_delay(0.2)
		await get_tree().create_timer(1.5, false).timeout
		queue_free()

func _process(delta: float) -> void :
	$s1.rotation_degrees.y += delta * 20
	$s2.rotation_degrees.y += delta * -25
	$s3.rotation_degrees.y += delta * 30
