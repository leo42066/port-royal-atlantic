extends SceneTree
var failed:=false
func check(ok:bool,reason:String):
	if not ok:print("FAIL ",reason);failed=true
func retained(old:Variant,updated:Variant)->bool:
	if old is Dictionary and updated is Dictionary:
		for key in old:
			if not updated.has(key) or not retained(old[key],updated[key]):return false
		return true
	return str_to_var(var_to_str(old))==str_to_var(var_to_str(updated))
func _initialize():call_deferred("run")
func account(g)->Dictionary:
	return {"silver":g.econ.money,"hull":g.econ.hull,"water":g.econ.water,"fit":g.econ.ocean_fit,"gear":g.econ.gear,"pantry":g.econ.pantry.data(),"cargo":g.econ.packages,"contracts":g.econ.lots,"position":g.p,"port":g.last_port,"time":g.clock,"dest":g.dest,"seen":g.econ.seen,"marks":g.ui.chart.marks}.duplicate(true)
func run():
	var g=load("res://voyage.tscn").instantiate();root.add_child(g)
	g.set_process(false);g.set_physics_process(false)
	var fixture="user://augustine.fixture"
	if OS.get_environment("STAGE")=="old":
		g.new_game(10,-1,2)
		g.econ.money=813;g.econ.gear.hook=true;g.econ.gear.pole=true;g.econ.gear.bait=43
		for dest in [2,0,1]:
			var row=g.econ.board[0];row.service=true;row.dest=dest;row.qty=2;row.bonus=0;row.barrels=1
			g.econ.accept(0)
		var i:=0
		for box in g.econ.packages.values():
			g.econ.move_piece(box,"hold");box.at=Vector3(0,1.,-2.+i);i+=1
		g.stow.sync()
		g.set_dest(2);g.ui.chart.marks.append(g.p+Vector2(900,80))
		var was=g.econ.water
		var list=g.econ.candidates(10)
		g.open_desk("yard")
		if g.desk.has_method("quote"):
			g.desk_cmd("quote",["refit",2]);g.desk_cmd("confirm_order",0)
		else:g.desk_cmd("refit",0)
		check(g.econ.water==was+8 and g.econ.money==513 and g.econ.tier()==3 and g.econ.candidates(10)==list,"original refit")
		check(g.write_save(),"old save")
		var file=FileAccess.open(fixture,FileAccess.WRITE);file.store_var(account(g));file.close()
	else:
		check(g.read_save(),"read")
		g.active=true
		var expected:Dictionary=FileAccess.open(fixture,FileAccess.READ).get_var()
		var current=account(g)
		for k in expected:
			check(retained(expected[k],current[k]),k)
		check(g.stow.bodies.size()==6 and g.econ.lots.size()==3,"physical freight")
		g.open_desk("yard");g.desk_cmd("quote",["refit",2]);g.desk_cmd("confirm_order",0)
		check(g.econ.money==513,"repeat purchase")
		g.econ.ocean_fit=false
		var water=g.econ.water
		g.desk_cmd("quote",["refit",2]);g.desk_cmd("cancel_order",0);g.desk_cmd("confirm_order",0)
		check(g.econ.money==513 and not g.econ.ocean_fit,"cancel")
		g.desk_cmd("quote",["refit",2]);g.desk_cmd("confirm_order",0);g.desk_cmd("confirm_order",0)
		check(g.econ.money==513 and not g.econ.ocean_fit and g.econ.water==water,"removed purchase")
		check(g.read_save() and g.econ.money==513 and g.stow.bodies.size()==6,"cargo reload")
		g.active=true;g.resume()
		g.chart()
		var ch=g.ui.chart
		ch.zoom=.25;ch.focus_point=Vector2.ZERO;ch.recenter()
		check(ch.zoom==.25 and ch.focus_point==g.p and ch.discovered.has(10) and ch.marks.size()==1,"chart")
		var e=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_WHEEL_UP;e.pressed=true
		check(not g.wheel_sheet(e),"map context")
		g.tied=false;g.speed=2.
		var start=g.p;var clock=g.clock
		for j in 60:g._physics_process(1./60.)
		check(g.clock>clock and g.p!=start and ch.vessel.distance_to(g.p)<1.,"live chart")
		g.resume();g.helm=true;g.trim=.5
		check(g.wheel_sheet(e) and is_equal_approx(g.trim,.45),"wheel")
		e.shift_pressed=true;e.button_index=MOUSE_BUTTON_WHEEL_DOWN
		check(g.wheel_sheet(e) and is_equal_approx(g.trim,.46),"fine")
		g.preferences.put("Clock format","12-hour")
		check(g.clock_text(0,5)=="12:05 AM" and g.clock_text(12,0)=="12:00 PM" and g.clock_text(23,59)=="11:59 PM","12h")
		g.preferences.put("Clock format","24-hour");check(g.clock_text(0,5)=="00:05","24h")
		var stale={"service":false,"origin":10,"dest":0,"good":"missing-stock-fixture","qty":2}
		var live={"service":true}
		var signed=g.econ.lots.duplicate(true)
		g.econ.offers_by_port[10]={"rows":[stale,live],"expires":g.econ.now+500}
		g.econ.make_board(10)
		check(g.econ.board==[live] and g.econ.lots==signed,"stale unsigned offer pruned, active contracts kept")
		var pref=g.preferences
		pref.show_section("Controls");pref.reset_keyboard()
		var ev:=InputEventKey.new();ev.pressed=true
		pref.bindings_target=KEY_M;pref.bindings_slot=1;ev.physical_keycode=KEY_W
		check(pref.capture_keyboard(ev) and pref.bindings_target==KEY_M,"binding conflict")
		ev.physical_keycode=KEY_N
		check(pref.capture_keyboard(ev) and pref.translated(ev).physical_keycode==KEY_M,"secondary")
		var saved=ConfigFile.new();saved.load(pref.PATH)
		check(saved.get_value("keyboard",str(KEY_M))[1]==KEY_N,"binding saved")
		pref.hide();g._input(ev);check(g.charts,"secondary dispatch")
		g._input(ev);check(not g.charts,"secondary closes")
		pref.reset_keyboard();check(pref.translated(ev).physical_keycode==KEY_N,"restore")
	print("AUGUSTINE ",not failed)
	g.free();await process_frame
	quit(int(failed))
