extends Node
# Optional diagnostics for the player's normal voyage. No save operations.
var file:FileAccess
var since:=0
var ignore_until:=0
var ms:Array[float]=[]
var cpu:Array[float]=[]
var gpu:Array[float]=[]
var whales:=0
var over:=0
var epoch:=0
func _ready():
	var path:=OS.get_environment("PRA_PROFILE_OUTPUT")
	if path=="":path="user://voyage-frames.csv"
	file=FileAccess.open(path,FileAccess.WRITE)
	if not file:
		push_error("Cannot write frame log "+path);set_process(false);return
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)
	file.store_csv_line(PackedStringArray(["adapter","renderer","elapsed_s","samples","whale_frames","above_20ms","wall_median_ms","wall_p95_ms","wall_p99_ms","wall_max_ms","render_cpu_p95_ms","render_gpu_p95_ms","weather","viewport","render_scale"]))
	epoch=Time.get_ticks_usec()
func _input(e):
	if e is InputEventKey and e.keycode==KEY_F12:ignore_until=Time.get_ticks_usec()+2000000
func _process(_dt):
	var now:=Time.get_ticks_usec()
	var g=get_parent()
	if not g.active or g.page!="" or not get_window().has_focus() or now<ignore_until:
		since=0;return
	if since!=0:
		var wall:float=(now-since)*.001
		ms.append(wall)
		var rid=get_viewport().get_viewport_rid()
		cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		over+=int(wall>20.)
		whales+=int(g.ocean.life.sea_kind=="whale")
		if ms.size()>=600:flush()
	since=now
func q(a:Array,v:float)->String:return "%.3f"%a[ceili(a.size()*v)-1]
func flush():
	if ms.is_empty():return
	var g=get_parent()
	ms.sort();cpu.sort();gpu.sort()
	file.store_csv_line(PackedStringArray([RenderingServer.get_video_adapter_name(),RenderingServer.get_current_rendering_method(),str((Time.get_ticks_usec()-epoch)*.000001),str(ms.size()),str(whales),str(over),q(ms,.5),q(ms,.95),q(ms,.99),q(ms,1.),q(cpu,.95),q(gpu,.95),str(g.storm),str(get_viewport().get_visible_rect().size),str(get_viewport().scaling_3d_scale)]))
	file.flush()
	ms.clear();cpu.clear();gpu.clear();whales=0;over=0
func _exit_tree():flush()
