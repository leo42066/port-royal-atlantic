extends RefCounted

static func run(game):
	var tree:SceneTree=game.get_tree()
	var folder:=OS.get_environment("PRA_AUTOSAVE_AUDIT")
	if not DirAccess.dir_exists_absolute(folder):
		tree.quit(2)
		return
	var log_file:=FileAccess.open(folder.path_join("WINDOWS-AUTOSAVE.txt"),FileAccess.WRITE)
	if log_file==null:
		tree.quit(2)
		return
	log_file.store_line("Started "+str(ProjectSettings.get_setting("application/config/version"))+" on "+OS.get_name())
	log_file.flush()
	game.new_game(10,0,2)
	game.muted=true
	var career:String=game.profiles.current
	var start:int=game.next_auto_ms-1800000
	if not game.write_save("manual"):
		tree.quit(2)
		return
	var manual:String=game.profiles.files(career,"manual-")[0]
	var digest:=FileAccess.get_sha256(manual)
	var minute:=0
	while Time.get_ticks_msec()-start<1840000:
		await tree.create_timer(1.,true,false,true).timeout
		var elapsed:=Time.get_ticks_msec()-start
		if elapsed>=60000*(minute+1):
			minute+=1
			log_file.store_line("minute=%d static_bytes=%d orphans=%d"%[minute,OS.get_static_memory_usage(),Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
			log_file.flush()
		var saves:Array=game.profiles.files(career,"auto-")
		if saves.is_empty():continue
		var ok:bool=elapsed>=1800000 and saves.size()==1 and FileAccess.get_sha256(manual)==digest and game.read_save(saves[0]) and game.profiles.current==career
		var outcome:="REALTIME elapsed_ms=%d autosaves=%d manual and reload=%s"%[elapsed,saves.size(),str(ok)]
		log_file.store_line(outcome)
		log_file.flush()
		print(outcome)
		tree.quit(0 if ok else 1)
		return
	log_file.store_line("FAIL no timed snapshot before deadline")
	log_file.flush()
	tree.quit(1)
