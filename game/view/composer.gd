extends RefCounted

# Original score, Long Passage. Two phase-locked parts share the same
# sixteen bars. The console, the field and the last turns use different
# blends. Harbour noise and rainfall have independent drift cycles.
const RATE = 16000
const BEAT = 11000
const BAR = BEAT*4
const FRAMES = BAR*16
const STRINGS = 0
const LOW = 1
const GLASS = 2
const PULSE = 3
const HARMONY = [
	[38,53,57,64], [34,53,60,62], [41,57,60,67], [36,55,60,62],
	[38,53,57,65], [31,53,58,62], [34,50,57,60], [33,55,57,64],
	[38,53,60,64], [36,52,55,62], [34,53,57,65], [41,53,57,60],
	[31,50,57,58], [33,52,55,62], [34,53,57,60], [36,52,55,62]]
# Beat offsets are in eighth notes. Space is part of the melody.
const MELODY = [
	[[1,69],[4,72],[6,76]], [[0,74],[5,69]], [[2,67],[5,65]], [[0,64]],
	[[1,65],[3,69],[6,72]], [[0,70],[4,67]], [[2,65],[5,62]], [],
	[[0,76],[2,72],[5,69]], [[1,67],[3,64]], [[0,65],[6,69]], [[2,72],[5,67]],
	[[0,70],[3,69],[6,65]], [[0,64],[5,62]], [[1,60],[4,65]], [[0,64]]]
var samples = {}
var rng = RandomNumberGenerator.new()
var guard = Mutex.new()
var cancelled = false

func cancel():
	guard.lock()
	cancelled = true
	guard.unlock()

func _stopped():
	guard.lock()
	var stop = cancelled
	guard.unlock()
	return stop

func _note(kind:int,midi:int) -> PackedFloat32Array:
	var key = kind*128+midi
	if samples.has(key):
		return samples[key]
	var clip = PackedFloat32Array()
	var n:int = [5*BEAT,4*BEAT,3*BEAT,BEAT/2][kind]
	clip.resize(n)
	var phase:float = 0.0
	var step:float = TAU*440.0*pow(2.0,(midi-69)/12.0)/RATE
	match kind:
		STRINGS:
			for i in n:
				var t:float = float(i)/n
				var shape:float = smoothstep(0.0,0.164,t)*(1.0-smoothstep(0.63,1.0,t))
				clip[i] = (0.57*sin(phase)+0.32*sin(phase*1.0047+0.41)+0.11*sin(phase*2.002))*shape
				phase += step
		LOW:
			for i in n:
				var envelope:float = minf(1.0,i*0.00036)*minf(1.0,(n-i)*0.00015)
				clip[i] = (sin(phase)*0.68+sin(phase*2.0)*0.24+sin(phase*3.0)*0.08)*envelope
				phase += step
		GLASS:
			for i in n:
				var t:float = float(i)/n
				var ring:float = 0.63*sin(phase)+0.17*sin(phase*2.009)
				ring += exp(-9.62*t)*(0.18*sin(phase*3.996)+0.16*sin(phase*5.057))
				clip[i] = ring*minf(1.0,i*0.009)*exp(-4.5*t)*minf(1.0,(n-i)*0.003)
				phase += step
		PULSE:
			for i in n:
				var t:float = float(i)/n
				clip[i] = sin(phase+0.34*sin(phase*2.0))*minf(1.0,i*0.019)*(1.0-t)*(1.0-t)
				phase += step
	samples[key] = clip
	return clip

func _rhythm(metal:bool) -> PackedFloat32Array:
	var n = BEAT/3 if metal else BEAT/2
	var clip = PackedFloat32Array()
	clip.resize(n)
	var phase = 0.0
	var last = 0.0
	for i in n:
		var t:float = float(i)/n
		var noise = rng.randf_range(-1.0,1.0)
		var strike = (noise-last)*0.45+0.17*sin(phase)
		if not metal:
			strike = sin(phase)*0.82+(noise-last)*0.11*exp(-t*52.0)
		phase += (0.47 if metal else 0.017)+0.065*exp(-25.0*t)
		last = noise
		clip[i] = strike*exp(-t*8.5)*minf(1.0,i*0.025)
	return clip

func _mix(track:PackedVector2Array,clip:PackedFloat32Array,start:int,vol:float,pan:float):
	var gains = Vector2(sqrt(1.0-pan),sqrt(1.0+pan))*vol
	var index:int = start%track.size()
	for i in clip.size():
		track[index] += gains*clip[i]
		index += 1
		if index==track.size(): index = 0

func _score(active:bool) -> PackedByteArray:
	var track = PackedVector2Array()
	track.resize(FRAMES)
	var tap = _rhythm(true)
	var thump = _rhythm(false)
	for bar in HARMONY.size():
		if _stopped(): return PackedByteArray()
		var chord = HARMONY[bar]
		var start = bar*BAR
		if not active:
			for i in 3:
				_mix(track,_note(STRINGS,chord[i+1]),start+i*610,0.089,[-0.59,0.0,0.61][i])
			_mix(track,_note(LOW,chord[0]),start,0.221,0.0)
			for note in MELODY[bar]:
				var clip = _note(GLASS,note[1])
				var on = start+note[0]*BEAT/2
				var side = -0.29 if bar%3 else 0.32
				_mix(track,clip,on,0.209,side)
				_mix(track,clip,on+3*BEAT/4,0.058,-side*2.0)
				_mix(track,clip,on+3*BEAT/2,0.023,side)
		else:
			for i in 8:
				var on = start+i*BEAT/2
				if i in [0,5] or (bar%4==3 and i==3):
					_mix(track,thump,on,0.392 if i==0 else 0.285,0.0)
				if i in [2,6]:
					_mix(track,tap,on,0.107,0.35 if bar%2 else -0.35)
				if i in [0,1,3,4,6,7] and not (bar%4==3 and i>5):
					var midi = chord[[0,2,1,3,0,1,2,3][i]]
					var clip = _note(PULSE,midi+12 if i in [0,4] else midi)
					_mix(track,clip,on,0.164 if i%2 else 0.21,0.32 if i%2 else -0.32)
	return _pcm(track)

func _weather(rain:bool) -> PackedByteArray:
	var track = PackedVector2Array()
	track.resize(RATE*(7 if rain else 13))
	var left:float = 0.0
	var right:float = 0.0
	var slow:float = 0.0
	var n:int = track.size()
	for i in n:
		if i%RATE==0 and _stopped(): return PackedByteArray()
		var t:float = float(i)/RATE
		var a:float = rng.randf_range(-1.0,1.0)
		var b:float = rng.randf_range(-1.0,1.0)
		left = lerpf(left,a,0.077 if rain else 0.032)
		right = lerpf(right,b,0.077 if rain else 0.032)
		slow = lerpf(slow,(a+b)*0.5,0.0071)
		var swell:float = 0.6+0.206*sin(t*1.57)+0.15*sin(t*3.3-0.21)
		var edge:float = minf(1.0,minf(i,n-i)*0.0004)
		var noise = Vector2(left,right)*0.88+Vector2.ONE*slow*1.51
		if rain: noise += Vector2(a,b)*0.172
		track[i] = noise*edge*(0.48+swell*0.52 if rain else swell)
	if rain:
		for i in 100:
			_mix(track,_note(PULSE,rng.randi_range(79,89)),rng.randi_range(0,n-1),rng.randf_range(0.008,0.035),rng.randf_range(-0.9,0.9))
	else:
		_mix(track,_note(STRINGS,41),RATE*6,0.065,-0.64)
		_mix(track,_note(STRINGS,48),RATE*6+1430,0.021,-0.67)
	return _pcm(track)

static func _pcm(track:PackedVector2Array) -> PackedByteArray:
	var data = PackedByteArray()
	data.resize(track.size()*4)
	var dc = Vector2.ZERO
	for v in track: dc += v
	dc /= track.size()
	for i in track.size():
		data.encode_s16(i*4,clampi(int((track[i].x-dc.x)*26100.0),-31500,31500))
		data.encode_s16(i*4+2,clampi(int((track[i].y-dc.y)*26100.0),-31500,31500))
	return data

func render():
	rng.seed = 72105
	var parts = []
	for i in 4:
		if _stopped(): return []
		var lane = _score(i==1) if i<2 else _weather(i==3)
		if lane.is_empty(): return []
		parts.append(lane)
	samples.clear()
	return parts
