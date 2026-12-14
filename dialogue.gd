extends AudioStreamPlayer

const arabic_font=preload("res://fonts/NotoSansArabic-Regular.ttf")
var script_data=JSON.parse_string(FileAccess.get_file_as_string("res://data/voices.json"))
var enabled=true
var clip=""

func cue(id):
	stop()
	clip=id
	if enabled and not clip.is_empty():
		var path="res://voices/"+clip+".ogg"
		if ResourceLoader.exists(path):
			stream=load(path)
			play()

func replay():
	if enabled and clip!="":
		cue(clip)

func line_id(scene,turn,identity):
	var key=scene+"_"+str(turn)
	if turn==1: key+="_"+identity.first_name().to_lower()
	return key

func radio_text():
	return script_data.radio.get(clip,[])
