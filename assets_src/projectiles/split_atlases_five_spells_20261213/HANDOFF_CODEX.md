# 六种法术卡特效视觉重构 · 开发交接文档（供 Codex 接续开发）

> 适用项目：《饥荒联机版》「织法之杖」模组（`D:\Projects\AI\dst_mod`）
> 涉及法术（共 6 张）：**重能量球 `heavy`**、**连锁闪电 `chain`**、**风压弹 `gust`**、**蘑菇孢球 `spore_ball`**、**蓄势光球 `grow_orb`**、**愈合弹 `heal_bolt`**
> 交接日期：2026-12-13

---

## 1. 当前状态与边界

- **重能量球（`heavy` · 方案 C：熔裂岩壳）**：
  - 已完成视觉方案、概念图与交接文档（`C:\Users\85183\.gemini\antigravity\scratch\heavy_orb_c\HANDOFF.md`），是其余 5 张法术卡的家族设计基准。
  - 项目内已有对应构建与运行实现：`tools/build_heavy_orb.py`、`assets_src/projectiles/heavy_orb/`（`nw_heavy_orb` 20 个分层部件与 `fly1/fly2/fly3/impact/ring/rock1..4`）、`mod/scripts/nw/heavy_vfx.lua`、`mod/scripts/nw/heavy_particles.lua`、`mod/scripts/nw/constants/visuals/heavy_vfx.lua`；同时 scratch 目录保留了原始参考脚本 `heavy_orb_c_fx.lua` / `heavy_orb_c_vfx.lua`。请 Codex 先核对项目内现状并按需对齐或作为其余 5 张卡的工程实现模板。
- **其余 5 张法术卡（`chain` / `gust` / `spore_ball` / `grow_orb` / `heal_bolt`）**：
  - **已完成（均经用户逐张审计确认）**：美术方案、定稿概念对照图、以及按 `docs/法术卡特效设计与重构规范.md` 第二节分层规则制作的 5 张 `1536×1024`（4 列 × 3 行，12 格）真透明 RGBA PNG 正式拆件图集与三背景 Alpha 质检。
  - **尚未开始（移交 Codex）**：未切片导出单部件纹理、未编译 `.tex` / `.zip` 动画包、未修改任何正式代码、未在粒子工坊配置预览、未接入游戏、未创建或执行任何测试。

---

## 2. 必读规范与设计文档路径

- 项目协作入口与测试限制：`D:\Projects\AI\dst_mod\AGENTS.md`
- 特效设计与重构主规范：`D:\Projects\AI\dst_mod\docs\法术卡特效设计与重构规范.md`
- 重能量球原始交接文档（家族基准）：`C:\Users\85183\.gemini\antigravity\scratch\heavy_orb_c\HANDOFF.md`
- 五张新法术概念图与迭代记录：`D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_five_spells_20261213\README.md`
- 五张新法术拆件图集分层说明与 QA：`D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_five_spells_20261213\README.md`

---

## 3. 六张法术卡定稿本地素材路径总表

> 注意：请严格使用“最终采用拆件/素材”列，**忽略**同目录下的早期废弃版本（`chain_lightning-split-atlas-01.png`、`heal_bolt-split-atlas-01.png`）。

| 法术（ID） | 定稿概念参考图（氛围/运动/配色基准） | 最终采用拆件 / 素材路径 | 备注 / QA 预览 |
|---|---|---|---|
| 重能量球 (`heavy`) | `C:\Users\85183\.gemini\antigravity\scratch\heavy_orb_c\references\concept_c_molten_shell.jpg` | 项目内已构建分层部件：`D:\Projects\AI\dst_mod\assets_src\projectiles\heavy_orb\`（`manifest.json` + 20 个分层 PNG）；scratch 参考脚本：`C:\Users\85183\.gemini\antigravity\scratch\heavy_orb_c\scripts\` | 详见 `heavy_orb_c\HANDOFF.md` 与 `tools\build_heavy_orb.py` |
| 连锁闪电 (`chain`) | `D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_five_spells_20261213\chain_lightning-concept-02.png` | `D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_five_spells_20261213\chain_lightning-split-atlas-02-clean.png` | 原始返回图 `chain_lightning-split-atlas-02.png`；QA `qa\chain_lightning-split-atlas-02-clean-qa.png`（**勿用 `*-01.png`**） |
| 风压弹 (`gust`) | `D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_five_spells_20261213\gust-concept-03.png` | `D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_five_spells_20261213\gust-split-atlas-01.png` | QA `qa\gust-qa-white-grey-savanna.png` |
| 蘑菇孢球 (`spore_ball`) | `D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_five_spells_20261213\spore_ball-concept-02.png` | `D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_five_spells_20261213\spore_ball-split-atlas-01.png` | QA `qa\spore_ball-qa-white-grey-savanna.png` |
| 蓄势光球 (`grow_orb`) | `D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_five_spells_20261213\grow_orb-concept-02.png` | `D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_five_spells_20261213\grow_orb-split-atlas-01.png` | QA `qa\grow_orb-qa-white-grey-savanna.png` |
| 愈合弹 (`heal_bolt`) | `D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_five_spells_20261213\heal_bolt-concept-02.png` | `D:\Projects\AI\dst_mod\assets_src\projectiles\split_atlases_five_spells_20261213\heal_bolt-split-atlas-02-clean.png` | 原始返回图 `heal_bolt-split-atlas-02.png`；QA `qa\heal_bolt-split-atlas-02-qa-white-grey-savanna.png`（**勿用 `*-01.png`**） |

已提取的《饥荒联机版》原版画风参考板（按需对照）：
- 原版鹿鸭羽毛：`D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_five_spells_20261213\references\native_goose_feather_clean.png`
- 原版蘑菇与孢子：`D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_five_spells_20261213\references\native_mushrooms_clean.png`
- 原版电击与闪电：`D:\Projects\AI\dst_mod\assets_src\projectiles\concepts_five_spells_20261213\references\native_electric_clean.png`

---

## 4. 六张法术卡的分层规格与核心实现要点

> 新 5 张拆件图集统一规格：`1536×1024`（4 列 × 3 行，12 格，名义格 `384×341` px），真透明 RGBA PNG；所有横向部件水平朝右（`+X`）；飞行主体格未烘焙长拖尾与地面阴影，供客户端与粒子工坊按层独立调参和组合。

### 4.1 重能量球（`heavy` · 方案 C：熔裂岩壳）
- **视觉性格**：沉重、高伤害、能量内敛（岩壳 `#2A2230`/`#15101A`、裂缝微光 `#7A3FC0`、压缩白粉核 `#F2C8FF`→`#FFFFFF`）。
- **分层与动态**：3 阶段龟裂（`fly1/fly2/fly3`）＋ 岩壳慢速自转 ＋ 压缩核心轻微呼吸缩放 ＋ 短粗高阻力暗灰紫烟（预乘混合、不发光）＋ 受重力下坠碎石块 ＋ 冷却熄灭紫余烬 ＋ 贴近本体的暗紫残影 ＋ 大而实的地面阴影；命中核心收缩后爆裂（白粉闪光 + 碎石四散 + 灰烟扩散 + 紫色地面冲击环）。
- **现有代码与构建入口**：`tools/build_heavy_orb.py`、`mod/scripts/nw/heavy_vfx.lua`、`mod/scripts/nw/heavy_particles.lua`、`mod/scripts/nw/constants/visuals/heavy_vfx.lua`。

### 4.2 连锁闪电（`chain` · 原版电击风紫白雷链）
- **已确认设计约束**：**彻底去掉紫宝石碎晶与电弧黑描边**，所有电流与火花对齐原版 `shock_fx` / `fence_electric_field_fx` / `sparks` 的无黑边纯发光手绘笔触，保留紫白电光身份（`#A86CFF`～`#D6B4FF` + 纯白芯）；仅贴地焦痕保留原版短黑墨线。
- **架构确认**：沿用服务端逐跳确定起止点与状态（`spell_effects.lua` 的 `nw_arc_fx` + `SetSpan`）、**客户端纯本地渲染**（`chain_visual.lua`）；专用服不创建视觉实体。
- **任意距离分段渲染**：按屏幕投影距离 $D$ 拆为 $N = \max(1, \operatorname{round}(D / L_0))$ 段端对端拼接（每段只做小幅缩放 `0.75×～1.35×`，可加微幅垂直折点偏移 + 变体切换 + 随机垂直镜像）；前几跳切至 `[1,4]` 暗紫残影电丝并留痕淡出约 `0.25～0.35s`，实现左暗右亮的逐跳层次；空跳不播目标缠绕网与受击闪光。
- **12 格索引**（`chain_lightning-split-atlas-02-clean.png`）：
  - Row 1（左右端点对齐水平中轴线，可拼接）：`[1,1]` 标准白紫主弧、`[1,2]` 粗烈主跳弧、`[1,3]` 细长跃弧、`[1,4]` 暗紫残影余丝
  - Row 2：`[2,1]` `[2,2]` 目标缠绕电击网 2 帧（高频交替/随机旋转）、`[2,3]` 中心柔和紫白光斑（`Additive+Bloom`，兼盖接缝）、`[2,4]` 雨中潮湿冷白回卷反噬弧
  - Row 3：`[3,1]` 贴地放射焦黑炭痕（`OnGround`）、`[3,2]` 原版 `sparks` 风飞溅电火花群、`[3,3]` `[3,4]` 独立微电丝与微电花点缀

### 4.3 风压弹（`gust` · 鹅羽气刃）
- **已确认设计约束**：极轻极快（speed 24，life 0.35s），重能量球的反面；内部羽毛严格采用原版鹿鸭羽毛（灰褐锯齿宽绒羽 + 奶白羽管指右），碎屑为干枯黄褐草屑与小树枝（非绿叶），**横向飞掠不下坠**，地面不用实影而用贴地掠痕；推动空心载荷卵不击破，命中只出朝前张开的扇形气压弧（非圆形爆炸、不发光）。
- **12 格索引**（`gust-split-atlas-01.png`）：
  - Row 1：`[1,1]` `[1,2]` 完整弹体动态帧 1–2、`[1,3]` 独立空心淡青灰气囊外壳、`[1,4]` 独立原版鹿鸭羽毛核心
  - Row 2：`[2,1]` 长速度风丝 A、`[2,2]` 细风丝 B、`[2,3]` 消散气旋小卷丝、`[2,4]` 贴地草掠痕
  - Row 3：`[3,1]` 枯树枝、`[3,2]` 干枯草屑、`[3,3]` 脱落灰褐鹿鸭绒毛、`[3,4]` 朝右扇形气压弧

### 4.4 蘑菇孢球（`spore_ball` · 鼓胀孢菇）
- **已确认设计约束**：鲜明饥荒原版蘑菇造型（深灰绿卷顶斑点伞盖 + 浅绿鼓胀菌褶腹囊 + 荧绿裂口孢核），**绝无石块/岩屑**；按存活时间 `0–1s / 1–2s / 2–3s` 分 3 阶段膨胀，提示快炸/可击破；拖尾为高阻力**原地滞留孢雾** + **向上轻飘**的原版风毛茸茸发光孢子 + 偶落碎菌褶/小孢芽；地面大而柔的椭圆阴影随阶段变大。
- **12 格索引**（`spore_ball-split-atlas-01.png`）：
  - Row 1：`[1,1]` 阶段 1 紧实孢菇、`[1,2]` 阶段 2 中度膨胀、`[1,3]` 阶段 3 临爆鼓胀、`[1,4]` 独立发光孢核层（呼吸/Bloom）
  - Row 2：`[2,1]` 滞留孢雾团 A、`[2,2]` 淡孢雾团 B、`[2,3]` 毛茸茸发光青绿小孢子（2 颗）、`[2,4]` 碎菌褶弧片 + 小孢芽
  - Row 3：`[3,1]` 命中帧 1（孢核收缩骤闪）、`[3,2]` 命中帧 2（半球孢云穹顶爆裂）、`[3,3]` 命中帧 3（贴地扁椭圆孢子冲击环）、`[3,4]` 独立地面柔和椭圆阴影

### 4.5 蓄势光球（`grow_orb` · 萤果开荚）
- **已确认设计约束**：**核心为植物叶脉发光种芯，绝非宝石**；随成长进度（`growth_duration = 1s`）从闭合→半开→满蓄全开 3 阶段开荚并配合尺寸增长，满蓄时种芯完整外露最亮；拖尾为暖金柔光流丝 + 轻微下落的暖棕碎荚皮 + 随阶段变多的暖金花粉光点；下方**地面暖金光池**随阶段扩大。
- **12 格索引**（`grow_orb-split-atlas-01.png`）：
  - Row 1：`[1,1]` 阶段 1 闭合果荚、`[1,2]` 阶段 2 半开果荚、`[1,3]` 阶段 3 满蓄全开、`[1,4]` 独立叶脉植物能量种芯
  - Row 2：`[2,1]` 主尾暖金柔光流丝、`[2,2]` 脱落碎荚皮（2 片）、`[2,3]` 暖金发光花粉点（3 颗）、`[2,4]` 独立地面暖金光池
  - Row 3：`[3,1]` 命中帧 1（种芯收缩白闪）、`[3,2]` 命中帧 2（暖金叶脉放射花绽 + 碎荚飞散）、`[3,3]` 命中帧 3（消散金丝与碎屑）、`[3,4]` 满蓄地面双层金色冲击环

### 4.6 愈合弹（`heal_bolt` · 蝶翼血露）
- **已确认设计约束**：温和友方治疗弹，**核心为圆润柔和的暖粉-奶白发光液滴核（非红宝石，且已修圆去除爱心高光，不画十字或爱心）**；半透明薄膜露滴配原版风米白深斑点蝴蝶翅循环拍动；拖尾为轻盈淡粉柔雾 + **向上升腾蒸发**的小红露珠与米白鳞粉（不下坠，避免血腥感）；命中温和破开、露珠鳞粉升腾 + 脚下淡红柔和治疗环。
- **12 格索引**（`heal_bolt-split-atlas-02-clean.png`）：
  - Row 1：`[1,1]` 完整弹体帧 1（蝶翅上扬）、`[1,2]` 完整弹体帧 2（蝶翅下扑）、`[1,3]` 独立薄膜露滴与柔和液滴核、`[1,4]` 独立展开蝴蝶翅膀一对
  - Row 2：`[2,1]` 主尾淡粉柔光流雾、`[2,2]` 上升小红露珠（2 颗）、`[2,3]` 蝶翅鳞粉微光点、`[2,4]` 脱落米白小鳞片（2 片）
  - Row 3：`[3,1]` 命中帧 1（薄膜轻破柔光绽开）、`[3,2]` 命中帧 2（露珠与鳞粉升腾微光）、`[3,3]` 脚下柔和治疗光环、`[3,4]` 独立小而淡的地面阴影

---

## 5. 项目现有代码与构建入口

- 重能量球：`tools/build_heavy_orb.py`、`mod/scripts/nw/heavy_vfx.lua`、`mod/scripts/nw/heavy_particles.lua`、`mod/scripts/nw/constants/visuals/heavy_vfx.lua`
- 连锁闪电：`tools/build_electric_arc.py`、`mod/scripts/nw/spell_effects.lua`、`mod/scripts/nw/electric_visual.lua`、`mod/scripts/nw/chain_visual.lua`、`mod/scripts/nw/constants/visuals/chain.lua`、`mod/scripts/prefabs/nw_spell_fx.lua`
- 通用投射物与粒子工坊：`tools/build_elemental_flight.py`、`mod/scripts/prefabs/nw_projectile.lua`、`mod/scripts/nw/constants/visuals/flight_visual.lua`、`mod/scripts/nw/particle_studio.lua`、`particle_studio/live/preview.lua`

---

## 6. 接入开发约束（对照 `AGENTS.md` 与 `docs/法术卡特效设计与重构规范.md`）

1. **不改玩法结算**：仅重构视觉表现，不改动索敌、转向、碰撞、冷却、耗蓝、伤害、治疗、载荷触发或空跳规则。
2. **纯客户端渲染**：分段电弧、拖尾粒子、残影、地影/光池仅在客户端本地创建；专用服仅保留必要同步实体与玩法逻辑。
3. **四项必查**：位置同步（不把弹头移离真实位置）、尺寸倍率适配（兼容缩小/巨化/蓄势成长）、光照可见性（遵守 `nw/projectile_glow.lua`，暗区/夜视/雪地均可读）、预算与回收（接入 `nw/trail_budget.lua`，密集施法优先降级点缀和余迹，移除/卸载时释放任务与发射器）。
4. **测试限制**：严格遵守 `AGENTS.md`，没有用户主动、明确要求测试时，不得自行创建或执行测试。
