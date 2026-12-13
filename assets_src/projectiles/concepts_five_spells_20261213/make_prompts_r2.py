"""Revision r2: targeted edits on concept-01 images (user audit 2026-12-13)."""
from pathlib import Path

ROOT = Path(__file__).parent
text = (Path(__file__).resolve().parents[3] / "docs" / "DST生图基础提示词.txt").read_text(encoding="utf-8")


def section(start, end):
    s = text.index(start) + len(start)
    return text[s:text.index(end, s)].strip()


style = section("基础风格段", "避免项")
avoid = section("避免项", "三类附加Prompt")
promo = section("必读：docs/art/01_宣传图规范.md", "B 游戏内建筑")

KEEP = ("这是对图1的局部修改。保持图1的构图、视角、地面、草纹、弹体位置与大小、拖尾走向、配色、墨线粗细和整体画风完全不变，"
        "只修改下面列出的部分。")

EDITS = {
    "gust": ("修改：(1) 气囊中央的白色鹅毛只是一根普通羽毛，羽毛前端是自然收尖的羽轴尖，"
             "去掉羽毛尖端的眼睛、嘴和任何鸟头特征，不要有生物脸。(2) 拖尾中被卷起的绿色叶片全部换成干枯的黄褐色细碎草屑和短草茎，"
             "颜色接近地面枯草，保留原有小树枝段和那片鹅绒。"),
    "grow_orb": ("修改：三个时刻里光球的内核都不要宝石，去掉所有宝石切面和棱角亮条。"
                 "内核改为一团植物性的能量核心：圆润柔软的发光种芯，暖金黄到奶白色，表面有几道从中心向外放射的细叶脉状光纹，"
                 "像荧光果或种子的胚芯在发光，边缘柔和但轮廓清楚。三个时刻依旧由小到大：左侧只从荚缝透出细光，"
                 "中间露出一半种芯，右侧种芯完整外露、最亮。果荚、荚皮屑、光点和地面光池保持不变。"),
    "heal_bolt": ("修改：露滴中心不要红宝石，去掉宝石切面和棱角。中心改为一颗柔和发光的生命液核：圆润的小液珠，"
                  "暖粉红到奶白色，内部有一点更亮的白色光心和一圈柔和的淡粉光晕，像一滴被凝聚的生命汁液，没有棱角，"
                  "不是宝石，也不是心形符号。薄膜露滴外形、蝶翅、拖尾和画面其他部分保持不变。"),
}

for name, edit in EDITS.items():
    prompt = "\n\n".join([style, promo, KEEP, edit, "避免：" + avoid.removeprefix("避免：")])
    (ROOT / f"{name}.r2.prompt.txt").write_text(prompt, encoding="utf-8")
    print(name, len(prompt))
