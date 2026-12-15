extends SceneTree

const Rumble = preload("res://distant_rumble.gd")
var checks = 0
var failures = 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _initialize():
	var clip = Rumble.make()
	check(clip == Rumble.make(), "Reuse the generated stream")
	check(not clip.stereo and clip.format == AudioStreamWAV.FORMAT_16_BITS, "Mono PCM")
	check(clip.loop_mode == AudioStreamWAV.LOOP_DISABLED, "A single pass")
	check(is_equal_approx(clip.get_length(), 3.6), "Duration matches the driving cue")
	var pcm = clip.data
	check(pcm.size() < 90000, "Compact sample buffer")
	var count = pcm.size() / 2
	var peak = 0.
	var total = 0.
	var energy = 0.
	var mid = 0.
	var low = 0.
	var detail = 0.
	var onset = 0.
	var body = 0.
	var return_wave = 0.
	var tail = 0.
	for i in count:
		var x = pcm.decode_s16(i * 2) / 32768.
		peak = maxf(peak, absf(x))
		total += x
		energy += x * x
		# Approximate the low midrange with two one-pole filters.
		low = lerpf(low, x, .07)
		mid = lerpf(mid, x, .24)
		detail += (mid - low) * (mid - low)
		var t = float(i) / clip.mix_rate
		if t < .05: onset += x * x
		if t >= .1 and t < .3: body += x * x
		if t >= .8 and t < 1.: return_wave += x * x
		if t >= 3.4: tail += x * x
	var rms = sqrt(energy / count)
	check(pcm.decode_s16(0) == 0 and pcm.decode_s16(pcm.size() - 2) == 0, "Silent boundaries")
	check(peak < .5 and absf(total / count) < .001, "Peak headroom and negligible DC")
	check(rms > .05 and rms < .09, "Consistent level against the engine")
	check(onset * 4. < body * .05, "Gentle opening")
	check(return_wave > body * .1 and return_wave < body, "A softer rolling return")
	check(tail < body * .001, "The reflections fade before the end")
	check(detail > energy * .1 and detail < energy * .3, "Low-mid detail for laptop speakers")
	print("Distant roll %.2f s  peak %.2f dBFS  RMS %.2f dBFS" % [clip.get_length(), linear_to_db(peak), linear_to_db(rms)])
	print("Rumble checks ", checks, " failures ", failures)
	quit(1 if failures else 0)
