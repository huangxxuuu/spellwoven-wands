# 三种法术概念对照图（散弹、火焰弹、寒冰弹 · 2026-12-13）

- 对应目标法术：
  - **散弹** `scatter`（含变体 `scatter_hit`、`scatter_timer`）
  - **火焰弹** `fire`（含变体 `fire_hit`、`fire_timer`）
  - **冰霜弹 / 寒冰弹** `frost`（含变体 `frost_hit`、`frost_timer`）
- Prompt 组装严格遵循 `docs/art/00_美术任务流程.md`、`docs/26_饥荒原版画风与生图基础规范.md`、`docs/art/01_宣传图规范.md` 与 `docs/DST生图基础提示词.txt`（基础风格段 + A 宣传图 + 通用构图 + 单卡主题 + 参考图职责 + 避免项），实际提交 UTF-8 正文见 `scatter.prompt.txt`、`fire.prompt.txt`、`frost.prompt.txt`。
- 参考图职责：
  - 图 1：`assets_src/projectiles/concepts_five_spells_20261213/references/heavy_orb_concept_c.jpg`（仅作横幅构图、三分之四俯视视角、稀树草原地面与草纹密度、饥荒手绘墨线粗细参考；不复制岩石球、紫配色与紫烟）。
  - 图 2：`assets_src/spell_cards_composed/v1/album/{scatter,fire,frost}.png`（仅作各卡造型轮廓、切面与核心配色身份参考；不画牌框、纸面与卡片排版）。
- Noita 原版逐帧参考（来自 `https://noita.wiki.gg`，30ms/帧，留存于 `references/`）：
  - `references/noita_triplicate_shot2_frames.png`（`Spelldemo_triplicate_bolt.gif` F021–F035）
  - `references/noita_fireball_shot1_frames.png`（`Spelldemo_fireball.gif` F027–F051）
  - `references/noita_firebolt_shot1_frames.png`（`Spelldemo_firebolt.gif` F009–F028）
  - `references/noita_iceball_shot1_frames.png`（`Spelldemo_iceball.gif` F027–F051）
- 本地生图工具调用：`D:/Projects/AI/open_xiaoai/local-imagegen/imagegen.py edit`，模型 `gpt-image-2.6-sunburst`，尺寸 `1536x1024`，质量 `medium`，背景 `opaque`。

## API 用量明细

| 文件 | 模型 | 文本输入 | 图片输入 | 图片输出 | 合计 tokens | 记录文件 |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| `scatter-concept-01.png` | `gpt-image-2.6-sunburst` | 1,681 | 2,032 | 1,132 | 4,845 | `scatter-concept-01.png.json` |
| `fire-concept-01.png` | `gpt-image-2.6-sunburst` | 1,742 | 2,032 | 1,132 | 4,906 | `fire-concept-01.png.json` |
| `frost-concept-01.png` | `gpt-image-2.6-sunburst` | 1,761 | 2,032 | 1,132 | 4,925 | `frost-concept-01.png.json` |

## R1 概念图自检

| 图 | 符合方案与规范 | 待用户确认 / 可选微调点 |
| --- | --- | --- |
| `scatter-concept-01.png` | 暖琥珀金褐多棱燧楔忠实延续牌面；三弹 `-14°/0°/+14°` 扇面展开清晰；短锐金白+焦棕破风尾与零星碎砾火星克制利落；地面短墨掠影轻快 | 三枚弹头切面略显同构（拆解图集阶段可通过 4–6 帧旋转/闪光微差打散） |
| `fire-concept-01.png` | 炽白鹅黄无框热核 + 翻卷舔舐橙红火舌 + 脱体暗橙火泡 + 半透明焦黑煤烟缕 + 向上热浮火星 + 地面暖橙光池，色温与燃烧重量感完整 | 主火最外缘深红褐墨线偏硬朗（偏手绘实体感）；若想更贴近原版火杖/营火通透流动感，R2 可减淡/去掉最外黑褐描边 |
| `frost-concept-01.png` | 长尖主冰棱 + 上下后掠副冰棘翼忠实延续牌面；冰白-冰青-冷蓝灰切面硬脆干净；破空霜线 + 下沉冰青霜气（无黑烟）+ 菱形碎冰晶与霜粉，高速穿透感极强 | 概念图中冰锥略带约 10° 仰角；确认方向后出拆解图集时将严格对齐水平 0° 锚点 |

## 状态

- 当前仅完成概念图与方案设计，**等待用户审计确认**。
- 尚未生成拆解图集、尚未编写 Codex 开发交接文档、未修改任何游戏代码或运行资源。
