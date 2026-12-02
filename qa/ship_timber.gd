extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var g = load("res://voyage.tscn").instantiate()
	root.add_child(g)
	g.new_game(1, 0, 0)
	var life = g.ocean.life
	life.quiet = false
	life.running = true
	for key in ["hull0", "hull1", "rig0", "rig1"]:
		life.cue(key, g.eye.global_position, 0.08, 12.0)
		var stream: AudioStreamWAV = life.sample_cache.get(key)
		if not stream or stream.mix_rate!=32000 or stream.get_length()<0.8:
			push_error("Missing timber take " + key)
			quit(1)
			return
		var routed := false
		for voice in life.voices:
			if voice.stream==stream and voice.bus==&"Atlantic Ship & gear outside":
				routed=true
				voice.stop()
		if not routed:
			push_error("Ship & gear routing missing for " + key)
			quit(1)
			return
		print("TIMBER ",key," ",stream.get_length()," seconds")
	g.queue_free()
	await process_frame
	quit()
