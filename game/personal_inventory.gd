extends PanelContainer
const Slots=preload("res://inventory/slots.gd")
const Symbols=preload("res://ui/symbols.gd")
const TITLES={"food":"Ship’s biscuit","water":"Drinking water","bait":"Shrimp pieces","candles":"Spare candle","charcoal":"Charcoal","hook":"Rope hook","pole":"Light fishing pole","coat":"Wool sea coat","mallet":"Ice mallet"}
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
const C=preload("res://ui/cinematic.gd")
var filters:=[]
var category:=0
var rail:VBoxContainer
var search:=LineEdit.new()
var personal_grid:GridContainer
var hot_grid:GridContainer
var preview_card:PanelContainer
var portrait:=TextureRect.new()
var item_title:Label
var item_note:Label
var panel_body:=HBoxContainer.new()
var readout:VBoxContainer
var specs:=VBoxContainer.new()

func attribute(symbol:String,field:String,value:String):
	var row:=HBoxContainer.new();specs.add_child(row);row.add_theme_constant_override("separation",8)
	C.art(row,C.sprite(symbol),22,22)
	var key:Label=ui.label(row,field,16,ui.SOFT);key.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var amount:Label=ui.label(row,value,16,C.GOLD)
	amount.size_flags_horizontal=SIZE_EXPAND_FILL;amount.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	amount.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;amount.vertical_alignment=VERTICAL_ALIGNMENT_CENTER

func inspect_slot(s:Dictionary):
	for child in specs.get_children():specs.remove_child(child);child.queue_free()
	portrait.texture=graphic(s.key) if not s.is_empty() else C.sprite("chest",true)
	portrait.modulate=Color.WHITE
	item_title.text=caption(s.key) if not s.is_empty() else "Select an item"
	item_note.text="Choose a stack to inspect it or move a quantity."
	specs.get_parent().get_parent().visible=not s.is_empty()
	if s.is_empty():return
	attribute("chest","Location","Chest" if source_chest else "Hotbar  ·  "+str(selected-Slots.PERSONAL+1) if selected>=Slots.PERSONAL else "Personal inventory")
	attribute("bag","Quantity",str(s.n))
	if s.has("ids"):
		var item:Dictionary=Slots.meals(book,source(source_chest))[s.ids[0]]
		attribute("hunger","Hunger","+%d"%book.pantry.fullness(item))
		item_note.text=""
		if book.pantry.fish(item):
			attribute("pin","First catch",str(item.get("origin_zone","Earlier catch")))
			attribute("coins","Local offer","%d silver"%book.fish_quote(item,game.last_port))
			item_note.text="Price shown for the first fish in this stack."
	else:
		var uses={"pole":"Equip on deck or by the water. Face open water to cast.","charcoal":"Fuel for the ship’s grill.","bait":"Taken from your supplies when you cast.","candles":"Replace a spent lantern candle.","coat":"Wear for warmth in cold weather.","mallet":"Clear ice on deck.","hook":"Retrieve drifting barrels.","food":"Eat a ration to restore hunger.","water":"Drink to restore thirst."}
		item_note.text=uses.get(s.key,"")
		if str(s.key).begins_with("lamp/"):
			item_note.text="Carry the lantern or hang it aboard your ship."
		if s.key=="bait" or s.key.begins_with("bait/"):
			var id:String=AnglerGear.BAIT if s.key=="bait" else s.key.get_slice("/",1)
			item_note.text=AnglerGear.detail(id)+". One portion per cast. Select it in Fishing Equipment."
		if s.key=="pole":attribute("fish","Shrimp pieces",str(book.gear.get("bait",0)))

func setup(owner_ui):
	ui=owner_ui;game=ui.get_parent();ui.root.add_child(self)
	C.screen(self)
	var shell:=VBoxContainer.new();add_child(shell);shell.add_theme_constant_override("separation",19)
	C.header(shell,game,"inventory")
	shell.add_child(panel_body);panel_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	panel_body.add_theme_constant_override("separation",9)
	rail=C.card(panel_body,221,"panel",12,14);rail.get_parent().size_flags_vertical=SIZE_SHRINK_BEGIN
	ui.label(rail,"Inventory",26);C.rule(rail)
	for pair in [["All Items","all"],["Provisions","food"],["Fishing Gear","hook"],["Tools","hammer"],["Equipment","chest"],["Raw Fish","fish"],["Grilled Fish","hunger"]]:
		var b:Button=ui.button(rail,pair[0],"")
		ui.Style.mark(b,pair[1]);b.custom_minimum_size.y=48;b.add_theme_font_size_override("font_size",18);b.add_theme_constant_override("icon_max_width",29)
		b.add_theme_stylebox_override("normal",C.frame("rail",12,5));b.add_theme_constant_override("h_separation",9)
		b.toggle_mode=true;filters.append(b);b.pressed.connect(filter_by.bind(filters.size()-1))
	var col:=C.card(panel_body,0,"panel",14,11);col.add_theme_constant_override("separation",7)
	var line:=HBoxContainer.new();col.add_child(line)
	title=ui.label(line,"Inventory",24,C.WHITE);title.size_flags_horizontal=SIZE_EXPAND_FILL
	title.clip_text=true;search.placeholder_text="Search inventory…";search.custom_minimum_size.x=177
	line.add_child(search);search.text_changed.connect(func(_t):apply_filter())
	personal_buttons.append_array(make_grid(col,"Personal inventory",10,5,false,0))
	personal_grid=personal_buttons[0].get_parent()
	personal_buttons.append_array(make_grid(col,"Hotbar",9,5,false,10))
	hot_grid=personal_buttons[10].get_parent()
	col.add_child(chest_area)
	chest_buttons=make_grid(chest_area,"Physical chest",27,9,true,0)
	detail=ui.label(col,"",14);detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	readout=C.card(panel_body,437,"panel",15,12);readout.add_theme_constant_override("separation",6)
	item_title=ui.label(readout,"",29);item_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	C.rule(readout)
	preview_card=PanelContainer.new();readout.add_child(preview_card)
	preview_card.add_theme_stylebox_override("panel",C.frame("tile",3,3));preview_card.size_flags_vertical=SIZE_EXPAND_FILL
	C.backdrop(preview_card,"deck",Color("#aaabad"))
	portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size=Vector2(280,178);preview_card.add_child(portrait)
	portrait.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	C.rule(readout)
	item_note=ui.label(readout,"",16,ui.INK)
	item_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;item_note.size_flags_vertical=SIZE_SHRINK_BEGIN
	var inset:=C.card(readout,0,"tile",11,6);inset.add_child(specs);specs.add_theme_constant_override("separation",3)
	specs.get_parent().get_parent().visible=false
	readout.add_child(buttons);buttons.add_theme_constant_override("separation",6);buttons.alignment=BoxContainer.ALIGNMENT_CENTER
	ui.label(buttons,"Move",18,C.GOLD);qty.min_value=1;qty.max_value=64;qty.step=1;qty.value=1
	for delta in [-1,1]:
		var step:Button=ui.button(buttons,"−" if delta<0 else "+","")
		step.custom_minimum_size.x=34;step.alignment=HORIZONTAL_ALIGNMENT_CENTER
		step.tooltip_text="Move one fewer" if delta<0 else "Move one more"
		step.pressed.connect(func():qty.value=clampf(qty.value+delta,1.,qty.max_value))
		if delta<0:buttons.add_child(qty);qty.custom_minimum_size.x=66
	ui.button(buttons,"Half","").pressed.connect(func():qty.value=maxi(1,floori(qty.max_value/2.)))
	ui.button(buttons,"All","").pressed.connect(func():qty.value=qty.max_value)
	var actions:=HBoxContainer.new();readout.add_child(actions);actions.add_theme_constant_override("separation",6)
	action_button=ui.button(actions,"Use","");action_button.pressed.connect(use_selected);action_button.icon=C.sprite("bag")
	hang=ui.button(actions,"Hang lantern","");hang.icon=C.sprite("lantern",true);hang.pressed.connect(func():mount_lantern.emit(int(selected_key.get_slice("/",1))))
	discard=ui.button(actions,"Discard one","");discard.icon=C.sprite("back");discard.pressed.connect(discard_one)
	var leave:Button=ui.button(actions,"Close   [Esc]","");leave.pressed.connect(func():closed.emit());leave.icon=C.sprite("book")
	for b in actions.get_children():
		b.size_flags_horizontal=SIZE_EXPAND_FILL;b.alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width",25);b.custom_minimum_size.y=57
		b.add_theme_constant_override("v_separation",0);b.add_theme_font_size_override("font_size",16)
		b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP;b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_stylebox_override("normal",C.frame("row",7,4))
	action_button.add_theme_stylebox_override("normal",C.frame("selected",7,4))
	catch_button=ui.button(readout,"Collect catch from line","");catch_button.pressed.connect(collect_catch)
	note=ui.label(col,"",15,ui.SOFT);note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	hud_strip=HBoxContainer.new();ui.hud.add_child(hud_strip)
	hud_strip.anchor_left=.5;hud_strip.anchor_right=.5;hud_strip.anchor_top=1.;hud_strip.anchor_bottom=1.
	hud_strip.offset_left=-178;hud_strip.offset_right=353;hud_strip.offset_top=-80;hud_strip.offset_bottom=-14
	hud_strip.add_theme_constant_override("separation",0)
	hud_strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for i in Slots.HOTBAR:
		var btn:=Button.new();btn.focus_mode=Control.FOCUS_NONE;btn.mouse_filter=Control.MOUSE_FILTER_IGNORE
		btn.custom_minimum_size=Vector2(59,66);btn.add_theme_font_size_override("font_size",10);btn.add_theme_constant_override("icon_max_width",46)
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
	count.offset_right=-6;count.offset_bottom=-3
	count.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	count.vertical_alignment=VERTICAL_ALIGNMENT_BOTTOM
	count.add_theme_font_size_override("font_size",16 if compact else 17)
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
	ui.label(parent,caption,17,ui.GOLD)
	var pool:=GridContainer.new();pool.columns=columns;parent.add_child(pool);pool.add_theme_constant_override("h_separation",5);pool.add_theme_constant_override("v_separation",5)
	var cells:=[]
	var ring:=preload("res://ui/maritime.gd").box(Color.TRANSPARENT,Color("#f4d69eab"),1,4,4)
	ring.set_corner_radius_all(8)
	for i in count:
		var b:=Button.new();b.custom_minimum_size=Vector2(60,58);b.size_flags_horizontal=SIZE_EXPAND_FILL;b.toggle_mode=true;b.clip_text=true;b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size",11);b.add_theme_constant_override("icon_max_width",43)
		b.add_theme_stylebox_override("normal",C.frame("tile",4,4))
		b.add_theme_stylebox_override("focus",ring)
		b.add_theme_stylebox_override("hover",C.frame("panel",4,4))
		for state in ["pressed","hover_pressed"]:
			b.add_theme_stylebox_override(state,C.frame("selected",4,4))
		decorate_slot(b,i+1 if offset==Slots.PERSONAL and not is_chest else 0)
		b.pressed.connect(click_slot.bind(is_chest,i+offset));pool.add_child(b);cells.append(b)
	return cells

func meal_icon(species:String,cooked:bool)->Texture2D:
	return art_for("",{"item":{"species":species,"cooked":cooked},"icon":"fish"})

const AnglerGear=preload("res://fishing/gear.gd")
func art_for(id:String,entry:Dictionary)->Texture2D:
	if id.begins_with("bait/"):return AnglerGear.icon(id.get_slice("/",1))
	if id in ["pole","bait"]:return AnglerGear.icon("LightPole" if id=="pole" else "ShrimpPieces")
	var food:Dictionary=entry.get("item",{})
	if AnglerGear.D.data.species.has(food.get("species","")):
		return AnglerGear.icon(AnglerGear.D.data.species[food.species].id,food.get("cooked",false))
	var item:Dictionary=entry.get("item",{})
	var key:String=GRAPHICS.get(id,id)
	if id.begins_with("lamp/") or id.begins_with("lantern/"):key="lantern"
	if not item.is_empty():key=str(item.species).to_snake_case().replace("-","_").replace(" ","_")+("_cooked" if item.cooked else "")
	if images.has(key):return images[key]
	if key in ui.C.OUTFIT:
		images[key]=ui.C.sprite(key,true);return images[key]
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
	if key.begins_with("bait/"):return AnglerGear.D.data.stock[key.get_slice("/",1)].name
	if key.begins_with("raw/") or key.begins_with("grill/"):
		return ("Grilled " if key.begins_with("grill/") else "Raw ")+key.get_slice("/",1)
	if key.begins_with("lamp/"):
		var lamp:Dictionary=book.gear.lamps[int(key.get_slice("/",1))]
		return "Lantern · %d%% wax"%ceili(lamp.wax)
	return TITLES.get(key,key.capitalize())

func open(economy,box:Dictionary={}):
	game.journal_shade.show()
	book=economy;chest_uid=box.get("uid","");chest_area.visible=chest_uid!=""
	clear_selection();category=0;search.clear()
	var storing:=chest_uid!=""
	rail.get_parent().visible=not storing
	personal_grid.columns=10 if storing else 5;hot_grid.columns=9 if storing else 5
	for b in personal_buttons+chest_buttons:
		b.custom_minimum_size=Vector2(61,61) if storing else Vector2(78,96)
		b.add_theme_constant_override("icon_max_width",52 if storing else 86)
	refresh(economy);show();personal_buttons[0].grab_focus()

func filter_by(index:int):
	category=index;apply_filter()

func apply_filter():
	if not book:return
	var counts:=[0,0,0,0,0,0,0]
	for side in [false,true]:
		if side and chest_uid=="":continue
		var grid:Array=book.inventory_slots.grid(book,source(side))
		for i in grid.size():
			var s:Dictionary=grid[i]
			var key:String=s.get("key","")
			var group:=5 if key.begins_with("raw/") else 6 if key.begins_with("grill/") else 1 if key in ["food","water","charcoal"] else 2 if key in ["pole","bait"] or key.begins_with("bait/") else 3 if key in ["hook","mallet"] else 4
			if key!="":counts[group]+=1;counts[0]+=1
			var matches:bool=key=="" or ((category==0 or category==group) and (search.text.is_empty() or search.text.to_lower() in caption(key).to_lower()))
			var b:Button=chest_buttons[i] if side else personal_buttons[i]
			b.modulate=Color.WHITE if matches else Color("#777a87")
	for i in filters.size():
		var b:Button=filters[i];b.set_pressed_no_signal(i==category)
		b.text=b.text.get_slice("  (",0)+"  (%d)"%counts[i]
	title.text="Ship’s chest" if chest_uid!="" else filters[category].text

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
	apply_filter()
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
	if s.is_empty() and chest_uid=="":
		var first:Array=book.inventory_slots.grid(book)
		if not first[0].is_empty():
			portrait.texture=graphic(first[0].key);item_title.text=caption(first[0].key)
			item_note.text="Select this stack to inspect it or move a quantity."
	buttons.visible=not s.is_empty();qty.editable=not s.is_empty();qty.max_value=int(s.get("n",1))
	detail.text="Selected    /    "+caption(s.key)+"   × "+str(s.n) if not s.is_empty() else "Select a stack."
	if s.has("ids"):
		var item:Dictionary=Slots.meals(book,source(source_chest))[s.ids[0]]
		detail.text+="   ·   %d hunger"%book.pantry.fullness(item)
		if book.pantry.fish(item):detail.text+="   ·   %s   ·   %d silver"%[item.get("origin_zone","Earlier catch"),book.fish_quote(item,game.last_port)]
	var personal:=not source_chest and not s.is_empty()
	action_button.visible=personal and (s.has("ids") or s.key in ["food","water","pole","hook","coat","mallet","candles"] or str(s.key).begins_with("lamp/"))
	if action_button.visible:
		action_button.text="Eat" if s.has("ids") or s.key=="food" else "Drink" if s.key=="water" else ("Remove" if book.gear.get("coat_worn",false) else "Wear") if s.key=="coat" else "Carry" if s.key=="candles" or selected_key.begins_with("lamp/") else "Equip"
		action_button.icon=C.sprite("hunger" if action_button.text=="Eat" else "thirst" if action_button.text=="Drink" else "bag")
	hang.visible=personal and aboard and selected_key.begins_with("lamp/")
	discard.visible=personal and (s.has("ids") or selected_key in ["food","water","bait","candles","charcoal"] or selected_key.begins_with("bait/"))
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
	var fish:bool=game.angling.mode
	var ids:Array=game.angling.carried() if fish else []
	hud_strip.offset_right=117 if fish else 353
	for i in Slots.HOTBAR:
		hud_cells[i].visible=not fish or i<5
		if not fish or i>=5:continue
		var setup_id:int=ids[i] if i<ids.size() else -1
		var active:bool=setup_id>=0 and game.angling.bag.selected==setup_id
		var asset:String=game.angling.bag.rods[setup_id].rod if setup_id>=0 else ""
		var mark:String="rod/"+asset+str(active)
		if hud_keys[i]==mark:continue
		hud_keys[i]=mark
		hud_cells[i].add_theme_stylebox_override("normal",ui.Bridge.plate(active,3.,3.))
		hud_cells[i].icon=AnglerGear.icon(asset) if setup_id>=0 else null
		hud_cells[i].get_node("Quantity").text=""
	if fish:return
	var cells:Array=e.inventory_slots.grid(e)
	for i in Slots.HOTBAR:
		var s:Dictionary=cells[i+Slots.PERSONAL]
		var key:String=s.get("key","")
		var active:bool=(key=="pole" and game.angling.equipped) or (key=="hook" and game.sea_work.hook.equipped) or (key=="mallet" and is_instance_valid(game.frost) and game.frost.armed)
		var stamp:String=key+"|"+str(s.get("n",0))+"|"+str(active)
		if hud_keys[i]==stamp:continue
		hud_keys[i]=stamp
		hud_cells[i].add_theme_stylebox_override("normal",ui.Bridge.plate(true,3.,3.) if active else ui.Bridge.plate(false,3.,3.))
		hud_cells[i].icon=graphic(s.key) if not s.is_empty() else null
		hud_cells[i].get_node("Quantity").text=str(s.n) if not s.is_empty() else ""
