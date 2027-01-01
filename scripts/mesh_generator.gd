class_name MeshGenerator
extends RefCounted
## Builds the maze wall & floor meshes with exact per-tile UVs, tangents,
## subtle 3D 45-degree beveled wall crowns for crisp sunlit architectural
## ridges, and wrapped 3D visual extensions past open warp-tunnel edges.

const TILE := 2.0
const BEVEL := 0.085


static func mesh_from_height_map(walls: Array[PackedByteArray]) -> Mesh:
	return _build_wrapped_mesh(walls, 2, 0, false)


static func mesh_from_height_map_wrapped(walls: Array[PackedByteArray], ext_x: int = 14, ext_z: int = 0) -> Mesh:
	return _build_wrapped_mesh(walls, ext_x, ext_z, true)


static func _build_wrapped_mesh(walls: Array[PackedByteArray], ext_x: int, ext_z: int, beveled: bool) -> Mesh:
	var width := walls[0].size()
	var height := walls.size()
	var x_min := -ext_x
	var x_max := width + ext_x
	var z_min := -ext_z
	var z_max := height + ext_z

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var is_w := func(x: int, z: int) -> bool:
		return walls[posmod(z, height)][posmod(x, width)] != 0

	var b := BEVEL if beveled else 0.0

	# Horizontal faces (floors at y=0, inset wall roof caps at y=TILE)
	for x in range(x_min, x_max):
		for z in range(z_min, z_max):
			var cur: bool = is_w.call(x, z)
			if not cur:
				var v0 := Vector3(x * TILE, 0.0, z * TILE)
				var v1 := Vector3((x + 1) * TILE, 0.0, z * TILE)
				var v2 := Vector3(x * TILE, 0.0, (z + 1) * TILE)
				var v3 := Vector3((x + 1) * TILE, 0.0, (z + 1) * TILE)
				_add_quad(st, v0, v1, v2, v3, Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector3.UP)
			else:
				# Inset exposed edges of the roof cap by `b` to meet the 45-deg crown bevels cleanly
				var in_l := b if not is_w.call(x - 1, z) else 0.0
				var in_r := b if not is_w.call(x + 1, z) else 0.0
				var in_f := b if not is_w.call(x, z - 1) else 0.0
				var in_b := b if not is_w.call(x, z + 1) else 0.0
				var x0 := x * TILE + in_l
				var x1 := (x + 1) * TILE - in_r
				var z0 := z * TILE + in_f
				var z1 := (z + 1) * TILE - in_b
				_add_quad(
					st,
					Vector3(x0, TILE, z0), Vector3(x1, TILE, z0),
					Vector3(x0, TILE, z1), Vector3(x1, TILE, z1),
					Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1),
					Vector3.UP
				)

	# Vertical wall faces + 45-degree beveled crown strips
	var wall_top := TILE - b
	for x in range(x_min, x_max):
		for z in range(z_min, z_max):
			var cur: bool = is_w.call(x, z)
			if x + 1 < x_max:
				var nx: bool = is_w.call(x + 1, z)
				if cur != nx:
					var wx := (x + 1) * TILE
					var z0 := z * TILE
					var z1 := (z + 1) * TILE
					if cur:
						# Face points +X (wall is at x, open at x+1)
						_add_quad(
							st,
							Vector3(wx, wall_top, z1), Vector3(wx, wall_top, z0),
							Vector3(wx, 0.0, z1), Vector3(wx, 0.0, z0),
							Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1),
							Vector3.RIGHT
						)
						if b > 0.0:
							var zb0 := z0 + (b if not is_w.call(x, z - 1) else 0.0)
							var zb1 := z1 - (b if not is_w.call(x, z + 1) else 0.0)
							var bn := Vector3(1.0, 1.0, 0.0).normalized()
							_add_quad(
								st,
								Vector3(wx - b, TILE, zb1), Vector3(wx - b, TILE, zb0),
								Vector3(wx, wall_top, z1), Vector3(wx, wall_top, z0),
								Vector2(0, 0), Vector2(1, 0), Vector2(0, 0.08), Vector2(1, 0.08),
								bn
							)
					else:
						# Face points -X (open at x, wall at x+1)
						_add_quad(
							st,
							Vector3(wx, wall_top, z0), Vector3(wx, wall_top, z1),
							Vector3(wx, 0.0, z0), Vector3(wx, 0.0, z1),
							Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1),
							Vector3.LEFT
						)
						if b > 0.0:
							var zb0 := z0 + (b if not is_w.call(x + 1, z - 1) else 0.0)
							var zb1 := z1 - (b if not is_w.call(x + 1, z + 1) else 0.0)
							var bn := Vector3(-1.0, 1.0, 0.0).normalized()
							_add_quad(
								st,
								Vector3(wx + b, TILE, zb0), Vector3(wx + b, TILE, zb1),
								Vector3(wx, wall_top, z0), Vector3(wx, wall_top, z1),
								Vector2(0, 0), Vector2(1, 0), Vector2(0, 0.08), Vector2(1, 0.08),
								bn
							)
			if z + 1 < z_max:
				var nz: bool = is_w.call(x, z + 1)
				if cur != nz:
					var wz := (z + 1) * TILE
					var x0 := x * TILE
					var x1 := (x + 1) * TILE
					if cur:
						# Face points +Z (wall at z, open at z+1)
						_add_quad(
							st,
							Vector3(x0, wall_top, wz), Vector3(x1, wall_top, wz),
							Vector3(x0, 0.0, wz), Vector3(x1, 0.0, wz),
							Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1),
							Vector3.BACK
						)
						if b > 0.0:
							var xb0 := x0 + (b if not is_w.call(x - 1, z) else 0.0)
							var xb1 := x1 - (b if not is_w.call(x + 1, z) else 0.0)
							var bn := Vector3(0.0, 1.0, 1.0).normalized()
							_add_quad(
								st,
								Vector3(xb0, TILE, wz - b), Vector3(xb1, TILE, wz - b),
								Vector3(x0, wall_top, wz), Vector3(x1, wall_top, wz),
								Vector2(0, 0), Vector2(1, 0), Vector2(0, 0.08), Vector2(1, 0.08),
								bn
							)
					else:
						# Face points -Z (open at z, wall at z+1)
						_add_quad(
							st,
							Vector3(x1, wall_top, wz), Vector3(x0, wall_top, wz),
							Vector3(x1, 0.0, wz), Vector3(x0, 0.0, wz),
							Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1),
							Vector3.FORWARD
						)
						if b > 0.0:
							var xb0 := x0 + (b if not is_w.call(x - 1, z + 1) else 0.0)
							var xb1 := x1 - (b if not is_w.call(x + 1, z + 1) else 0.0)
							var bn := Vector3(0.0, 1.0, -1.0).normalized()
							_add_quad(
								st,
								Vector3(xb1, TILE, wz + b), Vector3(xb0, TILE, wz + b),
								Vector3(x1, wall_top, wz), Vector3(x0, wall_top, wz),
								Vector2(0, 0), Vector2(1, 0), Vector2(0, 0.08), Vector2(1, 0.08),
								bn
							)

	st.generate_tangents()
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	return mesh


## Ghost-house traversable barrier cubes with clean UVs & tangents.
static func mesh_cubes_from_height_map(height_map: Array[PackedByteArray]) -> Mesh:
	var width := height_map[0].size()
	var height := height_map.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for x in width:
		for z in height:
			if height_map[z][x]:
				var v0 := Vector3(x * TILE, TILE, z * TILE)
				var v1 := Vector3((x + 1) * TILE, TILE, z * TILE)
				var v2 := Vector3(x * TILE, TILE, (z + 1) * TILE)
				var v3 := Vector3((x + 1) * TILE, TILE, (z + 1) * TILE)
				_add_quad(st, v0, v1, v2, v3, Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector3.UP)

	for x in width:
		for z in height:
			var cur := height_map[z][x] != 0
			if x + 1 < width and cur != (height_map[z][x + 1] != 0):
				var wx := (x + 1) * TILE
				var z0 := z * TILE
				var z1 := (z + 1) * TILE
				if cur:
					_add_quad(st, Vector3(wx, TILE, z1), Vector3(wx, TILE, z0), Vector3(wx, 0.0, z1), Vector3(wx, 0.0, z0), Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector3.RIGHT)
				else:
					_add_quad(st, Vector3(wx, TILE, z0), Vector3(wx, TILE, z1), Vector3(wx, 0.0, z0), Vector3(wx, 0.0, z1), Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector3.LEFT)
			if z + 1 < height and cur != (height_map[z + 1][x] != 0):
				var wz := (z + 1) * TILE
				var x0 := x * TILE
				var x1 := (x + 1) * TILE
				if cur:
					_add_quad(st, Vector3(x0, TILE, wz), Vector3(x1, TILE, wz), Vector3(x0, 0.0, wz), Vector3(x1, 0.0, wz), Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector3.BACK)
				else:
					_add_quad(st, Vector3(x1, TILE, wz), Vector3(x0, TILE, wz), Vector3(x1, 0.0, wz), Vector3(x0, 0.0, wz), Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector3.FORWARD)

	st.generate_tangents()
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	return mesh


static func _add_quad(st: SurfaceTool, tl: Vector3, tr: Vector3, bl: Vector3, br: Vector3, uv_tl: Vector2, uv_tr: Vector2, uv_bl: Vector2, uv_br: Vector2, n: Vector3) -> void:
	st.set_normal(n); st.set_uv(uv_tl); st.add_vertex(tl)
	st.set_normal(n); st.set_uv(uv_tr); st.add_vertex(tr)
	st.set_normal(n); st.set_uv(uv_bl); st.add_vertex(bl)

	st.set_normal(n); st.set_uv(uv_tr); st.add_vertex(tr)
	st.set_normal(n); st.set_uv(uv_br); st.add_vertex(br)
	st.set_normal(n); st.set_uv(uv_bl); st.add_vertex(bl)
