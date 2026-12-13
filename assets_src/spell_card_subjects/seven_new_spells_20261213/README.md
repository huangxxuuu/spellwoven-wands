# 七张新增法术卡 · 独立主图（2026-12-13）

- 对应目标法术（全部归属基础法术主类 `R` 切角矩形）：
  - `cursed_orb`（诅咒球）
  - `swapper`（换位弹）
  - `freeze_field`（冰冻领域）
  - `death_cross`（死亡十字）
  - `flashback`（闪回）
  - `torch`（常明火炬）
  - `tiny_ghost`（小幽灵）
- 规范遵循：`docs/art/00_美术任务流程.md`、`docs/26_饥荒原版画风与生图基础规范.md`、`docs/art/03_游戏内物品栏贴图规范.md`、`docs/20_法术卡分类与视觉设计规范.md`、`docs/DST生图基础提示词.txt`（基础风格段 + C 游戏内物品栏贴图 + 主体与构图 + 参考图职责 + 避免项）。
- 参考来源：
  - 造型与视觉意象参考 Noita Wiki 对应法术图标与演示 GIF（已转译为饥荒手绘大色块风格，零像素锯齿）；
  - 风格与小图简化标杆：图 1 `assets_src/spell_card_subjects/heal_bolt_20261213/heal_bolt-02.png`、图 2 `assets_src/spell_card_subjects/grow_orb_20261213/grow_orb-01.png`。
- 本地工具调用：`D:/Projects/AI/open_xiaoai/local-imagegen/imagegen.py edit`，模型 `gpt-image-2.6-sunburst`，尺寸 `1024x1024`，质量 `high`，背景 `transparent`，格式 `png`。
- 验收预览：`preview_review.png`（含白底、中灰底、基础法术正式框体适配、`64×64` 与 `32×32` 缩略预览）。

## API 用量明细

| 文件 | 模型 | 文本输入 | 图片输入 | 图片输出 | 合计 tokens | 记录文件 |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| `cursed_orb-01.png` | `gpt-image-2.6-sunburst` | 1,851 | 2,048 | 1,756 | 5,655 | `cursed_orb-01.png.json` |
| `swapper-01.png` | `gpt-image-2.6-sunburst` | 1,835 | 2,048 | 1,756 | 5,639 | `swapper-01.png.json` |
| `freeze_field-01.png` | `gpt-image-2.6-sunburst` | 1,843 | 2,048 | 1,756 | 5,647 | `freeze_field-01.png.json` |
| `death_cross-01.png` | `gpt-image-2.6-sunburst` | 1,856 | 2,048 | 1,756 | 5,660 | `death_cross-01.png.json` |
| `flashback-01.png` | `gpt-image-2.6-sunburst` | 1,845 | 2,048 | 1,756 | 5,649 | `flashback-01.png.json` |
| `torch-01.png` | `gpt-image-2.6-sunburst` | 1,834 | 2,048 | 1,756 | 5,638 | `torch-01.png.json` |
| `tiny_ghost-01.png` | `gpt-image-2.6-sunburst` | 1,861 | 2,048 | 1,756 | 5,665 | `tiny_ghost-01.png.json` |
| **合计** | — | **12,925** | **14,336** | **12,292** | **39,553** | — |

## 状态

- 7 张源图均已检查透明通道（四角 Alpha 均为 0–1）、白/灰底边缘与 `64×64`、`32×32` 缩略可读性。
- **当前仅提交提示词与源图预览，等待用户审计确认**；未修改 `selected_overrides.json`、未运行卡牌打包脚本、未改动任何游戏运行资源或代码。


---

## R2 风格重构（贴合本模组已有卡面与饥荒原版画风 · 2026-12-13）

- 调整依据：按用户反馈全面收敛卡通/现代矢量感，换用本模组既有定稿卡面（`chill_touch.png`、`vortex.png`、`return_path.png`、`delay_seal.png`、`shock_ring.png`、`spark.png`、`fire.png`、`deer_decoy.png`、`vital_ring.png`）与饥荒原版素材（`fire_staff.png`）作直接画风标杆；**死亡十字彻底去掉背后圆环**。
- 验收预览：`preview_review_r2.png`（7 张源图四角 Alpha 均为 `0`，白/灰底边缘干净，64/32px 辨识度良好）。

| 文件 | 模型 | 文本输入 | 图片输入 | 图片输出 | 合计 tokens | 记录文件 |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| `cursed_orb-02.png` | `gpt-image-2.6-sunburst` | 1,875 | 3,042 | 1,756 | 6,673 | `cursed_orb-02.png.json` |
| `swapper-02.png` | `gpt-image-2.6-sunburst` | 1,801 | 3,042 | 1,756 | 6,599 | `swapper-02.png.json` |
| `freeze_field-02.png` | `gpt-image-2.6-sunburst` | 1,796 | 3,042 | 1,756 | 6,594 | `freeze_field-02.png.json` |
| `death_cross-02.png` | `gpt-image-2.6-sunburst` | 1,819 | 3,042 | 1,756 | 6,617 | `death_cross-02.png.json` |
| `flashback-02.png` | `gpt-image-2.6-sunburst` | 1,826 | 3,042 | 1,756 | 6,624 | `flashback-02.png.json` |
| `torch-02.png` | `gpt-image-2.6-sunburst` | 1,888 | 1,633 | 1,756 | 5,277 | `torch-02.png.json` |
| `tiny_ghost-02.png` | `gpt-image-2.6-sunburst` | 1,912 | 3,042 | 1,756 | 6,710 | `tiny_ghost-02.png.json` |
| **R2 合计** | — | **12,917** | **19,885** | **12,292** | **45,094** | — |


---

## R3 定向修订（发光更名去火 + 死亡十字去斜分叉 · 2026-12-13）

- 其余 5 张（`cursed_orb-02`、`swapper-02`、`freeze_field-02`、`flashback-02`、`tiny_ghost-02`）已获用户保留。
- 仅定向重绘以下 2 张，综合总览见 `preview_review_r3.png`：
  - `torch-03.png`（卡名改为「发光」）：法杖铜箍晶石杖头散发柔和暖金光晕与微芒，彻底去火焰。
  - `death_cross-03.png`：保留 R2 风格与比例，彻底清除四个 45° 斜向小分叉。

| 文件 | 模型 | 文本输入 | 图片输入 | 图片输出 | 合计 tokens | 记录文件 |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| `torch-03.png` | `gpt-image-2.6-sunburst` | 1,838 | 3,184 | 1,756 | 6,778 | `torch-03.png.json` |
| `death_cross-03.png` | `gpt-image-2.6-sunburst` | 1,431 | 1,024 | 1,756 | 4,211 | `death_cross-03.png.json` |
| **R3 卡面合计** | — | **3,269** | **4,208** | **3,512** | **10,989** | — |


---

## R4 局部修订（发光法杖直轴对齐 · 2026-12-13）

- 参照 `assets_src/art_v2/assembly_preview.png` 的 `01` 号法杖直轴同心结构修正 `torch-03.png` 杖头歪斜问题，输出 `torch-04.png`；综合总览见 `preview_review_r4.png`。
- API 用量：`torch-04.png`（`gpt-image-2.6-sunburst`）：文本输入 `1,676`，图片输入 `2,504`，图片输出 `1,756`，合计 `5,936` tokens（记录：`torch-04.png.json`）。


---

## R5 刚体像素级直轴锁定（发光卡面 · 2026-12-13）

- 直接采用 `assets_src/art_v1/runtime/nw_parts` 真实部件拼装并刚体旋转 35° 的同轴蓝图作为图 1，锁定零折角同轴结构，输出 `torch-05.png`（已用 35° 单直线轴校验：尾珠→木杆→铜箍→晶石尖端完全共线，四角 Alpha 全为 `0`）；综合总览见 `preview_review_r5.png`。
- API 用量：`torch-05.png`（`gpt-image-2.6-sunburst`）：文本输入 `1,675`，图片输入 `2,048`，图片输出 `1,756`，合计 `5,479` tokens（记录：`torch-05.png.json`）。
