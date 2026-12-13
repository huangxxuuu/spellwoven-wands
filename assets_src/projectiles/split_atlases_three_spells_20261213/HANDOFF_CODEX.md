# 三种法术卡特效视觉重构 · 开发交接文档（供 Codex 接续开发）

> 适用项目：《饥荒联机版》「织法之杖」模组（`D:\Projects\AI\dst_mod`）
> 涉及法术（共 3 张，含各自碰撞/定时触发变体）：
> - **散弹 `scatter`**（共用外观变体：`scatter_hit`、`scatter_timer`）
> - **火焰弹 `fire`**（共用外观变体：`fire_hit`、`fire_timer`）
> - **冰霜弹 / 寒冰弹 `frost`**（共用外观变体：`frost_hit`、`frost_timer`）
>
> 交接日期：2026-12-13

---

## 1. 当前状态与边界

- **已完成（均经用户逐阶段审计确认）**：
  1. 既有参数与显示入口核对（`mod/scripts/nw/constants/projectiles.lua`、`mod/scripts/nw/constants/native.lua`、`mod/scripts/prefabs/nw_projectile.lua`）。
  2. Noita 原版演示 GIF（来自 `https://noita.wiki.gg`，`30ms/帧`）逐帧提取与运动语法分析。
  3. 三张法术卡定稿概念对照图（`assets_src/projectiles/concepts_three_spells_20261213/`）。
  4. 三张 `1536×1024`（`4 列 × 3 行`，12 格，名义格 `384×341` px）真透明 RGBA PNG 正式拆解图集与多背景（白 / 中灰红格 / 草原 / 雪地小图）+ Alpha 质检（`assets_src/projectiles/split_atlases_three_spells_20261213/`）；已核验全部 36 格在 `build_painted_flights.py` 的 `alpha >= 24` 墨迹阈值下均非空且网格/边框触碰像素均为 `0`。
- **用户本轮明确确认的设计约束（必须严格遵守）**：
  1. **不添加任何地面阴影、地面掠痕或地面光池**：三张拆解图集全部 36 格已彻底去除贴地阴影，接入实现时也**不要**为这三张投射物添加地面阴影实体或贴地光池。
  2. **火焰弹保留深暗红褐手绘墨线火舌外轮廓**：主火沿用已确认的手绘粗细变化深暗红褐墨线，不去掉外描边，以保证雪地与亮背景下的高辨识度。
  3. **寒冰弹严格水平 `0°` 朝右并突出高速 2 穿感**：拆解图集已将冰锥校平为水平 `0°`（`+X`），接入时走 128 向位移定向与高速穿透反馈。
- **尚未开始（移交 Codex）**：
  - 未编写 `tools/painted_rigs/{scatter,fire,frost}.py`、未扩展 `tools/build_painted_flights.py` 切片编译 `.tex` / `.zip` 动画包；
  - 未新增 `mod/scripts/nw/constants/visuals/{scatter_vfx,fire_vfx,frost_vfx}.lua` 与粒子逻辑、未注册到 `mod/scripts/nw/flight_vfx.lua` 及粒子工坊 `mod/scripts/nw/particle_studio.lua`；
  - 未修改任何正式 Mod 代码、未同步本地安装、未创建或执行任何测试。

---

## 2. 必读规范与设计文档路径

- 项目协作入口与测试限制：`D:\Projects\AI\dst_mod\AGENTS.md`
- 特效设计与重构主规范：`D:\Projects\AI\dst_mod\docs\法术卡特效设计与重构规范.md`
- 上一批 5 卡（工程管道范本）交接：`D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_five_spells_20261213\HANDOFF_CODEX.md`
- 本批三卡概念图与记录：`D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_three_spells_20261213\README.md`
- 本批三卡拆件图集与 QA：`D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_three_spells_20261213\README.md`

---

## 3. 三张法术卡定稿本地素材路径总表

> 注意：寒冰弹请严格采用清底雾去杂点派生图 `frost-split-atlas-01-clean.png`，**勿用**未清底雾的原始返回图 `frost-split-atlas-01.png`（保留作源图审计依据）。

| 法术（ID） | 定稿概念参考图（氛围/配色/比例基准） | 最终采用拆件图集（`1536×1024` 4×3 RGBA） | QA 预览与 Noita 逐帧参考 |
| --- | --- | --- | --- |
| **散弹** (`scatter`) | `D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_three_spells_20261213\scatter-concept-01.png` | `D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_three_spells_20261213\scatter-split-atlas-01.png` | QA：`qa\scatter-qa-white-grey-savanna.png`、`qa\scatter-qa-small-savanna-snow.png`<br>Noita：`concepts_three_spells_20261213\references\noita_triplicate_shot2_frames.png` |
| **火焰弹** (`fire`) | `D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_three_spells_20261213\fire-concept-01.png` | `D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_three_spells_20261213\fire-split-atlas-01.png` | QA：`qa\fire-qa-white-grey-savanna.png`、`qa\fire-qa-small-savanna-snow.png`<br>Noita：`concepts_three_spells_20261213\references\noita_fireball_shot1_frames.png`、`noita_firebolt_shot1_frames.png` |
| **寒冰弹** (`frost`) | `D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_three_spells_20261213\frost-concept-01.png` | `D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_three_spells_20261213\frost-split-atlas-01-clean.png` | QA：`qa\frost-clean-qa-white-grey-savanna.png`、`qa\frost-qa-small-savanna-snow.png`<br>Noita：`concepts_three_spells_20261213\references\noita_iceball_shot1_frames.png` |

---

## 4. Noita 原版逐帧运动依据（只借鉴运动节奏，不改饥荒画风）

以下观察均来自 `https://noita.wiki.gg` 原版 `Spelldemo_*.gif`（`30ms/帧`，已保存逐帧图板于 `concepts_three_spells_20261213/references/`）：

1. **散弹 ← `Spelldemo_triplicate_bolt.gif`（Shot 2：F024–F030）**：
   - F024 出膛首帧在杖口给 `1–2` 帧极短促闪光，三枚紧凑短弹以清晰扇形散开；
   - F025–F026 尾迹极短（约 `1.8–2.2` 倍弹长）、紧束笔直，后段仅存活约 `60–90ms` 即断开成 2–3 颗极细残点并迅速熄灭，确保多弹扇面绝不糊成一团；
   - F028–F030 命中只做干脆清脆的短冲击星芒＋碎屑（约 `90–150ms` 内彻底清空）。
2. **火焰弹 ← `Spelldemo_fireball.gif`（F027–F051）辅以 `Spelldemo_firebolt.gif`（F009–F028）**：
   - 前端保持高亮度白黄热核，外缘火舌动态翻卷；紧贴弹头后方 `1–2` 弹宽内不断脱出次级橙红火泡，再衔接焦黑煤烟缕与成串橙红火星；
   - 脱体火泡、煤烟与火星留在世界空间**微微向上热浮**（对照原版 `torchfire_cawnival` 三层逻辑），色温三段衰减（白黄 → 橙红 → 焦黑烟＋暗红火星），滞留约 `0.24–0.42s`；
   - 命中克制为紧凑火芯闪＋火舌与余烬雨溅射（**绝不画范围爆炸大圆环**，避免误导为带了 `explosion` 修饰卡）。
3. **寒冰弹 ← `Spelldemo_iceball.gif`（F027–F051）**：
   - 高速直线飞行，前端纯冰白极亮，路径后方脱出锯齿感冰青霜雾与细碎菱形冰晶，全程洁净无黑烟；
   - 与火焰弹“热浮向上”相反，脱体寒霜冷雾与碎冰晶在世界空间**微微向下沉降**并分批淡出（约 `0.24–0.42s`）；
   - 每次命中（含先天 2 次穿透）在接触点做锐白冰芒短闪＋穿透月牙霜弧＋菱形冰屑脆裂四溅（**不把命中画成必冻冰块**，实际冻结交由目标冻抗与原生冻结态表现）。

---

## 5. 三张法术卡 12 格精确规格、实测边界与实现要点

> 三张图集统一规格：`1536×1024`（4 列 × 3 行，名义格 `384×341` px），真透明 RGBA PNG；所有横向部件严格水平 `0°` 朝右（`+X`）；**零地面阴影**。
> 下表中 `ink` 为 `build_painted_flights.py` 同口径（`alpha >= 24`）在单格局部坐标系 `[0..384, 0..341]` 下实测边界 `(left, top, right, bottom)`。

### 5.1 散弹（`scatter` · 「燧金三楔弹」）

- **玩法参数（保持原样）**：`count = 3`，`angles = {-14, 0, 14}`，`speed = 19`，`lifetime = 0.54s`（直线 `10.26` 单位），`damage = 12×3`。
- **关键工程要点**：
  - 3 枚同发时可按 `GUID % 3` 或发射序号分别选用 `[1,1]` / `[1,2]` / `[1,3]` 作为主体（或以 3 帧慢切微闪），消除三弹同构感；
  - 飞行尾迹长度要短（常速约 `1.8–2.2` 个弹头宽，内尾寿命约 `0.07–0.09s`，外层碎砾与火花寿命 `0.09–0.14s`），保证搭配双重/三重施法（6–9 枚同屏）时清晰利落不爆预算；
  - `[2,4]` 出膛三束短闪可在单发发射初期（或首帧 `age < 0.06s`）于起手端短闪一次（若同帧三弹重叠，可只让中心弹或按低 alpha 轻叠避免过曝）。
- **12 格索引与 `painted_rigs/scatter.py` 建议**：

| 格位 | 建议命名 | 实测 `ink (a>=24)` | 用途与切分/动画建议 |
| --- | --- | --- | --- |
| `[1,1]` | `head_a` | `(61, 95, 353, 271)` | 主体变体 A（枢点建议靠重心偏前约 `x=215, y=183`，与 B/C 对齐） |
| `[1,2]` | `head_b` | `(57, 97, 352, 271)` | 主体变体 B（与 A 同枢点，打散三弹同构） |
| `[1,3]` | `head_c` | `(47, 99, 345, 271)` | 主体变体 C（与 A 同枢点） |
| `[1,4]` | `tip_glint` | `(123, 144, 324, 229)` | 独立前端炽热尖芒高光（叠加于楔尖，随飞行微幅呼吸/提亮） |
| `[2,1]` | `tail_a` | `(39, 135, 359, 200)` | 主尾紧束破风短尾 A（可入 `tail` 粒子条或贴尾分段，紧随不漂移） |
| `[2,2]` | `tail_b` | `(65, 150, 331, 182)` | 破风细尾 B（可与 `tail_a` 组成 2 格 `tail` 粒子条，尾段/低预算切换） |
| `[2,3]` | `tail_dash` | `(73, 149, 319, 197)` | 破风断尾微划（可拆入 `dust` 或尾端断裂残点） |
| `[2,4]` | `muzzle_flash` | `(126, 101, 321, 228)` | 出膛扇形三束短闪（起手 1–2 帧瞬闪后隐去） |
| `[3,1]` | `gravel` | `(108, 88, 282, 242)` | 3 颗分离深褐碎石砾（建议用 `SUBPARTS` 裁出 2 颗入 `dust` 粒子条） |
| `[3,2]` | `spark_dots` | `(99, 99, 290, 203)` | 3 颗分离亮金细火花（建议用 `SUBPARTS` 裁出 2 颗与碎砾组成 4 格 `dust` 粒子条） |
| `[3,3]` | `hit_flash` | `(80, 48, 316, 254)` | 命中帧 1：干脆 6 芒冲击星芒闪（`0.00–0.07s`） |
| `[3,4]` | `hit_shards` | `(75, 56, 313, 248)` | 命中帧 2：琥珀碎砾与火花放射迸散（`0.05–0.16s`，配局部粒子爆发） |

### 5.2 火焰弹（`fire` · 「炽核卷焰弹」）

- **玩法参数（保持原样）**：`count = 1`，`speed = 12`（偏慢），`lifetime = 1.35s`（直线 `16.2` 单位），`damage = 10` + 蒸发潮湿 + 点燃后 `5 × 4s` 灼烧。
- **关键工程要点**：
  - `[1,1]`、`[1,2]`、`[1,3]` 实测右尖端对齐在 `x = 368–369`，以三帧 `10–15 fps`（如每帧 2–3 tick）循环即可呈现极具张力的手绘火舌翻卷，再叠加 `[1,4]` 炽白热核做轻微呼吸缩放（Additive / Bloom，不压死外焰深暗红褐墨线）；
  - 尾迹分清 **近火端脱体火泡**（`[2,1]`/`[2,2]`，短寿约 `0.16–0.22s`，小幅向上热浮并快速收缩）与 **后段焦黑卷烟**（`[2,3]`/`[2,4]`，较长寿约 `0.30–0.42s`，预乘/普通透明混合、不发光、微微向上热浮并略放大淡出）；
  - 外层点缀为 `[3,1]` 亮橙火星与 `[3,2]` 微焦炭屑，赋予向上的世界空间热浮速度（正 Y 或微抬屏幕 Y）和较高阻力，少数火星延寿至 `0.40s` 错开熄灭；
  - 命中播放 `[3,3] → [3,4]` 烈焰溅射＋短促火星爆发，**严禁表现成大范围爆炸**；实际点燃与持续灼烧交由目标原生燃烧逻辑。
- **12 格索引与 `painted_rigs/fire.py` 建议**：

| 格位 | 建议命名 | 实测 `ink (a>=24)` | 用途与切分/动画建议 |
| --- | --- | --- | --- |
| `[1,1]` | `head_1` | `(36, 92, 369, 290)` | 完整火舌弹头帧 1（三帧尖端对齐 `x=369`，统一枢点约 `x=225, y=191`） |
| `[1,2]` | `head_2` | `(24, 81, 369, 282)` | 完整火舌弹头帧 2（与帧 1 同枢点，上下火舌交错甩动） |
| `[1,3]` | `head_3` | `(16, 89, 368, 291)` | 完整火舌弹头帧 3（与帧 1 同枢点） |
| `[1,4]` | `core_glow` | `(67, 119, 336, 250)` | 独立炽白热核光团（叠加前端做呼吸提亮，无黑描边） |
| `[2,1]` | `puff_a` | `(41, 84, 357, 258)` | 脱体暗橙收缩火泡 A（入 `tail` 粒子条，近弹头生成） |
| `[2,2]` | `puff_b` | `(72, 102, 330, 233)` | 冷却朱红零散火屑瓣 B（可整格或 `SUBPARTS` 取单瓣入 `tail`/`dust`） |
| `[2,3]` | `smoke_a` | `(28, 69, 358, 263)` | 焦黑手绘卷烟 A（与 `smoke_b`、`puff_a`、`puff_b` 可组成 4 格 `tail` 粒子条，靠出生 UV 分流近火/后烟） |
| `[2,4]` | `smoke_b` | `(19, 70, 351, 237)` | 尾段稀薄散烟 B（预乘/普通透明，热浮扩张淡出） |
| `[3,1]` | `embers` | `(95, 100, 306, 224)` | 3 颗分离明黄亮橙热浮火星（`SUBPARTS` 裁出 2 颗入 `dust` 粒子条） |
| `[3,2]` | `char_bits` | `(104, 119, 279, 214)` | 分离微焦炭屑与暗红余烬（`SUBPARTS` 裁出 2 颗与火星组成 4 格 `dust` 粒子条） |
| `[3,3]` | `hit_flash` | `(51, 62, 323, 240)` | 命中帧 1：紧凑非爆炸型火芯尖舌闪（`0.00–0.09s`） |
| `[3,4]` | `hit_splash` | `(37, 76, 329, 240)` | 命中帧 2：卷曲火舌、淡烟与火星四溅（`0.07–0.22s`，配余烬粒爆） |

### 5.3 寒冰弹 / 冰霜弹（`frost` · 「锐棱霜锥」）

- **玩法参数（保持原样）**：`count = 1`，`speed = 21`（高速），`lifetime = 0.8s`（直线 `16.8` 单位），`damage = 8`，**先天 `pierce = { hits = 2 }`**，每次命中灭火并施加 `0.55` 寒冷值。
- **关键工程要点**：
  - `[1,1]` 与 `[1,2]` 实测边界近乎完全重合（`(50,98,376,296)` vs `(50,98,375,296)`），严格水平 `0°` 朝右；飞行时在两帧间轻快切换（如每 4–5 tick 切一帧）呈现高速冷冽反光，外叠 `[1,3]` 破空寒气薄弧与 `[1,4]` 尖端冷光锋芒；
  - 尾迹做与火焰弹截然相反的物理表现：**干净无黑烟**，主尾 `[2,1]`/`[2,2]`/`[2,3]` 寒霜冷雾带在世界空间**微微向下沉降**（负 Y 速度约 `-0.25～-0.45` 单位/秒，寿命 `0.24–0.34s`），外层 `[3,1]` 菱形碎冰晶与 `[3,2]` 冰白霜花微粒随冷气下坠飘散（寿命 `0.28–0.42s`）；
  - **穿透与终末命中区分**：首次穿透（`hits_left > 0`）或每次接触时在命中点沿飞行方向叠播 `[2,4]` 穿透冷气月牙弧 + `[3,3]` 锐白冰芒短闪 + 少量 `[3,1]` 冰屑粒子，弹体不中断继续疾飞；末次命中补播完整 `[3,4]` 菱形冰屑四溅；落空自然收束无命中闪；不画必冻冰雕。
- **12 格索引与 `painted_rigs/frost.py` 建议**（输入图：`frost-split-atlas-01-clean.png`）：

| 格位 | 建议命名 | 实测 `ink (a>=24)` | 用途与切分/动画建议 |
| --- | --- | --- | --- |
| `[1,1]` | `head_1` | `(50, 98, 376, 296)` | 锐棱冰锥帧 1（严格水平 `0°`，统一枢点约 `x=218, y=197`） |
| `[1,2]` | `head_2` | `(50, 98, 375, 296)` | 锐棱冰锥帧 2（与帧 1 像素级对齐，切面高光与冰裂纹微闪） |
| `[1,3]` | `wind_arc` | `(140, 113, 344, 269)` | 独立破空寒气前缘薄弧（套在冰锥外沿，可随速度调透明度） |
| `[1,4]` | `tip_gleam` | `(42, 156, 338, 211)` | 独立冰棱冷光锋芒亮条（叠加锥尖，穿透瞬间可短幅提亮） |
| `[2,1]` | `mist_a` | `(49, 119, 375, 243)` | 撕裂锯齿感寒霜冷气缕 A（入 `tail` 粒子条，近尾端，微下沉） |
| `[2,2]` | `mist_b` | `(61, 120, 351, 221)` | 淡寒霜下沉尾雾 B（与 `mist_a` 组成 2 格 `tail` 粒子条，尾段下沉淡出） |
| `[2,3]` | `mist_wisp` | `(62, 136, 322, 201)` | 消散细霜气丝（可并入 `tail` 4 格条或作轻雾点缀） |
| `[2,4]` | `pierce_arc` | `(97, 74, 346, 281)` | 穿透冷气月牙弧（先天 2 次穿透瞬间在接触点朝飞行方向张开前推） |
| `[3,1]` | `ice_shards` | `(77, 83, 331, 254)` | 3 片分离菱形碎冰晶（`SUBPARTS` 裁出 2 片入 `dust` 粒子条） |
| `[3,2]` | `frost_motes` | `(85, 112, 302, 228)` | 4 颗分离冰白霜花微粒（`SUBPARTS` 裁出 2 颗与碎冰晶组成 4 格 `dust` 粒子条） |
| `[3,3]` | `hit_flash` | `(77, 55, 340, 268)` | 命中/穿透帧 1：锐白多角冰芒短闪（`0.00–0.08s`） |
| `[3,4]` | `hit_shatter` | `(50, 84, 341, 260)` | 命中/穿透帧 2：菱形冰屑与霜尘脆裂四溅（`0.06–0.22s`，配冰屑下沉粒爆） |

---

## 6. 项目现有工程管道与推荐接入路径

上一批 `gust` / `spore_ball` / `grow_orb` / `heal_bolt` 已经在项目内建立好了一套可直接复用的 4×3 图集编译与客户端 VFX 管道，推荐直接沿用：

1. **离线切片与编译管道**：
   - `tools/build_painted_flights.py`：支持直接读取 `1536×1024` 的 4×3 RGBA 图集（可扩展多目录映射，把 `split_atlases_three_spells_20261213` 下的 `scatter`、`fire`、`frost` 纳入），按 `tools/painted_rigs/<card>.py` 导出 128 向 `mod/anim/nw_<card>.zip` 以及 2 格/4 格粒子纹理 `mod/fx/nw_<card>_tail.tex`、`mod/fx/nw_<card>_dust.tex`。
   - 新建 rig：`tools/painted_rigs/scatter.py`、`tools/painted_rigs/fire.py`、`tools/painted_rigs/frost.py`（参照同目录下 `gust.py`、`heal_bolt.py`）。
2. **客户端运行配置与粒子逻辑**：
   - 新建视觉配置：`mod/scripts/nw/constants/visuals/scatter_vfx.lua`、`fire_vfx.lua`、`frost_vfx.lua`（复用 `mod/scripts/nw/flight_vfx_profile.lua`）。
   - 在 `mod/scripts/nw/flight_vfx.lua` 注册三张卡（`nw_projectile.lua` 已优先路由 `VFX.by_id[id]`，且自动通过 `descriptor.base` 覆盖 `scatter_hit/timer`、`fire_hit/timer`、`frost_hit/timer` 全部 9 张卡！）。
   - 核对碰撞与穿透表现入口：`mod/scripts/nw/projectiles.lua`、`mod/scripts/prefabs/nw_spell_fx.lua`，确认 `frost` 每次穿透命中都能触发接触反馈、落空不补命中闪。
3. **粒子工坊迭代与对照**：
   - 在 `mod/scripts/nw/particle_studio.lua` 注册新三卡及旧版对照（如 `nw/scatter_legacy`、`nw/fire_legacy`、`nw/frost_legacy`），并在 `particle_studio/live/preview.lua` 暴露最值得调的参数（长度、密度、热浮/下沉速率、外层碎屑比例、单层独看），便于用户实机微调验收。

---

## 7. 接入开发硬性约束（对照 `AGENTS.md` 与 `docs/法术卡特效设计与重构规范.md`）

1. **不改玩法结算**：严禁改动 `scatter`、`fire`、`frost` 及其 `_hit` / `_timer` 变体的耗蓝、冷却、回充、速度、寿命、散射角、伤害、潮湿蒸发、点燃灼烧、穿透次数、寒冷值、索敌、转向或载荷触发逻辑。
2. **零地面阴影**：三张法术均不添加任何地面阴影、地面掠痕或贴地光池。
3. **纯客户端渲染**：所有动画视觉实体、原生 `VFXEffect` 发射器、残影与命中爆发均仅在非专用服客户端创建；专用服不创建任何渲染对象，也不得扰动主机模拟 RNG。
4. **四项必查**：
   - **起手与同步**：沿用 `nw_projectile.lua` 的 `_launch_heading` 等待与 `Flight.face_launch` / `Flight.face_trail`，杜绝独立专服客户端首帧竖弹或反弹；不把弹头移离真实位置。
   - **尺寸适配**：兼容 `shrink_shot`（最低 `0.1×`，显示下限按项目既有规则）与多张 `giant_shot`（最高 `5×` / `7.5×`），缩放时不让旧尾迹整段跳变。
   - **受光与雪地可读性**：沿用 `nw/projectile_glow.lua` 逐点受光规则，自发光不额外照亮世界；在草原、夜间/暗区、夜视与冬季雪地（关闭泛光后）均应清晰可辨。
   - **预算与回收**：接入 `nw/trail_budget.lua`，密集施法（尤其是散弹叠多重/重复施法）优先缩减点缀碎屑与尾雾，保留弹头主体；弹体提前移除或世界卸载时释放所有发射器、任务和监听，离体粒子自然消散。
5. **测试限制**：严格遵守 `AGENTS.md`——**没有用户主动、明确要求测试时，不得自行创建或执行任何测试**。
