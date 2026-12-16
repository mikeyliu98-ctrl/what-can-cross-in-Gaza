extends Control
# Scaled by the project's canvas transform independently of the 3D render scale.
const body=preload("res://fonts/barlow-Barlow-Medium.ttf")
const strong=preload("res://fonts/barlow-Barlow-Bold.ttf")
const display=preload("res://fonts/barlowcondensed-BarlowCondensed-Bold.ttf")
const ar=preload("res://fonts/NotoSansArabic-Regular.ttf")
const INK=Color("102a29")
const PALE=Color("fff7e6")
const GOLD=Color("ffcf87")
const SOFT=Color("c4d2c9")
const PLATE=Color(.036,.104,.101,.89)
var visit
var buttons=[]

func _ready():
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE

func text(s,x,y,sz=22,col=PALE,font=body,w=-1,align=HORIZONTAL_ALIGNMENT_LEFT):
	draw_string(font,Vector2(x,y),s,align,w,sz,col)

func centred(s,y,sz=22,col=PALE,font=body):
	text(s,0,y,sz,col,font,1440,HORIZONTAL_ALIGNMENT_CENTER)

func photo_card(texture,centre,width):
	if not texture: return
	var h=width*texture.get_height()/texture.get_width()
	var area=Rect2(centre-Vector2(width,h)*.5,Vector2(width,h))
	draw_rect(area.grow(12),PALE)
	draw_texture_rect(texture,area,false)

func label(s,y):
	var w=strong.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+58
	draw_rect(Rect2((1440-w)*.5,y-31,w,48),PLATE)
	centred(s,y,22,PALE,strong)

func _draw():
	if not visit: return
	var v=visit
	match v.mode:
		"loading":
			draw_rect(Rect2(0,0,1440,900),INK)
			text("OLD CITY    /    JANUARY 2023",108,516,21,GOLD,strong)
			text("Al-Ahli Arab Hospital",105,602,68,PALE,display)
			text("المستشفى الأهلي العربي",640,599,33,SOFT,ar)
			draw_rect(Rect2(108,650,1224,4),Color("405555"))
			draw_rect(Rect2(108,650,1224*(.2+.8*v.load_step/(v.COMPONENTS.size()+2.)),4),GOLD)
			text("An imagined visit. The buildings, people and conversations are fictional.",108,707,24)
			return
		"measure":
			var test=v.performance
			var fraction=(test.shot+test.cursor/test.SECONDS)/test.SHOTS.size()
			draw_rect(Rect2(90,773,1260,74),PLATE)
			draw_rect(Rect2(90,844,1260*clampf(fraction,0.,1.),3),GOLD)
			text("PERFORMANCE WALK     /     "+test.SHOTS[test.shot][0],124,819,21,PALE,strong)
			text("%d FPS      ·      Esc   Cancel"%Engine.get_frames_per_second(),1050,819,21,GOLD,strong)
			return
		"results":
			report()
			return
		"pause": pause_panel()
		"talk": speech_panel()
		"review": review()
		"photo": viewfinder()
		"walk":
			if v.show_hud: walk_hud()
	if v.mode=="pause": return
	if v.duration>0. and (v.mode!="walk" or v.show_hud): label(v.notice,147)
	if v.graphics.stats:
		var info="%d FPS     /     %s    %d%%    ·    %d draws"%[Engine.get_frames_per_second(),v.graphics.NAMES[v.graphics.tier],roundi(v.graphics.scale_3d*100),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
		draw_rect(Rect2(1000,40,400,44),PLATE)
		text(info,1010,69,20,GOLD,strong,380,HORIZONTAL_ALIGNMENT_CENTER)

func walk_hud():
	var v=visit
	var s=v.story
	if v.elapsed<6. or v.location_time>0.:
		var place="Al-Ahli Arab Hospital" if v.elapsed<6. else v.last_location
		var title="OLD CITY    /    JANUARY 2023" if v.elapsed<6. else "AL-AHLI    /    "+v.LIGHTS[v.daylight].to_upper()
		draw_rect(Rect2(43,42,368,98),PLATE)
		draw_rect(Rect2(43,42,4,98),GOLD)
		text(title,64,76,17,GOLD,strong)
		text(place,63,118,36,PALE,display)
	if v.near_actor!="":
		var who=s.PEOPLE[v.near_actor]
		label("E     Talk to "+who[0]+"     /     "+who[2],706)
	elif v.player.position.z< -24. and not s.delivered:
		label("C     Frame a picture of the garden",706)
	if v.elapsed<10. or not s.delivered:
		var line=s.objective()
		var w=maxf(450.,body.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+48)
		draw_rect(Rect2(43,766,w,88),PLATE)
		text("A POSTCARD FOR SALMA     /     OPTIONAL",64,797,16,GOLD,strong)
		text(line,64,834)
	var help="M   "+v.exit_label()+"      Esc   Menu"
	if v.elapsed<12.: help="WASD   Walk      V   View      C   Camera      "+help
	var w=strong.get_string_size(help,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+38
	draw_rect(Rect2(1397-w,810,w,44),PLATE)
	text(help,1416-w,839,19,PALE,strong)

func speech_panel():
	var s=visit.story
	var who=s.PEOPLE[s.speaker]
	var line=s.lines[s.turn]
	if s.handing_over and s.turn>0: photo_card(s.picture,Vector2(1190,274),332.)
	draw_rect(Rect2(122,644,1196,201),PLATE)
	draw_rect(Rect2(122,644,4,201),GOLD)
	text(who[0].to_upper()+"     /     "+who[2],156,686,21,GOLD,strong)
	text(who[1],1136,685,22,GOLD,ar,141,HORIZONTAL_ALIGNMENT_RIGHT)
	var size=28
	while size>20 and ar.get_string_size(line[1],HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>1110: size-=1
	centred(line[1],739,size,PALE,ar)
	centred(line[0],783,25)
	centred("E   Continue      ·      R   Replay      ·      Esc   Leave",826,17,SOFT,strong)

func viewfinder():
	var v=visit
	for x in [-1,1]:
		for y in [-1,1]:
			var p=Vector2(720+570*x,450+320*y)
			draw_polyline(PackedVector2Array([p-Vector2(53*x,0),p,p-Vector2(0,53*y)]),PALE,3)
			draw_line(Vector2(720+12*x,450),Vector2(720+6*x,450),PALE,2)
			draw_line(Vector2(720,450+12*y),Vector2(720,450+6*y),PALE,2)
	var mark=v.framed()
	var place=v.story.SUBJECTS[mark][1] if mark!="" else "Look towards the fountain, citrus or vines"
	label(place,82)
	label("Space   Shutter     ·     + / −   Zoom     ·     L   Light     ·     C   Back",834)

func review():
	draw_rect(Rect2(0,0,1440,900),Color(.02,.07,.07,.89))
	var title=visit.story.SUBJECTS[visit.card_subject][1] if visit.card_subject!="" else visit.last_location
	centred("AL-AHLI    /    "+title.to_upper(),73,22,GOLD,strong)
	photo_card(visit.photo,Vector2(720,438),990.)
	var save="Saved to Pictures" if visit.photo_saved else "S   Save PNG"
	centred("E   Keep     ·     R   Retake     ·     "+save+"     ·     Esc   Close",834,23,PALE,strong)

func pause_panel():
	draw_rect(Rect2(0,0,1440,900),Color(.014,.04,.04,.58))
	draw_rect(Rect2(78,66,706,760),PLATE)
	draw_rect(Rect2(78,66,52,4),GOLD)
	text("A POSTCARD FOR SALMA     /     JANUARY 2023",130,134,20,GOLD,strong)
	text("Al-Ahli Arab Hospital",128,204,62,PALE,display)
	text("An imagined visit to Gaza’s Old City. The hospital layout,",130,256,22,SOFT)
	text("characters and conversations are fictional.",130,285,22,SOFT)
	var controls=[
		["WASD   /   Shift","Walk or run"],
		["Mouse   /   Arrows","Look around"],
		["E   /   V","Talk or switch perspective"],
		["C   /   P","Camera outdoors or latest shot"],
		["L   /   H","Change light or hide display"],
		["G   /   I","Graphics or performance"],
		["B","Run a 20-second performance walk"]]
	for i in controls.size():
		text(controls[i][0],130,336+i*37,21,GOLD,strong)
		text(controls[i][1],346,336+i*37,22)
	text("Save the photo to Pictures with S in the viewer.",130,602,20,SOFT)
	buttons.clear()
	for i in 3:
		var b=Rect2(128,627+i*54,594,48)
		var focus=b.has_point(get_local_mouse_position())
		draw_rect(b,GOLD if focus else Color(.82,.92,.79,.09))
		text(["Esc     Resume","M        "+visit.exit_label(),"Q        Main menu"][i],148,b.position.y+32,22,INK if focus else PALE,strong)
		buttons.append(b)

func _process(_dt):
	if visit and visit.mode=="pause": queue_redraw()

func click(p):
	for i in buttons.size():
		if buttons[i].has_point(p):
			if i==0: visit.set_mode("walk")
			else: visit.leave("res://city.tscn" if i==1 else "res://mission.tscn")
			return

func report():
	var test=visit.performance
	var log_data=test.report
	var summary=log_data.summary
	var size=test.image_size
	draw_rect(Rect2(0,0,1440,900),Color(.014,.04,.04,.64))
	draw_rect(Rect2(58,48,1324,804),PLATE)
	draw_rect(Rect2(58,48,80,4),GOLD)
	text("AL-AHLI     /     PERFORMANCE WALK     /     RUN %02d"%summary.run,111,109,20,GOLD,strong)
	text("%s    ·    %d × %d    ·    %s"%[log_data.graphics,size.x,size.y,log_data.light],110,167,42,PALE,display)
	text("%.1f FPS"%summary.fps,916,163,46,PALE,display,410,HORIZONTAL_ALIGNMENT_RIGHT)
	text("%.1f s elapsed     ·     %.1f s sampled     ·     %d frames     ·     %d over 100 ms"%[summary.elapsed_ms*.001,summary.sample_ms*.001,summary.frames,summary.over_100ms_frames],112,209,21,SOFT)
	text("AVERAGE",996,202,18,GOLD,strong,330,HORIZONTAL_ALIGNMENT_RIGHT)
	var columns=[112,356,468,616,764,922,1082]
	var labels=["VIEW  /  SCALER","FPS","MEDIAN","P95","LONGEST","OVER 50 MS","3D SCALE  /  EST. PIXELS"]
	for j in columns.size(): text(labels[j],columns[j],272,18,GOLD,strong)
	var rule=Color(.82,.92,.79,.18)
	for i in test.results.size():
		var row=test.results[i]
		var y=318+i*80
		draw_rect(Rect2(112,y-32,1214,1),rule)
		var spike=row.worst_ms>100.
		var mode=row.scalers[0]
		if row.scalers.size()>1:
			mode=" / ".join(row.scalers).replace("MetalFX ","")
			if body.get_string_size(mode,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x>228: mode="%d scalers"%row.scalers.size()
		text(row.scene,columns[0],y,25,PALE,strong)
		text(mode,columns[0],y+26,19,SOFT)
		text("%.1f"%row.fps,columns[1],y,25)
		text("%.1f ms"%row.median_ms,columns[2],y,24)
		text("%.1f ms"%row.p95_ms,columns[3],y,24)
		text("%.1f ms"%row.worst_ms,columns[4],y,24,GOLD if spike else PALE)
		text("at %.2f s"%(row.worst_at_ms*.001),columns[4],y+26,19,SOFT)
		text("%d / %d"%[row.over_50ms_frames,row.frames],columns[5],y,24)
		if row.over_50ms_frames>0: text("%.2f s total"%(row.over_50ms_total_ms*.001),columns[5],y+26,19,SOFT)
		var lo=row.estimated_3d_min_px
		var hi=row.estimated_3d_max_px
		var resolution="%d × %d"%lo
		var scale_text="%d%%"%roundi(row.viewport_min_percent)
		if lo!=hi:
			resolution+=" – %d × %d"%hi
			scale_text="%d–%d%%"%[roundi(row.viewport_min_percent),roundi(row.viewport_max_percent)]
		text(scale_text,columns[6],y,24)
		text(resolution,columns[6],y+26,19,SOFT)
	draw_rect(Rect2(112,607,1214,1),rule)
	text("95% of sampled frames took the P95 time or less. A steady 60 FPS allows 16.7 ms per frame.",112,649,21,SOFT)
	text("The first %.1f s per view are excluded. The longest warmup frame took %.1f ms in %s."%[test.WARMUP,summary.warmup_worst_ms,summary.warmup_worst_view],112,685,21,SOFT)
	if log_data.has("previous_summary"):
		var prior=log_data.previous_summary
		text("Previous run    ·    %.1f FPS    ·    Longest frame %.1f ms in %s    ·    Warmup peak %.1f ms"%[prior.fps,prior.worst_ms,prior.worst_view,prior.warmup_worst_ms],112,731,22,PALE,strong)
	else:
		text("Repeat to see whether long frames return after the first pass.",112,731,22,PALE,strong)
	text("Enter   Resume walk          B   Repeat",112,801,23,GOLD,strong)
	var save_status="Saved locally as hospital-performance.json" if test.report_saved else "Report was not saved"
	text(save_status,738,801,20,SOFT,body,588,HORIZONTAL_ALIGNMENT_RIGHT)
