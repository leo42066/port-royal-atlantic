extends Node
const Brazier=preload("res://galley/brazier.gd")
var game
var rig
var frame:=PanelContainer.new()
var supplies:=OptionButton.new()
var cards:=GridContainer.new()
var slots:Array=[]
var match_button:=Button.new()
var fuel_button:=Button.new()
var note:Label
var seen_revision:=-1
var selected:=""
var display_time:=0.
var scan_time:=0.

func setup(owner_game):
	game=owner_game
	game.ui.root.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	frame.grow_horizontal=Control.GROW_DIRECTION_BOTH;frame.grow_vertical=Control.GROW_DIRECTION_BOTH
	frame.add_theme_stylebox_override("panel",game.ui.panel_style(game.ui.PANEL))
	var col:=VBoxContainer.new();col.add_theme_constant_override("separation",7);frame.add_child(col)
	var head:=HBoxContainer.new();col.add_child(head)
	game.ui.C.art(head,game.ui.C.sprite("charcoal",true),47,42)
	var title:Label=game.ui.label(head,"Ship’s Charcoal Grill",26,game.ui.GOLD)
	game.ui.C.rule(col)
	title.add_theme_font_override("font",game.ui.title_font)
	var row:=HBoxContainer.new();col.add_child(row)
	game.ui.label(row,"From your bag",15,game.ui.SOFT);supplies.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(supplies)
	supplies.add_theme_constant_override("icon_max_width",42)
	supplies.item_selected.connect(func(index):selected=str(supplies.get_item_metadata(index));update_menu())
	col.add_child(match_button)
	match_button.text="Light charcoal"
	match_button.pressed.connect(func():game.econ.pantry.ignite();game.write_save())
	col.add_child(fuel_button)
	fuel_button.pressed.connect(func():
		if game.page=="grill" and game.econ.gear.charcoal>0 and game.econ.pantry.refuel():
			game.econ.gear.charcoal-=1
			game.econ.career.add("charcoal")
			game.write_save()
			update_menu())
	col.add_child(cards);cards.add_theme_constant_override("h_separation",12)
	note=game.ui.label(col,"",14,game.ui.GOLD)
	var close:Button=game.ui.button(col,"Return to deck   [Esc]","");close.pressed.connect(game.resume)
	frame.hide()
	fit_ship()

func fit_ship():
	rig=Brazier.new()
	game.vessel.add_child(rig);rig.name="ShipsCharcoalGrill"
	rig.setup(game.econ.pantry.capacity)
	var z:float=game.stow.length*.082
	var x:float=game.stow.half_width(z)-rig.half_size.x-float([.30,.55,.55,1.45,1.45,1.75,1.45][game.econ.hull])
	rig.position=Vector3(x,game.stow.deck_top(z,x)+.008,z)
	game.stow.surface_block(rig.position+Vector3.UP*.20,Vector3(rig.half_size.x*2.,.40,rig.half_size.y*2.))
	scan_time=0.

func blocks_walk(old:Vector2,at:Vector2) -> bool:
	if not rig or old==at:return false
	var extent:Vector2=rig.half_size+Vector2(.14,.14)
	var center:=Vector2(rig.position.x,rig.position.z)
	var zone:=Rect2(center-extent,extent*2.)
	return zone.has_point(at) and (not zone.has_point(old) or at.distance_squared_to(center)<old.distance_squared_to(center))

func target() -> bool:
	if not rig or not game.sea_work.free_deck() or game.econ.carry_id!="" or game.in_aft_cabin():return false
	return game.sea_work.at_target(rig.to_global(Vector3.UP*.37),2.45,.94)

func small_button(parent:Control,caption:String,callback:Callable) -> Button:
	var b:=Button.new();b.text=caption;parent.add_child(b);b.pressed.connect(callback);return b

func open():
	if not target():return
	game.journal_shade.show();frame.move_to_front();game.angling.pulling=false;game.page="grill";game.ui.hud.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	for child in cards.get_children():cards.remove_child(child);child.queue_free()
	slots.clear()
	var n:int=game.econ.pantry.capacity
	cards.columns=2 if n>=2 else 1
	for i in n:
		var card:VBoxContainer=game.ui.C.card(cards,330,"tile",15,7)
		var photo:TextureRect=game.ui.C.art(card,null,100,54 if n>2 else 120)
		var label:Label=game.ui.label(card,"",15)
		var input:Label=game.ui.label(card,"",14,game.ui.SOFT)
		var bar:=ProgressBar.new();bar.custom_minimum_size.y=8;bar.show_percentage=false;card.add_child(bar)
		var row:=HBoxContainer.new();card.add_child(row)
		var one:=small_button(row,"Add 1",transfer.bind(i,"one"))
		var stack:=small_button(row,"Add stack",transfer.bind(i,"stack"))
		var remove:=small_button(row,"Take raw",transfer.bind(i,"return"))
		var output:Label=game.ui.label(card,"",14,game.ui.GOLD)
		var collect:=small_button(card,"Collect cooked",transfer.bind(i,"collect"))
		slots.append({"photo":photo,"title":label,"input":input,"bar":bar,"output":output,"one":one,"stack":stack,"remove":remove,"collect":collect})
	frame.show();note.text="";seen_revision=-1;update_menu();supplies.grab_focus()

func hide_menu():
	if frame.visible:game.journal_shade.hide()
	frame.hide()

func transfer(i:int,action:String):
	if game.page!="grill":return
	var pantry=game.econ.pantry
	var moved:=0
	if action in ["return","collect"]:
		var items:Array=pantry.grates[i].output if action=="collect" else pantry.grates[i].input
		var order:={};var count:=0
		for j in range(items.size()-1,-1,-1):
			var key:String=game.econ.inventory_slots.meal_key(items[j])
			order[key]=order.get(key,0)+1
			if not game.econ.inventory_slots.accepts(game.econ,order):break
			count+=1
		if not count:note.text="Inventory full. The food stays on the grate.";return
		moved=pantry.collect(i,action=="collect",count)
	match action:
		"one","stack":moved=pantry.stack(i,selected,1 if action=="one" else pantry.input_limit)
	if moved:
		note.text="%d moved to your bag."%moved if action in ["return","collect"] else "%d added to the grate."%moved
		game.write_save()
	update_menu()

const Gear=preload("res://fishing/gear.gd")
func food_art(species:String,cooked:bool,large:=false)->Texture2D:
	if Gear.D.data.species.has(species):
		return Gear.icon(Gear.D.data.species[species].id,cooked,large)
	return game.inventory.meal_icon(species,cooked)

func update_menu():
	if not frame.visible:return
	var p=game.econ.pantry
	match_button.visible=not p.lit and p.fuel_seconds>0.
	var secs:=ceili(float(p.fuel_seconds))
	fuel_button.text="%s %02d:%02d   ·   Add %d min   ·   %d in bag"%["Burning" if p.lit else "Cold",secs/60,secs%60,int(p.MEASURE_SECONDS)/60,game.econ.gear.charcoal]
	fuel_button.disabled=game.econ.gear.charcoal<=0 or p.fuel_seconds>p.BURN_SECONDS*.75+.00001
	if seen_revision!=p.revision:
		seen_revision=p.revision
		var counts:Dictionary={}
		for item in p.bag.values():
			if not item.cooked:counts[item.species]=1+int(counts.get(item.species,0))
		supplies.clear()
		var names:=counts.keys();names.sort()
		for species in names:
			supplies.add_icon_item(food_art(species,false),"%s × %d"%[species,counts[species]])
			supplies.get_popup().set_item_icon_max_width(supplies.item_count-1,42)
			supplies.set_item_metadata(supplies.item_count-1,species)
		if names.is_empty():
			supplies.add_item("No raw food in bag");selected=""
		else:
			if not counts.has(selected):selected=names[0]
			supplies.select(names.find(selected))
		supplies.disabled=names.is_empty()
	for i in slots.size():
		var widgets:Dictionary=slots[i];var slot:Dictionary=p.grates[i]
		var waiting:bool=not slot.input.is_empty()
		var blocked:bool=waiting and not p.can_cook(slot)
		var item:Dictionary=slot.input.front() if waiting else {}
		var seconds:float=p.duration(item) if waiting else 0.
		widgets.title.text="Grate %d   ·   "%(i+1)+("Collect output to resume" if blocked else "Add charcoal to resume" if waiting and p.fuel_seconds<=0. else "%ds remaining"%ceili(seconds-slot.elapsed) if waiting else "Ready")
		widgets.input.text="Raw   ·   %s × %d"%[item.species,slot.input.size()] if waiting else "Raw   ·   Empty"
		widgets.output.text="Grilled   ·   %s × %d/%d"%[slot.output[0].species,slot.output.size(),p.output_limit] if not slot.output.is_empty() else "Cooked   ·   Empty"
		widgets.photo.texture=food_art(item.species,false,true) if waiting else food_art(slot.output[0].species,true,true) if not slot.output.is_empty() else game.ui.C.sprite("charcoal",true)
		widgets.bar.value=100.*slot.elapsed/seconds if waiting else 0.
		var permit:bool=selected!="" and (not waiting or selected==item.species) and slot.input.size()<p.input_limit
		widgets.one.icon=food_art(selected,false) if selected!="" else null
		widgets.collect.icon=food_art(slot.output[0].species,true) if not slot.output.is_empty() else null
		for button in [widgets.one,widgets.collect]:button.add_theme_constant_override("icon_max_width",34)
		widgets.one.tooltip_text="Base value  ·  Raw %d  ·  Grilled %d silver"%[p.Catalog.price(selected),p.Catalog.price(selected,true)] if p.Catalog.SPECIES.has(selected) else ""
		widgets.collect.tooltip_text="Base value  ·  %d silver each"%p.price(slot.output[0]) if not slot.output.is_empty() and p.fish(slot.output[0]) else ""
		widgets.one.disabled=not permit;widgets.stack.disabled=not permit
		widgets.remove.disabled=not waiting;widgets.collect.disabled=slot.output.is_empty()

func draw(t:float):
	if not rig:return
	rig.visible=not game.below
	var visible_near:bool=rig.visible and game.active and game.eye.global_position.distance_squared_to(rig.global_position)<625.
	if not visible_near:
		rig.smoke.emitting=false
		if rig.sound.playing:rig.sound.stop()
		return
	var wind:=Vector3(-sin(game.from),0.,cos(game.from))*float(game.wind_speed)
	var running:bool=game.page in ["","grill"]
	if running:display_time+=game.get_process_delta_time()
	rig.draw(game.econ.pantry,wind,game.muted,running,game.ocean.sun.light_energy<.6,display_time)
