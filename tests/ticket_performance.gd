extends SceneTree

# Deterministic process times exercise drive aggregation. These are never
# device benchmarks and the test cannot write to the player's report.
const Report=preload("res://ticket_performance.gd")
var checks=0
var failures=0
var file_path="user://test-ticket-performance-%d.json"%OS.get_process_id()

class City extends Node:
	var mode=""
	var graphics=preload("res://graphics.gd").new()

class OverlayProbe:
	const bold=preload("res://fonts/barlow-Barlow-Bold.ttf")
	const pop=Color.ORANGE
	const paper=Color.WHITE
	const PLATE=Color.BLACK
	var box=Rect2()
	var lines=[]
	var fits=true
	func rect(x,y,w,h,_color):
		box=Rect2(x,y,w,h)
	func txt(line,x,y,size,_color,font,width=-1):
		var length=font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		lines.append(line)
		if width>0 and length>width: fits=false
		if not box.has_point(Vector2(x+length,y)) or not box.has_point(Vector2(x,y-size)): fits=false

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func run():
	var c=City.new()
	root.add_child(c)
	var perf=Report.new()
	perf.file_path=file_path
	var panel=OverlayProbe.new()
	perf.begin(c,Report.GROCERY)
	perf.draw(panel)
	check(panel.lines.is_empty(),"Overlay starts hidden")
	perf.toggle(c)
	perf.draw(panel)
	check("Measuring frames…" in panel.lines and perf.summary().is_empty(),"No invented result during startup")
	perf._advance(c,10000,1)
	perf.finish()
	check(not FileAccess.file_exists(file_path),"No report for an empty leg")
	perf.begin(c,Report.GROCERY)
	c.graphics.tier=0
	c.graphics.scale_3d=.32
	perf._advance(c,0,1)
	# Exactly 95% of intervals are at or below 20 ms. Include a large
	# render stall that the simulation would clamp away.
	for i in range(1,19):
		perf._advance(c,i*15000,i+1)
	c.graphics.scale_3d=.35
	perf._advance(c,290000,20)
	perf._advance(c,465800,21)
	perf._advance(c,600000,21)
	var result=perf.summary()
	check(result.frames==20 and is_equal_approx(result.fps,42.9),"Frame count and elapsed-time average")
	check(result.p95_ms==20. and is_equal_approx(result.worst_ms,175.8),"Nearest rank and worst frame")
	check(result.min_percent==32 and result.max_percent==35,"Dynamic 3D range")
	check(result.graphics=="Air" and not result.settings_changed,"Preset stays independent of scaling")
	var size=(root.get_visible_rect().size*root.get_stretch_transform().get_scale()).round()
	check(result.output_px==[int(size.x),int(size.y)],"Output excludes letterboxing")
	perf.draw(panel)
	check(panel.fits and panel.box.position.x>497 and panel.box.end.x<1220 and panel.box.end.y<=136,"Live overlay fits between HUD cards")
	check(not FileAccess.file_exists(file_path),"No disk writes during sampling")
	c.mode="map"
	perf._advance(c,10000000,22)
	c.mode=""
	perf._advance(c,20000000,23)
	perf._advance(c,30000000,96)
	check(perf.summary()==result,"Exclude menus and missing process frames")
	c.mode="note"
	c.graphics.tier=2
	perf._advance(c,30016000,97)
	panel=OverlayProbe.new()
	perf.toggle(c)
	perf.toggle(c)
	perf.draw(panel)
	check(panel.fits and panel.box.position.y>60,"Door view clears the title banner")
	check(perf.frames==21 and perf.summary().settings_changed and perf.summary().graphics=="Cinematic","Shot and preset change are represented")
	check(not c.graphics.stats and not root.disable_3d,"No changes to renderer or existing HUD switches")
	perf.finish()
	check(perf.saved and perf._history().size()==1,"A completed leg is saved once")
	perf.finish()
	check(perf._history().size()==1,"Repeated finish is harmless")
	perf=Report.new()
	perf.file_path=file_path
	check(perf._history()[0].route==Report.GROCERY,"Report survives a new play session")
	c.mode=""
	for i in Report.KEEP+3:
		perf.begin(c,Report.ROUTES[i%Report.ROUTES.size()])
		perf._advance(c,10000,0)
		perf._advance(c,20000+i*1000,1)
	perf.finish()
	var rows=perf._history()
	check(rows.size()==Report.KEEP and rows[0].worst_ms==13. and rows[-1].worst_ms==12.+Report.KEEP,"Only the newest legs survive")
	for label in Report.ROUTES:
		check(rows.any(func(row): return row.route==label),"Saved leg "+label)
	var bad=rows[0].duplicate(true)
	bad.route="user://save/private-id"
	check(not perf._valid(bad),"Reject arbitrary route text")
	bad=rows[0].duplicate(true)
	bad["position"]=[1,2]
	check(not perf._valid(bad),"Reject extra report fields")
	perf.begin(c,"user://save/private-id")
	check(not perf.active,"Unknown route labels cannot be persisted")
	var broken=FileAccess.open(file_path,FileAccess.WRITE)
	broken.store_string("{")
	broken.close()
	perf.begin(c,Report.RED_FOLLOW)
	perf._advance(c,0,1)
	perf._advance(c,3300000,2)
	perf.finish()
	rows=perf._history()
	check(rows.size()==1 and rows[0].p95_ms==3300.,"Recover a damaged report and keep multi-second stalls")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file_path))
	c.free()
	print("Ticket performance checks ",checks," failures ",failures)
	quit(1 if failures else 0)
