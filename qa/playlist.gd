extends SceneTree

var fails := 0
var game
var music
var settings

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	print("PASS " if ok else "FAIL ", description)
	if not ok:
		fails += 1

func wait_for_song(index: int) -> bool:
	var deadline := Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < deadline:
		if music.current == index and music.playing and music.requested < 0:
			return true
		await process_frame
	return false

func node_named(control: Node, name_text: String) -> Control:
	for child in control.get_children():
		if child is Control and child.accessibility_name == name_text:
			return child
		var match_node := node_named(child,name_text)
		if match_node:
			return match_node
	return null

func click_center(control: Control) -> void:
	var pos: Vector2 = control.get_global_rect().get_center()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.global_position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)

func run():
	game = load("res://voyage.tscn").instantiate()
	root.add_child(game)
	music = game.voyage_music
	settings = game.preferences
	var catalog: Array = music.CATALOG.SONGS
	game.menu_cmd("settings")
	settings.show_section("Audio")
	await process_frame
	check(settings.song_list.item_count == 27 and "Echoes" in settings.now_playing.text and not music.engaged, "title settings display the full list and default title recording")
	var skip: Button = node_named(settings.body, "Skip to next song")
	click_center(skip)
	check(await wait_for_song(0), "clicking Skip in title settings auditions the first song")
	settings.song_list.select(5)
	settings.song_list.item_selected.emit(5)
	check(await wait_for_song(5) and catalog[5].title in settings.now_playing.text, "choosing a title plays it immediately and updates Now playing")
	game.menu_cmd("back")
	check(game.title_theme.on_title and not music.playing and game.title_theme.credit.visible, "leaving the title's Audio settings restores Echoes")
	game.menu_cmd("begin")
	check(await wait_for_song(5), "the chosen starting song carries into New Game")
	game.menu_cmd("settings")
	settings.show_section("Audio")
	await process_frame
	await RenderingServer.frame_post_draw
	click_center(node_named(settings.body, "Skip to next song"))
	check(await wait_for_song(6), "Skip advances one place in the displayed order")
	for i in [1,22,9,24,3]:
		settings.song_list.select(i)
		settings.song_list.item_selected.emit(i)
	check(await wait_for_song(3), "rapid selections settle on the last choice")
	music.seek(18.0)
	game.menu_cmd("back")
	game.menu_cmd("resume")
	await process_frame
	check(music.current == 3 and music.get_playback_position() > 17.0, "closing settings preserves the current track and position")
	game.menu_cmd("settings")
	settings.show_section("Audio")
	var volume: HSlider = node_named(settings.body, "Music volume")
	var bus := AudioServer.get_bus_index(music.bus)
	var surf := AudioServer.get_bus_index(settings.bus_for("Ocean & surf", true))
	var surf_gain := AudioServer.get_bus_volume_linear(surf)
	volume.value = 0
	check(AudioServer.is_bus_mute(bus) and is_equal_approx(AudioServer.get_bus_volume_linear(surf), surf_gain), "Music volume mutes the playlist independently of surf")
	volume.value = 38
	check(is_equal_approx(AudioServer.get_bus_volume_linear(bus),0.38) and music.playing, "raising Music volume restores the same track")
	settings.song_list.item_selected.emit(26)
	check(await wait_for_song(26), "last entry plays")
	music.seek(music.stream.get_length()-0.3)
	check(await wait_for_song(0), "a real end-of-stream event wraps the last song to the first")
	music.seek(music.stream.get_length()-0.3)
	check(await wait_for_song(1), "the following recording advances automatically without an intermission")
	for i in catalog.size():
		game.choose_music(i)
		var playing: bool = await wait_for_song(i)
		check(playing and not music.stream.loop and absf(music.stream.get_length()-catalog[i].seconds) < 1.0, "playable full recording " + catalog[i].title)
	game.choose_music(8)
	await wait_for_song(8)
	music.seek(42.0)
	game.menu("pause")
	game.menu_cmd("title")
	check(not music.engaged and not music.playing, "returning to the title stops the voyage soundtrack")
	game.menu_cmd("continue")
	check(await wait_for_song(8) and music.get_playback_position() >= 41.5, "Continue resumes the saved song and playback position")
	game.menu_cmd("settings")
	settings.show_section("Audio")
	await process_frame
	await RenderingServer.frame_post_draw
	if OS.has_environment("PLAYLIST_SCREEN"):
		root.get_texture().get_image().save_jpg(OS.get_environment("PLAYLIST_SCREEN"), 0.92)
	game.menu_cmd("title")
	var old := ConfigFile.new()
	old.load(game.SAVE)
	old.erase_section("audio")
	old.save(game.SAVE)
	game.menu_cmd("continue")
	check(await wait_for_song(0), "older career saves start with the first song")
	print("PLAYLIST FINISHED ",fails)
	game.queue_free()
	await process_frame
	quit(1 if fails else 0)
