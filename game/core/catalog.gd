extends RefCounted

# Static definitions. All distances, effects and damage are game units.
const ROLES = [
	{"name":"先導士", "tag":"RUNNER", "tone":"66e3cc", "hp":8, "pace":6, "range":7, "aim":86, "power":3,
	"skill":"スリップ", "detail":"行動点なしで 4 マス移動する。反応を受けない。", "cool":3,
	"guide":"機動力を活かして側面や端末へ。"},
	{"name":"隔壁士", "tag":"ANCHOR", "tone":"efb36b", "hp":12, "pace":4, "range":8, "aim":82, "power":4,
	"skill":"防護ドーム", "detail":"自分から 2 マス以内の味方に耐久 3 の障壁を付与。次の自軍フェーズまで。", "cool":3,
	"guide":"前に立ち、味方を一時的な障壁で守る。"},
	{"name":"修復士", "tag":"WEAVER", "tone":"a8d9ff", "hp":9, "pace":5, "range":8, "aim":84, "power":3,
	"skill":"再接続", "detail":"5 マス以内で見える味方を 5 回復。自分も選択できる。", "cool":2,
	"guide":"傷ついた仲間のスーツを修復する。"},
	{"name":"解体士", "tag":"SHAPER", "tone":"d0b1ff", "hp":10, "pace":5, "range":8, "aim":84, "power":3,
	"skill":"共鳴タグ", "detail":"見えている機体を次の自軍フェーズまで標識。命中 ＋20、ダメージ ＋1。予告中の反響波を解除。", "cool":2,
	"guide":"破砕球を 2 個携行。壁に経路を作れる。"}
]
const PERKS = [
	[
		[["抜け道","スリップの移動距離 ＋2。"],["死角","遮蔽のない目標に威力 ＋1。"]],
		[["リレー","スリップの再使用を 1 ターン短縮。"],["残像","移動後は次の自軍フェーズまで回避 ＋15。"]],
		[["潮駆け","移動距離 ＋2、耐久 ＋2。"],["連動","各ターン最初の撃破で行動点を 1 回復。"]]
	],
	[
		[["水平線","反応攻撃の威力 ＋2。"],["広域膜","防護ドームの半径 ＋2。"]],
		[["重装","最大耐久 ＋4。"],["積層","防護ドームの障壁 ＋2。"]],
		[["多重監視","監視で最大 2 回反応。"],["常駐膜","自軍フェーズ開始時に障壁 2 を獲得。"]]
	],
	[
		[["連鎖","再接続で周囲 2 マスの他の味方も 2 回復。"],["遠隔","再接続の範囲 ＋3、射線不要。"]],
		[["深層修復","再接続の回復 ＋3。"],["封止","再接続の対象に障壁 3 を付与。"]],
		[["短周期","再接続を毎ターン使用可能。"],["緊急起動","再接続で行動不能な味方を任務中 1 回復帰。"]]
	],
	[
		[["余剰槽","破砕球の携行数 ＋1。"],["極性制御","自分の破砕球は味方に当たらない。"]],
		[["持続波","共鳴タグの効果を 1 ターン延長。"],["焦点","標識中の目標への自分の威力 ＋2。"]],
		[["伝播","共鳴タグが周囲 2 マスの敵にも伝播。"],["共振","破砕球の威力 ＋2、範囲は変わらない。"]]
	]
]
const GRADES = ["候補生","正隊員","班長","主任"]
const XP = [70, 170, 310]
const NAMES = ["ミナト", "カナメ", "スイ", "トワ", "アキ", "リク", "ユラ", "ナギ"]
const CALLS = ["WAKE", "BOLLARD", "SILK", "LILAC", "KITE", "SLATE", "MIST", "ECHO"]
const FOES = [
	{"name":"哨戒機", "tag":"WISP", "hp":5, "pace":4, "range":7, "aim":73, "power":2},
	{"name":"追跡機", "tag":"SKATE", "hp":4, "pace":6, "range":4, "aim":82, "power":3},
	{"name":"重殻機", "tag":"HULL", "hp":9, "pace":3, "range":7, "aim":74, "power":4},
	{"name":"管制核", "tag":"NEXUS", "hp":15, "pace":3, "range":9, "aim":80, "power":4}
]
const OPS = [
	{"name":"干潮の桟橋","tag":"LOW TIDE","place":"東埠頭  02","mode":"clear","limit":12,"weather":"amber",
	"order":"すべての警備機を停止",
	"brief":"水門が開いたまま、保守区画からの信号が途絶えた。孤立した避難船を岸に寄せるため、まずは桟橋を取り戻す。",
	"tip":"半遮蔽の陰から前進。解体士の破砕球なら、建物の壁も一度に崩せる。",
	"report":"船団を埠頭へ誘導した。桟橋の記録に、停止したはずの旧送電網からの指示が残っていた。"},
	{"name":"雨を編む塔","tag":"RAIN LOOM","place":"変電街区  11","mode":"link","limit":10,"weather":"rain",
	"order":"端末 2 基を接続",
	"brief":"街のどこかで旧い管制網が動いている。散在する二つの中継端末を起こせば、信号の出所を探れる。",
	"tip":"端末の上か上下左右の隣で「接続」。敵を全滅させる必要はない。",
	"report":"信号は観測塔から。塔の周りだけ、潮位計が三時間前で止まっている。"},
	{"name":"移動する灯","tag":"LAMPLIGHT","place":"観測塔  05","mode":"hold","limit":10,"weather":"night",
	"order":"観測灯の周囲で計 3 回の敵フェーズを耐える",
	"brief":"観測灯に人の手で書き残された避難経路がある。読み取りが終わるまで、誰かが灯のそばにいなければならない。",
	"tip":"灯から 2 マス以内を敵フェーズの最後まで確保。途中で離れても記録は消えない。",
	"report":"経路は地下鉄跡を抜けている。いちばん奥の信号所に、最後の手動制御盤がある。"},
	{"name":"流された声","tag":"UNDERTOW","place":"信号所  17","mode":"carry","limit":13,"weather":"mist",
	"order":"記録筒を回収し、帰還帯まで運ぶ",
	"brief":"信号所の保守員が記録筒を一つ残した。操作手順が収められている。帰り道も確保しながら奥へ進む。",
	"tip":"記録筒の上下左右か同じマスで回収。運搬者が倒れるとその場に落とす。緑の帰還帯へ。",
	"report":"堤防の旧い安全規則が、避難船を漂流物として処理していた。潮止めまでに経路を切り替える。"},
	{"name":"逆さの河","tag":"BACKFLOW","place":"圧送区  03","mode":"relay","limit":12,"weather":"rust",
	"order":"表示順に 3 基の流路端末を切り替える",
	"brief":"三つのポンプを順に反転し、東地区の水位を下げる。守備機が巡回路を離れる前に、班を先回りさせたい。",
	"tip":"A、B、C の順で操作。待機中の端末のそばに別の隊員を送っておくとよい。",
	"report":"水位が下がり、堤防の向こうに制御核が現れた。まだ明かりは消えていない。"},
	{"name":"朝の境界","tag":"FIRST LIGHT","place":"外郭水門  01","mode":"final","limit":14,"weather":"dawn",
	"order":"端末 2 基を接続し、管制核を停止",
	"brief":"夜が明ける前に、旧管制網を眠らせる。二つの端末を開けば核の保護膜を外せる。すべての避難船がこの水路を待っている。",
	"tip":"先に両側の端末へ。管制核は端末 2 基の接続が完了するまでダメージを受けない。",
	"report":"水門に朝日が差した。長く止まっていた潮位計の針が動きだす。最後の一隻が、朝の海へ出ていった。"}
]

static func perk(u, tier, option):
	return u.get("perks", []).size() > tier and u.perks[tier] == option

static func ready_for_promotion(member):
	var rank = member.perks.size()
	return rank < XP.size() and member.xp >= XP[rank]

static func stats(member):
	var r = member.role
	var spec = ROLES[r].duplicate()
	if r == 0 and perk(member, 2, 0):
		spec.hp += 2
		spec.pace += 2
	if r == 1 and perk(member, 1, 0):
		spec.hp += 4
	if (r == 0 and perk(member, 1, 0)) or (r == 2 and perk(member, 2, 0)):
		spec.cool -= 1
	spec.hp += member.perks.size()
	spec.aim += 2 * member.perks.size()
	return spec

static func goal(mode, progress, total):
	match mode:
		"clear": return "残存機   %d" % total
		"link": return "端末   %d / 2" % progress
		"hold": return "確保   %d / 3" % progress
		"carry": return "帰還帯へ運ぶ" if progress else "記録筒を回収"
		"relay": return "次の端末   " + ["A","B","C","完了"][mini(progress,3)]
		"final": return "管制核を停止" if progress >= 2 else "端末   %d / 2" % progress
	return ""
