class_name ChaserEnemy
extends Area2D

signal died(
	enemy: ChaserEnemy,
	death_position: Vector2,
	score_value: int,
	wake_amount: float
)

@export var maximum_health: int = 2
@export var move_speed: float = 92.0
@export var touch_damage: int = 1
@export var attack_distance: float = 31.0
@export var attack_cooldown: float = 0.85
@export var score_value: int = 100
@export var wake_amount: float = 6.0

@onready var visual: Polygon2D = $Visual

var target: TwinStickPlayer
var current_health: int
var attack_remaining: float = 0.0
var knockback_velocity := Vector2.ZERO
var dead: bool = false


func _ready() -> void:
	current_health = maximum_health


func setup(
	new_target: TwinStickPlayer,
	health_multiplier: float,
	speed_multiplier: float
) -> void:
	target = new_target
	maximum_health = maxi(1, roundi(maximum_health * health_multiplier))
	current_health = maximum_health
	move_speed *= speed_multiplier


func _physics_process(delta: float) -> void:
	if dead or not is_instance_valid(target):
		return

	attack_remaining = maxf(0.0, attack_remaining - delta)
	knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, 700.0 * delta)

	var to_player := target.global_position - global_position
	var direction := to_player.normalized()
	global_position += (direction * move_speed + knockback_velocity) * delta
	rotation = direction.angle()

	if to_player.length() <= attack_distance and attack_remaining <= 0.0:
		attack_remaining = attack_cooldown
		target.take_damage(touch_damage)


func take_damage(damage: int) -> void:
	if dead or damage <= 0:
		return

	current_health -= damage
	if is_instance_valid(target):
		knockback_velocity = (global_position - target.global_position).normalized() * 180.0
	_flash()

	if current_health <= 0:
		_die()


func _flash() -> void:
	visual.modulate = Color.WHITE
	var tween := create_tween()
	tween.tween_property(visual, "modulate", Color("ff5d8f"), 0.12)


func _die() -> void:
	dead = true
	monitoring = false
	monitorable = false
	died.emit(self, global_position, score_value, wake_amount)
	queue_free()
