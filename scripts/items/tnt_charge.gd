extends CharacterBody2D
## The gameplay host applies the radial, harmless launch when exploded is emitted.

signal exploded(origin: Vector2, radius: float)

const PLACEMENT_HALF_EXTENTS := Vector2(4.0, 10.0 / 3.0)
const GRAVITY := 410.0
const MAX_FALL_SPEED := 240.0
const UNLIT = preload("res://assets/tnt/source/史莱姆_TNT四向无翻滚/共用爆炸特效_32x32/effect_00.png")
const LIT = preload("res://assets/tnt/source/史莱姆_TNT四向无翻滚/共用爆炸特效_32x32/effect_01.png")

@export_range(0.05, 10.0, 0.05) var fuse_seconds: float = 2.0
@export_range(8.0, 128.0, 1.0) var blast_radius: float = 32.0
var elapsed: float = 0.0
var has_exploded: bool = false
var fuse_paused: bool = false

@onready var bomb: Sprite2D = $Bomb
@onready var explosion: AnimatedSprite2D = $Explosion


func _ready() -> void:
	explosion.animation_finished.connect(queue_free)


func _physics_process(delta: float) -> void:
	if fuse_paused or has_exploded:
		return
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	move_and_slide()
	elapsed += delta
	if elapsed + 0.000001 >= fuse_seconds:
		detonate()
		return
	var progress := clampf(elapsed / fuse_seconds, 0.0, 1.0)
	var interval := lerpf(0.20, 0.07, progress)
	var lit := fmod(elapsed, interval * 2.0) < interval
	bomb.texture = LIT if lit else UNLIT
	bomb.modulate = Color(1.0, 0.74, 0.55) if progress > 0.7 and lit else Color.WHITE


func detonate() -> void:
	if has_exploded:
		return
	has_exploded = true
	velocity = Vector2.ZERO
	bomb.hide()
	explosion.show()
	explosion.play(&"explode")
	exploded.emit(global_position, blast_radius)
	if fuse_paused:
		explosion.pause()


func set_fuse_paused(paused: bool) -> void:
	fuse_paused = paused
	if not is_node_ready() or not has_exploded:
		return
	if paused:
		explosion.pause()
	else:
		explosion.play()
