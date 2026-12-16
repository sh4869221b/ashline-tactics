extends RefCounted

const Data = preload("res://core/catalog.gd")

static func draw(ui,app):
	var w = 1420
	var h = 806
	var x = (ui.screen_w-w)*0.5
	var y = (ui.screen_h-h)*0.5
	var c = app.campaign
	var m = c.roster[app.member]
	var rank = m.perks.size()
	var spec = Data.stats(m,c.difficulty)
	var accent = Color(spec.tone)
	ui._rect(x,y,w,h,ui.INK)
	ui._rect(x,y,w,4,accent)
	ui._outline(x,y,w,h,ui.EDGE)
	ui._role(m.role,Vector2(x+64,y+51),23,accent)
	ui._txt(m.name,x+114,y+21,33)
	ui._en("%02d    /    %s    •    %s" % [m.id+1,Data.CALLS[m.id],spec.tag],x+115,y+67,16,accent)
	ui._txt("%s     /     %s" % [spec.name,Data.GRADES[rank]],x+430,y+32,24,ui.WHITE)
	var assigned = "出撃枠   %02d" % (c.squad.find(m.id)+1) if m.id in c.squad else "控え"
	ui._txt(assigned,x+737,y+40,17,ui.GOLD,104,2)
	ui._button("prev_member","←　前の隊員",x+909,y+27,149,48,false,true,"",16)
	ui._button("next_member","次の隊員　→",x+1067,y+27,149,48,false,true,"",16)
	ui._button("close","戻る　Esc",x+1242,y+27,144,48,false,true,"",16)
	ui._rect(x+34,y+95,w-68,1,ui.EDGE)
	_portrait(ui,app,x+34,y+114,m,accent)
	var dx = x+430
	ui._rect(dx,y+114,956,154,ui.PANEL)
	ui._rect(dx,y+114,4,154,accent)
	ui._txt(spec.skill,dx+23,y+127,24,accent)
	ui._txt("%d AP　 ／　 再使用 %d ターン" % [0 if m.role==0 else 1,spec.cool],dx+295,y+133,17,ui.SOFT)
	ui._en("CLASS ABILITY",dx+724,y+136,16,ui.DIM,206,2)
	ui._txt(Data.skill_description(m),dx+24,y+169,18,ui.WHITE,911)
	ui._rect(dx+24,y+206,907,1,ui.EDGE)
	var kit = "破砕球 × %d　　 到達 %d　　 威力 %d" % [spec.charges,Data.charge_range(m),Data.charge_power(m)]
	if Data.charge_safe(m):
		kit += "　　 味方に影響なし"
	ui._txt(kit,dx+24,y+221,17,ui.SOFT,580)
	ui._txt("移動 %d　 射程 %d　 命中 %d%%　 威力 %d" % [spec.pace,spec.range,spec.aim,spec.power],dx+604,y+221,17,ui.SOFT,327,2)
	ui._txt("昇進と能力",dx,y+286,22)
	ui._txt("各階級で 1 つ選択。昇進ごとに最大耐久 ＋1、命中 ＋2。",dx+210,y+292,16,ui.DIM,746,2)
	for tier in 3:
		_rank(ui,m,dx,y+332+tier*133,tier,accent)
	var status = "全階級を修了"
	if rank<3:
		status = "次の昇進まで　%d XP" % (Data.XP[rank]-m.xp)
		if Data.ready_for_promotion(m):
			status = "昇進できます。習得する能力を選択してください。"
	ui._txt(status,dx+2,y+747,18,ui.GOLD if Data.ready_for_promotion(m) else accent)
	ui._txt("確定後の変更はできません。",dx+573,y+750,16,ui.DIM,383,2)

static func _portrait(ui,app,x,y,m,tone):
	var c = app.campaign
	var spec = Data.stats(m,c.difficulty)
	# The live model is transparent against a graded measuring board.
	var base = ui.BLACK.lerp(tone,0.09)
	ui._rect(x,y,356,472,base)
	for i in range(9):
		ui._rect(x+10+i*17,y,336-i*34,472,Color(tone,0.018))
	for i in 29:
		var width = 18 if i%4==0 else 8
		var col = Color(tone,0.45 if i%4==0 else 0.19)
		ui._rect(x+6,y+12+i*16,width,1,col)
		ui._rect(x+350-width,y+12+i*16,width,1,col)
	ui._en("SUIT    /    %02d" % (m.id+1),x+38,y+23,15,tone)
	ui._en("R.%02d" % m.perks.size(),x+273,y+23,15,tone,50,2)
	ui.draw_texture_rect(app.showcase.get_texture(),Rect2(x,y,356,472),false)
	ui._outline(x,y,356,472,ui.EDGE)
	ui._hit("spin",x,y,356,472)
	ui._button("spin_left","Q",x,y+480,61,40,false,true,"",16)
	ui._txt("ドラッグで回転",x+61,y+488,16,ui.DIM,234,1)
	ui._button("spin_right","E",x+295,y+480,61,40,false,true,"",16)
	ui._rect(x,y+539,356,1,ui.EDGE)
	ui._en("%d XP" % m.xp,x,y+552,27,tone)
	ui._txt("任務  %d　　 撃破  %d" % [m.missions,m.kills],x+97,y+557,16,ui.SOFT,259,2)
	ui._bar(x,y+591,356,6,m.xp,Data.XP[m.perks.size()] if m.perks.size()<3 else m.xp,tone)
	ui._txt("出撃時耐久  %d / %d" % [spec.start_hp,spec.hp],x,y+620,16,ui.WHITE)
	ui._txt("負傷  −2" if m.recover else ("障壁  %d" % spec.shield if spec.shield else ui.DIFFICULTY[c.difficulty]),x+173,y+620,16,ui.RED if m.recover else ui.DIM,183,2)

static func _rank(ui,m,x,y,tier,tone):
	var rank = m.perks.size()
	var ready = tier==rank and Data.ready_for_promotion(m)
	var color = tone if tier<rank else (ui.GOLD if ready else ui.DIM)
	ui._rect(x+7,y+55,123,2,ui.EDGE)
	if tier<2: ui._rect(x+7,y+55,2,133,tone if tier<rank else ui.EDGE)
	ui.draw_circle(Vector2(x+8,y+55),8,ui.INK)
	ui.draw_circle(Vector2(x+8,y+55),6,color)
	ui._txt(Data.GRADES[tier+1],x+27,y+21,20,color)
	ui._en("%d XP" % Data.XP[tier],x+28,y+66,21,color)
	for j in 2:
		var dx = x+132+j*418
		var item = Data.PERKS[m.role][tier][j]
		var taken = Data.perk(m,tier,j)
		var active = ready or taken
		var highlight = tone if taken else (ui.GOLD if ready else ui.DIM)
		var state = "習得済" if taken else (("%d　選択可" % (j+1)) if ready else ("見送り" if tier<rank else "未到達"))
		var hover = ui._hit("promote_"+str(j),dx,y,406,117,"",ready)
		var bg = ui.PANEL.lerp(highlight,0.19 if hover else 0.10 if active else 0.0)
		ui._rect(dx,y,406,117,bg)
		ui._outline(dx,y,406,117,highlight if active else ui.EDGE,2 if hover else 1)
		if active:
			ui._rect(dx,y,4,117,highlight)
		ui._txt(item[0],dx+19,y+10,21,highlight)
		ui._txt(state,dx+291,y+16,15,highlight,94,2)
		ui._para(item[1],dx+19,y+49,366,16,ui.WHITE if active else ui.SOFT,25)
