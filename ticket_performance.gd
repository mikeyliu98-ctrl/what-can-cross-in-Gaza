extends RefCounted

# Day two, one summary per leg. No replay data, coordinates, hardware IDs
# or save identifiers. The overlay and the city's stats switch are independent.
const Graphics=preload("res://graphics.gd")
const FILE="user://ticket-performance.json"
const GROCERY="Grocery"
const RED="Red gate"
const GREEN="Green gate"
const RED_FOLLOW="Red follow-up"
const GREEN_FOLLOW="Green follow-up"
const KITCHEN_RED="From red gate"
const KITCHEN_GREEN="From green gate"
const COOKING="Kitchen"
const YARD="Courtyard"
const PICKUP="Cook pickup"
const BATCH="First batch"
const RETURN="Cook return"
const BREAD_BUS="Shelter bread"
const BREAD_KITCHEN="Kitchen bread"
const ROUTES=[GROCERY,RED,GREEN,RED_FOLLOW,GREEN_FOLLOW,KITCHEN_RED,KITCHEN_GREEN,COOKING,YARD,PICKUP,BATCH,RETURN,BREAD_BUS,BREAD_KITCHEN]
const KEEP=14

var visible=false
var active=false
var route=""
var frames=0
var elapsed_us=0
var longest_us=0
var min_scale=INF
var max_scale=0.
var histogram={}
var last_frame=-1
var last_us=0
var output=Vector2i.ZERO
var tier=0
var changed=false
var door=false
var refresh_us=0
var metrics=""
var setup_line=""
var file_path=FILE
var saved=false

func begin(c,label:String):
	if active: finish()
	if label not in ROUTES: return
	route=label
	frames=0
	elapsed_us=0
	longest_us=0
	min_scale=INF
	max_scale=0.
	histogram.clear()
	last_frame=-1
	changed=false
	door=false
	tier=c.graphics.tier
	output=_size(c.get_viewport())
	refresh_us=0
	metrics="Measuring frames…"
	setup_line=""
	active=true

func _size(viewport):
	# Active output pixels after canvas stretch, excluding letterboxing.
	return Vector2i((viewport.get_visible_rect().size*viewport.get_stretch_transform().get_scale()).round())

func sample(c,_dt:float):
	if not active: return
	# A simulation delta can hide a slow render. Measure adjacent process
	# frames with the monotonic clock, dropping any interval across a menu.
	if not c.get_window().has_focus() or c.get_tree().paused:
		last_frame=-1
		return
	_advance(c,Time.get_ticks_usec(),Engine.get_process_frames())

func _advance(c,now:int,frame:int):
	if not active or frame==last_frame: return
	var viewport=c.get_viewport()
	if c.mode not in ["","note"] or viewport.disable_3d:
		last_frame=-1
		return
	door=c.mode=="note"
	var usec=now-last_us
	var adjacent=last_frame>=0 and frame==last_frame+1
	last_frame=frame
	last_us=now
	if not adjacent or usec<=0: return
	var size=_size(viewport)
	if frames and (tier!=c.graphics.tier or size!=output): changed=true
	tier=c.graphics.tier
	output=size
	min_scale=minf(min_scale,c.graphics.scale_3d)
	max_scale=maxf(max_scale,c.graphics.scale_3d)
	frames+=1
	elapsed_us+=usec
	longest_us=maxi(longest_us,usec)
	# Sparse bins at display precision (0.1 ms) keep long stalls intact.
	# No sorting, per-frame history or file operations in the sampling path.
	var bin=roundi(usec*.01)
	histogram[bin]=histogram.get(bin,0)+1

func _p95():
	var rank=ceili(frames*.95)
	var bins=histogram.keys()
	bins.sort()
	for bin in bins:
		rank-=histogram[bin]
		if rank<=0: return bin*.1
	return 0.

func summary():
	if frames==0: return {}
	return {"route":route,"frames":frames,"fps":snappedf(frames*1000000./elapsed_us,.1),
		"p95_ms":_p95(),"worst_ms":snappedf(longest_us*.001,.1),
		"graphics":Graphics.NAMES[tier],"output_px":[output.x,output.y],"settings_changed":changed,
		"min_percent":roundi(min_scale*100.),"max_percent":roundi(max_scale*100.)}

func toggle(_c):
	visible=not visible
	refresh_us=0

func draw(ui):
	if not active or not visible: return
	if frames and elapsed_us>=refresh_us:
		refresh_us=elapsed_us+500000
		var row=summary()
		metrics="%.1f FPS    ·    p95 %.1f ms    ·    worst %.1f ms    ·    "%[row.fps,row.p95_ms,row.worst_ms]
		metrics+="1 frame" if frames==1 else "%d frames"%frames
		var scale=str(row.min_percent) if row.min_percent==row.max_percent else "%d–%d"%[row.min_percent,row.max_percent]
		setup_line="%s    /    %d × %d    /    3D %s%%"%[row.graphics,output.x,output.y,scale]
		if changed: setup_line+="    /    varied"
	# Move below the dialogue banner for the door close-up.
	var y=76 if door else 32
	ui.rect(518,y,680,104,ui.PLATE)
	ui.txt(route.to_upper(),537,y+28,18,ui.pop,ui.bold)
	ui.txt(setup_line,737,y+28,18,ui.paper,ui.bold,447)
	ui.txt(metrics,537,y+61,22,ui.paper,ui.bold,645)
	ui.txt("I    Hide     ·     Local report    /    ticket-performance.json",537,y+89,17,ui.pop,ui.bold)

func _valid(row):
	# Never copy unknown keys or free-form strings out of an old report.
	if not row is Dictionary or row.size()!=10: return false
	if row.get("route") not in ROUTES or row.get("graphics") not in Graphics.NAMES: return false
	if not row.get("settings_changed") is bool: return false
	if not row.get("output_px") is Array or row.output_px.size()!=2: return false
	for value in [row.output_px[0],row.output_px[1],row.get("frames"),row.get("fps"),row.get("p95_ms"),
			row.get("worst_ms"),row.get("min_percent"),row.get("max_percent")]:
		if not (value is float or value is int) or not is_finite(value) or value<0: return false
	return row.frames>0

func _history():
	var rows=[]
	var file=FileAccess.open(file_path,FileAccess.READ)
	if not file or file.get_length()>32768: return rows
	var json=JSON.new()
	if json.parse(file.get_as_text())!=OK: return rows
	if not json.data is Dictionary or not json.data.get("legs") is Array: return rows
	for row in json.data.legs:
		if _valid(row): rows.append(row)
	return rows

func finish():
	if not active: return
	active=false
	saved=false
	# Headless automation must never replace a player's real measurements.
	if not frames or (file_path==FILE and DisplayServer.get_name()=="headless"): return
	var rows=_history()
	rows.append(summary())
	var report={"legs":rows.slice(-KEEP),
		"timing":"Active frame intervals. Nearest-rank p95, in milliseconds. Graphics and output show final settings."}
	var temp=file_path+".tmp"
	var file=FileAccess.open(temp,FileAccess.WRITE)
	if not file: return
	file.store_string(JSON.stringify(report,"  ")+"\n")
	file.flush()
	var ok=file.get_error()==OK
	file.close()
	if ok:
		saved=DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(file_path))==OK
