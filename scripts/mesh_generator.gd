class_name MeshGenerator
extends RefCounted
## Port of MeshGenerator.cs: builds the maze wall meshes from a bool heightmap.
## MeshFromHeightMap -> walls; MeshCubesFromHeightMap -> ghost-house (floor only).

const TILE := 2.0


## Port of MeshFromHeightMap.
static func mesh_from_height_map(walls: Array[PackedByteArray]) -> Mesh:
	var width := walls[0].size()
	var height := walls.size()
	var verts: PackedVector3Array = []
	var tris: PackedInt32Array = []
	var i := 0

	for x in width:
		for z in height:
			var y := 1.0 if walls[z][x] else 0.0
			verts.append(Vector3(x, y, z) * TILE)
			verts.append(Vector3(x + 1, y, z) * TILE)
			verts.append(Vector3(x, y, z + 1) * TILE)
			verts.append(Vector3(x + 1, y, z + 1) * TILE)
			# Clockwise winding viewed from +Y (Godot front face).
			tris.append_array([0 + i * 4, 1 + i * 4, 2 + i * 4, 1 + i * 4, 3 + i * 4, 2 + i * 4])
			i += 1

	for x in width:
		for z in height:
			if x + 1 < width:
				if walls[z][x] != walls[z][x + 1]:
					verts.append(Vector3(x + 1, 0, z + 1) * TILE)
					verts.append(Vector3(x + 1, 0, z) * TILE)
					verts.append(Vector3(x + 1, 1, z + 1) * TILE)
					verts.append(Vector3(x + 1, 1, z) * TILE)
					if walls[z][x]:
						# Wall is on -X side -> face points +X
						tris.append_array([0 + i * 4, 2 + i * 4, 1 + i * 4, 2 + i * 4, 3 + i * 4, 1 + i * 4])
					else:
						# Wall is on +X side -> face points -X
						tris.append_array([1 + i * 4, 2 + i * 4, 0 + i * 4, 1 + i * 4, 3 + i * 4, 2 + i * 4])
					i += 1
			if z + 1 < height:
				if walls[z][x] != walls[z + 1][x]:
					verts.append(Vector3(x, 0, z + 1) * TILE)
					verts.append(Vector3(x + 1, 0, z + 1) * TILE)
					verts.append(Vector3(x, 1, z + 1) * TILE)
					verts.append(Vector3(x + 1, 1, z + 1) * TILE)
					if walls[z][x]:
						# Wall is on -Z side -> face points +Z
						tris.append_array([0 + i * 4, 2 + i * 4, 1 + i * 4, 2 + i * 4, 3 + i * 4, 1 + i * 4])
					else:
						# Wall is on +Z side -> face points -Z
						tris.append_array([1 + i * 4, 2 + i * 4, 0 + i * 4, 1 + i * 4, 3 + i * 4, 2 + i * 4])
					i += 1

	return _build_array_mesh(verts, tris)


## Port of MeshCubesFromHeightMap (ghost house: top + side faces).
static func mesh_cubes_from_height_map(height_map: Array[PackedByteArray]) -> Mesh:
	var width := height_map[0].size()
	var height := height_map.size()
	var verts: PackedVector3Array = []
	var tris: PackedInt32Array = []
	var i := 0

	for x in width:
		for z in height:
			if height_map[z][x]:
				verts.append(Vector3(x, 1, z) * TILE)
				verts.append(Vector3(x + 1, 1, z) * TILE)
				verts.append(Vector3(x, 1, z + 1) * TILE)
				verts.append(Vector3(x + 1, 1, z + 1) * TILE)
				tris.append_array([0 + i * 4, 1 + i * 4, 2 + i * 4, 1 + i * 4, 3 + i * 4, 2 + i * 4])
				i += 1

	for x in width:
		for z in height:
			if x + 1 < width:
				if height_map[z][x] != height_map[z][x + 1]:
					verts.append(Vector3(x + 1, 0, z + 1) * TILE)
					verts.append(Vector3(x + 1, 0, z) * TILE)
					verts.append(Vector3(x + 1, 1, z + 1) * TILE)
					verts.append(Vector3(x + 1, 1, z) * TILE)
					if height_map[z][x]:
						tris.append_array([0 + i * 4, 2 + i * 4, 1 + i * 4, 2 + i * 4, 3 + i * 4, 1 + i * 4])
					else:
						tris.append_array([1 + i * 4, 2 + i * 4, 0 + i * 4, 1 + i * 4, 3 + i * 4, 2 + i * 4])
					i += 1
			if z + 1 < height:
				if height_map[z][x] != height_map[z + 1][x]:
					verts.append(Vector3(x, 0, z + 1) * TILE)
					verts.append(Vector3(x + 1, 0, z + 1) * TILE)
					verts.append(Vector3(x, 1, z + 1) * TILE)
					verts.append(Vector3(x + 1, 1, z + 1) * TILE)
					if height_map[z][x]:
						tris.append_array([0 + i * 4, 2 + i * 4, 1 + i * 4, 2 + i * 4, 3 + i * 4, 1 + i * 4])
					else:
						tris.append_array([1 + i * 4, 2 + i * 4, 0 + i * 4, 1 + i * 4, 3 + i * 4, 2 + i * 4])
					i += 1

	return _build_array_mesh(verts, tris)


## Port of MinimapMeshFromHeighMap (a flat plane with UVs 0..1).
static func minimap_mesh(width: int, height: int) -> Mesh:
	var verts := PackedVector3Array([
		Vector3(0, 0, 0),
		Vector3(width, 0, 0) * TILE,
		Vector3(0, 0, height) * TILE,
		Vector3(width, 0, height) * TILE
	])
	# Clockwise viewed from +Y so the top-down minimap camera sees the front face.
	var tris := PackedInt32Array([0, 1, 2, 1, 3, 2])
	var uvs := PackedVector2Array([
		Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)
	])
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for t in tris:
		st.set_uv(uvs[t])
		st.add_vertex(verts[t])
	st.commit(mesh)
	return mesh


static func _build_array_mesh(verts: PackedVector3Array, tris: PackedInt32Array) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, tris.size(), 3):
		var a := verts[tris[t]]
		var b := verts[tris[t + 1]]
		var c := verts[tris[t + 2]]
		# For clockwise front-face winding in right-handed coords, outward normal is (c - a) x (b - a).
		var n := (c - a).cross(b - a)
		if n.length_squared() > 0.0:
			n = n.normalized()
		for v in [a, b, c]:
			st.set_normal(n)
			st.add_vertex(v)
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	return mesh
