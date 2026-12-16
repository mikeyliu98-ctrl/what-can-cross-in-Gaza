extends RefCounted

# A campaign has two physical files: the truck checkpoint on the first
# morning and the notebook from the first receipts onwards. Explore jobs
# have a private checkpoint. Beta 7 used .shift for both kinds of work.

static func local_job(g):
	return g.city!=null and g.get_parent()==g.city

static func depot(g):
	var slot=g.checkpoint
	# Continue a pre-update depot job in place. Never offer a story truck
	# to the depot, even if it happens to be the newest save.
	if FileAccess.file_exists(g.journal_path+".depot.shift") or (not slot.unreadable and (not slot.saved or slot.saved.get("chapter",false))):
		slot.setup(g.journal_path+".depot")
	g.shift=posmod(int(g.city.progress.get_value("depot","next",0)),g.book.data.variants.size())

static func complete_job(g):
	if not local_job(g) or g.chapter or g.depot_finished: return
	g.depot_finished=true
	g.city.progress.set_value("depot","next",(g.shift+1)%g.book.data.variants.size())
	g.city.progress.save(g.journal_path)

static func story_slot(g):
	var slot=g.checkpoint
	# If the original slot holds an old local job, leave it intact. The
	# alternate path stays discoverable even after the job is completed.
	if FileAccess.file_exists(g.journal_path+".story.shift") or (slot.saved and not slot.saved.get("chapter",false)):
		slot.setup(g.journal_path+".story")

static func has_truck(g):
	var data=g.checkpoint.saved
	# A crash between saving the first receipts and unlinking the truck
	# leaves two files for the very same morning. The book is further on.
	return data.get("chapter",false) and data.id!=g.journal.record.get("run","")

static func previous_book(g):
	# A confirmed new story supersedes the older notebook when the truck
	# saves for the first time. Keep that file until new receipts exist.
	return g.journal.available() and g.checkpoint.saved.get("replaces","")!=g.journal.record.run

static func damaged_book(g):
	return not g.journal.available() and FileAccess.file_exists(g.journal.path)

static func has_story(g):
	return has_truck(g) or g.journal.available()

static func summary(g):
	if has_truck(g): return "Before Noon    ·    "+g.checkpoint.describe().right(5)
	var j=g.journal
	if not j.available(): return "Before Noon    ·    09:50"
	if j.record.get("finished",false): return "Coffee for Two    ·    Final page"
	return j.day_label()+"    ·    "+j.next_stop()

static func book(ui):
	var g=ui.game
	var j=g.journal
	var choices=[]
	var heading="STORY MODE"
	var text="The truck is waiting. Continue from your last stop."
	if has_truck(g):
		choices.append(["continue_shift","Continue    /    "+summary(g)])
	if j.available() and (not has_truck(g) or previous_book(g)):
		var final=j.record.get("finished",false)
		var label="Final page    /    Coffee for Two" if final else "Continue    /    "+j.day_label()+"    ·    "+j.next_stop()
		if has_truck(g):
			label="Earlier notebook    /    "+j.next_stop()
			text="Your truck and your notebook belong to different mornings. Both are saved."
		elif final:
			heading="COFFEE FOR TWO"
			text="Dima has one last entry in the notebook. You can reopen it or start again with a different load."
		else:
			text="Pick up where you left off. Your deliveries and decisions are in Dima’s notebook."
		choices.append(["tickets",label])
	if damaged_book(g) or g.checkpoint.unreadable:
		text="Part of the story save couldn’t be read. You can keep it or start over. Explore progress is separate."
	if choices.is_empty(): choices.append(["return_to_start","Keep the save and go back"])
	choices.append(["chapter","New story"])
	if has_story(g): choices.append(["return_to_start","Main menu    /    Esc"])
	ui.card(heading,text,choices,"GAZA CITY    /    DIMA’S NOTEBOOK")

static func open(g):
	if g.page!="title": return
	g.checkpoint.setup(g.journal_path)
	story_slot(g)
	g.journal.setup(g.journal_path)
	if has_story(g) or damaged_book(g) or g.checkpoint.unreadable:
		g.page="story_book"
	else:
		g.action("chapter")

static func resume(g):
	if g.page=="story_book" and not has_truck(g): return
	if g.page=="story_book" and (previous_book(g) or damaged_book(g)):
		g.page="continue_old"
		return
	g.checkpoint.refresh()
	if g.checkpoint.saved: g.start_dispatch(true)
	else: g.page="missing_shift"
