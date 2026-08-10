class_name ChaserEnemy
extends Area2D


signal died(
	enemy: ChaserEnemy,
	death_position: Vector2,
	score_value: int,
	wake_amount: float
)


@export_category("Enemy Stats")

@export var maximum_health: int = 2
@export var move_speed: float = 92.0
@export var touch_damage: int = 1
@export var attack_distance: float = 31.0
@export var attack_cooldown: float = 0.85
@export var score_value: int = 100
@export var wake_amount: float = 6.0


@export_category("Facing")

## Whether this enemy rotates so its artwork points toward the player.
@export var face_target: bool = true

## The enemy sprite is authored pointing upward. Godot's Vector2.angle()
## treats right as zero degrees, so +90 degrees aligns the sprite's tip
## with the target direction.
@export_range(-180.0, 180.0, 1.0)
var facing_rotation_offset_degrees: float = 90.0


@export_category("Enemy Separation")

## Enemies closer than this distance push away from each other.
@export_range(0.0, 200.0, 1.0)
var separation_radius: float = 38.0

## Maximum speed added to move away from nearby enemies.
@export_range(0.0, 500.0, 5.0)
var separation_strength: float = 90.0


@onready var visual: Polygon2D = get_node_or_null(
	"Visual"
) as Polygon2D


var target: TwinStickPlayer
var current_health: int
var attack_remaining: float = 0.0
var knockback_velocity := Vector2.ZERO
var dead: bool = false


func _ready() -> void:
	current_health = maximum_health
	add_to_group(&"enemies")


func setup(
	new_target: TwinStickPlayer,
	health_multiplier: float,
	speed_multiplier: float
) -> void:
	target = new_target

	maximum_health = maxi(
		1,
		roundi(
			float(maximum_health)
			* health_multiplier
		)
	)

	current_health = maximum_health
	move_speed *= speed_multiplier


func _physics_process(delta: float) -> void:
	if dead or not is_instance_valid(target):
		return

	attack_remaining = maxf(
		0.0,
		attack_remaining - delta
	)

	_update_knockback(delta)

	var to_player := (
		target.global_position
		- global_position
	)

	var direction_to_player := to_player.normalized()

	var chase_velocity := (
		direction_to_player
		* move_speed
	)

	var separation_velocity := get_separation_velocity()

	global_position += (
		chase_velocity
		+ separation_velocity
		+ knockback_velocity
	) * delta

	_update_facing(direction_to_player)

	if (
		to_player.length() <= attack_distance
		and attack_remaining <= 0.0
	):
		attack_remaining = attack_cooldown
		target.take_damage(touch_damage)


func _update_facing(direction_to_player: Vector2) -> void:
	if not face_target:
		rotation = 0.0
		return

	if direction_to_player.length_squared() <= 0.001:
		return

	rotation = (
		direction_to_player.angle()
		+ deg_to_rad(facing_rotation_offset_degrees)
	)


func get_separation_velocity() -> Vector2:
	if separation_radius <= 0.0:
		return Vector2.ZERO

	if separation_strength <= 0.0:
		return Vector2.ZERO

	var separation_velocity := Vector2.ZERO

	for other_node: Node in get_tree().get_nodes_in_group(
		&"enemies"
	):
		if other_node == self:
			continue

		if not other_node is ChaserEnemy:
			continue

		var other_enemy := other_node as ChaserEnemy

		if not is_instance_valid(other_enemy):
			continue

		if other_enemy.dead:
			continue

		var offset := (
			global_position
			- other_enemy.global_position
		)

		var distance := offset.length()

		if distance >= separation_radius:
			continue

		# Handle two enemies occupying the exact same position.
		if distance <= 0.001:
			var fallback_angle := deg_to_rad(
				float(get_instance_id() % 360)
			)

			offset = Vector2.RIGHT.rotated(
				fallback_angle
			)

			distance = 0.001

		var closeness := (
			1.0
			- distance / separation_radius
		)

		separation_velocity += (
			offset.normalized()
			* separation_strength
			* closeness
		)

	return separation_velocity.limit_length(
		separation_strength
	)


func take_damage(damage: int) -> void:
	if dead or damage <= 0:
		return

	current_health -= damage

	if is_instance_valid(target):
		var knockback_direction := (
			global_position
			- target.global_position
		).normalized()

		knockback_velocity = (
			knockback_direction
			* 180.0
		)

	_flash()

	if current_health <= 0:
		_die()


func _update_knockback(delta: float) -> void:
	knockback_velocity = knockback_velocity.move_toward(
		Vector2.ZERO,
		700.0 * delta
	)


func _flash() -> void:
	if visual == null:
		push_warning(
			"%s needs a Polygon2D child named Visual."
			% name
		)
		return

	visual.modulate = Color.WHITE

	var tween := create_tween()
	tween.tween_property(
		visual,
		"modulate",
		Color("ff5d8f"),
		0.12
	)


func _die() -> void:
	if dead:
		return

	dead = true
	monitoring = false
	monitorable = false

	died.emit(
		self,
		global_position,
		score_value,
		wake_amount
	)

	queue_free()
