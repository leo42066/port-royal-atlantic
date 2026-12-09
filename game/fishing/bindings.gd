extends RefCounted
const EQUIP=&"angling_equip"
const PULL=&"angling_pull"
const CANCEL=&"angling_cancel"
const MODE=&"fishing_mode"
const LIFT=&"fishing_lift"
const MOUNT=&"fishing_mount"
const FASTER=&"fishing_up"
const SLOWER=&"fishing_down"
const PLUS=&"fishing_drag_up"
const MINUS=&"fishing_drag_down"
const DEEP=&"fishing_deeper"
const SHALLOW=&"fishing_shallower"
const FAST=&"fishing_fast"
const TITLES={MODE:"Fishing mode",EQUIP:"Equip / stow",PULL:"Charge / retrieve",LIFT:"Aim / lift / strike",MOUNT:"Use rail",FASTER:"Faster",SLOWER:"Slower",PLUS:"Add drag",MINUS:"Ease drag",DEEP:"Lower float bait",SHALLOW:"Raise float bait",FAST:"Fast retrieve"}
const DEFAULTS=[KEY_TAB,KEY_B,-1,-2,KEY_E,-4,-5,KEY_EQUAL,KEY_MINUS,KEY_BRACKETRIGHT,KEY_BRACKETLEFT,KEY_SHIFT]
const PATH="user://fishing-controls.cfg"
var pending:StringName=&""
var rows:Dictionary={}
var tip:Label
var game

func make_event(code:int,mouse:bool) -> InputEvent:
	if mouse:
		var e:=InputEventMouseButton.new();e.button_index=code as MouseButton;return e
	var key:=InputEventKey.new();key.physical_keycode=code as Key;return key

func setup(owner_game):
	game=owner_game
	var cfg:=ConfigFile.new();cfg.load(PATH)
	for action in TITLES:
		if not InputMap.has_action(action):InputMap.add_action(action)
		var val:int=DEFAULTS[TITLES.keys().find(action)]
		var mouse:=val<0
		var code:=absi(val)
		mouse=cfg.get_value(action,"mouse",mouse);code=cfg.get_value(action,"code",code)
		InputMap.action_erase_events(action);InputMap.action_add_event(action,make_event(code,mouse))

func label(action:StringName) -> String:
	var e:InputEvent=InputMap.action_get_events(action)[0]
	if e is InputEventMouseButton:
		return {1:"LMB",2:"RMB",3:"MMB",4:"Wheel ↑",5:"Wheel ↓",8:"Mouse 4",9:"Mouse 5"}.get(int(e.button_index),e.as_text())
	var code:Key=e.physical_keycode if DisplayServer.get_name()=="headless" else DisplayServer.keyboard_get_keycode_from_physical(e.physical_keycode)
	return OS.get_keycode_string(code)

func menu():
	game.menu("fish_keys")
	game.ui.title.text="Fishing controls"
	game.ui.subtitle.text="Select a control, then press a key or mouse button."
	var options:VBoxContainer=game.ui.options
	for n in options.get_children():options.remove_child(n);n.queue_free()
	rows.clear();pending=&""
	for action in TITLES:
		var btn:Button=game.ui.button(options,TITLES[action]+"    "+label(action),"")
		btn.custom_minimum_size.y=29;btn.add_theme_font_size_override("font_size",16)
		rows[action]=btn;btn.pressed.connect(listen.bind(action))
	tip=game.ui.label(options,"",14)
	game.ui.button(options,"Back","settings")
	rows[EQUIP].grab_focus()

func listen(action:StringName):
	pending=action
	tip.text="Press the new control. Esc cancels."

func capture(e:InputEvent) -> bool:
	if pending==&"":return false
	if not (e is InputEventKey or e is InputEventMouseButton):return false
	if not e.is_pressed() or e is InputEventKey and e.echo:return true
	var mouse:=e is InputEventMouseButton
	var code:int=e.button_index if mouse else e.physical_keycode
	if not mouse and code==KEY_ESCAPE:pending=&"";tip.text="";return true
	var standard:bool=(DEFAULTS[TITLES.keys().find(pending)]==(-code if mouse else code))
	if not standard and not mouse and game.preferences.mapping.has(code):tip.text="That key is in use.";return true
	if not standard and (mouse and code not in [1,2,3,4,5,8,9] or not mouse and code in [KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8,KEY_9,0,KEY_A,KEY_D,KEY_W,KEY_S,KEY_Q,KEY_R,KEY_F,KEY_E,KEY_I,KEY_M,KEY_J,KEY_G,KEY_H,KEY_V,KEY_T,KEY_X,KEY_L,KEY_1,KEY_2,KEY_F3,KEY_F5,KEY_F11,KEY_F12,KEY_TAB,KEY_ENTER,KEY_SHIFT,KEY_CTRL,KEY_ALT]):
		tip.text="That control is in use. Choose another.";return true
	for a in TITLES:
		if a!=pending and e.is_action(a):tip.text="Already assigned to "+TITLES[a]+".";return true
	InputMap.action_erase_events(pending);InputMap.action_add_event(pending,make_event(code,mouse))
	var cfg:=ConfigFile.new();cfg.load(PATH);cfg.set_value(pending,"mouse",mouse);cfg.set_value(pending,"code",code)
	var saved:=cfg.save(PATH)
	rows[pending].text=TITLES[pending]+"    "+label(pending)
	pending=&"";tip.text="Saved." if saved==OK else "Changed for this session. Could not save controls."
	return true
