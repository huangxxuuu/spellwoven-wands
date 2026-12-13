# 七张新增法术卡 · 世界视觉效果概念对照图（2026-12-13）

- 对应目标法术与设计要点：
  - `cursed_orb`（诅咒球）：深绯红同心厄运光环球弹体 + 锯齿厄运丝带尾迹 + 独立漂浮的「厄运竖瞳咒环」状态符号；零地面阴影。
  - `swapper`（换位弹）：参考 Noita 移形换位，纯白菱椭光核 + 冰青双环空间折光弹头 + 笔直璀璨青白星尘直尾 + 双环瞬移闪光；零地面阴影。
  - `freeze_field`（冰冻领域）：参考 Noita 静止之环，半径 3 手绘锯齿寒霜边界环 + 环周切面冰晶簇 + 中央向外扩散的寒冷脉冲波纹 + 半透明穹顶寒风与飘雪。
  - `death_cross`（死亡十字）：参考 Noita 死亡十字，电青-深靛蓝-纯白高能四臂正十字 + 中央收束准星蓄能圆环 + 四臂清晰判定边界与爆裂星芒。
  - `flashback`（闪回）：全新地面三段式倒计时锚点（100% 满格 12 段薄荷青刻度环 → 50% 顺时针消隐半圈 + 内收细环 → 15% 仅余末两格炽白高亮 + 向心坍缩回旋星核与垂直传送光柱）。
  - `torch`（常明火炬）：手持斜立态与地面平躺态双展示，在既有《织法之杖》木柄铜箍红晶杖头上自然燃起暖橙-金黄-奶白常明圣火与上浮火星。
  - `tiny_ghost`（小幽灵）：全新原创饥荒手绘呆萌微忧郁小幽灵，左侧为惯性环绕伴飞待机态，右侧为亮瞳聚灵反击射出冰青灵魂弹的攻击动画态；零地面阴影。
- 规范遵循：`docs/art/00_美术任务流程.md`、`docs/26_饥荒原版画风与生图基础规范.md`、`docs/art/01_宣传图规范.md`、`docs/DST生图基础提示词.txt`。
- 参考图分工：
  - 图 1：`assets_src/projectiles/concepts_five_spells_20261213/references/heavy_orb_concept_c.jpg`（稀树草原 3/4 俯视视角与手绘墨线基准）；
  - 图 2（`torch` 为图 3）：本轮对应新卡面主图 `assets_src/spell_card_subjects/seven_new_spells_20261213/<id>-01.png`（保证卡面与世界视觉高度统一）；
  - `torch` 图 2：`assets_src/art_v2/heads.png`（对齐现有法杖杖头与铜箍比例结构）。
- 本地工具调用：`D:/Projects/AI/open_xiaoai/local-imagegen/imagegen.py edit`，模型 `gpt-image-2.6-sunburst`，尺寸 `1536x1024`，质量 `medium`，背景 `opaque`，格式 `png`。
- 总览拼图：`concepts_overview.png`。

## API 用量明细

| 文件 | 模型 | 文本输入 | 图片输入 | 图片输出 | 合计 tokens | 记录文件 |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| `cursed_orb-concept-01.png` | `gpt-image-2.6-sunburst` | 1,783 | 2,032 | 1,132 | 4,947 | `cursed_orb-concept-01.png.json` |
| `swapper-concept-01.png` | `gpt-image-2.6-sunburst` | 1,702 | 2,032 | 1,132 | 4,866 | `swapper-concept-01.png.json` |
| `freeze_field-concept-01.png` | `gpt-image-2.6-sunburst` | 1,729 | 2,032 | 1,132 | 4,893 | `freeze_field-concept-01.png.json` |
| `death_cross-concept-01.png` | `gpt-image-2.6-sunburst` | 1,718 | 2,032 | 1,132 | 4,882 | `death_cross-concept-01.png.json` |
| `flashback-concept-01.png` | `gpt-image-2.6-sunburst` | 1,788 | 2,032 | 1,132 | 4,952 | `flashback-concept-01.png.json` |
| `torch-concept-01.png` | `gpt-image-2.6-sunburst` | 1,862 | 3,568 | 1,132 | 6,562 | `torch-concept-01.png.json` |
| `tiny_ghost-concept-01.png` | `gpt-image-2.6-sunburst` | 1,750 | 2,032 | 1,132 | 4,914 | `tiny_ghost-concept-01.png.json` |
| **合计** | — | **12,332** | **15,760** | **7,924** | **36,016** | — |

## 状态

- **当前仅完成概念对照图并提交等待用户审计确认**；
- 尚未生成透明拆解图集（`split_atlases`）、尚未修改任何游戏代码（`mod/`）或运行资源。待用户确认方向与微调点后，再推进透明拆件图集制作及代码/玩法改动落地。


---

## R2 风格重构（贴合本模组已有概念图与饥荒原版画风 · 2026-12-13）

- 调整依据：以本模组既有通过概念图（`heavy_orb_concept_c.jpg`、`end_beam-concept-01.png`、`deer_decoy-concept-01.png`、`moon_fall-concept-01.png`）与本轮 R2 卡面主图（`*-02.png`）联合约束画风。
  - **死亡十字**：彻底去掉背后圆环，仅留纯粹无厚黑框的电青白能量正十字。
  - **小幽灵**：按用户确认改为**远程反击攻击**（瘦削哥特饥荒小魂灵 + 抬手射出轻盈淡青白灵魂飞弹）。
  - **闪回**：改用粗糙薄石环 + 平滑顺时针消隐的青玉流光弧（彻底去科幻 LED 格块）。
  - **冰冻领域**：去掉光滑透明玻璃罩，改用贴地轻盈霜纹环 + 稀疏粗糙冰晶 + 寒风与雪花（注：底部中心略残留一丝参考图鹿角分叉感，后续出透明拆件图集时统一收整为纯霜刺）。
  - **换位弹**：去掉科幻金属双环，改为轻盈通透的白青星尘直尾光弹。
  - **诅咒球**：哑光暗猩红-黑褐噩梦球 + 轻薄暗红黑咒雾尾迹 + 极简哥特竖瞳咒印。
  - **常明火炬**：对齐饥荒原版火把/火球尖锐瘦削的焦橙火焰，保留手持与落地双态。
- 总览拼图：`concepts_overview_r2.png`。

| 文件 | 模型 | 文本输入 | 图片输入 | 图片输出 | 合计 tokens | 记录文件 |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| `cursed_orb-concept-02.png` | `gpt-image-2.6-sunburst` | 1,711 | 2,032 | 1,132 | 4,875 | `cursed_orb-concept-02.png.json` |
| `swapper-concept-02.png` | `gpt-image-2.6-sunburst` | 1,733 | 2,560 | 1,132 | 5,425 | `swapper-concept-02.png.json` |
| `freeze_field-concept-02.png` | `gpt-image-2.6-sunburst` | 1,778 | 2,560 | 1,132 | 5,470 | `freeze_field-concept-02.png.json` |
| `death_cross-concept-02.png` | `gpt-image-2.6-sunburst` | 1,732 | 2,560 | 1,132 | 5,424 | `death_cross-concept-02.png.json` |
| `flashback-concept-02.png` | `gpt-image-2.6-sunburst` | 1,830 | 2,560 | 1,132 | 5,522 | `flashback-concept-02.png.json` |
| `torch-concept-02.png` | `gpt-image-2.6-sunburst` | 1,786 | 3,568 | 1,132 | 6,486 | `torch-concept-02.png.json` |
| `tiny_ghost-concept-02.png` | `gpt-image-2.6-sunburst` | 1,813 | 2,560 | 1,132 | 5,505 | `tiny_ghost-concept-02.png.json` |
| **R2 合计** | — | **12,383** | **18,400** | **7,924** | **38,707** | — |


---

## R3 定向修订（发光去火光晕 + 闪回纯能量 + 换位弹温和化 + 死亡十字去斜分叉与预警 · 2026-12-13）

- 其余 3 张（`cursed_orb-concept-02`、`freeze_field-concept-02`、`tiny_ghost-concept-02`）已获用户保留。
- 仅定向重绘以下 4 张，综合总览见 `concepts_overview_r3.png`：
  - `torch-concept-03.png`（「发光」）：左侧手持水晶杖头 + 右侧落地木制杖头，均呈现柔和暖金微光晕与极稀疏星尘，无火焰。
  - `flashback-concept-03.png`：彻底去掉实体石环，纯能量淡青玉菱形锚点 + 轻盈发光进度圆圈（100% → 50% → 15%），并记入支持寿命修正。
  - `swapper-concept-03.png`：参考 Noita 温和功能弹，圆润柔和纯白淡青小光球 + 轻薄点状星尘直尾 + 淡雅换位微闪。
  - `death_cross-concept-03.png`：彻底去圆环与四个 45° 斜向分叉，左右展示「贴地正交预警过程 → 爆发打击」两阶段。

| 文件 | 模型 | 文本输入 | 图片输入 | 图片输出 | 合计 tokens | 记录文件 |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| `torch-concept-03.png` | `gpt-image-2.6-sunburst` | 1,842 | 3,568 | 1,132 | 6,542 | `torch-concept-03.png.json` |
| `flashback-concept-03.png` | `gpt-image-2.6-sunburst` | 1,803 | 3,568 | 1,132 | 6,503 | `flashback-concept-03.png.json` |
| `swapper-concept-03.png` | `gpt-image-2.6-sunburst` | 1,704 | 2,560 | 1,132 | 5,396 | `swapper-concept-03.png.json` |
| `death_cross-concept-03.png` | `gpt-image-2.6-sunburst` | 1,835 | 2,544 | 1,132 | 5,511 | `death_cross-concept-03.png.json` |
| **R3 概念图合计** | — | **7,184** | **12,240** | **4,528** | **23,952** | — |


---

## R4 局部修订（发光双态法杖直轴对齐 · 2026-12-13）

- 参照 `assets_src/art_v2/assembly_preview.png` 的 `01 medium`（红晶）与 `02 medium`（双叉木头）直轴同心结构修正 `torch-concept-03.png` 杖头歪斜问题，输出 `torch-concept-04.png`；综合总览见 `concepts_overview_r4.png`。
- API 用量：`torch-concept-04.png`（`gpt-image-2.6-sunburst`）：文本输入 `1,907`，图片输入 `4,024`，图片输出 `1,132`，合计 `7,063` tokens（记录：`torch-concept-04.png.json`）。


---

## R5 刚体像素级直轴锁定（发光世界概念图 · 2026-12-13）

- 直接采用 `assets_src/art_v1/runtime/nw_parts` 真实部件拼装 `01 medium`（18° 手持）与 `02 medium`（74° 地面平躺）刚体蓝图作为图 1，锁定双杖零折角同轴结构，输出 `torch-concept-05.png`（已叠加单直线轴校验，两杖均完全共线无折角）；综合总览见 `concepts_overview_r5.png`。
- API 用量：`torch-concept-05.png`（`gpt-image-2.6-sunburst`）：文本输入 `1,753`，图片输入 `4,080`，图片输出 `1,132`，合计 `6,965` tokens（记录：`torch-concept-05.png.json`）。
