extends PanelContainer

var game
var uid:=""
var list:=VBoxContainer.new()
var side:=false
var heading:=Label.new()
const COUNTS={"food":"Ship’s biscuit","water":"Drinking water","bait":"Fishing bait","candles":"Candles","charcoal":"Charcoal"}

func setup(owner_game):
	game=owner_game
	game.ui.root.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal=Control.GROW_DIRECTION_BOTH
	grow_vertical=Control.GROW_DIRECTION_BOTH
	custom_minimum_size=Vector2(550,420)
	add_theme_stylebox_override("panel",game.ui.panel_style(game.ui.PANEL))
	var layout:=VBoxContainer.new()
	add_child(layout)
	game.ui.label(layout,"Ship’s storage chest",24)
	var tabs:=HBoxContainer.new()
	layout.add_child(tabs)
	for label in ["Stow from bag","Take from chest"]:
		var button:=Button.new()
		button.text=label
		tabs.add_child(button)
		button.pressed.connect(select_side.bind(label=="Take from chest"))
	layout.add_child(heading)
	var scroll:=ScrollContainer.new()
	layout.add_child(scroll)
	scroll.custom_minimum_size.y=260
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var close:=Button.new()
	close.text="Close chest"
	layout.add_child(close)
	close.pressed.connect(game.resume)
	hide()

func open(box:Dictionary):
	uid=box.uid
	game.page="chest"
	game.ui.hud.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	show()
	select_side(false)

func select_side(taking:bool):
	side=taking
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	heading.text="Chest contents" if side else "Personal inventory"
	var e=game.econ
	var box:Dictionary=e.packages[uid]
	for key in COUNTS:
		var count:=int(box.contents.get(key,0)) if side else int(e.get(key) if key in ["food","water"] else e.gear[key])
		if count>0:row(key,COUNTS[key],count)
	var source:Dictionary=box.contents.get("meals",{}) if side else e.pantry.bag
	var groups:={}
	for item in source.values():
		var title:String=e.pantry.title(item)
		groups[title]=1+int(groups.get(title,0))
	for title in groups:row("meal/"+title,title,groups[title])
	for i in e.gear.lamps.size():
		var lamp:Dictionary=e.gear.lamps[i]
		if (lamp.get("chest","")==uid if side else lamp.hull==-1 and not lamp.has("chest")):
			row("lamp/"+str(i),"Lantern · %d%% candle"%ceili(lamp.wax),1)
	if list.get_child_count()==0:game.ui.label(list,"Empty",16)

func row(key:String,title:String,n:int):
	var line:=HBoxContainer.new()
	list.add_child(line)
	var label:Label=game.ui.label(line,"%s × %d"%[title,n],16)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var count:=SpinBox.new()
	count.min_value=1
	count.max_value=n
	line.add_child(count)
	var move:=Button.new()
	move.text="Take" if side else "Stow"
	line.add_child(move)
	move.pressed.connect(func():transfer(key,roundi(count.value)))

func transfer(key:String,amount:int):
	if game.page!="chest" or amount<1 or not game.econ.packages.has(uid):return
	var e=game.econ
	var store:Dictionary=e.packages[uid].contents
	if COUNTS.has(key):
		var in_bag:=int(e.get(key) if key in ["water","food"] else e.gear[key])
		var in_chest:=int(store.get(key,0))
		if amount>(in_chest if side else in_bag):return
		var moved:=amount if side else -amount
		store[key]=in_chest-moved
		if key in ["water","food"]:e.set(key,in_bag+moved)
		else:e.gear[key]=in_bag+moved
	elif key.begins_with("meal/"):
		if not store.has("meals"):store.meals={}
		var src:Dictionary=store.meals if side else e.pantry.bag
		var dst:Dictionary=e.pantry.bag if side else store.meals
		for id in src.keys():
			if e.pantry.title(src[id])!=key.substr(5):continue
			dst[id]=src[id]
			src.erase(id)
			amount-=1
			if amount==0:break
		e.pantry.revision+=1
	elif key.begins_with("lamp/"):
		var lamp:Dictionary=e.gear.lamps[int(key.substr(5))]
		if side and lamp.get("chest","")==uid:
			lamp.erase("chest")
			lamp.hull=-1
		elif not side and lamp.hull==-1:
			lamp.chest=uid
			lamp.hull=-2
	game.write_save()
	select_side(side)
