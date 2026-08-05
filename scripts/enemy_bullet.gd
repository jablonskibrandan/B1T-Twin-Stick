class_name EnemyBullet
extends Area2D


@export var speed: float = 260.0
@export var damage: int = 1
@export var lifetime: float = 5.0


var direction := Vector2.RIGHT
var has_hit_player: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func setup(
	new_direction: Vector2,
	new_speed: float = -1.0,
	new_damage: int = -1
) -> void:
	if new_direction.length_squared() <= 0.001:
		direction = Vector2.RIGHT
	else:
		direction = new_direction.normalized()

	if new_speed > 0.0:
		speed = new_speed

	if new_damage > 0:
		damage = new_damage

	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta

	lifetime -= delta

	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if has_hit_player:
		return

	if not body is TwinStickPlayer:
		return

	has_hit_player = true

	var player := body as TwinStickPlayer
	player.take_damage(damage)

	queue_free()
