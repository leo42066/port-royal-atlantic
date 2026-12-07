extends SceneTree
var g
func _initialize():call_deferred("run")
func capture(key:String):
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OS.get_environment("CAPTURE")+"/"+key+".jpg",.94)
func run():
	g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.inspecting=true;g.muted=true;g.new_game(10,0,2);g.set_process(false);g.set_physics_process(false)
	g.tied=false;g.helm=false;g.ashore=false;g.econ.gear.mallet=true;g.econ.gear.hook=true
	g.p=g.atlas.at(10,Vector2(310.,0.));g.history_valid=false
	g.deck=Vector2(.7,2.4);g.yaw=-.18;g.pitch=-.38;g.update_weather(.1);g.present_frame(.03,1.)
	var evt=InputEventKey.new();evt.keycode=KEY_K;evt.pressed=true
	g.sea_work.hook.input(evt);g.sea_work.hook.draw();g.write_hud()
	await capture("equipped-hook")
	g.sea_work.hook.reset()
	var observation:Dictionary=g.weather.sampled(g.p)
	observation.temperature_c=-10.;observation.precipitation=1.
	g.frost.advance(12000.,observation,Vector2(1,0),1.)
	g.frost.equip();g.write_hud();await capture("deck-ice-and-mallet")
	g.helm=true;g.tied=true;g.snap_berth()
	g.open_desk("yard");g.desk_cmd("book_page","catalog");g.desk_cmd("catalog_hull",2);g.desk_cmd("catalog_yard",g.Ledger.yard_index(g.atlas,"Nagasaki"))
	await capture("ship-catalog")
	g.free();await process_frame;quit()
