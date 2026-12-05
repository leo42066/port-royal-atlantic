extends SceneTree
func _initialize():call_deferred("run")
func run():
	var list=JSON.parse_string(FileAccess.get_file_as_string("res://globe/buildings.json"))
	for entry in list.entries:
		var scene=load(entry.scene).instantiate()
		root.add_child(scene)
		scene.free()
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.new_game(92)
	for k in 20:await process_frame
	print("LIVE ",g.p," merchants ",g.traffic.ships.size())
	quit()
