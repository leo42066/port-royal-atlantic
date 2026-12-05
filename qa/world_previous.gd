extends SceneTree
func _initialize():call_deferred("start")
func start():
	var g=load("res://voyage.tscn").instantiate()
	root.add_child(g);await process_frame
	g.new_game(15)
	g.econ.money=1335
	g.econ.accept(0)
	if not g.write_save() or g.econ.packages.size()<1:quit(1);return
	quit()
