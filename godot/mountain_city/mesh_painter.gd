extends RefCounted

var surface := SurfaceTool.new()


func _init() -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)


func triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color,
		uv: PackedVector2Array, flags: Vector2, normal := Vector3.ZERO) -> void:
	if normal == Vector3.ZERO:
		normal = (c - a).cross(b - a).normalized()
	var verts := PackedVector3Array([a,b,c])
	for i in 3:
		surface.set_color(tint)
		surface.set_normal(normal)
		surface.set_uv(uv[i])
		surface.set_uv2(flags)
		surface.add_vertex(verts[i])


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color,
		u_span: float, v_span: float, type := 0.0, seed := 0.0, normal := Vector3.ZERO) -> void:
	var uv := PackedVector2Array([Vector2.ZERO, Vector2(u_span,0), Vector2(u_span,v_span), Vector2(0,v_span)])
	var flags := Vector2(type,seed)
	triangle(a,b,c,tint,PackedVector2Array([uv[0],uv[1],uv[2]]),flags,normal)
	triangle(a,c,d,tint,PackedVector2Array([uv[0],uv[2],uv[3]]),flags,normal)


func wall(a: Vector2, b: Vector2, lower: float, upper: float, tint: Color,
		mode := 0.0, seed := 0.0) -> void:
	var tangent := (b-a).normalized()
	var outward := Vector3(tangent.y,0,-tangent.x)
	quad(Vector3(a.x,lower,a.y),Vector3(b.x,lower,b.y),
		Vector3(b.x,upper,b.y),Vector3(a.x,upper,a.y),tint,a.distance_to(b),upper-lower,mode,seed,outward)


func prism(ring: PackedVector2Array, low: float, high: float, sides: Color, top: Color,
		mode := 0.0, seed := 0.0, cap := true) -> void:
	for i in ring.size():
		wall(ring[i],ring[(i+1)%ring.size()],low,high,sides,mode,seed + i * 1.7)
	if cap:
		roof(ring,high,top)


func roof(ring: PackedVector2Array, y: float, tint: Color, mode := 0.0) -> void:
	var tris := Geometry2D.triangulate_polygon(ring)
	for i in range(0,tris.size(),3):
		var a := ring[tris[i]]
		var b := ring[tris[i+1]]
		var c := ring[tris[i+2]]
		triangle(Vector3(a.x,y,a.y),Vector3(b.x,y,b.y),Vector3(c.x,y,c.y),
			tint,PackedVector2Array([a,b,c]),Vector2(mode,0),Vector3.UP)


func place(parent: Node3D, node_name: String, mat: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	mesh.mesh = surface.commit()
	mesh.material_override = mat
	parent.add_child(mesh)
	return mesh
