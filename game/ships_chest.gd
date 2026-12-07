extends PanelContainer
const Stores=preload("res://career/stores.gd")

var game
var uid:=""
var side:=false
var selection:=""
var panes:Array[ItemList]=[]
var cards:Array[Dictionary]=[{},{}]
var totals:Array[Label]=[]
var detail:Label
var feedback:Label
var amount:=LineEdit.new()
var minus:=Button.new()
var plus:=Button.new()
var move:=Button.new()
var stack:=Button.new()
const COUNTS={"food":"Ship’s biscuit","water":"Drinking water","bait":"Fishing bait","candles":"Candles","charcoal":"Charcoal","salt":"Preserving salt","coat":"Wool sea coat","mallet":"Ice mallet","pole":"Fishing pole","hook":"Rope hook"}
const ART={"food":"ration","candles":"candle"}
const DARK=Color("#132829")
const PAPER=Color("#e8d9bb")
const GOLD=Color("#dfc184")
const PALE=Color("#faf0d9")
const MUTED=Color("#b5c5bd")
const BG=Color("#1c3537")
func surface(color:Color,margin:int,edge:Color)->StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=color;style.set_corner_radius_all(4)
	style.set_border_width_all(1);style.border_color=edge
	for k in 4:style.set_content_margin(k,margin)
	return style
func command(button:Button,primary:bool):
	button.custom_minimum_size=Vector2(100,38)
	button.add_theme_font_size_override("font_size",16)
	button.add_theme_stylebox_override("normal",surface(GOLD if primary else BG,6,GOLD if primary else Color("#647b74")))
	button.add_theme_stylebox_override("hover",surface(PALE if primary else Color("#32504c"),6,GOLD))
	for key in ["font_color","font_hover_color","font_focus_color"]:
		button.add_theme_color_override(key,DARK if primary else PALE)
func setup(owner_game):
	game=owner_game
	game.ui.root.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	grow_horizontal=Control.GROW_DIRECTION_BOTH
	grow_vertical=Control.GROW_DIRECTION_BOTH
	custom_minimum_size=Vector2(834,510)
	add_theme_stylebox_override("panel",surface(DARK,22,Color("#ab9164")))
	var col:=VBoxContainer.new();col.add_theme_constant_override("separation",9)
	add_child(col)
	var head:=HBoxContainer.new();col.add_child(head)
	var intro:=VBoxContainer.new();head.add_child(intro);intro.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	game.ui.label(intro,"P E R S O N A L    S T O R E S",12,GOLD)
	game.ui.label(intro,"Ship’s chest",29,PALE)
	var close:=Button.new();head.add_child(close);close.text="Close   Esc";command(close,false)
	close.size_flags_vertical=Control.SIZE_SHRINK_CENTER;close.pressed.connect(game.resume)
	var both:=HBoxContainer.new();col.add_child(both);both.size_flags_vertical=Control.SIZE_EXPAND_FILL;both.add_theme_constant_override("separation",16)
	for i in 2:
		var panel:=PanelContainer.new();panel.add_theme_stylebox_override("panel",surface(BG,12,Color("#445953")))
		both.add_child(panel);panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var half:=VBoxContainer.new();panel.add_child(half)
		var bar:=HBoxContainer.new();half.add_child(bar)
		game.ui.label(bar,"Your bag" if i==0 else "In this chest",20,PALE).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		totals.append(game.ui.label(bar,"",14,MUTED))
		var list:=ItemList.new();panes.append(list)
		half.add_child(list);list.size_flags_vertical=Control.SIZE_EXPAND_FILL
		list.fixed_icon_size=Vector2i(39,39)
		list.add_theme_stylebox_override("panel",surface(Color("#172e30"),5,Color("#354846")))
		list.add_theme_font_size_override("font_size",16)
		list.add_theme_color_override("font_color",PALE)
		list.add_theme_color_override("font_selected_color",Color.WHITE)
		for key in ["selected","selected_focus"]:list.add_theme_stylebox_override(key,surface(Color("#365751"),3,GOLD))
		list.item_selected.connect(chosen.bind(i))
	var rail:=PanelContainer.new()
	rail.add_theme_stylebox_override("panel",surface(PAPER,11,GOLD))
	col.add_child(rail)
	var line:=HBoxContainer.new();line.add_theme_constant_override("separation",8);rail.add_child(line)
	var title:=VBoxContainer.new();line.add_child(title);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	game.ui.label(title,"TRANSFER",12,Color("#69583d"))
	detail=game.ui.label(title,"",17,DARK);detail.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	game.ui.label(line,"Qty",15,DARK)
	minus.text="−";plus.text="+"
	for button in [minus,plus]:
		command(button,false);button.custom_minimum_size.x=36
	minus.pressed.connect(adjust.bind(-1));plus.pressed.connect(adjust.bind(1))
	line.add_child(minus);line.add_child(amount);line.add_child(plus)
	amount.alignment=HORIZONTAL_ALIGNMENT_CENTER;amount.select_all_on_focus=true;amount.max_length=9
	amount.add_theme_stylebox_override("normal",surface(DARK,4,GOLD))
	amount.add_theme_font_size_override("font_size",16)
	line.add_child(move);command(move,true);move.pressed.connect(send.bind(false))
	line.add_child(stack);command(stack,false);stack.pressed.connect(send.bind(true))
	feedback=game.ui.label(col,"",14,MUTED)
	hide()
func open(box:Dictionary):
	uid=box.uid
	game.page="chest"
	game.ui.hud.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	feedback.text="Choose an item from either side to move it."
	show()
	selection=""
	select_side(false)
func select_side(taking:bool):
	side=taking
	var e=game.econ
	game.inventory.book=e
	var box:Dictionary=e.packages[uid]
	for i in 2:
		var entries:Dictionary=cards[i]
		entries.clear()
		for key in COUNTS:
			var n:=int(box.contents.get(key,0)) if i==1 else int(e.get(key) if key in ["food","water"] else e.gear.get(key,0))
			if n>0:entries[key]={"title":COUNTS[key],"count":n,"icon":("hunger" if key=="food" else "thirst" if key=="water" else ART.get(key,key)),"item":{}}
		var src:Dictionary=box.contents.get("meals",{}) if i==1 else e.pantry.bag
		for item in src.values():
			var title:String=e.pantry.title(item)
			var key:="meal/"+title
			if not entries.has(key):entries[key]={"title":title,"count":0,"icon":"fish","item":item}
			entries[key].count+=1
		for k in e.gear.lamps.size():
			var lamp:Dictionary=e.gear.lamps[k]
			if (lamp.get("chest","")==uid if i==1 else lamp.hull==-1 and not lamp.has("chest")):
				entries["lamp/"+str(k)]={"title":"Lantern · %d%% candle"%ceili(lamp.wax),"count":1,"icon":"lantern","item":{}}
		var pane:=panes[i];pane.clear()
		totals[i].text="%s / %s"%[game.Weight.grams(Stores.carried(e) if i==0 else Stores.chest(e,box)),game.Weight.grams(1000.*(Stores.TRIAL.data.personal_kg if i==0 else Stores.TRIAL.data.chest_kg))]
		if entries.is_empty():pane.add_item("Nothing stored here" if i else "Bag is empty",null,false)
		for key:String in entries:
			var r:Dictionary=entries[key]
			var art_id:String="lantern" if key.begins_with("lamp/") else ART.get(key,key)
			var index:=pane.add_item("%s    × %d"%[r.title,r.count],game.inventory.art_for(art_id,r))
			pane.set_item_metadata(index,key)
			if not r.item.is_empty():pane.set_item_tooltip(index,("%d silver · "%e.fish_quote(r.item,e.board_port) if e.pantry.fish(r.item) else "")+"+%d%% fullness"%e.pantry.fullness(r.item))
			if key==selection and i==int(side):pane.select(index)
	update_buttons()
func chosen(index:int,i:int):
	if panes[i].get_item_metadata(index)==null:return
	side=i==1;selection=panes[i].get_item_metadata(index)
	panes[1-i].deselect_all()
	update_buttons()
func update_buttons():
	var r:Dictionary=cards[int(side)].get(selection,{})
	var enabled:=not r.is_empty()
	if not enabled:selection=""
	move.disabled=not enabled;stack.disabled=not enabled
	minus.disabled=not enabled;plus.disabled=not enabled
	amount.text="1" if enabled else "";amount.editable=enabled
	detail.text=str(r.get("title","Select an item"))
	move.text="←  Take" if side else "Stow  →"
	stack.text="Take stack" if side else "Stow stack"
func adjust(step:int):
	var count:=int(cards[int(side)].get(selection,{}).get("count",1))
	amount.text=str(clampi(amount.text.to_int()+step,1,count))
func send(whole:bool):
	var r:Dictionary=cards[int(side)].get(selection,{})
	if r.is_empty():return
	var n:=int(r.count) if whole else amount.text.to_int()
	if (not whole and not amount.text.is_valid_int()) or n<1 or n>int(r.count):
		feedback.text="Choose a quantity from 1 to %d."%r.count
		return
	feedback.text=("%s   %s × %d"%["Took" if side else "Stowed",r.title,n])
	transfer(selection,n)

func transfer(key:String,amount:int):
	if game.page!="chest" or amount<1 or not game.econ.packages.has(uid):return
	var e=game.econ
	var box:Dictionary=e.packages[uid]
	var store:Dictionary=box.contents
	var grams:=Stores.grams("lantern" if key.begins_with("lamp/") else key)*amount
	if key.begins_with("meal/"):
		var source:Dictionary=store.get("meals",{}) if side else e.pantry.bag
		var count:=0
		for item in source.values():
			if e.pantry.title(item)==key.substr(5) and count<amount:
				grams+=Stores.meal(item);count+=1
	if not (Stores.fits(e,grams) if side else Stores.chest_fits(e,box,grams)):
		feedback.text="Too heavy for the destination. Choose a smaller quantity.";return
	if key in ["pole","hook","mallet"] and side and e.gear.get(key,false):
		feedback.text="You already carry this tool.";return
	if COUNTS.has(key):
		var in_bag:=int(e.get(key) if key in ["water","food"] else e.gear.get(key,0))
		var in_chest:=int(store.get(key,0))
		if amount>(in_chest if side else in_bag):return
		var moved:=amount if side else -amount
		store[key]=in_chest-moved
		if key in ["water","food"]:e.set(key,in_bag+moved)
		elif key in ["pole","hook","mallet"]:
			e.gear[key]=bool(in_bag+moved)
			if not side and key=="pole":game.angling.put_away(false)
			if not side and key=="hook":game.sea_work.hook.reset()
			if not side and key=="mallet":game.frost.put_away()
		else:e.gear[key]=in_bag+moved
		if key=="coat" and not e.gear.coat:e.gear.coat_worn=false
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
