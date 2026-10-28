extends StaticBody3D

@onready var player: CharacterBody3D = get_parent().get_node("player")

func _process(_delta: float) -> void :
	position.z = -129 + int(player.position.z / 3) * 3
