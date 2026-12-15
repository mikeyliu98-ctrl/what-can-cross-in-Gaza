extends RefCounted

# A scripted morning in the shared city. The eight single shifts keep their
# original schedules. These times and messages are fictional.
const START=590
const VARIANT=6

static func choose(g,wait_for_north):
	if not g.chapter or g.page!="choice" or g.book.sites[2].access!="Pending": return
	if wait_for_north:
		g.chosen_stop=5 if g.plan[0]==0 else 2
		g.action("inland")
	else:
		g.book.update(2,"Closed","I’ve left the radio with my sister. We’ll try again tomorrow.","")
		g.book.record.append("The crew left before the reply. Hala could no longer meet the truck.")
		g.chosen_stop=3 if g.book.ids("truck","D") and g.book.sites[1].access=="Open" else 2
		g.action("drive_on")

static func message(g,i):
	# Derive the letters from actual receipts so manual and assisted
	# deliveries and re-opened saves tell the same story.
	var s=g.book.sites[i]
	var n=s.received
	match i:
		0:
			if n==0: return "“I’ve left the register open. If you hear anything, I’m here.”"
			if n<s.need: return "“I put a dot by the names I need to come back to. I used your pencil.”"
			return "“All five. Tell Adel I found his pencil under the blankets.”"
		1:
			if n>0 and g.book.minutes>=720: return "“We got a pot on before the pump stopped. My nephew took the spoon and wouldn’t let me stir.”"
			if n>0: return "“The first pot’s on. My nephew says it needs lemon. He says that about everything.”"
			if g.book.minutes>=720: return "“The pump stopped at twelve. I washed the pot with the water I’d saved.”"
			return "“I’ve got the pot here. I’m still waiting on the ingredients.”"
		_:
			if n>0: return "“I’m writing this with the paper on my knee. The table’s covered in parcels.”"
			if s.access=="Closed": return "“My sister took the message. Next time, call me first. Even if it’s a no.”"
			if s.access=="Open": return "“I saved you a place by the jasmine. We didn’t get a delivery today.”"
			return "“I left my number in the margin. Please keep the page.”"
