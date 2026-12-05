extends SceneTree
func _initialize():call_deferred("watch")
func watch():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g)
	var dir:String=get_script().resource_path.get_base_dir()
	var tester=load(dir.path_join("../game/review/measure.gd")).new()
	await tester.measure(g,20,dir.path_join("trip_fixture.json"))
