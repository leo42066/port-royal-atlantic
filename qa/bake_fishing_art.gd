extends SceneTree
const Plates=preload("res://fishing/plates.gd")
func _initialize():
	var output:=OS.get_environment("PRA_ICON_OUTPUT")
	if output.is_empty():quit(2);return
	for species in Plates.Species.data.species:
		for cooked in [false,true]:
			var stem:String=species.to_snake_case().replace("-","_").replace(" ","_")
			var file:=stem+("_cooked" if cooked else "")+".webp"
			var img:=Plates.artwork(species,cooked)
			if img==null or img.save_webp(output.path_join(file),true,.94)!=OK:quit(1);return
	print("Baked 44 species plates");quit()
