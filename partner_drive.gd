extends RefCounted

# Shared vehicle and checkpoint handoff for partner jobs in the ticket trip.
const Report=preload("res://ticket_performance.gd")
const CONTINUE=Rect2(941,789,444,75)
var reply=preload("res://ticket_reply.gd").new()
var reduced=false
var stop
var cargo
var elapsed=0.
var showing_load=false

func payload_kg():
	# Gameplay estimates, independent of signed quantities. Read the actual
	# load so a cold restart at the second drop cannot count both batches.
	if not cargo: return 0.
	if "pallets" in cargo:
		var kg=0.
		for pallet in cargo.pallets:
			if pallet.visible: kg+=56.
		return kg
	match cargo.kind:
		"return": return 92.
		"batch": return 82.
		"pickup": return 20.
	return 0.

func _take_wheel(c):
	showing_load=false
	c.mode=""

func _park(c):
	c.vehicle.park()
	_take_wheel(c)
	var t=c.shift_game.journal.trip
	var road=t.cue.path
	var back=road[-2]-road[-1]
	c.drive_yaw=atan2(back.x,back.y)
	c.heading=c.drive_yaw
	c.look=-.29
	c.truck.position=c.pos(road[-1])
	c.truck.rotation.y=c.drive_yaw
	c.truck.show()
	c.velocity=0.
	c.mounted=true
	c.player.velocity=Vector3.ZERO
	c.player.position=c.truck.position
	c.player.collision_layer=0
	c.player.hide()
	c.stream(road[-1],true)
	t.cue.locate(road[-1])
	t.alert_for=0.
	t.ride._view(c,0.)

func _pause(game):
	var c=game.city
	game.journal.trip.pause(c)
	c.mode="note"
	c.player.hide()
	c.player.velocity=Vector3.ZERO
	game.journal.trip.alert_for=0.
	elapsed=0.

func _checkpoint(j,field:String,step):
	var next=j.record.duplicate(true)
	next[field]=step
	if j.practice:
		j.record=next
		return true
	if j._write(next): return true
	j.trip.warn("Couldn’t save. Check disk space and try again.")
	return false

func _finish_job(game):
	var j=game.journal
	if j.practice:
		j.action(game,"ticket_back")
		return
	j.trip.ride.cleanup(game.city)
	j.trip.pause(game.city)
	j.trip.ride=null
	j.stage="receipt"
	game.ui.focus=0
	game.ui.queue_redraw()
