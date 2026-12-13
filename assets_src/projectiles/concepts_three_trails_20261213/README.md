# 三种元素轨迹修饰卡概念对照图（火焰轨迹、清水轨迹、闪电轨迹 · 2026-12-13）

- 目标法术（均为持续 `2s`、接触半宽 `0.35` 单位的地面路径修饰卡，支持三者叠装共存）：
  - **火焰轨迹** `fire_trail`（火伤 `1/s` + 持续接触 `1.5s` 点燃）
  - **清水轨迹** `water_trail`（每 `0.5s` 为目标与农田补水，同一弹体重叠农田只计一份）
  - **闪电轨迹** `lightning_trail`（每 `1s` 触发短时无伤麻痹电击 `electrocute`）
- Prompt 组装遵循 `docs/art/00_美术任务流程.md`、`docs/26_饥荒原版画风与生图基础规范.md`、`docs/art/01_宣传图规范.md` 与 `docs/DST生图基础提示词.txt`，正文见 `*.prompt.txt`。
- 参考图分工：
  - `fire_trail`：图 1 `heavy_orb_concept_c.jpg`（草原视角与墨线基准）+ 图 2 `fire-concept-01.png`（新版火焰弹火系家族语言）+ 图 3 `album/fire_trail.png`（立式摇曳火舌牌面身份）。
  - `water_trail`：图 1 `heavy_orb_concept_c.jpg`（草原视角基准）+ 图 2 `album/water_trail.png`（清透亮青蓝水滴与奶白高光牌面身份）。
  - `lightning_trail`：图 1 `heavy_orb_concept_c.jpg`（草原视角基准）+ 图 2 `chain_lightning-concept-02.png`（新版连锁闪电无黑边白紫电系家族语言）+ 图 3 `native_electric_clean.png`（原版无黑边电弧/缠绕电丝/火花笔触）。
- 调用参数：`D:/Projects/AI/open_xiaoai/local-imagegen/imagegen.py edit`，`gpt-image-2.6-sunburst`，`1536x1024`，`quality medium`，`background opaque`。

## API 用量明细

| 文件 | 模型 | 文本输入 | 图片输入 | 图片输出 | 合计 tokens | 记录文件 |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| `fire_trail-concept-01.png` | `gpt-image-2.6-sunburst` | 1,799 | 3,568 | 1,132 | 6,499 | `fire_trail-concept-01.png.json` |
| `water_trail-concept-01.png` | `gpt-image-2.6-sunburst` | 1,711 | 2,032 | 1,132 | 4,875 | `water_trail-concept-01.png.json` |
| `lightning_trail-concept-01.png` | `gpt-image-2.6-sunburst` | 1,824 | 3,174 | 1,132 | 6,130 | `lightning_trail-concept-01.png.json` |

## R1 自检

| 图 | 符合方案与家族统一性 | 待用户确认点 |
| --- | --- | --- |
| `fire_trail-concept-01.png` | 与新版火焰弹完全同源：白黄无框热核 + 橙红手绘深暗红褐墨线立式火舌 + 焦黑卷曲煤烟 + 上浮火星，左侧自然衰减收矮 | 底层「焦灼炭缝带」为贴地元素痕迹（非阴影），确认拆解图集是否保留该层 |
| `water_trail-concept-01.png` | 彻底摆脱旧版灰暗泥潭感：清透亮青蓝水洼＋轻盈深青蓝墨边＋奶白反光条＋牌面同款晶莹落滴＋轻巧水花冠与同心涟漪，清爽可读 | 无明显偏差；拆解图集将按现有 `elemental_trail_visual.lua` 四件套（水洼/落滴/水冠/涟漪）加细溅水珠精确拆层 |
| `lightning_trail-concept-01.png` | 与新版连锁闪电同源，但沿用了三节点高跃构图 | 用户反馈与连锁闪电过像、缺少贴地轨迹感 → 废弃，见下方 R2 |

## R2 修订：闪电轨迹重做为「地蚀游电径」（2026-12-13）

- 依据用户审计意见：去掉 `chain_lightning-concept-02.png` 三节点高跃参考，改用 `fire_trail-concept-01.png`（仅借狭长连贯贴地路径构图与透视）＋ `native_electric_clean.png`（无黑边纯发光细电丝与飞溅电火花笔触）重新生成 `lightning_trail-concept-02.png`。
- 实际提交 Prompt：`lightning_trail.r2.prompt.txt`；调用 `imagegen.py edit`，`gpt-image-2.6-sunburst`，`1536x1024`，`medium`，`opaque`；用量 **5,143 tokens**（图 2,166 / 文 1,845 / 输出 1,132），记录见 `lightning_trail-concept-02.png.json`。
- 自检：✅ 彻底呈现「狭长连贯贴地导电轨」——底层利希滕贝格树枝状焦黑电蚀地纹带＋贴地爬行的多股细密无黑边紫白游电丝网＋低矮贴地微电火花，左弱右强衰减清晰，与高空粗烈三连跳的连锁闪电截然区分，同时与火焰轨迹/清水轨迹完美形成三元素贴地轨迹家族。

## 状态

- 当前仅完成三张概念图与分层方案，**等待用户审计确认**；尚未生成透明拆解图集、尚未编写 Codex 交接文档、未改动任何代码或游戏资源。
