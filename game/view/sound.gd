extends Node

# One-shot effects use their own clock and representation.
const RATE = 22050
const EVENTS = {
	"click":[0.085,801.0,410.0,0.11],
	"pick":[0.17,359.0,744.0,0.09],
	"back":[0.18,541.0,195.0,0.08],
	"enter":[0.67,137.0,530.0,0.11],
	"step":[0.105,119.0,44.0,0.69],
	"grit":[0.146,194.0,88.0,0.88],
	"steel":[0.128,458.0,122.0,0.47],
	"servo":[0.14,199.0,80.0,0.45],
	"heavy":[0.202,97.0,36.0,0.61],
	"glide":[0.165,152.0,235.0,0.55],
	"echo":[0.82,327.0,123.0,0.067],
	"fire":[0.3,1166.0,91.0,0.32],
	"hit":[0.19,214.0,46.0,0.71],
	"burst":[0.99,106.0,29.0,0.79],
	"support":[0.58,324.0,692.0,0.11],
	"ready":[0.27,367.0,550.0,0.08],
	"win":[1.15,246.0,493.0,0.045],
	"loss":[1.27,174.0,73.0,0.11],
	"enemy":[0.46,131.0,109.0,0.14],
}
const Score = preload("res://view/composer.gd")
const BUS = &"ASHLINE"
const FEET = ["step","grit","steel","servo","heavy","glide"]
const DRIFT = [1.02,0.959,1.054,1.0,0.939,1.036,0.972]
var streams = {}
var voices = []
var panners = []
var layers = []
var channel = 0
var index = 0
var amount = 0.72
var score_on = true
var ambience_on = true
var quiet = false
var composer
var worker
var level = Vector4.ZERO
var target = Vector4.ZERO
var bed = Vector4(0.323,0,0.118,0)

func _ready():
	quiet = DisplayServer.get_name() == "headless"
	if quiet:
		set_process(false)
		return
	_boot()

func _bus(label,send):
	var at = AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(at,label)
	AudioServer.set_bus_send(at,send)
	return at

func _boot():
	# Master dynamics apply to our mix, including coincident feedback events.
	var output = _bus(BUS,&"Master")
	var ceiling = AudioEffectHardLimiter.new()
	ceiling.ceiling_db = -1.5
	AudioServer.add_bus_effect(output,ceiling)
	for i in 7:
		var p = AudioStreamPlayer.new()
		var label = StringName("ASHLINE_"+str(i))
		var fx = AudioEffectPanner.new()
		AudioServer.add_bus_effect(_bus(label,BUS),fx)
		panners.append(fx)
		add_child(p)
		p.bus = label
		voices.append(p)
	composer = Score.new()
	worker = Thread.new()
	if worker.start(composer.render,Thread.PRIORITY_LOW)!=OK:
		worker = null
		composer = null
		push_warning("Background synthesis unavailable, using cues only")
	for key in EVENTS:
		streams[key] = _effect(EVENTS[key])
	set_mix(amount,score_on,ambience_on)

func _install(parts):
	for data in parts:
		var p = AudioStreamPlayer.new()
		add_child(p)
		p.bus = BUS
		p.stream = _sample(data,true)
		p.volume_linear = 0.0
		layers.append(p)
	# Start the two 16-bar voices on exactly the same mixer callback.
	AudioServer.lock()
	for p in layers: p.play()
	AudioServer.unlock()

func _process(delta):
	if worker and not worker.is_alive():
		var parts = worker.wait_to_finish()
		worker = null
		composer = null
		if parts and parts.size()==4: _install(parts)
	if layers.is_empty(): return
	# Slow movement into the field, faster decay when closing a menu or cue.
	level = level.lerp(target,1.0-exp(-2.85*delta))
	for i in 4:
		layers[i].volume_linear = level[i] if level[i]>0.0001 else 0.0

func shutdown():
	quiet = true
	set_process(false)
	if worker:
		composer.cancel()
		worker.wait_to_finish()
		worker = null
		composer = null
	for p in voices+layers:
		p.stop()
		p.stream = null
	streams.clear()

func _exit_tree():
	if not quiet: shutdown()
	if voices:
		for i in voices.size():
			var at = AudioServer.get_bus_index("ASHLINE_"+str(i))
			if at>0: AudioServer.remove_bus(at)
		var output = AudioServer.get_bus_index(BUS)
		if output>0: AudioServer.remove_bus(output)

func set_mix(value,enabled,ambient):
	amount = clampf(value,0.0,1.0)
	score_on = enabled
	ambience_on = ambient
	_remix()
	if voices:
		var output = AudioServer.get_bus_index(BUS)
		AudioServer.set_bus_volume_linear(output,amount)
		AudioServer.set_bus_mute(output,amount<=0.0001)

func _remix():
	target = Vector4(bed.x if score_on else 0.0,bed.y if score_on else 0.0,
		bed.z if ambience_on else 0.0,bed.w if ambience_on else 0.0)

func scene(field:bool,enemy:bool,urgent:bool,rain:bool):
	var pulse = 0.0
	if field: pulse = 0.409 if urgent else (0.334 if enemy else 0.134)
	var change = Vector4(0.256 if field else 0.323,pulse,0.099 if rain else 0.137,0.087 if rain else 0.0)
	if change!=bed:
		bed = change
		_remix()

func cue_at(event,camera,point):
	if quiet: return
	if not camera or camera.is_position_behind(point):
		cue(event)
		return
	var screen = camera.get_viewport().get_visible_rect().size
	var u = camera.unproject_position(point).x / maxf(1.0,screen.x)
	cue(event,clampf((u-0.5)*1.4,-0.67,0.67))

func cue(event,pan = 0.0):
	if quiet or not streams.has(event) or amount <= 0.0001:
		return
	var p = voices[channel]
	p.stream = streams[event]
	panners[channel].pan = pan
	p.volume_linear = 0.255 if event in FEET else 0.621
	p.pitch_scale = 1.0
	if event in FEET or event in ["hit","fire","burst"]:
		p.pitch_scale = DRIFT[index]
		index = (index+1)%DRIFT.size()
	p.play()
	channel = (channel+1)%voices.size()

func _sample(data,loop):
	var clip = AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = Score.RATE if loop else RATE
	clip.stereo = loop
	clip.data = data
	if loop:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = data.size()/4
	return clip

func _effect(settings):
	var data = PackedByteArray()
	var length = int(RATE*settings[0])
	data.resize(length*2)
	var rng = RandomNumberGenerator.new()
	rng.seed = int(settings[1])
	var noise = 0.0
	var phase = 0.0
	for i in length:
		var t = float(i)/length
		phase += TAU*lerpf(settings[1],settings[2],1.0-pow(1.0-t,3.0))/RATE
		var pitch = sin(phase)*0.7+sin(phase*1.49)*0.21+sin(phase*2.0)*0.09
		noise = lerpf(noise,rng.randf_range(-1,1),0.07+0.41*(1.0-t))
		var body = lerpf(pitch,noise*1.83,settings[3])
		var envelope = minf(1.0,i/92.0)*pow(1.0-t,2.1)
		data.encode_s16(i*2,clampi(int(body*envelope*18500),-32760,32760))
	return _sample(data,false)
