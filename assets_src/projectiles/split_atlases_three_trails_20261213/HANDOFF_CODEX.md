# 三种元素轨迹修饰卡视觉重构 · 开发交接文档（供 Codex 接续开发）

> 适用项目：《饥荒联机版》「织法之杖」模组（`D:\Projects\AI\dst_mod`）
> 涉及法术（共 3 张，均为持续 `2s`、可同弹叠装的地面路径修饰卡）：
> - **火焰轨迹 `fire_trail`**（火伤 `1/s` + 持续接触 `1.5s` 点燃）
> - **清水轨迹 `water_trail`**（每 `0.5s` 为目标与农田补水）
> - **闪电轨迹 `lightning_trail`**（每 `1s` 触发短时无伤电击 `electrocute`）
>
> 交接日期：2026-12-13

---

## 1. 当前状态与边界

- **已完成（均经用户逐阶段审计确认）**：
  1. 既有机制、视觉实现与构建脚本核对（`mod/scripts/nw/elemental_trails.lua`、`mod/scripts/nw/elemental_trail_visual.lua`、`mod/scripts/prefabs/nw_elemental_trail_fx.lua`、`tools/build_elemental_trail_particles.py`）。
  2. 三张轨迹卡定稿概念对照图（`assets_src/projectiles/concepts_three_trails_20261213/`），其中闪电轨迹经用户审计后已完成 **R2 贴地重做**（`lightning_trail-concept-02.png`「地蚀游电径」，彻底区别于高空三节点跳跃的连锁闪电）。
  3. 三张 `1536×1024`（`4 列 × 3 行`，12 格，名义格 `384×341` px）真透明 RGBA PNG 正式拆解图集与多背景（白 / 中灰红格 / 草原 / 雪地小图）+ Alpha 质检（`assets_src/projectiles/split_atlases_three_trails_20261213/`）；全部 36 格网格与外框触碰像素均为 `0`，均通过 `alpha >= 24` 非空边界核验。
- **用户已确认的关键设计约束（必须严格遵守）**：
  1. **家族视觉统一**：火焰轨迹严格延续新版火焰弹（保留深暗红褐手绘墨线火舌＋无黑框白黄热核＋焦黑卷烟＋热浮火星）；闪电轨迹严格延续新版连锁闪电（全电流 **100% 无黑描边**、纯白细芯＋亮紫电晕、零紫宝石碎块）。
  2. **闪电轨迹必须体现“贴地连贯导电轨”而非高空连锁闪电**：采用狭长贴地利希滕贝格树枝状焦纹带＋平贴地面爬行的多股细密紫白游电丝网＋极低矮贴地噼啪微电弧与细电火花，严禁做成高空粗大雷柱或大白爆球。
  3. **清水轨迹自带清透蓝青配色**：不再沿用旧版灰泥水洼，已直接绘制清透亮青蓝水面＋轻盈深青蓝墨边＋奶白弧形反光条。**务必移除旧构建脚本中的 `colour_water()` 硬染色与客户端过重的蓝色叠加偏色**。
  4. **无多余实体投影阴影**：全图 36 格均为纯元素贴地痕/水迹/火舌/电丝/粒子，不添加黑色投射物投影。
- **尚未开始（移交 Codex）**：
  - 未更新 `tools/build_elemental_trail_particles.py`（或拆建新构建脚本）切片编译 `mod/anim/nw_elemental_trail_particles.zip`（或分卡纹理/粒子条）；
  - 未更新 `mod/scripts/nw/elemental_trail_visual.lua`、`mod/scripts/prefabs/nw_elemental_trail_fx.lua` 及粒子工坊预览；
  - 未修改任何正式 Mod 代码、未同步本地安装、未创建或执行任何测试。

---

## 2. 必读规范与设计文档路径

- 项目协作入口与测试限制：`D:\Projects\AI\dst_mod\AGENTS.md`
- 特效设计与重构主规范：`D:\Projects\AI\dst_mod\docs\法术卡特效设计与重构规范.md`
- 三轨迹概念图与 R2 迭代记录：`D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_three_trails_20261213\README.md`
- 三轨迹拆解图集与 QA 说明：`D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_three_trails_20261213\README.md`
- 关联家族参考交接：
  - 新版连锁闪电：`D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_five_spells_20261213\HANDOFF_CODEX.md`
  - 新版火焰弹：`D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_three_spells_20261213\HANDOFF_CODEX.md`

---

## 3. 三张轨迹卡定稿本地素材路径总表

> 注意：
> - 闪电轨迹概念图请看 **R2** `lightning_trail-concept-02.png`（**勿看**已废弃的 `lightning_trail-concept-01.png`）；
> - 清水轨迹拆解图集请采用清底噪版 `water_trail-split-atlas-01-clean.png`（`water_trail-split-atlas-01.png` 保留作原始返回源图）；
> - 彻底淘汰旧目录 `elemental_trails_grounded_review_20261210/火水原画.png` 与 `elemental_trails_review_20261210/particle-atlas.png`。

| 法术（ID） | 定稿概念参考图（氛围/铺展/衰减基准） | 最终采用拆件图集（`1536×1024` 4×3 RGBA） | QA 预览 |
| --- | --- | --- | --- |
| **火焰轨迹** (`fire_trail`) | `D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_three_trails_20261213\fire_trail-concept-01.png` | `D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_three_trails_20261213\fire_trail-split-atlas-01.png` | `qa\fire_trail-qa-white-grey-savanna.png`<br>`qa\fire_trail-qa-small-savanna-snow.png` |
| **清水轨迹** (`water_trail`) | `D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_three_trails_20261213\water_trail-concept-01.png` | `D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_three_trails_20261213\water_trail-split-atlas-01-clean.png` | `qa\water_trail-qa-white-grey-savanna.png`<br>`qa\water_trail-qa-small-savanna-snow.png` |
| **闪电轨迹** (`lightning_trail`) | `D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_three_trails_20261213\lightning_trail-concept-02.png` | `D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_three_trails_20261213\lightning_trail-split-atlas-01.png` | `qa\lightning_trail-qa-white-grey-savanna.png`<br>`qa\lightning_trail-qa-small-savanna-snow.png` |

---

## 4. 三张轨迹卡 12 格精确规格、实测边界与实现要点

> 统一规格：`1536×1024`（4 列 × 3 行，名义格 `384×341` px），真透明 RGBA PNG；下表 `ink` 为单格局部坐标系 `[0..384, 0..341]` 下 `alpha >= 24` 实测边界 `(left, top, right, bottom)`。

### 4.1 火焰轨迹（`fire_trail` · 「焦灼火径」）

- **既有机制（保持原样）**：持续 `2.0s`，接触半宽 `0.35`（带宽约 `0.70`），每 `1.0s` 造成 `1` 点火伤，持续接触 `1.5s` 后尝试点燃。
- **关键工程要点**：
  - `[1,1]`～`[1,4]` 立式火舌底根实测 `bottom = 331, 330, 331, 331`（像素级对齐），可直接喂给现有 `build_elemental_trail_particles.py` 的 `flame_frames()` 生成 16 帧平滑扫线形变动画 `flamecurl`（锚点在底根中心），保留深暗红褐手绘外墨线与白黄核心；
  - 新增底层 `OnGround` 焦灼炭缝带（`[2,1]` / `[2,2]` 旺盛段，`LAYER_BACKGROUND`）：沿 `state.heading` 铺满路径段，明确标示 `0.7` 单位有效灼烧带；临近结束（如 `remaining < 0.45s`）先撤除/压暗炭缝亮光切到 `[2,3]` 残焦带，再平滑淡出，落实规范“结束时先撤掉生效边界”；
  - `[2,4]` 低矮副火簇可分配给偶数位 `low` 火苗或尾段衰减阶段，增强路径高低起伏；
  - `[3,1]`/`[3,2]` 焦黑卷烟与 `[3,3]`/`[3,4]` 火星炭屑按低频率稀疏在火舌上方生成并向上漂浮淡出（受 `nw/trail_budget.lua` 约束，密集时最先降级烟与炭屑，保留火舌与炭缝带）。
- **12 格索引**（`fire_trail-split-atlas-01.png`）：

| 格位 | 建议命名 | 实测 `ink (a>=24)` | 渲染方向与用途 |
| --- | --- | --- | --- |
| `[1,1]` | `flame_1` | `(65, 40, 326, 331)` | `BillBoard` 立式主火舌姿态 1（送入 `flame_frames()`） |
| `[1,2]` | `flame_2` | `(58, 29, 326, 330)` | `BillBoard` 立式主火舌姿态 2 |
| `[1,3]` | `flame_3` | `(45, 25, 317, 331)` | `BillBoard` 立式主火舌姿态 3 |
| `[1,4]` | `flame_4` | `(39, 49, 347, 331)` | `BillBoard` 立式主火舌姿态 4 |
| `[2,1]` | `char_hot_a` | `(19, 135, 373, 210)` | `OnGround` 贴地焦灼炭缝带 A（带亮橙暗红缝光，水平铺展） |
| `[2,2]` | `char_hot_b` | `(12, 137, 372, 209)` | `OnGround` 贴地焦灼炭缝带 B（形态变体，水平铺展） |
| `[2,3]` | `char_cool` | `(15, 149, 369, 205)` | `OnGround` 熄灭残焦带（尾段先撤亮光过渡） |
| `[2,4]` | `flame_low` | `(62, 92, 330, 227)` | `BillBoard` 低矮副火簇（交替高低节奏或衰减态） |
| `[3,1]` | `smoke_a` | `(96, 21, 312, 319)` | `BillBoard` 热浮焦黑手绘卷烟 A（稀疏上浮） |
| `[3,2]` | `smoke_b` | `(109, 36, 262, 303)` | `BillBoard` 热浮淡散煤烟 B（稀疏上浮） |
| `[3,3]` | `embers` | `(88, 77, 261, 263)` | `BillBoard` 3 颗分离热浮明黄亮橙火星（可拆单个入 `glowember` 变体） |
| `[3,4]` | `char_bits` | `(107, 117, 263, 225)` | `BillBoard` 3 颗分离微焦炭屑与暗红余烬（可选点缀） |

---

### 4.2 清水轨迹（`water_trail` · 「清涟水径」）

- **既有机制（保持原样）**：持续 `2.0s`，接触半宽 `0.35`，每 `0.5s` 对可受潮目标与覆盖农田瓦片补水（同一弹体重叠只计一份）。
- **关键工程要点**：
  - **务必停用旧构建脚本的 `colour_water()` 染色函数，并取消 `elemental_trail_visual.lua` 中强行压暗偏蓝的 `SetMultColour(.52, .86, 1, alpha)` 与 `SetAddColour(0, .025, .18, 0)`**！新图集已自带清澈亮青蓝与奶白高光，使用中性 `{1, 1, 1, alpha}`（最多极微弱环境光协调）即可完美呈现清爽水迹；
  - `[1,1]`～`[1,4]` 实测水平跨度高度统一（`x = 16..368`），直接对应 `pool1..pool4` 沿路径平铺（`OnGround`、`LAYER_BACKGROUND`）；尾段临近蒸发时可叠/渐隐 `[2,1]` 消散小水斑；
  - 落滴流程直接升级现有 `update_drop`：`[3,1]` 尖尾水滴垂直下落 → 触面顺序播放 `[3,2] → [3,3] → [3,4]` 三帧水花冠（替代旧单帧硬缩放 `watercrown`，灵动度大幅提升！），同时地面同步展开 `[2,2]` 双层涟漪过渡到 `[2,3]` 外扩淡涟漪，可选配 `[2,4]` 零星飞溅小水珠。
- **12 格索引**（`water_trail-split-atlas-01-clean.png`）：

| 格位 | 建议命名 | 实测 `ink (a>=24)` | 渲染方向与用途 |
| --- | --- | --- | --- |
| `[1,1]` | `pool1` | `(19, 137, 368, 259)` | `OnGround` 贴地清透水洼段 1（连贯宽段） |
| `[1,2]` | `pool2` | `(19, 129, 367, 249)` | `OnGround` 贴地清透水洼段 2（波浪水湾段） |
| `[1,3]` | `pool3` | `(18, 138, 367, 248)` | `OnGround` 贴地清透水洼段 3（S 形窄流段） |
| `[1,4]` | `pool4` | `(16, 123, 366, 262)` | `OnGround` 贴地清透水洼段 4（宽润水泊段） |
| `[2,1]` | `pool_fade` | `(45, 146, 352, 201)` | `OnGround` 尾段蒸发消散小水斑 |
| `[2,2]` | `waterring_a` | `(33, 113, 349, 227)` | `OnGround` 扩张双层水涟漪 A（落滴触面展开） |
| `[2,3]` | `waterring_b` | `(27, 114, 358, 225)` | `OnGround` 外扩淡薄水涟漪 B（扩张末段渐隐） |
| `[2,4]` | `splash_drops` | `(52, 98, 322, 226)` | `BillBoard` 4 颗分离晶莹飞溅细水珠（可拆单粒点缀） |
| `[3,1]` | `raindrop` | `(142, 55, 246, 272)` | `BillBoard` 竖直坠落尖尾蓝青水滴（呼应牌面） |
| `[3,2]` | `crown_1` | `(92, 150, 285, 260)` | `BillBoard` 水花冠帧 1（紧凑初起，底平对齐） |
| `[3,3]` | `crown_2` | `(46, 57, 337, 265)` | `BillBoard` 水花冠帧 2（舒展高溅） |
| `[3,4]` | `crown_3` | `(48, 159, 342, 253)` | `BillBoard` 水花回落微沫帧 3（收落淡出） |

---

### 4.3 闪电轨迹（`lightning_trail` · 「地蚀游电径」）

- **既有机制（保持原样）**：持续 `2.0s`，接触半宽 `0.35`，每 `1.0s` 对合格目标触发短时无伤 `electrocute`。
- **关键工程要点**：
  - **彻底告别旧版黑描边紫锯齿**，按三层贴地导电轨组装，与高空粗烈跳跃的连锁闪电明确区分：
    1. **底层地表电蚀裂纹带（`OnGround`，`LAYER_BACKGROUND` 较低 sort）**：沿路径平铺 `[2,1]` / `[2,2]` 利希滕贝格树枝状焦黑电蚀地纹带（左右跨度 `x=28..361`，与上层电丝对齐）；临近结束先熄灭电丝并切至 `[2,3]` 纯焦黑残纹淡出；
    2. **主层贴地爬行游电丝网（`OnGround`，稍高 sort 或贴地 `y = 0.03–0.05`）**：沿 `state.heading` 高频交替播放 `[1,1]` / `[1,2]` / `[1,3]`（可随机水平/垂直翻转 + 微幅纵向偏移 `±0.05`），呈贴地窜动的多股细密白紫电流丝；旧段或预算受限时切至 `[1,4]` 暗紫残余细电丝；活跃处或转角可间歇叠加 `[2,4]` 俯视微电分叉网；
    3. **表层低矮噼啪小电弧与电火花（`BillBoard`，严格保持贴地低高度 `y = 0.06–0.14`）**：间歇短闪 `[3,1]` / `[3,2]` 低矮爬地电丝簇（寿命 `0.12–0.16s`），并沿轨迹随机迸射 `[3,3]` 细尖电火花与 `[3,4]` 微电星（预算紧张时最先削减）；
  - 纯白芯与亮紫电晕均已绘制在源图中，使用中性 `SetMultColour(1, 1, 1, alpha)` 即可（适当开启 `SetLightOverride(0.65–0.85)`，不额外照亮世界，确保草原、暗夜与雪地均清晰可见）。
- **12 格索引**（`lightning_trail-split-atlas-01.png`）：

| 格位 | 建议命名 | 实测 `ink (a>=24)` | 渲染方向与用途 |
| --- | --- | --- | --- |
| `[1,1]` | `arc_crawl_a` | `(30, 175, 357, 234)` | `OnGround` 贴地双股细密游电丝 A（无黑边，水平中轴对齐） |
| `[1,2]` | `arc_crawl_b` | `(32, 162, 356, 238)` | `OnGround` 贴地三股窜动游电丝 B（无黑边） |
| `[1,3]` | `arc_crawl_c` | `(30, 157, 354, 248)` | `OnGround` 贴地微峰脉动游电丝 C（无黑边） |
| `[1,4]` | `arc_fade` | `(36, 186, 351, 223)` | `OnGround` 衰减暗紫残余爬地电丝（旧段/降级，无黑边） |
| `[2,1]` | `etch_a` | `(29, 132, 361, 210)` | `OnGround` 地表利希滕贝格电蚀焦纹带 A（带淡紫导电缝光） |
| `[2,2]` | `etch_b` | `(28, 132, 360, 218)` | `OnGround` 地表电蚀焦纹带 B（形态变体） |
| `[2,3]` | `etch_cool` | `(28, 146, 355, 202)` | `OnGround` 淡化纯焦黑电蚀残纹（尾段先灭电光过渡） |
| `[2,4]` | `net_flat` | `(42, 111, 346, 230)` | `OnGround` 贴地局部微电分叉网（转角/活跃段加密，无黑边） |
| `[3,1]` | `crackle_1` | `(62, 140, 333, 208)` | `BillBoard` 低矮爬地噼啪小电弧帧 1（贴草面，无黑边） |
| `[3,2]` | `crackle_2` | `(49, 121, 338, 217)` | `BillBoard` 低矮爬地噼啪小电弧帧 2（贴草面，无黑边） |
| `[3,3]` | `sparks` | `(71, 103, 314, 233)` | `BillBoard` 5 根分离细尖紫白飞溅电火花（可拆单根粒子，无黑边） |
| `[3,4]` | `motes` | `(97, 116, 294, 218)` | `BillBoard` 4 颗分离微小紫白电星（无黑边） |

---

## 5. 三轨叠装共存与工程接入入口

1. **离线构建入口**：
   - `tools/build_elemental_trail_particles.py`：把 `GROUNDED` 与 `LIGHTNING` 旧源图替换为上述三张定稿 4×3 图集（保持输出 bank 名 `nw_elemental_trail_particles` 或按需扩充 clip 名）；保留 `flame_frames()` 处理火轨 Row 1，**删除/跳过 `colour_water()`**。
2. **客户端运行入口**：
   - `mod/scripts/nw/elemental_trail_visual.lua` 与 `mod/scripts/prefabs/nw_elemental_trail_fx.lua`：
     - 保持现有服务端段合并协议（`SetTrail(dx, dz, mask, lifetime, owner)`）与 `nw_elemental_trail_fx` 同步不变；
     - **多轨叠装（`mask` 同时含火/水/电）的层级排序建议**：
       - `LAYER_BACKGROUND` `sortOrder = 1`：贴地底痕（`fire_trail` 焦灼炭缝带、`lightning_trail` 电蚀焦纹带、`water_trail` 贴地水洼）；
       - `LAYER_BACKGROUND` `sortOrder = 2`：贴地表层动态（`water_trail` 扩张涟漪、`lightning_trail` 贴地爬行游电丝网与局部微电网）；
       - 常规 `BillBoard` 层：立式摇曳火舌、落滴与 3 帧水花冠、低矮贴地噼啪小电弧、上浮卷烟/火星/飞溅水珠/电火花；
     - 多轨叠加时继续保留现有横向微错位（如 `±0.09`），使水/火/电同轨时各自轮廓清晰可辨。

---

## 6. 接入开发硬性约束（对照 `AGENTS.md` 与 `docs/法术卡特效设计与重构规范.md`）

1. **不改玩法结算**：严禁改动 `elemental_trails.lua` 中的接触半径 `WIDTH = 0.35`、持续时间 `2.0s`、火伤/点燃延迟、农田与生物补水去重及电击间隔。
2. **纯客户端渲染**：所有 `nw_elemental_trail_particles` 视觉实体与粒子仅在非专用服客户端生成；专用服不创建视觉对象，不扰动模拟 RNG。
3. **四项必查**：
   - **路径边界准确**：视觉带宽度忠实匹配实际 `0.7` 单位有效作用带；`2.0s` 到期前先熄灭亮光/电丝/火舌，再淡出贴地底痕，不能用残留亮光误导玩家以为仍在生效；
   - **光照与雪地可读性**：遵循 `nw/projectile_glow.lua` 或既有受光约定，暗区/夜视/雪地均能分清火、水、电，不额外照亮世界；
   - **预算与回收**：严格接入 `nw/trail_budget.lua`，密集施法优先削减烟、火星、水珠、飞溅电火花与次级低矮电弧，保留贴地主路径；段到期或世界卸载时彻底回收所有子实体（含 `ring`、底痕、火舌、电丝）与定时任务；
   - **旧版对照/工坊预览**：如需在粒子工坊调参，请保留对照且确保正式法术在未启用工坊时独立运行。
4. **测试限制**：严格遵守 `AGENTS.md`——**没有用户主动、明确要求测试时，不得自行创建或执行任何测试**。
