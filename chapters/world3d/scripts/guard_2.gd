extends StaticBody3D

@onready var player: CharacterBody3D = Glb.find_player(self)

func _process(_delta: float) -> void :
	if player.BUDGET != 3:
		$CollisionShape3D.set_deferred("disabled", false)
	else:
		$CollisionShape3D.set_deferred("disabled", true)
