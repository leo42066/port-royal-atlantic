extends RefCounted

const DECK = preload("res://shaders/weather_deck.gdshader")
const LANTERNS = preload("res://weather/lanterns.gd")
const DECKS = ["laid deck and treenails", "removablesoleboards", "thwartskneesandtholepins", "breasthooksandsternsheets", "caulkeddeck", "weather_decks", "porthatchleaf", "starboardhatchleaf", "portcover", "starboardcover"]
const FITTINGS = ["counter carving and stern lantern", "spanish_stern_gallery", "captains_signal_lockers"]

static func rig(vessel) -> Node3D:
	var lamps:= LANTERNS.new()
	vessel.add_child(lamps)
	for part: MeshInstance3D in vessel.find_children("*", "MeshInstance3D", true, false):
		var label:= str(part.name).to_lower()
		if label not in DECKS and label not in FITTINGS: continue
		for i in part.mesh.get_surface_count():
			var source:= part.get_active_material(i) as StandardMaterial3D
			if not source: continue
			if label in FITTINGS:
				if source.resource_name.to_lower().ends_with("lamp horn"):
					existing_lenses(lamps, part, i)
				continue
			var material:= ShaderMaterial.new()
			material.shader = DECK
			material.set_shader_parameter("grain", source.albedo_texture)
			material.set_shader_parameter("timber", source.albedo_color)
			material.set_shader_parameter("rough", source.roughness)
			material.set_shader_parameter("metal", source.metallic)
			material.set_shader_parameter("pores", source.normal_texture)
			material.set_shader_parameter("normal_strength", source.normal_scale if source.normal_enabled else 0.0)
			material.set_shader_parameter("after_cabin", label == "weather_decks")
			part.set_surface_override_material(i, material)
	if lamps.lights.is_empty() and not vessel.ketch:
		var at:= Vector3(0.13, 0.825, 3.31)
		if vessel.merchant or vessel.ocean_rig:
			at = Vector3(-1.0, 0.0, 10.56)
			if vessel.ocean_rig: at = vessel.ocean_rig.fitting(at) * vessel.ocean_rig.scale
			at.y = vessel.cargo_rig.deck_y(at.z, at.x)
		lamps.candle_fixture(at + Vector3.UP * 0.218)
	lamps.use_working_light()
	lamps.steady=true
	for lamp in lamps.lights:lamp.omni_range=8.
	return lamps

static func existing_lenses(lamps, part: MeshInstance3D, surface: int):
	var vertices: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	var sums:= [Vector3.ZERO, Vector3.ZERO]; var counts:= [0, 0]
	for v in vertices:
		var index:= int(v.x > 0.0)
		sums[index] += v; counts[index] += 1
	for i in 2:
		if counts[i] > 0:
			var mid: Vector3 = sums[i] / float(counts[i])
			lamps.wick(lamps.to_local(part.to_global(mid)), 6.0)
	part.set_surface_override_material(surface, lamps.panes)
