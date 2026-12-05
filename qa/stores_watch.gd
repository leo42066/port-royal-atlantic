extends SceneTree
var g
var failures:=0
var images:=OS.get_environment("WATCH_DIR")
func check(ok:bool,what:String):
	print(("OK " if ok else "FAIL ")+what)
	if not ok:failures+=1
func tick(n:int):
	for t in n:
		g.stow.update_hand()
		g.stow.step(1./24.)
		g.stow.draw_cargo()
		await process_frame
func choose(pane:int,key:String):
	var m=g.supply_chest
	for i in m.panes[pane].item_count:
		if m.panes[pane].get_item_metadata(i)==key:
			m.panes[pane].select(i);m.panes[pane].item_selected.emit(i);return
	check(false,"select "+key)
func shot(key:String):
	if images!="":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(images.path_join(key+".png"))
func _initialize():call_deferred("watch")
func watch():
	g=load("res://voyage.tscn").instantiate()
	root.add_child(g);g.inspecting=true;g.new_game(12,0,2)
	g.set_process(false);g.set_physics_process(false)
	g.ashore=false;g.below=true;g.helm=false;g.below_at=Vector2(.98,.13);g.yaw=0.;g.pitch=-.59
	g._process(.016)
	g.ui.hud.hide()
	for i in range(1,AudioServer.bus_count):
		AudioServer.set_bus_mute(i,AudioServer.get_bus_name(i)!=g.preferences.bus_for("Ship & gear",false))
	g.muted=false
	var e=g.econ
	var box:={"uid":"cask","lot":-1,"serial":301,"equipment":"cask","port":12,"where":"hand","kind":"Barrel","lb":140.,"drinks":100.,"roll":0.}
	e.packages.cask=box;e.carry_id="cask";e.cargo_turn=0.
	g.stow.sync()
	var jet=g.stow.held_view.get_node("WaterPour")
	await tick(24)
	check(not jet.jet.visible and not jet.player.playing and box.drinks==100.,"upright is silent and keeps water")
	for n in 24:
		box.roll=(n+1)*PI/48.;await tick(1)
	var previous:float=box.drinks
	await tick(48)
	check(absf(box.drinks-previous+8.)<.001,"two seconds sideways costs eight drinks")
	check(jet.jet.visible and jet.mesh.get_surface_count()==1 and jet.player.playing,"jet and spatial sound active")
	print("Outlet ",jet.outlet," impact ",jet.impact," length ",jet.player.stream.get_length())
	check(jet.impact.y<jet.outlet.y and absf(g.interior.to_local(jet.impact).y)<.03,"spill reaches hold boards")
	check(jet.player.stream.get_length()>9. and jet.player.stream.loop,"recorded loop decoded")
	await shot("pour")
	for n in 12:box.roll=(11-n)*PI/24.;await tick(1)
	previous=box.drinks
	await tick(22)
	check(not jet.jet.visible and not jet.player.playing and previous==box.drinks,"righting barrel stops spill")
	box.where="hold";box.at=Vector3(1.12,.3,-1.8);box.angles=Vector3(0,0,PI*.5);box.drinks=6.
	e.carry_id="";g.stow.sync()
	jet=g.stow.visuals.cask.get_node("WaterPour")
	await tick(20)
	check(jet.jet.visible and jet.player.playing and box.drinks<6.,"placed on side continues leaking")
	await tick(34)
	check(not jet.jet.visible and not jet.player.playing and box.drinks==0.,"empty stops and stays silent")
	var chest:={"uid":"chest","lot":-1,"serial":302,"equipment":"chest","port":12,"where":"hold","at":Vector3(-1,.25,-1),"kind":"Chest","lb":32,"contents":{"candles":8,"water":12,"bait":42}}
	e.packages.chest=chest;e.gear.charcoal=12;e.gear.bait=36;e.gear.candles=0;e.food=5;e.water=4
	e.pantry.add("Mahi-mahi");e.pantry.add("Mahi-mahi")
	var m=g.supply_chest;m.open(chest)
	choose(0,"charcoal")
	for n in 4:m.plus.pressed.emit()
	m.minus.pressed.emit()
	check(m.amount.text=="4","quantity buttons")
	m.amount.text="16";m.move.pressed.emit()
	check(e.gear.charcoal==12 and not chest.contents.has("charcoal"),"excess quantity rejected")
	m.amount.text="4"
	m.move.pressed.emit()
	check(e.gear.charcoal==8 and chest.contents.charcoal==4 and m.cards[1].charcoal.count==4,"quantity stow updates both panes")
	check(g.inventory.images.charcoal.get_width()==192,"new charcoal illustration loaded")
	await tick(8);await shot("chest");await tick(40)
	choose(1,"charcoal");m.stack.pressed.emit()
	check(e.gear.charcoal==12 and chest.contents.charcoal==0,"take stack")
	m.stack.pressed.emit();check(e.gear.charcoal==12 and chest.contents.charcoal==0,"no duplicate transfer on second click")
	g.queue_free()
	await process_frame
	quit(int(failures>0))
