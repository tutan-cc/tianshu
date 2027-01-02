@tool
extends EditorScenePostImport
func _post_import(scene):
 for c in scene.find_children("*","MeshInstance3D",true,false):
  if str(c.name).begins_with("Auricle") or c.name=="Portrait":
   var mat=c.mesh.surface_get_material(0)
   if mat==null or mat.albedo_texture==null:continue
   var img=mat.albedo_texture.get_image()
   if img!=null and not img.has_mipmaps():
    if img.is_compressed():img.decompress()
    if img.generate_mipmaps()==OK:
     mat.albedo_texture=ImageTexture.create_from_image(img)
     mat.set_meta("has_prepared_mips",true)
     print("PREPARED_MIPS ",c.name)
 return scene
