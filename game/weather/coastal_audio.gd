extends RefCounted

const TRACKS = [preload("res://assets/sea.wav"), preload("res://assets/wind.wav"), preload("res://assets/rain.wav"), preload("res://assets/bow_wash.wav"), preload("res://assets/roof_rain.wav"), preload("res://assets/quay_lap.wav")]
const SEA_AT_HELM_DB := -10.0
const SEA_AT_SHORE_DB := -18.0
const QUAY_LAP_DB := -9.5
const BOW_WASH_DB := -12.0
const INDOOR_SEA_GAIN := 0.10

var surf_gain:=0.
var voices: Array[AudioStreamPlayer] = []
var weather_bus: StringName
var filter:= AudioEffectLowPassFilter.new()

func attach(host: Node):
	weather_bus = StringName("Outside " + str(host.get_instance_id()))
	AudioServer.add_bus()
	var slot:= AudioServer.bus_count - 1
	AudioServer.set_bus_name(slot, weather_bus)
	filter.cutoff_hz = 16000.0
	AudioServer.add_bus_effect(slot, filter)
	for i in TRACKS.size():
		var stream: AudioStreamWAV = TRACKS[i]
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
		var voice:= AudioStreamPlayer.new()
		voice.stream = stream
		voice.bus = weather_bus if i != 4 else &"Master"
		voice.volume_db = -80.0
		host.add_child(voice)
		if DisplayServer.get_name() != "headless": voice.play()
		voices.append(voice)

func mix_audio(delta: float, sailing: bool, inland: float, sheltered: bool, way: float, wind: float, rain: float, mute: bool):
	var shore_fade:= smoothstep(0.0, 135.0, inland)
	var sea_db:= (SEA_AT_HELM_DB + 2.0 * rain if sailing else SEA_AT_SHORE_DB - 22.0 * shore_fade)
	var wind_db:= clampf(-42.0 + wind * 1.2, -39.0, -19.0) - (0.0 if sailing else 4.0)
	var levels:= PackedFloat32Array([db_to_linear(sea_db), db_to_linear(wind_db),
		db_to_linear(-18.0) * rain, db_to_linear(BOW_WASH_DB) * smoothstep(0.24, 3.6, way) if sailing else 0.0, 0.0, db_to_linear(-17.)*surf_gain if sailing else db_to_linear(QUAY_LAP_DB - 31.0 * shore_fade)*(1.+.32*surf_gain)])
	if sheltered:
		levels[0] *= INDOOR_SEA_GAIN
		levels[1] *= 0.16
		levels[2] *= 0.18
		levels[3] *= 0.26
		levels[4] = db_to_linear(-14.5) * rain
		levels[5] *= 0.15
	var blend:= 1.0 - exp(- maxf(0.0, delta) * 2.7)
	filter.cutoff_hz = exp(lerpf(log(filter.cutoff_hz), log(760.0 if sheltered else 16000.0), blend))
	for i in voices.size():
		var gain:= lerpf(voices[i].volume_linear, levels[i], blend)
		voices[i].volume_linear = 0.0 if mute else gain

func close():
	for player in voices:
		player.stop()
		player.stream = null
	var bus:= AudioServer.get_bus_index(weather_bus)
	if bus > 0: AudioServer.remove_bus(bus)
