extends Node

# Original procedural score and effects. The low tide motif is an eight-bar
# loop with a slow sub voice, glass harmonics and filtered wash.
const RATE = 22050
const EVENTS = {
	"click":[0.085,801.0,410.0,0.11],
	"pick":[0.17,359.0,744.0,0.09],
	"back":[0.18,541.0,195.0,0.08],
	"enter":[0.67,137.0,530.0,0.11],
	"step":[0.105,119.0,44.0,0.69],
	"fire":[0.3,1166.0,91.0,0.32],
	"hit":[0.19,214.0,46.0,0.71],
	"burst":[0.99,106.0,29.0,0.79],
	"support":[0.58,324.0,692.0,0.11],
	"ready":[0.27,367.0,550.0,0.08],
	"win":[1.15,246.0,493.0,0.045],
	"loss":[1.27,174.0,73.0,0.11],
	"enemy":[0.46,131.0,109.0,0.14],
}
var streams = {}
var voices = []
var channel = 0
var music
var amount = 0.72
var score_on = true
var quiet = false

func _ready():
	quiet = DisplayServer.get_name() == "headless"
	if quiet:
		return
	for i in 7:
		var p = AudioStreamPlayer.new()
		add_child(p)
		voices.append(p)
	for key in EVENTS:
		streams[key] = _effect(EVENTS[key])
	music = AudioStreamPlayer.new()
	add_child(music)
	music.stream = _score()
	set_mix(amount,score_on)
	music.play()

func shutdown():
	quiet = true
	for voice in voices:
		voice.stop()
		voice.stream = null
	if music:
		music.stream_paused = false
		music.stop()
		music.stream = null
	streams.clear()

func set_mix(value,enabled):
	amount = clampf(value,0.0,1.0)
	score_on = enabled
	if music:
		music.volume_db = linear_to_db(maxf(0.0001,amount*0.36)) if enabled else -80.0
		music.stream_paused = not enabled
	for p in voices:
		p.volume_db = linear_to_db(maxf(0.0001,amount*0.7))

func cue(event):
	if quiet or not streams.has(event) or amount == 0:
		return
	var p = voices[channel]
	p.stream = streams[event]
	p.volume_db = linear_to_db(maxf(0.0001,amount*(0.27 if event == "step" else 0.67)))
	p.play()
	channel = (channel+1)%voices.size()

func _sample(data,loop):
	var clip = AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = data
	if loop:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = data.size()/2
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

func _score():
	var data = PackedByteArray()
	var length = RATE*24
	data.resize(length*2)
	var rng = RandomNumberGenerator.new()
	rng.seed = 731
	var wash = 0.0
	var motif = [293.66,440.0,587.33,659.25,493.88,440.0,329.63,392.0,
		293.66,369.99,440.0,0.0,493.88,392.0,329.63,0.0]
	var bass = [73.42,55.0,65.41,49.0]
	for i in length:
		var t = float(i)/RATE
		var measure = fmod(t,6.0)
		var beat = fmod(t,1.5)
		var root = bass[int(t/6.0)]
		var note = motif[int(t/1.5)]
		var env = minf(1,measure*1.5)*minf(1,(6.0-measure)*0.9)
		var wave = (sin(TAU*measure*root)+0.4*sin(TAU*measure*root*1.503))*env
		var lead = sin(TAU*note*beat+0.4*sin(beat*8.0))*minf(1.0,beat*15)*exp(-beat*3.1)*minf(1.0,15.0*(1.5-beat))
		wash = lerpf(wash,rng.randf_range(-1,1),0.036)
		var value = (wave*0.224+lead*0.22+wash*0.18)*minf(1.0,minf(t,24.0-t)*3.0)
		data.encode_s16(i*2,int(value*26500.0))
	return _sample(data,true)
