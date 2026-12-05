extends SceneTree
func _initialize():run.call_deferred()
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false);g.inspecting=true;g.new_game()
	var sound=g.offshore;var here:Vector2=sound.RIDGE;var p=here+Vector2(400.,0.)
	var chart=Image.new();chart.load_png_from_buffer(FileAccess.get_file_as_bytes("res://americas/chart.map"))
	var at:Vector2=(here-g.atlas.origins)/48.
	var col:Color=chart.get_pixelv(Vector2i(at))
	var ok:bool=g.atlas.height_at(here)>65. and g.atlas.height_at(p)<-3. and col.b>col.r
	sound.step(here+Vector2(980.,0.),100.,false)
	ok=ok and sound.waiting<0
	sound.step(p,100.,false);sound.step(p,188.,false);ok=ok and sound.calls==1 and sound.stream and sound.stream.get_length()>6.
	var save=sound.snapshot();sound.restore(save);sound.step(p,300.,false)
	ok=ok and sound.calls==0 and sound.eligible==save.eligible
	print("OFFSHORE ",ok);quit(0 if ok else 1)
