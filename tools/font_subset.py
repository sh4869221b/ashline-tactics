"""Optional maintainer tool. The actual game builds from committed font files."""
from pathlib import Path
import hashlib
import sys

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

root = Path(__file__).resolve().parents[1]
source = Path(sys.argv[1])
expected = "c2f3b4d463500a2ddcd3849cded1fceeb9fd6d1c32e6cbecd568453ba50fc68f"
if hashlib.sha256(source.read_bytes()).hexdigest() != expected:
    raise SystemExit("NotoSansJP input differs from the pinned source")
font = TTFont(source, recalcTimestamp=False)
font = instantiateVariableFont(font, {"wght": 550}, inplace=True)
chars = set(range(32, 127))
for a, b in [(0x3000, 0x303f), (0x3041, 0x3096), (0x3099, 0x30ff), (0xff01, 0xff5e), (0x2190, 0x2199)]:
    chars.update(range(a, b + 1))
chars.update(map(ord, "灰潮線任務出撃帰還分隊編成指揮官設定開始進行終了再開移動行動防衛行動戦闘訓練中破壊障害物建造遮蔽全半命中率攻撃回復残耐久高地階段経験値昇進次目標失敗勝利脅威最終拠点詳細日本語選択保存確認成功味方敵機警戒監視装備技能修理支援状況操作説明破砕陣地駐留試験順番効果範囲制限充電特性強化任意体力照準雷鳴水没区域接続新規点灯北南東西海岸市第時刻応答列車局港反応処理波灯台役割停止継続夜空表示戻決定除去壁破防戦情報危険未完了…—–·°×÷±◆◇●○▶◀▲▼■□★☆→←＋％−✓✓“”‘’｜／「」"))
for path in sorted((root / "game").rglob("*.gd")):
    chars.update(map(ord, path.read_text()))
mapping = font.getBestCmap()
missing = sorted(c for c in chars if c > 31 and c not in mapping)
if missing:
    raise SystemExit("Unavailable characters: " + "".join(map(chr, missing)))
options = subset.Options()
options.name_IDs = ["*"]
options.name_languages = ["*"]
options.recalc_timestamp = False
subsetter = subset.Subsetter(options=options)
subsetter.populate(unicodes=chars)
subsetter.subset(font)
for record in font["name"].names:
    label = {1:"Harbor UI", 2:"Regular", 3:"Harbor UI Regular 1", 4:"Harbor UI Regular",
             6:"HarborUI-Regular", 16:"Harbor UI", 17:"Regular", 25:"HarborUI"}.get(record.nameID)
    if label:
        record.string = label.encode(record.getEncoding())
font.save(root / "game/art/HarborUI.ttf")
print("Included glyphs", len(font.getGlyphOrder()))
