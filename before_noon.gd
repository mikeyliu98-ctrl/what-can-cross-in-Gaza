extends RefCounted

# A scripted morning in the shared city. The eight single shifts keep their
# original schedules. These times and messages are fictional.
const START=590
const VARIANT=6

static func can_wait(book):
	# Only Hala's ready-to-eat request is on the northern leg. Check the
	# transferred load, which may differ from the plan after manual handling.
	return book.entry=="Cleared" and book.sites[2].access=="Pending" and not book.ids("truck","R").is_empty()

static func leave_now(book):
	book.update(2,"Closed","I’ve left the radio with my sister. We’ll try again tomorrow.","")
	book.record.append("Departed before the north movement reply. Hala’s receiving window closed.")

static func choose(g,wait_for_north):
	if not g.chapter or g.page!="choice" or g.book.entry!="Cleared" or g.book.sites[2].access!="Pending": return
	if wait_for_north:
		if not can_wait(g.book): return
		g.chosen_stop=5 if g.plan[0]==0 else 2
		g.action("inland")
	else:
		leave_now(g.book)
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
			if n<s.need: return "“We counted twice. I signed for %d. Can you keep the rest on tomorrow’s list?”"%n
			return "“All five. Tell Adel I found his pencil under the blankets.”"
		1:
			if n>0 and g.book.minutes>=720: return "“We got a pot on before the pump stopped. My nephew took the spoon and wouldn’t let me stir.”"
			if n>0: return "“The first pot’s on. My nephew says it needs lemon. He says that about everything.”"
			if g.book.minutes>=720: return "“The pump stopped at twelve. I washed the pot with the water I’d saved.”"
			return "“I’ve got the pot here. I’m still waiting on the ingredients.”"
		_:
			if n>0 and n<s.need: return "“We signed for %d. My sister’s on the radio if another load comes through.”"%n
			if n>0: return "“All four. I signed on my knee. The table’s covered in parcels.”"
			if s.access=="Closed": return "“My sister took the message. Next time, call me first. Even if it’s a no.”"
			if s.access=="Open": return "“I saved you a place by the jasmine. We didn’t get a delivery today.”"
			return "“My sister and I are taking turns at the radio. Let us know when you hear.”"
