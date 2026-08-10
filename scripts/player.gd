class_name TwinStickPlayer
extends CharacterBody2D

signal normal_shot_fired()
signal charge_started()
signal charge_cancelled()
signal charged_shot_fired(charge_ratio: float)
signal hit(sleep_damage: int)


@export_category("Movement")

@export var move_speed: float = 310.0
@export var arena_rect := Rect2(36.0, 296.0, 1208.0, 388.0)


@export_category("Combat")

@export var shots_per_second: float = 7.0
@export var normal_shot_damage_multiplier: float = 1.0
@export var bullet_scene: PackedScene
@export var projectile_container_path: NodePath = NodePath("../Projectiles")
@export var invulnerability_duration: float = 0.75

## Time between visible flashes while invulnerable.
@export_range(0.02, 0.5, 0.01)
var hit_flash_interval: float = 0.08

## Alpha used for the dim part of the flash.
@export_range(0.0, 1.0, 0.05)
var hit_flash_alpha: float = 0.25


@export_category("Charged Shot")

## Time required to reach maximum charge.
@export_range(0.1, 5.0, 0.05)
var maximum_charge_time: float = 1.5

## Damage multiplier when right-click is released immediately.
@export_range(1.0, 10.0, 0.1)
var minimum_charge_damage_multiplier: float = 1.5

## Damage multiplier at maximum charge.
@export_range(1.0, 20.0, 0.1)
var maximum_charge_damage_multiplier: float = 6.0

## Projectile size at minimum charge.
@export_range(0.1, 5.0, 0.05)
var minimum_charge_size_multiplier: float = 1.1

## Projectile size at maximum charge.
@export_range(0.1, 8.0, 0.05)
var maximum_charge_size_multiplier: float = 2.5

## Projectile speed at minimum charge.
@export_range(0.1, 5.0, 0.05)
var minimum_charge_speed_multiplier: float = 0.9

## Projectile speed at maximum charge.
@export_range(0.1, 5.0, 0.05)
var maximum_charge_speed_multiplier: float = 1.2

## The percentage of charge required before piercing begins.
## 0.25 means 25% charge.
@export_range(0.0, 1.0, 0.05)
var piercing_charge_threshold: float = 0.25

## Total enemies a fully charged projectile can hit.
@export_range(2, 20, 1)
var maximum_charged_enemy_hits: int = 6

## Delay before another shot can be fired after releasing a charge.
@export_range(0.0, 2.0, 0.05)
var charged_shot_recovery: float = 0.35


@onready var muzzle: Marker2D = $Muzzle
@onready var aim_line: Line2D = $AimLine
@onready var projectile_container: Node = get_node(
	projectile_container_path
)

var controls_enabled: bool = true

var hit_flash_generation: int = 0

var aim_direction := Vector2.RIGHT
var shoot_cooldown: float = 0.0
var invulnerability_remaining: float = 0.0

var charging_shot: bool = false
var current_charge_time: float = 0.0


func _ready() -> void:
	_reset_charge_visual()


func _physics_process(delta: float) -> void:
	shoot_cooldown = maxf(
		0.0,
		shoot_cooldown - delta
	)

	invulnerability_remaining = maxf(
		0.0,
		invulnerability_remaining - delta
	)

	if not controls_enabled:
		velocity = Vector2.ZERO
		return

	_read_movement()
	_read_aim()
	_update_charged_shot(delta)
	_try_normal_shot()

	move_and_slide()
	_keep_inside_arena()

func _read_movement() -> void:
	var move_input := Input.get_vector(
		&"move_left",
		&"move_right",
		&"move_up",
		&"move_down"
	)

	velocity = move_input * move_speed


func _read_aim() -> void:
	var stick_aim := Input.get_vector(
		&"aim_left",
		&"aim_right",
		&"aim_up",
		&"aim_down",
		0.22
	)

	if stick_aim.length_squared() > 0.05:
		aim_direction = stick_aim.normalized()
	else:
		var mouse_aim := (
			get_global_mouse_position()
			- global_position
		)

		if mouse_aim.length_squared() > 16.0:
			aim_direction = mouse_aim.normalized()

	rotation = aim_direction.angle()


func _try_normal_shot() -> void:
	# Do not fire normal shots while charging.
	if charging_shot:
		return

	if not Input.is_action_pressed(&"shoot"):
		return

	if shoot_cooldown > 0.0:
		return

	if bullet_scene == null:
		return

	shoot_cooldown = 1.0 / maxf(shots_per_second, 0.1)

	_spawn_bullet(
		normal_shot_damage_multiplier,
		1.0,
		1.0,
		1,
		0.0
	)
	
	emit_signal("normal_shot_fired")


func _update_charged_shot(delta: float) -> void:
	if Input.is_action_just_pressed(&"charge_shot"):
		charging_shot = true
		current_charge_time = 0.0
		charge_started.emit()
		_update_charge_visual()

	if not charging_shot:
		return

	if Input.is_action_pressed(&"charge_shot"):
		current_charge_time = minf(
			current_charge_time + delta,
			maximum_charge_time
		)

		_update_charge_visual()

	if Input.is_action_just_released(&"charge_shot"):
		_fire_charged_shot()


func _fire_charged_shot() -> void:
	if bullet_scene == null:
		charge_cancelled.emit()
		_reset_charged_shot()
		return

	var charge_ratio := get_charge_ratio()

	var damage_multiplier := lerpf(
		minimum_charge_damage_multiplier,
		maximum_charge_damage_multiplier,
		charge_ratio
	)

	var size_multiplier := lerpf(
		minimum_charge_size_multiplier,
		maximum_charge_size_multiplier,
		charge_ratio
	)

	var speed_multiplier := lerpf(
		minimum_charge_speed_multiplier,
		maximum_charge_speed_multiplier,
		charge_ratio
	)

	var enemy_hits := _calculate_charged_enemy_hits(
		charge_ratio
	)

	_spawn_bullet(
		damage_multiplier,
		speed_multiplier,
		size_multiplier,
		enemy_hits,
		charge_ratio
	)

	# Tell the sleep system that a charged shot was fired.
	charged_shot_fired.emit(charge_ratio)

	shoot_cooldown = charged_shot_recovery
	_reset_charged_shot()
	
func _spawn_bullet(
	damage_multiplier: float,
	speed_multiplier: float,
	size_multiplier: float,
	enemy_hits: int,
	charge_ratio: float
) -> void:
	var bullet := bullet_scene.instantiate() as PlayerBullet

	if bullet == null:
		push_error(
			"Player: Bullet scene must use PlayerBullet."
		)
		return

	projectile_container.add_child(bullet)
	bullet.global_position = muzzle.global_position

	bullet.setup(
		aim_direction,
		damage_multiplier,
		speed_multiplier,
		size_multiplier,
		enemy_hits,
		charge_ratio
	)


func _calculate_charged_enemy_hits(
	charge_ratio: float
) -> int:
	if charge_ratio < piercing_charge_threshold:
		return 1

	var threshold_range := maxf(
		1.0 - piercing_charge_threshold,
		0.001
	)

	var piercing_ratio := clampf(
		(
			charge_ratio
			- piercing_charge_threshold
		) / threshold_range,
		0.0,
		1.0
	)

	return maxi(
		2,
		roundi(
			lerpf(
				2.0,
				float(maximum_charged_enemy_hits),
				piercing_ratio
			)
		)
	)


func get_charge_ratio() -> float:
	if maximum_charge_time <= 0.0:
		return 1.0

	return clampf(
		current_charge_time / maximum_charge_time,
		0.0,
		1.0
	)


func _update_charge_visual() -> void:
	var charge_ratio := get_charge_ratio()

	aim_line.width = lerpf(
		3.0,
		11.0,
		charge_ratio
	)

	aim_line.scale.x = lerpf(
		1.0,
		1.45,
		charge_ratio
	)

	# Always remain pure white.
	aim_line.default_color = Color.WHITE

func _reset_charged_shot() -> void:
	charging_shot = false
	current_charge_time = 0.0
	_reset_charge_visual()


func _reset_charge_visual() -> void:
	aim_line.width = 3.0
	aim_line.scale = Vector2.ONE
	aim_line.default_color = Color.WHITE


func _keep_inside_arena() -> void:
	global_position.x = clampf(
		global_position.x,
		arena_rect.position.x,
		arena_rect.end.x
	)

	global_position.y = clampf(
		global_position.y,
		arena_rect.position.y,
		arena_rect.end.y
	)


func take_damage(sleep_damage: int) -> void:
	if sleep_damage <= 0:
		return

	if invulnerability_remaining > 0.0:
		return

	invulnerability_remaining = invulnerability_duration
	hit.emit(sleep_damage)
	_start_hit_flash()


func _start_hit_flash() -> void:
	hit_flash_generation += 1
	_run_hit_flash(hit_flash_generation)


func _run_hit_flash(generation: int) -> void:
	var flash_time_remaining := invulnerability_duration

	while (
		generation == hit_flash_generation
		and flash_time_remaining > 0.0
	):
		modulate.a = hit_flash_alpha

		await get_tree().create_timer(
			hit_flash_interval
		).timeout

		if not is_inside_tree():
			return

		flash_time_remaining -= hit_flash_interval
		modulate.a = 1.0

		await get_tree().create_timer(
			hit_flash_interval
		).timeout

		if not is_inside_tree():
			return

		flash_time_remaining -= hit_flash_interval

	if generation == hit_flash_generation:
		modulate.a = 1.0


func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled

	if not enabled:
		velocity = Vector2.ZERO

		if charging_shot:
			charge_cancelled.emit()

		_reset_charged_shot()
