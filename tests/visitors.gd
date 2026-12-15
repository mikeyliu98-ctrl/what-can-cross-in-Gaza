extends SceneTree

var failures=0
var checks=0

func _initialize():
	call_deferred("run")

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func run():
	var Interior=preload("res://interior.gd")
	var sky=Environment.new()
	var roles=[]
	for key in ["market","palace","omari","church","bath","hashim"]:
		var room=Interior.new()
		var journal={}
		room.memory=journal
		room.auto_reply=false
		room.build(key,key,42,0,sky)
		root.add_child(room)
		var person=room.occupants[0]
		check(person.role!="" and not roles.has(person.role),key+" distinct resident")
		roles.append(person.role)
		var b=person.body
		var approach=b.position-b.basis.z*1.35
		approach.y=1.58
		check(room.walkable(approach),key+" clear approach to resident")
		room.eye=approach
		var dir=(b.position+Vector3.UP*1.2-approach).normalized()
		room.tend(approach,dir,0.)
		check(room.near==0,key+" face the resident")
		room.interact()
		room.tend(approach,dir,20.)
		check(room.speaking==0 and not room.choosing,key+" manual open holds")
		room.turn(.52,.3)
		check(is_zero_approx(room.yaw),key+" reply selection leaves the camera steady")
		room.advance()
		var data=room.talk_data(person.role)
		check(room.choosing and room.replies().size()==4,key+" offers three questions and goodbye")
		for i in 3:
			var choice=data.choices[i]
			room.pick(0)
			check(room.lines.front()[1]==choice.say and room.lines.back()[1]==choice.reply.back(),key+" question and answer")
			for row in room.lines:
				check(row[1].size()==2 and not row[1][0].is_empty() and not row[1][1].is_empty(),key+" bilingual line")
				room.advance()
			check(room.choosing and room.options.size()==2-i,key+" retire the chosen option")
		room.pick(0)
		room.advance()
		room.advance()
		check(room.speaking==-1 and journal.get(person.role)==2,key+" goodbye keeps last subject")
		# Use an independent room, sharing only the persisted journal entry.
		var role=person.role
		room.free()
		var returning=Interior.new()
		returning.memory=journal.duplicate()
		returning.build(key,key,42,3,sky)
		returning.near=0
		returning.interact()
		check(returning.lines[0][1]==data.choices[2].again,key+" remembers the subject after return")
		returning.free()
		await process_frame
	print("Indoor visitor checks ",checks,", failures ",failures)
	quit(1 if failures else 0)
