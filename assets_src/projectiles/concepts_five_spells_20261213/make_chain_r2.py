"""Chain Lightning concept r2: native DST lineless electric shock aesthetic + purple-white identity, NO purple gem shards."""
from pathlib import Path

ROOT = Path(__file__).parent
text = (Path(__file__).resolve().parents[3] / "docs" / "DST生图基础提示词.txt").read_text(encoding="utf-8")


def section(start, end):
    s = text.index(start) + len(start)
    return text[s:text.index(end, s)].strip()


style = section("基础风格段", "避免项")
avoid = section("避免项", "三类附加Prompt")
promo = section("必读：docs/art/01_宣传图规范.md", "B 游戏内建筑")

COMMON = (
    "本次为法术特效概念对照图，用于确认整体画风与氛围。横幅构图，三分之四俯视，干燥稀树草原的棕黄地面，"
    "地面用稀疏手绘草纹，不抢主体。无人物持杖、无文字、无标签、无边框、无水印。"
)

SUBJECT = (
    "主题：连锁闪电（原版电击画风 · 紫白雷链）。一道紫白色闪电自画面左侧进入，依次在三只《饥荒联机版》原版风格黑色蜘蛛之间跳跃"
    "（从左到右三处跳点，一眼能数清跳数）：\n"
    "- 电弧本体（严格对齐图2的原版电击画风）：纯发光手绘电丝，**绝对不要画黑色外描边**！中心是极亮纯白电芯，"
    "外侧只裹一层克制柔和的亮紫到淡紫电晕（#A86CFF、#D6B4FF）。电弧形态像图2上排的原生电击那样粗细剧烈跳变、"
    "转折尖锐收细如针、带有不规则细碎抖动与少量短分叉电须，严禁画成黑边紫管子或均匀粗细的卡通大锯齿带。\n"
    "- 逐跳节奏与余迹：左侧已跳过的第一段路径已减弱为细碎半透明的淡暗紫残留电丝（即将熄灭）；中间第二段清晰明亮；"
    "右侧最新一跳（第二只到第三只蜘蛛）最亮、电弧最活跃，主次分明。\n"
    "- 受击电击反馈（无紫宝石碎晶）：每只蜘蛛周身像图2的原生电击那样缠绕着乱窜的白紫电弧丝网（类似原版 shock_fx），"
    "受击中心有一小团克制的柔和白紫光斑（不是漫画黑边多角爆炸星），向外飞溅出细短锐利的亮白紫/淡紫短线电火花"
    "（参考图2右下角原版 sparks）。**绝对不要画任何紫宝石碎片、水晶块或岩石块。**\n"
    "- 实体与地面对比：三只蜘蛛与草原草丛保持《饥荒》原版手绘黑墨线；每只蜘蛛脚下地面留下一小片贴地放射状焦黑炭痕"
    "（由疏密不均的短黑墨线组成，带极少量微小紫色余烬点），与无黑描边的空中纯发光电击形成原版饥荒式的虚实对比。"
)

REF = (
    "参考职责：图1（重能量球概念图）仅用于横幅构图、三分之四俯视视角、干燥草原地面与草纹画法、以及实体物件与地面炭痕的墨线密度，"
    "严禁出现图1中的岩石球或碎石块。图2（《饥荒联机版》原生电击与闪电特效参考板）作为本次所有电弧、目标缠绕电丝、"
    "柔和光斑与细短飞溅火花的唯一特效画风与笔触依据——必须保持图2那种无黑描边、粗细剧烈跳变、细碎尖锐的原生电击质感，"
    "仅将电晕色彩演绎为紫白色。"
)

prompt = "\n\n".join([style, promo, COMMON, SUBJECT, REF, "避免：" + avoid.removeprefix("避免：")])
(ROOT / "chain_lightning.r2.prompt.txt").write_text(prompt, encoding="utf-8")
print("chain_lightning r2 prompt:", len(prompt))
