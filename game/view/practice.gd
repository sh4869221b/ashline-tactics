extends RefCounted

# Practice is a disposable, deterministic first deployment. All movement,
# cover, equipment, hit rolls and opponent actions run through Battle.
const Board = preload("res://core/board.gd")
const LESSONS = [
	[0,"move",7,9,"壁の陰へ","1 でミナトを選び、水色のマスをクリック。右の予測で「全遮蔽 1 機」を確かめ、Enter で移動します。"],
	[0,"skill",6,10,"先導士のスリップ","ミナトのまま R。水色のマスを選び Enter。監視に反応されず、残り 1 AP を温存できます。"],
	[3,"charge",7,8,"建物の一部を崩す","4 でトワを選び、B で破砕球。壁の水色の印を指定し、× 印の 3 箇所と味方の位置を確認して Enter。"],
	[0,"move",7,9,"同じ場所を再確認","1 でミナトを選び、最初の移動先をもう一度クリック。「遮蔽なし 1 機」に変わります。移動は取り消しましょう。"],
	[0,"move",5,11,"低い柵を利用","ミナトで水色のマスへ移動。敵の方向に柵があると半遮蔽になります。右の予測で確認して Enter。"],
	[1,"move",6,11,"仲間を支える位置へ","2 でカナメを選び、ミナトの隣へ移動します。防護ドームは自分から 2 マス以内に届きます。"],
	[1,"skill",6,11,"隔壁士の防護ドーム","カナメのまま R で範囲を確認し、Enter で障壁を付与。次の自軍フェーズまでダメージを引き受けます。"],
	[2,"pulse",9,6,"パルスの命中率","3 でスイを選び、F で水色の印の哨戒機を指定。遮蔽と距離による命中率の変化を見て Enter。"],
	[2,"watch",8,12,"移動に反応する監視","スイのまま O を押して Enter。残りの AP を使い、次に射線に入る機体を監視します。"],
	[-1,"end",-1,-1,"警備機の行動を見る","Space でターン終了。残りの AP は次のターンに持ち越せません。確認して Enter を押します。"],
	[2,"skill",8,12,"修復士の再接続","3 でスイを選び R。水色の印の味方をクリックし、Enter で耐久を回復。自分も修復できます。"]
]
var index = 0
var free_play = false
var lesson = LESSONS[0].duplicate()
var position = Board.at(7,9)

func ready(app):
	return app.active==lesson[0] and app.action==lesson[1] and app.target==position

func checking(app):
	return index==3 and not free_play and ready(app)

func end_allowed():
	return free_play or lesson[1]=="end"

func preview(app):
	if free_play: return
	if end_allowed():
		app.choose("end")
		return
	if checking(app):
		app.cancel_target()
		return
	# Only preselect the visible ordinary command. Confirmation is still
	# required and no turn state is advanced.
	app._select(lesson[0],false)
	app.world.target_zoom = maxf(23.0,app.world.target_zoom)
	app.world.center_on(position)
	app._choose_action(lesson[1])
	if app.target<0:
		app._click_cell(position)
	app.toast_time = 0.0

func advance(app):
	if free_play: return
	index += 1
	app.toast_time = 0.0
	if index>=LESSONS.size():
		app.modal = "trained"
		app.audio.cue("win")
		return
	lesson = LESSONS[index].duplicate()
	position = Board.at(lesson[2],lesson[3])
	if index==LESSONS.size()-1:
		# Use a real wound, including the operator's own if applicable.
		# A perfect defence can leave everyone at full health.
		for a in app.battle.living(0):
			if app.battle.preview(2,"skill",a.pos).legal:
				position = a.pos
				return
		lesson = [2,"brace",8,12,"防御で次の行動に備える","全員の耐久が最大です。3 でスイを選び V、Enter で防御。次のターンまで回避が上がります。"]
		position = app.battle.s.units[2].pos

func marker(ui,app):
	if free_play or index>=LESSONS.size() or position<0: return
	var tint = ui.MINT
	ui._ring(position,0.994+sin(ui.ticker*4.8)*0.075,tint,3.4)
	var cell = app.battle.s.cells[position]
	var height = 0.31+Board.height_of(cell)
	if app.battle.occupant(position)>=0: height = 2.95
	var head = app.world.screen(position,height)
	# A tiny downward pointer floats above the actual 3D surface.
	var off = Vector2(0,-11+4*sin(ui.ticker*4.8))
	for j in 2:
		var point = head+off-Vector2.UP*(1-j)
		for s in [-1,1]:
			ui._line(point,point+Vector2(12*s,-10),ui.BLACK if not j else tint,8 if not j else 4)

func panel(ui,app):
	if index>=LESSONS.size() and not free_play: return
	var x = ui.screen_w*0.5-331
	var y = 21
	if free_play:
		ui._rect(x+149,y,364,47,ui.FADE)
		ui._txt("自由演習　／　保存なし　　Esc で終了",x+155,y+10,16,ui.MINT,352,1)
		return
	ui._rect(x,y,662,139,ui.FADE)
	ui.blockers.append(Rect2(x,y,662,139))
	ui._rect(x,y,662,3,ui.MINT)
	ui._txt("基本演習   %02d / %02d" % [index+1,LESSONS.size()],x+18,y+16,16,ui.MINT)
	ui._txt(lesson[4],x+196,y+11,20,ui.WHITE,264)
	var label = "取消  H" if checking(app) else ("終了確認  H" if end_allowed() else "指示を選択  H")
	ui._button("practice_hint",label,x+489,y+11,155,39,false,true,"",16)
	var note = lesson[5]
	if checking(app): note = "壁が消え、同じ場所で警備機に姿が見えます。右クリックか Esc で移動を取り消してください。AP は消費しません。"
	ui._para(note,x+19,y+58,622,17,ui.SOFT,25)
	for i in LESSONS.size():
		ui._rect(x+18+i*57,y+124,52,3,ui.MINT if i<index else ui.GOLD if i==index else ui.EDGE)

func summary(ui,app):
	var x = ui.screen_w*0.5-353
	var y = ui.screen_h*0.5-203
	ui._rect(x,y,706,406,ui.INK)
	ui._rect(x,y,706,4,ui.MINT)
	ui._outline(x,y,706,406,ui.EDGE)
	ui._en("DRILL    /    LOW TIDE",x+37,y+25,18,ui.MINT)
	var lesson_end = app.modal=="trained"
	var title = "基本演習を修了" if lesson_end else ("自由演習に成功" if app.battle.s.result=="win" else "演習終了")
	ui._txt(title,x+36,y+61,32)
	var note = "壁が崩れると、射線と移動経路も変わります。移動先の盾と敵の位置を手がかりに、次の行動を選びましょう。" if lesson_end else app.battle.s.reason
	ui._para(note,x+39,y+130,624,19,ui.SOFT,32)
	ui._txt("演習は作戦記録に残りません。",x+39,y+255,17,ui.GOLD)
	ui._button("drill_exit","タイトルへ  Esc",x+38,y+309,247,61,false,true,"",18)
	ui._button("practice_free" if lesson_end else "practice_restart","自由演習を続ける" if lesson_end else "もう一度練習する",x+303,y+309,365,61,true)
