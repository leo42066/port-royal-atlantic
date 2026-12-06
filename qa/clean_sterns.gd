extends SceneTree
const Yard=preload("res://world/yards.gd")
const Fleet=preload("res://fleet.gd")
const Pennant=preload("res://art/atlantic_fleet/ensign.gd")
var failed:=0
func _initialize():call_deferred("run")
func check(ok:bool,description:String):
	if not ok:
		failed+=1
		if failed<12:print("FAIL ",description)
# Compare actual mesh and material resources from the original hull assembly.
# A single regional flag supersedes the original pennant. Verify every other component.
func snapshot(model:Node)->Dictionary:
	var result:={}
	for part in model.find_children("*","",true,false):
		var record:Array=[part.get_parent(),part.name]
		if part is Node3D and part.get_script()!=Pennant:record.append_array([part.transform,part.visible])
		if part is MeshInstance3D and part.get_script()!=Pennant:
			record.append_array([part.mesh,part.material_override,part.material_overlay])
			if part.mesh:
				for j in part.mesh.get_surface_count():
					record.append(part.get_active_material(j))
		if part is Label3D:
			record.append(part.text)
			check(not part.text.strip_edges().capitalize() in Yard.HOME,"city label "+part.text)
		result[part]=record
	return result
func run():
	for path in ["res://world/letters.json","res://world/stern_paint.gdshader"]:
		check(not FileAccess.file_exists(path),"unexpected lettering resource "+path)
	var variants:=0
	for i in 14:
		var v=Fleet.new();root.add_child(v);v.build(i%7,i<7)
		var before:=snapshot(v)
		for home in Yard.HOME:
			Yard.fit_ensign(v,home)
			var flag=v.get_node_or_null("YardEnsign")
			var staff=v.get_node_or_null("EnsignStaff")
			check(flag!=null and staff==null and flag.position.y>5.,"masthead ensign for "+home)
			var after:=snapshot(v)
			after.erase(flag);after.erase(staff)
			check(before==after,"altered hull or added scenery, %d %s"%[i,home])
			if flag:flag.free()
			if staff:staff.free()
			variants+=1
		v.free()
	print("STERNS 14 hull variants, ",Yard.HOME.size()," yards, ",variants," combinations, failed ",failed)
	quit(int(failed>0))
