extends SceneTree

var failures := 0
func _initialize():
	call_deferred("run")

func check(ok: bool, detail: String):
	print("GEAR ", "PASS " if ok else "FAIL ", detail)
	failures += int(not ok)

func run():
	var game = load("res://voyage.tscn").instantiate()
	root.add_child(game)
	game.new_game(0,0,0)
	game.set_process(false)
	game.set_physics_process(false)
	game.helm=false
	game.ashore=false
	game.station=""
	var book=game.econ
	var lamp:Dictionary=book.new_lantern()
	lamp.wax=47.0
	var index:int=book.gear.lamps.size()
	book.gear.lamps.append(lamp)
	check(game.stow.unpack_supply("lantern/%d" % index), "took lantern out of the bag")
	var parcel:Dictionary=book.packages[book.carry_id]
	var lamp_uid:String=parcel.uid
	var expected:float=game.Stores.grams("lantern")
	check(absf(parcel.lb*453.59237-expected)<0.01, "lantern retains carried mass as physical freight")
	book.move_piece(parcel,"shore")
	parcel.at=Vector3.ZERO
	parcel.port=0
	game.stow.sync()
	book.pack_lanterns()
	check(lamp.hull == -3 and parcel.where == "shore", "ship exchange leaves loose lantern ashore")
	# Simulate an older save with the duplicated bag flag and old hard-coded weight.
	var old:Dictionary=book.state().duplicate(true)
	old.seafaring.gear.lamps[index].hull=-1
	old.seafaring.packages[lamp_uid].lb=2.0
	book.restore(old)
	check(book.gear.lamps[index].hull == -3 and book.gear.lamps[index].wax == 47.0 and book.packages.has(lamp_uid), "older save preserves the loose lantern and wick")
	check(absf(book.packages[lamp_uid].lb*453.59237-expected)<0.01, "old placement uses the same lantern mass")
	book.gear.candles=1
	check(game.stow.unpack_supply("candle"), "took candle out of the bag")
	var candle:Dictionary=book.packages[book.carry_id]
	check(absf(candle.lb*453.59237-game.Stores.grams("candles"))<0.01, "loose candle retains its carried mass")
	print("GEAR failures=",failures)
	game.free()
	await process_frame
	quit(int(failures>0))
