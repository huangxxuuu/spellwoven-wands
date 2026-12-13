# 散弹（`scatter`）粒子拖尾重构 · 开发交接文档（供 Codex 接续开发）

> 适用项目：《饥荒联机版》「织法之杖」模组（`D:\Projects\AI\dst_mod`）  
> 目标法术：散弹 `scatter`（及其共用外观变体 `scatter_hit`、`scatter_timer`）  
> 交接日期：2026-12-13  
> **前置门禁（必读）**：本轮仅完成美术源图、去雾清理、多背景/模拟弯道 QA 与本交接文档，**未改动任何代码或游戏运行资源**。按 `AGENTS.md` 美术限制，Codex 须在**用户审计本批源图并明确确认可以继续后**，再执行构建、代码修改与接入。

---

## 1. 重构背景与设计结论

### 1.1 旧版问题（来自实拍核验）
旧版 [scatter_vfx.lua (常量)](../../../mod/scripts/nw/constants/visuals/scatter_vfx.lua) 与 [nw_scatter_tail.png](../../art_v1/runtime/nw_scatter/nw_scatter_tail.png) 直接把“一整条自带圆钝亮头、宽大倒刺和尖尾的静态完整尾焰”当成单颗粒子密集盖章（`width = 0.86`、`Y stretch = 1.65`、`spacing = 0.15`、`x = 0` 无后移）：
1. 粒子锚点居中且无后移，亮白圆钝头部直接戳出燧石弹头前端，吞没棱面与尖刃高光；
2. 完整尾焰在 `1.37` 单位内叠印约 9 层，形成厚重泥泞的鱼鳞/松果锯齿，尾端偶尔透出老粒子亮头返白；
3. 单颗长刚性单元在 `homing` / `homing_rotate` / 正弦 / 环绕急转时无法贴合弧线，产生切线劈叉。

### 1.2 新版推荐方案（已出图并经直线/急弯模拟验证）
将散弹拖尾改造成**“芯边分离的双层短梭形粒子笔刷 + 可选极短尾根 + 稀疏干笔墨丝 + 既有碎砾金屑”**：
- **空间弯曲**：单颗笔刷去头去尾、左右对称收尖成短梭形，沿真实位移高重叠等距密铺（世界空间 `SetFollowEmitter(false)`），任意弯道平滑贴合；
- **时间收尖**：整体锥形完全由生命周期 `curve`（宽→窄、先压扁 `Y` 再淡出 `alpha`）涌现；
- **芯边分离**：底层暗焦棕墨痕寿命更长（构成雪地/草地都清晰可读的外轮廓与细毛笔尖），上层暖白金亮芯更窄且寿命约短 40%（先于黑边收尽，彻底杜绝老粒子亮头反白，忠实还原概念图 [scatter-concept-01.png](../concepts_three_spells_20261213/scatter-concept-01.png) 的层次）；
- **弹头解放**：主尾起笔后移至燧石弹头后棱面（`back ≈ 0.24~0.30 × size`），保证三枚尖楔燧石弹头完全干净锐利。

---

## 2. 定稿素材与 QA 产物清单

- 本批目录：`assets_src/projectiles/scatter_tail_v2_20261213/`
  - **推荐接入源图（已清背景淡雾）**：`assets_src/projectiles/scatter_tail_v2_20261213/scatter_tail-atlas-01-clean.png`
  - **原始返回源图（保留审计）**：`assets_src/projectiles/scatter_tail_v2_20261213/scatter_tail-atlas-01.png`
  - **Prompt 与 API 记录**：`scatter_tail.prompt.txt`、`scatter_tail-atlas-01.png.json`（`gpt-image-2.6-sunburst`，`edit`，`1536×1024`，`high`，`transparent`，总计 `5,503 tokens`）
  - **质检产物**：
    - `qa/scatter_tail-qa-4bg.png`（白底 / 灰底+红格线 / 草原 / 雪地四背景检视）
    - `qa/scatter_tail-trail-sim.png`（叠加真实燧石弹头与既有碎砾贴图的直线三发齐射、急转弯与 S 弯草原/雪地模拟效果）
    - `qa/qa_report.json`（12 格精确边界与零触缝统计）
- **保留不动（继续作为弹头/命中/碎屑源图）**：
  - `assets_src/projectiles/split_atlases_three_spells_20261213/scatter-split-atlas-01.png` 中的 9 格：`head_a`、`head_b`、`head_c`、`tip_glint`、`muzzle_flash`、`gravel`（`grit_a`/`grit_b`）、`spark_dots`（`fleck_a`/`fleck_b`）、`hit_flash`、`hit_shards`。
  - 定稿配色概念参考：`assets_src/projectiles/concepts_three_spells_20261213/scatter-concept-01.png`。

---

## 3. 新图集 12 格精确索引（`scatter_tail-atlas-01-clean.png`）

> 画布 `1536×1024` RGBA，规则 `4 列 × 3 行`（名义格 `384×341` px，行边界 `0 / 341 / 683 / 1024`）。已清除外围低 Alpha 淡雾 `169,326` 像素；全图 `alpha > 0` 对竖缝/横缝/外框的触碰像素均为 **`0 / 0 / 0`**。下表 `ink` 按 `build_painted_flights.py` 同口径（`alpha >= 24`）在单格局部坐标实测。

| 格位 | 命名 | 实测 `ink (a>=24)` | 墨区尺寸（宽×高） | 局部中心 `(cx, cy)` | 用途与通道建议 |
| --- | --- | --- | --- | --- | --- |
| `[1,1]` | `ink_a` | `(53, 165, 363, 234)` | `310 × 69` | `(208.0, 199.5)` | 暗棕墨痕底线主笔触 A（对称短梭，**高频主力**） |
| `[1,2]` | `ink_b` | `(47, 162, 355, 235)` | `308 × 73` | `(201.0, 198.5)` | 暗棕墨痕底线微变 B（顶缘有轻微回勾，建议**低权重 10%~15%** 增加手绘节奏，避免密集重复） |
| `[1,3]` | `ink_c` | `(39, 169, 343, 230)` | `304 × 61` | `(191.0, 199.5)` | 暗棕墨痕底线干笔触 C（干笔手绘轻破笔，**主力混排**） |
| `[1,4]` | `ink_d` | `(43, 180, 326, 222)` | `283 × 42` | `(184.5, 201.0)` | 暗棕墨痕底线细梭 D（略细紧束，**主力混排**） |
| `[2,1]` | `core_a` | `(54, 146, 356, 193)` | `302 × 47` | `(205.0, 169.5)` | 暖金亮芯短梭 A（纯奶白→暖金，无黑边，主力） |
| `[2,2]` | `core_b` | `(50, 147, 350, 191)` | `300 × 44` | `(200.0, 169.0)` | 暖金亮芯短梭 B（同尺度微变，主力） |
| `[2,3]` | `core_c` | `(47, 154, 335, 187)` | `288 × 33` | `(191.0, 170.5)` | 暖琥珀金细梭 C（色温略暖偏细，混排或中段过渡） |
| `[2,4]` | `core_d` | `(49, 162, 323, 180)` | `274 × 18` | `(186.0, 171.0)` | 极细奶白金锋芯针梭 D（更纤细，可选偶发或细尾过渡） |
| `[3,1]` | `tail_root` | `(119, 125, 280, 170)` | `161 × 45` | `(199.5, 147.5)` | 极短尾根衔接楔（水平朝右，右端微圆用于藏于弹头后棱面下方；建议注册枢轴约 `(256, 147.5)`） |
| `[3,2]` | `wisp_a` | `(74, 139, 326, 153)` | `252 × 14` | `(200.0, 146.0)` | 稀疏边缘干笔墨丝 A（纯深焦棕，无亮芯） |
| `[3,3]` | `wisp_b` | `(57, 137, 323, 156)` | `266 × 19` | `(190.0, 146.5)` | 稀疏边缘干笔墨丝 B（断续手绘风丝，无亮芯） |
| `[3,4]` | `wisp_c` | `(58, 140, 317, 151)` | `259 × 11` | `(187.5, 145.5)` | 极细暖琥珀暗金破风余丝 C（无粗黑边） |

---

## 4. 工程实现指南（精确对齐现有管线）

### 4.1 构建管线：`tools/build_painted_flights.py` 与 `tools/painted_rigs/scatter.py`
1. **支持补充图集切片**（最小改动）：
   - 在 `tools/painted_rigs/scatter.py` 中声明补充源图 `assets_src/projectiles/scatter_tail_v2_20261213/scatter_tail-atlas-01-clean.png`（例如 `EXTRA_SHEETS` 或 rig 可选属性 `TAIL_SHEET` + `TAIL_NAMES`），由 `build_painted_flights.py` 按同一套 `4×3` 切片逻辑载入这 12 个命名部位并记录进 `manifest.json`（保留原 `scatter-split-atlas-01.png` 供弹头/命中/碎砾使用）。
2. **输出粒子条带（`128px` 等宽单格，BC3 `--premultiply`）**：
   - `nw_scatter_tail.tex`（4 格 `512×128`）：`("ink_a", "ink_b", "ink_c", "ink_d")` —— **暗棕墨痕底线**（放到 `C.tail` 主通道！原因见 4.2 关键设计点）。
   - `nw_scatter_core.tex`（4 格 `512×128`）：`("core_a", "core_b", "core_c", "core_d")` —— **暖金亮芯上层**（放到 `C.extra[1]`）。
   - `nw_scatter_wisp.tex`（可选，4 格 `512×128` 或 2 格 `256×128`）：`("wisp_a", "wisp_b", "wisp_c", "wisp_a")` 或 `("wisp_a", "wisp_b")` —— **稀疏边缘墨丝**（放到 `C.extra[2]`，可在工坊评估是否保留）。
   - `nw_scatter_dust.tex`（保持不变，4 格 `512×128`）：`("grit_a", "grit_b", "fleck_a", "fleck_b")`。
3. **`nw_scatter.zip` 内的短尾根衔接（`join`）**：
   - 将 `tools/painted_rigs/scatter.py` 中 `head()` 里原本的 `("tail_a", 1.08, -.435, 0, 0, .93)` 替换为新短尾根 `("tail_root", 0.34, -0.22, 0, 0, 0.95)`（将 `tail_root` 的 `PIVOTS` 设在右端贴合处约 `(256, 147.5)`，确保移动时仅在弹头背后露出一小截衔接锋，绝不超出弹头前缘，且静止时由 `join` 机制自动隐藏）。
   - 旧 `tail_a`、`tail_b` 不再进入 `PARTICLES["tail"]` 和 `head()`。

### 4.2 关键渲染架构要点：通道分配与 `sort_offset`
检查 [mod/scripts/nw/flight_vfx.lua](../../../mod/scripts/nw/flight_vfx.lua)（第 267–286 行）与 [mod/scripts/nw/flight_vfx_profile.lua](../../../mod/scripts/nw/flight_vfx_profile.lua)（第 18、27–31 行）可知：
1. `flight_vfx_profile.lua` 支持每层显式指定 `layer.sort_offset`（否则默认 `tail=-3`、`dust=-1`、`extra=-4`）；
2. 开启 `register(require("nw/scatter_vfx"), true)`（`reserve_stroke = true`）后，预算吃紧时（`scarce == true`）**只保留 `index == 1` 即 `C.tail`，暂停 `dust` 和 `extra`**；
3. **`M.prefabs()` 会自动收集 `C.extra` 中声明的 `texture` 和 `shader` 到 `nw_scatter_vfx_emitter` 资源依赖**，无需手工修改 `nw_projectile.lua`。

因此强烈建议采用以下通道映射：
- **`C.tail`（主通道，低预算必保）** ← **暗棕墨痕底线**（`nw_scatter_tail.tex`，显式设 **`sort_offset = -4`**）
  - 理由：低预算降级停发次要层时，雪地与草地都能一眼读清深焦棕轮廓与方向；同时 `sort_offset = -4` 确保它在最底层包裹亮芯。
- **`C.extra[1]`（亮芯通道）** ← **暖金核心亮线**（`nw_scatter_core.tex`，显式设 **`sort_offset = -3`**）
  - 理由：压在暗棕墨痕上方（`-3 > -4`）且位于弹头下方，寿命比墨痕短约 40%，自然实现“金芯先收尽、墨锋续收尖”。
- **`C.extra[2]`（可选稀疏风丝）** ← **边缘干笔墨丝**（`nw_scatter_wisp.tex`，`sort_offset = -4`）
  - 理由：稀疏叠在主线两侧增添概念图里的饥荒毛笔拉丝感，低预算自动让路。
- **`C.dust`（点缀通道）** ← **碎砾与金屑**（`nw_scatter_dust.tex`，`sort_offset = -1`），复用既有逻辑并微调后移与寿命。

### 4.3 推荐初始视觉参数（供工坊起步与调优）
> 基准：散弹常速 `19` 单位/秒，弹头长度 `head_length = 0.84`，`head_scale = 0.447`，`shaders/vfx_particle.ksh`（预乘混合）。以下 `width` 为 128px 整格世界宽度（与 `flight_vfx_profile.lua` 口径一致）。

1. **`C.tail`（暗棕墨痕底线，`nw_scatter_tail.tex`，`cols = 4`，`sort_offset = -4`）**
   - `spacing = 0.095`，`rate = 210`，`lifetime = 0.105`（常速尾长约 `2.0` 单位 ≈ `2.4` 倍弹头长；稳态单发约 `21` 粒）
   - `curve`（`{t, width, alpha, Y_stretch}`）：
     ```lua
     {0, .42, .92, 1.15}, {.18, .44, .98, 1.05},
     {.50, .38, .92, .72}, {.80, .30, .65, .42}, {1, .22, 0, .22}
     ```
   - `spawn` 行为：
     - 位置后移：`back = 0.27 * f.size`（落于燧石后棱面，不压弹头），`x = -back * f.dx`，`z = -back * f.dz`，零速度继承；
     - 角度：`angle = f.angle`；
     - 格位权重：`r < 0.42 → 0 (ink_a)`，`r < 0.72 → 2 (ink_c)`，`r < 0.90 → 3 (ink_d)`，其余 `1 (ink_b)`；
     - 寿命微随机：`life = 0.096 + 0.014 * r()`。

2. **`C.extra[1]`（暖金核心亮线，`fx/nw_scatter_core.tex`，`cols = 4`，`sort_offset = -3`）**
   - `spacing = 0.088`，`rate = 220`，`lifetime = 0.064`（约为墨痕寿命 60%，常速金芯长约 `1.2` 单位；稳态单发约 `14` 粒）
   - `curve`：
     ```lua
     {0, .34, 1, 1.05}, {.20, .36, 1, .92},
     {.55, .28, .85, .58}, {.85, .20, .35, .32}, {1, .14, 0, .18}
     ```
   - `spawn` 行为：
     - 位置后移：`back = 0.24 * f.size`（略贴近弹头尾缘与 `tail_root` 咬合），零速度继承；
     - 角度：`angle = f.angle`；
     - 格位权重：`r < 0.45 → 0 (core_a)`，`r < 0.80 → 1 (core_b)`，`r < 0.94 → 2 (core_c)`，其余 `3 (core_d)`；
     - 寿命微随机：`life = 0.056 + 0.010 * r()`。

3. **`C.extra[2]`（可选 · 稀疏边缘墨丝，`fx/nw_scatter_wisp.tex`，`cols = 2` 或 `4`，`sort_offset = -4`）**
   - `spacing = 0.42`，`rate = 48`，`lifetime = 0.085`（稳态单发仅 ~4 粒）；
   - `spawn`：后移 `0.34 * f.size`，横向随机偏移 `side = ±(0.06~0.10) * f.size`，角度略张 `f.angle + side_sign * (3~6°)`，极小切向继承 `0.03 * f.speed`。

4. **`C.dust`（剥落燧石砾与金屑，`nw_scatter_dust.tex`，`cols = 4`，`sort_offset = -1`）**
   - 沿用现有 `flecks`，可将 `lifetime` 略延至 `0.11~0.14s`（`life = 0.095 + 0.04 * r()`），使主尾收尖后空中仍留 1~2 颗碎砾和金屑自然飘散；保持原有 `spacing = 0.85~0.90`、横向扩散与自转。

5. **`C.join`**：
   - 更新为 `join = {symbol = "tail_root", hidden = false}`（或在粒子工坊中先对照 `hidden = false` 与 `hidden = true`：若高速/低帧下首颗粒子与弹头间无露缝，可设为隐藏；若在 95 极速或低帧下有缝，保留极短 `tail_root` 弥合）。

### 4.4 弯道切线平滑增强（建议检查）
- `flight_vfx.lua` 当前单帧内对 `n` 个补点按直线段 `(s.x - s.dx*back)` 线性插值且共用 `f.angle`。对普通散射和缓弯足够，但在 `homing_rotate + homing` 叠加或近距环绕的极限急转下，单帧约 6 个点共用同一切线角可能在帧接缝处出现细微折角。
- 如工坊/实机在极限急转下观察到帧接缝发硬，可考虑在 `flight_vfx.lua` 为短笔触层按需接入项目已有的 [spark_vfx_path.lua](../../../mod/scripts/nw/spark_vfx_path.lua) 三次 Hermite 采样，使同一帧内每个 `u` 使用连续切线位置与 `angle(u)`（注意：改动通用 `flight_vfx.lua` 时须确保不影响其他 11 张已接卡）。

### 4.5 粒子工坊对照（便于用户验收调参）
- 在 `particle_studio/live/preview.lua`（及必要时的 `mod/scripts/nw/particle_studio.lua`）保留旧版对照，并提供分层查看（全部 / 仅墨痕 / 仅金芯 / 仅风丝 / 仅碎屑），优先暴露三个最值得调的参数：
  1. 墨痕尾长/寿命（`ink_life`，默认 `0.105s`）
  2. 亮芯长度占比（`core_ratio`，默认 `0.60`）
  3. 笔刷宽度倍率与起笔后移（`brush_scale`、`back_offset`）
- 在直线、波浪、跟踪敌人三种轨迹下分别检视“不包头、无鱼鳞、急弯连续、雪地清晰”。

---

## 5. 硬性开发约束（对齐 `AGENTS.md` 与特效规范）

1. **不改玩法**：不改动 `scatter`、`scatter_hit`、`scatter_timer` 的耗蓝、伤害、速度（`19`）、寿命（`0.54s`）、散射角（`±3°`）、载荷触发或碰撞逻辑。
2. **纯客户端渲染**：专用服不创建任何粒子发射器或视觉子实体；不扰动主机模拟 RNG。
3. **预算与三发齐射负载**：建议在 `flight_vfx.lua` 对 `scatter` 启用 `reserve_stroke = true`；单发稳态约 35~40 粒（三发齐射约 110 粒），低预算时优先停发碎屑/风丝/亮芯，保住深棕墨痕轮廓与弹头主体；实体提前移除与世界卸载时彻底释放发射器与预算记录。
4. **尺寸与光照**：兼容缩小（显示倍率下限 1）与多张巨化（`preserve_scale = true`）；遵循 `nw/projectile_glow.lua` 逐点受光且不照亮世界，关闭泛光后在草原与雪地均保持高可读性。
5. **测试限制**：严格遵守 `AGENTS.md`——**没有用户主动、明确要求测试时，不得自行创建或执行任何测试**。
