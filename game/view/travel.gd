extends RefCounted

# The same elapsed simulation time describes distance, heading and foot
# placement. Presentation speed scales the clock, never the path or gait.
const Board = preload("res://core/board.gd")
const Steps = preload("res://view/steps.gd")
const TILE = Board.TILE
const TURN = 0.241
const BLEND = 0.16
var segments = []
var seconds = 0.0
var machine = false
var surface = []
var slip = false
var start_angle = 0.0

func build(points,silent,is_machine,angle,ground = []):
	surface = ground
	slip = silent
	machine = is_machine
	start_angle = angle
	var count = points.size()-1
	var duration = 0.262 if silent else (0.331 if machine else 0.385)
	for i in count:
		var a = points[i]
		var b = points[i+1]
		var slope = signf(b.y-a.y)
		var delta = b-a
		delta.y = 0.0
		var amount = duration * (1.72 if slope else 1.0)
		segments.append({"a":a,"b":b,"heading":delta.normalized(),"slope":slope,
			"start":seconds,"duration":amount,"index":i})
		seconds += amount
	return self

# Round bends within a fraction of a cell. Stay inside the original route
# and traverse stair edges perpendicular to the first tread.
func _position(segment,t):
	var i = segment.index
	var p = segment.a.lerp(segment.b,t)
	var heading = segment.heading
	if i>0 and t<TURN:
		var delta = segment.heading-segments[i-1].heading
		p += delta*TILE*0.25*(TURN-t)*(TURN-t)/TURN
		heading -= delta*0.5*(TURN-t)/TURN
	elif i+1<segments.size() and t>1.0-TURN:
		var delta = segments[i+1].heading-segment.heading
		p += delta*TILE*0.25*(t+TURN-1.0)*(t+TURN-1.0)/TURN
		heading += delta*0.5*(t+TURN-1.0)/TURN
	p.y = _ground(segment,t*TILE,false)
	return {"center":p,"heading":heading.normalized()}

# The deck lip is at half a tile. There are five physical treads in the
# lower cell. The body uses a ramp through their tops, boots use the steps.
static func _ground(segment,distance,exact):
	if segment.slope==0:
		return segment.a.y
	var down = (distance if segment.slope<0 else TILE-distance)-TILE*0.5
	var high = maxf(segment.b.y,segment.a.y)
	var low = minf(segment.b.y,segment.a.y)
	if exact:
		if down<0.0: return high
		var step = 1+floori(down/Steps.RUN)
		if step>=Steps.RISES: return low
		return high-step*Board.STEP/Steps.RISES+Steps.CAP
	return lerpf(high,low,clampf((down/Steps.RUN+0.5)/Steps.RISES,0.0,1.0))

static func _ease(t,first,last):
	# A parabolic start and finish keep velocity continuous at joins.
	var scale = 1.0/(1.0-BLEND*0.5*(float(first)+float(last)))
	if first and t<BLEND: return t*t*scale/(2.0*BLEND)
	if last and t>1.0-BLEND: return 1.0-(1.0-t)*(1.0-t)*scale/(2.0*BLEND)
	return (t-(BLEND*0.5 if first else 0.0))*scale

func sample(time):
	time = clampf(time,0.0,seconds)
	var seg = segments.front()
	for candidate in segments:
		if candidate.start>time: break
		seg = candidate
	var t = (time-seg.start)/seg.duration
	t = clampf(_ease(t,seg.index==0,seg.index==segments.size()-1),0.0,1.0)
	var state = _position(seg,t)
	var distance = t*TILE
	var phase = t * (3.0 if seg.slope else 1.0)
	# Blend a planted start into the stride. At both ends of a segment
	# gait is periodic, including the shorter strides on the staircase.
	state.phase = phase*TAU
	state.cadence = seg.index*6.0+phase*2.0
	state.footfall = "steel" if seg.slope else "step"
	if not seg.slope and surface and surface[seg.index+int(t>=0.5)]=="rubble":
		state.footfall = "grit"
	state.amount = smoothstep(0.0,0.18,minf(seg.index+t,segments.size()-seg.index-t))
	var heading = state.heading
	var yaw = atan2(-heading.x,-heading.z)
	state.angle = lerp_angle(start_angle,yaw,smoothstep(0.0,0.19,seg.index+t))
	state.slope = seg.slope * smoothstep(0.0,0.17,minf(t,1.0-t))
	state.feet = []
	var stairs = seg.slope!=0.0
	for side in [-1,1]:
		var foot = _foot(seg,side,phase,distance,stairs)
		foot.y -= state.center.y
		state.feet.append(foot)
	return state

static func _landing(seg,distance):
	if not seg.slope: return distance
	# Centre a contact on a tread or safely behind the lip. An ankle
	# exactly on an edge may toggle floors due to coordinate precision.
	var down = (distance if seg.slope<0 else TILE-distance)-TILE*0.5
	var count = Steps.RISES-1
	if down < -Steps.RUN or down>=Steps.RUN*count: return distance
	down = (floorf(down/Steps.RUN+0.00001)+0.5)*Steps.RUN if down>0.001 else -Steps.RUN*0.5
	return TILE*0.5+down*signf(-seg.slope)

static func _foot(seg,side,phase,distance,stairs):
	# During contact the boot drifts backwards relative to the torso at
	# exactly the speed of the root. In world space the contact is fixed.
	var span = TILE/(3.0 if stairs else 1.0)
	var hold = 0.47 if stairs else 0.295
	var peak = 0.217
	var part = fposmod(phase+(0.5 if side<0 else 0.0)+hold*0.5,1.0)
	var raw = distance-(part-hold*0.5)*span
	var front = _landing(seg,raw)
	var z = distance-front
	var height = _ground(seg,front,true)
	var lift = 0.0
	if part>hold:
		var swing = (part-hold)/(1.0-hold)
		var next = _landing(seg,raw+span)
		var next_height = _ground(seg,next,true)
		var rise = absf(next_height-height)
		var progress = smoothstep(0.0,1.0,swing)
		z = distance-lerpf(front,next,progress)
		lift = sin(PI*swing)
		height = lerpf(height,next_height,progress)
		if stairs:
			# A boundary may be adjacent to a flat stride. Both poses meet
			# at the same swing apex at the cell centre.
			var edge = minf(distance,TILE-distance)
			var blend = smoothstep(0.0,0.165,edge)
			peak += 0.071*blend*smoothstep(0.0,0.54,rise)
			height = lerpf(seg.a.y if distance<TILE*0.5 else seg.b.y,height,blend)
			z = lerpf(0.0,z,blend)
		height += peak*lift
	return Vector3(lift,height,z)
