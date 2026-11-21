extends Area3D
class_name Collectible

## Objeto recolectable que se alinea con la normal local de la superficie
## y emite una senal al ser recogido por el jugador.

signal collected(item: Collectible)

@export var spin_speed: float = 1.8

@onready var visual_mesh: Node3D = $MeshInstance3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	if visual_mesh != null:
		visual_mesh.rotate_y(spin_speed * delta)


func align_to_surface(surface_pos: Vector3, surface_normal: Vector3) -> void:
	global_position = surface_pos
	var up: Vector3 = surface_normal.normalized()
	var ref_forward: Vector3 = Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT
	var right: Vector3 = ref_forward.cross(up).normalized()
	var forward: Vector3 = up.cross(right).normalized()
	global_transform.basis = Basis(right, up, -forward).orthonormalized()


func _on_body_entered(body: Node3D) -> void:
	if body is AntController or body.is_in_group("player"):
		collected.emit(self)
		queue_free()
