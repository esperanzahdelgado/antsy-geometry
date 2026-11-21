@tool
extends MeshInstance3D
class_name ManifoldGenerator

## Generador procedural de mallas y colisiones trimesh para variedades parametricas 3D.
## Extensible anadiendo nuevas entradas al enum ManifoldType y su metodo constructor.

enum ManifoldType {
	SPHERE,
	MOBIUS_STRIP,
}

@export var manifold_type: ManifoldType = ManifoldType.SPHERE:
	set(value):
		manifold_type = value
		generate_manifold()

@export_group("Sphere Parameters")
@export var sphere_radius: float = 12.0:
	set(value):
		sphere_radius = maxf(value, 1.0)
		if manifold_type == ManifoldType.SPHERE:
			generate_manifold()

@export var sphere_rings: int = 32:
	set(value):
		sphere_rings = maxi(value, 8)
		if manifold_type == ManifoldType.SPHERE:
			generate_manifold()

@export var sphere_radial_segments: int = 64:
	set(value):
		sphere_radial_segments = maxi(value, 12)
		if manifold_type == ManifoldType.SPHERE:
			generate_manifold()

@export_group("Mobius Strip Parameters")
@export var mobius_radius: float = 14.0:
	set(value):
		mobius_radius = maxf(value, 2.0)
		if manifold_type == ManifoldType.MOBIUS_STRIP:
			generate_manifold()

@export var mobius_width: float = 5.0:
	set(value):
		mobius_width = maxf(value, 0.5)
		if manifold_type == ManifoldType.MOBIUS_STRIP:
			generate_manifold()

@export var mobius_thickness: float = 0.6:
	set(value):
		mobius_thickness = maxf(value, 0.05)
		if manifold_type == ManifoldType.MOBIUS_STRIP:
			generate_manifold()

@export var u_segments: int = 160:
	set(value):
		u_segments = maxi(value, 24)
		if manifold_type == ManifoldType.MOBIUS_STRIP:
			generate_manifold()

@export var v_segments: int = 16:
	set(value):
		v_segments = maxi(value, 2)
		if manifold_type == ManifoldType.MOBIUS_STRIP:
			generate_manifold()


func _ready() -> void:
	generate_manifold()


func generate_manifold() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	match manifold_type:
		ManifoldType.SPHERE:
			_build_sphere(st)
		ManifoldType.MOBIUS_STRIP:
			_build_solidified_mobius(st)

	st.generate_normals()
	st.generate_tangents()
	mesh = st.commit()
	_rebuild_trimesh_collision()


func _rebuild_trimesh_collision() -> void:
	for child in get_children():
		if child is StaticBody3D:
			remove_child(child)
			child.queue_free()

	if mesh != null:
		create_trimesh_collision()


func _build_sphere(st: SurfaceTool) -> void:
	for i in range(sphere_rings):
		var v0: float = float(i) / float(sphere_rings)
		var v1: float = float(i + 1) / float(sphere_rings)
		var phi0: float = PI * v0
		var phi1: float = PI * v1

		for j in range(sphere_radial_segments):
			var u0: float = float(j) / float(sphere_radial_segments)
			var u1: float = float(j + 1) / float(sphere_radial_segments)
			var theta0: float = TAU * u0
			var theta1: float = TAU * u1

			var p00: Vector3 = _sphere_point(theta0, phi0)
			var p10: Vector3 = _sphere_point(theta1, phi0)
			var p01: Vector3 = _sphere_point(theta0, phi1)
			var p11: Vector3 = _sphere_point(theta1, phi1)

			_add_quad_cw(
				st,
				p00, p10, p11, p01,
				Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)
			)


func _sphere_point(theta: float, phi: float) -> Vector3:
	var sin_phi: float = sin(phi)
	return Vector3(
		sphere_radius * sin_phi * cos(theta),
		sphere_radius * cos(phi),
		sphere_radius * sin_phi * sin(theta)
	)


func _build_solidified_mobius(st: SurfaceTool) -> void:
	# Cinta de Mobius cerrada solidificada:
	# 1. Cara superior (+half_thick)
	# 2. Cara inferior (-half_thick, orden de vertices invertido)
	# 3. Pared del borde exterior (v = 1)
	# 4. Pared del borde interior (v = 0)
	var half_thick: float = mobius_thickness * 0.5

	# 1 y 2: Caras superior e inferior
	for i in range(u_segments):
		var u0: float = float(i) / float(u_segments)
		var u1: float = float(i + 1) / float(u_segments)

		for j in range(v_segments):
			var v0: float = float(j) / float(v_segments)
			var v1: float = float(j + 1) / float(v_segments)

			var top00: Vector3 = _mobius_point(u0, v0, half_thick)
			var top10: Vector3 = _mobius_point(u1, v0, half_thick)
			var top01: Vector3 = _mobius_point(u0, v1, half_thick)
			var top11: Vector3 = _mobius_point(u1, v1, half_thick)

			# Cara superior
			_add_quad_cw(
				st,
				top00, top01, top11, top10,
				Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0)
			)

			var bot00: Vector3 = _mobius_point(u0, v0, -half_thick)
			var bot10: Vector3 = _mobius_point(u1, v0, -half_thick)
			var bot01: Vector3 = _mobius_point(u0, v1, -half_thick)
			var bot11: Vector3 = _mobius_point(u1, v1, -half_thick)

			# Cara inferior (orden de vertices invertido)
			_add_quad_cw(
				st,
				bot00, bot10, bot11, bot01,
				Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)
			)

	# 3 y 4: Paredes en los bordes exterior (v = 1.0) e interior (v = 0.0)
	for i in range(u_segments):
		var u0: float = float(i) / float(u_segments)
		var u1: float = float(i + 1) / float(u_segments)

		# Borde exterior (v = 1.0)
		var out_top0: Vector3 = _mobius_point(u0, 1.0, half_thick)
		var out_top1: Vector3 = _mobius_point(u1, 1.0, half_thick)
		var out_bot0: Vector3 = _mobius_point(u0, 1.0, -half_thick)
		var out_bot1: Vector3 = _mobius_point(u1, 1.0, -half_thick)

		_add_quad_cw(
			st,
			out_top0, out_bot0, out_bot1, out_top1,
			Vector2(u0, 1.0), Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0)
		)

		# Borde interior (v = 0.0)
		var in_top0: Vector3 = _mobius_point(u0, 0.0, half_thick)
		var in_top1: Vector3 = _mobius_point(u1, 0.0, half_thick)
		var in_bot0: Vector3 = _mobius_point(u0, 0.0, -half_thick)
		var in_bot1: Vector3 = _mobius_point(u1, 0.0, -half_thick)

		_add_quad_cw(
			st,
			in_top0, in_top1, in_bot1, in_bot0,
			Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.0), Vector2(u0, 0.0)
		)


func _mobius_point(u: float, v: float, normal_offset: float) -> Vector3:
	var theta: float = TAU * u
	var half_twist: float = PI * u
	var w: float = (v - 0.5) * mobius_width

	var radial := Vector3(cos(theta), 0.0, sin(theta))
	var center: Vector3 = radial * mobius_radius

	var width_dir: Vector3 = radial * cos(half_twist) + Vector3.UP * sin(half_twist)
	var normal_dir: Vector3 = -radial * sin(half_twist) + Vector3.UP * cos(half_twist)

	return center + width_dir * w + normal_dir * normal_offset


func _add_quad_cw(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	uv_a: Vector2, uv_b: Vector2, uv_c: Vector2, uv_d: Vector2
) -> void:
	st.set_uv(uv_a)
	st.add_vertex(a)
	st.set_uv(uv_b)
	st.add_vertex(b)
	st.set_uv(uv_c)
	st.add_vertex(c)

	st.set_uv(uv_a)
	st.add_vertex(a)
	st.set_uv(uv_c)
	st.add_vertex(c)
	st.set_uv(uv_d)
	st.add_vertex(d)
