extends PanelContainer
const Stores=preload("res://career/stores.gd")
const Weight = preload("res://ui/weight.gd")
signal provision_requested(is_food:bool)
signal hook_requested
signal fishing_requested
signal fish_action(id:String, action:String)
signal mount_lantern(index:int)
signal carry_supply(id:String)
signal closed
const Symbols=preload("res://ui/symbols.gd")
var aboard:=false
var equip_key:="B"
var book
var ui
var stored:=false
var category:=0
var selection:=""
var entries:={}
var fish_list:=VBoxContainer.new()
var paper:=VBoxContainer.new()
var feedback:Label
var silver:Label
var context:=PopupMenu.new()
var categories:=OptionButton.new()
var bag_button:Button
var locker_button:Button
var rod_button:Button
var close_button:Button
var images:={}
var context_actions:Array=[]
var discard_armed:=""

func setup(owner_ui):
	ui=owner_ui;ui.root.add_child(self)
	custom_minimum_size=Vector2(814,470)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_MINSIZE)
	grow_vertical=Control.GROW_DIRECTION_BOTH;grow_horizontal=Control.GROW_DIRECTION_BOTH
	add_theme_stylebox_override("panel",ui.panel_style(ui.PANEL))
	var layout:=VBoxContainer.new();layout.add_theme_constant_override("separation",8);add_child(layout)
	ui.label(layout,"SHIP’S STORES",12,ui.GOLD)
	var head:=HBoxContainer.new();layout.add_child(head)
	var title:Label=ui.label(head,"Personal inventory",32);title.add_theme_font_override("font",ui.title_font);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	silver=ui.label(head,"",17,ui.GOLD);layout.add_child(HSeparator.new())
	var split:=HBoxContainer.new();split.add_theme_constant_override("separation",14);split.size_flags_vertical=Control.SIZE_EXPAND_FILL;layout.add_child(split)
	var stock:=VBoxContainer.new();stock.custom_minimum_size.x=365;split.add_child(stock)
	var tabs:=HBoxContainer.new();stock.add_child(tabs)
	bag_button=ui.button(tabs,"On person","");bag_button.pressed.connect(set_store.bind(false))
	locker_button=ui.button(tabs,"Ship’s locker","");locker_button.pressed.connect(set_store.bind(true))
	categories.accessibility_name="Filter items"
	for title_text in ["All items","Supplies","Fish","Gear"]:categories.add_item(title_text)
	stock.add_child(categories);categories.item_selected.connect(func(index):category=index;refresh(book))
	var scroll:=ScrollContainer.new();scroll.custom_minimum_size.y=220;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;stock.add_child(scroll);scroll.add_child(fish_list);fish_list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var sheet:=PanelContainer.new();sheet.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	sheet.add_theme_stylebox_override("panel",ui.panel_style(Color("#e3dac4")));split.add_child(sheet);sheet.add_child(paper)
	add_child(context);context.id_pressed.connect(func(index):perform(context_actions[index]))
	var foot:=HBoxContainer.new();layout.add_child(foot)
	feedback=ui.label(foot,"",14,ui.SOFT);feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;feedback.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	close_button=ui.button(foot,"Return   [I / Esc]","");close_button.pressed.connect(func():closed.emit())
	hide()

func art_for(id:String,entry:Dictionary) -> Texture2D:
	var item:Dictionary=entry.item
	var key:="lantern" if id.begins_with("lantern/") else id
	if not item.is_empty():
		key=String(item.species).to_snake_case().replace(" ","_")
		if book.pantry.fish(item) and not book.pantry.Catalog.SPECIES.has(item.species):
			key="atlantic_mackerel"
		if item.cooked:key+="_cooked"
	if not images.has(key):
		var path:="res://ui/items/"+key+".webp"
		var texture:Texture2D
		if FileAccess.file_exists(path):
			var source:=Image.new()
			if source.load(path)==OK:
				source.generate_mipmaps()
				texture=ImageTexture.create_from_image(source)
		elif ResourceLoader.exists(path):texture=load(path)
		images[key]=texture if texture else Symbols.get_icon(entry.icon)
	return images[key]

func set_store(value:bool):
	stored=value and aboard;selection="";discard_armed="";refresh(book)

func add_entry(id:String, name_text:String, count:int, kind:int, symbol:String, item:Dictionary={}):
	if category!=0 and category!=kind:return
	entries[id]={"title":name_text,"count":count,"icon":symbol,"item":item}

func refresh(economy, message:String=""):
	book=economy;stored=stored and aboard;entries.clear()
	bag_button.disabled=not stored;locker_button.disabled=stored or not aboard
	locker_button.tooltip_text="Open aboard your ship." if not aboard else ""
	if not stored:
		add_entry("ration","Food rations",book.food,1,"hunger");add_entry("water","Fresh water",book.water,1,"thirst")
		if book.gear.get("hook",false):add_entry("hook","Rope hook · K on deck",1,3,"gear")
		for key in Stores.EXTRA:
			if int(book.gear.get(key,0))>0:add_entry(key,Stores.EXTRA[key],int(book.gear[key]),3,"gear")
		if book.gear.pole:add_entry("pole","Fishing pole",1,3,"gear")
		add_entry("bait","Fishing bait",book.gear.bait,3,"bait");add_entry("candle","Spare candles",book.gear.candles,3,"candle")
		add_entry("charcoal","Charcoal",book.gear.charcoal,3,"charcoal")
		for i in book.gear.lamps.size():
			if book.gear.lamps[i].hull==-1:add_entry("lantern/%d"%i,"Ship lantern · %d%%"%ceili(book.gear.lamps[i].wax),1,3,"lantern")
	var pantry=book.pantry
	var container:Dictionary=pantry.locker if stored else pantry.bag
	for id in container:
		var item:Dictionary=container[id]
		var group:String="food/%s/%s"%[item.species,item.cooked]
		if item.get("salted",false):group+="/salted"
		if pantry.remaining(item)<=0.:group+="/spoiled"
		if entries.has(group):
			entries[group].count+=1
		else:
			add_entry(group,pantry.title(item),1,2 if pantry.fish(item) else 1,"fish" if pantry.fish(item) else "hunger",item)
	if not entries.has(selection):selection=entries.keys()[0] if not entries.is_empty() else ""
	for child in fish_list.get_children():fish_list.remove_child(child);child.queue_free()
	for id:String in entries:
		var info:Dictionary=entries[id]
		var row:Button=ui.button(fish_list,"%s    × %d"%[info.title,info.count],"")
		row.icon=art_for(id,info);row.add_theme_constant_override("icon_max_width",38);row.add_theme_constant_override("h_separation",10);row.toggle_mode=true;row.button_pressed=id==selection
		if id=="pole":rod_button=row
		var item:Dictionary=info.item
		if not item.is_empty():row.tooltip_text=("%d silver · "%book.fish_quote(item,book.board_port) if pantry.fish(item) else "")+"+%d%% fullness"%pantry.fullness(item)
		row.pressed.connect(func():choose(id))
		row.gui_input.connect(func(event):
			if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
				choose(id);open_actions();row.accept_event())
	silver.text="%s silver  ·  Bag %s / %s"%[preload("res://provisions.gd").silver(roundi(book.money*2.)),Weight.grams(Stores.carried(book)),Weight.grams(Stores.TRIAL.data.personal_kg*1000.)]
	draw_detail()
	var lot=book.job(book.carrying())
	feedback.text=message if message!="" else ("Carrying %s × %d"%[str(lot.good).capitalize(),lot.hand] if lot!=null else "Select an item or right-click for actions.")

func choose(id:String):
	selection=id;discard_armed=""
	var index:=0
	for key in entries:
		(fish_list.get_child(index) as Button).set_pressed_no_signal(key==id);index+=1
	draw_detail()

func actions() -> Dictionary:
	if not entries.has(selection):return {}
	if stored:return {"retrieve":"Take to bag"}
	var item:Dictionary=entries[selection].item
	if not item.is_empty():
		var available:={"eat":"Eat"}
		if aboard:available["store"]="Store aboard"
		available["trash"]="Confirm discard" if discard_armed==selection else "Discard one"
		return available
	if selection.begins_with("lantern/"):return {"mount":"Hang aboard","carry":"Carry loose"} if aboard else {"carry":"Carry loose"}
	if selection=="candle" and book.gear.candles>0:return {"carry":"Carry one candle"}
	if selection=="coat":return {"wear":"Remove coat" if book.gear.get("coat_worn",false) else "Wear coat"}
	if selection=="mallet":return {"mallet":"Equip ice mallet"}
	if selection=="hook":return {"hook":"Equip on deck"}
	if selection=="pole":return {"pole":("Put away" if book.gear.pole_out else "Equip pole")+"  ["+equip_key+"]"}
	if selection=="ration" and book.food>0:return {"ration":"Eat   [1]"}
	if selection=="water" and book.water>0:return {"water":"Drink   [2]"}
	return {}

func open_actions():
	var choices:=actions()
	if choices.is_empty():return
	context.clear();context_actions=choices.keys()
	for i in context_actions.size():context.add_item(choices[context_actions[i]],i)
	context.position=Vector2i(get_viewport().get_mouse_position()) if context.is_embedded() else DisplayServer.mouse_get_position()
	context.popup()

func draw_detail():
	for child in paper.get_children():paper.remove_child(child);child.queue_free()
	var dark:=Color("#29372c")
	if selection=="":ui.label(paper,"No items here",22,dark);return
	var info:Dictionary=entries[selection]
	var item:Dictionary=info.item
	ui.label(paper,"SHIP’S LOCKER" if stored else "ON PERSON",12,Color("#615538"))
	var title:Label=ui.label(paper,info.title,26,dark);title.add_theme_font_override("font",ui.title_font)
	var graphic:=TextureRect.new();graphic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;graphic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	graphic.custom_minimum_size=Vector2(130,88);paper.add_child(graphic)
	graphic.texture=art_for(selection,info)
	if not item.is_empty():
		var pantry=book.pantry
		ui.label(paper,("%d silver   ·   "%book.fish_quote(item,book.board_port) if pantry.fish(item) else "")+"+%d%% fullness"%pantry.fullness(item),18,dark)
		ui.label(paper,"Quantity    %d"%info.count,16,dark)
		if pantry.fish(item):ui.label(paper,"Freshness %d%%  ·  %s"%[roundi(pantry.remaining(item)*100.),item.get("origin_zone","Earlier catch")],15,dark)
		if item.grams>0:ui.label(paper,"Next fish    %s   ·   %.1f cm"%[Weight.grams(item.grams),item.cm],15,dark)
	else:
		ui.label(paper,"Quantity    %d"%info.count,18,dark)
		var notes={"ration":"One meal","water":"One drink per serving","pole":"Auto-baits when you cast.","bait":"One piece per valid cast.","candle":"For ship lanterns."}
		var note:String="Hang on ship timber while walking aboard." if selection.begins_with("lantern/") else notes.get(selection,"")
		ui.label(paper,note,14,dark)
	var bar:=HFlowContainer.new();paper.add_child(bar)
	var choices:=actions()
	for key in choices:
		var b:Button=ui.button(bar,choices[key],"");b.pressed.connect(perform.bind(key))

func perform(action:String):
	if not actions().has(action):return
	if action=="trash" and discard_armed!=selection:
		discard_armed=selection;feedback.text="Discard this item? Select Confirm discard.";draw_detail();return
	discard_armed=""
	match action:
		"ration","water":provision_requested.emit(action=="ration")
		"pole":fishing_requested.emit()
		"hook":hook_requested.emit()
		"wear":
			book.gear.coat_worn=not book.gear.get("coat_worn",false)
			ui.get_parent().write_save();refresh(book)
		"mallet":
			if aboard and not ui.get_parent().helm and book.carry_id=="":
				closed.emit()
				ui.get_parent().frost.equip()
			else:feedback.text="Walk on deck with empty hands first."
		"carry":carry_supply.emit(selection)
		"mount":mount_lantern.emit(int(selection.get_slice("/",1)))
		_:fish_action.emit(str(entries[selection].item.id),action)

func open(economy):
	stored=false;category=0;categories.select(0);selection="";discard_armed=""
	refresh(economy);show();close_button.grab_focus()
