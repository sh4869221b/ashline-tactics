extends RefCounted

# Rigid suit components are modelled in metres. Negative Z is the front.
const G = preload("res://view/geometry.gd")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const SEAL = "171f25"
const COAT = "313d42"
const CLOTH = "293237"
const BINDING = "565e57"
const EDGE = "78827c"
const ALLOY = "9ba29e"
const PALE = "d6d1bd"
const SIGNAL = "e4993a"

static func hood(g,role,paint,tone):
	var shell = paint.lightened(0.17)
	var visor = G.tone("1a4655",0.122)
	var trim = tone.darkened(0.21)
	var band = G.tone("4c534e",0.54)
	# Flexible inner hood and a separate rubber gasket behind the glass.
	g.lathe(Vector3.ZERO,[[-0.022,0.078,0.08,-0.013],[0.018,0.094,0.106,-0.027],
		[0.092,0.116,0.131,-0.008],[0.18,0.118,0.127],[0.23,0.086,0.099]],CLOTH,24)
	g.lathe(Vector3.ZERO,[[0.035,0.089,0.104,-0.037],[0.061,0.114,0.143,-0.02],
		[0.095,0.126,0.151,-0.016],[0.153,0.132,0.161,-0.011],
		[0.186,0.125,0.149,-0.011]],SEAL,32)
	g.lathe(Vector3.ZERO,[[0.066,0.112,0.144,-0.021],[0.077,0.121,0.154,-0.018],
		[0.105,0.129,0.162,-0.016],[0.148,0.134,0.165,-0.013],
		[0.174,0.131,0.165,-0.013],[0.182,0.127,0.163,-0.012]],visor,40)
	g.lathe(Vector3.ZERO,[[0.055,0.109,0.148,-0.019],[0.064,0.119,0.151,-0.018],
		[0.071,0.118,0.153,-0.017]],G.tone(SEAL,0.32),32)
	# Staggered helmet shell with a raised crown and broad brow seal.
	g.lathe(Vector3.ZERO,[[0.166,0.139,0.171,-0.006],[0.191,0.144,0.174,-0.007],
		[0.211,0.143,0.168],[0.241,0.132,0.157,0.006],[0.266,0.112,0.138,0.009],
		[0.287,0.078,0.097,0.013],[0.298,0.034,0.055,0.014]],G.tone(shell,0.52),32)
	g.lathe(Vector3.ZERO,[[0.157,0.142,0.175,-0.01],[0.166,0.149,0.187,-0.013],
		[0.178,0.147,0.185,-0.013],[0.184,0.143,0.175,-0.009]],G.tone(SEAL,0.45),32)
	g.lathe(Vector3.ZERO,[[0.181,0.146,0.178,-0.008],[0.187,0.148,0.183,-0.009],
		[0.198,0.145,0.176,-0.006]],G.tone(shell,0.38),32)
	g.lathe(Vector3.ZERO,[[0.199,0.144,0.176,-0.005],[0.208,0.145,0.173,-0.003]],trim,32)
	for side in [-1,1]:
		# Profiled crown seams, service rails, chin webbing and ear seals.
		var s = float(side)
		var seam = PackedVector3Array([Vector3(0.087*s,0.201,-0.145),
			Vector3(0.08*s,0.244,-0.119),Vector3(0.069*s,0.269,-0.088),
			Vector3(0.051*s,0.292,-0.043),Vector3(0.051*s,0.297,0.017),
			Vector3(0.057*s,0.288,0.087),Vector3(0.068*s,0.261,0.128),Vector3(0.078*s,0.218,0.144)])
		g.tube(seam,0.0054,band,6)
		g.tube(PackedVector3Array([Vector3(0.102*s,0.215,-0.114),Vector3(0.137*s,0.215,-0.058),
			Vector3(0.143*s,0.214,-0.003),Vector3(0.131*s,0.208,0.079)]),0.0076,COAT,7)
		var p = Vector3(0.116*s,0.114,0.008)
		var outside = Basis(Y,-PI*0.5*s)
		g.pipe(p,p+X*0.032*s,0.069,0.064,SEAL,18)
		g.pipe(p+X*0.028*s,p+X*0.052*s,0.062,0.056,G.tone(shell,0.54),18)
		g.pipe(p+X*0.047*s,p+X*0.055*s,0.046,0.042,COAT,16)
		g.pipe(p+X*0.054*s,p+X*0.06*s,0.032,0.029,G.tone(EDGE,0.29),16)
		g.panel(p+X*0.061*s,Vector3(0.047,0.032,0.007),G.tone(SEAL,0.4),0.007,0.0015,outside)
		for i in 3:
			g.box(p+X*0.065*s+Y*(0.007*(i-1)),Vector3(0.0015,0.0035,0.024),trim)
		g.beam(Vector3(0.136*s,0.102,-0.015),Vector3(0.088*s,0.018,-0.128),0.019,0.04,band)
		g.beam(Vector3(0.126*s,0.076,0.036),Vector3(0.079*s,-0.017,-0.048),0.023,0.025,SEAL)
		g.panel(Vector3(0.106*s,0.054,-0.101),Vector3(0.045,0.042,0.017),G.tone(EDGE,0.44),0.007,0.002,Basis(Y,-s*0.88))
		g.rivet(Vector3(0.114*s,0.055,-0.107),0.007,SEAL,Basis(Y,-s*0.88))
		var socket = Vector3(0.063*s,0.026,-0.153)
		var out = Vector3(0.53*s,-0.16,-0.83)
		g.pipe(socket-out*0.031,socket,0.038,0.034,SEAL,14)
		g.pipe(socket,socket+out*0.014,0.033,0.034,G.tone(EDGE,0.42),14)
		g.pipe(socket+out*0.014,socket+out*0.017,0.027,0.026,CLOTH,14)
		for i in range(6):
			var radial = Vector3(0.83*cos(i*PI/3),sin(i*PI/3),0.53*s*cos(i*PI/3))
			var slot = socket+out*0.018+radial*0.016
			g.pipe(slot,slot+out*0.002,0.0055,0.005,SEAL,6)
	# Raised central filter, separate rim, slatted inlet and a worn ID tab.
	var jaw = Vector3(0,0.027,-0.153)
	var slope = Basis(X,-0.23)
	g.panel(jaw,Vector3(0.117,0.086,0.05),COAT,0.023,0.006,slope)
	g.panel(jaw-Z*0.021,Vector3(0.101,0.078,0.025),G.tone(shell,0.46),0.018,0.004,slope)
	g.panel(jaw-Z*0.033,Vector3(0.083,0.049,0.008),SEAL,0.01,0.002,slope)
	for i in range(-2,3):
		var line = jaw+slope*(Y*i*0.0084-Z*0.038)
		g.box(line,Vector3(0.073-absf(i)*0.007,0.0038,0.002),EDGE,slope)
	g.box(Vector3(0,0.057,-0.184),Vector3(0.035,0.004,0.003),SIGNAL,slope)
	# Offset lamp mount with concentric metal and glass parts.
	var lamp = Vector3(-0.026,0.222,-0.166)
	g.panel(lamp,Vector3(0.099,0.072,0.042),SEAL,0.014,0.004)
	g.panel(lamp-Z*0.019,Vector3(0.088,0.059,0.029),G.tone(COAT,0.44),0.011,0.003)
	g.pipe(lamp-Z*0.025,lamp-Z*0.045,0.031,0.027,SEAL,20)
	g.pipe(lamp-Z*0.043,lamp-Z*0.048,0.026,0.024,G.tone(ALLOY,0.3),20)
	g.pipe(lamp-Z*0.048,lamp-Z*0.049,0.02,0.02,SEAL,20)
	g.oval(lamp-Z*0.049,Vector3(0.016,0.016,0.006),G.tone("97bbbe",0.12),18,8)
	g.oval(lamp-Z*0.054,Vector3(0.008,0.008,0.002),G.tone("ede5bc",0.04),12,5)
	for i in 2:
		g.rivet(lamp+X*0.035*(i*2-1)-Z*0.034,0.0047,ALLOY)
	g.cable(Vector3(-0.068,0.22,-0.172),Vector3(-0.146,0.214,-0.125),Vector3(-0.146,0.131,0),0.005,SEAL)
	g.panel(Vector3(0,0.15,0.134),Vector3(0.128,0.074,0.039),paint,0.012,0.004)
	g.panel(Vector3(0,0.157,0.157),Vector3(0.095,0.021,0.01),G.tone(tone,0.04),0.006,0.001)
	if role == 2:
		g.box(Vector3(0.058,0.236,-0.148),Vector3(0.041,0.012,0.007),"3375a5",Basis(Y,-0.39))
		g.box(Vector3(0.058,0.236,-0.148),Vector3(0.012,0.041,0.007),"3375a5",Basis(Y,-0.39))

static func serial(g,p,size,number,col,rot = Basis.IDENTITY):
	# Stencilled unit digits on the hard panels.
	var digits = [119,36,93,109,46,107,123,37,127,111]
	for n in 2:
		var value = int(number/10) if n == 0 else number%10
		var offset = (n-0.5)*size*0.86
		for j in 7:
			if not (digits[value] & (1 << j)): continue
			var xy = [[0,0.5],[-0.30,0.25],[0.30,0.25],[0,0],[-0.30,-0.25],[0.30,-0.25],[0,-0.5]][j]
			var dims = Vector3(0.56,0.119,0.025) if j in [0,3,6] else Vector3(0.12,0.43,0.025)
			g.box(p+rot*Vector3(-xy[0]*size-offset,xy[1]*size,0),dims*size,col,rot)

static func harness(g,role,paint,tone,bulk):
	var shell = G.tone(paint,0.57)
	var worn = G.tone(paint.lightened(0.14),0.42)
	var fabric = G.tone(COAT,0.94)
	var patch = G.tone("606760",0.86)
	var plate = Vector3(0,0.392,-0.17)
	g.panel(plate,Vector3(0.315*bulk,0.243,0.054),fabric,0.052,0.007)
	g.panel(plate-Z*0.016,Vector3(0.29*bulk,0.215,0.051),shell,0.04,0.006)
	g.panel(plate+Y*0.033-Z*0.039,Vector3(0.255*bulk,0.128,0.022),worn,0.027,0.004)
	# Shoulder webbing follows the plate, from the pack to the belt.
	for side in [-1,1]:
		var s = side*bulk
		var web = [Vector3(0.148*s,0.458,0.169),Vector3(0.149*s,0.548,0.096),
			Vector3(0.144*s,0.568,0.005),Vector3(0.148*s,0.544,-0.098),
			Vector3(0.145*s,0.489,-0.174),Vector3(0.136*s,0.414,-0.202),
			Vector3(0.118*s,0.271,-0.192),Vector3(0.121*s,0.197,-0.14)]
		for i in range(1,web.size()):
			g.beam(web[i-1],web[i],0.049,0.018,patch)
			for edge in [-1,1]:
				var bias = X*edge*0.019-Z*0.009
				g.beam(web[i-1]+bias,web[i]+bias,0.0026,0.0026,BINDING)
		var buckle = Vector3(0.14*s,0.44,-0.212)
		var rot = Basis(Z,-0.13*s)
		g.panel(buckle,Vector3(0.062,0.078,0.026),SEAL,0.008,0.003,rot)
		g.panel(buckle-Z*0.012,Vector3(0.052,0.06,0.016),G.tone(EDGE,0.36),0.006,0.003,rot)
		for j in [-1,1]:
			g.box(buckle+rot*(Y*j*0.014)-Z*0.022,Vector3(0.033,0.009,0.003),CLOTH,rot)
		g.rivet(buckle-Z*0.023,0.0057,ALLOY)
		var bag = Vector3(0.13*s,0.057,-0.125)
		rot = Basis(Y,-side*0.38)
		g.panel(bag,Vector3(0.101,0.154,0.096),G.tone(BINDING,0.93),0.018,0.006,rot)
		g.panel(bag+rot*Vector3(0,0.033,-0.045),Vector3(0.106,0.077,0.035),fabric,0.012,0.003,rot)
		g.box(bag+rot*Vector3(0,-0.014,-0.057),Vector3(0.025,0.063,0.012),patch,rot)
		g.rivet(bag+rot*Vector3(0,0.006,-0.065),0.008,EDGE,rot)
		var shell_seam = PackedVector3Array([Vector3(0.198*s,0.49,-0.073),
			Vector3(0.22*s,0.408,-0.09),Vector3(0.17*s,0.355,-0.174),Vector3(0.15*s,0.273,-0.173)])
		g.tube(shell_seam,0.006,COAT,6)
		for j in range(3):
			var p = Vector3(0.068*s,0.255+j*0.035,-0.208)
			g.panel(p,Vector3(0.124*bulk,0.026,0.017),G.tone("454d4d",0.93),0.004,0.002)
			for k in range(-1,2):
				g.box(p+X*0.039*k-Z*0.009,Vector3(0.005,0.023,0.003),EDGE)
	# Two contrasting velcro panels, inspection marks and a recessed display.
	g.panel(Vector3(-0.033,0.427,-0.224),Vector3(0.131,0.069,0.027),SEAL,0.009,0.003)
	g.panel(Vector3(-0.033,0.428,-0.239),Vector3(0.115,0.051,0.008),G.tone("264148",0.32),0.005,0.0015)
	for j in 5:
		g.box(Vector3(-0.073+0.018*j,0.431,-0.244),Vector3(0.013,0.015,0.002),G.tone(tone,0.055) if j<4 else CLOTH)
	g.box(Vector3(-0.053,0.414,-0.244),Vector3(0.049,0.004,0.002),G.tone(PALE,0.21))
	g.panel(Vector3(0.068,0.425,-0.223),Vector3(0.067,0.071,0.016),COAT,0.007,0.003)
	g.panel(Vector3(0,0.37,-0.212),Vector3(0.181,0.023,0.021),SEAL,0.005,0.003)
	for j in range(13):
		g.box(Vector3(-0.076+j*0.012,0.37,-0.224),Vector3(0.005,0.011,0.002),BINDING if j%3 else PALE)
	# Sealed collar, fine ribbing and a retaining cable over the left shoulder.
	for j in range(3):
		var level = 0.535+j*0.018
		g.lathe(Vector3.ZERO,[[level,0.162,0.147],[level+0.006,0.17,0.153],[level+0.009,0.163,0.149]],COAT,32)
	g.cable(Vector3(-0.199,0.518,0.108),Vector3(-0.267,0.617,-0.148),Vector3(-0.168,0.469,-0.195),0.012,SEAL,16,8)
	g.cable(Vector3(-0.168,0.469,-0.195),Vector3(-0.204,0.217,-0.261),Vector3(-0.096,0.253,-0.217),0.009,SEAL,14,7)
	g.cable(Vector3(-0.174,0.473,-0.191),Vector3(-0.214,0.218,-0.262),Vector3(-0.098,0.239,-0.217),0.004,SIGNAL,14,6)
	g.panel(Vector3(-0.09,0.245,-0.23),Vector3(0.051,0.04,0.021),EDGE,0.007,0.002)
	g.rivet(Vector3(-0.09,0.245,-0.242),0.009,COAT)
	if role == 2:
		g.box(Vector3(0.061,0.263,-0.22),Vector3(0.053,0.014,0.006),tone)
		g.box(Vector3(0.061,0.263,-0.22),Vector3(0.014,0.053,0.006),tone)

static func shoulder_patch(g,side,start,bulk,paint,tone):
	var s = float(side)
	var angle = Basis(Y,-s*1.17)
	var shoulder = Vector3(0.102*s*bulk,-0.046,-0.041)
	var sleeve = G.tone(paint,0.51)
	var tab = tone.lerp(Color(PALE),0.16)
	g.panel(shoulder,Vector3(0.163,0.151,0.047),SEAL,0.046,0.007,angle)
	g.panel(shoulder+angle*(-Z*0.018),Vector3(0.149,0.143,0.044),sleeve,0.04,0.009,angle)
	g.panel(shoulder+angle*(-Z*0.04),Vector3(0.091,0.083,0.009),COAT,0.018,0.002,angle)
	for j in 2:
		var patch = shoulder+angle*(Y*(j*0.02-0.008)-Z*0.047)
		for sign_x in [-1,1]:
			g.beam(patch+angle*X*sign_x*0.031,patch+Y*0.013,0.008,0.008,tab)
	for j in [-1,1]:
		g.rivet(shoulder+angle*(Y*j*0.051-Z*0.041),0.006,ALLOY,angle)
	for j in [0.63,0.73,0.79]:
		g.pipe(start*j,start*(j+0.05),0.09*bulk,0.089*bulk,"475253",12)

static func gauntlet(g,side,hand,paint,tone):
	var s = float(side)
	var start = Vector3.ZERO
	var sleeve = G.tone(paint,0.51)
	for j in [0.4,0.55]:
		var p = start.lerp(hand,j)
		g.pipe(p,p+(hand-start)*0.06,0.085,0.084,BINDING,12)
	var pad = start.lerp(hand,0.48)+X*s*0.072
	g.panel(pad,Vector3(0.18,0.093,0.039),sleeve,0.027,0.004,Basis(Y,-s*1.93)*Basis(Z,s*0.37))
	var axis = (hand-start).normalized()
	g.pipe(hand-axis*0.092,hand-axis*0.071,0.072,0.074,CLOTH,14)
	g.pipe(hand-axis*0.07,hand-axis*0.055,0.068,0.067,G.tone(EDGE,0.48),14)
	# The palm, knuckle guard and curled fingertips are separate profiles.
	var wrist = hand+Z*0.012
	g.oval(wrist,Vector3(0.054,0.061,0.064),SEAL,14)
	var outer = wrist+Vector3(0.038*s,0.0,-0.018)
	g.panel(outer,Vector3(0.07,0.087,0.023),G.tone(COAT,0.88),0.018,0.005,Basis(Y,-s*1.24))
	for j in 4:
		var length = [0.069,0.082,0.078,0.067][j]
		var pos = wrist + Vector3(0.028*s,0.034-j*0.022,-length*0.72)
		var bend = pos+Vector3(-0.031*s,-0.003,-0.027)
		var end = bend+Vector3(-0.028*s,0.004,0.016)
		g.oval(pos,Vector3(0.018,0.015,0.021),COAT,9,5)
		g.pipe(pos,bend,0.014,0.013,CLOTH,8)
		g.oval(bend,Vector3.ONE*0.013,COAT,8,4)
		g.pipe(bend,end,0.013,0.0115,SEAL,8)
		g.oval(end,Vector3.ONE*0.012,SEAL,7,4)
	var thumb = wrist+Vector3(-0.036*s,0.042,-0.01)
	g.oval(thumb,Vector3(0.024,0.019,0.036),CLOTH,10,6)
	g.pipe(thumb,thumb+Vector3(-0.013*s,-0.023,-0.059),0.018,0.016,CLOTH,9)
	g.oval(thumb+Vector3(-0.013*s,-0.023,-0.059),Vector3.ONE*0.016,SEAL,8,5)
	# Wrist displays glow in the class colour. The right gauntlet has a
	# field terminal with a recessed lens that pulses during an action.
	var terminal = start.lerp(hand,0.65)+Y*0.074
	if side > 0:
		var rot = Basis(Y,0.31)
		g.panel(terminal,Vector3(0.132,0.088,0.163),COAT,0.02,0.007,rot)
		g.panel(terminal+rot*(-Z*0.075),Vector3(0.129,0.086,0.032),sleeve,0.022,0.005,rot)
		g.panel(terminal+rot*(-Z*0.093),Vector3(0.097,0.056,0.008),SEAL,0.009,0.002,rot)
		for j in 3:
			var pin = terminal+rot*(Vector3(-0.026+j*0.026,0,-0.096))
			g.pipe(pin,pin-rot.z*0.004,0.011,0.011,EDGE,10)
			g.pipe(pin-rot.z*0.004,pin-rot.z*0.005,0.008,0.008,G.tone(tone,0.038),10)
		for j in 4:
			g.box(terminal+rot*Vector3(-0.064,0,j*0.024-0.03),Vector3(0.01,0.043,0.012),EDGE,rot)
	else:
		var rot = Basis(Y,-0.34)*Basis(X,0.94)
		g.panel(terminal,Vector3(0.103,0.121,0.039),SEAL,0.011,0.004,rot)
		g.panel(terminal-rot.z*0.021,Vector3(0.087,0.1,0.007),G.tone("26434a",0.28),0.005,0.001,rot)
		for j in 4:
			g.box(terminal+rot*Vector3(-0.009,j*0.013-0.025,-0.026),Vector3(0.037+j*0.007,0.005,0.001),G.tone(tone,0.05),rot)
