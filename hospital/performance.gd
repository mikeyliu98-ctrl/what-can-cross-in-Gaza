extends RefCounted

# A camera pass over exactly the same paths on each machine. The live
# renderer, NPCs and adaptive quality all keep running. Never move the
# player's capsule, travel the atlas or update postcard progress.
const SHOTS=[
	["Entrance",Vector3(-3.2,1.64,16.9),Vector3(-.72,1.58,5.8),Vector3(0,2.95,0),58.],
	["Main hall",Vector3(0,1.61,-2.8),Vector3(1.38,1.61,-13.),Vector3(-1,1.52,-21),67.],
	["Reception",Vector3(-3.84,1.58,-6.76),Vector3(-5.76,1.58,-7.12),Vector3(-5,1.49,-9.25),30.],
	["Garden",Vector3(-4.3,1.48,-30.8),Vector3(.34,1.62,-31.58),Vector3(0,1.04,-35),63.]
]
const SECONDS=5.
const WARMUP=.8
var shot=0
var cursor=0.
var previous=0
var times=[]
var results=[]
var scale_min=1.
var scale_max=0.
var calls=0
var triangles=0
var visible_before=true
var report_saved=false
var initial_camera
var initial_fov
var initial_size
var interrupted=false

func start(v):
	shot=0
	cursor=0.
	results.clear()
	reset()
	visible_before=v.player.visible
	v.player.visible=false
	initial_camera=v.camera.transform
	initial_fov=v.camera.fov
	initial_size=v.get_viewport().size
	interrupted=false
	report_saved=false
	v.set_mode("measure")
	frame(v)
	previous=Time.get_ticks_usec()

func reset():
	times.clear()
	scale_min=1.
	scale_max=0.
	calls=0
	triangles=0

func frame(v):
	var view=SHOTS[shot]
	v.camera.position=view[1].lerp(view[2],minf(1.,cursor/SECONDS))
	v.camera.look_at(view[3])
	v.camera.fov=view[4]
	v.ui.queue_redraw()

func advance(v,now):
	var seconds=(now-previous)/1000000.
	previous=now
	if seconds<=0: return
	if v.get_viewport().size!=initial_size:
		interrupted=true
		finish(v,false)
		return
	if cursor>=WARMUP:
		times.append(seconds*1000.)
		scale_min=minf(scale_min,v.graphics.scale_3d)
		scale_max=maxf(scale_max,v.graphics.scale_3d)
		calls+=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		triangles+=int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	cursor+=seconds
	if cursor>=SECONDS and not times.is_empty():
		times.sort()
		var count=times.size()
		results.append({
			"scene":SHOTS[shot][0], "frames":count, "fps":snappedf(1000.*count/times.reduce(func(a,b):return a+b),.1),
			"p95_ms":snappedf(times[ceili(.95*count)-1],.1),
			"worst_ms":snappedf(times.back(),.1),
			"min_percent":roundi(scale_min*100.), "max_percent":roundi(scale_max*100.),
			"mean_draws":roundi(float(calls)/count),"mean_primitives":roundi(float(triangles)/count)})
		shot+=1
		cursor=0.
		reset()
		if shot>=SHOTS.size():
			finish(v,true)
			return
	frame(v)

func finish(v,complete):
	v.player.visible=visible_before
	v.camera.transform=initial_camera
	v.camera.fov=initial_fov
	v.set_mode("results" if complete else "walk")
	if interrupted: v.caution("Window changed size. Pause and run the test again.")
	if not complete: return
	var report={"version":ProjectSettings.get_setting("application/config/version","dev"),
		"gpu":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),
		"viewport":[initial_size.x,initial_size.y],"graphics":v.graphics.NAMES[v.graphics.tier],
		"scaler":v.graphics.scaler,"light":v.LIGHTS[v.daylight],"views":results}
	print("Hospital performance ",JSON.stringify(report))
	if DisplayServer.get_name()=="headless": return
	var log_file=FileAccess.open("user://hospital-performance.json",FileAccess.WRITE)
	if log_file:
		log_file.store_string(JSON.stringify(report,"  ")+"\n")
		log_file.close()
		report_saved=true
