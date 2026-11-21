extends Node3D
class_name GameManager

## Gestor de partida agnostico a la topologia:
## Genera coleccionables lanzando rayos 3D desde una esfera delimitadora exterior
## hacia el interior, hace seguimiento de puntuacion y gestiona el cambio de nivel.

@export var collectible_scene: PackedScene
@export var collectible_count: int = 12
@export var bounding_sphere_radius: float = 24.0
@export var target_jitter_radius: float = 6.0
@export_file("*.tscn") var next_level_scene: String = ""
@export var hud_label_path: NodePath

var _collected: int = 0
var _spawned: int = 0
var _hud_label: Label


func _ready() -> void:
	if not hud_label_path.is_empty():
		_hud_label = get_node_or_null(hud_label_path) as Label

	# Esperar un fotograma de fisicas para asegurar que la colision trimesh este activa
	await get_tree().physics_frame
	_spawn_collectibles()
	_update_hud()


func _spawn_collectibles() -> void:
	if collectible_scene == null:
		push_warning("GameManager: No se ha asignado collectible_scene.")
		return

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var max_attempts: int = collectible_count * 12
	var attempts: int = 0

	while _spawned < collectible_count and attempts < max_attempts:
		attempts += 1
		var outer_dir: Vector3 = _random_unit_vector()
		var ray_origin: Vector3 = outer_dir * bounding_sphere_radius
		var ray_target: Vector3 = _random_unit_vector() * randf_range(0.0, target_jitter_radius)

		var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_target)
		query.collide_with_areas = false
		query.collide_with_bodies = true

		var result: Dictionary = space_state.intersect_ray(query)
		if result.is_empty():
			continue

		var collider: Object = result.get("collider")
		if collider is AntController:
			continue

		var hit_pos: Vector3 = result["position"]
		var hit_normal: Vector3 = result["normal"]

		var instance := collectible_scene.instantiate() as Collectible
		if instance == null:
			continue

		add_child(instance)
		instance.align_to_surface(hit_pos, hit_normal)
		instance.collected.connect(_on_collectible_collected)
		_spawned += 1


func _on_collectible_collected(_item: Collectible) -> void:
	_collected += 1
	_update_hud()

	if _collected >= _spawned and _spawned > 0:
		_advance_level()


func _advance_level() -> void:
	if _hud_label != null:
		_hud_label.text = "Nivel completado. Cargando siguiente variedad..."

	if not next_level_scene.is_empty():
		await get_tree().create_timer(1.0).timeout
		get_tree().change_scene_to_file(next_level_scene)


func _update_hud() -> void:
	if _hud_label != null:
		_hud_label.text = "Fragmentos recolectados: %d / %d" % [_collected, _spawned]


func _random_unit_vector() -> Vector3:
	var z: float = randf_range(-1.0, 1.0)
	var theta: float = randf_range(0.0, TAU)
	var r: float = sqrt(maxf(0.0, 1.0 - z * z))
	return Vector3(r * cos(theta), z, r * sin(theta))
