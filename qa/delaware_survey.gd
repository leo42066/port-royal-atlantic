extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	var f=FileAccess.open(OS.get_environment("SURVEY")+"/bay.bin",FileAccess.WRITE)
	for y in range(-7200,7201,12):
		var row=PackedFloat32Array()
		for x in range(-7200,7201,12):row.append(g.atlas.height_at(g.atlas.ports[13].p+Vector2(x,y)))
		f.store_buffer(row.to_byte_array())
	quit()
