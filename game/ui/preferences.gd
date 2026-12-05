extends PanelContainer
const CoastalAudio = preload("res://weather/coastal_audio.gd")
const PATH="user://options.cfg"
const SECTIONS=["Graphics","Audio","Controls","Gameplay","HUD"]
const MUSIC_BUS := &"Atlantic Music"
const TRACKS={"Ocean & surf":40,"Wind":62,"Rain & thunder":60,"Birds":65,"Church bells":55,"Ship & gear":75}
const PRESETS={"Low":[72,"Low","Off",false],"Balanced":[90,"Medium","Medium",true],"High":[100,"High","High",true]}
const SOUNDS={"Ocean & surf":"assets/sea","Wind":"assets/wind","Rain & thunder":"assets/rain","Birds":"environment/sounds/gull0","Church bells":"environment/sounds/boston-0","Ship & gear":"environment/sounds/rig0"}
var game
var ui
var cfg:=ConfigFile.new()
var section:="Graphics"
var body:=VBoxContainer.new()
var side:=VBoxContainer.new()
var preview:=AudioStreamPlayer.new()
var stop_timer:=Timer.new()
var thunder_preview:=AudioStreamPlayer.new()
var thunder_timer:=Timer.new()
var context:="At sea"
var listening:=""
var search:LineEdit
var controls_box:VBoxContainer
var group:="All"
var controls_query:=""
var audio_buses:Array[StringName]=[]
var bound:=false
var probability_slider:HSlider
var song_list: ItemList
var now_playing: Label

func value(key:String,fallback:Variant) -> Variant:return cfg.get_value("preferences",key,fallback)
func put(key:String,v:Variant):cfg.set_value("preferences",key,v)
func persist():
	if cfg.save(PATH)!=OK:ui.message("Settings changed for this session. Could not save preferences.")
func setup(voyage):
	game=voyage;ui=game.ui;ui.root.add_child(self)
	cfg.load(PATH)
	if not cfg.has_section_key("preferences","Preset"):
		# Keep graphics and audio choices made in earlier releases.
		set_preset("Low" if cfg.get_value("view","low",false) else "High" if cfg.has_section_key("view","low") else "Balanced")
		put("Camera roll",cfg.get_value("view","roll",true))
		put("Mute",cfg.get_value("view","mute",false))
		put("Church bells",roundi(100*float(cfg.get_value("sound","bells",.55))))
	if AudioServer.get_bus_index(MUSIC_BUS) == -1:
		AudioServer.add_bus()
		var music_index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(music_index, MUSIC_BUS)
		AudioServer.set_bus_send(music_index, &"Master")
		audio_buses.append(MUSIC_BUS)
	for key in TRACKS:
		for exterior in [false,true]:
			var route:=bus_for(key,exterior)
			AudioServer.add_bus()
			var idx:=AudioServer.bus_count-1
			AudioServer.set_bus_name(idx,route)
			AudioServer.set_bus_send(idx,game.ocean.sound.weather_bus if exterior else &"Master")
			audio_buses.append(route)
	var routing=["Ocean & surf","Wind","Rain & thunder","Ocean & surf","Rain & thunder","Ocean & surf"]
	for i in routing.size():game.ocean.sound.voices[i].bus=bus_for(routing[i],i!=4)
	game.ocean.sound.deck_patter.bus=bus_for("Rain & thunder",true)
	game.ocean.lightning.weather_bus=bus_for("Rain & thunder",true)
	game.ocean.life.bell_gain=1.
	game.voyage_music.track_changed.connect(refresh_song)
	bound=true
	custom_minimum_size=Vector2(784,486)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_MINSIZE)
	grow_horizontal=Control.GROW_DIRECTION_BOTH;grow_vertical=Control.GROW_DIRECTION_BOTH
	offset_left=-396;offset_right=396;offset_top=-250;offset_bottom=250
	add_theme_stylebox_override("panel",ui.panel_style(ui.PANEL))
	var layout:=VBoxContainer.new();layout.add_theme_constant_override("separation",9);add_child(layout)
	ui.label(layout,"CAPTAIN’S JOURNAL",12,ui.GOLD)
	var title:Label=ui.label(layout,"Settings",32);title.add_theme_font_override("font",ui.title_font)
	layout.add_child(HSeparator.new())
	var panes:=HBoxContainer.new();panes.add_theme_constant_override("separation",22);panes.size_flags_vertical=Control.SIZE_EXPAND_FILL;layout.add_child(panes);panes.add_child(side)
	side.custom_minimum_size.x=133
	for name_text in SECTIONS:
		var btn:Button=ui.button(side,name_text,"");btn.toggle_mode=true;btn.pressed.connect(show_section.bind(name_text))
	var scroll:=ScrollContainer.new();scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	panes.add_child(scroll);scroll.add_child(body);body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	ui.button(layout,"Esc   ·   Back","back")
	add_child(thunder_preview)
	add_child(thunder_timer)
	thunder_timer.one_shot=true
	thunder_preview.stream=game.ocean.lightning.THUNDER
	thunder_timer.timeout.connect(func():thunder_preview.play())
	add_child(preview);add_child(stop_timer);stop_timer.one_shot=true;stop_timer.wait_time=2.8;stop_timer.timeout.connect(stop_sample)
	visibility_changed.connect(func():if not visible:stop_sample())
	apply_graphics();apply_audio();apply_hud()
	game.ocean.surface_weather.probability=clampi(value("Rain probability",25),0,100)
	hide()

func bus_for(channel:String,outside:bool) -> StringName:
	return StringName("Atlantic "+channel+(" outside" if outside else " local"))

func _exit_tree():
	for bus in audio_buses:
		var idx:=AudioServer.get_bus_index(bus)
		if idx>0:AudioServer.remove_bus(idx)

func show_section(name_text:String):
	stop_sample()
	song_list = null
	now_playing = null
	section=name_text
	for node in body.get_children():body.remove_child(node);node.queue_free()
	for btn in side.get_children():btn.set_pressed_no_signal(btn.text==section)
	var title:Label=ui.label(body,section,25);title.add_theme_font_override("font",ui.title_font)
	match section:
		"Graphics":
			choice("Preset",["Low","Balanced","High","Custom"],value("Preset","Balanced"))
			choice("Render scale",["72%","80%","90%","100%"],str(value("Render scale",90))+"%")
			choice("Cloud detail",["Low","Medium","High","Native 4K"],value("Cloud detail","Medium"))
			if RenderingServer.get_current_rendering_method()!="forward_plus":note("Volumetric cloud detail applies in the Forward+ renderer.")
			elif value("Cloud detail","Medium")=="Native 4K":note("Uses full-resolution clouds. For native 4K, use a 3840 × 2160 window and 100% render scale.")
			choice("Shadow detail",["Off","Medium","High"],value("Shadow detail","Medium"))
			check_box("Harbor reflections",value("Harbor reflections",true))
			check_box("Camera roll",game.roll)
			check_box("Show frame rate",game.fps)
		"Gameplay":
			probability_slider=slider("Rain probability",game.ocean.surface_weather.probability)
			note("Chance that the next weather system brings rain. 0% gives dry arrivals and 100% gives rainy arrivals. A front already overhead runs its course.")
		"HUD":
			choice("Survival bars",["Labeled","Compact"],value("Survival bars","Labeled"))
			check_box("Show percentages",value("Show percentages",true))
		"Audio":
			check_box("Mute",game.muted)
			slider("Master volume",value("Master volume",78))
			slider("Music volume", value("Music volume", 100))
			music_controls()
			choice("Listen from",["At sea","On the quay","Indoors"],context)
			for key in TRACKS:slider(key,value(key,TRACKS[key]),true)
		"Controls":
			var filter:=HBoxContainer.new();body.add_child(filter)
			search=LineEdit.new();search.placeholder_text="Find a control…";search.text=controls_query;search.size_flags_horizontal=Control.SIZE_EXPAND_FILL;filter.add_child(search)
			var groups:=OptionButton.new();filter.add_child(groups)
			var names:=["All","Sailing","On foot","Cargo","Fishing","General"]
			for k in names:groups.add_item(k)
			groups.select(names.find(group))
			groups.item_selected.connect(func(index):group=names[index];fill_controls())
			search.text_changed.connect(func(q):controls_query=q;fill_controls())
			ui.button(body,"Remap fishing controls","fish_keys")
			controls_box=VBoxContainer.new();body.add_child(controls_box);fill_controls()
	show()

func row(caption:String) -> HBoxContainer:
	var line:=HBoxContainer.new();line.custom_minimum_size.y=32;body.add_child(line)
	var lab:Label=ui.label(line,caption,16);lab.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return line
func note(text:String):
	var lab:Label=ui.label(body,text,14,ui.SOFT);lab.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
func choice(key:String,items:Array,selected:Variant):
	var box:=OptionButton.new();row(key).add_child(box);box.custom_minimum_size.x=140;box.accessibility_name=key
	for val in items:box.add_item(str(val))
	box.select(maxi(0,items.find(selected)))
	box.item_selected.connect(func(idx):change(key,items[idx]))
func check_box(key:String,current:bool):
	var box:=CheckButton.new();row(key).add_child(box);box.accessibility_name=key;box.button_pressed=current;box.toggled.connect(func(on):change(key,on))
func slider(key:String,current:int,audition:=false) -> HSlider:
	var line:=row(key);var slide:=HSlider.new();slide.accessibility_name=key;slide.custom_minimum_size=Vector2(166,23);slide.size_flags_vertical=Control.SIZE_SHRINK_CENTER;slide.step=1;slide.value=current;line.add_child(slide)
	var number:Label=ui.label(line,"%d%%"%current,14,ui.SOFT);number.custom_minimum_size.x=46;number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	slide.value_changed.connect(func(v):number.text="%d%%"%int(v);change(key,int(v)))
	if audition:
		var sample:Button=ui.button(line,"Listen","");sample.accessibility_name="Listen to "+key;sample.pressed.connect(audition_sound.bind(key))
	return slide

func music_controls() -> void:
	var header := HBoxContainer.new()
	body.add_child(header)
	now_playing = ui.label(header, "", 16, ui.GOLD)
	now_playing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var skip_button: Button = ui.button(header, "Skip", "")
	skip_button.accessibility_name = "Skip to next song"
	skip_button.pressed.connect(game.skip_music)
	song_list = ItemList.new()
	song_list.accessibility_name = "Voyage soundtrack"
	song_list.custom_minimum_size.y = 116
	song_list.add_theme_font_size_override("font_size", 16)
	body.add_child(song_list)
	for song in game.voyage_music.CATALOG.SONGS:
		song_list.add_item("%s    %d:%02d" % [song.title, int(song.seconds) / 60, int(song.seconds) % 60])
	song_list.item_selected.connect(game.choose_music)
	refresh_song()

func refresh_song() -> void:
	if not is_instance_valid(song_list):
		return
	var index: int = game.voyage_music.current
	if index >= 0:
		now_playing.text = "Now playing  ·  " + game.voyage_music.CATALOG.SONGS[index].title
		song_list.select(index)
		song_list.ensure_current_is_visible()
	else:
		now_playing.text = "Now playing  ·  Echoes" if not game.active else "Voyage soundtrack"
		song_list.deselect_all()

func fill_controls():
	for child in controls_box.get_children():controls_box.remove_child(child);child.queue_free()
	var keys=game.angling.keys
	var lines=[
		["Sailing","Steer to port / starboard","A / D"],["Sailing","Hoist / reef sail","W / S"],["Sailing","Adjust sheet","Q / R"],["Sailing","Cast off / make fast","F"],["Sailing","Set / weigh anchor","X"],["Sailing","Leave / take helm","E"],["Sailing","Pilot’s chart","M"],["Sailing","Look closer","Hold RMB"],
		["On foot","Walk / run","WASD / Shift"],["On foot","Interact / use grill","F"],["On foot","Cross moored gangplank / cargo steps","WASD"],["On foot","Open / close cargo hatch nearby","V / Left click on door"],["On foot","Hang ship lantern","Inventory → Hang aboard · LMB place / RMB cancel"],["On foot","Take down portable lantern","F while looking at lantern"],["On foot","Light / snuff lantern","L"],["On foot","Replace spent candle at lantern","R"],
		["Cargo","Lift / release one package","G"],["Cargo","Turn / pitch / roll package","Q/R · Shift+Q/R · Ctrl+Q/R"],["Cargo","Move held item nearer / farther","Mouse wheel"],["Cargo","Tip barrel","T"],["Cargo","Freight manifest","J"],
		["Fishing","Equip / put away pole",keys.label(keys.EQUIP)],["Fishing","Cast / hold to pull / release to ease",keys.label(keys.PULL)],["Fishing","Cancel fishing",keys.label(keys.CANCEL)],
		["General","Personal inventory","I"],["General","Eat / drink","1 / 2"],["General","Settings","H"],["General","Pause / close","Esc"],["General","Save voyage","F5"],["General","Frame rate","F3"],["General","Fullscreen","F11"],["General","Screenshot","F12"]]
	for line in lines:
		if group!="All" and group!=line[0] or not controls_query.to_lower() in " ".join(line).to_lower():continue
		var pair:=HBoxContainer.new();controls_box.add_child(pair);var name_text:Label=ui.label(pair,line[1],15);name_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL;ui.label(pair,line[2],14,ui.GOLD)
	if controls_box.get_child_count()==0:ui.label(controls_box,"No matching control.",14,ui.SOFT)

func set_preset(name_text:String):
	put("Preset",name_text)
	if not PRESETS.has(name_text):return
	var vals:Array=PRESETS[name_text]
	var names:=["Render scale","Cloud detail","Shadow detail","Harbor reflections"]
	for i in names.size():put(names[i],vals[i])

func change(key:String,v:Variant):
	if key=="Listen from":context=v;stop_sample();return
	if key=="Preset":set_preset(v)
	elif key=="Render scale":put(key,str(v).trim_suffix("%").to_int());put("Preset","Custom")
	else:
		put(key,v)
		if key in ["Cloud detail","Shadow detail","Harbor reflections"]:put("Preset","Custom")
	match section:
		"Gameplay":game.ocean.surface_weather.probability=clampi(int(v),0,100)
		"Audio":apply_audio()
		"HUD":apply_hud()
		"Graphics":
			apply_graphics()
			if key in ["Preset","Render scale","Cloud detail","Shadow detail","Harbor reflections"]:show_section(section)
	persist()

func apply_hud():ui.vitals.style_bars(value("Survival bars","Labeled")=="Compact",value("Show percentages",true))
func apply_graphics():
	game.roll=value("Camera roll",true);game.low=value("Preset","Balanced")=="Low";game.fps=value("Show frame rate",false)
	game.get_viewport().scaling_3d_scale=clampf(float(value("Render scale",90))/100.,.5,1.)
	var level:String=value("Cloud detail","Medium")
	game.ocean.atmosphere.quality={"Low":0,"Medium":1,"High":2,"Native 4K":5}.get(level,1)
	var shadow:String=value("Shadow detail","Medium")
	game.ocean.sun.shadow_enabled=shadow!="Off"
	game.ocean.sun.directional_shadow_max_distance=210. if shadow=="High" else 105.
	game.ocean.water_mat.set_shader_parameter("reflect_harbor",value("Harbor reflections",true))
	game.ocean.environment.ssao_enabled=not game.low and RenderingServer.get_current_rendering_method()=="forward_plus"
	game.ocean.rain.budget=3300 if game.low else game.ocean.rain.DROPS

func apply_audio():
	game.muted=value("Mute",false)
	AudioServer.set_bus_mute(0,game.muted)
	AudioServer.set_bus_volume_linear(0,clampf(float(value("Master volume",78))/100.,0.,1.))
	var music_index := AudioServer.get_bus_index(MUSIC_BUS)
	var music_gain := clampf(float(value("Music volume", 100)) / 100.0, 0.0, 1.0)
	AudioServer.set_bus_mute(music_index, music_gain == 0.0)
	AudioServer.set_bus_volume_linear(music_index, music_gain)
	for key in TRACKS:
		for outside in [true,false]:
			var idx:=AudioServer.get_bus_index(bus_for(key,outside))
			var gain:=clampf(float(value(key,TRACKS[key]))/100.,0.,1.)
			AudioServer.set_bus_mute(idx,gain<=0.);AudioServer.set_bus_volume_linear(idx,gain)
func stop_sample():
	preview.stop();thunder_preview.stop();thunder_timer.stop();stop_timer.stop();listening=""
func audition_sound(channel:String):
	if listening==channel and preview.playing:stop_sample();return
	stop_sample()
	var path:String=SOUNDS[channel]
	if channel=="Rain & thunder" and context=="Indoors":path="assets/roof_rain"
	if channel=="Ocean & surf" and context=="On the quay":path="assets/quay_lap"
	preview.bus=bus_for(channel,false)
	if channel=="Rain & thunder" and context!="Indoors":
		preview.stream=game.ocean.sound.TIMBER_RAIN if context=="At sea" else game.ocean.sound.WATER_RAIN
	else:preview.stream=load("res://"+path+".wav")
	if channel=="Ocean & surf":
		match context:
			"Indoors": preview.volume_db = CoastalAudio.SEA_AT_SHORE_DB + linear_to_db(CoastalAudio.INDOOR_SEA_GAIN)
			"On the quay": preview.volume_db = CoastalAudio.QUAY_LAP_DB
			_: preview.volume_db = CoastalAudio.SEA_AT_HELM_DB
	else:
		preview.volume_db=-13. if context=="Indoors" and channel!="Rain & thunder" else -3.
	if channel=="Rain & thunder":
		preview.volume_db=-1. if context=="At sea" else -6. if context=="On the quay" else 0.
		thunder_preview.bus=preview.bus
		thunder_preview.volume_db=-9. if context=="Indoors" else -5.
		thunder_timer.start(3.)
		stop_timer.start(9.)
	else:stop_timer.start(2.8)
	listening=channel;preview.play()
