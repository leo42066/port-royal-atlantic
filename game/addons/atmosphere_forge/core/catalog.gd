class_name ForgePresetCatalog
extends RefCounted
static func load_all() -> Array[ForgeClimateProfile]:
	var rows: Array=JSON.parse_string(FileAccess.get_file_as_string("res://addons/atmosphere_forge/data/presets.json"))
	var result: Array[ForgeClimateProfile]=[]
	for r: Array in rows:
		var p := ForgeClimateProfile.new()
		p.label=r[0]; p.temperature_c=r[1]; p.humidity=r[2]; p.instability=r[3]; p.cloud_cover=r[4]
		p.rain=r[5]; p.fog=r[6]; p.maritime=r[7]; p.front=r[8]; p.wind_ms=Vector2(r[9],r[10])
		p.genus=int(r[11]); p.solar_hour=r[12]; p.month=int(r[13]); p.day=int(r[14]); p.storm_offset_km=Vector2(r[15],r[16])
		p.isolated_thunderhead = p.label=="Offshore thunderhead"
		if p.label=="Winter snowfall": p.latitude=52.
		result.append(p)
	return result
