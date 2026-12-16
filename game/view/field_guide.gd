extends RefCounted

const Mission = preload("res://core/battle.gd")
const Campaign = preload("res://core/campaign.gd")
const Board = preload("res://core/board.gd")
const Data = preload("res://core/catalog.gd")
const TABS = ["基本操作","遮蔽と射線","職種と育成","警備機と任務","視点と保存"]
const CASES = ["半遮蔽","全遮蔽","連続壁","側面","破砕後"]
const TIPS = [
	"低い柵や資材箱が敵の方向に隣接。半遮蔽で相手の命中が 22 下がります。",
	"背の高い壁や貨物庫が隣接。壁の端なら身を出せるため、全遮蔽でも命中することがあります。命中補正は −40。",
	"左右とも塞がれた壁の中央です。身を出せる端がないため射線が通りません。",
	"同じ壁でも横から来る相手には防御が効きません。盾の向きと赤い点に注目してください。",
	"瓦礫には遮蔽効果がなく、移動と射線が通ります。破砕前に、敵からの射線も増えるか確認しましょう。"]
var page = 0
var example = 0
var diagram = {}

# This small board is independent of the current campaign. The probabilities
# on the manual page come from the exact same directional trace as play.
static func sample(index):
	var b = Mission.new().start(Campaign.create())
	for cell in b.s.cells:
		cell.kind = "floor"
		cell.level = 0
	var ally = b.s.units[0]
	var foe = b.s.units[4]
	ally.pos = Board.at(2,3)
	foe.pos = Board.at(5,3) if index==3 else Board.at(2,0)
	b.s.cells[Board.at(2,2)].kind = ["case","wall","wall","wall","rubble"][index]
	if index==2:
		for x in [1,3]:
			b.s.cells[Board.at(x,2)].kind = "wall"
	var preview = b.pulse_stats(foe,ally)
	return {"cells":b.s.cells,"target":ally.pos,"from":foe.pos,"preview":preview,"aim":foe.aim}

func open(index):
	page = posmod(index,TABS.size())
	if page==1 and diagram.is_empty():
		diagram = sample(example)

func select_case(index):
	example = posmod(index,CASES.size())
	diagram = sample(example)

func input(key):
	if key=="manual_prev": open(page-1)
	elif key=="manual_next": open(page+1)
	elif key.begins_with("manual_tab_"): open(int(key.get_slice("_",2)))
	elif key.begins_with("manual_case_"): select_case(int(key.get_slice("_",2)))

func keyboard(code):
	if code==KEY_LEFT: open(page-1)
	if code==KEY_RIGHT: open(page+1)
	if code>=KEY_1 and code<=KEY_5: open(code-KEY_1)
	if page==1:
		if code==KEY_Q: select_case(example-1)
		if code==KEY_E: select_case(example+1)

func draw(ui,app):
	var w = 1240
	var h = 802
	var x = (ui.screen_w-w)*0.5
	var y = (ui.screen_h-h)*0.5
	ui._rect(x,y,w,h,ui.INK)
	ui._rect(x,y,w,4,ui.GOLD)
	ui._outline(x,y,w,h,ui.EDGE)
	ui._txt("遊び方",x+42,y+23,32)
	ui._en("FIELD MANUAL    /    0%d    OF    05" % (page+1),x+204,y+37,20,ui.MINT)
	ui._button("close","戻る　Esc",x+w-187,y+23,142,49,false,true,"",17)
	for i in TABS.size():
		ui._button("manual_tab_"+str(i),"%d    %s" % [i+1,TABS[i]],x+44+i*233,y+95,220,56,i==page,true,"",18)
	var dx = x+44
	var dy = y+180
	match page:
		0: _commands(ui,dx,dy)
		1: _cover(ui,dx,dy)
		2: _jobs(ui,dx,dy)
		3: _objectives(ui,dx,dy)
		4: _camera(ui,dx,dy)
	ui._rect(x+44,y+702,w-88,1,ui.EDGE)
	ui._button("manual_prev","←　前の項目",dx,y+725,171,51,false,true,"",17)
	ui._button("manual_next","次の項目　→",x+w-215,y+725,171,51,false,true,"",17)
	if app.page=="title":
		ui._button("drill","基本演習を始める",x+472,y+724,296,52,true)
	elif page==2 and app.page=="base":
		ui._button("lookup_member","この隊員の能力一覧",x+472,y+724,296,52,true)
	else:
		ui._txt("← / →　項目の切り替え　　　 F1　閉じる",x+243,y+736,17,ui.DIM,w-486,1)

func _list(ui,x,y,title,items):
	ui._txt(title,x,y,22,ui.MINT)
	for i in items.size():
		var dy = y+55+i*67
		ui._rect(x,dy,558,59,ui.PANEL)
		ui._txt(items[i][0],x+16,dy+16,17,ui.GOLD,137)
		ui._txt(items[i][1],x+165,dy+16,17,ui.WHITE,377)

func _commands(ui,x,y):
	_list(ui,x,y,"選択と確定",[
		["1 ～ 4  /  Tab","隊員を切り替える。同じ数字で注目。"],
		["左クリック","対象を選択。F と一部の R は左右キーも可。"],
		["Enter","実行。同じ場所の再クリックでも実行。"],
		["右クリック","選択を取り消す。Esc でも取消。"],
		["Space","ターン終了。確認後、残り AP を放棄。"],
		["演出中の Space","進行中の演出を省略。行動は確定済み。"]])
	_list(ui,x+594,y,"毎ターン 2 AP。順番や組合せは自由",[
		["M   移動","1 AP。高いマスへは移動力を 1 多く消費。"],
		["F   パルス","1 AP。届く敵に命中率を表示。← → で選択。"],
		["B   破砕球","1 AP。3 × 3 マス。味方の巻き込みに注意。"],
		["R   固有能力","1 AP。先導士のスリップだけ 0 AP。"],
		["O 監視  /  V 防御","残り AP を使い、反応するか回避 ＋23。"],
		["C   接続・回収","1 AP。端末の上か上下左右に隣接。"]])
	ui._txt("行動点が 0 になると、その隊員の手番は終了。行動できる隊員がいなくなると警備機が動きます。",x,y+470,17,ui.SOFT,1152,1)

func _cover(ui,x,y):
	if diagram.is_empty(): open(1)
	var p = diagram.preview
	var accent = ui.GOLD if p.legal else ui.MINT
	ui._txt("壁や敵の位置を変えてみる",x,y,22,ui.MINT)
	ui._txt("Q / E で切替",x+355,y+5,16,ui.DIM,192,2)
	for i in CASES.size():
		ui._button("manual_case_"+str(i),CASES[i],x+i*111,y+49,103,46,i==example,true,"",16)
	ui._rect(x,y+112,548,370,ui.BLACK)
	var origin = Vector2(x+67,y+135)
	var step = 69
	for j in 4:
		for i in 6:
			var offset = origin+Vector2(i,j)*step
			var kind = diagram.cells[Board.at(i,j)].kind
			ui._rect(offset.x,offset.y,step-2,step-2,ui.PANEL)
			if kind=="case":
				ui._rect(offset.x+6,offset.y+25,step-14,21,ui.GOLD)
			elif kind=="wall":
				ui._rect(offset.x+1,offset.y+15,step-4,39,ui.SOFT)
				ui._rect(offset.x+1,offset.y+42,step-4,12,ui.DIM)
			elif kind=="rubble":
				for k in 8:
					ui._rect(offset.x+9+(k*19)%42,offset.y+13+(k*13)%38,11,7,ui.DIM)
	var center = origin+Vector2.ONE*(step*0.5-1)
	var enemy = center+Vector2(Board.point(diagram.from))*step
	var ally = center+Vector2(Board.point(diagram.target))*step
	var end = ally if p.legal else center+Vector2(Board.point(p.blocker))*step
	ui.draw_dashed_line(enemy,end,ui.BLACK,6,12)
	ui.draw_dashed_line(enemy,end,ui.RED if p.legal else ui.MINT,2,12)
	if not p.legal:
		ui.draw_circle(end,16,ui.INK)
		for z in [-1,1]: ui._line(end-Vector2(8,z*8),end+Vector2(8,z*8),ui.MINT,3)
	ui._diamond(enemy,22,ui.RED,true)
	ui.draw_circle(ally,21,ui.MINT)
	ui.draw_circle(ally,11,ui.PANEL)
	ui._diamond(Vector2(x+69,y+449),10,ui.RED,true)
	ui._txt("哨戒機",x+91,y+436,16,ui.WHITE)
	ui.draw_circle(Vector2(x+207,y+449),9,ui.MINT)
	ui._txt("味方",x+228,y+436,16,ui.WHITE)
	ui._txt("標準　／　同じ高さ",x+293,y+436,16,ui.DIM,227,2)
	var tx = x+603
	ui._txt("この位置からの命中率",tx,y,22,ui.MINT)
	ui._txt("%d%%" % p.chance if p.legal else "射線なし",tx,y+42,44,accent)
	ui._txt("基礎命中 %d%%" % diagram.aim,tx+201,y+61,19,ui.SOFT,340,2)
	ui._rect(tx,y+128,545,2,ui.EDGE)
	ui._para(TIPS[example],tx,y+156,537,19,ui.WHITE,31)
	ui._txt("移動先の予測",tx,y+284,21,ui.MINT)
	ui._para("赤い点は遮蔽なし、半分の盾は半遮蔽、全面の盾は全遮蔽。経路の ! は監視に反応されるマスです。",tx,y+326,538,17,ui.SOFT,27)
	ui._para("高所からは命中 ＋10、低所からは −10。敵が動くと、予測した射線と危険度も変わります。",tx,y+419,538,17,ui.SOFT,27)

func _jobs(ui,x,y):
	for i in 4:
		var dx = x+(i%2)*587
		var dy = y+int(i/2)*151
		var spec = Data.ROLES[i]
		var tone = Color(spec.tone)
		ui._rect(dx,dy,564,137,ui.PANEL)
		ui._role(i,Vector2(dx+36,dy+33),17,tone)
		ui._txt(spec.name,dx+67,dy+16,21,tone)
		ui._txt(spec.skill,dx+181,dy+16,20,ui.WHITE)
		ui._txt("再使用　%d ターン" % spec.cool,dx+359,dy+21,16,ui.DIM,180,2)
		ui._para(Data.skill_description({"role":i}),dx+23,dy+61,511,17,ui.SOFT,27)
	ui._txt("作戦卓で隊員を育成",x,y+319,22,ui.MINT)
	ui._txt("70 XP    正隊員　　 170 XP    班長　　 310 XP    主任",x+320,y+322,18,ui.GOLD,823,2)
	ui._para("出撃枠を選び、次に控えを選んで交代。任務成功で全員が経験を獲得します。行動不能になった隊員は、次の 1 任務だけ開始時の耐久が 2 下がります。控えでも回復します。",x,y+374,1146,18,ui.SOFT,29)
	ui._para("T で全 3 階級の能力を確認。昇進ごとに二つのうち一つを習得します。確定後の変更はできません。",x,y+455,1146,18,ui.WHITE,29)

func _objectives(ui,x,y):
	ui._txt("警備機の行動",x,y,22,ui.MINT)
	var habits = [
		"高い場所を選び、開けた方向を監視します。",
		"移動力が高く、味方の側面を狙います。",
		"端末周辺を守り、反響波を予告します。",
		"両端末を接続するまで、保護膜が有効です。"]
	for i in 4:
		var a = Data.FOES[i]
		var dy = y+51+i*76
		ui._rect(x,dy,555,68,ui.PANEL)
		ui._txt(a.name,x+18,dy+8,17,ui.RED)
		ui._en(a.tag,x+18,dy+35,16,ui.DIM)
		ui._txt(habits[i],x+119,dy+19,17,ui.WHITE,415)
	ui._txt("予告を見て行動",x,y+377,20,ui.WAVE)
	ui._para("桃色のマスは次の反響波。範囲外へ移動、全遮蔽、防御、共鳴タグのいずれかで回避できます。増援地点は先に味方を置けば封鎖できます。",x,y+421,549,17,ui.SOFT,26)
	_list(ui,x+594,y,"任務ごとの成功条件",[
		["制圧","すべての警備機を停止。"],
		["端末","順番を問わず 2 基を接続。"],
		["観測灯","2 マス以内で敵手番を計 3 回終える。"],
		["記録筒","回収した隊員が緑の帰還帯に到着。"],
		["流路","端末を A、B、C の順に操作。"],
		["水門","両端末を接続した後で管制核を停止。"]])
	ui._txt("N で目標経路。青の実線は現在の 1 回の移動範囲です。",x+594,y+470,17,ui.SOFT,552)

func _camera(ui,x,y):
	_list(ui,x,y,"視点と地図",[
		["WASD","カメラ移動。中ボタンのドラッグでも移動。"],
		["Q / E","左右に 45 度ずつ回転。"],
		["ホイール","拡大・縮小。＋ / − キーも使用可能。"],
		["G   /   X","移動範囲の表示、壁の表示を低くする。"],
		["N   /   L","目標経路、行動記録を表示。"],
		["Home","視点を全景に戻す。"]])
	_list(ui,x+594,y,"観察モードと保存",[
		["F3","表示を隠して観察。もう一度押すと復帰。"],
		["ドラッグ","観察中は回転。R / F でカメラの高さ調整。"],
		["1 ～ 4","観察中は隊員の姿を近くから表示。"],
		["Esc","指示を取り消してから一時停止。"],
		["F11","全画面を切り替える。"],
		["作戦記録","タイトルで 3 枠を選択、空き枠に複製。"]])
	ui._txt("作戦は指示の実行後と編成の変更時に自動保存。基本演習と自由演習は保存されません。",x,y+470,17,ui.SOFT,1152,1)
