extends Node
const MUSIC=preload("res://music/echoes.res")
const MENU_LEVEL:=0.23
var player:=AudioStreamPlayer.new()
var credit:=VBoxContainer.new()
var composer:Label
var site:=LinkButton.new()
var fade:Tween
var on_title:=false

func setup(ui, music_bus: StringName):
	player.bus = music_bus
	player.stream=MUSIC
	player.volume_linear=0.
	add_child(player)
	ui.root.add_child(credit)
	credit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	credit.grow_vertical=Control.GROW_DIRECTION_BEGIN
	credit.offset_left=22;credit.offset_top=-58;credit.offset_bottom=-16;credit.offset_right=191
	credit.add_theme_constant_override("separation",0)
	credit.mouse_filter=Control.MOUSE_FILTER_IGNORE
	composer=ui.label(credit,"Music by Scott Buckley",14,Color("#fff3d9"))
	site.text="www.scottbuckley.com.au"
	site.uri="https://www.scottbuckley.com.au/"
	site.underline=LinkButton.UNDERLINE_MODE_ON_HOVER
	site.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	site.add_theme_font_size_override("font_size",14)
	site.add_theme_color_override("font_color",Color("#fff3d9"))
	credit.add_child(site)
	for line in [composer,site]:
		line.add_theme_constant_override("outline_size",4)
		line.add_theme_color_override("font_outline_color",Color("#102020"))
	credit.hide()

func set_title(enabled:bool, show_credit:bool = true):
	credit.visible = enabled and show_credit
	if on_title==enabled:return
	on_title=enabled
	if fade:fade.kill()
	if enabled and not player.playing and DisplayServer.get_name()!="headless":player.play()
	fade=create_tween()
	fade.tween_property(player,"volume_linear",MENU_LEVEL if enabled else 0.,.85 if enabled else .55)
	if not enabled:fade.tween_callback(player.stop)


func _exit_tree():
	if fade:fade.kill()
	player.stop()
	player.stream=null
