class_name WaveManager
extends Node

signal wave_started(wave_number: int, enemy_count: int)
signal wave_cleared(wave_number: int)
signal enemy_destroyed(position: Vector2, score_value: int, wake_amount: float)

@export var enemy_scene: PackedScene
@export var enemy_parent_path: NodePath = NodePath("../World/Enemies")
@export var player_path: NodePath = NodePath("../World/Player")
@export var arena_rect := Rect2(28.0, 288.0, 1224.0, 404.0)
@export var initial_delay: float = 1.2
@export var intermission_duration: float = 2.0
@export var spawn_interval: float = 0.42

@onready var enemy_parent: Node = get_node(enemy_parent_path)
@onready var player: TwinStickPlayer = get_node(player_path)

var wave_number: int = 0
var enemies_alive: int = 0
var currently_spawning: bool = false
var stopped: bool = false
var random := RandomNumberGenerator.new()


func _ready() -> void:
	random.randomize()
	_start_after_delay()


func stop() -> void:
	stopped = true


func _start_after_delay() -> void:
	await get_tree().create_timer(initial_delay).timeout
	if not stopped:
		_start_next_wave()


func _start_next_wave() -> void:
	wave_number += 1
	var enemy_count := 3 + wave_number * 2
	wave_started.emit(wave_number, enemy_count)
	_spawn_wave(enemy_count)


func _spawn_wave(enemy_count: int) -> void:
	currently_spawning = true
	for index in enemy_count:
		if stopped:
			return
		_spawn_enemy(index)
		await get_tree().create_timer(spawn_interval).timeout
	currently_spawning = false
	_check_for_wave_clear()


func _spawn_enemy(index: int) -> void:
	if enemy_scene == null:
		push_error("WaveManager: enemy_scene is not assigned.")
		return

	var enemy := enemy_scene.instantiate() as ChaserEnemy
	enemy_parent.add_child(enemy)
	enemy.global_position = _random_edge_position()

	var health_multiplier := 1.0 + float(wave_number - 1) * 0.16
	var speed_multiplier := 1.0 + float(wave_number - 1) * 0.035
	if index % 6 == 5:
		health_multiplier *= 1.8
		speed_multiplier *= 0.9
		enemy.scale = Vector2.ONE * 1.35
		enemy.score_value *= 2
		enemy.wake_amount *= 1.5

	enemy.setup(player, health_multiplier, speed_multiplier)
	enemy.died.connect(_on_enemy_died)
	enemies_alive += 1


func _random_edge_position() -> Vector2:
	var side := random.randi_range(0, 3)
	match side:
		0:
			return Vector2(
				random.randf_range(arena_rect.position.x, arena_rect.end.x),
				arena_rect.position.y
			)
		1:
			return Vector2(
				random.randf_range(arena_rect.position.x, arena_rect.end.x),
				arena_rect.end.y
			)
		2:
			return Vector2(
				arena_rect.position.x,
				random.randf_range(arena_rect.position.y, arena_rect.end.y)
			)
		_:
			return Vector2(
				arena_rect.end.x,
				random.randf_range(arena_rect.position.y, arena_rect.end.y)
			)


func _on_enemy_died(
	_enemy: ChaserEnemy,
	death_position: Vector2,
	score_value: int,
	wake_amount: float
) -> void:
	enemies_alive = maxi(0, enemies_alive - 1)
	enemy_destroyed.emit(death_position, score_value, wake_amount)
	_check_for_wave_clear()


func _check_for_wave_clear() -> void:
	if currently_spawning or enemies_alive > 0 or stopped:
		return

	wave_cleared.emit(wave_number)
	await get_tree().create_timer(intermission_duration).timeout
	if not stopped:
		_start_next_wave()
