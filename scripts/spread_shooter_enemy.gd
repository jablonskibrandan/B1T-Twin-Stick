class_name SpreadShooterEnemy
extends ChaserEnemy

enum AttackState {
	MOVING,
	TELEGRAPHING,
	COOLDOWN
}


@export_category("Ranged Attack")

@export var projectile_scene: PackedScene

@export var projectile_parent_path: NodePath = NodePath(
	"../../Projectiles"
)

## Distance the enemy tries to maintain from the player.
@export_range(50.0, 1000.0, 5.0)
var preferred_distance: float = 280.0

## How long the enemy waits before beginning another attack.
@export_range(0.1, 10.0, 0.1)
var fire_cooldown: float = 2.0

## Warning period before the projectiles are fired.
@export_range(0.0, 3.0, 0.05)
var telegraph_duration: float = 0.4

## Angle to either side of the center projectile.
@export_range(0.0, 90.0, 1.0)
var spread_angle_degrees: float = 18.0


@onready var projectile_parent: Node = get_node(
	projectile_parent_path
)


var attack_state: AttackState = AttackState.MOVING
var attack_state_remaining: float = 0.0


func _ready() -> void:
	# Calls ChaserEnemy._ready(), which initializes current_health.
	super._ready()

	attack_state = AttackState.MOVING
	attack_state_remaining = fire_cooldown


func _physics_process(delta: float) -> void:
	if dead or not is_instance_valid(target):
		return

	_update_knockback(delta)

	var to_player := (
		target.global_position
		- global_position
	)

	var direction_to_player := to_player.normalized()
	var distance_to_player := to_player.length()

	rotation = direction_to_player.angle()

	attack_state_remaining = maxf(
		0.0,
		attack_state_remaining - delta
	)

	match attack_state:
		AttackState.MOVING:
			_process_moving_state(
				delta,
				direction_to_player,
				distance_to_player
			)

		AttackState.TELEGRAPHING:
			_process_telegraphing_state(delta)

		AttackState.COOLDOWN:
			_process_cooldown_state(
				delta,
				direction_to_player,
				distance_to_player
			)


func _process_moving_state(
	delta: float,
	direction_to_player: Vector2,
	distance_to_player: float
) -> void:
	var movement := Vector2.ZERO

	if distance_to_player > preferred_distance:
		movement = direction_to_player * move_speed

	global_position += (
		movement
		+ knockback_velocity
	) * delta

	if attack_state_remaining <= 0.0:
		_begin_telegraph()


func _process_telegraphing_state(
	delta: float
) -> void:
	# The enemy stops while telegraphing but can still be knocked back.
	global_position += knockback_velocity * delta

	if attack_state_remaining <= 0.0:
		_fire_spread()
		_begin_cooldown()


func _process_cooldown_state(
	delta: float,
	direction_to_player: Vector2,
	distance_to_player: float
) -> void:
	var movement := Vector2.ZERO

	if distance_to_player > preferred_distance:
		movement = direction_to_player * move_speed

	global_position += (
		movement
		+ knockback_velocity
	) * delta

	if attack_state_remaining <= 0.0:
		attack_state = AttackState.MOVING
		attack_state_remaining = 0.0


func _begin_telegraph() -> void:
	attack_state = AttackState.TELEGRAPHING
	attack_state_remaining = telegraph_duration

	visual.modulate = Color.WHITE

	var tween := create_tween()
	tween.tween_property(
		visual,
		"modulate",
		Color("a46cff"),
		telegraph_duration
	)


func _begin_cooldown() -> void:
	attack_state = AttackState.COOLDOWN
	attack_state_remaining = fire_cooldown


func _fire_spread() -> void:
	if projectile_scene == null:
		push_error(
			"SpreadShooterEnemy: projectile_scene is not assigned."
		)
		return

	if not is_instance_valid(target):
		return

	var center_direction := global_position.direction_to(
		target.global_position
	)

	var spread_radians := deg_to_rad(
		spread_angle_degrees
	)

	var directions: Array[Vector2] = [
		center_direction.rotated(-spread_radians),
		center_direction,
		center_direction.rotated(spread_radians)
	]

	for projectile_direction in directions:
		_spawn_projectile(projectile_direction)


func _spawn_projectile(
	projectile_direction: Vector2
) -> void:
	var projectile := (
		projectile_scene.instantiate()
		as EnemyBullet
	)

	if projectile == null:
		push_error(
			"SpreadShooterEnemy: projectile_scene root must "
			+ "use the EnemyBullet script."
		)
		return

	projectile_parent.add_child(projectile)

	projectile.global_position = (
		global_position
		+ projectile_direction * 28.0
	)

	projectile.setup(
		projectile_direction
	)


func _update_knockback(delta: float) -> void:
	knockback_velocity = knockback_velocity.move_toward(
		Vector2.ZERO,
		700.0 * delta
	)
