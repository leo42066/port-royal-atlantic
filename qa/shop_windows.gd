extends SceneTree
## Compare the same corners of the shop glass from inside and outside the room.
const Crockery = preload("res://art/provision_crockery.gd")

func has_matching_glass(mesh:Mesh)->bool:
	var data:=mesh.surface_get_arrays(0)
	var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
	var indices:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var faces:Array[Dictionary]=[{},{}]
	for i in range(0,indices.size(),3):
		var a:=indices[i]
		var b:=indices[i+1]
		var c:=indices[i+2]
		var p:=vertices[a]
		# The glass box is 16 mm thick. Ignore its thin edges and the timber sash.
		if absf(p.z+6.863)>.009 or not is_equal_approx(p.z,vertices[b].z) or not is_equal_approx(p.z,vertices[c].z):
			continue
		if absf(p.x)>.52 or p.y<1.02 or p.y>2.16:
			continue
		var face:=faces[0 if p.z< -6.863 else 1]
		for index:int in [a,b,c]:
			var v:=vertices[index]
			var corner:=Vector2i(roundi(v.x*1000),roundi(v.y*1000))
			if face.has(corner) and not uv[index].is_equal_approx(face[corner]):return false
			face[corner]=uv[index]
	if faces[0].size()!=4 or faces[1].size()!=4:
		return false
	for corner in faces[0]:
		if not faces[1].has(corner):return false
		# Allow one texel of UV quantization in the imported atlas.
		if faces[0][corner].distance_to(faces[1][corner])>.00085:return false
	return true

func check(path:String,royal:bool)->bool:
	var scene:=load(path) as PackedScene
	var node:=scene.instantiate()
	var part:MeshInstance3D=node if node is MeshInstance3D else node.find_children("*","MeshInstance3D",true,false)[0]
	var shell:=Crockery.shop_shell(part.mesh,royal)
	var result:=has_matching_glass(shell)
	node.free()
	return result

func _initialize():
	var cities:Array=JSON.parse_string(FileAccess.get_file_as_string("res://data/cities.json"))
	var ok:=true
	for id in cities.size():
		var path:="res://architecture/%02d_shop.glb"%int(cities[id].palette)
		var passed:=check(path,false)
		print("Port ",id," shop window ",passed)
		ok=ok and passed
	var royal:=check("res://art/royal/shop.glb",true)
	print("Port Royal close-detail shop window ",royal)
	quit(0 if ok and royal else 1)
