extends CharacterBody3D
class_name AntController

## Controlador en primera persona independiente de la topologia de superficie.
## Reconstruye una base ortonormal (Basis) libre de bloqueo de cardan (gimbal lock)
## proyectando el vector frontal sobre el plano tangente local.

@export_group("Movement")
@export var move_speed: float = 6.5
@export var acceleration: float = 28.0
@export var friction: float = 24.0
@export var jump_velocity: float = 5.5

@export_group("Surface Adhesion")
@export var adhesion_force: float = 2.0
@export var gravity: float = 14.0
@export var normal_align_speed: float = 12.0

@export_group("Camera")
@export var mouse_sensitivity: float = 0.0022
@export var max_pitch_degrees: float = 85.0

@onready var head: Node3D = $Head
@onready var surface_ray: RayCast3D = $SurfaceRayCast

var _pitch: float = 0.0


func _ready() -> void:
	add_to_group("player")
	floor_max_angle = PI
	floor_stop_on_slope = false
	floor_block_on_wall = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# Guinada (yaw) alrededor del eje Vector3.UP local del personaje
		rotate_object_local(Vector3.UP, -event.relative.x * mouse_sensitivity)
		# Cabeceo (pitch) aislado en el nodo Head y limitado a +-85 grados
		var max_pitch_rad: float = deg_to_rad(max_pitch_degrees)
		_pitch = clampf(_pitch - event.relative.y * mouse_sensitivity, -max_pitch_rad, max_pitch_rad)
		head.rotation.x = _pitch
	elif event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	var surface_normal: Vector3 = _sample_surface_normal()
	var grounded: bool = is_on_floor() or surface_ray.is_colliding()

	# Interpolar suavemente up_direction mediante slerp hacia la normal detectada
	if grounded:
		up_direction = up_direction.slerp(surface_normal, clampf(normal_align_speed * delta, 0.0, 1.0)).normalized()

	# Reconstruccion de base ortonormal libre de bloqueo de cardan
	_reconstruct_orthonormal_basis()

	# Descomposicion de la velocidad en componentes planares (tangenciales) y normales
	var normal_speed: float = velocity.dot(up_direction)
	var planar_velocity: Vector3 = velocity - up_direction * normal_speed

	# Entrada de movimiento proyectada en el plano tangente local
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var forward_dir: Vector3 = -global_transform.basis.z
	var right_dir: Vector3 = global_transform.basis.x
	var wish_dir: Vector3 = (right_dir * input_dir.x - forward_dir * input_dir.y)
	if wish_dir.length_squared() > 0.0001:
		wish_dir = wish_dir.normalized()
		planar_velocity = planar_velocity.move_toward(wish_dir * move_speed, acceleration * delta)
	else:
		planar_velocity = planar_velocity.move_toward(Vector3.ZERO, friction * delta)

	# Fisicas de adhesion a la superficie / gravedad local
	if grounded:
		if Input.is_action_just_pressed("jump"):
			normal_speed = jump_velocity
		else:
			# Fuerza constante hacia la superficie para evitar despegar en curvaturas convexas
			normal_speed = -adhesion_force
	else:
		normal_speed -= gravity * delta

	velocity = planar_velocity + up_direction * normal_speed
	move_and_slide()


func _sample_surface_normal() -> Vector3:
	if surface_ray.is_colliding():
		return surface_ray.get_collision_normal().normalized()
	if is_on_floor():
		return get_floor_normal().normalized()
	return up_direction


func _reconstruct_orthonormal_basis() -> void:
	var current_forward: Vector3 = -global_transform.basis.z
	var tangent_forward: Vector3 = current_forward - up_direction * current_forward.dot(up_direction)

	if tangent_forward.length_squared() < 0.0001:
		var current_right: Vector3 = global_transform.basis.x
		tangent_forward = up_direction.cross(current_right)

	tangent_forward = tangent_forward.normalized()
	var tangent_right: Vector3 = tangent_forward.cross(up_direction).normalized()
	tangent_forward = up_direction.cross(tangent_right).normalized()

	global_transform.basis = Basis(tangent_right, up_direction, -tangent_forward).orthonormalized()
