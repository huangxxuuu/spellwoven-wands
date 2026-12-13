# 萤虫伴飞（`fireflies`）视觉重构与机制升级 · 开发交接文档（供 Codex 接续开发）

> 适用项目：《饥荒联机版》「织法之杖」模组（`D:\Projects\AI\dst_mod`）  
> 目标法术：萤虫伴飞（内部 ID：`fireflies`，基础法术主类 `R` 切角矩形）  
> 交接日期：2026-12-13  
> 美术审计状态：**用户已选定方案 A「萼帽萤灯灵」；定稿卡面主图、世界概念图与 `1536×1024`（`4×3` 12 格）透明拆件图集均已完成 QA（非空 `12/12`、网格触碰 `0/0/0`），待用户将本交接交付 Codex 实施开发。**

---

## 1. 任务总览与严格边界

### 1.1 已完成（纯美术与设计定稿，未修改任何 `mod/` 或 `tools/` 代码）

1. **定稿去虫化卡面主图**（`1024×1024` 真透明 RGBA PNG）：
   - `assets_src/spell_card_subjects/fireflies_redesign_20261213/fireflies_a-01.png`
   - 评审对比预览：`assets_src/spell_card_subjects/fireflies_redesign_20261213/preview_review.png`
2. **定稿世界视觉概念图**（`1536×1024` 稀树草原对照）：
   - `assets_src/projectiles/concepts_fireflies_redesign_20261213/fireflies_a-concept-01.png`
   - 总览对比：`assets_src/projectiles/concepts_fireflies_redesign_20261213/concepts_overview.png`
3. **定稿正式 `4×3` 透明拆件图集**（`1536×1024`，名义格 `384×341` px）：
   - **推荐采用图**：`assets_src/projectiles/split_atlases_fireflies_redesign_20261213/fireflies_a-split-atlas-01-clean.png`（原始返回图 `fireflies_a-split-atlas-01.png` 保留作审计源图）
   - QA 检查：`qa/fireflies_a-qa-white-grey-savanna.png`（白底 / 中灰红格 / 稀树草原 / 冬季雪地无泛光）与 `qa/qa_report.json`（`12/12` 非空，竖/横/外框触碰 `a>=24` 全为 `0 / 0 / 0`，`[3,1]` 5 颗微尘、`[3,2]` 4 颗微星清晰分离）。

### 1.2 移交 Codex 执行的完整开发范围（视觉接入 + 4 项玩法改造）

1. **卡面替换与图标/地面卡资源打包**：
   - 将 `fireflies` 在 `assets_src/spell_card_subjects/selected_overrides.json` 指向 `assets_src/spell_card_subjects/fireflies_redesign_20261213/fireflies_a-01.png`（严禁改动 `definitions.order` 顺序）；
   - 运行既有管线（`tools/compose_spell_cards.py` → `tools/build_card_resources.py`）重新生成 `fireflies` 物品栏与地面卡面资源。
2. **实体与弹体透明拆件图集重编与渲染适配**：
   - 在 `tools/build_painted_flights.py` 中将 `SHEETS["fireflies"]` 更新指向 `assets_src/projectiles/split_atlases_fireflies_redesign_20261213/fireflies_a-split-atlas-01-clean.png`；
   - 按下文第 2 节实测边界与分离岛屿坐标更新 `tools/painted_rigs/fireflies.py` 的 `PIVOTS`、`SUBPARTS` 与动作对齐参数，重编 `mod/anim/nw_fireflies.zip` 与 `mod/fx/nw_fireflies_{tail,dust}.tex`；
   - 彻底淘汰旧虫体形象，确保零地面阴影，草原/暗夜/冬季雪地清晰可读。
3. **用户明确要求的 4 项玩法与物理跟随改造（全部必须落地）**：
   - **① 类小幽灵加速度平滑跟随（替代强制修改位置）**：
     - 萤虫伴飞改为类似小幽灵（`mod/scripts/prefabs/nw_passives.lua` 中的 `orbit`：`MakeProjectilePhysics` + `Flight.orbit_velocity` + `Limits.limit_velocity` + `SetMotorVel` + 大跨距 `Motion.owner_jump_squared` 瞬移复位，详见 `docs/环绕自身加速度追踪.txt`）的物理/加速度追踪跟随方式，**不再用 `SetParent` 或每帧硬设 `SetPosition` 强行绑定角色位置**。
     - 若玩家对萤虫伴飞叠加了移动场类修饰（如 `inst._nw_motion` 生效），保持既有独立移动兼容，不与跟随冲突。
   - **② 默认停留位置设为玩家附近 `1` 世界单位**：
     - 伴飞默认停留/环绕轨道距离设置为玩家附近 **`1` 世界单位**（参考当前 `insect_swarm_visual.lua` 旧值 `radius = 0.36` 与小幽灵 `nw_passives.lua` `radius = 1.6`，此处明确取 **`1.0`** 世界单位；2 只伴飞萤虫错开轨道相位与轻微高度差，轻盈环绕/停留在玩家身周约 `1` 单位处）。
   - **③ 停留时间设置为 `15` 秒**：
     - 将萤虫伴飞的默认停留持续时间设置为 **`15` 秒**（通过 `Field.time(p, ...)` 支持寿命修饰卡，同时更新 `mod/scripts/nw/constants/field_runtime.lua` 与相关说明文本源 `mod/scripts/nw/spell_parameter_text.lua` / `spell_briefs.lua` 中涉及“短暂/停留时长”的表述以保持参数同步）。
     - 核查 `mod/scripts/nw/expanded_fields.lua` L112–164：旧版 `fireflies` 分支会在 `0.35s`、`0.90s` 两次检查后约 `1.35s` 强制 `stop` 结束，无法停留 `15` 秒；请参照紧随其后的 `bee_swarm` 持续索敌窗口逻辑（周期扫描、满足间隔且发现目标时消耗 1 次攻击并递减存活伴飞计数 `_nw_insect_count`，若 `remaining <= 0` 或达到 `15` 秒持续上限则收尾结束；且单只萤虫实际位置由该只伴飞实体所在点发射袭敌弹体，观感更自然）。
   - **④ 小范围 `1` 世界单位柔和光照效果（参考原版萤火虫）**：
     - 为存活的伴飞萤虫实体添加世界光照（`entity:AddLight()`），**有效光照半径设置为 `1` 世界单位**；
     - **光照参数风格参考《饥荒联机版》原版萤火虫 `prefabs/fireflies.lua`**（柔和暖黄绿/暖白微光、自然的 falloff/intensity 曲线、出现/消散时平滑淡入淡出，避免硬边光圈或过曝；在萤虫被派发耗尽、到时消散或宿主移除/卸载时彻底关闭并回收光源；联机客户端可见，不污染专服 RNG）。
4. **同步文档索引**：
   - 更新 `docs/art/05_资源索引.md` 中 `fireflies` 对应的有效源图记录。

### 1.3 绝对硬性限制（来自 `AGENTS.md`）

1. **严禁创建或执行任何测试**：用户当前未授权测试，不得新增测试文件，也不得以收尾/验收/回归为由运行 `tools/run_tests.py`、`tools/run_python_tests.py`、`tools/quiet_check.py` 或任何自建自动化测试脚本；仅允许运行必要的资源合成与编译脚本（`compose_spell_cards.py`、`build_card_resources.py`、`build_painted_flights.py` 等）。
2. **只做明确要求范围内的修改**：不顺手修改蜂群 `bee_swarm`、小幽灵 `tiny_ghost` 或其他无关法术的数值与外观；不改动版本号或触发发布流程。

---

## 2. 12 格实测边界、分离岛屿与拆件装配说明

> 数据来源：`assets_src/projectiles/split_atlases_fireflies_redesign_20261213/qa/qa_report.json`（基于推荐采用图 `fireflies_a-split-atlas-01-clean.png`，口径 `alpha >= 24`，单格局部坐标 `[0..384, 0..341]`）。  
> 保持与现有 `tools/painted_rigs/fireflies.py` 完全一致的 12 格 `NAMES` 顺序与命名！

| 格位 | 命名 | 实测 `ink (a>=24)` | 实测宽高 | 朝向与视觉用途 |
| --- | --- | --- | --- | --- |
| `[1,1]` | `idle_1` | `(71, 46, 335, 300)` | `264×254` | 伴飞萼帽萤灯灵帧 1（花瓣双翼上扬，微向右倾，无长尾、无地影） |
| `[1,2]` | `idle_2` | `(59, 49, 321, 300)` | `262×251` | 伴飞萼帽萤灯灵帧 2（花瓣双翼下扇，与 `[1,1]` 同尺度同枢点） |
| `[1,3]` | `attack_1` | `(73, 60, 338, 286)` | `265×226` | 袭敌冲刺萼帽萤灯灵（向右 `+X` 流线前倾、双翼后掠、灯球炽亮） |
| `[1,4]` | `lantern_glow` | `(72, 67, 303, 298)` | `231×231` | 独立暖奶白-柠黄绿灯球呼吸光晕层（正圆，无黑描边） |
| `[2,1]` | `glow_tail_a` | `(61, 135, 351, 201)` | `290×66` | 主萤光柔带 A（严格水平 0° 朝右 `+X`，入 `tail` 第 1 格） |
| `[2,2]` | `glow_tail_b` | `(73, 151, 334, 181)` | `261×30` | 衰减淡柠绿细光丝 B（严格水平 0° 朝右 `+X`，入 `tail` 第 2 格） |
| `[2,3]` | `orbit_wisp` | `(42, 107, 336, 235)` | `294×128` | 伴飞柔和弯弧微光带（环绕轨迹点缀，无黑描边） |
| `[2,4]` | `flutter_glow` | `(111, 121, 275, 211)` | `164×90` | 袭敌起手轻盈微萤环（出击短闪，无黑描边） |
| `[3,1]` | `glow_motes` | `(84, 68, 308, 262)` | `224×194` | 5 颗分离暖黄绿发光萤火微尘（`SUBPARTS` 切单粒入 `dust`） |
| `[3,2]` | `tiny_sparks` | `(96, 77, 306, 248)` | `210×171` | 4 颗分离清亮柠黄绿四芒微星（`SUBPARTS` 切单粒入 `dust`） |
| `[3,3]` | `hit_flash` | `(80, 47, 303, 274)` | `223×227` | 命中帧 1：暖奶白芯 + 亮柠黄绿多芒萤火小星闪 |
| `[3,4]` | `hit_dust` | `(73, 61, 298, 263)` | `225×202` | 命中帧 2：温柔绽散的柠黄绿发光萤粉与光点圈 |

### 2.1 `[3,1]` 与 `[3,2]` 分离岛屿实测框（供更新 `tools/painted_rigs/fireflies.py` 的 `SUBPARTS`）

- **`[3,1]` `glow_motes`（5 颗彼此分离）**：
  1. 大光尘：`bbox=(231, 73, 296, 136)`，中心 `(263.5, 104.5)`
  2. 中光尘：`bbox=(84, 131, 138, 184)`，中心 `(111.0, 157.5)`
  3. 小光尘 A：`bbox=(136, 68, 171, 102)`，中心 `(153.5, 85.0)`
  4. 小光尘 B：`bbox=(161, 228, 195, 262)`，中心 `(178.0, 245.0)`
  5. 小光尘 C：`bbox=(275, 179, 308, 212)`，中心 `(291.5, 195.5)`
- **`[3,2]` `tiny_sparks`（4 颗彼此分离）**：
  1. 主四芒星：`bbox=(192, 97, 283, 196)`，中心 `(237.5, 146.5)`
  2. 中四芒星：`bbox=(96, 77, 150, 138)`，中心 `(123.0, 107.5)`
  3. 小四芒星 A：`bbox=(270, 210, 306, 248)`，中心 `(288.0, 229.0)`
  4. 小四芒星 B：`bbox=(113, 209, 148, 247)`，中心 `(130.5, 228.0)`
- **灯球中心与朝向装配建议**：
  - `[1,1]` `idle_1`、`[1,2]` `idle_2` 均为直立端正姿态（萼帽在上、灯球居中偏下、双翼对称分列两侧），伴飞渲染建议与 `nw_passives.lua` 中小幽灵一致——保持直立，仅按水平移动方向左右镜像翻转（`SetScale(sign * w, w)`），避免旋转导致萼帽倒置；背后叠加呼吸脉动的 `[1,4]` `lantern_glow`（对准灯球中心）。
  - `[1,3]` `attack_1` 专用于袭敌冲刺弹体，已面向 `+X` 前倾、双翼后掠，接入 `build_painted_flights.py` 时保持 `UPRIGHT_LEFT = True`（使左飞时沿飞行轴镜像，萼帽始终朝上）；`[2,1]` `glow_tail_a` 右端衔接灯球后侧，`[1,4]` `lantern_glow` 同步略微提亮。

---

## 3. 主要代码定位参考

| 模块 | 文件路径 | 用途说明 |
| --- | --- | --- |
| 伴飞场逻辑与生命周期 | `mod/scripts/nw/expanded_fields.lua` | `swarm`（L112–164）：从 `SetParent` 强绑定与短时双发改为独立伴飞实体加速度跟随 + `15` 秒持续窗口 + 择机派发袭敌 |
| 场运行时常量 | `mod/scripts/nw/constants/field_runtime.lua` | `swarm` 参数：新增/调整萤虫停留时长 `15` 秒、默认环绕半径 `1` 世界单位与光照常量 |
| 小幽灵加速度跟随范本 | `mod/scripts/prefabs/nw_passives.lua` | `orbit`（L172–213）与 `spirit`（L28–81）：直接复用 `Flight.orbit_velocity` + `Limits.limit_velocity` + `SetMotorVel` 与水平翻转思路 |
| 伴飞视觉与特效 | `mod/scripts/nw/insect_swarm_visual.lua`、`mod/scripts/nw/fireflies_vfx.lua`、`mod/scripts/nw/constants/visuals/fireflies_vfx.lua` | 衔接新拆件动画、伴飞微弧、上浮萤尘、袭敌尾带与命中反馈 |
| 拆件构建脚本 | `tools/build_painted_flights.py`、`tools/painted_rigs/fireflies.py` | 切换源图路径、更新新图枢点与 `SUBPARTS`、编译 `nw_fireflies.zip` 与 `fx/nw_fireflies_{tail,dust}.tex` |
| 卡面覆盖与打包 | `assets_src/spell_card_subjects/selected_overrides.json`、`tools/compose_spell_cards.py`、`tools/build_card_resources.py` | 替换 `fireflies` 卡面主图并打包物品栏与地面卡面资源 |
| 文案参数同步 | `mod/scripts/nw/spell_parameter_text.lua`、`mod/scripts/nw/spell_briefs.lua` | 按需要同步“停留 15 秒 / 柔和微光”等参数化中英文说明 |
| 有效资源索引 | `docs/art/05_资源索引.md` | 记录新定稿卡面、概念图与拆件图集路径 |
