extends Area3D

func _on_body_entered(body: Node3D) -> void :
	if body.name == "player":
		if body.BUDGET == 1:
			if body.budget_cooldown:
				await get_tree().create_timer(0.4, false).timeout
			body.position.z = global_position.z
