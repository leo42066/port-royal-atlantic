extends "res://weather/coastal_audio.gd"

const WATER_RAIN = preload("res://weather/rain_on_water.res")
const TIMBER_RAIN = preload("res://weather/rain_on_boards.res")
var exterior_level:=0.0
var deck_patter := AudioStreamPlayer.new()

func attach(host:Node):
	super.attach(host)
	voices[2].stream=WATER_RAIN
	if DisplayServer.get_name()!="headless":voices[2].play()
	deck_patter.stream=TIMBER_RAIN
	deck_patter.volume_linear=0.
	host.add_child(deck_patter)

func mix_audio(delta:float,sailing:bool,inland:float,sheltered:bool,way:float,wind:float,rain:float,mute:bool):
	super.mix_audio(delta,sailing,inland,sheltered,way,wind,rain,mute)
	var intensity:=smoothstep(.012,.80,rain) if sailing and not sheltered and not mute else 0.
	var target:=db_to_linear(-17.5)*intensity
	var blend:=1.-exp(-maxf(0.,delta)*2.7)
	# The deck recording contains its own outdoor ambience. Back the wash down
	# aboard, and retain the original muffled rain and dedicated roof layer indoors.
	var outside:=db_to_linear(-18.)*rain*(.18 if sheltered else .17 if sailing else 1.)
	exterior_level=lerpf(exterior_level,outside,blend) if not mute else 0.
	voices[2].volume_linear=exterior_level
	var level:=lerpf(deck_patter.volume_linear,target,blend) if not mute else 0.
	deck_patter.volume_linear=level
	if target>0. and not deck_patter.playing and DisplayServer.get_name()!="headless":
		deck_patter.play()
	elif target==0. and level<.0001 and deck_patter.playing:
		deck_patter.stop()

func close():
	deck_patter.stop()
	super.close()
