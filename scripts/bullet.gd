class_name PlayerBullet
extends Area2D


@export var speed: float = 760.0
@export var damage: int = 1
@export var lifetime: float = 1.6


@onready var visual: Polygon2D = $Visual


var direction := Vector2.RIGHT

## Number of separate enemies this projectile can still hit.
var remaining_enemy_hits: int = 1

## Prevents one projectile from hitting the same enemy more than once.
var hit_enemy_ids: Dictionary = {}


func _ready() -> void:
	area_entered.connect(_on_area_entered)


func setup(
	new_direction: Vector2,
	damage_multiplier: float = 1.0,
	speed_multiplier: float = 1.0,
	size_multiplier: float = 1.0,
	enemy_hits: int = 1,
	charge_ratio: float = 0.0
) -> void:
	direction = new_direction.normalized()
	rotation = direction.angle()

	damage = maxi(
		1,
		roundi(
			float(damage) * damage_multiplier
		)
	)

	speed *= speed_multiplier
	scale = Vector2.ONE * size_multiplier

	remaining_enemy_hits = maxi(
		1,
		enemy_hits
	)

	visual.color = visual.color.lerp(
		Color.WHITE,
		charge_ratio
	)


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta

	lifetime -= delta

	if lifetime <= 0.0:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if is_queued_for_deletion():
		return

	if not area.has_method(&"take_damage"):
		return

	var enemy_id := area.get_instance_id()

	if hit_enemy_ids.has(enemy_id):
		return

	hit_enemy_ids[enemy_id] = true

	area.take_damage(damage)

	remaining_enemy_hits -= 1

	if remaining_enemy_hits <= 0:
		queue_free()
