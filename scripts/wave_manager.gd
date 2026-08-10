class_name WaveManager
extends Node


signal wave_started(
	wave_number: int,
	enemy_count: int
)

signal wave_cleared(wave_number: int)

signal combat_state_changed(active: bool)

signal enemy_destroyed(
	position: Vector2,
	score_value: int,
	wake_amount: float
)

signal enemy_shot_fired

signal upgrade_shop_occurs(
	completed_wave_number: int
)


@export_category("Enemy Scenes")

@export var melee_enemy_scene: PackedScene
@export var tank_enemy_scene: PackedScene
@export var ranged_enemy_scene: PackedScene
@export var flaming_skull_enemy_scene: PackedScene


@export_category("Node References")

@export var enemy_parent_path: NodePath = NodePath(
	"../World/Enemies"
)

@export var player_path: NodePath = NodePath(
	"../World/Player"
)


@export_category("Arena")

@export var arena_rect := Rect2(
	28.0,
	288.0,
	1224.0,
	404.0
)


@export_category("Spawn Placement")

## Minimum distance between a new enemy and enemies already in the arena.
@export_range(0.0, 300.0, 5.0)
var minimum_spawn_spacing: float = 65.0

## Number of random edge positions tested before accepting a fallback.
@export_range(1, 50, 1)
var spawn_position_attempts: int = 12


@export_category("Wave Timing")

@export_range(0.0, 10.0, 0.1)
var initial_delay: float = 1.2

@export_range(0.0, 10.0, 0.1)
var intermission_duration: float = 2.0

@export_range(0.0, 5.0, 0.01)
var spawn_interval: float = 0.42


@export_category("Wave Composition")

## Wave 1 receives this many threat points.
@export_range(1, 100, 1)
var starting_wave_budget: int = 5

## Additional threat points added every wave.
@export_range(0, 20, 1)
var budget_increase_per_wave: int = 2

## Safety limit that prevents extremely crowded waves.
@export_range(1, 100, 1)
var maximum_enemies_per_wave: int = 24

## Tanks become eligible starting on this wave.
@export_range(1, 100, 1)
var tank_unlock_wave: int = 3

## Ranged enemies become eligible starting on this wave.
@export_range(1, 100, 1)
var ranged_unlock_wave: int = 4

## Flaming skulls become eligible starting on this wave.
## They are fragile, but much faster than the normal chaser.
@export_range(1, 100, 1)
var flaming_skull_unlock_wave: int = 5


@export_category("Wave Scaling")

## Eight percent more health per completed wave.
@export_range(0.0, 1.0, 0.01)
var health_growth_per_wave: float = 0.08

## Approximately 1.25 percent more speed per wave.
@export_range(0.0, 0.25, 0.0025)
var speed_growth_per_wave: float = 0.0125

## Prevents enemies eventually becoming damage sponges.
@export_range(1.0, 10.0, 0.05)
var maximum_health_scaling: float = 2.25

## Prevents enemies eventually becoming unreasonably fast.
@export_range(1.0, 5.0, 0.05)
var maximum_speed_scaling: float = 1.35


@export_category("Upgrade Shops")

## A value of 3 opens a shop after waves 3, 6, 9, etc.
## Use 0 to disable shops.
@export_range(0, 100, 1)
var waves_between_shops: int = 3


@export_category("Upgrade Modifiers")

## These are changed by tradeoff upgrades.
@export_range(0.1, 10.0, 0.05)
var enemy_health_multiplier: float = 1.0

@export_range(0.1, 10.0, 0.05)
var enemy_speed_multiplier: float = 1.0

@export_range(0.1, 10.0, 0.05)
var enemy_wake_multiplier: float = 1.0

@export_range(0.1, 10.0, 0.05)
var enemy_score_multiplier: float = 1.0


@onready var enemy_parent: Node = get_node(
	enemy_parent_path
)

@onready var player: TwinStickPlayer = get_node(
	player_path
)


var wave_number: int = 0
var enemies_alive: int = 0

var currently_spawning: bool = false
var transition_in_progress: bool = false
var upgrade_shop_open: bool = false
var stopped: bool = false
var combat_active: bool = false

var random := RandomNumberGenerator.new()


func _ready() -> void:
	random.randomize()
	_start_after_delay()


func stop() -> void:
	stopped = true
	upgrade_shop_open = false
	_set_combat_active(false)


func _start_after_delay() -> void:
	await get_tree().create_timer(
		initial_delay
	).timeout

	if not stopped:
		_start_next_wave()


func _start_next_wave() -> void:
	if stopped:
		return

	if currently_spawning:
		return

	if transition_in_progress:
		return

	if upgrade_shop_open:
		return

	wave_number += 1

	var wave_composition := _build_wave_composition()

	if wave_composition.is_empty():
		push_error(
			"WaveManager: No enemies could be selected. "
			+ "Check the enemy scene assignments."
		)
		return

	_set_combat_active(true)

	wave_started.emit(
		wave_number,
		wave_composition.size()
	)

	_spawn_wave(wave_composition)


func _build_wave_composition() -> Array[PackedScene]:
	var composition: Array[PackedScene] = []

	var remaining_budget := (
		starting_wave_budget
		+ (wave_number - 1) * budget_increase_per_wave
	)

	var enemy_counts := {
		&"melee": 0,
		&"tank": 0,
		&"ranged": 0,
		&"flaming_skull": 0
	}

	# Guarantee that the player sees each special enemy
	# when it is first introduced.
	if (
		wave_number == tank_unlock_wave
		and tank_enemy_scene != null
		and remaining_budget >= 3
	):
		composition.append(tank_enemy_scene)
		enemy_counts[&"tank"] += 1
		remaining_budget -= 3

	if (
		wave_number == ranged_unlock_wave
		and ranged_enemy_scene != null
		and remaining_budget >= 2
	):
		composition.append(ranged_enemy_scene)
		enemy_counts[&"ranged"] += 1
		remaining_budget -= 2

	if (
		wave_number == flaming_skull_unlock_wave
		and flaming_skull_enemy_scene != null
		and remaining_budget >= 2
	):
		composition.append(flaming_skull_enemy_scene)
		enemy_counts[&"flaming_skull"] += 1
		remaining_budget -= 2

	while (
		remaining_budget > 0
		and composition.size() < maximum_enemies_per_wave
	):
		var candidates := _get_spawn_candidates(
			remaining_budget,
			enemy_counts
		)

		if candidates.is_empty():
			break

		var selected_enemy := _weighted_pick(candidates)

		var selected_scene := (
			selected_enemy.get("scene") as PackedScene
		)

		var selected_id := StringName(
			selected_enemy.get("id", &"")
		)

		var selected_cost := int(
			selected_enemy.get("cost", 1)
		)

		if selected_scene == null:
			break

		composition.append(selected_scene)

		enemy_counts[selected_id] = (
			int(enemy_counts.get(selected_id, 0)) + 1
		)

		remaining_budget -= selected_cost

	# Shuffle the finished list so special enemies are not
	# always spawned first.
	_shuffle_composition(composition)

	return composition


func _get_spawn_candidates(
	remaining_budget: int,
	enemy_counts: Dictionary
) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []

	# Weak melee:
	# Cost 1 and always available.
	if (
		melee_enemy_scene != null
		and remaining_budget >= 1
	):
		candidates.append({
			"id": &"melee",
			"scene": melee_enemy_scene,
			"cost": 1,
			"weight": 1.0
		})

	# Tank:
	# Expensive and deliberately less common.
	if (
		tank_enemy_scene != null
		and wave_number >= tank_unlock_wave
		and remaining_budget >= 3
		and int(enemy_counts.get(&"tank", 0))
			< _get_tank_limit()
	):
		var tank_weight := minf(
			0.18
			+ float(wave_number - tank_unlock_wave) * 0.025,
			0.48
		)

		candidates.append({
			"id": &"tank",
			"scene": tank_enemy_scene,
			"cost": 3,
			"weight": tank_weight
		})

	# Spread shooter:
	# More common than tanks, but still capped.
	if (
		ranged_enemy_scene != null
		and wave_number >= ranged_unlock_wave
		and remaining_budget >= 2
		and int(enemy_counts.get(&"ranged", 0))
			< _get_ranged_limit()
	):
		var ranged_weight := minf(
			0.22
			+ float(wave_number - ranged_unlock_wave) * 0.03,
			0.62
		)

		candidates.append({
			"id": &"ranged",
			"scene": ranged_enemy_scene,
			"cost": 2,
			"weight": ranged_weight
		})

	# Flaming skull:
	# Fast pressure enemy. It stays relatively uncommon and capped so
	# multiple high-speed enemies do not overwhelm the player at once.
	if (
		flaming_skull_enemy_scene != null
		and wave_number >= flaming_skull_unlock_wave
		and remaining_budget >= 2
		and int(enemy_counts.get(&"flaming_skull", 0))
			< _get_flaming_skull_limit()
	):
		var skull_weight := minf(
			0.18
			+ float(
				wave_number - flaming_skull_unlock_wave
			) * 0.025,
			0.46
		)

		candidates.append({
			"id": &"flaming_skull",
			"scene": flaming_skull_enemy_scene,
			"cost": 2,
			"weight": skull_weight
		})

	return candidates


func _get_tank_limit() -> int:
	# Waves 3–6: one tank maximum
	# Waves 7–10: two tanks maximum
	# Waves 11–14: three tanks maximum
	return (
		1
		+ floori(
			float(
				maxi(0, wave_number - tank_unlock_wave)
			) / 4.0
		)
	)


func _get_ranged_limit() -> int:
	# Waves 4–6: one ranged enemy maximum
	# Waves 7–9: two maximum
	# Waves 10–12: three maximum
	return (
		1
		+ floori(
			float(
				maxi(0, wave_number - ranged_unlock_wave)
			) / 3.0
		)
	)


func _get_flaming_skull_limit() -> int:
	# Waves 5–8: one skull maximum
	# Waves 9–12: two maximum
	# Waves 13–16: three maximum
	return (
		1
		+ floori(
			float(
				maxi(
					0,
					wave_number - flaming_skull_unlock_wave
				)
			) / 4.0
		)
	)


func _weighted_pick(
	candidates: Array[Dictionary]
) -> Dictionary:
	var total_weight: float = 0.0

	for candidate: Dictionary in candidates:
		total_weight += float(
			candidate.get("weight", 1.0)
		)

	var roll := random.randf_range(
		0.0,
		total_weight
	)

	for candidate: Dictionary in candidates:
		roll -= float(
			candidate.get("weight", 1.0)
		)

		if roll <= 0.0:
			return candidate

	return candidates.back()


func _shuffle_composition(
	composition: Array[PackedScene]
) -> void:
	for index in range(
		composition.size() - 1,
		0,
		-1
	):
		var swap_index := random.randi_range(
			0,
			index
		)

		var temporary := composition[index]
		composition[index] = composition[swap_index]
		composition[swap_index] = temporary


func _spawn_wave(
	wave_composition: Array[PackedScene]
) -> void:
	currently_spawning = true

	for selected_scene: PackedScene in wave_composition:
		if stopped:
			currently_spawning = false
			_set_combat_active(false)
			return

		_spawn_enemy(selected_scene)

		await get_tree().create_timer(
			spawn_interval
		).timeout

	currently_spawning = false
	_check_for_wave_clear()


func _spawn_enemy(
	selected_scene: PackedScene
) -> void:
	if selected_scene == null:
		push_error(
			"WaveManager: Selected enemy scene is null."
		)
		return

	var enemy := (
		selected_scene.instantiate()
		as ChaserEnemy
	)

	if enemy == null:
		push_error(
			"WaveManager: Every enemy scene must inherit "
			+ "from ChaserEnemy."
		)
		return

	enemy_parent.add_child(enemy)
	enemy.global_position = _get_clear_spawn_position()

	var wave_health_scaling := minf(
		1.0
		+ float(wave_number - 1)
		* health_growth_per_wave,
		maximum_health_scaling
	)

	var wave_speed_scaling := minf(
		1.0
		+ float(wave_number - 1)
		* speed_growth_per_wave,
		maximum_speed_scaling
	)

	var final_health_multiplier := (
		wave_health_scaling
		* enemy_health_multiplier
	)

	var final_speed_multiplier := (
		wave_speed_scaling
		* enemy_speed_multiplier
	)

	enemy.wake_amount *= enemy_wake_multiplier

	enemy.score_value = maxi(
		1,
		roundi(
			float(enemy.score_value)
			* enemy_score_multiplier
		)
	)

	enemy.setup(
		player,
		final_health_multiplier,
		final_speed_multiplier
	)

	enemy.died.connect(_on_enemy_died)

	if enemy is SpreadShooterEnemy:
		var spread_enemy := enemy as SpreadShooterEnemy

		if not spread_enemy.shot_fired.is_connected(
			_on_enemy_shot_fired
		):
			spread_enemy.shot_fired.connect(
				_on_enemy_shot_fired
			)

	enemies_alive += 1


func _get_clear_spawn_position() -> Vector2:
	var fallback_position := _random_edge_position()

	for _attempt in range(spawn_position_attempts):
		var candidate := _random_edge_position()

		if _spawn_position_is_clear(candidate):
			return candidate

	# Separation steering will resolve any remaining overlap.
	return fallback_position


func _spawn_position_is_clear(
	candidate: Vector2
) -> bool:
	if minimum_spawn_spacing <= 0.0:
		return true

	for child: Node in enemy_parent.get_children():
		if not child is ChaserEnemy:
			continue

		var existing_enemy := child as ChaserEnemy

		if existing_enemy.dead:
			continue

		if (
			candidate.distance_to(
				existing_enemy.global_position
			)
			< minimum_spawn_spacing
		):
			return false

	return true


func _random_edge_position() -> Vector2:
	var side := random.randi_range(0, 3)

	match side:
		0:
			return Vector2(
				random.randf_range(
					arena_rect.position.x,
					arena_rect.end.x
				),
				arena_rect.position.y
			)

		1:
			return Vector2(
				random.randf_range(
					arena_rect.position.x,
					arena_rect.end.x
				),
				arena_rect.end.y
			)

		2:
			return Vector2(
				arena_rect.position.x,
				random.randf_range(
					arena_rect.position.y,
					arena_rect.end.y
				)
			)

		_:
			return Vector2(
				arena_rect.end.x,
				random.randf_range(
					arena_rect.position.y,
					arena_rect.end.y
				)
			)


func _on_enemy_shot_fired() -> void:
	enemy_shot_fired.emit()


func _on_enemy_died(
	_enemy: ChaserEnemy,
	death_position: Vector2,
	score_value: int,
	wake_amount: float
) -> void:
	enemies_alive = maxi(
		0,
		enemies_alive - 1
	)

	enemy_destroyed.emit(
		death_position,
		score_value,
		wake_amount
	)

	_check_for_wave_clear()


func _check_for_wave_clear() -> void:
	if currently_spawning:
		return

	if enemies_alive > 0:
		return

	if stopped:
		return

	if transition_in_progress:
		return

	if upgrade_shop_open:
		return

	transition_in_progress = true
	_set_combat_active(false)

	wave_cleared.emit(wave_number)

	await get_tree().create_timer(
		intermission_duration
	).timeout

	if stopped:
		transition_in_progress = false
		return

	if _should_open_upgrade_shop():
		await _open_upgrade_shop()

	if stopped:
		transition_in_progress = false
		return

	transition_in_progress = false
	_start_next_wave()


func _should_open_upgrade_shop() -> bool:
	if waves_between_shops <= 0:
		return false

	return wave_number % waves_between_shops == 0


func _open_upgrade_shop() -> void:
	upgrade_shop_open = true

	upgrade_shop_occurs.emit(
		wave_number
	)

	while upgrade_shop_open and not stopped:
		await get_tree().process_frame


func _set_combat_active(active: bool) -> void:
	if combat_active == active:
		return

	combat_active = active
	combat_state_changed.emit(combat_active)


func complete_upgrade_shop() -> void:
	if not upgrade_shop_open:
		return

	upgrade_shop_open = false
