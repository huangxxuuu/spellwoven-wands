# 地面法术卡与牌堆厚度升级（方案 B）· 开发交接文档（供 Codex 接续开发）

> 适用项目：《饥荒联机版》「织法之杖」模组（`D:\Projects\AI\dst_mod`）  
> 交接日期：2026-12-13  
> 审计状态：**用户已审阅对比预览图并明确采用「方案 B · 立体厚实牌片」，且已完成全部 27 张共享透明美术素材与 201 套布局清单的导出；代码与编译接入由 Codex 接手。**

---

## 1. 任务目标与当前完成边界

### 1.1 已完成（纯美术素材与清单，未修改任何代码或 `mod/` 运行文件）

全部定稿素材已导出至：`assets_src/spell_cards_composed/v5_thick_split_piles/`

| 产物 | 数量 / 规格 | 说明 |
| --- | --- | --- |
| `master_768/*.png` | 27 张 · `768×768` 真透明 RGBA | 高清母版（全部校验无边缘裁切、含真透明通道） |
| `runtime_256/*.png` | 27 张 · `256×256` 真透明 RGBA | 运行时目标分辨率（LANCZOS 下采样，无裁切） |
| `manifest.json` | 27 素材 + 201 布局 | 完整方案 B 参数、各素材 SHA256 / bbox / `build_pivot_256` 与 201 套布局坐标 |
| `review_composed.png` | 1 张 | 3 单卡 + 9 代表牌堆（含触发角标）在草地背景的 256px 实际组合总览 |
| `review_materials.png` | 1 张 | 全部 27 张共享透明素材总览 |
| `index.html` | 1 份 | 本地素材画廊页面 |

**27 张共享素材组成**（由旧 v4 的 `12 + 3 = 15` 张扩展为 `12 + 15 = 27` 张）：
1. **3 张单卡厚纸层**：`single_paper_R`、`single_paper_H`、`single_paper_N`（单卡立面 `6.5 px`）
2. **3 张牌堆通用纸层**：`paper_R`、`paper_H`、`paper_N`（牌堆单层立面 `4.0 px`）
3. **6 张下部底堆模板**：`base_medium_plain`、`base_medium_hex`、`base_large_plain`、`base_large_one_hex`、`base_large_hex_adjacent`、`base_large_hex_separated`（内置自第 4 层起向底部的渐进环境光遮蔽 AO）
4. **15 张分级接地阴影**：`shadow_{tier}_{shape}`，其中 `tier ∈ {single, two, three, medium, large}`、`shape ∈ {R, H, N}`（贴底接触暗影 + 随堆高增强的右下方软落影；已烘焙位移，布局中直接放 `(0, 0)`）

### 1.2 零破坏兼容保证

- **顶面透视四边形未变**：保持 `QUAD = [[72, 88], [184, 88], [213, 184], [43, 184]]` 与锚点 `ANCHOR = (128, 136)`。
- **既有 220 个卡面符号（`mod/anim/nw_card_faces_0..4.zip`）与运行时 Lua 代码（`mod/scripts/nw/ground_card.lua`、`nw_spellcard.lua`、`nw_spellpile.lua`）保持 100% 兼容**，无需重画卡面，也无需改动 Lua 动画名（201 个 clip 名称完全不变）。
- 27 张裁剪后的运行时图元总面积约 57 万像素，可轻松打入单张 `1024×1024` 图集。

---

## 2. 方案 B 精确参数与算法规格（供同步进构建脚本）

> 建议 Codex 将此算法同步进 `tools/build_split_card_ground.py`，确保后续运行 `tools/build_card_resources.py` 或 `tools/build_split_card_ground.py` 重建卡牌资源时**不会把方案 B 覆盖回旧 v4 的薄纸片参数**。

### 2.1 核心尺寸与层间距（256px 运行时单位，`SCALE = 3` 对应 768px 母版）

- **单卡立面厚度**：`single_depth = 6.5`（旧 v4 为 `2.5`）
- **牌堆单层厚度**：`pile_depth = 4.0`（旧 v4 为 `1.25`）
- **堆叠层间距 `positions(sequence)`**：
  - `n <= 3`（2–3 张）：`step = 6.5`（旧 `4.2`）
  - `n <= 6`（中档 4–8 张，共 6 层）：`step = 5.2`（旧 `3.2`）
  - `n >= 7`（厚档 9+ 张，共 9 层）：`step = 4.4`（旧 `2.7`）
  - 六角牌 `H` 水平偏移 `±8`、附加纵移 `+9` 与相邻双六角对齐规则完全不变。

### 2.2 立体侧壁着色算法（替代旧的平涂双层拷贝）

对投影后的 `face = project(FRAMES[shape], 0, 0)`（`768×768`）：
1. 用模糊半径 `2.0 * SCALE` 的 alpha 梯度估算外法线 `(nx, ny)`（指向透明区）。
2. 将 `alpha` 向下垂直挤出 `dy = 1 .. round(depth_256 * SCALE)`，记录每个侧壁像素的最大 `wall_a`、距顶面边缘的最小纵向距离 `wall_dy` 与对应法线 `wall_nx`。
3. **方向受光系数（左上主光）**：
   `side_factor = clip(1.0 - 0.16 * |nx| - 0.22 * max(nx, 0) + 0.05 * max(-nx, 0), 0.55, 1.06)`
   （正前切面明亮、左斜边略受暖光、右斜边压暗形成 3D 转面）
4. **纵向纸芯色彩渐变**（`side_bright = 1.04`）：
   - 上段（`core_t: 0 -> 0.45`）：`[224, 208, 178] * 1.04` → `[196, 176, 144] * 1.04`
   - 下段（`core_t: 0.45 -> 1.0`）：`[196, 176, 144] * 1.04` → `[154, 134, 105] * 1.04`
   - 顶缝微 AO：`top_ao = clip((wall_dy - 0.5) / 2.2, 0.78, 1.0)`
   - **底部饥荒墨线轮廓**：底端 `ink_px = (1.35 if standalone else 1.15) * SCALE`，平滑过渡至 `[46, 36, 28]`。
5. **顶面轻压暗**：覆盖回 `face` 时叠加 `(48, 37, 25)`，透明度为 `0.06`（单卡）或 `0.16`（牌堆纸层）。
6. **下部底堆渐进 AO**（仅 `base_*` 中 `i >= 3` 层）：在贴入底堆前对每层叠加 `(32, 24, 16)`，透明度 `min(0.16, (i - 2) * 0.025)`。

### 2.3 五档分级接地阴影 `shadow_{tier}_{shape}`

由两层叠合而成（均基于 `project(FRAMES[shape], 0, 0)` 的 alpha 通道，单位均为 256px 坐标，合成后剔除 `alpha <= 1` 极微尾尘以防边界裁切）：
- **软落影（cast）**：色值 `(12, 14, 9)`，按 `(cast_blur, cast_dx, cast_dy, cast_alpha)` 偏移；
- **贴底接触暗影（ao）**：色值 `(10, 11, 7)`，按 `(ao_blur, 0, ao_dy, ao_alpha)` 叠加在 cast 之上。

| 档位 `tier` | `ao_blur` | `ao_dy` | `ao_alpha` | `cast_blur` | `cast_dx` | `cast_dy` | `cast_alpha` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `single` | 1.7 | 6.6 | 0.60 | 4.5 | 3.2 | 8.5 | 0.32 |
| `two` | 1.9 | 5.2 | 0.62 | 5.5 | 4.8 | 9.2 | 0.36 |
| `three` | 2.0 | 5.2 | 0.64 | 6.4 | 6.2 | 10.2 | 0.40 |
| `medium` | 2.2 | 5.2 | 0.66 | 7.8 | 8.4 | 12.2 | 0.46 |
| `large` | 2.4 | 5.2 | 0.68 | 9.4 | 10.8 | 14.2 | 0.52 |

布局中阴影元素写法：`('shadow_' + tier + '_' + seq[-1], 0, 0)`（不再使用旧的 `('shadow_' + seq[-1], 0, 2)`）。

---

## 3. 移交 Codex 执行的修改清单

1. **更新构建脚本**：
   - `tools/build_split_card_ground.py`：
     - 将默认输出目录切换为 `assets_src/spell_cards_composed/v5_thick_split_piles`（或在保持复现一致性的前提下接入上述方案 B 算法与 `positions` 步距）；
     - 布局阴影改为 `f'shadow_{tier}_{shadow}'` 位于 `(0, 0)`；
     - `manifest` 与 `test_reports/card_resources.json` 中的 `shadow_assets` / `shared_shadow_assets` 从 `3` 更新为 `15`。
   - `tools/build_card_resources.py`：
     - 同步第 111 行的 `'shared_shadow_assets': 15`。
   - `tools/check_card_resources.py`（仅同步静态断言代码，**不要运行测试**）：
     - 指向 `v5_thick_split_piles/manifest.json`，并把阴影计数记录由 `3` 更新为 `15`（保留 12 纸层 + 15 阴影 + `face` 占位符号的符号集校验）。
   - 注意：`tools/build_card_pile_art.py` 如被其他历史逻辑引用，可把方案 B 的 `positions` 写在 `build_split_card_ground.py` 中，避免误影响 `v3_pile_materials` 历史脚本。
2. **重新编译运行期地面动画包**：
   - 运行正常资源构建入口：`.venv/Scripts/python.exe tools/build_split_card_ground.py`（或等价构建流程）重新编译 `mod/anim/nw_card_piles.zip`（及按需核对 `nw_card_faces_*.zip` 与 `test_reports/card_resources.json`）。
3. **更新资源索引文档**：
   - 更新 `docs/art/05_资源索引.md` 中「地面卡堆」一行，将当前派生共享素材指向 `assets_src/spell_cards_composed/v5_thick_split_piles/`。

---

## 4. 硬性限制（遵循 `AGENTS.md`）

1. **严禁创建或执行测试**：除非用户再次明确授权测试，否则**不得运行** `tools/run_tests.py`、`tools/run_python_tests.py`、`tools/quiet_check.py` 或 `tools/check_card_resources.py`；仅允许运行正常的资源编译脚本。
2. **只做本需求范围内的改动**：不改动 Lua 运行逻辑、不修改物品栏图标 `nw_icons`、不调整版本号、不触发安装或发布流程（除非用户明确要求）。
