extends RefCounted

# A small, optional story. All people and exchanges are fictional.
const PEOPLE={
	"receptionist":["Rania","رانيا","Reception"],
	"driver":["Adnan","عدنان","Ambulance driver"],
	"nurse":["Hiba","هبة","Nurse"],
	"pharmacist":["Samir","سمير","Pharmacist"],
	"gardener":["Abu Nabil","أبو نبيل","Gardener"]
}
const SUBJECTS={
	"fountain":[Vector3(0,1.05,-35),"The fountain","النافورة"],
	"pergola":[Vector3(-10,1.65,-35),"The vine arbour","العريشة"],
	"citrus":[Vector3(6,1.32,-33),"The citrus corner","شجر الحمضيات"]
}
var asked=false
var delivered=false
var subject=""
var picture
var visited={}
var speaker=""
var lines=[]
var turn=0
var handing_over=false

func objective():
	if delivered: return "Postcard delivered   ·   Explore at your own pace"
	if not asked: return "Meet Rania at reception, inside on the left"
	if subject!="": return "Bring the picture back to Rania at reception"
	return "Walk through the rear doors and photograph the garden"

func begin(id):
	speaker=id
	turn=0
	handing_over=false
	var again=visited.has(id)
	match id:
		"receptionist":
			if delivered:
				lines=[["She wrote back. She wants to know if we still save her a seat.","ردّت علينا. بتسأل إذا لسّه مخبّيلها كرسيّها."]]
			elif subject!="":
				handing_over=true
				lines=[["For Salma? Let me have a look.","لسلمى؟ خلّيني أشوف."],
					{
					"fountain":["She’d sit by that fountain and count how many coins she could see.","كانت تقعد عند النافورة وتعدّ قديش في قروش بالميّ."],
					"pergola":["There’s her bench. You know, she used to bring her own cushion.","هاي دكّتها. كانت تجيب مخدّتها معها."],
					"citrus":["She’ll ask me to send her an orange, too. I know my sister.","هلّقيت بتطلب منّي أبعتلها برتقالة كمان. بعرف أختي."]
					}[subject],
					["I’ll write ‘Your seat’s still here’ on the back. Thank you.","رح أكتبلها عالضهر «مكانك لسه هون». يسلموا إيديك."]]
			elif asked:
				lines=[["Straight down this hall, through the glass doors. Abu Nabil’s out there.","دغري لآخر الممرّ، من باب الإزاز. أبو نبيل برّا."]]
			else:
				lines=[["My sister Salma went home last week. Guess what she misses.","أختي سلمى روّحت عالبيت الأسبوع اللي فات. بتعرف شو مشتاقالُه؟"],
					["The garden. Every morning, she’d make me take my tea break out there with her.","الجنينة. كلّ يوم الصبح كانت تخلّيني أشرب كاسة الشاي معها برّا."],
					["Could you take her a picture? The garden’s through the doors at the far end.","ممكن تصوّرلها الجنينة؟ من باب الإزاز بآخر الممرّ."]]
		"gardener":
			lines=[["The trick is to sit still. The sparrows come right down to the water.","بدّك تضلّك ساكت. العصافير بتنزل لعند الميّ."]] if again else [
				["Salma always complained that my tea was too sweet.","سلمى كانت دايمًا تحكي إنّه الشاي عندي سكّره زيادة."],
				["I’d pour two glasses from the very same pot. ‘This one’s yours. Less sugar.’","كنت أصبّ كاستين من نفس البرّاد وأحكيلها هاي إلك، سكّرها أقلّ."]]
		"driver":
			lines=[["You can get to the garden round the side, too.","بتقدر توصل للجنينة من الجنب كمان."]] if again else [
				["Morning. Reception’s just through the glass doors, on your left.","صباح الخير. الاستقبال بعد باب الإزاز عالشمال."],
				["Tell Rania I’ve still got her thermos. I keep forgetting it in the van.","احكيلها لرانيا الترمس لسه عندي. كلّ مرّة بنساه بالسيّارة."]]
		"pharmacist":
			lines=[["I think I’ve got enough pens now. For today, anyway.","شكله صار عندي أقلام بكفّوا. لليوم يعني."]] if again else [
				["See that string? I tied the pen down. By noon it used to be gone.","شايف الخيط؟ ربطت القلم. كان يختفي قبل الضهر."],
				["Yesterday I went home and found three of them in my own pocket.","مبارح روّحت، لقيت تلاتة بجيبتي أنا."]]
		"nurse":
			lines=[["Best light’s in the courtyard now. Try the far end by the trees.","أحلى ضوّ هلّقيت بالحوش، هناك عند الشجر."]] if again else [
				["The little ones call this bed the bus. They all want the window seat.","الصغار بسمّوا هالسرير الباص. كلّهم بدّهم يقعدوا جنب الشبّاك."],
				["If you’re taking pictures, keep the rooms private, please.","لو بدّك تصوّر، خلّي الغرف برا الصورة، لو سمحت."]]

func advance():
	turn+=1
	if turn<lines.size(): return false
	visited[speaker]=true
	if speaker=="receptionist":
		asked=true
		if handing_over: delivered=true
	speaker=""
	return true

func framed(camera):
	var best=.92
	var id=""
	for k in SUBJECTS:
		var delta=SUBJECTS[k][0]-camera.global_position
		var centrality=-camera.global_basis.z.dot(delta.normalized())
		if centrality>best and delta.length()<18.:
			id=k
			best=centrality
	return id
