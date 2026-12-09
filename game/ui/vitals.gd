extends PanelContainer
const Bridge=preload("res://ui/bridge.gd")
const NAMES=["Health","Hunger","Thirst"]
const COLORS=[Color("#e0392a"),Color("#eda323"),Color("#08a7ee")]
var rows:Array[Dictionary]=[]

func setup(ui):
	ui.hud.add_child(self)
	add_theme_stylebox_override("panel",Bridge.plate(false,14.,10.))
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	var group:=VBoxContainer.new();group.add_theme_constant_override("separation",5);add_child(group)
	for i in 3:
		var line:=HBoxContainer.new();group.add_child(line);line.add_theme_constant_override("separation",6)
		var glyph:=Bridge.icon(line,NAMES[i].to_lower(),20.)
		var title:=Bridge.text(line,NAMES[i],15);title.custom_minimum_size.x=50.
		var bar:=Bridge.meter(line,COLORS[i],11.);bar.custom_minimum_size.x=92.;bar.accessibility_name=NAMES[i]
		var number:=Bridge.text(line,"100%",15);number.custom_minimum_size.x=39.;number.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		rows.append({"title":title,"number":number,"bar":bar,"glyph":glyph})
	style_bars(false,true)

func style_bars(compact:bool,numbers:bool):
	custom_minimum_size.x=(178 if compact else 250) if numbers else (145 if compact else 210)
	for row in rows:
		row.title.visible=not compact;row.number.visible=numbers
	reset_size()
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT,Control.PRESET_MODE_MINSIZE)
	position-=Vector2(11,14)

func update_values(health:float,hunger:float,thirst:float):
	var values:=[health,hunger,thirst]
	for i in 3:
		var n:=clampi(roundi(values[i]),0,100)
		rows[i].bar.value=n;rows[i].number.text="%d%%"%n
