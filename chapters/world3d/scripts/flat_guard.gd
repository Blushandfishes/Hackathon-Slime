extends StaticBody3D

@onready var player: CharacterBody3D = Glb.find_player(self)

func _process(_delta: float) -> void :
	position.z = lerpf(position.z, clampf(player.position.z, -48.5, -40), 0.2)
	if player.BUDGET == 3:
		$CollisionShape3D.set_deferred("disabled", false)
	else:
		$CollisionShape3D.set_deferred("disabled", true)
