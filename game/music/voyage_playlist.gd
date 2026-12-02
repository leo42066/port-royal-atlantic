extends AudioStreamPlayer

signal track_changed

const CATALOG = preload("res://music/voyage_catalog.gd")
var current := -1
var requested := -1
var start_seconds := 0.0
var engaged := false
var loading := -1
var buffered := -1
var next_stream: AudioStreamMP3
var unavailable := {}

func _ready() -> void:
	finished.connect(_track_ended)
	set_process(false)

func next_index(index: int) -> int:
	return (index + 1) % CATALOG.SONGS.size()

func select_track(index: int, seconds: float = 0.0) -> void:
	if index < 0 or index >= CATALOG.SONGS.size():
		return
	engaged = true
	requested = index
	start_seconds = maxf(seconds, 0.0)
	_schedule()

func skip() -> void:
	select_track(next_index(requested if requested >= 0 else current))

func _track_ended() -> void:
	if engaged and requested < 0:
		skip()

func leave() -> void:
	engaged = false
	stop()
	stream = null
	current = -1
	requested = -1
	buffered = -1
	next_stream = null
	track_changed.emit()

func _path(index: int) -> String:
	return "res://music/voyage/%s.res" % CATALOG.SONGS[index].slug

func _schedule() -> void:
	if not engaged:
		return
	# A manual selection takes precedence over the next song being prefetched.
	if requested >= 0 and buffered == requested and next_stream != null:
		stream = next_stream
		next_stream = null
		buffered = -1
		current = requested
		requested = -1
		volume_db = CATALOG.SONGS[current].gain_db
		play(start_seconds if start_seconds < stream.get_length() else 0.0)
		track_changed.emit()
	if loading >= 0:
		return
	var wanted := requested if requested >= 0 else next_index(current)
	for count in CATALOG.SONGS.size():
		if not unavailable.has(wanted):
			break
		wanted = next_index(wanted)
	if unavailable.has(wanted):
		leave()
		return
	if requested >= 0 and requested != wanted:
		requested = wanted
		start_seconds = 0.0
	if buffered == wanted:
		# A failed track may have redirected the request to the buffered successor.
		if requested == wanted:
			_schedule()
		return
	next_stream = null
	buffered = -1
	if ResourceLoader.load_threaded_request(_path(wanted), "AudioStreamMP3") == OK:
		loading = wanted
		set_process(true)
	else:
		_unavailable(wanted)

func _unavailable(index: int) -> void:
	unavailable[index] = true
	push_warning("Could not play soundtrack recording: " + CATALOG.SONGS[index].title)
	call_deferred("_schedule")

func _process(_dt: float) -> void:
	var path := _path(loading)
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var index := loading
	loading = -1
	set_process(false)
	var resource: AudioStreamMP3
	if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		resource = ResourceLoader.load_threaded_get(path) as AudioStreamMP3
	if not engaged:
		return
	if resource == null:
		_unavailable(index)
		return
	buffered = index
	next_stream = resource
	_schedule()

func snapshot() -> Dictionary:
	var index := requested if requested >= 0 else current
	if index < 0:
		return {}
	var position := start_seconds if requested >= 0 else get_playback_position()
	return {"track": CATALOG.SONGS[index].slug, "seconds": position}

func restore(state: Dictionary) -> void:
	var index := 0
	var seconds := 0.0
	for i in CATALOG.SONGS.size():
		if CATALOG.SONGS[i].slug == state.get("track", ""):
			index = i
			var value = state.get("seconds", 0.0)
			if (value is float or value is int) and is_finite(float(value)):
				seconds = float(value)
			break
	select_track(index, seconds)

func _exit_tree() -> void:
	set_process(false)
	engaged = false
	stop()
	stream = null
	next_stream = null
	if loading >= 0:
		ResourceLoader.load_threaded_get(_path(loading))
		loading = -1
