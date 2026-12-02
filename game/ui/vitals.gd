extends PanelContainer
const Symbols=preload("res://ui/symbols.gd")
const NAMES=["Health","Hunger","Thirst"]
const COLORS=[Color("#df7971"),Color("#dfb46b"),Color("#74bada")]
var rows:Array[Dictionary]=[]

func setup(ui):
	ui.hud.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_right=-22;offset_bottom=-20
	grow_horizontal=Control.GROW_DIRECTION_BEGIN
	grow_vertical=Control.GROW_DIRECTION_BEGIN
	add_theme_stylebox_override("panel",ui.panel_style(Color("#122522ef")))
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var group:=VBoxContainer.new();group.add_theme_constant_override("separation",5);add_child(group)
	for i in 3:
		var line:=HBoxContainer.new();group.add_child(line)
		var glyph:=TextureRect.new();glyph.texture=Symbols.get_icon(NAMES[i].to_lower());glyph.modulate=COLORS[i]
		glyph.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;glyph.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;glyph.custom_minimum_size=Vector2(20,19);line.add_child(glyph)
		var stack:=VBoxContainer.new();stack.add_theme_constant_override("separation",1);stack.size_flags_horizontal=Control.SIZE_EXPAND_FILL;line.add_child(stack)
		var labels:=HBoxContainer.new();stack.add_child(labels)
		var title:Label=ui.label(labels,NAMES[i],12);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var number:Label=ui.label(labels,"100%",12,ui.SOFT)
		var bar:=ProgressBar.new();bar.show_percentage=false;bar.custom_minimum_size=Vector2(84,5);bar.accessibility_name=NAMES[i];stack.add_child(bar)
		for style in ["background","fill"]:
			var box:=StyleBoxFlat.new();box.bg_color=COLORS[i] if style=="fill" else Color("#50605a");box.set_corner_radius_all(2)
			bar.add_theme_stylebox_override(style,box)
		rows.append({"title":title,"number":number,"bar":bar,"labels":labels,"glyph":glyph})
	style_bars(false,true)

func style_bars(compact:bool,numbers:bool):
	custom_minimum_size.x=164 if compact else 208
	for row in rows:
		row.title.visible=not compact;row.number.visible=numbers;row.labels.visible=not compact or numbers
		row.number.size_flags_horizontal=Control.SIZE_EXPAND_FILL if compact else Control.SIZE_SHRINK_END
		row.number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	reset_size()
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT,Control.PRESET_MODE_MINSIZE)
	position-=Vector2(22,20)

func update_values(health:float,hunger:float,thirst:float):
	var values:=[health,hunger,thirst]
	for i in 3:
		var n:=clampi(roundi(values[i]),0,100)
		rows[i].bar.value=n;rows[i].number.text="%d%%"%n
