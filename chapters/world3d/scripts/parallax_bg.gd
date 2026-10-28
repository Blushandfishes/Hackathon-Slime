extends Node3D

@onready var cam: Node3D = get_parent().get_node("cam-root-1")
@onready var player: CharacterBody3D = get_parent().get_node("player")

func _process(_delta: float) -> void :
	if player.BUDGET == 1:
		$"1".position.x = cam.position.x / 5
		$"2".position.x = cam.position.x / 10
