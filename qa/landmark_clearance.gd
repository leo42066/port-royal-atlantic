extends SceneTree

const Landmarks=preload("res://world/landmarks.gd")
var failures:=0
var transits:=0

func check(ok:bool,message:String):
	if not ok:
		print("LANDMARK FAIL ",message)
		failures+=1

func _initialize():
	run.call_deferred()

# This fixture models the underside and a pier. No final Blender mesh is required
# to test streaming, floating origin, ship clearance or collision filtering.
func bridge_fixture()->String:
	var body:=StaticBody3D.new()
	for part in [[Vector3(5,2,140),Vector3(0,1,0)],[Vector3(8,100,8),Vector3(0,-50,52)]]:
		var collider:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=part[0]
		collider.shape=box
		collider.position=part[1]
		body.add_child(collider)
		collider.owner=body
	var scene:=PackedScene.new()
	check(scene.pack(body)==OK,"fixture packing")
	var path:="user://landmark-clearance-fixture.tscn"
	check(ResourceSaver.save(scene,path)==OK,"fixture saving")
	body.free()
	return path

func run():
	var game=load("res://voyage.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.new_game(0,0,5)
	game.tied=false
	game.ashore=false
	game.helm=true
	var fixture:=bridge_fixture()
	var manager=game.landmarks
	var deepest_shoal:float=-INF
	for row in Landmarks.Registry.data:
		var point:=Landmarks.chart_point(row)
		var height:float=game.atlas.height_at(point)
		print("LANDMARK ",row.id," bed_m=",snappedf(height,.1))
		if row.kind=="land":
			check(height>=0.,row.name+" bearing is underwater")
			continue
		check(height<-.8,row.name+" is aground")
		if row.kind!="bridge":continue
		var site:Dictionary=row.duplicate()
		site.point=point
		site.path=fixture
		manager.available=[site]
		manager.last_scan=Vector2.INF
		game.shift_frame(point)
		manager.stream(point)
		await physics_frame
		await physics_frame
		check(manager.loaded.has(site.id),site.name+" failed local streaming")
		if not manager.loaded.has(site.id):continue
		var basis:Basis=manager.loaded[site.id].transform.basis
		var across:=Vector2(basis.x.x,basis.x.z)
		for hull in 7:
			game.econ.hull=hull
			for direction:float in [-1.,1.]:
				game.p=point-across*direction*24.
				game.heading=atan2(across.x*direction,-across.y*direction)
				var passed:=true
				for step in range(-22,25,2):
					var to:=point+across*direction*float(step)
					deepest_shoal=maxf(deepest_shoal,game.atlas.height_at(to))
					game.advance_boat(to)
					if game.p.distance_to(to)>.1:passed=false;break
				check(passed,site.name+" hull %d direction %d"%[hull,int(direction)])
				transits+=int(passed)
		var pier:=Vector3(point.x,0,point.y)+basis*Vector3(0,0,52)
		check(manager.contact(Vector2(pier.x,pier.z),game.heading),site.name+" pier failed to stop the hull")
		# A deliberately lowered deck must obstruct the tall galleon rig.
		manager.loaded[site.id].position.y=18.
		game.econ.hull=5
		await physics_frame
		await physics_frame
		check(manager.contact(point,game.heading),site.name+" low deck failed to stop the mast")
		manager.stream(point+Vector2(3200.,0.))
		await physics_frame
		check(not manager.loaded.has(site.id),site.name+" failed to unload")
	print("LANDMARKS transits=%d highest_bed_m=%.2f failures=%d"%[transits,deepest_shoal,failures])
	game.free()
	await process_frame
	quit(int(failures>0))
