extends RefCounted

# Short mono cue heard through the cab. The same sound is shared by all
# players. A private noise source leaves the campaign's random draws alone.
const RATE = 12000
const DURATION = 3.6
static var _clip: AudioStreamWAV

static func make() -> AudioStreamWAV:
	if _clip: return _clip
	var rng = RandomNumberGenerator.new()
	rng.seed = 74921
	var frames = roundi(DURATION * RATE)
	var street = PackedFloat32Array()
	street.resize(frames)
	var pcm = PackedByteArray()
	pcm.resize(frames * 2)
	var air = 0.
	var low = 0.
	var roll = 0.
	var mid = 0.
	var grain = 0.
	var reflections = 0.
	var pane = 0.
	var buzz = 0.
	for i in frames:
		var t = float(i) / RATE
		var noise = rng.randf_range(-1., 1.)
		air = lerpf(air, noise, .22)
		# Two damped resonances. The low band settles from 76 to 52 Hz.
		# The broader band around 180 Hz carries the roll on small speakers.
		var f = .027 + .013 * exp(-2.8 * t)
		low += f * roll
		roll += f * (air - low - .83 * roll)
		mid += .093 * grain
		grain += .093 * (air - mid - .98 * grain)
		var rise = smoothstep(.015, .16, t)
		var swell = rise * (exp(-1.51 * t) + .28 * smoothstep(.46, .93, t) * exp(-1.85 * maxf(0., t - .93)))
		var direct = swell * (1.35 * roll + (.32 + .19 * exp(-1.8 * t)) * grain)
		# Diffuse returns off the street soften with each pass. Keep the
		# sound of the window trim inside the cab, out of the reflections.
		var bounce = 0.
		if i >= 1559: bounce += .31 * street[i - 1559]
		if i >= 3521: bounce += .23 * street[i - 3521]
		if i >= 6459: bounce += .19 * street[i - 6459]
		reflections = lerpf(reflections, bounce, .061)
		street[i] = direct + reflections
		var pressure = tanh(street[i] * 4.2)
		# A loose pane briefly rattles on the stronger crests.
		var trim = smoothstep(.19, .62, absf(pressure)) * (noise - air)
		pane += .437 * buzz
		buzz += .437 * (trim - pane - .54 * buzz)
		var sample = (.45 * pressure + .105 * pane) * smoothstep(0., .48, DURATION - t)
		pcm.encode_s16(i * 2, roundi(clampf(sample, -.6, .6) * 32767.))
	_clip = AudioStreamWAV.new()
	_clip.format = AudioStreamWAV.FORMAT_16_BITS
	_clip.mix_rate = RATE
	_clip.data = pcm
	return _clip
