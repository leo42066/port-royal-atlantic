extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var game=load("res://voyage.tscn").instantiate()
	root.add_child(game)
	game.new_game(10,0,2)
	game.muted=true
	game.set_process(false)
	game.set_physics_process(false)
	var start:int=game.next_auto_ms-1800000
	var manual_ok:bool=game.write_save("manual")
	if not manual_ok:quit(1);return
	var career:String=game.profiles.current
	while Time.get_ticks_msec()-start < 1820000:
		await create_timer(1.).timeout
		game._physics_process(1.)
		var saves=game.profiles.files(career,"auto-")
		if not saves.is_empty():
			var elapsed:int=Time.get_ticks_msec()-start
			var ok:bool=elapsed>=1799000 and elapsed<1820000 and game.profiles.files(career,"manual-").size()==1 and game.read_save(saves[0])
			print("REALTIME elapsed_ms=",elapsed," autosaves=",saves.size()," manual and reload=",ok)
			game.free();quit(0 if ok else 1);return
	game.free();quit(1)
