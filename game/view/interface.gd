extends Control

const Data = preload("res://core/catalog.gd")
const Board = preload("res://core/board.gd")
const JP = preload("res://art/HarborUI.ttf")
const HEAD = preload("res://art/BarlowCondensed-Bold.ttf")
const CREST = preload("res://art/crest.svg")
const WHITE = Color("f1f2e9")
const GOLD = Color("ffb560")
const MINT = Color("79e7cf")
const DIM = Color("9eb1b6")
const SOFT = Color("c4d3d5")
const RED = Color("ff876e")
const WAVE = Color("ff8fc4")
const BLACK = Color("081318")
const INK = Color("0c1b22")
const PANEL = Color("10242c")
const EDGE = Color("34505a")
const FADE = Color("08151bec")
const SHADE = Color("071216a0")
const ACTIONS = ["move","pulse","charge","skill","watch","brace","interact"]
const KEYS = ["M","F","B","R","O","V","C"]
const HINTS = [
	"移動先を選ぶ。高地に上ると移動力を 1 追加消費。", "敵機を選んで命中率・遮蔽・射線を確認。",
	"中心を含む 3 × 3 の障害物と壁を破壊。味方を巻き込むことがあります。", "",
	"残りの行動点を使い、移動してくる敵に反応。", "次の自軍フェーズまで回避 ＋23。残り行動点を消費。",
	"端末や記録筒と同じマス、または上下左右の隣で操作。"
]
const DIFFICULTY = ["探索","標準","過酷"]
var app
var boxes = []
var blockers = []
var mouse = Vector2(-100,-100)
var screen_w = 1600.0
var screen_h = 900.0
var margin_x = 0.0
var margin_y = 0.0
var tooltip = ""
var ticker = 0.0
var card_rects = {}
var drawn_page = ""
var drawn_modal = ""

func install(controller):
	app = controller
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	queue_redraw()
	return self

func _process(dt):
	ticker += dt
	queue_redraw()

func _draw():
	if not app or not app.world:
		return
	drawn_page = app.page
	drawn_modal = app.modal
	boxes.clear()
	blockers.clear()
	card_rects.clear()
	tooltip = ""
	screen_w = size.x
	screen_h = size.y
	margin_x = (screen_w-1600.0)*0.5
	margin_y = (screen_h-900.0)*0.5
	match app.page:
		"title": _title()
		"base": _base()
		"battle","result":
			_board()
			if app.page == "result":
				_result()
			else:
				_hud()
	if app.modal:
		boxes.clear()
		blockers.clear()
		_modal()
	if app.pad.enabled:
		_pad_help()
	if app.toast and app.toast_time > 0:
		var w = clampf(JP.get_string_size(app.toast,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+70,300,1100)
		var y = (176.0 if app.practice else 116.0) if app.page == "battle" else screen_h-78
		_rect((screen_w-w)*0.5,y,w,46,INK)
		_rect((screen_w-w)*0.5,y,4,46,GOLD)
		_txt(app.toast,(screen_w-w)*0.5,y+8,18,WHITE,w,1)

func _pad_help():
	var pad = app.pad
	var focus = pad.highlight(app)
	if focus.has_area():
		_outline(focus.position.x,focus.position.y,focus.size.x,focus.size.y,MINT,3.0)
	elif app.page=="battle" and not app.modal and pad.cursor>=0 and not app.busy:
		var at = app.world.screen(pad.cursor)
		if Rect2(Vector2.ZERO,size).has_point(at):
			_diamond(at,13,MINT,false)
	var tactical = app.page=="battle" and not app.modal and not pad.menu_mode
	var y = screen_h-(154 if tactical else 36)
	var label = "十字：マス　 A：決定　 B：取消　 X/Y：行動　 LB/RB：隊員　 メニュー：休止　 ビュー：操作欄" if tactical else "十字：選択　 A：決定　 B：戻る"
	if app.page=="battle" and pad.menu_mode and not app.modal:
		label += "　 ビュー：マスへ戻る"
	_rect(screen_w*0.5-390,y,780,32,FADE)
	_txt(label,screen_w*0.5-380,y+4,17,MINT,760,1)

func _rect(x,y,w,h,color):
	draw_rect(Rect2(x,y,w,h),color)

func _outline(x,y,w,h,color,line = 1.0):
	draw_rect(Rect2(x,y,w,h),color,false,line,true)

func _line(a,b,color,width = 1.5):
	draw_line(a,b,color,width,true)

func _txt(value,x,y,pt = 18,col = WHITE,w = -1.0,align = 0,font = JP):
	var text_value = str(value)
	var fs = int(pt)
	if w > 0:
		while fs > 12 and font.get_string_size(text_value,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x > w-1:
			fs -= 1
	draw_string(font,Vector2(x,y+font.get_ascent(fs)),text_value,align,w,fs,col)

func _en(value,x,y,pt = 18,col = DIM,w = -1.0,align = 0):
	_txt(value,x,y,pt,col,w,align,HEAD)

func _para(value,x,y,w,pt = 18,col = SOFT,line_height = 29):
	# Keep punctuation with the preceding character and avoid splitting values.
	var lines = []
	var line = ""
	var rest = str(value)
	while not rest.is_empty():
		var ch = rest[0]
		rest = rest.substr(1)
		if ch == "\n":
			lines.append(line)
			line = ""
			continue
		var wrap = JP.get_string_size(line+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x > w-pt*0.4
		if wrap and not ch in "、。！？）」』】":
			var carry = ""
			while line.length() > 1 and (line[-1] in "（「『【−＋" or (line[-1].is_valid_int() and ch.is_valid_int())):
				carry = line[-1]+carry
				line = line.left(-1)
			lines.append(line.strip_edges())
			line = carry
		line += ch
	lines.append(line.strip_edges())
	for i in lines.size():
		_txt(lines[i],x,y,pt,col,w+pt*0.65)
		if i != lines.size()-1:
			y += line_height
	return y+line_height

func _hit(key,x,y,w,h,tip = "",enabled = true):
	var rect = Rect2(x,y,w,h)
	var hover = rect.has_point(mouse)
	if enabled:
		boxes.append([key,rect])
	blockers.append(rect)
	if hover and tip != "":
		tooltip = tip
	return hover and enabled

func key_at(pos):
	for i in range(boxes.size()-1,-1,-1):
		if boxes[i][1].has_point(pos):
			return boxes[i][0]
	return ""

func blocked(pos):
	for rect in blockers:
		if rect.has_point(pos):
			return true
	return false

func center_of(key):
	for item in boxes:
		if item[0] == key:
			return item[1].get_center()
	return Vector2(-1,-1)

func _button(key,label,x,y,w,h,primary = false,enabled = true,tip = "",pt = 19):
	var hover = _hit(key,x,y,w,h,tip,enabled)
	var bg = (GOLD.lightened(0.13) if hover else GOLD) if primary else (EDGE if hover else PANEL)
	if not enabled:
		bg = Color("18282d")
	_rect(x,y,w,h,bg)
	if not primary and enabled:
		_outline(x+0.5,y+0.5,w-1,h-1,MINT if hover else EDGE)
	var col = (BLACK if primary else WHITE) if enabled else Color("72858c")
	_txt(label,x+8,y+(h-JP.get_height(pt))*0.5,pt,col,w-16,1)

func _logo(x,y,s):
	var box = Rect2(x,y,s,s)
	draw_texture_rect(CREST,box,false)

func _diamond(center,r,tint,fill = false):
	var pts = PackedVector2Array([center+Vector2(0,-r),center+Vector2(r,0),
		center+Vector2(0,r),center+Vector2(-r,0),center+Vector2(0,-r)])
	if fill:
		draw_colored_polygon(pts,tint)
	else:
		draw_polyline(pts,tint,2.0,true)

func _role(role,point,r,col):
	var x = point.x
	var y = point.y
	match role:
		0:
			for dy in [-0.32,0.32]:
				draw_polyline(PackedVector2Array([Vector2(x-r*0.8,y+r*(dy+0.31)),Vector2(x,y+r*(dy-0.21)),Vector2(x+r*0.8,y+r*(dy+0.31))]),col,maxf(2,r*0.23),true)
		1:
			_shield(point,r,col,true)
		2:
			_rect(x-r*0.23,y-r*0.82,r*0.46,r*1.64,col)
			_rect(x-r*0.82,y-r*0.23,r*1.64,r*0.46,col)
		3:
			_diamond(point,r,col)
			_diamond(point,r*0.36,col,true)
			_line(point+Vector2(-1.2*r,0),point+Vector2(-0.7*r,0),col,2)
			_line(point+Vector2(0.7*r,0),point+Vector2(1.2*r,0),col,2)

func _shield(pos,r,col,solid):
	var pts = PackedVector2Array()
	for q in [Vector2(0,-1),Vector2(0.77,-0.71),Vector2(0.66,0.36),Vector2(0,1),Vector2(-0.66,0.36),Vector2(-0.77,-0.71)]:
		pts.append(pos+r*q)
	if solid:
		draw_colored_polygon(pts,col)
	else:
		draw_colored_polygon(PackedVector2Array([pts[0],pts[1],pts[2],pts[3]]),col)
	pts.append(pts[0])
	draw_polyline(pts,col,2,true)

func _bar(x,y,w,h,current,maximum,col):
	_rect(x,y,w,h,Color("34434a"))
	_rect(x,y,w*clampf(float(current)/maxi(1,maximum),0,1),h,col)

func _shade(left,right,opacity):
	var a = Color(BLACK,opacity)
	var b = Color(BLACK,0.0)
	draw_polygon(PackedVector2Array([Vector2(left,0),Vector2(right,0),Vector2(right,screen_h),Vector2(left,screen_h)]),PackedColorArray([a,b,b,a]))

func _title():
	var x = margin_x+97
	var y = margin_y
	_rect(0,0,screen_w,screen_h,Color("06213224"))
	_shade(0,x+952,0.99)
	_rect(0,0,screen_w,8,GOLD)
	_logo(x,y+74,60)
	_en("PORT SERVICE   /   DISTRICT  07",x+79,y+79,23,WHITE)
	_txt("沿岸復旧局　   第七班",x+79,y+105,15,MINT)
	_en("ASHLINE",x-8,y+157,178,WHITE)
	_rect(x+4,y+353,59,4,GOLD)
	_txt("灰　潮　線",x+82,y+331,33,WHITE)
	_txt("夜明けまでに、水門を取り戻せ。",x+3,y+395,20,SOFT)
	var options = [["new","新しい作戦","NEW CAMPAIGN"],["drill","基本演習","TRAINING"],["profiles","作戦記録　%02d" % (app.prefs.profile+1),"SAVE SLOTS"],["guide","遊び方","FIELD MANUAL"],["settings","設定","SETTINGS"],["quit","終了","QUIT"]]
	if not app.saved.is_empty():
		var op = app.saved.campaign.stage
		var turn = app.saved.battle.get("round",0)
		var where = "OP. %02d" % (op+1)
		where += "   /   TURN %02d" % turn if turn else ("   /   COMPLETE" if app.saved.campaign.completed else "   /   BASE")
		options.push_front(["resume","続きから",where])
	for i in options.size():
		var yy = y+450+i*54
		var item = options[i]
		var hover = _hit(item[0],x,yy,435,50)
		var hot = i==0
		_rect(x,yy,435,50,(GOLD.lightened(0.13) if hover else GOLD) if hot else (EDGE if hover else FADE))
		if not hot:
			_rect(x,yy,3,50,MINT if hover else EDGE)
		_txt(item[1],x+20,yy+8,22,BLACK if hot else WHITE)
		_en(item[2],x+230,yy+14,17,INK if hot else DIM,180,2)
	_en("ASHLINE    /    "+ProjectSettings.get_setting("application/config/version")+"     •     LINUX    x86_64",x,screen_h-61,16,DIM)
	_rect(screen_w-342,screen_h-97,290,59,FADE)
	_rect(screen_w-342,screen_h-97,4,59,MINT)
	_en("01    /    WAKE    •    RUNNER",screen_w-319,screen_h-88,20,WHITE)
	_txt("ミナト　　先導士",screen_w-318,screen_h-64,14,SOFT)

func _base():
	var c = app.campaign
	var op = Data.OPS[c.stage]
	var x = margin_x+45
	var y = margin_y
	var dx = margin_x+648
	_rect(0,0,screen_w,screen_h,Color("06131abe"))
	_rect(0,0,screen_w,y+104,INK)
	_logo(x,y+22,58)
	_txt("作戦卓",x+80,y+17,29)
	_en("SQUAD OPERATIONS",x+81,y+59,17,MINT)
	for i in Data.OPS.size():
		var px = x+367+i*115
		var active = c.stage == i
		var col = GOLD if active else (MINT if c.completed or i < c.stage else EDGE)
		if i > 0:
			_line(Vector2(px-96,y+51),Vector2(px-19,y+51),col,2)
		_diamond(Vector2(px,y+51),12 if active else 7,col,active or i<c.stage)
		_en("%02d" % (i+1),px-16,y+68,15,col,32,1)
	_button("guide","遊び方",x+1143,y+29,111,45)
	_button("settings","設定",x+1265,y+29,102,45)
	_button("home","タイトル",x+1378,y+29,125,45)
	_rect(x,y+133,570,605,FADE)
	_rect(x,y+133,570,4,GOLD)
	_en("OP. %02d   /   %s" % [c.stage+1,op.tag],x+29,y+155,25,GOLD)
	_txt(op.place,x+297,y+160,16,DIM,244,2)
	_txt(op.name,x+27,y+199,40)
	_para(op.brief,x+29,y+266,492,19,SOFT,32)
	_rect(x+29,y+404,510,1,EDGE)
	_en("PRIMARY OBJECTIVE",x+29,y+430,18,MINT)
	_para(op.order,x+29,y+457,510,22,WHITE,35)
	_txt("行動期限　%d ターン" % (op.limit + (3 if c.difficulty == 0 else 0)),x+29,y+541,17,DIM)
	_txt("難易度　"+DIFFICULTY[c.difficulty],x+288,y+541,17,DIM,250,2)
	_rect(x+24,y+592,522,115,PANEL)
	_rect(x+24,y+592,4,115,MINT)
	_para(op.tip,x+45,y+604,480,17,SOFT,28)
	if c.completed:
		_button("prev_op","＜　前の任務",x,y+766,177,56)
		_button("next_op","次の任務　＞",x+188,y+766,177,56)
		_txt("再出撃　%d 回" % c.contracts,x+378,y+779,18,GOLD)
		_txt("全任務完了。育成を引き継いで好きな地区へ。",x,y+842,16,SOFT)
	else:
		_txt("出撃枠、控えの順に選び、交代ボタンで入れ替え。",x,y+769,17,SOFT,570)
		_txt("自動保存　　昇進は任務間に選択できます。",x,y+815,16,DIM)
	_en("DEPLOYED     /     04",dx,y+128,21,MINT)
	_txt("出撃班",dx+171,y+130,17,SOFT)
	_en("RESERVE     /     04",dx,y+277,20,DIM)
	_txt("控え",dx+171,y+278,16,DIM)
	var reserves = []
	for i in c.roster.size():
		if i not in c.squad:
			reserves.append(i)
	for row in 2:
		var list = c.squad if row==0 else reserves
		for j in 4:
			var id = list[j]
			var member = c.roster[id]
			var spec = Data.stats(member)
			var xx = dx+j*228
			var yy = y+164+row*146
			var color = Color(spec.tone)
			var chosen = app.member == id
			var hover = _hit("person_"+str(id),xx,yy,216,100)
			_rect(xx,yy,216,100,EDGE if hover else PANEL if row==0 else FADE)
			_outline(xx+1,yy+1,214,98,color if chosen else EDGE,2 if chosen else 1)
			_rect(xx,yy,4,100,color if row==0 else EDGE)
			_role(member.role,Vector2(xx+32,yy+34),17,color)
			_txt(member.name,xx+59,yy+13,21)
			_en(Data.CALLS[id],xx+58,yy+44,16,DIM)
			_txt(spec.name,xx+16,yy+68,15,color)
			_txt(Data.GRADES[member.perks.size()],xx+84,yy+68,15,SOFT,116,2)
			if Data.ready_for_promotion(member):
				_txt("昇進",xx+162,yy+14,16,GOLD)
			elif member.recover:
				_txt("負傷",xx+162,yy+14,16,RED)
			if row==0 and j == app.slot:
				_rect(xx+7,yy+94,202,3,GOLD)
	var m = c.roster[app.member]
	var info = Data.stats(m,c.difficulty)
	var accent = Color(info.tone)
	var rank = m.perks.size()
	_rect(dx,y+428,900,310,FADE)
	_rect(dx,y+428,900,3,accent)
	_role(m.role,Vector2(dx+48,y+478),23,accent)
	_txt(m.name + "　／　" + info.name,dx+90,y+447,24)
	_en(Data.CALLS[m.id]+"      •      "+info.tag,dx+90,y+481,18,accent)
	_txt("%d XP" % m.xp,dx+393,y+451,20,WHITE,110,2)
	var eligible = Data.ready_for_promotion(m)
	var next = "あと %d XP" % (Data.XP[rank]-m.xp) if rank < Data.XP.size() else "最終階級"
	_txt("昇進可能" if eligible else next,dx+360,y+484,14,GOLD if eligible else DIM,143,2)
	_bar(dx+524,y+466,160,7,m.xp,Data.XP[rank] if rank<3 else m.xp,accent)
	if app.member not in c.squad:
		_button("swap",c.roster[c.squad[app.slot]].name+"と交代",dx+702,y+453,175,47,true,true,"",17)
	else:
		_txt("出撃枠   %02d" % (app.slot+1),dx+713,y+461,18,GOLD,156,2)
	var stats_line = "耐久 %d　　移動 %d　　射程 %d　　基礎命中 %d%%　　威力 %d　　任務 %d　　撃破 %d" % [info.start_hp,info.pace,info.range,info.aim,info.power,m.missions,m.kills]
	_txt(stats_line,dx+24,y+520,17,SOFT,854)
	_button("growth","能力一覧  T",dx+702,y+551,175,39,false,true,"",16)
	if Data.ready_for_promotion(m):
		_txt("昇進先を選択　　"+Data.GRADES[rank+1]+"　／　一度だけ選択可能",dx+23,y+561,17,GOLD)
		for j in 2:
			var perk = Data.PERKS[m.role][rank][j]
			var xx = dx+22+j*435
			var hover = _hit("promote_"+str(j),xx,y+597,420,119)
			_rect(xx,y+597,420,119,EDGE if hover else PANEL)
			_outline(xx,y+597,420,119,GOLD if hover else EDGE)
			_txt(perk[0],xx+17,y+605,20,GOLD)
			_para(perk[1],xx+17,y+640,390,16,WHITE,25)
	else:
		_txt(info.skill,dx+24,y+567,21,accent)
		_txt("再使用　%d ターン" % info.cool,dx+203,y+572,16,DIM)
		_para(Data.skill_description(m),dx+24,y+607,844,17,WHITE,27)
		var letters = []
		for i in rank:
			letters.append(Data.PERKS[m.role][i][m.perks[i]][0])
		var skills = "習得　" + "　 /　".join(letters) if rank else info.guide
		if m.recover:
			skills = "負傷　次の任務のみ耐久 −2。控えでも回復。"
		_txt(skills,dx+24,y+681,17,RED if m.recover else DIM,842)
	var ready = 0
	for id in c.squad:
		ready += int(Data.ready_for_promotion(c.roster[id]))
	_txt("昇進可能な出撃隊員　%d 人" % ready if ready else "出撃準備完了",dx,y+791,20,GOLD if ready else MINT)
	_button("deploy","任務に出撃　　→",dx+504,y+766,396,78,true,true,"",25)

func _profile_panel(x,y,w):
	_txt("記録を選択すると、以後はその枠に自動保存されます。",x+40,y+113,18,SOFT,w-80)
	for i in app.profile_list.size():
		var info = app.profile_list[i]
		var current = app.prefs.profile==i
		var row = y+162+139*i
		var color = GOLD if current else MINT
		_rect(x+40,row,w-80,124,Color("1b3339") if current else PANEL)
		_rect(x+40,row,4,124,color if (current or info.valid) else EDGE)
		_en("0%d" % (i+1),x+60,row+35,36,color if current or info.valid else DIM,62)
		_rect(x+119,row+20,1,84,EDGE)
		var left = x+144
		var width = w-380
		if info.valid:
			var op = Data.OPS[info.stage]
			var state = "全任務完了" if info.completed else "作戦卓"
			if info.turn:
				state = "第 %d ターン" % info.turn
			_txt("%02d　%s" % [info.stage+1,op.name],left,row+10,22,WHITE,width)
			_txt("%s　／　%s　／　成功 %d 回" % [state,DIFFICULTY[info.level],info.sorties],left,row+50,16,MINT,width)
			_txt("昇進回数　"+info.team if not info.notice else info.notice,left,row+82,15,DIM if not info.notice else GOLD,width)
		elif info.present:
			_txt("読み込めない記録",left,row+20,21,RED,width)
			_txt("上書きの前に保存ファイルをご確認ください。",left,row+62,16,SOFT,width)
		else:
			_txt("空きの記録",left,row+19,22,SOFT,width)
			_txt("新しい作戦を始められます。",left,row+62,16,DIM,width)
		var copy = not info.present and not app.saved.is_empty() and not current
		_button("record_"+str(i),"選択中" if current else "この枠を選択",x+w-220,row+(12 if copy else 36),160,47,false,not current,"",16)
		if copy:
			_button("copy_"+str(i),"ここに複製",x+w-220,row+66,160,46,true,true,"",16)
	_txt("複製するとコピー先が選択されます。元の記録は変わりません。",x+41,y+594,16,DIM,w-82)

func _modal():
	_rect(0,0,screen_w,screen_h,Color("03090ed9"))
	if app.modal in ["trained","drill_over"]:
		app.practice.summary(self,app)
		return
	if app.modal=="growth":
		preload("res://view/dossier.gd").draw(self,app)
		return
	if app.modal=="guide":
		app.manual.draw(self,app)
		return
	var w = 848 if app.modal=="profiles" else 704
	var h = {"promote":420,"profiles":651,"settings":746,"new":530,"pause":530}.get(app.modal,340)
	var x = (screen_w-w)*0.5
	var y = (screen_h-h)*0.5
	_rect(x,y,w,h,INK)
	_rect(x,y,w,4,GOLD)
	_outline(x,y,w,h,EDGE)
	var label = {"profiles":"作戦記録","replace":"記録 %02d　上書きの確認" % (app.prefs.profile+1),"new":"新しい作戦","settings":"設定","pause":"一時停止",
		"promote":"昇進の確認","end":"自軍フェーズを終了","leave":"作戦を中断","quit":"ゲームを終了",
		"repeat":"任務をやり直す","charge":"味方が範囲内にいます","deploy":"昇進を保留して出撃"}.get(app.modal,"確認")
	_txt(label,x+39,y+27,30)
	_button("close","戻る　Esc",x+w-165,y+24,131,48,false,true,"",16)
	_rect(x+39,y+94,w-78,1,EDGE)
	match app.modal:
		"profiles":
			_profile_panel(x,y,w)
		"new":
			_txt("記録 %02d　　難易度を選択" % (app.prefs.profile+1),x+39,y+119,20,MINT)
			var used = app.archive.present()
			_txt("使用中の記録です。現在の進行を残すには別の記録を選択してください。" if used else "作戦の進行はこの端末に自動保存されます。",x+39,y+158,17,GOLD if used else SOFT,w-80)
			for j in 3:
				var row = y+213+j*91
				var hover = _hit("difficulty_"+str(j),x+39,row,w-78,77)
				_rect(x+39,row,w-78,77,EDGE if hover else PANEL)
				_rect(x+39,row,4,77,GOLD if j==1 else MINT)
				_txt(DIFFICULTY[j],x+61,row+19,23)
				_txt(["耐久と制限時間に余裕。初めての作戦向け。","通常の防衛網。地形を活かして攻略。","強化された警備機。熟練者向け。"][j],x+176,row+24,17,SOFT,w-237)
		"settings":
			var opt = app.prefs
			var labels = ["音量　%d%%" % roundi(opt.volume*100),"音楽","波と雨の音","演出速度","行動にカメラを追従","影の描画","雨と海霧","全画面"]
			var keys = ["volume","score","ambient","speed","follow","shadows","weather","window"]
			var values = ["調整","オン" if opt.score else "オフ","オン" if opt.ambient else "オフ",["標準","高速","即時"][opt.speed],"オン" if opt.follow else "オフ","オン" if opt.shadows else "オフ","オン" if opt.weather else "オフ","切り替え"]
			for j in keys.size():
				var yy = y+118+j*70
				_txt(labels[j],x+42,yy+10,20)
				if j == 0:
					_button("vol_down","−",x+425,yy,112,48)
					_button("vol_up","＋",x+552,yy,112,48)
				else:
					_button(keys[j],values[j],x+425,yy,239,48)
			_txt("表示モード　F11　　／　　設定は自動保存",x+42,y+h-56,15,DIM)
		"pause":
			var options = [["close","作戦に戻る"],["settings","設定"],["repeat","この任務をやり直す"],["leave","保存してタイトルへ"]]
			if app.practice:
				options = [["close","演習に戻る"],["settings","設定"],["practice_restart","基本演習を最初から"],["drill_exit","演習を終了してタイトルへ"]]
			for j in 4:
				var item = options[j]
				_button(item[0],item[1],x+40,y+120+j*94,w-80,71,j==0)
		_:
			var warning = {"promote":"選択を確定します。習得後は変更できません。","end":"まだ行動できる隊員がいます。残りの AP を放棄して警備機の行動に移ります。","leave":"現在の進行を保存してタイトル画面に戻ります。","quit":"ゲームを終了します。","repeat":"現在の戦況を破棄し、同じ班で任務の最初から再開します。","charge":"この範囲には味方も含まれます。味方にもダメージを与えます。","deploy":"昇進できる隊員が残っています。能力の選択は次の任務後にも行えます。"}
			var detail = warning.get(app.modal,"")
			if app.modal=="replace":
				detail = "難易度「%s」で作戦を始めます。この記録にある編成、昇進、任務の進行は失われます。上書きしますか？" % DIFFICULTY[app.pending_level]
			if app.modal=="end":
				var risk = 0
				for member in app.battle.living(0):
					risk += int(app.battle.echo_loss(member,member.pos)>0)
				if risk:
					detail = "反響波の範囲内に %d 人います。退避か防御で回避できます。このまま残り AP を放棄しますか？" % risk
			if app.modal == "promote":
				var m = app.campaign.roster[app.member]
				var perk = Data.PERKS[m.role][m.perks.size()][app.choice]
				var advanced = m.duplicate(true)
				advanced.perks.append(app.choice)
				var now = Data.stats(m,app.campaign.difficulty)
				var after = Data.stats(advanced,app.campaign.difficulty)
				var gain = "最大耐久 %d → %d　　 命中 %d → %d%%" % [now.hp,after.hp,now.aim,after.aim]
				if after.pace!=now.pace: gain += "　　 移動 %d → %d" % [now.pace,after.pace]
				detail = m.name+"　「"+perk[0]+"」　／　"+Data.GRADES[advanced.perks.size()]+"\n"+perk[1]+"\n"+gain+"\n"+detail
			_para(detail,x+40,y+117,w-80,20,SOFT,35)
			_button("close","キャンセル",x+40,y+h-95,245,59)
			_button("confirm","上書きして開始" if app.modal=="replace" else "確定",x+w-345,y+h-95,304,59,true)

func _tile(k,alpha = 0.965):
	var p = app.world.location(k) + Vector3.UP*0.06
	var r = Board.TILE*0.5*alpha
	var pts = PackedVector2Array()
	for d in [Vector3(-r,0,-r),Vector3(r,0,-r),Vector3(r,0,r),Vector3(-r,0,r)]:
		pts.append(app.world.cam.unproject_position(p+d))
	return pts

func _cell(k,tint,opacity = 0.16,width = 1.4,s = 0.96):
	if k < 0 or k >= Board.SIZE:
		return
	var poly = _tile(k,s)
	draw_colored_polygon(poly,Color(tint,opacity))
	poly.append(poly[0])
	draw_polyline(poly,tint,width,true)

func _ring(k,radius,col,width):
	var p = app.world.location(k)+Vector3.UP*0.08
	var pts = PackedVector2Array()
	for i in 37:
		var d = Vector3(cos(TAU*i/36),0,sin(TAU*i/36))*radius
		pts.append(app.world.cam.unproject_position(p+d))
	draw_polyline(pts,col,width,true)

# The panel describes the current board. Machines may reposition next turn.
# Anchored on the margin, away from the movement and confirmation controls.
func _intel(position, p):
	if p.is_empty() or position < 0 or app.busy or app.modal:
		return
	var b = app.battle
	var s = b.s
	var x = screen_w-258
	var y = 203
	var w = 232
	var focus = app.world.screen(position)
	if focus.x >= x-40 and focus.y >= y-40 and focus.y <= y+395:
		x = 203
		if app.log_open: x = 611
	if Rect2(x-6,y-6,w+12,365).has_point(mouse) and app.target < 0:
		return
	var color = MINT
	var heading = ""
	var caption = ""
	var rows = []
	if p.has("exposure"):
		var f = p.exposure
		var risk = f.reactions.size()
		var uncovered = f.cover[0]
		color = RED if risk else (GOLD if uncovered else MINT)
		heading = "移動先の遮蔽"
		caption = "敵が今の位置にいる場合"
		var arrival = p.arrival
		match arrival.kind:
			"return": rows.append(["帰還帯","到着で成功",GOLD])
			"hold": rows.append(["観測範囲","確保可",GOLD])
			"connect","collect":
				var target_name = "記録筒" if arrival.kind=="collect" else "端末 "+["A","B","C"][arrival.site]
				var verb = "回収" if arrival.kind=="collect" else "接続"
				rows.append([target_name,"C  "+verb if arrival.ready else "次手番",GOLD])
		rows.append(["こちらから狙える敵","%d 機" % f.targets.size(),WHITE])
		rows.append(["こちらを狙える敵","%d 機" % f.threats.size(),WHITE])
		rows.append(["全遮蔽","%d 機" % f.cover[2],MINT])
		rows.append(["半遮蔽","%d 機" % f.cover[1],MINT])
		rows.append(["遮蔽なし","%d 機" % uncovered,RED if uncovered else DIM])
		rows.append(["経路上の監視","%d 回" % risk,RED if risk else MINT])
		if f.echo>0:
			color = WAVE
			rows.append(["反響波による被害","−%d" % f.loss,WAVE])
		for pad in b.incoming():
			if pad.pos == position:
				rows.append(["増援地点","占領で阻止",MINT])
	elif p.has("chance"):
		var foe = s.units[p.target]
		var actor = s.units[app.active]
		heading = app.playback.unit_name(foe)
		caption = "耐久  %d / %d　　射程  %d" % [foe.hp,foe.max_hp,foe.range]
		color = GOLD if p.legal else RED
		if foe.has("echo"):
			rows.append(["反響波","解除済" if foe.mark else "次の敵手番",WAVE])
		rows.append(["行動傾向",["高所を優先","側面に回る","端末を防衛","保護中は固定"][foe.role],SOFT])
		rows.append(["基礎命中","%d%%" % actor.aim,WHITE])
		rows.append(["地形の高低差","%+d" % (10 * signi(p.high)),MINT if p.high > 0 else DIM])
		rows.append([["遮蔽なし","半遮蔽","全遮蔽"][p.cover],str(-[0,22,40][p.cover]),RED if p.cover else DIM])
		rows.append(["距離補正","−%d" % int(maxf(0.0,p.gap-4.0)*2.0),DIM])
		if foe.mark: rows.append(["共鳴","＋20",MINT])
		if foe.evade or foe.brace: rows.append(["回避","−%d" % (foe.evade+23*int(foe.brace)),RED])
		if p.legal:
			rows.append(["命中率","%d%%" % p.chance,GOLD])
			rows.append(["命中時の耐久","%d → %d" % [foe.hp,foe.hp-p.harm],RED])
		else:
			rows.append(["射線" if p.blocker >= 0 else "パルス","遮断" if p.blocker >= 0 else "不可",RED])
	elif p.has("broken") and p.legal:
		heading = "破砕後の予測"
		color = RED if p.friendly else GOLD
		caption = "範囲内の壁と資材が瓦礫に"
		rows.append(["崩壊する遮蔽","%d 箇所" % p.breaks,GOLD])
		rows.append(["新しい味方の射線","%d 本" % p.opened,MINT])
		rows.append(["敵の射線増加・改善","%d 本" % p.exposed,RED if p.exposed else DIM])
		for impact in p.casualties.slice(0,5):
			var unit = s.units[impact.id]
			rows.append([unit.name,"%d → %d" % [unit.hp,unit.hp-impact.hp],RED if unit.team==0 else WHITE])
	else:
		return
	var h = 94+rows.size()*29
	_rect(x,y,w,h,FADE)
	_rect(x,y,w,3,color)
	_txt(heading,x+15,y+13,20,color,w-30)
	_txt(caption,x+15,y+46,14,SOFT,w-30)
	_rect(x+15,y+74,w-30,1,EDGE)
	for i in rows.size():
		var line = rows[i]
		_txt(line[0],x+15,y+82+i*29,15,SOFT,133)
		_txt(line[1],x+144,y+82+i*29,16,line[2],w-158,2)
	if app.target >= 0:
		blockers.append(Rect2(x,y,w,h))

func _danger_lines(k, exposure):
	var world = app.world
	for threat in exposure.threats:
		var start = world.screen(app.battle.s.units[threat.source].pos,1.04)
		var finish = world.screen(k,0.55)
		var tint = WAVE if threat.has("echo") else [RED,GOLD,MINT][threat.cover]
		if app.target >= 0:
			draw_dashed_line(start,finish,Color(BLACK,0.76),3.5,7.0)
			draw_dashed_line(start,finish,Color(tint,0.83),1.7,7.0)
		var dot = start.lerp(finish,0.19)
		draw_circle(dot,10,INK)
		if threat.cover:
			_shield(dot,6.6,tint,threat.cover==2)
		else:
			draw_circle(dot,4.7,tint)
	for hit in exposure.reactions:
		var point = world.screen(hit.pos,0.24)
		draw_circle(point,12,BLACK)
		draw_circle(point,9,RED)
		_en("!",point.x-6,point.y-10,17,BLACK,12,1)

func _breakable(k):
	var cell = app.battle.s.cells[k]
	var height = Board.height_of(cell)
	if app.world.cover_cut and Board.strength(cell)==2:
		height *= 0.27
	var pos = app.world.screen(k,height+0.17)
	draw_circle(pos,11,BLACK)
	for side in [-1,1]:
		_line(pos+Vector2(-5,5*side),pos+Vector2(5,-5*side),GOLD,2.5)

# Lift overlapping indicators in stable unit order. Leaders connect displaced
# bars to the right model, and the hit test uses their adjusted rectangles.
func _badge(pt, bar_w, extra, occupied):
	var box = Rect2(pt.x-bar_w*0.5-3,pt.y-14-extra,bar_w+6,19+extra)
	var offset = 0.0
	for i in 8:
		var candidate = box
		candidate.position.y -= offset
		var next_offset = offset
		for other in occupied:
			if other.grow(2.0).intersects(candidate):
				next_offset = maxf(next_offset,box.end.y-other.position.y+4.0)
		if next_offset == offset: break
		offset = next_offset
	box.position.y -= offset
	occupied.append(box)
	if offset > 0.0:
		_line(Vector2(pt.x,box.end.y),pt+Vector2(0,7),Color(BLACK,0.85),2.8)
		_line(Vector2(pt.x,box.end.y),pt+Vector2(0,7),Color(SOFT,0.82),1.1)
	return box

func _echo_tiles(b):
	var world = app.world
	for source in b.echo_sources():
		var center = source.echo
		var radius = 1.45 if source.role==3 else 1.0
		var beam_from = world.screen(source.pos,1.34)
		var beam_to = world.screen(center,0.14)
		draw_dashed_line(beam_from,beam_to,Color(INK,0.9),3.35,8.0)
		draw_dashed_line(beam_from,beam_to,Color(WAVE,0.9),1.46,8.0)
		var pulse = 0.21+0.065*sin(ticker*3.4)
		for k in Board.circle(center,radius):
			if b.echo_power(source,k,b.s.cells)<=0:
				continue
			_cell(k,WAVE,pulse,1.95,0.92)
			var poly = _tile(k,0.92)
			for i in 5:
				var a = i/5.0
				var z = (i+1)/5.0
				_line(poly[0].lerp(poly[3],a),poly[0].lerp(poly[1],z),Color(WAVE,0.64),1.21)
				_line(poly[2].lerp(poly[3],a),poly[2].lerp(poly[1],z),Color(WAVE,0.64),1.21)
		_ring(center,0.46+0.09*sin(ticker*3.4),WAVE,2.2)

func _echo_notice(x,y,b):
	var sources = b.echo_sources()
	if sources.is_empty() or app.busy:
		return 0
	var count = 0
	for ally in b.living(0):
		count += int(b.echo_loss(ally,ally.pos)>0)
	var tip = "次の敵フェーズに発生。退避・全遮蔽・防御で回避。発生源に共鳴タグを付けると解除。"
	var active = _hit("echo",x,y,398,46,tip)
	_rect(x,y,398,46,EDGE if active else FADE)
	_rect(x,y,4,46,WAVE)
	draw_arc(Vector2(x+23,y+23),11.4,0,TAU,24,WAVE,1.6,true)
	draw_arc(Vector2(x+23,y+23),5.9,0,TAU,20,WAVE,1.6,true)
	_txt("反響波　危険 %d 人" % count if count else "反響波　範囲内の被害なし",x+46,y+10,16,WAVE,207)
	_txt("退避・防御  →",x+249,y+11,15,WHITE,130,2)
	return 52

func _pad_markers(b,occupied):
	for pad in b.incoming():
		var k = pad.pos
		var filled = b.occupant(k)>=0
		var tint = MINT if filled else RED
		_cell(k,tint,0.12,1.9,0.86)
		var ground = app.world.screen(k,0.13)
		var center = app.world.screen(k,1.2)
		if filled:
			_ring(k,0.74,MINT,2.4)
			continue
		if center.x < 12 or center.x > screen_w-12 or center.y<0 or center.y>screen_h:
			continue
		draw_dashed_line(ground,center,BLACK,4,6)
		draw_dashed_line(ground,center,tint,2,6)
		_diamond(center,14,BLACK,true)
		_diamond(center,14,tint)
		_en("!",center.x-8,center.y-12,18,tint,16,1)
		occupied.append(Rect2(center-Vector2(17,17),Vector2(34,34)))

func _warning(x,y,b):
	var incoming = b.incoming()
	if incoming.is_empty() or app.busy:
		return 0
	var count = 0
	for pad in incoming:
		count += int(b.occupant(pad.pos)<0)
	var tint = MINT if count==0 else RED
	var tip = "次の自軍フェーズ開始時に出現。入口のマスを占めると阻止。クリックで順に表示。"
	var active = _hit("incoming",x,y,398,46,tip)
	_rect(x,y,398,46,EDGE if active else FADE)
	_rect(x,y,4,46,tint)
	_diamond(Vector2(x+23,y+23),12,tint)
	_en("!",x+16,y+12,17,tint,14,1)
	_txt("次のターン　増援 %d 機" % count if count>0 else "増援地点を封鎖中",x+46,y+10,16,tint,222)
	_txt("位置を確認  →",x+264,y+11,15,WHITE,116,2)
	return 52

const ROUTE_BLUE = Color("74c9ff")

func _route_line():
	var c = app.course
	if c.is_empty() or app.target>=0:
		return
	var world = app.world
	var prev = world.screen(c.start,0.184)
	var now = c.next>=0
	var blocked = false
	for k in c.path:
		var p = world.screen(k,0.184)
		if c.blocked>=0 and app.battle.s.units[c.blocked].pos==k:
			blocked = true
			_cell(k,GOLD,0.25)
		var ink = GOLD if blocked else ROUTE_BLUE
		if now:
			_line(prev,p,BLACK,6.0)
			_line(prev,p,ink,3.4)
		else:
			draw_dashed_line(prev,p,BLACK,5.0,7.0)
			draw_dashed_line(prev,p,ink,2.6,7.0)
		if k==c.next:
			draw_circle(p,7.0,BLACK)
			draw_circle(p,4.6,ROUTE_BLUE)
			now = false
		prev = p
	_ring(c.goal,0.677,BLACK,5.0)
	_ring(c.goal,0.677,GOLD if blocked else ROUTE_BLUE,2.6)

func _route_panel(x,y,b):
	var c = app.course
	var line = "目標までの通路なし"
	var col = GOLD
	if not c.is_empty():
		var detail = "移動力 %d" % c.cost if c.cost else "到着済"
		col = ROUTE_BLUE
		if c.blocked>=0:
			detail = b.s.units[c.blocked].name+"が通路上"
			col = GOLD
		line = "%s  →  %s　／　%s" % [b.s.units[c.id].name,c.label,detail]
	_rect(x,y,398,45,FADE)
	blockers.append(Rect2(x,y,398,45))
	_rect(x,y,4,45,col)
	_txt(line,x+17,y+10,16,col,364)
	return 51

func _board():
	var b = app.battle
	var s = b.s
	var world = app.world
	var active = s.units[app.active]
	var ready = not app.busy and app.page == "battle" and s.phase == 0
	var moving = app.action == "move" or (app.action == "skill" and active.role == 0)
	if ready and app.grid and moving and active.ap > 0:
		var r = b.routes(active.id,app.action)
		for k in r.cost:
			var poly = _tile(k,0.99)
			draw_colored_polygon(poly,Color("45e1c414"))
			for i in 4:
				var p = Board.point(k)+Board.NEIGHBORS[i]
				var neighbor = Board.at(p.x,p.y)
				var edge = not r.cost.has(neighbor)
				_line(poly[i],poly[(i+1)%4],Color("8decd9bc") if edge else Color("8decd92b"),2.0 if edge else 0.8)
	if s.mode == "hold":
		for k in Board.circle(s.sites[0],2):
			if Board.walkable(s.cells[k]):
				_cell(k,Color(GOLD,0.48),0.10,1.1)
	for k in s.return_zone:
		_cell(k,Color(MINT,0.74),0.15)
	if ready:
		_route_line()
		_echo_tiles(b)
	for i in s.sites.size():
		if i in s.done or s.carrier >= 0:
			continue
		var k = s.sites[i]
		var p = world.screen(k,world.markers[i].height+0.56)
		_ring(k,0.92,GOLD,2.4)
		var color = DIM if s.mode == "relay" and s.progress != i else GOLD
		_diamond(p,18,BLACK,true)
		_diamond(p,18,color)
		_en(["A","B","C"][i],p.x-12,p.y-13,21,color,24,1)
	var value = app.prediction
	var cell = app.target if app.target >= 0 else app.hovered
	if ready:
		_ring(active.pos,0.847+0.061*sin(ticker*4.0),GOLD,3.0)
		if not value.is_empty():
			var color = MINT if value.legal else RED
			if app.action == "charge":
				for k in value.get("cells",[]):
					_cell(k,Color(RED,0.82),0.28,1.8)
				for k in value.get("broken",[]):
					_breakable(k)
			elif app.action == "skill" and active.role != 0 and value.legal:
				for k in value.cells:
					_cell(k,Color(MINT,0.63),0.16,1.3)
			if value.has("path"):
				var trail = PackedVector2Array([world.screen(active.pos,0.1)])
				for k in value.path:
					trail.append(world.screen(k,0.12))
				if trail.size() > 1:
					draw_polyline(trail,Color(BLACK,0.58),6.0,true)
					draw_polyline(trail,GOLD,2.8,true)
					for vertex in trail:
						draw_circle(vertex,3.3,GOLD)
				_danger_lines(cell,value.exposure)
				_cover_edges(cell)
			if value.has("chance") and value.get("target",-1) >= 0:
				var start = world.screen(active.pos,1.23)
				var end = world.screen(value.pos,1.23)
				var block = value.get("blocker",-1)
				if block >= 0:
					end = world.screen(block,1.64)
					_cell(block,RED)
				draw_dashed_line(start,end,BLACK,4.0,10.0)
				draw_dashed_line(start,end,color,2.3,10.0)
			if cell >= 0 and cell != active.pos:
				_cell(cell,GOLD if app.target>=0 else color,0.18,2.5)
		if moving and cell >= 0 and not Board.walkable(s.cells[cell]):
			var grade = Board.strength(s.cells[cell])
			if grade:
				var at = world.screen(cell,Board.height_of(s.cells[cell])+0.25)
				draw_circle(at,18,INK)
				_shield(at,11,MINT,grade==2)
	var occupied = []
	if ready:
		_pad_markers(b,occupied)
	if ready and value.has("path"):
		occupied.append(Rect2(world.screen(cell)-Vector2(35,37),Vector2(70,65)))
	for unit in app.playback.visible_units(b):
		# A newly announced reinforcement has no rig until its arrival event.
		var option = app.aim.get(unit.id,{}) if ready else {}
		if (unit.hp <= 0 and not option.get("revive",false)) or not world.rigs.has(unit.id):
			continue
		var head = 0.84 if unit.hp==0 else (2.18 if unit.team==0 else 1.75)
		var pt = world.cam.unproject_position(world.rigs[unit.id].position+Vector3.UP*head)
		if pt.x < -40 or pt.x > screen_w+40 or pt.y<0 or pt.y>screen_h:
			continue
		var mine = unit.team == 0
		var selected = mine and unit.id == app.active
		var highlight = cell == unit.pos and ready
		var color = (GOLD if selected else MINT) if mine else RED
		var bar_w = 60.0 if not selected else 68.0
		var status = ""
		if unit.watch: status = "監視"
		if unit.brace: status = "防御"
		if unit.mark: status = "共鳴"
		if s.carrier == unit.id: status = "記録筒"
		if b.protected_core(unit): status = "保護膜"
		if unit.has("echo"): status = "解除" if unit.mark else "反響波"
		var estimate = ""
		if option.has("chance"):
			estimate = "%d%%" % option.chance
		elif option.has("restored"):
			estimate = "復帰" if option.revive else "＋%d" % option.restored
		elif option.has("tagged"):
			estimate = "波解除" if option.interrupted else "標識"
		var extra = (23.0 if status else 0.0)+(23.0 if estimate else 0.0)
		var rect = _badge(pt,bar_w,extra,occupied)
		var xx = rect.position.x+3
		var yy = rect.end.y-19
		card_rects[unit.id] = rect
		_rect(xx-3,yy,bar_w+6,19,Color("061119eb"))
		if selected or highlight:
			_outline(xx-3,yy,bar_w+6,19,color,1.4)
		_bar(xx,yy+4,bar_w,5,unit.hp,unit.max_hp,color)
		if unit.max_hp <= 15:
			for j in range(1,unit.max_hp):
				_rect(xx+bar_w*j/unit.max_hp,yy+4,1,5,INK)
		if mine:
			for j in 2:
				_rect(xx+j*14,yy+12,11,3,WHITE if unit.ap>j else EDGE)
			_role(unit.role,Vector2(xx+bar_w-6,yy+13),4.4,color)
		else:
			_rect(xx,yy+12,bar_w*0.24,3,color)
		if unit.shield > 0:
			_rect(xx+28,yy+12,bar_w*0.25,3,Color("83caff"))
		if status:
			_rect(xx-2,yy-23,bar_w+4,22,INK)
			_txt(status,xx,yy-22,13,GOLD,bar_w,1)
		if estimate:
			var edge = GOLD if highlight else MINT
			_rect(xx-2,rect.position.y,bar_w+4,22,edge)
			_txt(estimate,xx,rect.position.y,14,INK,bar_w,1)
	if ready and app.practice:
		app.practice.marker(self,app)
	if app.float_label != "" and app.float_pos >= 0:
		var where = world.screen(app.float_pos,2.68)
		_rect(where.x-75,where.y-22,150,39,BLACK)
		_txt(app.float_label,where.x-72,where.y-20,21,app.float_color,144,1)

func _cover_edges(k):
	if k < 0:
		return
	var c = app.battle.s.cells
	for n in Board.NEIGHBORS:
		var q = Board.point(k)+n
		var next = Board.at(q.x,q.y)
		if next < 0:
			continue
		var strength = Board.edge_grade(c,k,next)
		if strength > 0:
			var p = app.world.location(k)+Vector3(n.x,0,n.y)*0.85+Vector3.UP*0.41
			var pt = app.world.cam.unproject_position(p)
			draw_circle(pt,13,INK)
			_shield(pt,8.5,MINT,strength==2)

func _hud():
	var b = app.battle
	var s = b.s
	var op = Data.OPS[s.stage]
	var field_units = app.playback.visible_units(b)
	var u = field_units[app.active]
	var mine = s.phase == 0
	var x = 26
	var top = 26
	var right = screen_w-26
	var y = screen_h-117
	var dx = margin_x
	_rect(x,top,398,106,FADE)
	blockers.append(Rect2(x,top,398,106))
	_rect(x,top,4,106,GOLD)
	_en("OP. %02d    /    %s" % [s.stage+1,op.tag],x+21,top+13,18,GOLD)
	_txt(op.name,x+20,top+38,22,WHITE)
	_txt(b.goal(),x+20,top+73,16,MINT,351)
	var tip = "目標経路 N　青は地形と現在位置から計算した経路。敵の反応や次の移動は含みません。"
	_button("route","目標経路  N",x+249,top+31,130,42,app.route_on,mine and not app.busy,tip,16)
	var extra = _warning(x,top+114,b) if mine else 0
	if mine:
		extra += _echo_notice(x,top+114+extra,b)
		if app.route_on and not app.busy:
			extra += _route_panel(x,top+114+extra,b)
	if app.log_open:
		var row = top+114+extra
		var lines = mini(s.feed.size(),7)
		var log_x = x+176
		_rect(log_x,row,398,lines*27+16,FADE)
		blockers.append(Rect2(log_x,row,398,lines*27+16))
		for i in lines:
			_txt(s.feed[-1-i],log_x+17,row+8+27*i,15,WHITE if i==0 else DIM,362)
	_rect(right-323,top,323,101,FADE)
	blockers.append(Rect2(right-323,top,323,101))
	var color = MINT if mine else RED
	_rect(right-4,top,4,101,color)
	_en("TURN",right-301,top+15,17,DIM)
	_en("%02d" % mini(s.round,s.limit),right-301,top+31,44,WHITE)
	_en("/  %02d" % s.limit,right-248,top+51,21,DIM)
	_txt("自軍フェーズ" if mine else "警備機が行動中",right-212,top+12,15,color,188,1)
	_button("end","ターン終了" if mine else "処理中",right-199,top+41,179,44,true,mine and not app.busy,"残り AP を放棄して敵フェーズへ。Space キーでも実行。",17)
	for i in 4:
		var unit = field_units[i]
		var yy = screen_h*0.5-148+i*77
		var col = Color(Data.ROLES[unit.role].tone)
		var pick = i == app.active
		var hot = _hit("unit_"+str(i),x,yy,161,68,"隊員を選択。もう一度選択するとカメラが追従。",unit.hp>0 and not app.busy)
		_rect(x,yy,161,68,EDGE if hot else FADE)
		_rect(x,yy,4,68,GOLD if pick else col)
		if pick:
			_outline(x,yy,161,68,GOLD,1.5)
		_en(str(i+1),x+13,yy+10,17,GOLD if pick else DIM)
		_role(unit.role,Vector2(x+41,yy+21),10,col)
		_txt(unit.name,x+60,yy+7,17,WHITE if unit.hp>0 else RED)
		_bar(x+15,yy+38,89,5,unit.hp,unit.max_hp,col)
		if mine and unit.hp>0 and not app.busy:
			var risk = b.echo_loss(unit,unit.pos)
			if risk>0:
				_rect(x+15+89.0*(unit.hp-risk)/unit.max_hp,yy+37,89.0*risk/unit.max_hp,7,WAVE)
				_txt("−%d" % risk,x+111,yy+8,16,WAVE,36,2)
		for j in 2:
			_rect(x+16+24*j,yy+51,19,5,GOLD if unit.ap>j else EDGE)
		_en("%d/%d" % [unit.hp,unit.max_hp],x+104,yy+33,15,WHITE,44,2)
		if unit.shield:
			_en("+%d" % unit.shield,x+77,yy+47,14,MINT)
	_button("pause","Esc",right-74,top+113,74,41)
	_button("guide","F1",right-156,top+113,71,41)
	_button("cut","壁  X",right-262,top+113,94,41,app.world.cover_cut)
	_button("inspect","観察  F3",right-372,top+113,98,41,false,true,"観察モード　ドラッグで回転、ホイールで拡縮。F3 または Esc で戻る。",16)
	_rect(0,y,screen_w,117,Color("09171ef7"))
	blockers.append(Rect2(0,y,screen_w,117))
	_rect(0,y,screen_w,2,EDGE)
	_role(u.role,Vector2(dx+61,y+50),23,Color(Data.ROLES[u.role].tone))
	_txt(u.name,dx+104,y+17,25,WHITE)
	_txt(Data.ROLES[u.role].name,dx+104,y+55,17,SOFT)
	_en("%d AP" % u.ap,dx+213,y+22,24,GOLD)
	_txt("高低  %d" % s.cells[u.pos].level,dx+211,y+56,14,DIM)
	for j in ACTIONS.size():
		var action = ACTIONS[j]
		var xx = dx+310+j*179
		var status = b.available(u.id,action)
		var hint = Data.skill_description(u) if action == "skill" else HINTS[j]
		var enabled = status == "" and not app.busy
		var hover = _hit("act_"+action,xx,y+17,166,80,status if status else hint,enabled)
		var on = app.action == action and enabled
		_rect(xx,y+17,166,80,Color("244847") if on else (EDGE if hover else PANEL))
		if on:
			_rect(xx,y+17,166,3,MINT)
			_outline(xx,y+17,166,80,MINT)
		var col = (MINT if on else WHITE) if enabled else Color("73888d")
		_en(KEYS[j],xx+15,y+25,17,col)
		var cost = "1 AP"
		if action == "charge": cost = "× %d" % u.charges
		elif action == "skill":
			if u.cool: cost = "%d T" % u.cool
			elif u.role == 0: cost = "0 AP"
		elif action in ["watch","brace"]: cost = "ALL"
		_en(cost,xx+63,y+25,17,GOLD if enabled else DIM,88,2)
		_txt(b.action_name(u,action),xx+14,y+50,21,col,139)
	if not app.busy:
		var pos = app.target if app.target >= 0 else app.hovered
		_intel(pos,app.prediction)
		_forecast(y)
		if app.practice: app.practice.panel(self,app)
	else:
		var stream = app.playback
		var px = screen_w*0.5-273
		var tint = MINT if stream.friendly else RED
		if stream.headline:
			_rect(px,28,546,78,FADE)
			_rect(px,28,4,78,tint)
			_txt(stream.headline,px+21,36,20,tint,339)
			_txt(stream.detail,px+21,69,16,WHITE,339)
			_button("skip","演出省略  Space",px+371,44,158,45,false,not stream.skipped,"",15)

func _forecast(y):
	var w = screen_w
	var b = app.battle
	var u = b.s.units[app.active]
	var p = app.prediction
	var k = app.target if app.target >= 0 else app.hovered
	var selected = app.target >= 0
	var text = ""
	var col = WHITE
	var action = app.action
	if tooltip:
		text = tooltip
	elif app.busy:
		text = "処理中"
	elif not p.is_empty() and k >= 0:
		if action == "move" and not Board.walkable(b.s.cells[k]):
			var cell = b.s.cells[k]
			text = Board.NAMES[cell.kind]+"　／　"+["通行不可","半遮蔽　−22","全遮蔽　−40"][Board.strength(cell)]
		elif not p.legal:
			text = p.reason
			col = RED
		elif p.has("path"):
			var risk = p.exposure
			var raised = b.s.cells[k].level-b.s.cells[u.pos].level
			text = "移動力 %d　 高低差 %+d　 %d AP" % [p.effort,raised,p.cost]
			if not risk.reactions.is_empty():
				text += "　　経路上で監視に %d 回反応" % risk.reactions.size()
				col = RED
			elif risk.threats.is_empty():
				text += "　　現在の敵射線なし"
				col = MINT
			else:
				text += "　　射程内 %d 機　 遮蔽有効 %d 機" % [risk.threats.size(),risk.cover[1]+risk.cover[2]]
				col = GOLD if risk.cover[0] else MINT
			if p.arrival.kind=="return":
				text = "帰還帯に到着で任務成功　　"+text
			if risk.loss>0:
				text += "　 反響波 −%d" % risk.loss
				col = WAVE
			for pad in b.incoming():
				if pad.pos==k:
					text += "　 増援を阻止"
		elif action == "pulse" or p.has("chance"):
			var foe = b.s.units[p.target]
			text = "%s  耐久 %d　／　%s　／　命中 %d%%　　威力 %d" % [foe.name,foe.hp,["露出","半遮蔽","全遮蔽"][p.cover],p.chance,p.damage]
			col = GOLD
		elif action == "charge":
			text = "破砕球　 威力 %d　 敵 %d 機　 破壊 %d 箇所" % [p.damage,p.hits,p.breaks]
			if p.friendly:
				text += "　　味方を巻き込みます"
				col = RED
		elif p.get("echo_blocked",0)>0:
			text = "防御で反響波の被害 −%d を無効化　　回避 ＋23" % p.echo_blocked
			col = MINT
		elif p.has("restored"):
			text = "%s　%s ＋%d" % [b.s.units[p.target].name,"復帰" if p.revive else "耐久",p.restored]
			if p.added: text += "　障壁 ＋%d" % p.added
			if p.secondary: text += "　周囲の回復計 ＋%d" % p.secondary
			col = MINT
		elif p.has("shield"):
			var count = b.living(0).filter(func(ally): return ally.pos in p.cells).size()
			text = "防護ドーム　　範囲内の味方 %d 人　　障壁 %d" % [count,p.shield]
			col = MINT
		elif p.has("tagged"):
			text = "共鳴タグ　%d 機　%d ターン　命中 ＋20　威力 ＋1" % [p.tagged,Data.tag_turns(u)]
			if p.interrupted:
				text += "　反響波 %d 件解除" % p.interrupted
				col = MINT
		elif action == "skill":
			text = Data.skill_description(u)
		else:
			text = HINTS[ACTIONS.find(action)]
	elif u.ap == 0:
		text = "行動終了　　Tab で隊員変更　／　Space でターン終了"
	elif action == "move":
		text = "左クリック　移動先・敵を選択　　 Tab　隊員変更　　 Q / E　回転　　 ホイール　拡縮"
	elif action == "skill":
		text = Data.skill_description(u)
	else:
		text = HINTS[ACTIONS.find(action)]
	var x = w*0.5-431
	_rect(x,y-65,862,51,FADE)
	blockers.append(Rect2(x,y-65,862,51))
	if selected:
		_txt(text,x+18,y-54,17,col,634)
		var cancel = app.practice and app.practice.checking(app)
		_button("execute","取消  Esc" if cancel else "実行  Enter",x+677,y-59,172,39,true,true,"",17)
	else:
		_txt(text,x+14,y-54,17,col,834,1)
	if app.aim:
		var idx = app.aim.keys().find(p.get("target",-1))+1 if selected else 0
		var tx = x+870
		var tone = GOLD if idx else MINT
		_rect(tx,y-65,276,51,FADE)
		_button("aim_prev","←",tx+5,y-59,52,39,false,true,"前の対象",20)
		_button("aim_next","→",tx+219,y-59,52,39,false,true,"次の対象",20)
		var note = "対象　%d / %d" % [idx,app.aim.size()] if idx else "対象　%d 件" % app.aim.size()
		_txt(note,tx+58,y-64,16,tone,160,1)
		_txt("Esc で取消" if idx else "左右キーで選択",tx+58,y-42,14,SOFT,160,1)
		blockers.append(Rect2(tx,y-65,276,51))
	elif selected:
		_rect(x+870,y-65,226,51,FADE)
		_txt("右クリックで取消",x+882,y-54,17,SOFT,202,1)
	if b.site_near(u)>=0:
		_rect(24,y-64,230,48,FADE)
		_txt("C　"+b.action_name(u,"interact")+"できます",38,y-54,17,MINT)

func _result():
	var s = app.battle.s
	var win = s.result == "win"
	var op = Data.OPS[s.stage]
	var x = (screen_w-1010)*0.5
	var y = (screen_h-666)*0.5
	_rect(0,0,screen_w,screen_h,Color("030a10bc"))
	_rect(x,y,1010,666,FADE)
	_rect(x,y,1010,4,MINT if win else RED)
	_en("AFTER ACTION     /     OP. %02d    %s" % [s.stage+1,op.tag],x+49,y+40,24,DIM)
	_txt("任務完了" if win else "作戦失敗",x+46,y+81,42,MINT if win else RED)
	_txt(s.reason,x+431,y+100,19,SOFT,530,2)
	_para(op.report if win else "未完了の任務で経験は増減しません。作戦卓で隊員を入れ替えるか、この班で再挑戦できます。",x+49,y+171,900,19,WHITE,34)
	for i in 4:
		var u = s.units[i]
		var yy = y+266+i*56
		_rect(x+48,yy,914,51,PANEL)
		_role(u.role,Vector2(x+80,yy+25),14,Color(Data.ROLES[u.role].tone))
		_txt(u.name,x+115,yy+10,19)
		_txt("生還" if u.hp>0 else "負傷",x+269,yy+11,17,MINT if u.hp>0 else RED)
		_txt("撃破　%d" % u.kills,x+412,yy+11,17,SOFT)
		_txt("接続　%d" % u.work,x+540,yy+11,17,SOFT)
		if win and app.rewards.size()>u.member:
			_en("+%d XP" % app.rewards[u.member],x+701,yy+11,23,GOLD)
			if Data.ready_for_promotion(app.campaign.roster[u.member]):
				_txt("昇進可能",x+837,yy+12,16,GOLD)
	_txt("経過 %d ターン　／　破壊した遮蔽 %d 箇所" % [mini(s.round,s.limit),s.destroyed],x+49,y+512,17,DIM)
	if win:
		var ending = s.stage == Data.OPS.size()-1 and app.campaign.contracts==0
		if ending:
			_txt("全 6 任務完了　　隊員を引き継いで再出撃できます。",x+46,y+579,17,GOLD)
		_button("base","作戦卓に戻る　→",x+612,y+560,348,70,true)
	else:
		_button("base","編成を見直す",x+48,y+562,336,67)
		_button("retry","再挑戦",x+612,y+562,348,67,true)
