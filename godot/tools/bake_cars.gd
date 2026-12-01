extends SceneTree

const MODELS := [
	["free_1972_datsun_240k_gt", Color(0.72, 0.16, 0.14)],
	["free_1975_porsche_911_930_turbo", Color(0.55, 0.56, 0.58)],
	["free_porsche_911_carrera_4s", Color(0.86, 0.68, 0.20)],
	["free_gmc_motorhome_reimagined_low_poly", Color(0.88, 0.88, 0.86)],
]

func _init() -> void:
	await process_frame
	for entry in MODELS:
		var base: String = entry[0]
		var body_col: Color = entry[1]
		var ps := load("res://art/models/cars2/%s.glb" % base) as PackedScene
		if ps == null:
			print("[bake] 失败 ", base); continue
		var model := ps.instantiate() as Node3D
		get_root().add_child(model)
		await process_frame
		var out := ArrayMesh.new()
		for m in model.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null:
				continue
			var xf := mi.global_transform
			for si in range(mi.mesh.get_surface_count()):
				var arrays := mi.mesh.surface_get_arrays(si)
				if arrays.is_empty():
					continue
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				for i in range(verts.size()):
					verts[i] = xf * verts[i]
				for i in range(norms.size()):
					norms[i] = (xf.basis * norms[i]).normalized()
				arrays[Mesh.ARRAY_VERTEX] = verts
				arrays[Mesh.ARRAY_NORMAL] = norms
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				var mat := mi.mesh.surface_get_material(si) as StandardMaterial3D
				var use: StandardMaterial3D = null
				if mat != null:
					use = mat.duplicate() as StandardMaterial3D
					var nm := str(mat.resource_name).to_lower()
					var is_body: bool = (nm.contains("paint") and not nm.contains("black")) or nm.contains("clay") or nm.contains("body")
					var keep: bool = nm.contains("glass") or nm.contains("window") or nm.contains("light") or nm.contains("tire") or nm.contains("rubber") or nm.contains("alloy") or nm.contains("chrome") or nm.contains("license") or nm.contains("interior") or nm.contains("plastic")
					if is_body and not keep:
						use.albedo_color = body_col
						use.metallic = 0.15
						use.roughness = 0.32
					elif use.metallic > 0.5 and not nm.contains("glass"):
						use.metallic = 0.35
						use.roughness = maxf(use.roughness, 0.45)
				out.surface_set_material(out.get_surface_count() - 1, use)
		var err := ResourceSaver.save(out, "res://art/models/cars2/%s_merged.res" % base)
		print("[bake] ", base, " surfaces=", out.get_surface_count(), " err=", err)
		model.queue_free()
	quit(0)