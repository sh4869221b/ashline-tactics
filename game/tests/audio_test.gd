extends RefCounted

const Sound = preload("res://view/sound.gd")
const Score = preload("res://view/composer.gd")
const Travel = preload("res://view/travel.gd")
const Board = preload("res://core/board.gd")

static func run(t):
	var cancelled = Score.new()
	cancelled.cancel()
	t.verify(cancelled.render().is_empty(),"background job may be cancelled before the first bar")
	var mixer = Sound.new()
	mixer.scene(true,false,false,false)
	var field = mixer.target
	mixer.scene(true,true,false,false)
	var opponent = mixer.target
	mixer.scene(true,false,true,true)
	var crisis = mixer.target
	t.verify(crisis.y>opponent.y and opponent.y>field.y,"rhythm gains follow the phase")
	t.verify(crisis.w and not field.w,"rain is localized to its own district")
	mixer.set_mix(0.5,false,true)
	t.verify(not mixer.target.x and not mixer.target.y and mixer.target.z and mixer.target.w,"keep harbour when music is off")
	mixer.set_mix(0.5,true,false)
	t.verify(mixer.target.x and mixer.target.y and not mixer.target.z and not mixer.target.w,"keep music when harbour is off")
	mixer.scene(false,false,false,false)
	t.verify(not mixer.target.y and mixer.target.x,"calm operations room")
	var z = Vector3.BACK*Board.TILE
	var path = Travel.new().build([Vector3.ZERO,z,2*z+Vector3.UP*Board.STEP],false,false,0.0,["floor","rubble","floor"])
	t.verify(path.sample(0).footfall=="step" and path.sample(0.34).footfall=="grit","boots cross the broken wall")
	t.verify(path.sample(0.6).footfall=="steel","boots on raised deck")
	for key in Sound.EVENTS:
		var one = mixer._effect(Sound.EVENTS[key])
		t.verify(one.get_length()>0.04 and one.loop_mode==AudioStreamWAV.LOOP_DISABLED,"short cue "+key)
	var tracks = Score.new().render()
	t.verify(tracks.size()==4,"stereo music and ambience pairs")
	for i in tracks.size():
		var lane = tracks[i]
		var clip = mixer._sample(lane,true)
		var frames = lane.size()/4
		var n = [44,44,13,7][i]
		t.verify(clip.stereo and frames==n*Score.RATE and is_equal_approx(clip.get_length(),n),"stereo length")
		t.verify(clip.loop_end==frames and clip.loop_mode==AudioStreamWAV.LOOP_FORWARD,"loop ends in frames")
		var peak = 0
		var wide = 0.0
		var dc = Vector2.ZERO
		var seam = maxi(absi(lane.decode_s16(0)-lane.decode_s16(lane.size()-4)),
			absi(lane.decode_s16(2)-lane.decode_s16(lane.size()-2)))
		for j in frames:
			var l = lane.decode_s16(j*4)
			var r = lane.decode_s16(j*4+2)
			peak = maxi(peak,maxi(absi(l),absi(r)))
			wide += absi(l-r)
			dc += Vector2(l,r)
		dc /= frames
		t.verify(peak>3600 and peak<31500 and wide/frames>50,"audible signed stereo without clipping")
		t.verify(dc.length()<1.0 and seam<300,"loop boundary and mean")
		print("ASHLINE_STEM ",i," duration=",n," peak=",peak," dc=",dc," seam=",seam)
	mixer.free()
