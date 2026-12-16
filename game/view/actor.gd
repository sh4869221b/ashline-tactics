extends Node3D

const G = preload("res://view/geometry.gd")
const Data = preload("res://core/catalog.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const FABRIC = "303b41"
const LINING = "20282e"
const STRAP = "4b524f"
const BOOTS = "21272b"
const TRIM = "889294"
const BONE = "d7d9cf"
const GLASS = "102c3c"
const BLACK = "19242a"
var mat
var team = 0
var role = 0
var tone = Color.WHITE
var paint = Color.WHITE
var bulk = 1.0
var torso
var helmet
var limbs = []
var arms = []
var gait = 0.0
var motion = 0.0
var windup = 0.0
var impact = 0.0
var crouch = 0.0
var disabled = false
var at_cover = false
var clock = 0.0
var facing = 0.0
var actor_id = 0
var on_display = false

func setup(unit,material):
	mat = material
	actor_id = unit.id
	team = unit.team
	role = unit.role
	clock = float(unit.id)*4.37
	name = "Operator%d" % actor_id if team == 0 else "Machine%d" % actor_id
	torso = Node3D.new()
	add_child(torso)
	helmet = Node3D.new()
	torso.add_child(helmet)
	if team == 0:
		_operator()
	else:
		_machine()
	disabled = unit.hp <= 0
	facing = (0.12*(unit.id%4-1.5) if team == 0 else PI+0.32*sin(clock))
	rotation.y = facing
	_animate(0)
	return self

func _operator():
	tone = Color(Data.ROLES[role].tone)
	paint = [Color("526f72"),Color("756a57"),Color("aab7b3"),Color("5c6071")][role]
	bulk = [0.95,1.13,0.99,1.05][role]
	var b = bulk
	var g = G.new()
	# Flexible pressure layer and articulated waist.
	g.lathe(Vector3.ZERO,[[-0.105,0.135*b,0.107],[-0.055,0.185*b,0.13],[0.04,0.176*b,0.14],
		[0.19,0.156*b,0.12],[0.38,0.22*b,0.147,-0.01],[0.515,0.226*b,0.133,-0.015],
		[0.57,0.128,0.103]],FABRIC,18)
	for j in 3:
		g.lathe(Vector3.ZERO,[[0.075+j*0.055,0.168*b,0.14],[0.12+j*0.055,0.172*b,0.142]],"39454a",14)
	g.lathe(Vector3.ZERO,[[0.19,0.169*b,0.157,-0.01],[0.235,0.184*b,0.17,-0.008],
		[0.41,0.237*b,0.175,-0.016],[0.53,0.23*b,0.145,-0.01],[0.57,0.142*b,0.12]],paint,12)
	g.lathe(Vector3.ZERO,[[0.025,0.19*b,0.151],[0.094,0.184*b,0.148]],LINING,16)
	g.box(Vector3(0,0.06,-0.149),Vector3(0.09,0.063,0.029),G.tone(TRIM,0.33))
	g.box(Vector3(0,0.06,-0.165),Vector3(0.049,0.032,0.009),BLACK)
	g.box(Vector3(0,0.382,-0.198),Vector3(0.119,0.068,0.033),LINING)
	g.box(Vector3(0,0.385,-0.217),Vector3(0.094,0.017,0.006),G.tone(tone,0.02))
	for side in [-1,1]:
		var x = side*b
		g.beam(Vector3(0.187*x,0.532,-0.112),Vector3(0.128*x,0.257,-0.149),0.046,0.033,STRAP)
		g.beam(Vector3(0.159*x,0.53,-0.108),Vector3(0.159*x,0.529,0.124),0.057,0.055,LINING)
		g.box(Vector3(0.15*x,0.465,-0.152),Vector3(0.063,0.043,0.037),G.tone(TRIM,0.32))
		g.box(Vector3(0.152*x,0.035,-0.096),Vector3(0.107,0.147,0.098),STRAP)
		g.box(Vector3(0.152*x,0.08,-0.116),Vector3(0.116,0.058,0.083),paint)
		g.box(Vector3(0.155*x,0.066,-0.163),Vector3(0.028,0.031,0.008),LINING)
		g.box(Vector3(0.172*x,0.185,0.01),Vector3(0.03,0.072,0.137),LINING)
		for j in 3:
			g.box(Vector3(0.118*x,0.28+j*0.026,-0.17),Vector3(0.085,0.011,0.014),LINING)
	# Sealed collar and fabric neck protector.
	g.pipe(Y*0.495,Y*0.673,0.1,0.084,LINING,18)
	g.lathe(Vector3.ZERO,[[0.524,0.157,0.131],[0.56,0.168,0.149],[0.605,0.153,0.14]],
		tone.darkened(0.46) if role == 0 else FABRIC,18)
	g.pipe(Y*0.596,Y*0.611,0.134,0.133,tone.darkened(0.18),18)
	_pack(g)
	g.spawn(torso,mat,"Harness")
	_head()
	for side in [-1,1]:
		_leg(side)
		_arm(side)

func _pack(g):
	# A sealed power pack with a different profile for each field specialty.
	var w = [0.26,0.40,0.32,0.35][role]
	var depth = [0.12,0.21,0.18,0.19][role]
	var h = [0.31,0.46,0.36,0.43][role]
	g.box(Vector3(0,0.345,0.153+depth*0.35),Vector3(w,h,depth),LINING)
	g.box(Vector3(0,0.36,0.17+depth*0.48),Vector3(w*0.94,h*0.9,depth*0.91),paint)
	for side in [-1,1]:
		var x = side*w*0.405
		g.box(Vector3(x,0.36,0.17+depth),Vector3(0.029,h*0.97,0.043),STRAP)
		g.box(Vector3(x,0.43,0.2+depth),Vector3(0.031,0.057,0.011),TRIM)
		if role in [1,2]:
			g.pipe(Vector3(side*w*0.57,0.193,0.225),Vector3(side*w*0.57,0.545,0.225),0.058,0.058,paint,10)
			for y in [0.21,0.49]:
				g.pipe(Vector3(side*w*0.57,y,0.225),Vector3(side*w*0.57,y+0.026,0.225),0.064,0.064,STRAP,10)
	if role == 2:
		g.box(Vector3(0,0.368,0.18+depth),Vector3(0.055,0.162,0.012),"386791")
		g.box(Vector3(0,0.368,0.18+depth),Vector3(0.162,0.055,0.012),"386791")
	else:
		for j in 4:
			g.box(Vector3(0,0.25+j*0.027,0.18+depth),Vector3(w*0.48,0.014,0.016),BLACK)
	if role == 3:
		for side in [-1,1]:
			var p = Vector3(0.085*side,0.55,0.2)
			g.oval(p,Vector3(0.081,0.081,0.081),G.tone("594969",0.23))
			g.pipe(p-Y*0.013,p+Y*0.013,0.086,0.086,G.tone(tone,0.03))
	if role == 0:
		g.pipe(Vector3(0.114,0.425,0.22),Vector3(0.147,0.797,0.25),0.012,0.006,BLACK)
	g.box(Vector3(0,0.44,0.182+depth),Vector3(w*0.47,0.028,0.015),G.tone(tone,0.03))

func _head():
	var g = G.new()
	var trim = tone.darkened(0.26)
	# An opaque face seal, curved visor and layered rescue helmet.
	g.lathe(Vector3.ZERO,[[0.0,0.071,0.076,-0.036],[0.033,0.107,0.114,-0.018],
		[0.113,0.126,0.136,-0.014],[0.19,0.118,0.126],[0.235,0.081,0.092]],LINING,20)
	g.lathe(Vector3.ZERO,[[0.068,0.118,0.143,-0.02],[0.111,0.135,0.16,-0.017],
		[0.174,0.133,0.165,-0.013],[0.199,0.125,0.147,-0.01]],G.tone(GLASS,0.21),24)
	g.lathe(Vector3.ZERO,[[0.162,0.151,0.162],[0.202,0.151,0.167],
		[0.246,0.137,0.153,0.009],[0.278,0.104,0.117,0.013],
		[0.297,0.047,0.057,0.017]],paint.lightened(0.12),20)
	g.lathe(Vector3.ZERO,[[0.159,0.154,0.174,-0.009],[0.176,0.158,0.19,-0.014],
		[0.19,0.151,0.175,-0.01]],STRAP,20)
	g.lathe(Vector3.ZERO,[[0.198,0.153,0.174],[0.213,0.151,0.17]],trim,20)
	g.box(Vector3(0,0.207,-0.179),Vector3(0.096,0.057,0.045),BLACK)
	g.box(Vector3(0,0.209,-0.203),Vector3(0.077,0.03,0.009),G.tone("e4ede1",0.035))
	g.box(Vector3(0,0.041,-0.131),Vector3(0.115,0.076,0.058),STRAP,Basis(X,-0.32))
	for i in 3:
		g.box(Vector3(0,0.033+i*0.014,-0.164),Vector3(0.086,0.006,0.009),BLACK)
	for side in [-1,1]:
		var p = Vector3(0.125*side,0.13,0.014)
		g.pipe(p,p+X*0.047*side,0.072,0.062,LINING,14)
		g.pipe(p+X*0.046*side,p+X*0.06*side,0.048,0.043,paint,14)
		g.box(Vector3(side*0.187,0.134,0.012),Vector3(0.011,0.024,0.063),G.tone(tone,0.04))
		g.beam(Vector3(0.11*side,0.105,0.008),Vector3(0.087*side,0.025,-0.111),0.025,0.034,STRAP)
		g.box(Vector3(0.08*side,0.115,-0.15),Vector3(0.056,0.014,0.009),G.tone(tone,0.06),Basis(Y,-0.52*side))
	if role == 0:
		g.box(Vector3(0,0.165,0.16),Vector3(0.112,0.039,0.021),G.tone(tone,0.03))
	g.spawn(helmet,mat,"Visor")
	helmet.position = Vector3(0,0.592,-0.055)

func _leg(side):
	var hip = Node3D.new()
	add_child(hip)
	hip.position = Vector3(0.108*side,0.881,side*0.077)
	var knee = Node3D.new()
	hip.add_child(knee)
	knee.position = Vector3(0.052*side,-0.409,-0.065)
	limbs.append([hip,knee,side])
	var g = G.new()
	var thigh = knee.position
	g.pipe(Vector3.ZERO,thigh,0.117*bulk,0.087,FABRIC,13)
	for f in [0.44,0.74]:
		g.pipe(thigh*f,thigh*(f+0.081),0.111*bulk,0.108*bulk,STRAP,12)
	g.box(thigh*0.54+X*0.081*side,Vector3(0.081,0.184,0.161),paint.darkened(0.11),Basis(Z,0.11*side))
	g.box(thigh*0.5+X*0.126*side,Vector3(0.02,0.043,0.143),STRAP)
	g.spawn(hip,mat,"Trouser")
	g = G.new()
	var ankle = Vector3(0.03*side,-0.358,0.076)
	g.pipe(Vector3.ZERO,ankle,0.088,0.069,FABRIC,12)
	g.oval(Vector3(0,-0.022,-0.061),Vector3(0.101,0.112,0.079),paint,10)
	g.box(Vector3(0,-0.166,-0.048),Vector3(0.132,0.179,0.074),paint.darkened(0.13),Basis(X,-0.15))
	g.pipe(ankle*0.7,ankle*0.81,0.084,0.082,STRAP)
	g.oval(ankle+Vector3(0,-0.042,-0.049),Vector3(0.096,0.088,0.164),BOOTS)
	g.box(ankle+Vector3(0,-0.083,-0.046),Vector3(0.176,0.056,0.302),BLACK)
	g.box(ankle+Vector3(0,-0.04,-0.151),Vector3(0.169,0.065,0.099),LINING)
	g.spawn(knee,mat,"Shin")

func _arm(side):
	var shoulder = Node3D.new()
	torso.add_child(shoulder)
	shoulder.position = Vector3(0.245*bulk*side,0.454,-0.018)
	arms.append([shoulder,side])
	var g = G.new()
	var elbow = Vector3(0.069*side,-0.255,0.029)
	var hand = Vector3(-0.072*side,-0.361,-0.26)
	g.pipe(Vector3.ZERO,elbow,0.094*bulk,0.082,FABRIC,12)
	g.oval(Vector3(0.022*side,-0.033,0),Vector3(0.117*bulk,0.128*bulk,0.144*bulk),paint,14)
	g.pipe(elbow*0.46,elbow*0.59,0.106*bulk,0.1*bulk,tone,14)
	g.oval(elbow,Vector3(0.086,0.09,0.095),LINING,12)
	g.pipe(elbow,hand,0.088,0.062,FABRIC,12)
	g.pipe(elbow.lerp(hand,0.23),elbow.lerp(hand,0.77),0.09,0.078,paint,12)
	g.pipe(elbow.lerp(hand,0.76),elbow.lerp(hand,0.88),0.078,0.073,LINING,12)
	g.oval(hand,Vector3(0.069,0.084,0.094),BOOTS,12)
	if side > 0:
		var p = elbow.lerp(hand,0.68)+Y*0.071
		g.box(p,Vector3(0.16,0.107,0.21),STRAP,Basis(Y,0.29))
		g.pipe(p-Z*0.064,p-Z*0.151,0.077,0.072,G.tone(TRIM,0.24),14)
		g.pipe(p-Z*0.151,p-Z*0.159,0.06,0.06,G.tone(tone,0.01),14)
	else:
		g.box(elbow.lerp(hand,0.63)+Y*0.075,Vector3(0.101,0.03,0.124),G.tone(tone,0.04))
	g.spawn(shoulder,mat,"Sleeve")

func _machine():
	var g = G.new()
	tone = Color("ff6245")
	paint = [Color("8b5645"),Color("b66a42"),Color("665758"),Color("ac513d")][role]
	bulk = [0.76,0.68,0.95,1.11][role]
	var shine = G.tone(tone,0.035)
	g.lathe(Vector3.ZERO,[[-0.29,0.27,0.28],[-0.23,0.376,0.39],[0.13,0.405,0.47],
		[0.185,0.34,0.42]],G.tone("31353a",0.35),12)
	g.lathe(Vector3.ZERO,[[0.175,0.343,0.422],[0.213,0.349,0.411]],shine,12)
	g.lathe(Vector3.ZERO,[[0.209,0.389,0.45],[0.315,0.35,0.39],[0.383,0.218,0.31]],paint,12)
	for i in 6:
		g.box(Vector3(0,0.386,-0.1+0.054*i),Vector3(0.274,0.018,0.026),BLACK)
	for side in [-1,1]:
		var x = 0.394*side
		g.box(Vector3(x,0.013,0.058),Vector3(0.17,0.295,0.627),paint,Basis(Z,0.16*side))
		g.box(Vector3(x,0.018,-0.27),Vector3(0.115,0.189,0.023),BLACK)
		g.box(Vector3(x,0.045,-0.29),Vector3(0.071,0.064,0.025),shine)
		if role >= 2:
			g.pipe(Vector3(x,0.2,0.18),Vector3(x,0.64,0.21),0.115,0.086,IRON_COLOR,12)
			g.pipe(Vector3(x,0.64,0.21),Vector3(x,0.684,0.215),0.081,0.081,shine,12)
			for j in 4:
				g.box(Vector3(side*0.49,0.174-j*0.072,0.023),Vector3(0.12,0.041,0.493),paint)
	if role == 3:
		for i in 8:
			var vec = Vector3(cos(TAU*i/8),0,sin(TAU*i/8))
			g.pipe(vec*0.21+Y*0.31,vec*0.41+Y*0.71,0.04,0.034,TRIM,7)
			g.oval(vec*0.41+Y*0.71,Vector3.ONE*0.066,shine,8)
	g.spawn(torso,mat,"Shell")
	g = G.new()
	g.oval(Vector3.ZERO,Vector3(0.264,0.26,0.203),G.tone("242930",0.24),16)
	g.pipe(-Z*0.11,-Z*0.217,0.186,0.138,paint,18)
	g.pipe(-Z*0.214,-Z*0.24,0.131,0.12,BLACK,18)
	g.oval(-Z*0.232,Vector3(0.096,0.096,0.061),shine,16)
	g.oval(-Z*0.28,Vector3(0.057,0.057,0.021),G.tone("ffd9a2",0.02),12)
	g.spawn(helmet,mat,"Sensor")
	helmet.position = Vector3(0,0.037,-0.407)
	torso.scale = Vector3.ONE*bulk
	var count = 6 if role >= 2 else 4
	for i in count:
		var leg = Node3D.new()
		add_child(leg)
		var ang = TAU*(i+0.5)/count
		leg.rotation.y = ang
		leg.scale = Vector3.ONE*bulk
		g = G.new()
		var a = Vector3(0.21,0.021,0)
		var b = Vector3(0.635,0.176,0)
		var ankle = Vector3(0.864,-0.704,0.015)
		g.pipe(a,b,0.127,0.093,BLACK,10)
		g.beam(a+Y*0.09,b+Y*0.09,0.142,0.158,paint)
		g.oval(b,Vector3.ONE*0.116,G.tone(TRIM,0.35),10)
		g.pipe(b,ankle,0.092,0.048,BLACK,9)
		g.pipe(b.lerp(ankle,0.13),b.lerp(ankle,0.62),0.103,0.078,paint,8)
		g.pipe(b.lerp(ankle,0.28),b.lerp(ankle,0.352),0.105,0.099,OFFWHITE_COLOR,8)
		g.box(ankle,Vector3(0.198,0.109,0.134),BLACK)
		g.spawn(leg,mat,"Strut")
		limbs.append([leg,ang,1 if i%2 else -1])

const IRON_COLOR = "404448"
const OFFWHITE_COLOR = "d3c7b1"

func look_at_world(target):
	var delta = target - position
	if delta.length_squared() > 0.02:
		facing = atan2(-delta.x,-delta.z)

func _process(delta):
	_animate(delta)

func _animate(dt):
	clock += dt
	gait += dt*12.0*motion
	rotation.y = lerp_angle(rotation.y,facing,minf(1.0,dt*17.0))
	windup = move_toward(windup,0.0,dt*1.9)
	impact = move_toward(impact,0.0,dt*4.5)
	if disabled:
		rotation.x = lerpf(rotation.x,-1.24,minf(1.0,dt*8.0))
		scale = scale.lerp(Vector3.ONE*0.57,minf(1.0,dt*6.0))
		return
	rotation.x = 0
	scale = Vector3.ONE
	var breath = sin(clock*2.1)*0.008
	if team == 0:
		var step = sin(gait)*motion
		crouch = move_toward(crouch,1.0 if at_cover and motion < 0.1 and windup < 0.2 else 0.0,dt*4)
		torso.position.y = 0.884+breath+absf(step)*0.046-0.265*crouch
		torso.rotation = Vector3(-0.09 - motion*0.17 - 0.28*crouch + impact*0.3,step*0.079,impact*0.16)
		torso.position.z = crouch*0.12
		helmet.rotation = Vector3(0.105+crouch*0.25,sin(clock*0.83)*0.087,0)
		for l in limbs:
			var hip = l[0]
			var knee = l[1]
			var side = l[2]
			hip.position.y = torso.position.y-0.003
			hip.position.z = side*0.077+0.12*crouch
			hip.rotation.x = step*side*0.61 + 0.79*crouch + 0.07
			knee.rotation.x = -maxf(0.0,cos(gait)*side)*motion*0.73-crouch*1.46-0.09
		for arm in arms:
			arm[0].rotation.x = -step*arm[1]*0.5+windup*(1.02 if arm[1] > 0 else 0.36)+0.16
			arm[0].rotation.z = arm[1]*(0.065+motion*0.085)
	else:
		torso.position.y = 0.765*bulk+breath-0.035*absf(sin(gait))*motion
		torso.rotation.x = motion*-0.093+impact*0.27
		helmet.rotation.y = sin(clock*1.45)*0.32*(1.0-windup)
		for l in limbs:
			l[0].position.y = 0.753*bulk+maxf(0.0,sin(gait)*l[2])*0.149*motion
			l[0].rotation.y = l[1]+cos(gait)*0.16*l[2]*motion
