extends AudioStreamPlayer3D
const RIDGE:=Vector2(-11400.,27000.)
var eligible:=0.
var waiting:=-1.
var dice:=RandomNumberGenerator.new()
var calls:=0
func _ready():
	position=Vector3(RIDGE.x,64.,RIDGE.y)
	max_distance=970.
	unit_size=310.
	attenuation_filter_cutoff_hz=1380.
	max_db=-3.
	volume_db=-1.
func reset():
	stop();eligible=0.;waiting=-1.;calls=0;dice.randomize()
func restore(state:Dictionary):
	reset()
	eligible=state.get("eligible",0.);waiting=state.get("waiting",-1.)
func snapshot()->Dictionary:return {"eligible":eligible,"waiting":waiting}
func step(pos:Vector2,clock:float,muted:bool):
	if pos.distance_squared_to(RIDGE)>920.*920. or muted:
		if playing:stop()
		waiting=-1.;return
	if clock<eligible:return
	if waiting<0.:waiting=clock+dice.randf_range(25.,86.)
	if clock<waiting:return
	if not stream:stream=AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes("res://americas/call.dat"))
	pitch_scale=dice.randf_range(.90,1.03)
	play();calls+=1;waiting=-1.;eligible=clock+dice.randf_range(690.,1450.)
