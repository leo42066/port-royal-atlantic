extends PanelContainer
const Slots=preload("res://inventory/slots.gd")
const Symbols=preload("res://ui/symbols.gd")
const TITLES={"food":"Ship’s biscuit","water":"Drinking water","bait":"Fishing bait","candles":"Spare candle","charcoal":"Charcoal","hook":"Rope hook","pole":"Fishing pole","coat":"Wool sea coat","mallet":"Ice mallet"}
const GRAPHICS={"food":"ration","candles":"candle"}
const SYMBOL={"coat":"coat","hook":"gear","mallet":"mallet","water":"thirst","food":"hunger","charcoal":"charcoal"}
signal provision_requested(is_food:bool)
signal hook_requested
signal fishing_requested
signal fish_action(id:String,action:String)
signal mount_lantern(index:int)
signal carry_supply(id:String)
signal closed
var game
var ui
var book
var aboard:=false
var equip_key:="B"
var images:={}
var personal_buttons:Array=[]
var chest_buttons:Array=[]
var chest_uid:=""
var source_chest:=false
var selected:=-1
var selected_key:=""
var buttons:=HBoxContainer.new()
var chest_area:=VBoxContainer.new()
var title:Label
var detail:Label
var note:Label
var qty:=SpinBox.new()
var action_button:Button
var hang:Button
var discard:Button
var catch_button:Button
var armed:=false
var hud_cells:Array=[]
var hud_keys:Array=[]
var next_hud_ms:=0
var hud_strip:HBoxContainer
var portrait:=TextureRect.new()
var item_title:Label
var item_note:Label
var panel_body:=HBoxContainer.new()
var readout:=VBoxContainer.new()
func inspect_slot(s:Dictionary):
	portrait.texture=graphic(s.key) if not s.is_empty() else ui.Style.icon("chest")
	portrait.modulate=Color.WHITE if not s.is_empty() else Color("#ffffff52")
	item_title.text=caption(s.key) if not s.is_empty() else "Select an item"
	item_note.text="Choose a stack to inspect it or move a quantity." if s.is_empty() else ("Chest" if source_chest else "Hotbar" if selected>=Slots.PERSONAL else "Personal inventory")+"    /    × "+str(s.n)
	if s.has("ids"):
		var item:Dictionary=Slots.meals(book,source(source_chest))[s.ids[0]]
		item_note.text+="\nHunger   +%d"%book.pantry.fullness(item)
		if book.pantry.fish(item):item_note.text+="\n"+str(item.get("origin_zone","Earlier catch"))+"\n%d silver each"%book.fish_quote(item,game.last_port)
	elif not s.is_empty():
		var uses={"pole":"Equip on deck or by the water.","charcoal":"Fuel for the ship’s grill.","bait":"Used automatically when casting.","candles":"Replace a spent lantern candle.","coat":"Wear for warmth in cold weather.","mallet":"Clear ice on deck.","hook":"Retrieve drifting barrels."}
		if uses.has(s.key):item_note.text+="\n"+uses[s.key]

func setup(owner_ui):
	ui=owner_ui;game=ui.get_parent();ui.root.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal=Control.GROW_DIRECTION_BOTH;grow_vertical=Control.GROW_DIRECTION_BOTH
	add_theme_stylebox_override("panel",ui.panel_style(ui.PANEL))
	ui.Style.inlay(self)
	add_child(panel_body);panel_body.add_theme_constant_override("separation",20)
	var col:=VBoxContainer.new();col.add_theme_constant_override("separation",7);panel_body.add_child(col)
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	panel_body.add_child(VSeparator.new());panel_body.add_child(readout)
	readout.custom_minimum_size.x=229;readout.add_theme_constant_override("separation",10)
	ui.label(readout,"ITEM DETAILS",13,ui.GOLD)
	item_title=ui.label(readout,"",24);item_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	readout.add_child(HSeparator.new())
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size=Vector2(212,130);readout.add_child(portrait)
	readout.add_child(HSeparator.new());item_note=ui.label(readout,"",15,ui.SOFT)
	item_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title=ui.label(col,"Personal inventory",24,ui.GOLD)
	personal_buttons.append_array(make_grid(col,"Personal inventory",10,10,false,0))
	personal_buttons.append_array(make_grid(col,"Hotbar",9,9,false,10))
	col.add_child(chest_area)
	chest_buttons=make_grid(chest_area,"Physical chest",27,9,true,0)
	detail=ui.label(col,"",15)
	col.add_child(buttons)
	ui.label(buttons,"Move",14);qty.min_value=1;qty.max_value=64;qty.step=1;qty.value=1
	buttons.add_child(qty)
	ui.button(buttons,"Half","").pressed.connect(func():qty.value=maxi(1,floori(qty.max_value/2.)))
	ui.button(buttons,"All","").pressed.connect(func():qty.value=qty.max_value)
	action_button=ui.button(buttons,"Use","");action_button.pressed.connect(use_selected)
	hang=ui.button(buttons,"Hang lantern","");hang.pressed.connect(func():mount_lantern.emit(int(selected_key.get_slice("/",1))))
	discard=ui.button(buttons,"Discard one","");discard.pressed.connect(discard_one)
	catch_button=ui.button(col,"Collect catch from line","");catch_button.pressed.connect(collect_catch)
	note=ui.label(col,"",13,ui.SOFT);note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	ui.button(col,"Close   [Esc]","").pressed.connect(func():closed.emit())
	hud_strip=HBoxContainer.new();ui.hud.add_child(hud_strip)
	hud_strip.anchor_left=.5;hud_strip.anchor_right=.5;hud_strip.anchor_top=1.;hud_strip.anchor_bottom=1.
	hud_strip.offset_left=-178;hud_strip.offset_right=353;hud_strip.offset_top=-80;hud_strip.offset_bottom=-14
	hud_strip.add_theme_constant_override("separation",0)
	hud_strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for i in Slots.HOTBAR:
		var btn:=Button.new();btn.focus_mode=Control.FOCUS_NONE;btn.mouse_filter=Control.MOUSE_FILTER_IGNORE
		btn.custom_minimum_size=Vector2(59,66);btn.add_theme_font_size_override("font_size",10);btn.add_theme_constant_override("icon_max_width",41)
		btn.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		btn.add_theme_stylebox_override("normal",ui.Bridge.plate(false,3.,3.))
		decorate_slot(btn,i+1,true)
		hud_strip.add_child(btn);hud_cells.append(btn);hud_keys.append("")
	hide()

func decorate_slot(button:Button,number:int,compact:bool=false):
	var count:=Label.new()
	count.name="Quantity"
	button.add_child(count)
	count.mouse_filter=Control.MOUSE_FILTER_IGNORE
	count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	count.offset_right=-3;count.offset_bottom=-1
	count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	count.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
	count.add_theme_font_size_override("font_size",14 if compact else 13)
	count.add_theme_color_override("font_color",Color.WHITE)
	count.add_theme_color_override("font_outline_color",Color("#101719"))
	count.add_theme_constant_override("outline_size",4)
	if number>0:
		var shortcut:=count.duplicate() as Label
		shortcut.name="Shortcut";shortcut.text=str(number)
		shortcut.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		shortcut.vertical_alignment=VERTICAL_ALIGNMENT_TOP
		button.add_child(shortcut);shortcut.offset_left=3
		if compact:
			shortcut.offset_top=1;shortcut.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			count.offset_right=-7;count.offset_bottom=-3
			for lab in [count,shortcut]:lab.add_theme_font_override("font",ui.title_font)

func make_grid(parent:Control,caption:String,count:int,columns:int,is_chest:bool,offset:int)->Array:
	ui.label(parent,caption,15,ui.GOLD)
	var pool:=GridContainer.new();pool.columns=columns;parent.add_child(pool)
	var cells:=[]
	for i in count:
		var b:=Button.new();b.custom_minimum_size=Vector2(69,52);b.toggle_mode=true;b.clip_text=true;b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size",11);b.add_theme_constant_override("icon_max_width",43)
		b.add_theme_stylebox_override("normal",ui.Style.box(Color("#102338"),Color("#90734f9c"),1,4,4))
		decorate_slot(b,i+1 if offset==Slots.PERSONAL and not is_chest else 0)
		b.pressed.connect(click_slot.bind(is_chest,i+offset));pool.add_child(b);cells.append(b)
	return cells

func meal_icon(species:String,cooked:bool)->Texture2D:
	return art_for("",{"item":{"species":species,"cooked":cooked},"icon":"fish"})

func art_for(id:String,entry:Dictionary)->Texture2D:
	var item:Dictionary=entry.get("item",{})
	var key:String=GRAPHICS.get(id,id)
	if id.begins_with("lamp/") or id.begins_with("lantern/"):key="lantern"
	if not item.is_empty():key=str(item.species).to_snake_case().replace("-","_").replace(" ","_")+("_cooked" if item.cooked else "")
	if images.has(key):return images[key]
	var path:="res://ui/items/"+key+".webp"
	if FileAccess.file_exists(path):
		var img:=Image.new()
		if img.load_webp_from_buffer(FileAccess.get_file_as_bytes(path))==OK:
			img.generate_mipmaps();images[key]=ImageTexture.create_from_image(img);return images[key]
	var fittings:={"mallet":"wood_mallet","hook":"rope_hook","coat":"wool_coat"}
	images[key]=ui.Bridge.symbol(fittings[key]) if fittings.has(key) else Symbols.get_icon(entry.get("icon","gear"))
	return images[key]

func graphic(key:String)->Texture2D:
	if key.begins_with("raw/") or key.begins_with("grill/"):return meal_icon(key.get_slice("/",1),key.begins_with("grill/"))
	return art_for(key,{"icon":SYMBOL.get(key,key if key in ["bait","lantern"] else "gear")})

func caption(key:String)->String:
	if key.begins_with("raw/") or key.begins_with("grill/"):
		return ("Grilled " if key.begins_with("grill/") else "Raw ")+key.get_slice("/",1)
	if key.begins_with("lamp/"):
		var lamp:Dictionary=book.gear.lamps[int(key.get_slice("/",1))]
		return "Lantern · %d%% wax"%ceili(lamp.wax)
	return TITLES.get(key,key.capitalize())

func open(economy,box:Dictionary={}):
	book=economy;chest_uid=box.get("uid","");chest_area.visible=chest_uid!=""
	clear_selection();refresh(economy);show();personal_buttons[0].grab_focus()

func clear_selection():
	selected=-1;source_chest=false;selected_key="";armed=false

func source(chest:bool)->Dictionary:
	return book.packages.get(chest_uid,{}) if chest else {}

func current_slot()->Dictionary:
	if selected<0:return {}
	var s:Dictionary=book.inventory_slots.grid(book,source(source_chest))[selected]
	return s if s.get("key","")==selected_key else {}

func refresh(economy,message:String=""):
	book=economy
	title.text=("Ship’s chest" if chest_uid!="" else "Personal inventory")+"     ·     "+preload("res://provisions.gd").silver(roundi(book.money*2.))+" silver"
	for side in [false,true]:
		if side and chest_uid=="":continue
		var grid:Array=book.inventory_slots.grid(book,source(side));var cells:Array=chest_buttons if side else personal_buttons
		for i in grid.size():
			var s:Dictionary=grid[i];var b:Button=cells[i]
			b.icon=graphic(s.key) if not s.is_empty() else null
			b.get_node("Quantity").text=str(s.n) if not s.is_empty() else ""
			b.tooltip_text=caption(s.key)+" × "+str(s.n) if not s.is_empty() else "Empty slot"
			b.set_pressed_no_signal(i==selected and source_chest==side)
	var s:=current_slot()
	inspect_slot(s)
	qty.editable=not s.is_empty();qty.max_value=int(s.get("n",1))
	detail.text="Selected    /    "+caption(s.key)+"   × "+str(s.n) if not s.is_empty() else "Select a stack."
	if s.has("ids"):
		var item:Dictionary=Slots.meals(book,source(source_chest))[s.ids[0]]
		detail.text+="   ·   %d hunger"%book.pantry.fullness(item)
		if book.pantry.fish(item):detail.text+="   ·   %s   ·   %d silver"%[item.get("origin_zone","Earlier catch"),book.fish_quote(item,game.last_port)]
	var personal:=not source_chest and not s.is_empty()
	action_button.visible=personal and (s.has("ids") or s.key in ["food","water","pole","hook","coat","mallet","candles"] or str(s.key).begins_with("lamp/"))
	hang.visible=personal and aboard and selected_key.begins_with("lamp/")
	discard.visible=personal and (s.has("ids") or selected_key in ["food","water","bait","candles","charcoal"])
	discard.text="Confirm discard" if armed else "Discard one"
	catch_button.visible=book.rod.get("phase","")=="landed"
	note.text=message if message!="" else "Choose a quantity, then click a compatible or empty destination. Click the selected slot to cancel."
	if message=="":
		var ports:={}
		for box in book.packages.values():
			if box.get("recovered_inventory",false) and (box.where=="pickup" or box.get("shop_display",false)):
				ports[book.atlas.ports[box.port].name]=true
		if not ports.is_empty():note.text+="  Recovery chests at Provisions in "+", ".join(ports.keys())+"."

func click_slot(chest:bool,i:int):
	var dest:=source(chest)
	var grid:Array=book.inventory_slots.grid(book,dest)
	if selected>=0 and source_chest==chest and selected==i:clear_selection();refresh(book);return
	if selected>=0 and not current_slot().is_empty() and (grid[i].is_empty() or grid[i].key==selected_key):
		var key:=selected_key;var n:=int(qty.value)
		if not source_chest and chest and ((key=="pole" and game.angling.equipped) or (key=="hook" and game.sea_work.hook.equipped) or (key=="mallet" and game.frost.armed)):
			refresh(book,"Put the tool away before storing it.");return
		if book.inventory_slots.transfer(book,source(source_chest),selected,dest,i,n):
			clear_selection();game.write_save();refresh(book,"Moved %d."%n)
		else:refresh(book,"That slot cannot hold this quantity.")
		return
	clear_selection()
	if not grid[i].is_empty():
		selected=i;source_chest=chest;selected_key=grid[i].key;qty.max_value=grid[i].n;qty.value=grid[i].n
	refresh(book)

func collect_catch():
	if book.rod.get("phase","")!="landed":return
	var species:String=book.rod.species
	if book.land_fish(book.rod,aboard):game.write_save();refresh(book,"Collected "+species+".")
	else:refresh(book,"Free a compatible slot first. Your catch is still on the line.")

func discard_one():
	var s:=current_slot()
	if s.is_empty() or source_chest:return
	if not armed:armed=true;refresh(book,"Discard one "+caption(s.key)+"?");return
	if s.has("ids"):book.pantry.bag.erase(s.ids.pop_front())
	else:Slots.adjust(book,{},s.key,-1)
	s.n-=1
	if s.n==0:s.clear()
	book.pantry.revision+=1;clear_selection();game.write_save();refresh(book,"Discarded one.")

func use_selected():
	if not current_slot().is_empty() and not source_chest:activate(selected)

func activate(index:int):
	var s:Dictionary=book.inventory_slots.grid(book)[index]
	if s.is_empty():return
	var key:String=s.key
	if s.has("ids"):fish_action.emit(str(s.ids[0]),"eat")
	elif key in ["food","water"]:
		var old:=Slots.amount(book,{},key)
		if (book.hunger if key=="food" else book.thirst)<99 and old>0:s.n-=1
		provision_requested.emit(key=="food")
	elif key=="pole":fishing_requested.emit()
	elif key=="hook":hook_requested.emit()
	elif key=="coat":book.gear.coat_worn=not book.gear.get("coat_worn",false);game.write_save()
	elif key=="mallet":
		if not game.ashore and not game.helm and book.carry_id=="":game.resume();game.frost.equip()
	elif key=="candles":carry_supply.emit("candle")
	elif key.begins_with("lamp/"):carry_supply.emit("lantern/"+key.get_slice("/",1))
	else:game.ui.message(caption(key)+" × "+str(s.n))
	if visible:refresh(book)

func quick_use(host,index:int):
	book=host.econ;aboard=not host.ashore
	activate(Slots.PERSONAL+index)

func update_hotbar(e):
	if Time.get_ticks_msec()<next_hud_ms:return
	next_hud_ms=Time.get_ticks_msec()+350
	book=e
	var cells:Array=e.inventory_slots.grid(e)
	for i in Slots.HOTBAR:
		var s:Dictionary=cells[i+Slots.PERSONAL]
		var key:String=s.get("key","")
		var active:bool=(key=="pole" and game.angling.equipped) or (key=="hook" and game.sea_work.hook.equipped) or (key=="mallet" and is_instance_valid(game.frost) and game.frost.armed)
		var stamp:String=key+"|"+str(s.get("n",0))+"|"+str(active)
		if hud_keys[i]==stamp:continue
		hud_keys[i]=stamp
		hud_cells[i].add_theme_stylebox_override("normal",ui.Bridge.plate(active,3.,3.))
		hud_cells[i].icon=graphic(s.key) if not s.is_empty() else null
		hud_cells[i].get_node("Quantity").text=str(s.n) if not s.is_empty() else ""
