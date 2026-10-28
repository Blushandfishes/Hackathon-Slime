extends Area2D

signal collected(body: CharacterBody2D)

var opened := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if opened or not body.has_method("apply_blast") or body.dimension != 2:
		return
	opened = true
	$Closed.hide()
	$Open.show()
	collected.emit(body)
